import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/fake_chat.dart';
import '../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a question stays pending while older messages load before it shows', () async {
    final (:router, :chat, :controller) = await _openKeptConversation();
    await controller.createResponse('Where is my order?');

    router.page = _page('older');
    await controller.loadOlderMessages();
    await waitUntil(() => controller.messages.value.length != 30);

    expect(controller.messages.value, hasLength(60));
    expect(controller.pendingMessage.value?.text, 'Where is my order?');
  });

  test('a question shows once after another message was removed while it waited', () async {
    final (:router, :chat, :controller) = await _openKeptConversation();
    await controller.createResponse('Where is my order?');
    chat.remove('m5');
    await waitUntil(() => controller.messages.value.length == 29);

    chat.receive('q1', 'Where is my order?', userId: 'ada');
    await waitUntil(() => controller.messages.value.length == 30);

    expect(controller.pendingMessage.value, isNull);
  });

  test('a question stays pending when the newest message is deleted', () async {
    final (router: _, :chat, :controller) = await _openKeptConversation();
    await controller.createResponse('Where is my order?');

    chat.remove('m29');
    await waitUntil(() => controller.messages.value.length == 29);

    expect(controller.pendingMessage.value?.text, 'Where is my order?');
  });

  test('a question stays waiting while the history arrives before it is sent', () async {
    final (:router, :controller) = await _askWhileHistoryLoads();

    await _receiveHistory(router, controller);

    expect(controller.pendingMessage.value?.text, 'Where is my order?');
    expect(controller.status.value, const ThinkingStatusThinking());
    expect(router.asked, isEmpty);
  });

  test('a question asked before the history arrived shows with its error when it fails', () async {
    final (:router, :controller) = await _askWhileHistoryLoads();
    await _receiveHistory(router, controller);

    router
      ..failResponses = 500
      ..socketGate!.complete();
    await waitUntil(() => controller.status.value is ThinkingStatusError);

    expect(controller.pendingMessage.value?.text, 'Where is my order?');
  });
}

// A conversation kept in a channel, open with its latest page of 30 messages, `m0` to `m29`.
Future<({FakeTestRouter router, FakeChat chat, AgentSessionController controller})>
_openKeptConversation() async {
  const cid = 'messaging:agent-s1';
  final router = await FakeTestRouter.start();
  addTearDown(router.close);
  router
    ..conversationId = cid
    ..page = _page('m');
  final agents = StreamAgents(url: router.url, customerId: 'acme', apiKey: 'key')
    ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
  addTearDown(agents.close);
  final chat = await FakeChat.use(agents, router, cid: cid);
  addTearDown(chat.dispose);
  final controller = AgentSessionController.create(createSession: agents.chat);
  addTearDown(() async {
    await controller.close();
    controller.dispose();
  });
  await controller.open();
  return (router: router, chat: chat, controller: controller);
}

// A question asked in an existing conversation whose history and socket are still on their way.
Future<({FakeTestRouter router, AgentSessionController controller})> _askWhileHistoryLoads() async {
  const cid = 'messaging:agent-s1';
  final router = await FakeTestRouter.start();
  addTearDown(router.close);
  router
    ..conversationId = cid
    ..page = ['m0']
    ..pageFromAgent = true
    ..queryGate = Completer<void>()
    ..socketGate = Completer<void>();
  final agents = StreamAgents(url: router.url, customerId: 'acme', apiKey: 'key')
    ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
  addTearDown(agents.close);
  final chat = await FakeChat.use(agents, router, cid: cid);
  addTearDown(chat.dispose);
  final controller = AgentSessionController.create(
    createSession: () => agents.sessions.attach('s1', start: false),
  );
  addTearDown(() async {
    if (!router.socketGate!.isCompleted) router.socketGate!.complete();
    await controller.close();
    controller.dispose();
  });
  await waitUntil(() => router.queried.isNotEmpty);
  unawaited(controller.createResponse('Where is my order?'));
  await pumpEventQueue();
  return (router: router, controller: controller);
}

// The history, which ends in a reply of the agent's, while the socket still opens.
Future<void> _receiveHistory(FakeTestRouter router, AgentSessionController controller) async {
  router.queryGate!.complete();
  await waitUntil(() => controller.messages.value.isNotEmpty);
  await pumpEventQueue();
}

List<String> _page(String prefix) => [for (var i = 0; i < 30; i++) '$prefix$i'];
