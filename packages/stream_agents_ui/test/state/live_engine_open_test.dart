import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/session_connection_state.dart';

import '../support/fake_router.dart';
import '../support/live_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('opening shows Connecting, then Ready', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    final states = <SessionConnectionState>[];
    state.connection.addListener(() => states.add(state.connection.value));

    await engine.open();

    expect(states, const [SessionConnectionConnecting(), SessionConnectionReady()]);
  });

  test('the session shows as soon as it is made', () async {
    final (:router, :agents) = await startRouter();
    await keepConversation(router, agents);
    router.queryGate = Completer<void>();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);

    final opening = engine.open();
    await waitUntil(() => router.queried.isNotEmpty);

    expect(state.session.value?.id, 's1');
    expect(state.connection.value, const SessionConnectionConnecting());
    router.queryGate!.complete();
    await opening;
  });

  test('opening twice at once makes one session', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, state: _, returned: _) = liveEngine(agents.chat);

    final sessions = await Future.wait([engine.open(), engine.open()]);

    expect(sessions.first, same(sessions.last));
    expect(router.createdBodies, hasLength(1));
  });

  test('opening again as Connecting shows makes one session', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    late final Future<AgentSession> again;
    state.connection.addListener(() {
      if (state.connection.value is SessionConnectionConnecting) again = engine.open();
    });

    final session = await engine.open();

    expect(await again, same(session));
    expect(router.createdBodies, hasLength(1));
  });

  test('opening an open session returns it', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, state: _, returned: _) = liveEngine(agents.chat);
    final session = await engine.open();

    expect(await engine.open(), same(session));
  });

  test('the history shows while the socket still opens', () async {
    final (:router, :agents) = await startRouter();
    await keepConversation(router, agents);
    router
      ..page = ['m1']
      ..socketGate = Completer<void>();
    final (:engine, :state, returned: _) = liveEngine(
      () => agents.sessions.attach('s1', start: false),
    );

    final opening = engine.open();
    await waitUntil(() => state.messages.value.isNotEmpty);

    expect(state.connection.value, const SessionConnectionConnecting());
    router.socketGate!.complete();
    await opening;
  });

  test('a session that cannot be made fails to open', () async {
    final (:engine, :state, returned: _) = liveEngine(
      () async => throw const RouterException(503, 'unavailable'),
    );

    await expectLater(engine.open(), throwsA(isA<RouterException>()));

    expect(state.connection.value, isA<SessionConnectionFailed>());
    expect(state.error.value, isA<RouterException>());
  });

  test('a bug in createSession fails to open and is reported', () async {
    final reported = <Object>[];
    final onError = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = onError);
    final (:engine, :state, returned: _) = liveEngine(
      () async => throw StateError('no agent chosen'),
    );

    await expectLater(engine.open(), throwsStateError);

    expect(state.connection.value, isA<SessionConnectionFailed>());
    expect(reported, [isA<StateError>()]);
  });

  test('a session that cannot be made is not reported as a bug', () async {
    final reported = <Object>[];
    final onError = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = onError);
    final (:engine, state: _, returned: _) = liveEngine(
      () async => throw const RouterException(503, 'unavailable'),
    );

    await expectLater(engine.open(), throwsA(isA<RouterException>()));

    expect(reported, isEmpty);
  });

  test('a closed engine opens nothing', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, state: _, returned: _) = liveEngine(agents.chat);
    await engine.close(null);

    await expectLater(engine.open(), throwsA(isA<AIConversationCancelledException>()));

    expect(router.createdBodies, isEmpty);
  });

  test('a socket that drops shows as reconnecting until it is back', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.open();
    router.socketGate = Completer<void>();

    await router.latestSocket.drop();
    await waitUntil(() => state.isReconnecting.value);
    router.socketGate!.complete();
    await waitUntil(() => !state.isReconnecting.value);

    expect(state.connection.value, const SessionConnectionReady());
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

  test('opening sets the id of the session and whether it is connected', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);

    await engine.open();

    expect(state.activeSessionId.value, 's1');
    expect(state.isConnected.value, isTrue);
  });
}
