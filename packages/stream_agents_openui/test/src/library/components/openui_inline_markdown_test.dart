import 'dart:ui' show CheckedState;

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';

Future<TestReply> _pump(WidgetTester tester, String program, {OpenUILibrary? library}) =>
    pumpReply(tester, program, library: library);

void main() {
  group('block markers in a title', () {
    testWidgets('a ListBlock title and subtitle draw them as text', (tester) async {
      await _pump(tester, 'root = Card([ListBlock([ListItem("1. Paris", "# of orders")])])');

      expect(find.text('1. Paris'), findsOneWidget);
      expect(find.text('# of orders'), findsOneWidget);
    });

    testWidgets('an Accordion trigger draws them as text', (tester) async {
      await _pump(tester, 'root = Card([Accordion([AccordionItem("a", "1. Paris", [TextContent("First")])])])');

      expect(find.text('1. Paris'), findsOneWidget);
    });

    testWidgets('a SectionBlock trigger draws them as text, foldable or not', (tester) async {
      await _pump(
        tester,
        'root = Card([SectionBlock([SectionItem("a", "1. Paris", [TextContent("First")])]), '
        'SectionBlock([SectionItem("b", "# of orders", [TextContent("Second")])], false)])',
      );

      expect(find.text('1. Paris'), findsOneWidget);
      expect(find.text('# of orders'), findsOneWidget);
    });

    testWidgets('a Steps title draws them as text', (tester) async {
      await _pump(tester, 'root = Card([Steps([StepsItem("# of orders", "Details")])])');

      expect(find.text('# of orders'), findsOneWidget);
    });
  });

  group('Markdown in a choice label', () {
    testWidgets('a CheckBoxGroup and a SwitchGroup bold the label and description', (tester) async {
      await _pump(
        tester,
        'root = Stack([CheckBoxGroup("c", [CheckBoxItem("**Bold** box", "_soft_ note", "a")]), '
        'SwitchGroup("s", [SwitchItem("**Bold** switch", "", "b")])])',
        library: OpenUILibrary.standard,
      );

      expect(find.textContaining('**', findRichText: true), findsNothing);
      expect(find.textContaining('Bold box', findRichText: true), findsOneWidget);
      expect(find.textContaining('soft note', findRichText: true), findsOneWidget);
      expect(find.textContaining('Bold switch', findRichText: true), findsOneWidget);
    });

    testWidgets('a RadioGroup label is Markdown and still chooses when tapped', (tester) async {
      await _pump(
        tester,
        'root = Stack([RadioGroup("p", [RadioItem("**Free** plan", "", "free")])])',
        library: OpenUILibrary.standard,
      );

      expect(find.textContaining('**', findRichText: true), findsNothing);
      await tester.tap(find.textContaining('Free plan', findRichText: true));
      await tester.pump();

      final plan = find.textContaining('Free plan', findRichText: true);
      expect(tester.getSemantics(plan).flagsCollection.isChecked, CheckedState.isTrue);
    });

    testWidgets('an OptionCard title and subtitle are Markdown and still choose when tapped', (tester) async {
      await _pump(
        tester,
        'root = Stack([OptionCards("p", null, [OptionCard("a", "**Basic** plan", "_cheap_ one")])])',
        library: OpenUILibrary.standard,
      );

      expect(find.textContaining('**', findRichText: true), findsNothing);
      expect(find.textContaining('cheap one', findRichText: true), findsOneWidget);
      await tester.tap(find.textContaining('Basic plan', findRichText: true));
      await tester.pump();

      final plan = find.textContaining('Basic plan', findRichText: true);
      expect(tester.getSemantics(plan).flagsCollection.isChecked, CheckedState.isTrue);
    });
  });
}
