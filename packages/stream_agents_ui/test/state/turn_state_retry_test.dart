import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/state/agent_session_turn_state.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/turn_state.dart';

void main() {
  test('trying again asks a question that failed to send again', () {
    final failed = postedAfter(null).sendFailed(sendError, pending: pendingQuestion);

    expect(failed.retried().question, question);
  });

  test('trying again dismisses a question whose photos could not be read', () {
    final failed = askedAfter(null).photosUnreadable(const [], photosError);

    expect(failed.retried().next.status(const []), const ThinkingStatusIdle());
  });

  test('trying again does not ask a question whose photos could not be read', () {
    final failed = askedAfter(null).photosUnreadable(const [], photosError);

    expect(failed.retried().question, isNull);
  });

  test('trying again dismisses the agent failing to answer', () {
    final failed = postedAfter(null).couldNotAnswer(agentFailure);

    expect(failed.retried().next.agentFailure, isNull);
  });

  test('trying again loads older messages that failed to load', () {
    final failed = const AgentSessionTurnState().loadOlderFailed(loadOlderError);

    expect(failed.retried().loadOlder, isTrue);
  });

  test('trying again asks nothing once the failed question was dismissed', () {
    final failed = postedAfter(null).sendFailed(sendError, pending: pendingQuestion);

    expect(failed.cleared().retried().question, isNull);
  });

  test('trying again asks nothing once the question was stopped', () {
    expect(askedAfter(null).stopped().retried().question, isNull);
  });

  test('a question that failed to send is unsent', () {
    final failed = postedAfter(null).sendFailed(sendError, pending: pendingQuestion);

    expect(failed.unsent, question);
  });

  test('a question on its way is not unsent', () {
    expect(postedAfter(null).unsent, isNull);
  });

  test('a question whose photos could not be read is not unsent', () {
    expect(askedAfter(null).photosUnreadable(const [], photosError).unsent, isNull);
  });

  test('trying again clears the error of older messages that failed to load', () {
    final failed = const AgentSessionTurnState().loadOlderFailed(loadOlderError);

    expect(failed.retried().next.loadOlderError, isNull);
  });
}
