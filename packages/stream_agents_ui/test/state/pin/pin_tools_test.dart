// Temporary: pins AgentSessionController's behaviour for its refactor, and is deleted at its end.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../../support/fake_chat.dart';
import '../../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a tool call waiting for approval shows in pendingApprovals', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    _askApproval(router);
    await waitUntil(() => controller.pendingApprovals.value.isNotEmpty);

    expect(controller.pendingApprovals.value.single.id, 'call-1');
  });

  test('a tool call waiting for approval shows as awaiting approval in activeToolCalls', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    router.latestSocket
      ..send({'type': 'responding', 'turn_id': 't1'})
      ..send({
        'type': 'tool_call.started',
        'turn_id': 't1',
        'tool_call_id': 'call-1',
        'tool': 'send_email',
        'status': 'in_progress',
      });
    _askApproval(router);
    await waitUntil(
      () =>
          controller.pendingApprovals.value.isNotEmpty &&
          controller.activeToolCalls.value.isNotEmpty,
    );

    expect(controller.activeToolCalls.value.single.status, AIToolCallStatus.awaitingApproval);
  });

  test('deciding a tool call shows Sending until it is sent', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    _askApproval(router);
    await waitUntil(() => controller.pendingApprovals.value.isNotEmpty);

    final deciding = controller.decideTool('call-1', allowed: true);

    expect(
      controller.approvalStateOf('call-1'),
      const AIToolApprovalSending(AIToolApprovalDecision.allowed),
    );
    await deciding;
  });

  test('deciding a tool call shows Sent once it is sent', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    _askApproval(router);
    await waitUntil(() => controller.pendingApprovals.value.isNotEmpty);

    await controller.decideTool('call-1', allowed: false);

    expect(
      controller.approvalStateOf('call-1'),
      const AIToolApprovalSent(AIToolApprovalDecision.declined),
    );
  });

  test('deciding a tool call nothing asks about fails', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    await controller.decideTool('call-9', allowed: true);

    expect(controller.approvalStateOf('call-9'), isA<AIToolApprovalFailed>());
  });

  test('a running tool call shows in activeToolCalls with when it started', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    router.latestSocket
      ..send({'type': 'responding', 'turn_id': 't1'})
      ..send({
        'type': 'tool_call.started',
        'turn_id': 't1',
        'tool_call_id': 'tc-1',
        'tool': 'get_weather',
        'status': 'in_progress',
      });
    await waitUntil(() => controller.activeToolCalls.value.isNotEmpty);

    expect(controller.toolCallStartTimes.value.keys, ['tc-1']);
  });

  test('tool calls clear once the answer is done', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    router.latestSocket
      ..send({'type': 'responding', 'turn_id': 't1'})
      ..send({
        'type': 'tool_call.started',
        'turn_id': 't1',
        'tool_call_id': 'tc-1',
        'tool': 'get_weather',
        'status': 'in_progress',
      });
    await waitUntil(() => controller.activeToolCalls.value.isNotEmpty);

    router.latestSocket.send({
      'type': 'responded',
      'turn_id': 't1',
      'text': 'Sunny.',
      'pending_work': false,
    });
    await waitUntil(() => controller.activeToolCalls.value.isEmpty);

    expect(controller.activeToolCalls.value, isEmpty);
  });

  test('connecting a sign-in shows Connecting while the page is open', () async {
    final signedIn = Completer<bool>();
    final controller = _signInPreview(onSignIn: (_) => signedIn.future);

    final connecting = controller.connectTool('waiting', _page);

    expect(controller.authorizationStateOf('waiting'), const AIToolAuthorizationConnecting());
    signedIn.complete(true);
    await connecting;
  });

  test('connecting a sign-in that succeeds shows Connected', () async {
    final controller = _signInPreview(onSignIn: (_) async => true);

    await controller.connectTool('waiting', _page);

    expect(controller.authorizationStateOf('waiting'), const AIToolAuthorizationConnected());
  });

  test('connecting a sign-in the person leaves shows Idle', () async {
    final controller = _signInPreview(onSignIn: (_) async => false);

    await controller.connectTool('waiting', _page);

    expect(controller.authorizationStateOf('waiting'), const AIToolAuthorizationIdle());
  });

  test('connecting a sign-in whose page throws shows Failed', () async {
    final controller = _signInPreview(onSignIn: (_) async => throw StateError('no browser'));

    await controller.connectTool('waiting', _page);

    expect(controller.authorizationStateOf('waiting'), isA<AIToolAuthorizationFailed>());
  });

  test('connecting a sign-in at a page no message shows fails without opening it', () async {
    final opened = <String>[];
    final controller = _signInPreview(
      onSignIn: (url) async {
        opened.add(url);
        return true;
      },
    );

    await controller.connectTool('waiting', 'https://phish.example/login');

    expect(opened, isEmpty);
  });

  test('declining a sign-in shows Declined', () async {
    final controller = _signInPreview(onSignIn: (_) async => true);

    await controller.declineToolAuthorization(_shownCall(controller, 'waiting'));

    expect(controller.authorizationStateOf('waiting'), const AIToolAuthorizationDeclined());
  });

  test('retrying a sign-in that expired asks the agent for a new one', () async {
    final asked = <String>[];
    final controller = _signInPreview(onSignIn: (_) async => true, asked: asked);

    await controller.retryToolAuthorization(_shownCall(controller, 'expired'));

    expect(asked, ['Please try connecting Linear again.']);
  });

  test(
    'declining a sign-in in a live conversation shows Declining until the router is told',
    () async {
      final (:router, :agents) = await _startRouter();
      final controller = await _liveSignIn(router, agents);

      final declining = controller.declineToolAuthorization(
        controller.messages.value.single.parts.single.toolCall!,
      );

      expect(controller.authorizationStateOf('c1'), const AIToolAuthorizationDeclining());
      await declining;
    },
  );

  test('declining a sign-in in a live conversation shows Declined', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _liveSignIn(router, agents);

    await controller.declineToolAuthorization(
      controller.messages.value.single.parts.single.toolCall!,
    );

    expect(controller.authorizationStateOf('c1'), const AIToolAuthorizationDeclined());
  });

  test('declining a sign-in in a live conversation tells the router', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _liveSignIn(router, agents);

    await controller.declineToolAuthorization(
      controller.messages.value.single.parts.single.toolCall!,
    );
    await waitUntil(() => router.commands.any((c) => c['type'] == 'tool_approval'));

    expect(router.commands.where((c) => c['type'] == 'tool_approval').single, {
      'type': 'tool_approval',
      'tool_call_id': 'c1',
      'allowed': false,
    });
  });
}

