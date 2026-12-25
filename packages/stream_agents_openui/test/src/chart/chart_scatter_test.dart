import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';

import '../openui_test_reply.dart';
import 'chart_test_support.dart';

List<ScatterSpot> _spots(WidgetTester tester) =>
    tester.widget<ScatterChart>(find.byType(ScatterChart)).data.scatterSpots;

List<double> _radii(WidgetTester tester) => [
  for (final spot in _spots(tester)) (spot.dotPainter as FlDotCirclePainter).radius,
];

void main() {
  testWidgets('plots each point of each dataset at its own x and y, with a radius of 6', (tester) async {
    await pumpReply(
      tester,
      'root = ScatterChart([ScatterSeries("A", [Point(1, 3), Point(2, 7)]), '
      'ScatterSeries("B", [Point(1, 2), Point(4, 9)])])',
    );

    expect(find.byType(LineChart), findsNothing);
    expect(_spots(tester).map((s) => (s.x, s.y)), [(1, 3), (2, 7), (1, 2), (4, 9)]);
    expect(_radii(tester), everyElement(6));
  });

  testWidgets('sizes the points of a bubble chart across the chart, from 6 to 40', (tester) async {
    // Sizes arrive in the data's own units, so clamping them as pixels would
    // flatten every bubble past the largest radius to one size.
    await pumpReply(
      tester,
      'root = ScatterChart([ScatterSeries("Cities", [Point(0, 1, 1000), Point(1, 2, 5000), Point(2, 3, 9000)])])',
    );

    expect(_radii(tester), [6, 6 + (40 - 6) / 2, 40]);
  });

  testWidgets('gives every bubble the middle radius when they are all one size', (tester) async {
    await pumpReply(tester, 'root = ScatterChart([ScatterSeries("S", [Point(0, 1, 5), Point(1, 2, 5)])])');

    expect(_radii(tester), [23, 23]);
  });

  testWidgets('describes a scatter chart by its series, points and range', (tester) async {
    await pumpReply(
      tester,
      'root = ScatterChart([ScatterSeries("A", [Point(1, 1), Point(2, 4)]), '
      'ScatterSeries("B", [Point(3, 6), Point(4, 8)])])',
    );

    expect(chartSummary(tester), 'Scatter chart, 2 series: A, B, 4 points, values 1 to 8');
  });

  testWidgets('describes a bubble chart with the range of its sizes', (tester) async {
    await pumpReply(
      tester,
      'root = ScatterChart([ScatterSeries("A", [Point(1, 1, 5), Point(2, 2, 20), Point(3, 3, 50)])])',
    );

    expect(chartSummary(tester), 'Bubble chart, 3 points, values 1 to 3, sizes 5 to 50');
  });
}
