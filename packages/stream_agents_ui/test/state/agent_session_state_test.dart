import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/agent_session_state.dart';
import 'package:stream_agents_ui/src/state/session_connection_state.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/turn_state.dart';

void main() {
  test('an update of several values tells listeners once', () {
    final state = _state();
    final told = _count(state);

    state.update(messages: [asking('q1')], status: const ThinkingStatusThinking(), isOffline: true);

    expect(told(), 1);
  });

  test('an update that changes nothing tells no listener', () {
    final state = _state()..update(messages: [asking('q1')]);
    final told = _count(state);

    state.update(messages: List.of(state.messages.value), status: const ThinkingStatusIdle());

    expect(told(), 0);
  });

  test('an update returns whether it changed anything', () {
    final state = _state();

    expect(state.update(isOffline: true), isTrue);
    expect(state.update(isOffline: true), isFalse);
  });

  test('an update leaves the values it is not given', () {
    final state = _state()..update(pendingMessage: pendingQuestion);

    state.update(isOffline: true);

    expect(state.pendingMessage.value, pendingQuestion);
  });

  test('an update given null clears a value', () {
    final state = _state()..update(pendingMessage: pendingQuestion);

    state.update(pendingMessage: null);

    expect(state.pendingMessage.value, isNull);
  });

  test('a batch of several updates tells listeners once', () {
    final state = _state();
    final told = _count(state);

    state.batch(() {
      final changed = state.update(isOffline: true);
      return state.update(isReconnecting: true) || changed;
    });

    expect(told(), 1);
  });

  test('a batch that returns false tells no listener', () {
    final state = _state();
    final told = _count(state);

    state.batch(() => false);

    expect(told(), 0);
  });

  test('an update after a batch that threw tells listeners', () {
    final state = _state();
    final told = _count(state);
    expect(() => state.batch(() => throw StateError('failed')), throwsStateError);

    state.update(isOffline: true);

    expect(told(), 1);
  });

  test('a batch does nothing once disposed', () {
    final state = AgentSessionState()..dispose();
    var ran = false;

    state.batch(() => ran = true);

    expect(ran, isFalse);
  });

  test('what listens to the connection reads the rest of the update', () {
    final state = _state();
    ThinkingStatus? read;
    state.connection.addListener(() => read = state.status.value);

    state.update(
      connection: const SessionConnectionReady(),
      status: const ThinkingStatusThinking(),
    );

    expect(read, const ThinkingStatusThinking());
  });

  test('a pending question alone counts as having messages', () {
    final state = _state()..update(pendingMessage: pendingQuestion);

    expect(state.hasMessages.value, isTrue);
  });

  test('a message alone counts as having messages', () {
    final state = _state()..update(messages: [asking('q1')]);

    expect(state.hasMessages.value, isTrue);
  });

  test('a conversation has no messages once its pending question is taken back', () {
    final state = _state()..update(pendingMessage: pendingQuestion);

    state.update(pendingMessage: null);

    expect(state.hasMessages.value, isFalse);
  });

  test('a pending question that shows leaves no moment without messages', () {
    final state = _state()..update(pendingMessage: pendingQuestion);
    final told = _count(state.hasMessages);

    state.update(messages: [asking('q1')], pendingMessage: null);

    expect(told(), 0);
  });

  test('setting the approval state of a call keeps those of the others', () {
    const sent = AIToolApprovalSent(AIToolApprovalDecision.allowed);
    final state = _state()..setApprovalState('c1', sent);

    state.setApprovalState('c2', const AIToolApprovalIdle());

    expect(state.toolApprovalStates.value, {'c1': sent, 'c2': const AIToolApprovalIdle()});
  });

  test('setting the sign-in state of a call shows it', () {
    final state = _state()..setAuthorizationState('c1', const AIToolAuthorizationConnecting());

    expect(state.toolAuthorizationStates.value, {'c1': const AIToolAuthorizationConnecting()});
  });

  test('setting no rating removes that of the reply', () {
    final state = _state()..setRating('r1', AIMessageRating.values.first);

    state.setRating('r1', null);

    expect(state.ratings.value, isEmpty);
  });

  test('setting the rating a reply already has tells no listener', () {
    final state = _state()..setRating('r1', AIMessageRating.values.first);
    final told = _count(state);

    state.setRating('r1', AIMessageRating.values.first);

    expect(told(), 0);
  });

  test('an update after dispose changes nothing', () {
    final state = AgentSessionState()..dispose();

    state.update(isOffline: true);

    expect(state.isOffline.value, isFalse);
  });

  test('a seeded state starts with the messages it is given', () {
    final state = _seeded(messages: [asking('q1')]);

    expect(state.messages.value, [asking('q1')]);
  });

  test('a seeded state with messages has messages', () {
    expect(_seeded(messages: [asking('q1')]).hasMessages.value, isTrue);
  });

  test('a seeded state knows when its tool calls began', () {
    final began = DateTime(2026, 12, 23);

    final state = _seeded(
      activeToolCalls: [AIToolCallPart(id: 'c1', name: 'get_weather', startedAt: began)],
    );

    expect(state.toolCallStartTimes.value, {'c1': began});
  });
}

AgentSessionState _state() {
  final state = AgentSessionState();
  addTearDown(state.dispose);
  return state;
}

AgentSessionState _seeded({
  List<AIMessage> messages = const [],
  List<AIToolCallPart> activeToolCalls = const [],
}) {
  final state = AgentSessionState.seeded(
    messages: messages,
    connection: const SessionConnectionReady(),
    status: const ThinkingStatusIdle(),
    activeToolCalls: activeToolCalls,
    pendingApprovals: const <ToolApprovalRequest>[],
    isReconnecting: false,
    isOffline: false,
  );
  addTearDown(state.dispose);
  return state;
}

// Counts how often [listenable] tells its listeners from here on.
int Function() _count(Listenable listenable) {
  var told = 0;
  listenable.addListener(() => told += 1);
  return () => told;
}
