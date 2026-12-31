// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../support/session_view.dart';
import '../support/turn_state.dart';

void main() {
  testWidgets('the top bar, header and footer are built from the conversation', (tester) async {
    final controller = previewOf(messages: [asking('m1')]);

    await show(
      tester,
      AgentSessionView(
        controller: controller,
        topBarBuilder: (_, snapshot) => Text('Top bar: ${snapshot.messages.length}'),
        headerBuilder: (_, snapshot) => Text('Header: ${snapshot.messages.length}'),
        footerBuilder: (_, snapshot) => Text('Footer: ${snapshot.messages.length}'),
      ),
    );

    expect(find.text('Top bar: 1'), findsOneWidget);
    expect(find.text('Header: 1'), findsOneWidget);
    expect(find.text('Footer: 1'), findsOneWidget);
  });

  testWidgets('the top bar is built again once a question is asked', (tester) async {
    final controller = previewOf();
    await show(
      tester,
      AgentSessionView(
        controller: controller,
        topBarBuilder: (_, snapshot) => Text('Has messages: ${snapshot.hasMessages}'),
      ),
    );

    await controller.createResponse('Where is my order?');
    await tester.pump();

    expect(find.text('Has messages: true'), findsOneWidget);
  });

  testWidgets('emptyBuilder builds what shows before the first message', (tester) async {
    await show(
      tester,
      AgentSessionView(
        controller: previewOf(),
        emptyBuilder: (_) => const Text('Welcome to Support'),
      ),
    );

    expect(find.text('Welcome to Support'), findsOneWidget);
  });

  testWidgets("composerTrailingBuilder builds a button in the composer's field", (tester) async {
    var taps = 0;
    await show(
      tester,
      AgentSessionView(
        controller: previewOf(),
        composerTrailingBuilder: (_, _) => IconButton(
          tooltip: 'Start voice',
          onPressed: () => taps += 1,
          icon: const Icon(Icons.graphic_eq_rounded),
        ),
      ),
    );

    await tester.tap(
      find.descendant(of: find.byType(MessageComposer), matching: find.byTooltip('Start voice')),
    );

    expect(taps, 1);
  });

  testWidgets('messageComposerBuilder builds what shows in place of the composer', (tester) async {
    await show(
      tester,
      AgentSessionView(
        controller: previewOf(),
        messageComposerBuilder: (_, _) => const Text('My composer'),
      ),
    );

    expect(find.text('My composer'), findsOneWidget);
    expect(find.byType(MessageComposer), findsNothing);
  });

  testWidgets("a MessageComposer of the app's own builds the widgets of its field", (tester) async {
    final controller = previewOf();

    await show(
      tester,
      AgentSessionView(
        controller: controller,
        messageComposerBuilder: (_, _) => MessageComposer(
          session: controller,
          leadingBuilder: (_, _) => const Icon(Icons.attach_file_rounded),
          trailingBuilder: (_, _) => const Icon(Icons.bolt_rounded),
        ),
      ),
    );

    expect(find.byIcon(Icons.attach_file_rounded), findsOneWidget);
    expect(find.byIcon(Icons.bolt_rounded), findsOneWidget);
  });

  testWidgets('tapping a suggestion asks it', (tester) async {
    final controller = previewOf(onSend: (text) async => 'Reply: $text');
    await show(
      tester,
      AgentSessionView(controller: controller, suggestions: const ['Track my order']),
    );

    await tester.tap(find.text('Track my order'));
    await tester.pump();
    await tester.pump();

    expect(
      [for (final message in controller.messages.value) message.text],
      ['Track my order', 'Reply: Track my order'],
    );
  });

  testWidgets('suggestionsBuilder builds the suggestions, and picking one asks it', (tester) async {
    final controller = previewOf();
    await show(
      tester,
      AgentSessionView(
        controller: controller,
        suggestions: const ['Track my order'],
        suggestionsBuilder: (_, suggestions, onSelect) => TextButton(
          onPressed: () => onSelect(suggestions.single),
          child: Text('Ask: ${suggestions.single}'),
        ),
      ),
    );

    await tester.tap(find.text('Ask: Track my order'));
    await tester.pump();

    expect(controller.messages.value.single.text, 'Track my order');
  });
}
