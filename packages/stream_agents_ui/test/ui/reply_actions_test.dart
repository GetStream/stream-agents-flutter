// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

List<AIMessage> _conversation({
  String second = 'Second question',
  List<MessageAttachment> secondAttachments = const [],
}) => [
  AIMessage(id: 'q1', role: MessageRole.user, text: 'First question'),
  AIMessage(id: 'r1', role: MessageRole.assistant, text: 'First reply'),
  AIMessage(id: 'q2', role: MessageRole.user, text: second, attachments: secondAttachments),
  AIMessage(id: 'r2', role: MessageRole.assistant, text: 'Second reply'),
];

Future<void> _show(WidgetTester tester, Widget view) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: view)));
  await tester.pump();
}

void main() {
  testWidgets('regenerate shows only under the latest reply, and asks its question again', (
    tester,
  ) async {
    final sent = <String>[];
    final ready = AgentSessionController.preview(
      messages: _conversation(),
      onSend: (text) async {
        sent.add(text);
        return 'Again';
      },
    );
    addTearDown(ready.dispose);
    await _show(tester, AgentSessionView(controller: ready, actions: MessageListAction.all));

    expect(find.byTooltip('Regenerate'), findsOneWidget);
    await tester.tap(find.byTooltip('Regenerate'));
    await tester.pump();
    expect(sent, ['Second question']);

    for (final hidden in [
      AgentSessionController.preview(
        messages: _conversation(),
        status: const ThinkingStatusStreaming(),
      ),
      AgentSessionController.preview(
        messages: _conversation(),
        connection: const SessionConnectionConnecting(),
      ),
      AgentSessionController.preview(messages: _conversation(second: '  ')),
      AgentSessionController.preview(
        messages: _conversation(
          secondAttachments: [MessageAttachment.image(url: Uri.parse('https://cdn/photo.jpg'))],
        ),
      ),
    ]) {
      addTearDown(hidden.dispose);
      await _show(tester, AgentSessionView(controller: hidden, actions: MessageListAction.all));
      expect(find.byTooltip('Regenerate'), findsNothing);
    }
  });

  testWidgets('regenerate goes away once the session closes', (tester) async {
    final controller = AgentSessionController.preview(messages: _conversation());
    addTearDown(controller.dispose);
    await _show(tester, AgentSessionView(controller: controller, actions: MessageListAction.all));
    expect(find.byTooltip('Regenerate'), findsOneWidget);

    await controller.close();
    await tester.pump();

    expect(find.byTooltip('Regenerate'), findsNothing);
  });

  testWidgets('a custom row gets whether its reply is the latest, and its actions', (tester) async {
    final preview = AgentSessionController.preview(messages: _conversation());
    addTearDown(preview.dispose);
    final options = <String, ReplyActionsOptions>{};
    Widget row(BuildContext context, ReplyActionsOptions given) {
      options[given.message.id] = given;
      return const SizedBox.shrink();
    }

    await _show(tester, MessageList(controller: preview, replyActionsBuilder: row));
    expect(options['r1']!.isLatestReply, isFalse);
    expect(options['r2']!.isLatestReply, isTrue);
    expect(options['r2']!.actions!.onRegenerate, isNull);

    options['r2']!.actions!.onRate!(AIMessageRating.positive);
    await tester.pump();
    expect(options['r2']!.actions!.rating, AIMessageRating.positive);

    await _show(
      tester,
      MessageList(controller: preview, replyActionsBuilder: row, actions: const {}),
    );
    expect(options['r2']!.actions, isNull);
  });

  test(
    'regenerate does nothing for the first message, a reply it does not hold, or once closed',
    () async {
      final sent = <String>[];
      final preview = AgentSessionController.preview(
        messages: _conversation(),
        onSend: (text) async {
          sent.add(text);
          return 'Again';
        },
      );
      addTearDown(preview.dispose);
      final messages = preview.messages.value;

      await preview.regenerate(messages.first);
      await preview.regenerate(AIMessage(id: 'gone', role: MessageRole.assistant, text: 'Gone'));
      await preview.close();
      await preview.regenerate(messages.last);
      expect(sent, isEmpty);
    },
  );
}
