// Goes with the deprecated getters in 1.0.0.
// ignore_for_file: deprecated_member_use_from_same_package, the deprecated values are what this tests.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/session_connection_state.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/fake_router.dart';
import '../support/live_engine.dart';
import '../support/turn_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('error is the agent failing to answer while its skills still run', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.send(question);
    router.latestSocket
      ..send({'type': 'delegated', 'turn_id': 't1', 'task_id': 'k1', 'skill': 'web_search'})
      ..send({'type': 'error', 'turn_id': 't1', 'context': 'llm', 'error': 'provider 500'});

    await waitUntil(() => state.error.value != null);

    expect(state.error.value, isA<ReportedException>());
    expect(
      state.status.value,
      const ThinkingStatusThinking(skills: ['web_search'], isWorking: true),
    );
  });

  test('activity is thinking while a reply is written', () async {
    final (:router, :agents) = await startRouter();
    final live = liveEngine(agents.chat);

    await streamReply(router, live);

    expect(live.state.activity.value?.state, AIAgentActivityState.thinking);
  });

  test('activity is an error once the agent failed to answer', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.send(question);

    router.latestSocket.send({'type': 'error', 'context': 'llm', 'error': 'provider 500'});
    await waitUntil(() => state.error.value != null);

    expect(state.activity.value?.state, AIAgentActivityState.error);
  });

  test('activity names the skills the agent works with', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.send(question);

    router.latestSocket.send({
      'type': 'delegated',
      'turn_id': 't1',
      'task_id': 'k1',
      'skill': 'web_search',
    });
    await waitUntil(() => state.activity.value != null);

    expect(
      state.activity.value,
      const AIAgentActivity(
        state: AIAgentActivityState.checkingExternalSources,
        skills: ['web_search'],
      ),
    );
  });

  test('error is a failure to open', () async {
    final (:engine, :state, returned: _) = liveEngine(
      () async => throw const RouterException(503, 'unavailable'),
    );

    await expectLater(engine.open(), throwsA(isA<RouterException>()));

    expect(state.error.value, isA<RouterException>());
  });

  test("error is why the session's socket stopped for good", () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    final session = await engine.open();

    await stopSocket(router, state);
    await pumpEventQueue();

    expect(state.error.value, allOf(isNotNull, same(session.failure.value)));
  });

  test('error clears once a question that failed to send is dismissed', () async {
    final (:router, :agents) = await startRouter();
    router.failResponses = 500;
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.send(question);
    final failed = state.error.value;

    engine.clearError();

    expect(failed, isA<RouterException>());
    expect(state.error.value, isNull);
  });

  test('isOpening is true while the history shows and the socket still opens', () async {
    final (:router, :agents) = await startRouter();
    await keepConversation(router, agents);
    router
      ..page = ['m1']
      ..socketGate = Completer<void>();
    final (:engine, :state, returned: _) = liveEngine(
      () => agents.sessions.attach('s1', start: false),
    );
    final before = state.isOpening.value;

    final opening = engine.open();
    await waitUntil(() => state.messages.value.isNotEmpty);
    final meanwhile = state.isOpening.value;
    router.socketGate!.complete();
    await opening;

    expect((before, meanwhile, state.isOpening.value), (false, true, false));
  });

  test('retryOpen of an open session leaves it as it is', () async {
    final (:router, :agents) = await startRouter();
    await keepConversation(router, agents);
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.open();
    final states = <SessionConnectionState>[];
    state.connection.addListener(() => states.add(state.connection.value));
    final queries = router.queried.length;

    await engine.retryOpen();

    expect(states, isEmpty);
    expect(router.queried, hasLength(queries));
  });

  test('closing keeps the id of the session, no longer connected', () async {
    final (router: _, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.open();

    await engine.close(null);

    expect(state.activeSessionId.value, 's1');
    expect(state.isConnected.value, isFalse);
  });

  test('what listens to the connection reads the session as connected once ready', () async {
    final (router: _, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    final read = <(bool, String?)>[];
    state.connection.addListener(() {
      if (state.connection.value is SessionConnectionReady) {
        read.add((state.isConnected.value, state.activeSessionId.value));
      }
    });

    await engine.open();

    expect(read, [(true, 's1')]);
  });

  test('opening sets the id of the session and whether it is connected', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);

    await engine.open();

    expect(state.activeSessionId.value, 's1');
    expect(state.isConnected.value, isTrue);
  });
}
