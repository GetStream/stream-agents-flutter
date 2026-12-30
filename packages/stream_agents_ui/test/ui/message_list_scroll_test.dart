// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

void main() {
  final button = find.byTooltip('Scroll to latest');

  // Replies that get longer, so the ones on screen at the top say little about where the end is.
  Future<ScrollPosition> showConversation(WidgetTester tester) async {
    final session = AgentSessionController.preview(
      messages: [
        for (var i = 0; i < 20; i++) ...[
          AIMessage(id: 'q$i', role: MessageRole.user, text: 'Question $i'),
          AIMessage(id: 'a$i', role: MessageRole.assistant, text: 'Reply $i. ' * (10 + i * 15)),
        ],
      ],
    );
    addTearDown(session.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MessageList(controller: session)),
      ),
    );
    await tester.pumpAndSettle();
    return tester.state<ScrollableState>(find.byType(Scrollable).first).position;
  }

  testWidgets('a long conversation opens at its end', (tester) async {
    final position = await showConversation(tester);

    expect(position.pixels, position.maxScrollExtent);
    expect(find.textContaining('Reply 19.'), findsOneWidget);
    expect(button, findsNothing);
  });

  testWidgets('the scroll button goes from the top of a long conversation to its end in one tap', (
    tester,
  ) async {
    final position = await showConversation(tester);
    while (position.pixels > position.minScrollExtent) {
      await tester.drag(find.byType(MessageList), const Offset(0, 2000));
      await tester.pumpAndSettle();
    }

    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(position.pixels, position.maxScrollExtent);
    expect(find.textContaining('Reply 19.'), findsOneWidget);
    expect(button, findsNothing);
  });
}
