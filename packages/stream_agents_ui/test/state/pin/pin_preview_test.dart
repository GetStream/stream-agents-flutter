// Temporary: pins AgentSessionController's behaviour for its refactor, and is deleted at its end.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

void main() {
  test('a preview shows the messages it is given', () {
    final controller = _preview(
      messages: [AIMessage(id: 'm1', role: MessageRole.user, text: 'Hi')],
    );

    expect([for (final m in controller.messages.value) m.text], ['Hi']);
  });

  test('a preview shows a question and the reply onSend gives', () async {
    final controller = _preview(onSend: (text) async => 'Echo: $text');

    await controller.createResponse('Hi');

    expect([for (final m in controller.messages.value) m.text], ['Hi', 'Echo: Hi']);
  });

  test('a preview shows Thinking while onSend answers', () async {
    final reply = Completer<String>();
    final controller = _preview(onSend: (_) => reply.future);

    final asking = controller.createResponse('Hi');
    await pumpEventQueue();

    expect(controller.status.value, const ThinkingStatusThinking());
    reply.complete('Hello!');
    await asking;
  });

  test('a preview is Idle once onSend answered', () async {
    final controller = _preview(onSend: (_) async => 'Hello!');

    await controller.createResponse('Hi');

    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('a preview without onSend shows only the question', () async {
    final controller = _preview();

    await controller.createResponse('Hi');

    expect([for (final m in controller.messages.value) m.text], ['Hi']);
  });

  test('a preview without onSend stays Idle', () async {
    final controller = _preview();

    await controller.createResponse('Hi');

    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('a preview whose onSend fails keeps the question pending', () async {
    final controller = _preview(onSend: _failingOnce());

    await controller.createResponse('Hi');

    expect(controller.pendingMessage.value?.text, 'Hi');
  });

  test('a preview whose onSend fails shows its error', () async {
    final controller = _preview(onSend: _failingOnce());

    await controller.createResponse('Hi');

    expect(
      controller.status.value,
      const ThinkingStatusError(message: 'the router answered 500: something went wrong'),
    );
  });

  test('Retry in a preview shows a failed question once, with its reply', () async {
    final controller = _preview(onSend: _failingOnce());
    await controller.createResponse('Hi');

    await controller.retry();

    expect([for (final m in controller.messages.value) m.text], ['Hi', 'Hello!']);
  });

  test('Retry in a preview takes the failed question out of pending', () async {
    final controller = _preview(onSend: _failingOnce());
    await controller.createResponse('Hi');

    await controller.retry();

    expect(controller.pendingMessage.value, isNull);
  });

  test('Dismiss in a preview takes a failed question back', () async {
    final controller = _preview(onSend: _failingOnce());
    await controller.createResponse('Hi');

    controller.clearError();

    expect(controller.messages.value, isEmpty);
    expect(controller.pendingMessage.value, isNull);
  });

  test('Stop in a preview shows Idle', () async {
    final reply = Completer<String>();
    final controller = _preview(onSend: (_) => reply.future);
    final asking = controller.createResponse('Hi');

    await controller.interrupt();

    expect(controller.status.value, const ThinkingStatusIdle());
    reply.complete('Hello!');
    await asking;
  });

  test('a reply that comes after Stop in a preview is dropped', () async {
    final reply = Completer<String>();
    final controller = _preview(onSend: (_) => reply.future);
    final asking = controller.createResponse('Hi');
    await controller.interrupt();

    reply.complete('Hello!');
    await asking;

    expect([for (final m in controller.messages.value) m.text], ['Hi']);
  });

  test('a preview cannot open a session', () async {
    final controller = _preview();

    await expectLater(controller.open(), throwsA(isA<AIConversationCancelledException>()));
  });

  test("a preview's connection is what it is given", () {
    final controller = _preview(connection: const SessionConnectionConnecting());

    expect(controller.connection.value, const SessionConnectionConnecting());
  });

  test('Retry of a preview that failed to open shows it Ready', () async {
    final controller = _preview(
      connection: const SessionConnectionFailed(message: 'agent unavailable'),
    );

    await controller.retry();

    expect(controller.connection.value, const SessionConnectionReady());
  });

  test("a preview's status is what it is given", () {
    final controller = _preview(status: const ThinkingStatusStreaming());

    expect(controller.status.value, const ThinkingStatusStreaming());
  });

  test('a preview made with an activity shows its label and skills', () {
    final controller = AgentSessionController.preview(
      status: const ThinkingStatusThinking(),
      // ignore: deprecated_member_use_from_same_package, the deprecated member is what this pins.
      activity: const AIAgentActivity(
        // ignore: deprecated_member_use_from_same_package, the deprecated member is what this pins.
        state: AIAgentActivityState.checkingExternalSources,
        skills: ['web_search'],
      ),
    );
    addTearDown(controller.dispose);

    expect(
      controller.status.value,
      const ThinkingStatusThinking(skills: ['web_search'], isWorking: true),
    );
  });

  test('deciding a tool call in a preview sends it at once', () async {
    final controller = _preview(
      pendingApprovals: [
        ToolApprovalRequest.preview(
          call: const ToolCall(id: 'call-1', name: 'send_email', arguments: '{}'),
          approval: const ToolApproval('Send email?'),
        ),
      ],
    );

    await controller.decideTool('call-1', allowed: true);

    expect(
      controller.approvalStateOf('call-1'),
      const AIToolApprovalSent(AIToolApprovalDecision.allowed),
    );
  });

  test('deciding a tool call in a preview drops its request', () async {
    final controller = _preview(
      pendingApprovals: [
        ToolApprovalRequest.preview(
          call: const ToolCall(id: 'call-1', name: 'send_email', arguments: '{}'),
          approval: const ToolApproval('Send email?'),
        ),
      ],
    );

    await controller.decideTool('call-1', allowed: true);

    expect(controller.pendingApprovals.value, isEmpty);
  });

  test('a preview shows the tool calls it is given with when they started', () {
    final startedAt = DateTime.utc(2026, 1, 1, 12);
    final controller = _preview(
      activeToolCalls: [AIToolCallPart(id: 'tc-1', name: 'search_docs', startedAt: startedAt)],
    );

    expect(controller.toolCallStartTimes.value, {'tc-1': startedAt});
  });

  test('close in a preview clears its tool calls', () async {
    final controller = _preview(
      activeToolCalls: [const AIToolCallPart(id: 'tc-1', name: 'search_docs')],
    );

    await controller.close();

    expect(controller.activeToolCalls.value, isEmpty);
  });
}

Future<String> Function(String) _failingOnce() {
  var calls = 0;
  return (_) async {
    if (++calls == 1) throw const RouterException(500, 'something went wrong');
    return 'Hello!';
  };
}

AgentSessionController _preview({
  List<AIMessage> messages = const [],
  Future<String> Function(String text)? onSend,
  SessionConnectionState? connection,
  ThinkingStatus status = const ThinkingStatusIdle(),
  List<AIToolCallPart> activeToolCalls = const [],
  List<ToolApprovalRequest> pendingApprovals = const [],
}) {
  final controller = AgentSessionController.preview(
    messages: messages,
    onSend: onSend,
    connection: connection,
    status: status,
    activeToolCalls: activeToolCalls,
    pendingApprovals: pendingApprovals,
  );
  addTearDown(controller.dispose);
  return controller;
}
