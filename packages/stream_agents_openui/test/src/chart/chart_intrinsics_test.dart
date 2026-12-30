import 'package:flutter_test/flutter_test.dart';

import '../openui_test_reply.dart';
import 'chart_test_support.dart';

// A table sizes each column to its widest cell, asking the cells for their
// intrinsic width before laying them out.
void main() {
  const parts = '["A", "B", "C"], [3, 2, 1]';
  const series = '["A", "B", "C"], [Series("S", [3, 2, 1])]';
  for (final chart in [
    'BarChart($series)',
    'LineChart($series)',
    'AreaChart($series)',
    'HorizontalBarChart($series)',
    'RadarChart($series)',
    'PieChart($parts)',
    'PieChart($parts, "donut")',
    'PieChart($parts, "pie", "semiCircular")',
    'RadialChart($parts)',
    'SingleStackedBarChart($parts)',
    'ScatterChart([ScatterSeries("S", [Point(1, 2), Point(3, 4)])])',
  ]) {
    testWidgets('a $chart sits in a table cell', (tester) async {
      final reply = await pumpReply(tester, 'root = Card([Table([Col("Chart", [$chart])])])');

      expect(tester.takeException(), isNull);
      expect(reply.errors, isEmpty);
      expect(chartFinder, findsOneWidget);
    });
  }
}
