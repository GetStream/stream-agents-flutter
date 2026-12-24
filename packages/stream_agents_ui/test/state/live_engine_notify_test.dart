import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/agent_session_state.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/live_engine.dart';
import '../support/turn_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('an event that changes nothing shown tells no listener', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    final session = await engine.open();
    await pumpEventQueue();
    var told = 0;
    state.addListener(() => told += 1);

    router.latestSocket.send({'type': 'error', 'context': 'stt', 'error': 'provider 500'});
    await hears(session, AgentEventKind.error);

    expect(told, 0);
  });

  test('the session shows as ready in one update, which has the session', () async {
    final (router: _, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    final sessions = <AgentSession?>[];
    state.addListener(() {
      if (state.connection.value is SessionConnectionReady) sessions.add(state.session.value);
    });

    final session = await engine.open();

    expect(sessions, [same(session)]);
  });

  test('a session that stops tells listeners also without the deprecated values', () async {
    final (:router, :agents) = await startRouter();
    late final AgentSessionState state;
    var told = 0;
    void count() => told += 1;
    final live = liveEngine(() async {
      final session = await agents.chat();
      // Hears of the failure before the engine does, and sets the values that go in 1.0.0, so that
      // they aren't what tells.
      final subscription = session.failure.stream.listen((failure) {
        if (failure == null) return;
        state
          ..update(isConnected: false, error: failure)
          ..addListener(count);
      });
      addTearDown(subscription.cancel);
      return session;
    });
    state = live.state;
    await live.engine.open();

    await stopSocket(router, state);
    await pumpEventQueue();

    expect(told, isPositive);
  });

  test('what listens to the connection reads the status of a question that waited', () async {
    final (router: _, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    final statuses = <ThinkingStatus>[];
    state.connection.addListener(() {
      if (state.connection.value is SessionConnectionReady) statuses.add(state.status.value);
    });

    await engine.send(question);

    expect(statuses, [const ThinkingStatusThinking()]);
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
}
