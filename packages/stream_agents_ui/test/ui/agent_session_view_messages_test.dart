import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../support/fake_router.dart';
import '../support/session_view.dart';
import '../support/turn_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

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

  testWidgets('a call that waits shows its row over its card, unless the rows are hidden', (
    tester,
  ) async {
    final controller = previewOf(messages: [_calling(_approval)]);

    await show(tester, AgentSessionView(controller: controller));

    expect(
      tester.getBottomLeft(find.text('Waiting for approval')).dy,
      lessThan(tester.getTopLeft(find.text('Send money?')).dy),
    );

    await show(tester, AgentSessionView(controller: controller, showToolCalls: false));

    expect(find.text('Waiting for approval'), findsNothing);
    expect(find.text('Send money?'), findsOneWidget);
  });

  testWidgets("a reply's call that asks counts down to its tool's limit", (tester) async {
    final (:router, :agents) = await startRouterFor(tester);
    final controller = await openingController(
      tester,
      () => agents.chat(
        options: SessionOptions(
          tools: [
            AgentTool(
              name: 'add_reminder',
              description: 'Add a reminder',
              approval: const ToolApproval('Add this reminder?'),
              timeout: const Duration(minutes: 5),
              run: (_) => 'added',
            ),
          ],
        ),
      ),
    );
    await tester.runAsync(() async {
      await controller.open();
      router.latestSocket
        ..send({'type': 'responding', 'turn_id': 't1'})
        ..send({
          'type': 'tool_call.started',
          'turn_id': 't1',
          'tool_call_id': 'c1',
          'tool': 'add_reminder',
          'status': 'in_progress',
        })
        ..send({'type': 'tool_call', 'id': 'c1', 'name': 'add_reminder', 'arguments': '{}'});
      await waitUntil(() => controller.pendingApprovals.value.isNotEmpty);
    });

    await show(tester, AgentSessionView(controller: controller));

    expect(find.text('Add this reminder?'), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'^Waiting for approval \u00b7 (300|29\d)s left$')),
      findsOneWidget,
    );

    // One the router has not reported here, as in a conversation opened again, may have waited for
    // any time.
    await show(
      tester,
      AIMessagePartsView(
        controller: controller,
        parts: _calling(const {
          'id': 'c0',
          'name': 'add_reminder',
          'status': 'awaiting_approval',
        }).parts,
      ),
    );
    expect(find.text('Waiting for approval'), findsOneWidget);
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
