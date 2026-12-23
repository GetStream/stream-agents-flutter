// Goes with the deprecated getters in 1.0.0.
// ignore_for_file: deprecated_member_use_from_same_package, the deprecated values are what this tests.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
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

  test('opening sets the id of the session and whether it is connected', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);

    await engine.open();

    expect(state.activeSessionId.value, 's1');
    expect(state.isConnected.value, isTrue);
  });
}
