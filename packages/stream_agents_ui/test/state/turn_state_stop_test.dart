import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/turn_state.dart';

void main() {
  test('stopping ends the wait', () {
    expect(postedAfter(null).stopped().status(const []), const ThinkingStatusIdle());
  });

  test('stopping takes back a pending question', () {
    expect(askedAfter(null).stopped().pending, isNull);
  });

  test('stopping keeps the question as the last one', () {
    expect(askedAfter(null).stopped().lastRequest, question);
  });

  test('a reply still counts as being written until the router is told to stop', () {
    final turn = postedAfter(null).stopped();

    expect(turn.status([reply('r1', isGenerating: true)]), const ThinkingStatusStreaming());
  });

  test('a reply the router was told to stop no longer counts as being written', () {
    final messages = [reply('r1', isGenerating: true)];

    final turn = postedAfter(null).stopped().routerStopped(messages);

    expect(turn.status(messages), const ThinkingStatusIdle());
  });

  test('a stopped reply that is still written stays stopped', () {
    final messages = [reply('r1', isGenerating: true)];

    final turn = postedAfter(null).routerStopped(messages).received(messages);

    expect(turn.status(messages), const ThinkingStatusIdle());
  });

  test('a reply written after the stopped one counts as being written', () {
    final stopped = reply('r1', isGenerating: true);
    final messages = [stopped, reply('r2', isGenerating: true)];

    final turn = postedAfter(null).routerStopped([stopped]).received(messages);

    expect(turn.status(messages), const ThinkingStatusStreaming());
  });

  test('a stopped reply carried on after it had ended counts as being written', () {
    final messages = [reply('r1', isGenerating: true)];

    final turn = postedAfter(null).routerStopped(messages).received([reply('r1')]);

    expect(turn.status(messages), const ThinkingStatusStreaming());
  });

  test('an agent told to stop counts as idle while it still reports answering', () {
    final turn = postedAfter(
      null,
    ).changed(ConversationState.responding).stopped().routerStopped(const []);

    expect(turn.status(const []), const ThinkingStatusIdle());
  });

  test('the agent answering again after a stop counts as thinking', () {
    final turn = postedAfter(
      null,
    ).changed(ConversationState.responding).stopped().routerStopped(const []).responding();

    expect(turn.status(const []), const ThinkingStatusThinking());
  });

  test('closing ends the wait', () {
    expect(postedAfter(null).closed().status(const []), const ThinkingStatusIdle());
  });

  test('closing takes back a pending question', () {
    expect(postedAfter(null).closed().pending, isNull);
  });

  test('an agent told to stop still counts as idle when messages arrive', () {
    final messages = [asking('q1')];
    final stopped = postedAfter(
      null,
    ).changed(ConversationState.responding).stopped().routerStopped(const []);

    expect(stopped.received(messages).status(messages), const ThinkingStatusIdle());
  });
}
