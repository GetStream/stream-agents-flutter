import 'package:fl_chart/fl_chart.dart' as fl;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';

// The charts a reply shows, found by what they are read out as.
final _charts = find.bySemanticsLabel(RegExp('chart|Chart'));

// Draws `root = Card([program])`, after [before], as a reply of its own.
Future<TestReply> _draw(
  WidgetTester tester,
  String program, {
  bool isStreaming = false,
  OpenUIThemeData? theme,
  String before = '',
  List<TestTool> tools = const [],
}) async {
  await tester.pumpWidget(const SizedBox());
  final reply = await pumpReply(
    tester,
    '$before\nroot = Card([$program])',
    isStreaming: isStreaming,
    theme: theme,
    tools: tools,
  );
  await tester.pump();
  return reply;
}

// Draws [chart] whose data comes from [query] of [tools], once it has run.
Future<void> _drawQueried(WidgetTester tester, String chart, String query, List<TestTool> tools) async {
  await _draw(tester, chart, before: query, tools: tools);
  await tester.pumpAndSettle();
}

// Any chart the charting library draws.
final _drawn = find.byWidgetPredicate(
  (widget) =>
      widget is fl.BarChart ||
      widget is fl.LineChart ||
      widget is fl.PieChart ||
      widget is fl.RadarChart ||
      widget is fl.ScatterChart,
);

// What the chart shown is read out as.
String _label(WidgetTester tester) => tester.getSemantics(_charts).label;

// The bars drawn, category by category, each as the values of its bars.
List<List<double>> _bars(WidgetTester tester) => [
  for (final group in tester.widget<fl.BarChart>(find.byType(fl.BarChart)).data.barGroups)
    [for (final rod in group.barRods) rod.toY],
];

// The bars drawn, as each category's bar and the parts it is stacked of.
List<List<(double, double)>> _stacks(WidgetTester tester) => [
  for (final group in tester.widget<fl.BarChart>(find.byType(fl.BarChart)).data.barGroups)
    for (final rod in group.barRods) [for (final item in rod.rodStackItems) (item.fromY, item.toY)],
];

// The lines drawn, each as its points `x: y`.
List<List<String>> _lines(WidgetTester tester) => [
  for (final line in tester.widget<fl.LineChart>(find.byType(fl.LineChart)).data.lineBarsData)
    [for (final spot in line.spots) '${spot.x}: ${spot.y}'],
];

// The values of the slices of the pie drawn.
List<double> _slices(WidgetTester tester) => [
  for (final section in tester.widget<fl.PieChart>(find.byType(fl.PieChart)).data.sections) section.value,
];

const _two = 'BarChart(["Q1", "Q2", "Q3"], [Series("Open", [4, 5, 6]), Series("Closed", [1, 2, 3])]';

