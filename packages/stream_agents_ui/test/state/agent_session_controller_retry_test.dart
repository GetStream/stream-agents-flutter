// ignore_for_file: deprecated_member_use_from_same_package, tested until they go in 1.0.0.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/fake_router.dart';
import '../support/fake_stream_chat.dart';
import '../support/live_engine.dart';
import '../support/session_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('retryOpen of an open session leaves it as it is', () async {
    final (:router, :agents) = await startRouter();
    await keepConversation(router, agents);
    final controller = sessionController(agents.chat);
    await controller.open();
    final states = <SessionConnectionState>[];
    controller.connection.addListener(() => states.add(controller.connection.value));
    final queries = router.queried.length;

    await controller.retryOpen();

    expect(states, isEmpty);
    expect(router.queried, hasLength(queries));
  });

  test('Retry called while one runs opens the session once', () async {
    final (:router, :agents) = await startRouter();
    final controller = sessionController(agents.chat);
    await controller.open();
    await stopSocketOf(controller, router);

    await Future.wait([controller.retry(), controller.retry()]);

    expect(router.createdBodies, hasLength(2));
  });

  test('Retry twice at once sends a refused question once', () async {
    final (:router, :agents) = await startRouter();
    router.failResponses = 500;
    final controller = sessionController(agents.chat);
    await controller.createResponse('Where is my order?');
    router.failResponses = null;

    await Future.wait([controller.retry(), controller.retry()]);

    expect(questionsOf(router), ['Where is my order?']);
  });

  test('Retry sends a question that failed while another Retry waits for the chat', () async {
    final (:controller, :router) = await _losesItsChat();
    final waiting = controller.retry();
    router.failResponses = 500;
    await controller.createResponse('Where is my order?');
    router.failResponses = null;

    await controller.retry();

    expect(questionsOf(router), ['Where is my order?']);
    router.queryGate!.complete();
    await waiting;
  });

  test('Retry sends a question that was on its way as another Retry began', () async {
    final (:controller, :router) = await _losesItsChat();
    final refused = router.responseGate = Completer<void>();
    final asking = controller.createResponse('Where is my order?');
    await waitUntil(() => router.asked.isNotEmpty);
    final waiting = controller.retry();
    refused.completeError('refused');
    await asking;
    router.responseGate = null;

    await controller.retry();

    expect(questionsOf(router), ['Where is my order?', 'Where is my order?']);
    router.queryGate!.complete();
    await waiting;
  });

  test('Retry sends a question that failed after an earlier Retry was stopped', () async {
    final (:router, :agents) = await startRouter();
    router.failResponses = 500;
    final controller = sessionController(agents.chat);
    await controller.createResponse('Where is my order?');
    final posted = router.responseGate = Completer<void>();
    router.failResponses = null;
    final stopped = controller.retry();
    await waitUntil(() => router.asked.isNotEmpty);
    await controller.interrupt();
    router
      ..responseGate = null
      ..failResponses = 500;
    await controller.createResponse('And my refund?');
    router.failResponses = null;

    await controller.retry();

    expect(questionsOf(router), ['Where is my order?', 'And my refund?']);
    posted.complete();
    await stopped;
  });

  test('retryOpen opens again after a failure to open', () async {
    final (:router, :agents) = await startRouter();
    router.failGet = true;
    final controller = sessionController(() => agents.sessions.attach('s1', start: false));
    await expectLater(controller.open(), throwsA(isA<RouterException>()));
    router.failGet = false;

    await controller.retryOpen();

    expect(controller.connection.value, const SessionConnectionReady());
  });

  test('retryOpen shows another failure to open in error rather than throwing', () async {
    final controller = sessionController(
      () async => throw const RouterException(503, 'unavailable'),
    );

    await controller.retryOpen();

    expect(controller.error.value, isA<RouterException>());
  });
}

// An open conversation whose chat Stream refused, and doesn't answer about until the router's
// `queryGate` completes.
Future<({AgentSessionController controller, FakeTestRouter router})> _losesItsChat() async {
  final (:router, :agents) = await startRouter();
  final chat = await keepConversation(
    router,
    agents,
    answersNext: const [ChatAnswer.refuse(code: 43, status: 401)],
  );
  final controller = sessionController(agents.chat);
  await controller.open();
  chat.server.drop();
  await waitUntil(
    () => controller.connection.value is SessionConnectionFailed,
    timeout: const Duration(seconds: 15),
  );
  router.queryGate = Completer<void>();
  return (controller: controller, router: router);
}
