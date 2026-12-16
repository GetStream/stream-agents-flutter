// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

void main() {
  Future<void> show(WidgetTester tester, String markdown) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: AIMarkdownBody(data: markdown),
        ),
      ),
    ),
  );

  Rect rectOf(WidgetTester tester, String text) => tester.getRect(
    find.byWidgetPredicate((widget) => widget is RichText && widget.text.toPlainText() == text),
  );

  double gap(WidgetTester tester, String above, String below) =>
      rectOf(tester, below).top - rectOf(tester, above).bottom;

  testWidgets("a list's items sit tight", (tester) async {
    await show(tester, '- a\n- b');
    expect(gap(tester, 'a', 'b'), moreOrLessEquals(0));
  });

  testWidgets('a nested list sits tight under its item, and the next item under it', (
    tester,
  ) async {
    await show(tester, '- a\n  - b\n- c');
    expect(gap(tester, 'a', 'b'), moreOrLessEquals(0));
    expect(gap(tester, 'b', 'c'), moreOrLessEquals(0));
  });

  testWidgets("the paragraphs in one item keep the blocks' spacing", (tester) async {
    await show(tester, '- p1\n\n  p2\n- q');
    expect(gap(tester, 'p1', 'p2'), moreOrLessEquals(12));
  });

  testWidgets("a list keeps the blocks' spacing to what is around it", (tester) async {
    await show(tester, 'before\n\n- a\n- b\n\nafter');
    expect(gap(tester, 'before', 'a'), moreOrLessEquals(12));
    expect(gap(tester, 'b', 'after'), moreOrLessEquals(12));
  });

  testWidgets("a quote's list sits tight", (tester) async {
    await show(tester, '> - a\n> - b');
    expect(gap(tester, 'a', 'b'), moreOrLessEquals(0));
  });

  testWidgets('numbers keep their start, and from 10 up stay clear of the text', (tester) async {
    await show(tester, '3. a\n4. b');
    expect(find.text('3.'), findsOneWidget);
    expect(find.text('4.'), findsOneWidget);

    await show(tester, '100. a\n101. b');
    expect(rectOf(tester, '100.').right, lessThanOrEqualTo(rectOf(tester, 'a').left - 4));
  });
}
