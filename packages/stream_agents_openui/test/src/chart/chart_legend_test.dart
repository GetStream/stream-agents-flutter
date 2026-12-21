import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../openui_test_reply.dart';
import 'chart_test_support.dart';

const _twoLines =
    'root = LineChart(["Jan", "Feb", "Mar"], [Series("Sales", [10, 25, 18]), Series("Costs", [6, 12, 15])])';

final class _Dutch extends DefaultOpenUITranslations {
  const _Dutch();

  @override
  String get unnamedChartSeries => 'Reeks';
}

void main() {
  testWidgets('names every series of a multi-series chart, each beside a swatch of its color', (tester) async {
    const palette = [Color(0xFFFF0000), Color(0xFF00FF00)];
    await pumpReply(tester, _twoLines, theme: const OpenUIThemeData(chartPalette: palette));

    expect([legendSwatch(tester, 'Sales'), legendSwatch(tester, 'Costs')], palette);
  });

  testWidgets('is left off a single-series chart', (tester) async {
    await pumpReply(tester, 'root = LineChart(["Jan", "Feb"], [Series("Sales", [10, 25])])');

    expect(find.text('Sales'), findsNothing);
  });

  testWidgets('sits under the plot', (tester) async {
    await pumpReply(tester, _twoLines);

    expect(tester.getTopLeft(find.text('Sales')).dy, greaterThan(tester.getBottomLeft(find.byType(LineChart)).dy));
  });

  testWidgets("shows its names in the theme's secondary text color, 11 high", (tester) async {
    const color = Color(0xFF123456);
    await pumpReply(tester, _twoLines, theme: const OpenUIThemeData(secondaryText: color));

    final style = tester.widget<Text>(find.text('Sales')).style!;
    expect((style.color, style.fontSize), (color, 11));
  });

  testWidgets('ellipsizes a long name instead of overflowing', (tester) async {
    await pumpReply(
      tester,
      'root = LineChart(["Jan"], [Series("${'A very long series name ' * 6}", [1]), Series("B", [2])])',
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('wraps onto a second run when the entries do not fit', (tester) async {
    await pumpReply(
      tester,
      'root = LineChart(["Jan"], [${[for (var i = 0; i < 8; i++) 'Series("Series number $i", [1])'].join(', ')}])',
    );

    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('Series number 7')).dy,
      greaterThan(tester.getTopLeft(find.text('Series number 0')).dy),
    );
  });

  testWidgets('scales its swatches with the text', (tester) async {
    final reply = await pumpReply(tester, _twoLines);
    await showAgain(
      tester,
      reply,
      (view) => MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: view,
      ),
    );

    final entry = find.ancestor(of: find.text('Sales'), matching: find.byType(Row)).first;
    expect(
      tester.getSize(find.descendant(of: entry, matching: find.byType(Container))).width,
      closeTo(11 * 2 * 0.9, 0.01),
    );
  });

  testWidgets("names a series the data left unnamed in the translations' words", (tester) async {
    final reply = await pumpReply(tester, 'root = BarChart(["Jan"], [Series("", [1]), Series("Costs", [2])])');
    expect(find.text('Series'), findsOneWidget);

    await showAgain(tester, reply, (view) => OpenUITranslationsScope(translations: const _Dutch(), child: view));
    expect(find.text('Reeks'), findsOneWidget);
  });

  testWidgets('is left out of the semantics tree, the summary naming the series instead', (tester) async {
    await pumpReply(tester, _twoLines);

    expect(chartSummary(tester), contains('2 series: Sales, Costs'));
    expect(find.bySemanticsLabel('Costs'), findsNothing);
  });
}
