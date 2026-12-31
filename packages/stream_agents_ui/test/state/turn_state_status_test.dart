import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/agent_session_turn_state.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/turn_state.dart';

void main() {
  test('nothing asked is idle', () {
    expect(const AgentSessionTurnState().status(const []), const ThinkingStatusIdle());
  });

  test('a reply being written comes before the agent working', () {
    final turn = postedAfter(null).changed(const Working(['web_search']));

    expect(turn.status([reply('r1', isGenerating: true)]), const ThinkingStatusStreaming());
  });

  test('the agent working comes before a question waiting for its reply', () {
    final turn = postedAfter(null).changed(const Working(['web_search']));

    expect(
      turn.status(const []),
      const ThinkingStatusThinking(skills: ['web_search'], isWorking: true),
    );
  });

  test('the agent working comes before a question that failed to send', () {
    final turn = postedAfter(
      null,
    ).changed(ConversationState.responding).sendFailed(sendError, pending: pendingQuestion);

    expect(turn.status(const []), const ThinkingStatusThinking());
  });

  test('a question that failed to send comes before the agent failing to answer', () {
    final turn = postedAfter(
      null,
    ).couldNotAnswer(agentFailure).sendFailed(sendError, pending: pendingQuestion);

    expect(turn.status(const []), ThinkingStatusError(message: sendError.message));
  });

  test('the agent failing to answer comes before older messages that failed to load', () {
    final turn = postedAfter(null).loadOlderFailed(loadOlderError).couldNotAnswer(agentFailure);

    expect(
      turn.status(const []),
      ThinkingStatusError(message: agentFailure.message, canRetry: false),
    );
  });

  test('an error carries its cause', () {
    final turn = postedAfter(null).sendFailed(sendError, pending: pendingQuestion);

    expect(
      turn.status(const []),
      isA<ThinkingStatusError>().having((error) => error.cause, 'cause', same(sendError)),
    );
  });
}
