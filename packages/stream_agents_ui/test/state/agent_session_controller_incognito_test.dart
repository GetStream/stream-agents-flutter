import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a question the router refuses stays on screen, waiting to be sent', () async {
    final (:router, :controller) = await _openIncognito();
    router.failResponses = 400;

    await _ask(controller, 'Where is my order?');

    expect(_questions(controller), ['Where is my order?']);
    expect(controller.pendingMessage.value, isNotNull);
    expect(controller.status.value, isA<ThinkingStatusError>());
  });

  test('a question that never left the device stays on screen, waiting to be sent', () async {
    final (:router, :controller) = await _openIncognito();
    await router.goAway();
    // A request on the connection that was cut would count as sent.
    await waitUntil(() => !controller.session!.isConnected.value);

    await _ask(controller, 'Where is my order?');

    expect(_questions(controller), ['Where is my order?']);
    expect(controller.pendingMessage.value, isNotNull);
    expect(controller.status.value, isA<ThinkingStatusError>());
  });

  test('Retry of a refused question sends it once and shows it once', () async {
    final (:router, :controller) = await _openIncognito();
    router.failResponses = 400;
    await _ask(controller, 'Where is my order?');

    router.failResponses = null;
    await _retry(controller);

    expect(router.asked, hasLength(1));
    expect(_questions(controller), ['Where is my order?']);
  });

  test('Dismiss takes a refused question away', () async {
    final (:router, :controller) = await _openIncognito();
    router.failResponses = 400;
    await _ask(controller, 'Where is my order?');

    controller.clearError();
    await pumpEventQueue();

    expect(_questions(controller), isEmpty);
    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('the wait for the answer to a photo ends once the agent has answered', () async {
    final (:router, :controller) = await _openIncognito();
    await _ask(controller, 'Where is my order?');
    await _answer(router, controller, turnId: 't1');

    await controller.createResponse('', attachments: [_photo]);
    await _answer(router, controller, turnId: 't2');

    expect(router.asked, hasLength(2));
    expect(controller.status.value, const ThinkingStatusIdle());
  });
}

// An open conversation with no channel.
Future<({FakeTestRouter router, AgentSessionController controller})> _openIncognito() async {
  final router = await FakeTestRouter.start();
  addTearDown(router.close);
  final agents = StreamAgents(url: router.url, customerId: 'acme')
    ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
  addTearDown(agents.close);
  final controller = AgentSessionController.create(createSession: agents.chat);
  addTearDown(() async {
    await controller.close();
    controller.dispose();
  });
  await controller.open();
  return (router: router, controller: controller);
}

Future<void> _ask(AgentSessionController controller, String question) async {
  await controller.createResponse(question);
  await pumpEventQueue();
}

Future<void> _retry(AgentSessionController controller) async {
  await controller.retry();
  await pumpEventQueue();
}

// Has the agent write a whole answer, and waits until the session has heard it.
Future<void> _answer(
  FakeTestRouter router,
  AgentSessionController controller, {
  required String turnId,
}) async {
  var heard = false;
  controller.session!.on(AgentEventKind.responded, (_) => heard = true);
  router.latestSocket
    ..send({'type': 'responding', 'turn_id': turnId})
    ..send({'type': 'response_delta', 'turn_id': turnId, 'text': 'It arrives tomorrow.'})
    ..send({'type': 'responded', 'turn_id': turnId, 'text': 'It arrives tomorrow.'});
  await waitUntil(() => heard);
  await pumpEventQueue();
}

final _photo = ComposerAttachment.fromBytes(
  bytes: base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  ),
  name: 'receipt.png',
  mimeType: 'image/png',
);

// Every question on screen: the ones in the conversation, then the one waiting to be sent.
List<String> _questions(AgentSessionController controller) => [
  for (final message in controller.messages.value)
    if (message.role == MessageRole.user) message.text,
  ?controller.pendingMessage.value?.text,
];
