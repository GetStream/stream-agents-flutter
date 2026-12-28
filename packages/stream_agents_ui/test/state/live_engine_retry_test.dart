import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/session_connection_state.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/live_engine.dart';
import '../support/turn_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('Retry sends a question the router refused again', () async {
    final (:router, :agents) = await startRouter();
    await keepConversation(router, agents);
    router.failResponses = 500;
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.send(question);
    router.failResponses = null;

    await engine.retry();

    expect(questionsOf(router), [question.text]);
    expect(state.status.value, const ThinkingStatusThinking());
  });

  test('Retry of a question whose photos cannot be read gives it back without them', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, :returned) = liveEngine(agents.chat);
    await engine.send(AIRequestContext(text: 'What is this?', attachments: [unreadablePhoto]));

    await engine.retry();

    expect(returned.single.without, [unreadablePhoto]);
    expect(state.pendingMessage.value, isNull);
  });

  test('Retry of a failure to open opens again', () async {
    final (:router, :agents) = await startRouter();
    router.failGet = true;
    final (:engine, :state, returned: _) = liveEngine(
      () => agents.sessions.attach('s1', start: false),
    );
    await expectLater(engine.open(), throwsA(isA<RouterException>()));
    router.failGet = false;

    await engine.retry();

    expect(state.connection.value, const SessionConnectionReady());
  });

  test('Retry of a session whose socket could not open keeps the session', () async {
    final (:router, :agents) = await startRouter();
    router.refuseSockets = true;
    final (:engine, :state, returned: _) = liveEngine(
      () => agents.sessions.attach('s1', start: false),
    );
    await expectLater(engine.open(), throwsA(isA<AgentsException>()));
    final session = state.session.value;
    router.refuseSockets = false;

    await engine.retry();

    expect(state.session.value, allOf(isNotNull, same(session)));
    expect(state.connection.value, const SessionConnectionReady());
  });

  test('Retry of a stopped session opens it after a failed Retry was dismissed', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.open();
    await stopSocket(router, state);
    router.refuseSockets = true;
    await engine.retry();
    engine.clearError();
    router.refuseSockets = false;

    await engine.retry();

    expect(state.connection.value, const SessionConnectionReady());
  });

  test('Retry of a stopped session sends the question that failed to send once', () async {
    final (:router, :agents) = await startRouter();
    await keepConversation(router, agents);
    router.failResponses = 500;
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.send(question);
    await stopSocket(router, state);
    router.failResponses = null;

    await engine.retry();

    expect(questionsOf(router), [question.text]);
  });

  test('Retry of a failure to open sends the question that waited', () async {
    final (:router, :agents) = await startRouter();
    router.failGet = true;
    final (:engine, state: _, returned: _) = liveEngine(
      () => agents.sessions.attach('s1', start: false),
    );
    await engine.send(question);
    router.failGet = false;

    await engine.retry();

    expect(questionsOf(router), [question.text]);
  });

  test('Retry of a stopped session does not send a question dismissed meanwhile', () async {
    final (:router, :agents) = await startRouter();
    await keepConversation(router, agents);
    router.failResponses = 500;
    final again = Completer<void>();
    var made = 0;
    final (:engine, :state, returned: _) = liveEngine(() async {
      if (++made == 2) await again.future;
      return agents.chat();
    });
    await engine.send(question);
    await stopSocket(router, state);
    router.failResponses = null;

    final retrying = engine.retry();
    engine.clearError();
    again.complete();
    await retrying;

    expect(state.connection.value, const SessionConnectionReady());
    expect(questionsOf(router), isEmpty);
  });

  test('Retry loads older messages that failed to load', () async {
    final (:router, :agents) = await startRouter();
    await keepConversation(router, agents);
    router.page = [for (var i = 0; i < 30; i++) 'm$i'];
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.open();
    router.failQuery = true;
    await engine.loadOlderMessages();
    final failed = state.status.value;
    router.failQuery = false;
    final queries = router.queried.length;

    await engine.retry();

    expect(failed, isA<ThinkingStatusError>());
    expect(state.status.value, const ThinkingStatusIdle());
    expect(router.queried, hasLength(queries + 1));
  });

  test('Dismiss leaves a failure to open', () async {
    final (:engine, :state, returned: _) = liveEngine(
      () async => throw const RouterException(503, 'unavailable'),
    );
    await expectLater(engine.open(), throwsA(isA<RouterException>()));

    engine.clearError();

    expect(state.connection.value, isA<SessionConnectionFailed>());
  });

  test('Dismiss takes back a question the router refused', () async {
    final (:router, :agents) = await startRouter();
    await keepConversation(router, agents);
    router.failResponses = 500;
    final (:engine, :state, :returned) = liveEngine(agents.chat);
    await engine.send(question);
    final failed = state.error.value;

    engine.clearError();

    expect(state.pendingMessage.value, isNull);
    expect(returned, isEmpty);
    expect(failed, isA<RouterException>());
    expect(state.error.value, isNull);
  });
}
