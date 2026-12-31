import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/fake_router.dart';
import '../support/live_engine.dart';
import '../support/turn_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a question stopped before it is sent is given back', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, state: _, :returned) = liveEngine(agents.chat);

    final sending = engine.send(question);
    await engine.interrupt();
    await sending;

    expect(returned.single.question, same(question));
    expect(router.asked, isEmpty);
  });

  test('a question stopped before the session fails to open is given back', () async {
    final (:engine, state: _, :returned) = liveEngine(
      () async => throw const RouterException(503, 'unavailable'),
    );

    final sending = engine.send(question);
    await engine.interrupt();
    await sending;

    expect(returned.single.question, same(question));
  });

  test('stopping a reply being written shows Idle', () async {
    final (:router, :agents) = await startRouter();
    final live = liveEngine(agents.chat);
    await streamReply(router, live);

    await live.engine.interrupt();

    expect(live.state.status.value, const ThinkingStatusIdle());
  });

  test('stopping a reply tells the router', () async {
    final (:router, :agents) = await startRouter();
    final live = liveEngine(agents.chat);
    await streamReply(router, live);

    await live.engine.interrupt();
    await waitUntil(() => commandsOf(router, 'interrupt').isNotEmpty);

    expect(live.returned, isEmpty);
  });

  test('a reply still written after it was stopped leaves the status Idle', () async {
    final (:router, :agents) = await startRouter();
    final live = liveEngine(agents.chat);
    await streamReply(router, live);

    await live.engine.interrupt();
    router.latestSocket.send({'type': 'response_delta', 'turn_id': 't1', 'text': ' tomorrow'});
    await waitUntil(() => live.state.messages.value.last.text == 'It arrives tomorrow');

    expect(live.state.status.value, const ThinkingStatusIdle());
  });

  test('the agent answering again after a stop shows as busy', () async {
    final (:router, :agents) = await startRouter();
    final live = liveEngine(agents.chat);
    await streamReply(router, live);
    await live.engine.interrupt();

    router.latestSocket.send({'type': 'responding', 'turn_id': 't2'});
    await hears(live.state.session.value!, AgentEventKind.responding);

    expect(live.state.status.value.isBusy, isTrue);
  });

  test('stopping a reply with the socket down leaves the agent busy', () async {
    final (:router, :agents) = await startRouter();
    final live = liveEngine(agents.chat);
    await streamReply(router, live);
    router.socketGate = Completer<void>();
    await router.latestSocket.drop();
    await waitUntil(() => live.state.isReconnecting.value);

    await live.engine.interrupt();

    expect(live.state.status.value.isBusy, isTrue);
    router.socketGate!.complete();
  });

  test('a question stopped while it is posted is interrupted once the router has it', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, state: _, returned: _) = liveEngine(agents.chat);
    final gate = router.responseGate = Completer<void>();
    final sending = engine.send(question);
    await waitUntil(() => router.asked.isNotEmpty);
    await engine.interrupt();
    await waitUntil(() => commandsOf(router, 'interrupt').length == 1);

    gate.complete();
    await sending;
    await waitUntil(() => commandsOf(router, 'interrupt').length == 2);

    expect(commandsOf(router, 'interrupt'), hasLength(2));
  });

  test('a question stopped while it is posted is not interrupted once disposed', () async {
    final (:router, :agents) = await startRouter();
    final (:engine, :state, returned: _) = liveEngine(agents.chat);
    final gate = router.responseGate = Completer<void>();
    final sending = engine.send(question);
    await waitUntil(() => router.asked.isNotEmpty);
    await engine.interrupt();
    final leaving = Completer<void>();
    state.dispose();
    final closing = engine.close(() => leaving.future);

    gate.complete();
    await sending;
    leaving.complete();
    await closing;
    await waitUntil(() => commandsOf(router, 'close').isNotEmpty);

    expect(commandsOf(router, 'interrupt'), hasLength(1));
  });
}