void main() {
  group('cartesian charts', () {
    testWidgets('a BarChart draws a series for each Series, with the value at each label', (tester) async {
      await _draw(tester, '$_two)');

      expect(_label(tester), 'Bar chart, 2 series: Open, Closed, 3 categories, values 1 to 6');
      expect(_bars(tester), [
        [4, 1],
        [5, 2],
        [6, 3],
      ]);
    });

    testWidgets('a stacked variant stacks the bars, and the axis labels carry over', (tester) async {
      await _draw(tester, '$_two, "stacked", "Quarter", "Tickets")');

      expect(_label(tester), startsWith('Bar chart, Quarter on the x axis, Tickets on the y axis'));
      expect(_stacks(tester), [
        [(0, 4), (4, 5)],
        [(0, 5), (5, 7)],
        [(0, 6), (6, 9)],
      ]);
    });

    testWidgets('a HorizontalBarChart draws horizontal bars, grouped or stacked', (tester) async {
      await _draw(tester, 'HorizontalBarChart(["A", "B"], [Series("S", [1, 2]), Series("T", [3, 4])])');
      expect(_label(tester), startsWith('Horizontal bar chart'));
      expect(_bars(tester), [
        [1, 3],
        [2, 4],
      ]);

      await _draw(tester, 'HorizontalBarChart(["A", "B"], [Series("S", [1, 2]), Series("T", [3, 4])], "stacked")');
      expect(_stacks(tester), [
        [(0, 1), (1, 4)],
        [(0, 2), (2, 6)],
      ]);
    });

    testWidgets('a LineChart and an AreaChart draw their linear curve', (tester) async {
      await _draw(tester, 'LineChart(["A", "B", "C"], [Series("S", [1, 3, 2])], "linear")');
      expect(_label(tester), startsWith('Line chart'));
      final line = tester.widget<fl.LineChart>(find.byType(fl.LineChart)).data.lineBarsData.single;
      expect((line.isStepLineChart, line.isCurved, line.belowBarData.show), (false, false, false));
      expect(_lines(tester), [
        ['0.0: 1.0', '1.0: 3.0', '2.0: 2.0'],
      ]);

      await _draw(tester, 'AreaChart(["A", "B", "C"], [Series("S", [1, 3, 2])], "linear")');
      expect(_label(tester), startsWith('Area chart'));
      final area = tester.widget<fl.LineChart>(find.byType(fl.LineChart)).data.lineBarsData.single;
      expect((area.isStepLineChart, area.belowBarData.show), (false, true));
      expect(_lines(tester).single, hasLength(3));
    });

    testWidgets('a LineChart and an AreaChart draw their natural curve', (tester) async {
      for (final kind in ['LineChart', 'AreaChart']) {
        await _draw(tester, '$kind(["A", "B", "C"], [Series("S", [1, 3, 2])], "natural")');

        final line = _lines(tester).single;
        expect(line.length, greaterThan(3), reason: kind);
        expect(line, containsAllInOrder(['0.0: 1.0', '1.0: 3.0', '2.0: 2.0']), reason: kind);
        final drawn = tester.widget<fl.LineChart>(find.byType(fl.LineChart)).data.lineBarsData.single;
        expect(drawn.belowBarData.show, kind == 'AreaChart', reason: kind);
      }
    });

    testWidgets('a LineChart and an AreaChart draw their step curve', (tester) async {
      for (final kind in ['LineChart', 'AreaChart']) {
        await _draw(tester, '$kind(["A", "B", "C"], [Series("S", [1, 3, 2])], "step")');

        final line = tester.widget<fl.LineChart>(find.byType(fl.LineChart)).data.lineBarsData.single;
        expect(line.isStepLineChart, isTrue, reason: kind);
        expect(line.belowBarData.show, kind == 'AreaChart', reason: kind);
      }
    });

    testWidgets('a RadarChart draws a polygon for each Series over its labels', (tester) async {
      await _draw(tester, 'RadarChart(["Speed", "Power", "Range"], [Series("A", [3, 4, 5])])');

      expect(_label(tester), 'Radar chart, 3 categories, values 3 to 5');
      final radar = tester.widget<fl.RadarChart>(find.byType(fl.RadarChart));
      expect([for (final entry in radar.data.dataSets.first.dataEntries) entry.value], [3, 4, 5]);
      expect([for (var i = 0; i < 3; i++) radar.data.getTitle!(i, 0).text], ['Speed', 'Power', 'Range']);
    });

    testWidgets('a value that is not finite is left out, and a huge one is clamped to 1e15', (tester) async {
      await _draw(tester, 'BarChart(["A", "B", "C"], [Series("S", [1e308 * 10, 1e20, -1e20])])');

      expect(_label(tester), 'Bar chart, 2 categories, values -1000000000000000 to 1000000000000000');
      expect(_bars(tester), [
        [1e15],
        [-1e15],
      ]);
      expect(find.text('A'), findsNothing);
      expect(find.text('B'), findsOneWidget);
      expect(find.text('C'), findsOneWidget);
    });

    testWidgets('a value without a label is left out, and a label without a value has none', (tester) async {
      await _draw(tester, 'LineChart(["A", "B"], [Series("S", [1, 2, 3]), Series("T", [5])])');

      expect(_lines(tester), [
        ['0.0: 1.0', '1.0: 2.0'],
        ['0.0: 5.0'],
      ]);
    });

    testWidgets('a height is kept between 60 and 1000', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _draw(tester, 'BarChart(["A"], [Series("S", [1])])');
      final standard = tester.getSize(_charts).height;

      for (final (given, kept) in [(5, 60.0), (300, 300.0), (1e9, 1000.0), (-4, standard), (0, standard)]) {
        await _draw(tester, 'BarChart(["A"], [Series("S", [1])], "grouped", "x", "y", $given)');
        expect(tester.getSize(_charts).height, kept, reason: 'height $given');
      }
    });

    testWidgets('a height sets the plot height, and without one the chart keeps its own', (tester) async {
      await _draw(tester, 'BarChart(["A"], [Series("S", [1])])');
      final standard = tester.getSize(_charts).height;

      await _draw(tester, 'BarChart(["A"], [Series("S", [1])], "grouped", "x", "y", 300)');
      expect(tester.getSize(_charts).height, 300);
      expect(standard, isNot(300));
    });

    testWidgets('a chart with nothing to draw shows nothing', (tester) async {
      await _draw(tester, 'BarChart([], [])');
      expect(_charts, findsNothing);
      expect(find.byType(fl.BarChart), findsNothing);

      await _draw(tester, 'BarChart(["A"], [Series("S", ["x"])])');
      expect(_charts, findsNothing);
      expect(find.byType(fl.BarChart), findsNothing);
    });

    testWidgets('a chart draws the points that have arrived while the reply streams, and the rest after', (
      tester,
    ) async {
      final reply = await pumpReply(
        tester,
        'root = Card([BarChart(["A", "B"], [s])])\ns = Series("S", [1',
        isStreaming: true,
      );
      expect(_bars(tester), [
        [1],
      ]);

      await reply.update('root = Card([BarChart(["A", "B"], [s])])\ns = Series("S", [1, 2])', isStreaming: false);
      await tester.pump();

      expect(_bars(tester), [
        [1],
        [2],
      ]);
    });

    testWidgets("rows from a tool's result give a series for each label after the first", (tester) async {
      await _drawQueried(tester, 'BarChart(["Quarter", "Open", "Closed"], q)', 'q = Query("rows", {}, [])', [
        TestTool(
          'rows',
          output: const [
            ['Q1', 4, 1],
            ['Q2', 5, 2],
          ],
        ),
      ]);

      expect(_label(tester), startsWith('Bar chart, 2 series: Open, Closed, 2 categories'));
      expect(_bars(tester), [
        [4, 1],
        [5, 2],
      ]);
    });

    testWidgets('a row cell that is not a number, or is missing, is a zero, as the language coerces it', (
      tester,
    ) async {
      await _drawQueried(tester, 'BarChart(["Quarter", "Open", "Closed"], q)', 'q = Query("rows", {}, [])', [
        TestTool(
          'rows',
          output: const [
            ['Q1', 'x', 1],
            ['Q2', 5],
          ],
        ),
      ]);

      expect(_bars(tester), [
        [0, 1],
        [5, 0],
      ]);
    });

    testWidgets("series from a tool's result keep a name that isn't text, and numeric strings plot as numbers", (
      tester,
    ) async {
      await _drawQueried(tester, 'BarChart(["Q1", "Q2"], q)', 'q = Query("series", {}, [])', [
        TestTool(
          'series',
          output: const [
            {
              'category': 2024,
              'values': ['4', 5],
            },
            {
              'category': 2025,
              'values': [6, '7'],
            },
          ],
        ),
      ]);

      expect(_label(tester), startsWith('Bar chart, 2 series: 2024, 2025'));
      expect(_bars(tester), [
        [4, 6],
        [5, 7],
      ]);
    });

    testWidgets("literal rows and Slice components, which the library's schema drops, draw nothing", (tester) async {
      await _draw(tester, 'BarChart(["Quarter", "Open"], [["Q1", 4], ["Q2", 5]])');
      expect(_charts, findsNothing);
      expect(_drawn, findsNothing);

      await _draw(tester, 'PieChart([Slice("A", 1), Slice("B", 3)], [])');
      expect(_charts, findsNothing);
      expect(_drawn, findsNothing);
    });
  });

  group('charts of parts', () {
    testWidgets('a PieChart draws a slice for each label and value', (tester) async {
      await _draw(tester, 'PieChart(["A", "B"], [30, 70])');

      expect(_label(tester), 'Pie chart, 2 slices: A, B, largest B at 70 percent');
      expect(_slices(tester), [30, 70]);
      final pie = tester.widget<fl.PieChart>(find.byType(fl.PieChart));
      expect(pie.data.centerSpaceRadius, 0);
    });

    testWidgets('a donut variant draws a ring, and a semiCircular appearance a half', (tester) async {
      await _draw(tester, 'PieChart(["A", "B"], [30, 70], "donut")');
      expect(tester.widget<fl.PieChart>(find.byType(fl.PieChart)).data.centerSpaceRadius, greaterThan(0));

      await _draw(tester, 'PieChart(["A", "B"], [30, 70])');
      final full = tester.getSize(_charts);
      await _draw(tester, 'PieChart(["A", "B"], [30, 70], "pie", "semiCircular")');
      final half = tester.widget<fl.PieChart>(find.byType(fl.PieChart));
      // The lower half is a slice drawn in no color.
      expect(half.data.sections.last.color.a, 0);
      expect(tester.getSize(_charts).height, lessThan(full.height));
    });

    testWidgets('a label past the last value is a slice of nothing', (tester) async {
      await _draw(tester, 'PieChart(["A", "B", "C"], [30])');

      expect(_slices(tester), [30]);
      expect(_label(tester), startsWith('Pie chart, 1 slice: A'));
    });

    testWidgets('parts with no value above zero, and a radar with fewer than three spokes, draw nothing', (
      tester,
    ) async {
      for (final program in [
        'PieChart(["A", "B"], [0, -3])',
        'RadialChart(["A"], [0])',
        'SingleStackedBarChart(["A"], [0])',
        'RadarChart(["A", "B"], [Series("S", [1, 2])])',
      ]) {
        await _draw(tester, program);
        expect(_charts, findsNothing, reason: program);
        expect(_drawn, findsNothing, reason: program);
      }
    });

    testWidgets("values from a tool's result that are numeric strings are plotted as numbers", (tester) async {
      await _drawQueried(tester, 'PieChart(["A", "B"], q)', 'q = Query("vals", {}, [])', [
        TestTool('vals', output: const ['30', 70]),
      ]);

      expect(_slices(tester), [30, 70]);
    });

    testWidgets('Slice components from a variable, without values, draw the legacy form', (tester) async {
      await _draw(tester, r'PieChart($d, [])', before: r'$d = [Slice("A", 1), Slice("B", 3)]');

      expect(_label(tester), startsWith('Pie chart, 2 slices: A, B'));
      expect(_slices(tester), [1, 3]);
    });

    testWidgets('a RadialChart and a SingleStackedBarChart draw their parts', (tester) async {
      await _draw(tester, 'RadialChart(["A", "B"], [40, 60])');
      expect(_label(tester), 'Radial chart, 2 rings: A, B, values 40 to 60');

      await _draw(tester, 'SingleStackedBarChart(["A", "B"], [40, 60])');
      expect(_label(tester), 'Single stacked bar chart, 2 parts: A, B, largest B at 60 percent');
    });
  });

  group('ScatterChart', () {
    // The points drawn, each as `x: y`.
    List<String> points(WidgetTester tester) => [
      for (final spot in tester.widget<fl.ScatterChart>(find.byType(fl.ScatterChart)).data.scatterSpots)
        '${spot.x}: ${spot.y}',
    ];

    testWidgets('draws a series for each dataset, with its points as numbers', (tester) async {
      await _draw(
        tester,
        'ScatterChart([ScatterSeries("A", [Point(1, 2), Point(3.5, 4)]), ScatterSeries("B", [Point(5, 6)])], "Weight", "Height")',
      );

      expect(
        _label(tester),
        startsWith('Scatter chart, Weight on the x axis, Height on the y axis, 2 series: A, B, 3 points'),
      );
      expect(points(tester), ['1.0: 2.0', '3.5: 4.0', '5.0: 6.0']);
      final colors = [
        for (final spot in tester.widget<fl.ScatterChart>(find.byType(fl.ScatterChart)).data.scatterSpots)
          (spot.dotPainter as fl.FlDotCirclePainter).color,
      ];
      expect(colors[0], colors[1]);
      expect(colors[2], isNot(colors[0]));
    });

    testWidgets('sizes the dots by z when a point has one', (tester) async {
      await _draw(tester, 'ScatterChart([ScatterSeries("A", [Point(1, 2, 10), Point(3, 4)])])');

      expect(_label(tester), startsWith('Bubble chart'));
      final radii = [
        for (final spot in tester.widget<fl.ScatterChart>(find.byType(fl.ScatterChart)).data.scatterSpots)
          (spot.dotPainter as fl.FlDotCirclePainter).radius,
      ];
      expect(radii.first, greaterThan(radii.last));
    });

    testWidgets('leaves out a point whose x or y is not a number', (tester) async {
      await _draw(tester, 'ScatterChart([ScatterSeries("A", [Point("x", 2), Point(3, 4)])])');

      expect(points(tester), ['3.0: 4.0']);
    });
  });

  group('colors', () {
    const palette = [Color(0xFF112233), Color(0xFF445566)];

    testWidgets("a palette in the renderer theme paints a single stacked bar's parts", (tester) async {
      await _draw(
        tester,
        'SingleStackedBarChart(["A", "B"], [40, 60])',
        theme: const OpenUIThemeData(chartPalette: palette),
      );

      final painted = find.descendant(of: _charts, matching: find.byType(CustomPaint));
      expect(
        tester.renderObject(painted.last),
        paints
          ..rect(color: palette[0])
          ..rect(color: palette[1]),
      );
    });

    // A BarChart of nine series, one bar each, so the palette has to wrap.
    final nine = 'BarChart(["A"], [${[for (var i = 0; i < 9; i++) 'Series("S$i", [${i + 1}])'].join(', ')}])';

    // The colors the drawn bars are in, series by series.
    List<Color> barColors(WidgetTester tester) => [
      for (final rod in tester.widget<fl.BarChart>(find.byType(fl.BarChart)).data.barGroups.single.barRods) rod.color!,
    ];

    testWidgets('without a chart palette, the series take the default palette, wrapping', (tester) async {
      await _draw(tester, nine);

      const defaults = [
        Color(0xFF4078F5),
        Color(0xFF1CB59E),
        Color(0xFFFA9E29),
        Color(0xFFE04A75),
        Color(0xFF8C61ED),
        Color(0xFF29ADE0),
        Color(0xFF9EB833),
        Color(0xFFED6945),
      ];
      expect(barColors(tester), [...defaults, defaults.first]);
    });

    testWidgets('a chart palette in the renderer theme takes the place of the default one', (tester) async {
      await _draw(tester, nine, theme: const OpenUIThemeData(chartPalette: palette));

      expect(barColors(tester), [for (var i = 0; i < 9; i++) palette[i % palette.length]]);
    });

    testWidgets('an empty chart palette in the renderer theme draws with the default one', (tester) async {
      await _draw(tester, nine);
      final defaults = barColors(tester);

      await _draw(tester, nine, theme: const OpenUIThemeData(chartPalette: []));

      expect(barColors(tester), defaults);
    });

    testWidgets("the legend's text and the chart's chrome take the renderer theme's colors", (tester) async {
      const secondary = Color(0xFF123456);
      const border = Color(0xFF654321);
      await _draw(
        tester,
        'PieChart(["A", "B"], [40, 60]), BarChart(["Q1"], [Series("S", [1])])',
        theme: const OpenUIThemeData(secondaryText: secondary, border: border),
      );

      expect(tester.widget<Text>(find.text('A')).style!.color, secondary);
      final grid = tester.widget<fl.BarChart>(find.byType(fl.BarChart)).data.gridData;
      expect(grid.getDrawingHorizontalLine(0).color, border);
    });
  });
}
