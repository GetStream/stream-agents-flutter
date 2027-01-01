import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';

import '../support/fake_router.dart';
import '../support/live_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('an approval the agent waits for is sent to the router', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(() => chatWithTool(agents));
    await engine.open();
    router.latestSocket.send(approvalAsked);
    await waitUntil(() => state.pendingApprovals.value.isNotEmpty);

    await engine.decideTool('c1', allowed: true);
    await waitUntil(() => commandsOf(router, 'tool_approval').isNotEmpty);

    expect(
      state.toolApprovalStates.value['c1'],
      const AIToolApprovalSent(AIToolApprovalDecision.allowed),
    );
    expect(commandsOf(router, 'tool_approval').single['allowed'], isTrue);
  });

  test('an approval the router ignores shows as not answered', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(() => chatWithTool(agents));
    await engine.open();
    router.latestSocket.send(approvalAsked);
    await waitUntil(() => state.pendingApprovals.value.isNotEmpty);
    await engine.decideTool('c1', allowed: false);

    router.latestSocket.send({'type': 'tool_approval_ignored', 'tool_call_id': 'c1'});

    await waitUntil(() => state.toolApprovalStates.value['c1'] == const AIToolApprovalIdle());
  });

  test('an approval nothing waits for fails', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);

    await engine.decideTool('c1', allowed: true);

    expect(state.toolApprovalStates.value['c1'], isA<AIToolApprovalFailed>());
  });

  test('a running call shows as awaiting the approval it waits for', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(() => chatWithTool(agents));
    await engine.open();

    router.latestSocket
      ..send({'type': 'responding', 'turn_id': 't1'})
      ..send(toolCallStarted)
      ..send(approvalAsked);
    await waitUntil(() => state.pendingApprovals.value.isNotEmpty);

    expect(state.activeToolCalls.value.single.status, AIToolCallStatus.awaitingApproval);
  });

  test('a sign-in shows Connecting, then Connected', () async {
    final signedIn = Completer<bool>();
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(
      agents.chat,
      onSignIn: (_) => signedIn.future,
    );

    final connecting = engine.connectTool('c1', 'https://auth.example/linear');
    final meanwhile = state.toolAuthorizationStates.value['c1'];
    signedIn.complete(true);
    await connecting;

    expect(meanwhile, const AIToolAuthorizationConnecting());
    expect(state.toolAuthorizationStates.value['c1'], const AIToolAuthorizationConnected());
  });

  test('a sign-in the person backs out of can be started again', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat, onSignIn: (_) async => false);

    await engine.connectTool('c1', 'https://auth.example/linear');

    expect(state.toolAuthorizationStates.value['c1'], const AIToolAuthorizationIdle());
  });

  test('a sign-in that throws fails', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(
      agents.chat,
      onSignIn: (_) async => throw const FormatException('no browser'),
    );

    await engine.connectTool('c1', 'https://auth.example/linear');

    expect(state.toolAuthorizationStates.value['c1'], isA<AIToolAuthorizationFailed>());
  });

  test('declining a sign-in tells the router', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.open();

    await engine.declineToolAuthorization('c1');
    await waitUntil(() => commandsOf(router, 'tool_approval').isNotEmpty);

    expect(state.toolAuthorizationStates.value['c1'], const AIToolAuthorizationDeclined());
    expect(commandsOf(router, 'tool_approval').single['allowed'], isFalse);
  });

  test('an approval still waiting for the session shows nothing more once closed', () async {
    final (:router, :agents) = await startRouter();
    router.socketGate = Completer<void>();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    unawaited(engine.open().then<void>((_) {}, onError: (Object _) {}));
    final deciding = engine.decideTool('c1', allowed: true);

    final closing = engine.close(null);
    router.socketGate!.complete();
    await deciding;
    await closing;

    expect(
      state.toolApprovalStates.value['c1'],
      const AIToolApprovalSending(AIToolApprovalDecision.allowed),
    );
  });

  test('a declined sign-in still waiting for the session shows nothing more once closed', () async {
    final (:router, :agents) = await startRouter();
    router.socketGate = Completer<void>();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    unawaited(engine.open().then<void>((_) {}, onError: (Object _) {}));
    final declining = engine.declineToolAuthorization('c1');

    final closing = engine.close(null);
    router.socketGate!.complete();
    await declining;
    await closing;

    expect(state.toolAuthorizationStates.value['c1'], const AIToolAuthorizationDeclining());
  });

  test('a sign-in that ends once closed does not show', () async {
    final signedIn = Completer<bool>();
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(
      agents.chat,
      onSignIn: (_) => signedIn.future,
    );
    final connecting = engine.connectTool('c1', 'https://auth.example/linear');

    await engine.close(null);
    signedIn.complete(true);
    await connecting;

    expect(state.toolAuthorizationStates.value['c1'], const AIToolAuthorizationConnecting());
  });
}
