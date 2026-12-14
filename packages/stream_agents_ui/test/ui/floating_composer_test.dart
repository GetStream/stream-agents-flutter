// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

void main() {
  Widget composerOfHeight(ValueNotifier<double> height) => ValueListenableBuilder<double>(
    valueListenable: height,
    builder: (_, value, _) => SizedBox(height: value),
  );

  testWidgets('the child keeps clear of the composer as it grows, in the same frame', (
    tester,
  ) async {
    final height = ValueNotifier<double>(80);
    addTearDown(height.dispose);
    late double inset;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FloatingComposer(
            composer: composerOfHeight(height),
            child: Builder(
              builder: (context) {
                inset = MediaQuery.paddingOf(context).bottom;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    );
    expect(inset, 80);

    height.value = 200;
    await tester.pump();
    expect(inset, 200);
  });

  testWidgets('a tap above the field reaches the conversation, and one below it does not', (
    tester,
  ) async {
    final session = AgentSessionController.preview();
    addTearDown(session.dispose);
    var conversationTaps = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FloatingComposer(
            composer: MessageComposer(session: session),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => conversationTaps++,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );

    final composer = tester.getRect(find.byType(MessageComposer));
    await tester.tapAt(Offset(composer.left + 4, composer.top + 4));
    expect(conversationTaps, 1);

    await tester.tapAt(Offset(composer.left + 4, composer.bottom - 4));
    expect(conversationTaps, 1);
  });

  testWidgets('MessageList keeps its last message above the composer as it grows and the keyboard '
      'comes up', (tester) async {
    final session = AgentSessionController.preview(
      messages: [
        for (var i = 0; i < 6; i++) ...[
          AIMessage(id: 'q$i', role: MessageRole.user, text: 'Question $i'),
          AIMessage(
            id: 'a$i',
            role: MessageRole.assistant,
            // The last is taller than the screen, so it ends where the conversation does.
            text: i == 5
                ? 'The last reply runs on. ' * 120
                : 'A reply long enough to fill some lines. ' * 6,
          ),
        ],
      ],
    );
    addTearDown(session.dispose);
    final height = ValueNotifier<double>(120);
    addTearDown(height.dispose);
    final keyboard = ValueNotifier<double>(0);
    addTearDown(keyboard.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<double>(
            valueListenable: keyboard,
            builder: (_, inset, child) => Padding(
              padding: EdgeInsets.only(bottom: inset),
              child: child,
            ),
            child: FloatingComposer(
              composer: composerOfHeight(height),
              child: MessageList(controller: session),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final screenBottom = tester.getSize(find.byType(FloatingComposer)).height;
    expect(
      tester.getRect(find.textContaining('The last reply')).bottom,
      lessThanOrEqualTo(screenBottom - 120),
    );

    height.value = 300;
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.textContaining('The last reply')).bottom,
      lessThanOrEqualTo(screenBottom - 300),
    );

    // The keyboard comes up over a few frames, as the body above it shrinks.
    for (var inset = 30.0; inset <= 240; inset += 30) {
      keyboard.value = inset;
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.textContaining('The last reply')).bottom,
      lessThanOrEqualTo(screenBottom - 240 - 300),
    );
  });
}
