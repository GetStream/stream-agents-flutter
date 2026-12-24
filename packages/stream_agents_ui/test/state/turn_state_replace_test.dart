import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/agent_session_turn_state.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/turn_state.dart';

void main() {
  test('a question that showed no longer waits for its reply in another conversation', () {
    final shown = postedAfter(null).received([asking('q1')]);

    final turn = shown.carriedInto(sameConversation: false);

    expect(turn.status(const []), const ThinkingStatusIdle());
  });

  test('a question that showed still waits for its reply in the same conversation', () {
    final shown = postedAfter(null).received([asking('q1')]);

    final turn = shown.carriedInto(sameConversation: true);

    expect(turn.status(const []), const ThinkingStatusThinking());
  });

  test('a pending question waits for its reply in another conversation', () {
    final turn = askedAfter('r0').carriedInto(sameConversation: false);

    expect(turn.status(const []), const ThinkingStatusThinking());
  });

  test('a posted question is no longer pending once the same conversation shows it', () {
    final turn = postedAfter(
      'r0',
    ).carriedInto(sameConversation: true).received([reply('r0'), asking('q1')]);

    expect(turn.pending, isNull);
  });

  test('a posted question stays pending until the same conversation shows it', () {
    final turn = postedAfter('r0').carriedInto(sameConversation: true).received([reply('r0')]);

    expect(turn.pending, pendingQuestion);
  });

  test('a question not posted yet stays pending while another conversation arrives', () {
    final turn = askedAfter('r0').carriedInto(sameConversation: false).received([reply('s0')]);

    expect(turn.pending, pendingQuestion);
  });

  test('the agent going quiet in the next session ends the wait it was answering in', () {
    final turn = postedAfter(null)
        .changed(ConversationState.responding)
        .carriedInto(sameConversation: true)
        .changed(ConversationState.idle);

    expect(turn.status(const []), const ThinkingStatusIdle());
  });

  test('a question that failed to send is still unsent in another conversation', () {
    final failed = postedAfter(null).sendFailed(sendError, pending: pendingQuestion);

    expect(failed.carriedInto(sameConversation: false).unsent, question);
  });

  test('the agent failing to answer stays behind with its session', () {
    final failed = postedAfter(null).couldNotAnswer(agentFailure);

    expect(failed.carriedInto(sameConversation: true).agentFailure, isNull);
  });

  test('older messages that failed to load stay behind with their session', () {
    final failed = const AgentSessionTurnState().loadOlderFailed(loadOlderError);

    expect(failed.carriedInto(sameConversation: true).loadOlderError, isNull);
  });

  test('what the agent was doing stays behind with its session', () {
    final turn = const AgentSessionTurnState().changed(ConversationState.responding);

    expect(turn.carriedInto(sameConversation: true).agentState, isNull);
  });

  test('a question whose photos could not be read keeps them in another conversation', () {
    final failed = askedAfter(null).photosUnreadable([photo], photosError);

    expect(failed.carriedInto(sameConversation: false).unreadablePhotos, [same(photo)]);
  });

  test('a stop stays behind with its session', () {
    final stopped = postedAfter(null).stopped().routerStopped(const []);

    final turn = stopped.carriedInto(sameConversation: true).changed(ConversationState.responding);

    expect(turn.status(const []), const ThinkingStatusThinking());
  });

  test('a question that failed to send does not wait for a reply in another conversation', () {
    final failed = postedAfter(null).sendFailed(sendError, pending: pendingQuestion);

    final turn = failed.carriedInto(sameConversation: false);

    expect(turn.status(const []), ThinkingStatusError(message: sendError.message));
  });
}
