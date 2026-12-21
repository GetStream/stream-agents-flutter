import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../openui_test_reply.dart';

const _visits = 'LineChart(["Mon", "Tue", "Wed"], [Series("Visits", [4, 12, 6])]';

const _visitPoints = [FlSpot(0, 4), FlSpot(1, 12), FlSpot(2, 6)];

LineChartData _data(WidgetTester tester) => tester.widget<LineChart>(find.byType(LineChart)).data;

LineChartBarData _line(WidgetTester tester) => _data(tester).lineBarsData.single;

// A natural line through [values], at the categories 0, 1, 2…
String _natural(List<double> values) =>
    'root = LineChart([${[for (var i = 0; i < values.length; i++) '"$i"'].join(', ')}], '
    '[Series("S", [${values.join(', ')}])], "natural")';

void main() {
  testWidgets('joins its points with straight segments by default', (tester) async {
    await pumpReply(tester, 'root = $_visits)');

    final line = _line(tester);
    expect((line.isCurved, line.isStepLineChart, line.preventCurveOverShooting), (false, false, false));
    expect(line.spots, _visitPoints);
  });

  testWidgets('a step line steps halfway between points', (tester) async {
    await pumpReply(tester, 'root = $_visits, "step")');

    final line = _line(tester);
    expect((line.isStepLineChart, line.lineChartStepData.stepDirection), (true, LineChartStepData.stepDirectionMiddle));
    expect(_data(tester).clipData, const FlClipData.none());
  });

  testWidgets('a straight or stepped line keeps its value tooltip, which a natural one drops', (tester) async {
    for (final (variant, touchable) in [('linear', true), ('step', true), ('natural', false)]) {
      await pumpReply(tester, 'root = $_visits, "$variant")');

      expect(_data(tester).lineTouchData.enabled, touchable, reason: variant);
    }
  });

  group('a natural line', () {
    testWidgets('is drawn from samples of a curve through its points, staying between them', (tester) async {
      await pumpReply(tester, 'root = $_visits, "natural")');

      final line = _line(tester);
      expect((line.isCurved, line.preventCurveOverShooting), (false, false));
      expect(line.spots, containsAllInOrder(_visitPoints));
      expect(line.spots.length, greaterThan(3));
      _expectWithinSegments(line.spots, _visitPoints);
      expect(_data(tester).clipData, const FlClipData.none());
    });

    // Gentle, uneven rises and falls of 8 to 12 points, where a threshold on
    // the rise used to drop the smoothing.
    for (final n in [8, 10, 12]) {
      final rising = <double>[for (var i = 0; i < n; i++) 10 + i + (i.isEven ? 0.4 : 0)];
      final points = [for (final (i, y) in rising.indexed) FlSpot(i.toDouble(), y)];

      testWidgets('keeps a $n-point line smooth without overshooting', (tester) async {
        await pumpReply(tester, _natural(rising));

        final curve = _line(tester).spots;
        _expectWithinSegments(curve, points);
        expect(_maxChordDeviation(curve, points), greaterThan(1e-3));
      });

      testWidgets('draws a $n-point fall as the mirror of the rise', (tester) async {
        await pumpReply(tester, _natural(rising));
        final up = _line(tester).spots;
        await pumpReply(tester, _natural([for (final y in rising) 30 - y]));
        final down = _line(tester).spots;

        expect(down.length, up.length);
        for (var i = 0; i < up.length; i++) {
          expect(down[i].x, up[i].x);
          expect(down[i].y, closeTo(30 - up[i].y, 1e-9));
        }
      });
    }

    testWidgets('lays a peak and a trough level, never swinging past them', (tester) async {
      const values = <double>[0, 10, 0, 10, 9, 0];
      await pumpReply(tester, _natural(values));

      final curve = _line(tester).spots;
      _expectWithinSegments(curve, [for (final (i, y) in values.indexed) FlSpot(i.toDouble(), y)]);
      expect(curve.map((s) => s.y).reduce(max), 10);
      expect(curve.map((s) => s.y).reduce(min), 0);
    });

    testWidgets('breaks where a value is missing, and curves each side apart', (tester) async {
      await pumpReply(
        tester,
        'root = LineChart(["0", "1", "2", "3", "4"], [Series("S", [1, 5, 2, 1e308 * 10, 3]), Series("T", [0, 0, 0, 0, 0])], '
        '"natural")',
      );

      final curve = _data(tester).lineBarsData.first.spots;
      expect(curve.where((s) => s.isNull()).length, 1);
      expect(curve.last, const FlSpot(4, 3));
    });
  });

  testWidgets('places a point on its own category and breaks the line at a missing value', (tester) async {
    await pumpReply(
      tester,
      'root = LineChart(["Jan", "Feb", "Mar"], [Series("A", [1, 1e308 * 10, 3]), Series("B", [4, 5, 6])])',
    );

    final lines = _data(tester).lineBarsData;
    expect(lines.first.spots.where((s) => !s.isNull()), const [FlSpot(0, 1), FlSpot(2, 3)]);
    expect(lines.first.spots[1].isNull(), isTrue);
    expect(lines.last.spots, const [FlSpot(0, 4), FlSpot(1, 5), FlSpot(2, 6)]);
  });

  testWidgets('an area chart fills under its line in the line color at 0.15 opacity', (tester) async {
    const color = Color(0xFFFF0000);
    await pumpReply(
      tester,
      'root = AreaChart(["Mon", "Tue", "Wed"], [Series("Visits", [4, 12, 6])])',
      theme: const OpenUIThemeData(chartPalette: [color]),
    );

    final area = _line(tester);
    expect((area.color, area.belowBarData.show, area.belowBarData.color), (color, true, color.withValues(alpha: 0.15)));
  });

  testWidgets("an area's fill follows its curve", (tester) async {
    await pumpReply(tester, 'root = AreaChart(["Mon", "Tue", "Wed"], [Series("Visits", [4, 12, 6])], "natural")');

    final area = _line(tester);
    expect((area.spots.length > 3, area.belowBarData.show), (true, true));
  });

  testWidgets("draws its grid lines in the theme's border color", (tester) async {
    const color = Color(0xFF123456);
    await pumpReply(tester, 'root = $_visits)', theme: const OpenUIThemeData(border: color));

    expect(_data(tester).gridData.getDrawingHorizontalLine(0).color, color);
  });
}

// Every sample lies between the values of the two points it falls between.
void _expectWithinSegments(List<FlSpot> curve, List<FlSpot> points) {
  for (final s in curve) {
    final k = points.lastIndexWhere((p) => p.x <= s.x);
    final next = points[min(k + 1, points.length - 1)];
    final lo = min(points[k].y, next.y);
    final hi = max(points[k].y, next.y);
    expect(s.y, inInclusiveRange(lo - 1e-9, hi + 1e-9), reason: 'sample at x ${s.x}');
  }
}

double _maxChordDeviation(List<FlSpot> curve, List<FlSpot> points) {
  var worst = 0.0;
  for (final s in curve) {
    final k = min(points.lastIndexWhere((p) => p.x <= s.x), points.length - 2);
    final (a, b) = (points[k], points[k + 1]);
    final chord = a.y + (b.y - a.y) * (s.x - a.x) / (b.x - a.x);
    worst = max(worst, (s.y - chord).abs());
  }
  return worst;
}
