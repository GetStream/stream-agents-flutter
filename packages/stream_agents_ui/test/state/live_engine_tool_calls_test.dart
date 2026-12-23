import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/agent_session_state.dart';

import '../support/fake_router.dart';
import '../support/live_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a running tool call shows with when it was first seen here', () async {
    final before = DateTime.now();

    final (:state, router: _) = await _runningCall();

    final call = state.activeToolCalls.value.single;
    expect((call.id, call.name, call.status), ('c1', 'send_email', AIToolCallStatus.running));
    expect(state.toolCallStartTimes.value['c1']!.isBefore(before), isFalse);
  });

  test('a running tool call shows what it is doing', () async {
    final (:state, :router) = await _runningCall();

    router.latestSocket.send(_progressed);
    await waitUntil(() => state.activeToolCalls.value.single.progress != null);

    expect(state.activeToolCalls.value.single.progress, 'Writing the email…');
  });

  test('a tool call keeps when it started once finished', () async {
    final (:state, :router) = await _runningCall();
    final started = state.toolCallStartTimes.value['c1'];

    router.latestSocket.send(_finished);
    await waitUntil(() => !state.activeToolCalls.value.single.isRunning);

    expect(state.toolCallStartTimes.value['c1'], started);
    expect(state.activeToolCalls.value.single.startedAt, started);
  });

  test('a finished tool call shows how long it took, and no longer what it does', () async {
    final (:state, :router) = await _runningCall();
    router.latestSocket.send(_progressed);

    router.latestSocket.send(_finished);
    await waitUntil(() => !state.activeToolCalls.value.single.isRunning);

    final call = state.activeToolCalls.value.single;
    expect(call.status, AIToolCallStatus.completed);
    expect(call.duration, const Duration(milliseconds: 420));
    expect(call.progress, isNull);
  });

  test('once the reply begins, only the tool calls still running show', () async {
    final (:state, :router) = await _runningCall();

    router.latestSocket
      ..send(_finished)
      ..send({...toolCallStarted, 'tool_call_id': 'c2'})
      ..send({'type': 'response_delta', 'turn_id': 't1', 'text': 'Sent'});
    await waitUntil(() => state.messages.value.lastOrNull?.text == 'Sent');

    expect([for (final call in state.activeToolCalls.value) call.id], ['c2']);
  });

  test('the tool calls clear once the answer is done', () async {
    final (:state, :router) = await _runningCall();

    router.latestSocket.send({
      'type': 'responded',
      'turn_id': 't1',
      'text': 'Sent.',
      'pending_work': false,
    });
    await waitUntil(() => state.messages.value.lastOrNull?.text == 'Sent.');

    expect(state.activeToolCalls.value, isEmpty);
  });
}

final _progressed = {
  ...toolCallStarted,
  'type': 'tool_call.progress',
  'progress': 'Writing the email…',
};

final _finished = {
  ...toolCallStarted,
  'type': 'tool_call.finished',
  'status': 'success',
  'progress': 'Writing the email…',
  'duration_ms': 420,
};

// An open conversation whose agent runs a tool, which the router says started long ago.
Future<({AgentSessionState state, FakeTestRouter router})> _runningCall() async {
  final (:router, :agents) = await startRouter();
  final (:engine, :state, returned: _) = liveEngine(agents.chat);
  await engine.open();
  router.latestSocket
    ..send({'type': 'responding', 'turn_id': 't1'})
    ..send({...toolCallStarted, 'started_at': '2026-01-01T12:00:00Z'});
  await waitUntil(() => state.activeToolCalls.value.isNotEmpty);
  return (state: state, router: router);
}
