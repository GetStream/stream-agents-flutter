import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../openui_test_reply.dart';
import 'chart_test_support.dart';

const _twoPositive = 'BarChart(["Jan", "Feb"], [Series("Won", [12, 18]), Series("Lost", [5, 3])]';

List<BarChartGroupData> _groups(WidgetTester tester) => tester.widget<BarChart>(find.byType(BarChart)).data.barGroups;

List<(double, double)> _stack(BarChartRodData rod) => [for (final item in rod.rodStackItems) (item.fromY, item.toY)];

// A bar chart of [series] series over [categories] categories, every value 1.
String _crowded(int series, {String variant = 'grouped', int categories = 3}) {
  final labels = [for (var c = 0; c < categories; c++) '"C$c"'].join(', ');
  final values = List.filled(categories, 1).join(', ');
  return 'root = BarChart([$labels], [${[for (var s = 0; s < series; s++) 'Series("S$s", [$values])'].join(', ')}], '
      '"$variant")';
}

void main() {
  group('category labels', () {
    const names = [
      'Church of St. Sophia',
      'Ancient Theatre',
      'Plaošnik',
      "Samuel's Fortress",
      'St. John at Kaneo',
      'Monastery of St. Naum',
      'Bay of Bones',
    ];

    String barsOf(List<String> labels) =>
        'root = BarChart([${labels.map((l) => '"$l"').join(', ')}], '
        '[Series("Hours", [${[for (var i = 0; i < labels.length; i++) i + 1].join(', ')}])])';

    List<(String, Rect)> shownLabels(WidgetTester tester, List<String> labels) {
      final shown = [
        for (final label in labels)
          if (find.text(label).evaluate().isNotEmpty) (label, tester.getRect(find.text(label))),
      ];
      return shown..sort((a, b) => a.$2.left.compareTo(b.$2.left));
    }

    testWidgets('draws and counts repeated labels as a category each', (tester) async {
      await pumpReply(tester, 'root = BarChart(["Jan", "Jan"], [Series("A", [3, 5])])');

      expect(_groups(tester).map((group) => group.barRods.map((rod) => rod.toY)), [
        [3],
        [5],
      ]);
      expect(chartSummary(tester), 'Bar chart, 2 categories, values 3 to 5');
    });

    testWidgets('long labels that do not fit side by side thin out and never overlap', (tester) async {
      await pumpReply(tester, barsOf(names));

      final shown = shownLabels(tester, names);
      expect(shown.length, inInclusiveRange(2, names.length - 1));
      expect(shown.first.$1, names.first);
      for (var i = 1; i < shown.length; i++) {
        expect(shown[i].$2.left, greaterThanOrEqualTo(shown[i - 1].$2.right - 0.5), reason: '${shown[i].$1} overlaps');
      }
    });

    testWidgets('short labels are all shown', (tester) async {
      const months = ['Jan', 'Feb', 'Mar', 'Apr'];
      await pumpReply(tester, barsOf(months));

      expect(shownLabels(tester, months).map((e) => e.$1), months);
    });
  });

  group('grouped', () {
    testWidgets('each series gets its own rod in a category', (tester) async {
      await pumpReply(tester, 'root = $_twoPositive)');

      expect(_groups(tester).map((g) => g.barRods.map((r) => r.toY)), [
        [12, 5],
        [18, 3],
      ]);
    });

    testWidgets('omits the rod where a series has no value, rather than shifting the rest', (tester) async {
      await pumpReply(
        tester,
        'root = BarChart(["Jan", "Feb", "Mar"], [Series("A", [1, 1e308 * 10, 3]), Series("B", [4, 5, 6])])',
      );

      expect(_groups(tester).map((g) => g.barRods.map((r) => r.toY)), [
        [1, 4],
        [5],
        [3, 6],
      ]);
    });

    testWidgets("covers every category, not only the first series' own", (tester) async {
      await pumpReply(tester, 'root = BarChart(["Jan", "Feb"], [Series("Short", [1]), Series("Long", [2, 3])])');

      expect(_groups(tester).map((g) => g.barRods.map((r) => r.toY)), [
        [1, 2],
        [3],
      ]);
    });

    testWidgets('rods keep their width while the band has room', (tester) async {
      await pumpReply(tester, 'root = $_twoPositive)');

      final group = _groups(tester).first;
      expect(group.barRods.map((r) => r.width), [10, 10]);
      expect(group.barsSpace, 4);
    });

    testWidgets('rods and their gaps narrow alike between crowded categories', (tester) async {
      // Eight rods of 10 with 4 between them take 108. Three categories share
      // the 304 right of the 40 value gutter, less the plot's 16 inset.
      await pumpReply(tester, _crowded(8));

      final group = _groups(tester).first;
      const scale = (304 / 3 - 4) / 108;
      expect(group.barRods.map((r) => r.width), everyElement(closeTo(10 * scale, 1e-9)));
      expect(group.barsSpace, closeTo(4 * scale, 1e-9));
    });

    testWidgets('rods in a band too thin to keep their gap take 0.6 of it, as a stack does', (tester) async {
      // 40 categories share 304, 7.6 each; 7.6 less the gap is under 0.6 of it.
      await pumpReply(tester, _crowded(2, categories: 40));

      final group = _groups(tester).first;
      const scale = 304 / 40 * 0.6 / 24;
      expect(group.barRods.map((r) => r.width), everyElement(closeTo(10 * scale, 1e-9)));
      expect(group.barsSpace, closeTo(4 * scale, 1e-9));
    });
  });

  group('stacked', () {
    testWidgets('draws one rod per category', (tester) async {
      await pumpReply(tester, 'root = $_twoPositive, "stacked")');

      expect(_groups(tester).map((g) => g.barRods.length), [1, 1]);
    });

    testWidgets('runs a rod from zero to the sum of its positive values, in series order', (tester) async {
      await pumpReply(tester, 'root = $_twoPositive, "stacked")');

      final rod = _groups(tester).first.barRods.single;
      expect((rod.fromY, rod.toY), (0, 12 + 5));
      expect(_stack(rod), [(0, 12), (12, 12 + 5)]);
    });

    testWidgets('stacks negative values downward from zero', (tester) async {
      await pumpReply(tester, 'root = BarChart(["Jan"], [Series("A", [-3]), Series("B", [-4])], "stacked")');

      final rod = _groups(tester).single.barRods.single;
      expect((rod.fromY, rod.toY), (0, -3 - 4));
      expect(_stack(rod), [(0, -3), (-3, -3 - 4)]);
    });

    testWidgets('stacks each sign on its own, the rod spanning both sums', (tester) async {
      await pumpReply(
        tester,
        'root = BarChart(["Jan"], [Series("A", [6]), Series("B", [-2]), Series("C", [3])], "stacked")',
      );

      final rod = _groups(tester).single.barRods.single;
      expect((rod.fromY, rod.toY), (-2, 6 + 3));
      expect(_stack(rod), [(0, 6), (0, -2), (6, 6 + 3)]);
    });

    testWidgets('gives each part its series color', (tester) async {
      const palette = [Color(0xFF111111), Color(0xFF222222)];
      await pumpReply(tester, 'root = $_twoPositive, "stacked")', theme: const OpenUIThemeData(chartPalette: palette));

      expect(_groups(tester).first.barRods.single.rodStackItems.map((i) => i.color), palette);
    });

    testWidgets('leaves a series without a value in a category out of that stack', (tester) async {
      await pumpReply(
        tester,
        'root = BarChart(["Jan", "Feb"], [Series("A", [1, 2]), Series("B", [3, 1e308 * 10])], "stacked")',
      );

      expect(_stack(_groups(tester)[1].barRods.single), [(0, 2)]);
    });

    testWidgets("is as wide as the category's grouped rods", (tester) async {
      await pumpReply(tester, 'root = $_twoPositive, "stacked")');

      expect(_groups(tester).first.barRods.single.width, 10 + 4 + 10);
    });

    testWidgets('narrows to leave room between crowded categories', (tester) async {
      await pumpReply(tester, _crowded(8, variant: 'stacked'));

      expect(_groups(tester).first.barRods.single.width, closeTo(304 / 3 * 0.6, 1e-9));
    });

    testWidgets('has no width when the chart is narrower than its value gutter', (tester) async {
      final reply = await pumpReply(tester, 'root = $_twoPositive, "stacked")');
      await showAgainAt(tester, reply, 50);
      // The axis labels overflow a chart this narrow, whatever the layout.
      expect(tester.takeException(), isA<FlutterError>().having((e) => e.message, 'message', contains('overflowed')));

      expect(_groups(tester).first.barRods.single.width, 0);
    });

    testWidgets('draws a stack too thin to see without error', (tester) async {
      await pumpReply(tester, 'root = BarChart(["Big", "Tiny"], [Series("A", [1000000, 0.000000000001])], "stacked")');

      expect(tester.takeException(), isNull);
      expect(_groups(tester), hasLength(2));
    });
  });

  testWidgets("shows its axis labels in the theme's secondary text color", (tester) async {
    const color = Color(0xFF654321);
    await pumpReply(
      tester,
      'root = BarChart(["Jan"], [Series("S", [1])])',
      theme: const OpenUIThemeData(secondaryText: color),
    );

    final label = tester.widget<Text>(find.text('Jan'));
    expect((label.style?.color, label.style?.fontSize), (color, 10));
  });

  testWidgets("draws its grid lines in the theme's border color", (tester) async {
    const color = Color(0xFF123456);
    await pumpReply(
      tester,
      'root = BarChart(["Jan"], [Series("S", [1])])',
      theme: const OpenUIThemeData(border: color),
    );

    final grid = tester.widget<BarChart>(find.byType(BarChart)).data.gridData;
    expect(grid.getDrawingHorizontalLine(0).color, color);
  });

  group('height', () {
    testWidgets('is 220 by default', (tester) async {
      await pumpReply(tester, 'root = BarChart(["A"], [Series("S", [1])])');

      expect(plotOf(tester, BarChart).height, 220);
    });

    for (final (given, kept) in [(5, 60.0), (300, 300.0), (1e9, 1000.0), (-4, 220.0), (0, 220.0)]) {
      testWidgets('of $given draws a plot $kept tall, kept between 60 and 1000', (tester) async {
        tester.view.physicalSize = const Size(800, 2400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pumpReply(tester, 'root = BarChart(["A"], [Series("S", [1])], "grouped", "x", "y", $given)');

        expect(plotOf(tester, BarChart).height, kept);
      });
    }
  });
}
