import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/agent_session_turn_state.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/turn_state.dart';

void main() {
  test('a question stays pending while the history arrives before it is posted', () {
    final turn = askedAfter(null).received([asking('q0'), reply('r0')]);

    expect(turn.pending, pendingQuestion);
  });

  test('a question waits for its reply while the history arrives before it is posted', () {
    final history = [asking('q0'), reply('r0')];

    final turn = askedAfter(null).received(history);

    expect(turn.status(history), const ThinkingStatusThinking());
  });

  test('the history that arrived before a question was posted does not clear it after', () {
    final history = [asking('q0'), reply('r0')];

    final turn = askedAfter(null).received(history).posted().received(history);

    expect(turn.pending, pendingQuestion);
  });

  test('a posted question is no longer pending once a newer message shows', () {
    final turn = postedAfter('r0').received([reply('r0'), asking('q1')]);

    expect(turn.pending, isNull);
  });

  test('a posted question stays pending while older messages load', () {
    final turn = postedAfter('r0').received([asking('q0'), reply('r0')]);

    expect(turn.pending, pendingQuestion);
  });

  test('a posted question stays pending while the conversation is empty', () {
    expect(postedAfter(null).received(const []).pending, pendingQuestion);
  });

  test('a question that shows still waits for its reply', () {
    final messages = [asking('q1')];

    final turn = postedAfter(null).received(messages);

    expect(turn.status(messages), const ThinkingStatusThinking());
  });

  test('the reply ends the wait', () {
    final messages = [asking('q1'), reply('r1')];

    final turn = postedAfter(null).received(messages);

    expect(turn.status(messages), const ThinkingStatusIdle());
  });

  test('a question that failed to send stays pending when newer messages arrive', () {
    final failed = postedAfter(null).sendFailed(sendError, pending: pendingQuestion);

    expect(failed.received([asking('q1')]).pending, pendingQuestion);
  });

  test('the agent going quiet after it was answering ends the wait', () {
    final turn = postedAfter(
      null,
    ).changed(ConversationState.responding).changed(ConversationState.idle);

    expect(turn.status(const []), const ThinkingStatusIdle());
  });

  test('the agent going quiet leaves the question pending', () {
    final turn = postedAfter(
      null,
    ).changed(ConversationState.responding).changed(ConversationState.idle);

    expect(turn.pending, pendingQuestion);
  });

  test('the agent being idle before it answers does not end the wait', () {
    final turn = postedAfter(null).changed(ConversationState.idle);

    expect(turn.status(const []), const ThinkingStatusThinking());
  });

  test('the agent going quiet before the question is posted does not end the wait', () {
    final turn = askedAfter(
      null,
    ).changed(ConversationState.responding).changed(ConversationState.idle);

    expect(turn.status(const []), const ThinkingStatusThinking());
  });

  test('the agent going quiet from an earlier answer does not end the wait', () {
    final turn = askedAfter(
      null,
    ).changed(ConversationState.responding).posted().changed(ConversationState.idle);

    expect(turn.status(const []), const ThinkingStatusThinking());
  });

  test('an unknown agent state does not end the wait', () {
    final turn = postedAfter(null).changed(ConversationState.responding).changed(null);

    expect(turn.status(const []), const ThinkingStatusThinking());
  });

  test('a question that failed to send keeps its error when messages arrive', () {
    final failed = postedAfter(null).sendFailed(sendError, pending: pendingQuestion);

    expect(failed.received([asking('q1')]).sendError, sendError);
  });

  test('the agent failing to answer keeps its error when messages arrive', () {
    final failed = postedAfter(null).couldNotAnswer(agentFailure);

    expect(failed.received([asking('q1')]).agentFailure, agentFailure);
  });

  test('the agent failing to answer keeps its error once the agent goes quiet', () {
    final failed = postedAfter(null).couldNotAnswer(agentFailure);

    expect(failed.changed(ConversationState.idle).agentFailure, agentFailure);
  });

  test('a posted question stays pending when the newest message is deleted', () {
    final turn = const AgentSessionTurnState()
        .asked(question, pending: pendingQuestion, messages: [asking('q0'), reply('r0')])
        .posted()
        .received([asking('q0')]);

    expect(turn.pending, pendingQuestion);
  });
}
