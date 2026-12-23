import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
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

  test('closing clears the question, the status and the tool calls', () async {
    final (:router, :agents) = await startRouter();
    await keepConversation(router, agents);
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    await engine.send(question);
    router.latestSocket
      ..send({'type': 'responding', 'turn_id': 't1'})
      ..send(toolCallStarted);
    await waitUntil(() => state.activeToolCalls.value.isNotEmpty);

    await engine.close(null);

    expect(state.pendingMessage.value, isNull);
    expect(state.status.value, const ThinkingStatusIdle());
    expect(state.activeToolCalls.value, isEmpty);
  });
}
