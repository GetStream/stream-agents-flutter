import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../openui_test_reply.dart';

// What a screen reader is told about the reply's chart.
String chartSummary(WidgetTester tester) => tester.getSemantics(chartFinder).label;

// The node that stands for the reply's chart.
final chartFinder = find.bySemanticsLabel(RegExp('chart'));

// What the reply's radial chart or single stacked bar paints.
RenderObject chartPainting(WidgetTester tester) =>
    tester.renderObject(find.descendant(of: chartFinder, matching: find.byType(CustomPaint)));

// The box around a plot of [type], its padding included.
Rect plotOf(WidgetTester tester, Type type) =>
    tester.getRect(find.ancestor(of: find.byType(type), matching: find.byType(Container)).first);

// The color of the legend's swatch beside [name].
Color legendSwatch(WidgetTester tester, String name) {
  final entry = find.ancestor(of: find.text(name), matching: find.byType(Row)).first;
  final swatch = tester.widget<Container>(find.descendant(of: entry, matching: find.byType(Container)));
  return (swatch.decoration! as BoxDecoration).color!;
}

// Shows [reply]'s UI again, inside what [wrap] puts around it.
Future<void> showAgain(WidgetTester tester, TestReply reply, Widget Function(Widget view) wrap) async {
  await tester.pumpWidget(
    testApp(
      Align(
        alignment: Alignment.topLeft,
        child: wrap(AIUIView(host: reply.host, document: reply.document, messageId: TestReply.messageId)),
      ),
    ),
  );
  await tester.pump();
}

// Shows [reply]'s UI again, [width] wide.
Future<void> showAgainAt(WidgetTester tester, TestReply reply, double width) => showAgain(
  tester,
  reply,
  (view) => OverflowBox(
    alignment: Alignment.topLeft,
    minWidth: width,
    maxWidth: width,
    child: view,
  ),
);
