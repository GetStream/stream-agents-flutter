import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../support/session_view.dart';
import '../support/turn_state.dart';

void main() {
  testWidgets('an approval shows its card on a message that can ask', (tester) async {
    final controller = previewOf(messages: [_calling(_approval)]);

    await show(tester, AgentSessionView(controller: controller));

    expect(find.text('Send money?'), findsOneWidget);
    expect(find.text('Allow'), findsOneWidget);
  });

  testWidgets('an approval shows no card on a message that cannot ask', (tester) async {
    final controller = previewOf(messages: [_calling(_approval, canAsk: false)]);

    await show(tester, AgentSessionView(controller: controller));

    expect(find.text('Send money?'), findsNothing);
  });

  testWidgets('a sign-in shows its card on a message that can ask', (tester) async {
    final controller = previewOf(messages: [_calling(_signIn)]);

    await show(tester, AgentSessionView(controller: controller));

    expect(find.text('Connect Linear'), findsOneWidget);
  });

  testWidgets('a sign-in shows no card on a message that cannot ask', (tester) async {
    final controller = previewOf(messages: [_calling(_signIn, canAsk: false)]);

    await show(tester, AgentSessionView(controller: controller));

    expect(find.text('Connect Linear'), findsNothing);
  });

  testWidgets('a finished tool call shows until the reply has text', (tester) async {
    const call = {'id': 'c1', 'name': 'lookup_order', 'status': 'completed'};
    final controller = previewOf(
      messages: [
        _calling(call),
        _calling({...call, 'name': 'get_weather'}, text: 'Sunny.'),
      ],
    );

    await show(tester, AgentSessionView(controller: controller));

    expect(find.text('Lookup order'), findsOneWidget);
    expect(find.text('Get weather'), findsNothing);
  });

  testWidgets('a tool call that failed still shows once the reply has text', (tester) async {
    final controller = previewOf(
      messages: [
        _calling(const {'id': 'c1', 'name': 'get_stocks', 'status': 'failed'}, text: 'Sunny.'),
      ],
    );

    await show(tester, AgentSessionView(controller: controller));

    expect(find.text('Get stocks'), findsOneWidget);
  });

  testWidgets('the tool calls of the answer show', (tester) async {
    final controller = previewOf(activeToolCalls: const [_searchingOrders]);

    await show(tester, AgentSessionView(controller: controller));

    expect(find.text('Searching orders'), findsOneWidget);
  });

  testWidgets('the tool calls of the answer hide with showToolCalls false', (tester) async {
    final controller = previewOf(activeToolCalls: const [_searchingOrders]);

    await show(tester, AgentSessionView(controller: controller, showToolCalls: false));

    expect(find.text('Searching orders'), findsNothing);
  });

  testWidgets('the skills the agent works with are named', (tester) async {
    final controller = previewOf(
      messages: [asking('m1')],
      status: const ThinkingStatusThinking(skills: ['web_search'], isWorking: true),
    );

    await show(tester, AgentSessionView(controller: controller));

    expect(find.text('Working on web search'), findsOneWidget);
  });

  testWidgets('tapping an attachment hands it to onAttachmentTap', (tester) async {
    final voice = MessageAttachment(
      kind: MessageAttachmentKind.audio,
      name: 'Voice reply',
      url: Uri.parse('https://cdn.example.com/reply.m4a'),
      mimeType: 'audio/mp4',
    );
    final tapped = <MessageAttachment>[];
    await show(
      tester,
      AgentSessionView(
        controller: previewOf(
          messages: [
            AIMessage(id: 'm1', role: MessageRole.user, text: 'Listen', attachments: [voice]),
          ],
        ),
        onAttachmentTap: tapped.add,
      ),
    );

    await tester.tap(find.text('Voice reply'));

    expect(tapped, [voice]);
  });
}

const _approval = {
  'id': 'c1',
  'name': 'send_money',
  'status': 'awaiting_approval',
  'approval': {'title': 'Send money?'},
};

const _signIn = {
  'id': 'c1',
  'name': 'linear__list_issues',
  'status': 'awaiting_authorization',
  'authorization': {'title': 'Connect Linear', 'url': 'https://auth.example/linear'},
};

const _searchingOrders = AIToolCallPart(
  id: 'c1',
  name: 'search_orders',
  displayTitle: 'Searching orders',
  status: AIToolCallStatus.completed,
);

// A reply of the agent's with the tool call [payload].
AIMessage _calling(Map<String, Object?> payload, {String text = '', bool canAsk = true}) =>
    AIMessage(
      id: 'm-${payload['name']}',
      role: MessageRole.assistant,
      text: text,
      parts: [
        MessagePart(id: '${payload['id']}', kind: MessagePartKind.toolCall, payload: payload),
      ],
      canAsk: canAsk,
    );
