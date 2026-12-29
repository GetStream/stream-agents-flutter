// ignore_for_file: deprecated_member_use_from_same_package, tested until they go in 1.0.0.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/fake_chat.dart';
import '../support/fake_router.dart';
import '../support/live_engine.dart';
import '../support/session_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a question asked after one stopped while the session opened stays waiting', () async {
    final (:router, :controller) = await _askAgainWhileOpening();
    router.responseGate = Completer<void>();

    router.socketGate!.complete();
    await waitUntil(() => router.asked.isNotEmpty);

    expect(controller.pendingMessage.value?.text, 'And my refund?');
    expect(controller.status.value, const ThinkingStatusThinking());
    router.responseGate!.complete();
  });

  test('a question asked after a stopped one is never Idle before it fails to open', () async {
    final (:router, :controller) = await _askAgainWhileOpening();
    final statuses = <ThinkingStatus>[];
    controller.status.addListener(() => statuses.add(controller.status.value));

    router
      ..refuseSockets = true
      ..socketGate!.complete();
    await waitUntil(() => controller.status.value is ThinkingStatusError);

    expect(statuses, [isA<ThinkingStatusError>()]);
  });

  test('a question asked after one stopped while it was posted stays waiting', () async {
    final (:router, :controller, :first, :second) = await _askAgainWhilePosting();

    first.gate.complete();
    await first.asking;

    expect(controller.pendingMessage.value?.text, 'And my refund?');
    expect(controller.status.value, const ThinkingStatusThinking());
    second.gate.complete();
  });

  test('a question asked after one stopped while it was posted is not interrupted', () async {
    final (:router, :controller, :first, :second) = await _askAgainWhilePosting();

    first.gate.complete();
    await first.asking;
    second.gate.complete();
    await second.asking;
    // Commands arrive in order, so an interrupt sent before this one is here too.
    controller.session!.declineLogin('last');
    await waitUntil(() => router.commands.any((c) => c['type'] != 'interrupt'));

    expect(router.commands.where((c) => c['type'] == 'interrupt'), hasLength(1));
  });

  test('a question stays waiting when an earlier one is refused', () async {
    final (:router, :controller) = await _startKeptConversation();
    await controller.open();
    final first = await _post(router, controller, 'Where is my order?');
    final second = await _post(router, controller, 'And my refund?');

    first.gate.completeError('refused');
    await first.asking;

    expect(controller.pendingMessage.value?.text, 'And my refund?');
    expect(controller.status.value, const ThinkingStatusThinking());
    second.gate.complete();
  });

  test("a question stays waiting when an earlier one's photos could not be read", () async {
    final (:router, :controller) = await _startKeptConversation();
    await controller.open();
    final photo = Completer<Uint8List>();
    final first = controller.createResponse(
      'What is this?',
      attachments: [ComposerAttachment.fromLoader(name: 'cat.jpg', readBytes: () => photo.future)],
    );
    final second = await _post(router, controller, 'And my refund?');

    photo.completeError('unreadable');
    await first;

    expect(controller.pendingMessage.value?.text, 'And my refund?');
    expect(controller.status.value, const ThinkingStatusThinking());
    second.gate.complete();
  });

  test('stop ends the wait for a reply', () async {
    final (router: _, :agents) = await startRouter();
    final controller = sessionController(agents.chat);
    await controller.createResponse('Where is my order?');

    await controller.stop();

    expect(controller.status.value, const ThinkingStatusIdle());
  });
}

// A question stopped while the session opens, and another asked before it is open.
Future<({FakeTestRouter router, AgentSessionController controller})> _askAgainWhileOpening() async {
  final (:router, :controller) = await _startKeptConversation();
  router.socketGate = Completer<void>();
  unawaited(controller.createResponse('Where is my order?'));
  await controller.interrupt();
  unawaited(controller.createResponse('And my refund?'));
  return (router: router, controller: controller);
}

// A question, and what holds the router's answer to it.
typedef _Asked = ({Future<void> asking, Completer<void> gate});

// A question stopped while it is posted, and another posted meanwhile.
Future<({FakeTestRouter router, AgentSessionController controller, _Asked first, _Asked second})>
_askAgainWhilePosting() async {
  final (:router, :controller) = await _startKeptConversation();
  await controller.open();
  final first = await _post(router, controller, 'Where is my order?');
  await controller.interrupt();
  final second = await _post(router, controller, 'And my refund?');
  return (router: router, controller: controller, first: first, second: second);
}

Future<_Asked> _post(FakeTestRouter router, AgentSessionController controller, String text) async {
  final gate = router.responseGate = Completer<void>();
  final asking = controller.createResponse(text);
  await waitUntil(() => router.asked.any((question) => question['text'] == text));
  return (asking: asking, gate: gate);
}

// A new conversation kept in a channel, so a question waits until the channel shows it.
Future<({FakeTestRouter router, AgentSessionController controller})>
_startKeptConversation() async {
  const cid = 'messaging:agent-s1';
  final router = await FakeTestRouter.start();
  addTearDown(router.close);
  router.conversationId = cid;
  final agents = StreamAgents(url: router.url, customerId: 'acme', apiKey: 'key')
    ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
  addTearDown(agents.close);
  final chat = await FakeChat.use(agents, router, cid: cid);
  addTearDown(chat.dispose);
  final controller = AgentSessionController.create(
    createSession: agents.chat,
    startsImmediately: false,
  );
  addTearDown(() async {
    await controller.close();
    controller.dispose();
  });
  return (router: router, controller: controller);
}