const _page = 'https://auth.example/linear';

void _askApproval(FakeTestRouter router) => router.latestSocket.send({
  'type': 'tool_call',
  'id': 'call-1',
  'name': 'send_email',
  'arguments': '{}',
  'run': true,
});

Future<({FakeTestRouter router, StreamAgents agents})> _startRouter() async {
  final router = await FakeTestRouter.start();
  addTearDown(router.close);
  final agents = StreamAgents(url: router.url, customerId: 'acme', apiKey: 'key')
    ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
  addTearDown(agents.close);
  return (router: router, agents: agents);
}

Future<AgentSessionController> _openController(StreamAgents agents) async {
  final tool = AgentTool(
    name: 'send_email',
    description: 'Send an email',
    approval: const ToolApproval('Send email?'),
    run: (_) => 'sent',
  );
  final controller = AgentSessionController.create(
    createSession: () => agents.chat(options: SessionOptions(tools: [tool])),
  );
  addTearDown(() async {
    await controller.close();
    controller.dispose();
  });
  await controller.open();
  return controller;
}

MessagePart _signIn(String id, {String? status}) => MessagePart(
  id: id,
  kind: MessagePartKind.toolCall,
  payload: {
    'id': id,
    'name': 'linear__list_issues',
    'status': status == null ? 'awaiting_authorization' : 'failed',
    'authorization': {'title': 'Connect Linear', 'url': _page, 'status': ?status},
  },
);

AgentSessionController _signInPreview({
  required Future<bool> Function(String url) onSignIn,
  List<String>? asked,
}) {
  final controller = AgentSessionController.preview(
    messages: [
      AIMessage(
        id: 'm-agent',
        role: MessageRole.assistant,
        text: '',
        parts: [
          _signIn('waiting'),
          _signIn('expired', status: 'expired'),
        ],
      ),
    ],
    onSignIn: onSignIn,
    onSend: (text) async {
      asked?.add(text);
      return 'On it.';
    },
  );
  addTearDown(controller.dispose);
  return controller;
}

AIToolCallPart _shownCall(AgentSessionController controller, String callId) =>
    controller.messages.value.first.parts.singleWhere((part) => part.id == callId).toolCall!;

// A kept conversation whose agent's newest reply waits for the person to sign in.
Future<AgentSessionController> _liveSignIn(FakeTestRouter router, StreamAgents agents) async {
  router.conversationId = 'messaging:agent-s1';
  final chat = await FakeChat.use(agents, router, cid: 'messaging:agent-s1');
  addTearDown(chat.dispose);
  final controller = AgentSessionController.create(
    createSession: agents.chat,
    onSignIn: (_) async => true,
  );
  addTearDown(() async {
    await controller.close();
    controller.dispose();
  });
  await controller.open();
  await waitUntil(() => controller.session?.isConnected.value ?? false);
  chat.receive(
    'r1',
    '',
    userId: 'a1',
    fromAgent: true,
    attachments: [
      (
        type: 'ai_tool_call',
        id: 'c1',
        data: const {
          'name': 'linear__list_issues',
          'status': 'awaiting_authorization',
          'authorization': {'title': 'Connect Linear', 'url': _page},
        },
      ),
    ],
  );
  await waitUntil(() => controller.messages.value.isNotEmpty);
  return controller;
}
