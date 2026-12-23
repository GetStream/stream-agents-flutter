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
  final agents = StreamAgents(url: router.url, customerId: 'acme')
    ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
  addTearDown(agents.close);
  final chat = await FakeChat.use(agents, router.url, cid: cid);
  addTearDown(chat.dispose);
  final controller = AgentSessionController.create(createSession: agents.chat);
  addTearDown(() async {
    await controller.close();
    controller.dispose();
  });
  await controller.open();
  return (router: router, chat: chat, controller: controller);
}

List<String> _page(String prefix) => [for (var i = 0; i < 30; i++) '$prefix$i'];
