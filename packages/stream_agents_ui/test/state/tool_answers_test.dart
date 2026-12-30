import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/fake_chat.dart';
import '../support/fake_router.dart';
import '../support/fake_stream_chat.dart';
import '../support/live_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('once signed in, connecting again or declining does nothing', () async {
    final (:controller, :pages, :router, chat: _) = await _asked('awaiting_authorization');
    pages.answer.complete(true);
    await controller.connectTool('c1', _page);

    await controller.connectTool('c1', _page);
    await controller.declineToolAuthorization('c1');
    await _settled();

    expect(pages.opened, 1);
    expect(commandsOf(router, 'tool_approval'), isEmpty);
    expect(controller.authorizationStateOf('c1'), const AIToolAuthorizationConnected());
  });

  test('once declined, declining again or connecting does nothing', () async {
    final (:controller, :pages, :router, chat: _) = await _asked('awaiting_authorization');
    await controller.declineToolAuthorization('c1');

    await controller.declineToolAuthorization('c1');
    await controller.connectTool('c1', _page);
    await _settled();

    expect(pages.opened, 0);
    expect(commandsOf(router, 'tool_approval'), hasLength(1));
    expect(controller.authorizationStateOf('c1'), const AIToolAuthorizationDeclined());
  });

  test('declining while the sign-in page is open does nothing', () async {
    final (:controller, :pages, :router, chat: _) = await _asked('awaiting_authorization');
    final connecting = controller.connectTool('c1', _page);

    await controller.declineToolAuthorization('c1');
    await _settled();
    pages.answer.complete(false);
    await connecting;

    expect(commandsOf(router, 'tool_approval'), isEmpty);
    expect(controller.authorizationStateOf('c1'), const AIToolAuthorizationIdle());
  });

  test('a declined sign-in the router ignores can be answered again', () async {
    final (:controller, :pages, :router, chat: _) = await _asked('awaiting_authorization');
    await controller.declineToolAuthorization('c1');

    router.latestSocket.send({'type': 'tool_approval_ignored', 'tool_call_id': 'c1'});

    await waitUntil(() => controller.authorizationStateOf('c1') == const AIToolAuthorizationIdle());
    pages.answer.complete(true);
    await controller.connectTool('c1', _page);
    expect(pages.opened, 1);
  });

  test('a call that waits for a second sign-in can be answered again', () async {
    final (:controller, :pages, router: _, :chat) = await _asked('awaiting_authorization');
    final connecting = controller.connectTool('c1', _page);
    // The router carries the call on before the page returns.
    _show(chat, 'running');
    await waitUntil(() => _call(controller).status == AIToolCallStatus.running);
    pages.answer.complete(true);
    await connecting;

    _show(chat, 'awaiting_authorization');
    await waitUntil(() => _call(controller).status == AIToolCallStatus.awaitingAuthorization);
    await controller.connectTool('c1', _page);

    expect(pages.opened, 2);
  });

  test('a decline sent only after the call went on leaves it unanswered', () async {
    final gate = Completer<void>();
    final (:controller, pages: _, :router, :chat) = await _asked(
      'awaiting_authorization',
      socketGate: gate,
    );
    final declining = controller.declineToolAuthorization('c1');
    _show(chat, 'running');
    await waitUntil(() => _call(controller).status == AIToolCallStatus.running);

    gate.complete();
    await declining;
    await waitUntil(() => commandsOf(router, 'tool_approval').isNotEmpty);

    expect(controller.authorizationStateOf('c1'), const AIToolAuthorizationIdle());
  });

  test('answering a sign-in again while its decline is on its way does nothing', () async {
    final gate = Completer<void>();
    final (:controller, :pages, router: _, chat: _) = await _asked(
      'awaiting_authorization',
      socketGate: gate,
    );
    final declining = controller.declineToolAuthorization('c1');

    unawaited(controller.connectTool('c1', _page));
    gate.complete();
    await declining;

    expect(pages.opened, 0);
    expect(controller.authorizationStateOf('c1'), const AIToolAuthorizationDeclined());
  });

  test('answering an approval again while the answer is on its way does nothing', () async {
    final gate = Completer<void>();
    final (:controller, pages: _, router: _, chat: _) = await _asked(
      'awaiting_approval',
      socketGate: gate,
    );
    final deciding = controller.decideTool('c1', allowed: true);

    unawaited(controller.decideTool('c1', allowed: false));

    expect(
      controller.approvalStateOf('c1'),
      const AIToolApprovalSending(AIToolApprovalDecision.allowed),
    );
    gate.complete();
    await deciding;
  });

  test('once allowed, declining an approval does nothing', () async {
    final (:controller, pages: _, :router, chat: _) = await _asked('awaiting_approval');
    await controller.decideTool('c1', allowed: true);

    await controller.decideTool('c1', allowed: false);
    await _settled();

    expect(commandsOf(router, 'tool_approval').single['allowed'], isTrue);
    expect(
      controller.approvalStateOf('c1'),
      const AIToolApprovalSent(AIToolApprovalDecision.allowed),
    );
  });

  test('an approval given only after the call went on leaves it unanswered', () async {
    final gate = Completer<void>();
    final (:controller, pages: _, router: _, :chat) = await _asked(
      'awaiting_approval',
      socketGate: gate,
    );
    final deciding = controller.decideTool('c1', allowed: true);
    _show(chat, 'running');
    await waitUntil(() => _call(controller).status == AIToolCallStatus.running);

    gate.complete();
    await deciding;

    expect(controller.approvalStateOf('c1'), const AIToolApprovalIdle());
  });

  test('a call that waits for a second approval shows as not answered', () async {
    final (:controller, pages: _, router: _, :chat) = await _asked('awaiting_approval');
    await controller.decideTool('c1', allowed: true);

    _show(chat, 'running');
    await waitUntil(() => _call(controller).status == AIToolCallStatus.running);
    _show(chat, 'awaiting_approval');
    await waitUntil(() => _call(controller).status == AIToolCallStatus.awaitingApproval);

    expect(controller.approvalStateOf('c1'), const AIToolApprovalIdle());
  });

  test('an approval the router ignored fails when answered again', () async {
    final (:controller, pages: _, :router, chat: _) = await _asked('awaiting_approval');
    await controller.decideTool('c1', allowed: false);
    router.latestSocket.send({'type': 'tool_approval_ignored', 'tool_call_id': 'c1'});
    await waitUntil(() => controller.approvalStateOf('c1') == const AIToolApprovalIdle());

    await controller.decideTool('c1', allowed: true);
    await _settled();

    expect(commandsOf(router, 'tool_approval'), hasLength(1));
    expect(controller.approvalStateOf('c1'), isA<AIToolApprovalFailed>());
  });
}

