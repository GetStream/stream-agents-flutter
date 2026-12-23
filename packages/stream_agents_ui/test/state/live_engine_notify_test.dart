import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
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
}
