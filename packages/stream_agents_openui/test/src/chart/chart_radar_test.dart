import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../openui_test_reply.dart';
import 'chart_test_support.dart';

const _twoSeries =
    'root = RadarChart(["Speed", "Range", "Price"], [Series("Car", [8, 5, 4]), Series("Bike", [3, 2, 9])])';

RadarChartData _data(WidgetTester tester) => tester.widget<RadarChart>(find.byType(RadarChart)).data;

// Where the [index]-th series sits on each spoke.
List<double> _values(WidgetTester tester, int index) =>
    _data(tester).dataSets[index].dataEntries.map((e) => e.value).toList();

void main() {
  testWidgets('draws a spoke per category, in axis order', (tester) async {
    await pumpReply(tester, _twoSeries);

    final data = _data(tester);
    expect([for (var i = 0; i < data.titleCount; i++) data.getTitle!(i, 0).text], ['Speed', 'Range', 'Price']);
  });

  testWidgets('fills each series in its color at 0.2 opacity, outlined in it', (tester) async {
    const palette = [Color(0xFF112233), Color(0xFF445566)];
    await pumpReply(tester, _twoSeries, theme: const OpenUIThemeData(chartPalette: palette));

    expect(_data(tester).dataSets.take(2).map((s) => (s.fillColor, s.borderColor)), [
      for (final color in palette) (color.withValues(alpha: 0.2), color),
    ]);
  });

  testWidgets('measures from a center of zero, which it draws invisibly', (tester) async {
    // The smallest value is 2; fl_chart puts the smallest value plotted at the
    // center, so the chart has to plot a zero for the center to be zero.
    await pumpReply(tester, _twoSeries);

    final data = _data(tester);
    expect((data.isMinValueAtCenter, data.minEntry.value), (true, 0));
    expect((data.dataSets.last.fillColor, data.dataSets.last.borderColor), (Colors.transparent, Colors.transparent));
  });

  testWidgets('puts a negative value at the center', (tester) async {
    await pumpReply(tester, 'root = RadarChart(["Speed", "Range", "Price"], [Series("A", [4, -2, 3])])');

    expect(_values(tester, 0), [4, 0, 3]);
  });

  testWidgets('puts a category the series has no value for at the center', (tester) async {
    await pumpReply(
      tester,
      'root = RadarChart(["Speed", "Range", "Price"], [Series("A", [4, 5, 3]), Series("B", [2, 1e308 * 10, 1])])',
    );

    expect(_values(tester, 1), [2, 0, 1]);
  });

  testWidgets('shows nothing with fewer than three categories, which make no shape', (tester) async {
    await pumpReply(tester, 'root = RadarChart(["Speed", "Range"], [Series("A", [4, 5]), Series("B", [2, 1])])');

    expect(find.byType(RadarChart), findsNothing);
    expect(find.text('A'), findsNothing);
  });

  testWidgets("draws its rings, spokes and edge in the theme's border color", (tester) async {
    const grid = Color(0xFFABCDEF);
    await pumpReply(tester, _twoSeries, theme: const OpenUIThemeData(border: grid));

    final data = _data(tester);
    expect([data.tickBorderData.color, data.gridBorderData.color, data.radarBorderData.color], [grid, grid, grid]);
  });

  testWidgets("labels its spokes in the theme's secondary text color, and paints no ring values", (tester) async {
    const color = Color(0xFF654321);
    await pumpReply(tester, _twoSeries, theme: const OpenUIThemeData(secondaryText: color));

    final data = _data(tester);
    expect((data.titleTextStyle!.fontSize, data.titleTextStyle!.color), (10, color));
    expect((data.ticksTextStyle!.color, data.ticksTextStyle!.fontSize), (Colors.transparent, 0));
  });

  testWidgets('cuts a label wider than a third of the chart without splitting an emoji', (tester) async {
    const long = 'AB🔋🔋🔋🔋🔋🔋🔋🔋🔋🔋🔋🔋🔋🔋🔋🔋🔋🔋🔋🔋';
    await pumpReply(tester, 'root = RadarChart(["$long", "Range", "Price"], [Series("A", [4, 5, 3])])');

    final label = _data(tester).getTitle!(0, 0).text;
    final kept = label.substring(0, label.length - 1);
    expect(label, endsWith('…'));
    // Cut inside the run of emoji, not before it, so a split one would show.
    expect(kept.characters.length, greaterThan(2));
    expect(long.characters.take(kept.characters.length).string, kept);
  });

  testWidgets('names two series in a legend', (tester) async {
    await pumpReply(tester, _twoSeries);

    expect(tester.getCenter(find.text('Car')).dx, lessThan(tester.getCenter(find.text('Bike')).dx));
  });

  testWidgets('describes itself by its series and spokes', (tester) async {
    await pumpReply(tester, _twoSeries);

    expect(chartSummary(tester), 'Radar chart, 2 series: Car, Bike, 3 categories, values 2 to 9');
  });

  testWidgets('describes a negative value where it sits, at zero', (tester) async {
    await pumpReply(tester, 'root = RadarChart(["Speed", "Range", "Price"], [Series("A", [-5, 3, 10])])');

    expect(chartSummary(tester), contains('values 0 to 10'));
  });

  testWidgets('counts the categories of every series together', (tester) async {
    await pumpReply(
      tester,
      'root = RadarChart(["Speed", "Range", "Price"], '
      '[Series("A", [1, 2, 1e308 * 10]), Series("B", [1, 1e308 * 10, 2])])',
    );

    expect(chartSummary(tester), contains('3 categories'));
  });
}
