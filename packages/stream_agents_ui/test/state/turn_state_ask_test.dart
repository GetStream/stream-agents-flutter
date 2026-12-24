import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/agent_session_turn_state.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/turn_state.dart';

void main() {
  test('asking shows the question as pending', () {
    expect(askedAfter(null).pending, pendingQuestion);
  });

  test('asking waits for a reply', () {
    expect(askedAfter(null).status(const []), const ThinkingStatusThinking());
  });

  test('asking keeps the question as the last one', () {
    expect(askedAfter(null).lastRequest, question);
  });

  test('asking clears an earlier question that failed to send', () {
    final failed = postedAfter(null).sendFailed(sendError, pending: pendingQuestion);

    final turn = failed.asked(question, pending: pendingQuestion, messages: const []);

    expect(turn.sendError, isNull);
  });

  test('asking clears the photos of an earlier question that could not be read', () {
    final failed = askedAfter(null).photosUnreadable([photo], photosError);

    final turn = failed.asked(question, pending: pendingQuestion, messages: const []);

    expect(turn.unreadablePhotos, isEmpty);
  });

  test('asking clears the agent failing to answer', () {
    final failed = postedAfter(null).couldNotAnswer(agentFailure);

    final turn = failed.asked(question, pending: pendingQuestion, messages: const []);

    expect(turn.agentFailure, isNull);
  });

  test('asking clears older messages that failed to load', () {
    final failed = const AgentSessionTurnState().loadOlderFailed(loadOlderError);

    final turn = failed.asked(question, pending: pendingQuestion, messages: const []);

    expect(turn.loadOlderError, isNull);
  });

  test('asking counts the reply stopped before as being written again', () {
    final messages = [asking('q1'), reply('r1', isGenerating: true)];
    final stopped = postedAfter(null).stopped().routerStopped(messages);

    final turn = stopped.asked(question, pending: pendingQuestion, messages: [reply('r1')]);

    expect(turn.status(messages), const ThinkingStatusStreaming());
  });

  test('asking counts an agent stopped before as answering again', () {
    final stopped = postedAfter(
      null,
    ).changed(ConversationState.responding).stopped().routerStopped(const []);

    final turn = stopped.asked(question, pending: pendingQuestion, messages: const []).stopped();

    expect(turn.status(const []), const ThinkingStatusThinking());
  });
}
