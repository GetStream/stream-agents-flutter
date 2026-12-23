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

  test('closing ends the session', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, state: _, returned: _) = liveEngine(agents.chat);
    await engine.open();

    await engine.close(null);
    await waitUntil(() => commandsOf(router, 'close').isNotEmpty);

    expect(commandsOf(router, 'close'), hasLength(1));
  });

  test('closing detaches the session with closeOnDispose false', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, state: _, returned: _) = liveEngine(agents.chat, closeOnDispose: false);
    final session = await engine.open();

    await engine.close(null);
    await pumpEventQueue();

    expect(commandsOf(router, 'close'), isEmpty);
    expect(session.isConnected.value, isFalse);
  });

  test('closing ends the session only once what runs before it is done', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, state: _, returned: _) = liveEngine(agents.chat);
    final session = await engine.open();
    final leaving = Completer<void>();

    final closing = engine.close(() => leaving.future);
    await pumpEventQueue();
    final connectedMeanwhile = session.isConnected.value;
    leaving.complete();
    await closing;

    expect(connectedMeanwhile, isTrue);
    expect(session.isConnected.value, isFalse);
  });

  test('a session made after closing is ended', () async {
    final (:router, :agents) = await startRouter();
    final gate = Completer<void>();
    final (:engine, :state, returned: _) = liveEngine(() async {
      await gate.future;
      return agents.chat();
    });
    unawaited(engine.open().then<void>((_) {}, onError: (Object _) {}));

    final closing = engine.close(null);
    gate.complete();
    await closing;
    await waitUntil(() => commandsOf(router, 'close').isNotEmpty);

    expect(state.session.value, isNull);
  });

  test('closing as Connecting shows ends the session being made', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    late final Future<void> closing;
    state.connection.addListener(() {
      if (state.connection.value is SessionConnectionConnecting) closing = engine.close(null);
    });

    await expectLater(engine.open(), throwsA(isA<AIConversationCancelledException>()));
    await closing;
    await waitUntil(() => commandsOf(router, 'close').isNotEmpty);

    expect(commandsOf(router, 'close'), hasLength(1));
  });

  test('a session made after the state was disposed is ended', () async {
    final (:router, :agents) = await startRouter();
    final gate = Completer<void>();
    final (:engine, :state, returned: _) = liveEngine(() async {
      await gate.future;
      return agents.chat();
    });
    unawaited(engine.open().then<void>((_) {}, onError: (Object _) {}));
    state.dispose();

    final closing = engine.close(null);
    gate.complete();
    await closing;
    await waitUntil(() => commandsOf(router, 'close').isNotEmpty);

    expect(commandsOf(router, 'close'), hasLength(1));
  });

  test('closing clears the question and the status at once', () async {
    final (:router, :agents) = await startRouter();
    await keepConversation(router, agents);
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.send(question);
    final leaving = Completer<void>();

    final closing = engine.close(() => leaving.future);

    expect(state.pendingMessage.value, isNull);
    expect(state.status.value, const ThinkingStatusIdle());
    leaving.complete();
    await closing;
  });

  test('closing clears the tool calls once what runs before it is done', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.open();
    router.latestSocket
      ..send({'type': 'responding', 'turn_id': 't1'})
      ..send(toolCallStarted);
    await waitUntil(() => state.activeToolCalls.value.isNotEmpty);
    final leaving = Completer<void>();

    final closing = engine.close(() => leaving.future);
    final meanwhile = state.activeToolCalls.value;
    leaving.complete();
    await closing;

    expect(meanwhile, isNotEmpty);
    expect(state.activeToolCalls.value, isEmpty);
  });

  test('a reply written while closing does not show', () async {
    final (:router, :agents) = await startRouter();
    final live = liveEngine(agents.chat);
    await streamReply(router, live);
    final written = live.state.session.value!.conversation.stream.first;
    final leaving = Completer<void>();

    final closing = live.engine.close(() => leaving.future);
    router.latestSocket.send({'type': 'response_delta', 'turn_id': 't1', 'text': ' tomorrow'});
    await written;
    await pumpEventQueue();

    expect(live.state.messages.value.last.text, 'It arrives');
    expect(live.state.status.value, const ThinkingStatusIdle());
    leaving.complete();
    await closing;
  });

  test('a message of the conversation that comes while closing does not show', () async {
    final (:router, :agents) = await startRouter();
    final chat = await keepConversation(router, agents);
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.open();
    final leaving = Completer<void>();

    final closing = engine.close(() => leaving.future);
    chat.receive('r1', 'It arrives tomorrow.', userId: 'a1', fromAgent: true);
    await pumpEventQueue();

    expect(state.messages.value, isEmpty);
    leaving.complete();
    await closing;
  });

  test('the history of a session still opening does not show once closing', () async {
    final (:router, :agents) = await startRouter();
    await keepConversation(router, agents);
    router
      ..page = ['m1']
      ..queryGate = Completer<void>();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    unawaited(engine.open().then<void>((_) {}, onError: (Object _) {}));
    await waitUntil(() => router.queried.isNotEmpty);

    final closing = engine.close(null);
    router.queryGate!.complete();
    await closing;

    expect(state.messages.value, isEmpty);
  });

  test('older messages that fail to load while closing show no error', () async {
    final (:router, :agents) = await startRouter();
    final chat = await keepConversation(router, agents);
    router.page = [for (var i = 0; i < 30; i++) 'm$i'];
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.open();
    router.queryGate = Completer<void>();
    final queries = router.queried.length;
    final loading = engine.loadOlderMessages();
    await waitUntil(() => router.queried.length > queries);

    await engine.close(null);
    await chat.server.close();
    await loading;

    expect(state.status.value, const ThinkingStatusIdle());
    expect(state.error.value, isNull);
  });

  test('closing while the socket opens ends the session, never shown as Ready', () async {
    final (:router, :agents) = await startRouter();
    router.socketGate = Completer<void>();
    final (:engine, :state, returned: _) = liveEngine(
      () => agents.sessions.attach('s9', start: false),
    );
    unawaited(engine.open().then<void>((_) {}, onError: (Object _) {}));
    await waitUntil(() => router.arrived.any((request) => request.endsWith('/s9/events')));

    final closing = engine.close(null);
    router.socketGate!.complete();
    await closing;
    await waitUntil(() => commandsOf(router, 'close').isNotEmpty);

    expect(state.connection.value, const SessionConnectionConnecting());
    expect(commandsOf(router, 'close'), hasLength(1));
  });

  test('closing while Retry makes another session ends that one', () async {
    final (:router, :agents) = await startRouter();
    final again = Completer<void>();
    var made = 0;
    final (:engine, :state, returned: _) = liveEngine(() async {
      if (++made == 2) await again.future;
      return agents.chat();
    });
    await engine.open();
    await stopSocket(router, state);
    final retrying = engine.retry();

    final closing = engine.close(null);
    again.complete();
    await closing;
    await retrying;
    await waitUntil(() => commandsOf(router, 'close').isNotEmpty);

    expect(router.createdBodies, hasLength(2));
    expect(commandsOf(router, 'close'), hasLength(1));
  });

  test('closing clears the approvals waited for', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(() => chatWithTool(agents));
    await engine.open();
    router.latestSocket.send(approvalAsked);
    await waitUntil(() => state.pendingApprovals.value.isNotEmpty);

    await engine.close(null);

    expect(state.pendingApprovals.value, isEmpty);
  });

  test('closing lets go of the channel', () async {
    final (:router, :agents) = await startRouter();
    final chat = await keepConversation(router, agents);
    final (:engine, state: _, returned: _) = liveEngine(agents.chat);
    await engine.open();
    final watched = chat.server.watching('conn-1');

    await engine.close(null);
    await waitUntil(() => chat.server.watching('conn-1').isEmpty);

    expect(watched, {cid});
  });

  test('closing while the channel opens lets go of it and ends the session', () async {
    final (:router, :agents) = await startRouter();
    final chat = await keepConversation(router, agents);
    router.queryGate = Completer<void>();
    final (:engine, state: _, returned: _) = liveEngine(agents.chat);
    unawaited(engine.open().then<void>((_) {}, onError: (Object _) {}));
    await waitUntil(() => router.queried.isNotEmpty);

    final closing = engine.close(null);
    router.queryGate!.complete();
    await closing;
    await waitUntil(() => chat.server.answered.any((r) => r.path.endsWith('/stop-watching')));

    expect(chat.server.watching('conn-1'), isEmpty);
    expect(commandsOf(router, 'close'), hasLength(1));
  });

  test('closing after a second attempt to open leaves no channel of the first', () async {
    final (:router, :agents) = await startRouter();
    final chat = await keepConversation(router, agents);
    router.refuseSockets = true;
    final (:engine, state: _, returned: _) = liveEngine(
      () => agents.sessions.attach('s1', start: false),
    );
    await expectLater(engine.open(), throwsA(isA<AgentsException>()));
    router.refuseSockets = false;
    await engine.open();

    await engine.close(null);
    await waitUntil(() => chat.server.watching('conn-1').isEmpty);

    expect(chat.server.answered.where((r) => r.path.endsWith('/stop-watching')), isNotEmpty);
  });

  test('Dismiss after closing leaves the status Idle', () async {
    final (:router, :agents) = await startRouter();
    final live = liveEngine(agents.chat);
    await streamReply(router, live);
    await live.engine.close(null);

    live.engine.clearError();

    expect(live.state.status.value, const ThinkingStatusIdle());
  });

  test('closing keeps the id of the session, no longer connected', () async {
    final (router: _, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.open();

    await engine.close(null);

    expect(state.activeSessionId.value, 's1');
    expect(state.isConnected.value, isFalse);
  });
}
