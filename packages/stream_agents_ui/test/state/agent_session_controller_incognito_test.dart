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

  test('a question that may have been answered shows once with its error', () async {
    final (:router, :controller) = await _openIncognito();
    router.failResponses = 500;

    await _ask(controller, 'Where is my order?');

    expect(_questions(controller), ['Where is my order?']);
    expect(controller.status.value, isA<ThinkingStatusError>());
  });

  test('a question that may have been answered shows once after Retry', () async {
    final (:router, :controller) = await _openIncognito();
    router.failResponses = 500;
    await _ask(controller, 'Where is my order?');

    router.failResponses = null;
    await _retry(controller);

    expect(router.asked, hasLength(1));
    expect(_questions(controller), ['Where is my order?']);
  });

  test('a question that may have been answered shows once after a second Retry', () async {
    final (:router, :controller) = await _openIncognito();
    router.failResponses = 500;
    await _ask(controller, 'Where is my order?');
    await _retry(controller);

    await _retry(controller);

    expect(_questions(controller), ['Where is my order?']);
  });

  test('a question never shows twice while Retry asks it again', () async {
    final (:router, :controller) = await _openIncognito();
    router.failResponses = 500;
    await _ask(controller, 'Where is my order?');
    final shown = <int>{};
    controller.addListener(() => shown.add(_questions(controller).length));

    await _retry(controller);

    expect(shown, {1});
  });

  test('Dismiss keeps a question that may have been answered', () async {
    final (:router, :controller) = await _openIncognito();
    router.failResponses = 500;
    await _ask(controller, 'Where is my order?');

    controller.clearError();
    await pumpEventQueue();

    expect(_questions(controller), ['Where is my order?']);
    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('Retry keeps an earlier question with the same words', () async {
    final (:router, :controller) = await _openIncognito();
    await _ask(controller, 'And now?');
    router.failResponses = 500;
    await _ask(controller, 'And now?');
    final earlier = controller.messages.value.first.id;

    router.failResponses = null;
    await _retry(controller);

    expect(_questions(controller), ['And now?', 'And now?']);
    expect(controller.messages.value.first.id, earlier);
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

// Every question on screen: the ones in the conversation, then the one waiting to be sent.
List<String> _questions(AgentSessionController controller) => [
  for (final message in controller.messages.value)
    if (message.role == MessageRole.user) message.text,
  ?controller.pendingMessage.value?.text,
];
