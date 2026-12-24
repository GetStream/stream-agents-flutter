// ignore_for_file: deprecated_member_use_from_same_package, tested until they go in 1.0.0.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/fake_router.dart';
import '../support/live_engine.dart';
import '../support/turn_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('the agent failing to answer shows why', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.open();

    router.latestSocket.send(_rateLimited);
    await waitUntil(() => state.status.value is ThinkingStatusError);

    expect(
      state.status.value,
      isA<ThinkingStatusError>()
          .having((status) => status.message, 'message', 'too many requests')
          .having(
            (status) => status.cause,
            'cause',
            isA<ReportedException>()
                .having((error) => error.code, 'code', 'rate_limited')
                .having((error) => error.type, 'type', 'rate_limited')
                .having((error) => error.docUrl, 'docUrl', _docUrl)
                .having((error) => error.context, 'context', 'llm'),
          ),
    );
  });

  test('the agent failing again shows the latest failure even when it says the same', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.open();
    router.latestSocket.send(_rateLimited);
    await waitUntil(() => state.status.value is ThinkingStatusError);
    final first = state.status.value;

    router.latestSocket.send({..._rateLimited, 'context': 'sts'});
    await waitUntil(() => !identical(state.status.value, first));

    expect(
      state.status.value,
      isA<ThinkingStatusError>().having(
        (status) => status.cause,
        'cause',
        isA<ReportedException>().having((error) => error.context, 'context', 'sts'),
      ),
    );
  });

  test('a speech-to-text error is not the agent failing to answer', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    final session = await engine.open();

    router.latestSocket.send({..._rateLimited, 'context': 'stt'});
    await hears(session, AgentEventKind.error);

    expect(state.status.value, const ThinkingStatusIdle());
  });

  test('the agent answering again clears its failure to answer', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    final session = await engine.open();
    router.latestSocket.send(_rateLimited);
    await waitUntil(() => state.status.value is ThinkingStatusError);

    router.latestSocket.send({'type': 'responding', 'turn_id': 't2'});
    await hears(session, AgentEventKind.responding);

    expect(state.status.value.isBusy, isTrue);
  });

  test('Retry dismisses the agent failing to answer and asks nothing', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.open();
    router.latestSocket.send(_rateLimited);
    await waitUntil(() => state.status.value is ThinkingStatusError);

    await engine.retry();

    expect(state.status.value, const ThinkingStatusIdle());
    expect(router.asked, isEmpty);
  });

  test('a question whose photos cannot be read names them', () async {
    final (router: _, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);

    await engine.send(AIRequestContext(text: 'What is this?', attachments: [unreadablePhoto]));

    expect(
      state.status.value,
      isA<ThinkingStatusError>().having(
        (status) => status.cause,
        'cause',
        isA<UnreadablePhotosException>().having((error) => error.names, 'names', ['cat.jpg']),
      ),
    );
  });

  test('a failure to open for want of a network shows as offline', () async {
    final (:engine, :state, returned: _) = liveEngine(
      () async => throw const TransportException('failed host lookup'),
    );

    await expectLater(engine.open(), throwsA(isA<TransportException>()));

    expect(state.isOffline.value, isTrue);
    expect(
      state.connection.value,
      isA<SessionConnectionFailed>().having((failed) => failed.isOffline, 'isOffline', isTrue),
    );
  });

  test('a socket that stopped for good leaves the connection ready', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.open();

    await stopSocket(router, state);
    await pumpEventQueue();

    expect(state.connection.value, const SessionConnectionReady());
    expect(state.isReconnecting.value, isFalse);
  });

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

  test('activity is an error once the agent failed to answer', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.send(question);

    router.latestSocket.send({'type': 'error', 'context': 'llm', 'error': 'provider 500'});
    await waitUntil(() => state.error.value != null);

    expect(state.activity.value?.state, AIAgentActivityState.error);
  });

  test("error is why the session's socket stopped for good", () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    final session = await engine.open();

    await stopSocket(router, state);
    await pumpEventQueue();

    expect(state.error.value, allOf(isNotNull, same(session.failure.value)));
  });
}

const _docUrl = 'https://getstream.io/agents/docs/api/errors/#rate_limited';

const _rateLimited = {
  'type': 'error',
  'context': 'llm',
  'code': 'rate_limited',
  'error_type': 'rate_limited',
  'doc_url': _docUrl,
  'error': 'too many requests',
};
