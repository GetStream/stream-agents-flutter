import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/state/session_connection_state.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/fake_router.dart';
import '../support/live_engine.dart';
import '../support/turn_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('another session takes the place of one whose socket stopped for good', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.open();
    await stopSocket(router, state);

    await engine.retry();

    expect(state.session.value?.id, 's2');
    expect(state.connection.value, const SessionConnectionReady());
  });

  test('a session that carries the conversation on keeps the wait for a reply', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(
      () => agents.sessions.attach('s1', start: false),
    );
    await engine.send(question);
    await stopSocket(router, state);

    await engine.retry();

    expect(state.status.value, const ThinkingStatusThinking());
  });

  test('a session that starts another conversation drops the wait for a reply', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.send(question);
    await stopSocket(router, state);

    await engine.retry();

    expect(state.status.value, const ThinkingStatusIdle());
  });

  test('a session that carries the conversation on does not end the one it replaces', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(
      () => agents.sessions.attach('s1', start: false),
    );
    await engine.open();
    await stopSocket(router, state);

    await engine.retry();
    await pumpEventQueue();

    expect(router.arrived, isNot(contains('POST /v1/agents/sessions/s1/stop')));
  });

  test('a session that starts another conversation ends the one it replaces', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.open();
    await stopSocket(router, state);

    await engine.retry();
    await waitUntil(() => router.arrived.contains('POST /v1/agents/sessions/s1/stop'));

    expect(state.session.value?.id, 's2');
  });
}
