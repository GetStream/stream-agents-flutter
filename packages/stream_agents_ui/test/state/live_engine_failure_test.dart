import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/fake_router.dart';
import '../support/live_engine.dart';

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
                .having((error) => error.code, 'code', 'rate_limit_exceeded')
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
}

const _rateLimited = {
  'type': 'error',
  'context': 'llm',
  'code': 'rate_limit_exceeded',
  'error': 'too many requests',
};
