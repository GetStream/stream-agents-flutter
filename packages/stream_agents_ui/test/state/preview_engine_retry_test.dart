import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/state/preview_agent_session_engine.dart';
import 'package:stream_agents_ui/src/state/session_connection_state.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/preview_engine.dart';
import '../support/turn_state.dart';

void main() {
  test('a question that fails is kept pending', () async {
    final state = previewState();

    await PreviewAgentSessionEngine(state, onSend: failingOnce()).send(question);

    expect(state.pendingMessage.value?.text, question.text);
  });

  test('a question that fails is no longer a message', () async {
    final state = previewState();

    await PreviewAgentSessionEngine(state, onSend: failingOnce()).send(question);

    expect(state.messages.value, isEmpty);
  });

  test('a question that fails shows its error', () async {
    final state = previewState();

    await PreviewAgentSessionEngine(state, onSend: failingOnce(sendError)).send(question);

    expect(state.status.value, ThinkingStatusError(message: sendError.message, cause: sendError));
  });

  test('retrying sends a failed question once', () async {
    final state = previewState();
    final engine = PreviewAgentSessionEngine(state, onSend: failingOnce());
    await engine.send(question);

    await engine.retry();

    expect(textsOf(state), [question.text, 'Hello!']);
  });

  test('retrying takes a failed question out of pending', () async {
    final state = previewState();
    final engine = PreviewAgentSessionEngine(state, onSend: failingOnce());
    await engine.send(question);

    await engine.retry();

    expect(state.pendingMessage.value, isNull);
  });

  test('retrying dismisses an error it cannot help with', () async {
    final state = previewState();
    final engine = PreviewAgentSessionEngine(state, onSend: failingOnce(photosError));
    await engine.send(question);

    await engine.retry();

    expect(state.status.value, const ThinkingStatusIdle());
    expect(state.messages.value, isEmpty);
  });

  test('retrying a connection that failed makes it ready', () async {
    final state = previewState(connection: const SessionConnectionFailed(message: 'unavailable'));

    await PreviewAgentSessionEngine(state).retry();

    expect(state.connection.value, const SessionConnectionReady());
  });

  test('retrying brings an offline preview back online', () async {
    final state = previewState(isOffline: true);

    await PreviewAgentSessionEngine(state).retry();

    expect(state.isOffline.value, isFalse);
  });

  test('a preview made offline stays offline after a question', () async {
    final state = previewState(isOffline: true);

    await PreviewAgentSessionEngine(state).send(question);

    expect(state.isOffline.value, isTrue);
  });

  test('dismissing takes back a failed question', () async {
    final state = previewState();
    final engine = PreviewAgentSessionEngine(state, onSend: failingOnce());
    await engine.send(question);

    engine.clearError();

    expect(state.hasMessages.value, isFalse);
  });

  test('dismissing clears the error of a failed question', () async {
    final state = previewState();
    final engine = PreviewAgentSessionEngine(state, onSend: failingOnce());
    await engine.send(question);

    engine.clearError();

    expect(state.status.value, const ThinkingStatusIdle());
  });

  test('dismissing clears the error a preview was made with', () {
    final state = previewState(status: const ThinkingStatusError(message: 'failed'));

    PreviewAgentSessionEngine(state).clearError();

    expect(state.status.value, const ThinkingStatusIdle());
  });

  test('stopping keeps the error of a failed question', () async {
    final state = previewState();
    final engine = PreviewAgentSessionEngine(state, onSend: failingOnce());
    await engine.send(question);

    await engine.interrupt();

    expect(state.status.value, isA<ThinkingStatusError>());
  });
}
