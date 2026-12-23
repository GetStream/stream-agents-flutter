import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/agent_session_turn_state.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/turn_state.dart';

void main() {
  test('a question that failed to send stays pending', () {
    final turn = postedAfter(null).sendFailed(sendError, pending: pendingQuestion);

    expect(turn.pending, pendingQuestion);
  });

  test('a question that failed to send is pending again after it showed', () {
    final shown = postedAfter(null).received([asking('q1')]);

    final turn = shown.sendFailed(sendError, pending: pendingQuestion);

    expect(turn.pending, pendingQuestion);
  });

  test('a question that failed to send can be tried again', () {
    final turn = postedAfter(null).sendFailed(sendError, pending: pendingQuestion);

    expect(turn.status(const []), ThinkingStatusError(message: sendError.message));
  });

  test('a question whose photos could not be read stays pending', () {
    expect(askedAfter(null).photosUnreadable(const [], photosError).pending, pendingQuestion);
  });

  test('a question whose photos could not be read keeps those photos', () {
    final turn = askedAfter(null).photosUnreadable([photo], photosError);

    expect(turn.unreadablePhotos, [same(photo)]);
  });

  test('a question whose photos could not be read cannot be tried again', () {
    final turn = askedAfter(null).photosUnreadable(const [], photosError);

    expect(
      turn.status(const []),
      ThinkingStatusError(message: photosError.message, canRetry: false),
    );
  });

  test('the agent failing to answer ends the wait with its failure', () {
    final turn = postedAfter(null).couldNotAnswer(agentFailure);

    expect(
      turn.status(const []),
      ThinkingStatusError(message: agentFailure.message, canRetry: false),
    );
  });

  test('the agent failing to answer after a stop shows the skills still running', () {
    final turn = postedAfter(
      null,
    ).changed(const Working(['web_search'])).routerStopped(const []).couldNotAnswer(agentFailure);

    expect(
      turn.status(const []),
      const ThinkingStatusThinking(skills: ['web_search'], isWorking: true),
    );
  });

  test('the agent answering again clears its failure', () {
    expect(postedAfter(null).couldNotAnswer(agentFailure).responding().agentFailure, isNull);
  });

  test('older messages that failed to load can be tried again', () {
    final turn = const AgentSessionTurnState().loadOlderFailed(loadOlderError);

    expect(turn.status(const []), ThinkingStatusError(message: loadOlderError.message));
  });

  test('older messages that load clear an earlier failure to', () {
    final turn = const AgentSessionTurnState().loadOlderFailed(loadOlderError).loadOlderSucceeded();

    expect(turn.loadOlderError, isNull);
  });

  test('dismissing takes back a question that failed to send', () {
    final failed = postedAfter(null).sendFailed(sendError, pending: pendingQuestion);

    expect(failed.cleared().pending, isNull);
  });

  test('dismissing the agent failing to answer keeps a pending question', () {
    final failed = postedAfter(null).couldNotAnswer(agentFailure);

    expect(failed.cleared().pending, pendingQuestion);
  });

  test('dismissing clears every failure', () {
    final failed = postedAfter(null)
        .sendFailed(sendError, pending: pendingQuestion)
        .couldNotAnswer(agentFailure)
        .loadOlderFailed(loadOlderError);

    expect(failed.cleared().status(const []), const ThinkingStatusIdle());
  });

  test('dismissing clears the photos that could not be read', () {
    final failed = askedAfter(null).photosUnreadable([photo], photosError);

    expect(failed.cleared().unreadablePhotos, isEmpty);
  });

  test('a question waits for its reply when older messages fail to load meanwhile', () {
    final turn = postedAfter(null).loadOlderFailed(loadOlderError);

    expect(turn.status(const []), const ThinkingStatusThinking());
  });

  test('a question that failed to send keeps its error once stopped', () {
    final failed = postedAfter(null).sendFailed(sendError, pending: pendingQuestion);

    expect(failed.stopped().sendError, sendError);
  });

  test('a question stays pending when older messages fail to load', () {
    expect(postedAfter(null).loadOlderFailed(loadOlderError).pending, pendingQuestion);
  });
}