const _page = 'https://auth.example/linear';

// The sign-in pages opened, which all return [answer].
class _Pages {
  final answer = Completer<bool>();
  int opened = 0;

  Future<bool> open(String url) {
    opened++;
    return answer.future;
  }
}

// A conversation whose call c1 shows [status], such as waiting for the person to sign in.
//
// With a [socketGate], the session's socket opens only once that completes.
Future<({AgentSessionController controller, _Pages pages, FakeTestRouter router, FakeChat chat})>
_asked(String status, {Completer<void>? socketGate}) async {
  final (:router, :agents) = await startRouter();
  router.socketGate = socketGate;
  final chat = await keepConversation(router, agents);
  final pages = _Pages();
  final controller = AgentSessionController.create(
    createSession: socketGate == null
        ? agents.chat
        : () => agents.sessions.attach('s1', start: false),
    onSignIn: pages.open,
  );
  addTearDown(controller.dispose);
  if (socketGate == null) {
    await waitUntil(() => controller.connection.value is SessionConnectionReady);
  }
  // Sent again until the chat follows the conversation.
  await waitUntil(() {
    _show(chat, status, event: 'message.new');
    return controller.messages.value.isNotEmpty;
  });
  return (controller: controller, pages: pages, router: router, chat: chat);
}

void _show(FakeChat chat, String status, {String event = 'message.updated'}) => chat.server.send(
  chatEvent(
    event,
    chatMessage(
      'm1',
      custom: {'ai_generated': true},
      attachments: [
        {
          'type': 'ai_tool_call',
          'custom': {
            'id': 'c1',
            'name': 'linear__list_issues',
            'status': status,
            'approval': {'title': 'List your issues?'},
            'authorization': {'title': 'Connect Linear', 'url': _page},
          },
        },
      ],
    ),
    cid: cid,
  ),
);

AIToolCallPart _call(AgentSessionController controller) =>
    controller.messages.value.single.parts.single.toolCall!;

// Long enough for a command to reach the router.
Future<void> _settled() => Future<void>.delayed(const Duration(milliseconds: 100));
