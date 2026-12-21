import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../openui_test_reply.dart';

const _line = 'root = LineChart(["Jan", "Feb"], [Series("Sales", [10, 25])])';

Color _lineColor(WidgetTester tester) =>
    tester.widget<LineChart>(find.byType(LineChart)).data.lineBarsData.single.color!;

void main() {
  testWidgets('draws its series in the default palette when the theme sets none', (tester) async {
    await pumpReply(tester, _line);

    expect(_lineColor(tester), const Color(0xFF4078F5));
  });

  testWidgets("draws its series in the chart palette of the app's OpenUI theme", (tester) async {
    await pumpReply(tester, _line, appTheme: const OpenUIThemeData(chartPalette: [Color(0xFFFF0000)]));

    expect(_lineColor(tester), const Color(0xFFFF0000));
  });

  testWidgets("takes the renderer's palette over the app's", (tester) async {
    await pumpReply(
      tester,
      _line,
      theme: const OpenUIThemeData(chartPalette: [Color(0xFF0000FF)]),
      appTheme: const OpenUIThemeData(chartPalette: [Color(0xFFFF0000)]),
    );

    expect(_lineColor(tester), const Color(0xFF0000FF));
  });

  testWidgets('cycles a palette shorter than the data', (tester) async {
    await pumpReply(
      tester,
      'root = PieChart(["A", "B", "C"], [40, 35, 25])',
      theme: const OpenUIThemeData(chartPalette: [Color(0xFFFF0000), Color(0xFF00FF00)]),
    );

    expect(tester.widget<PieChart>(find.byType(PieChart)).data.sections.map((s) => s.color), const [
      Color(0xFFFF0000),
      Color(0xFF00FF00),
      Color(0xFFFF0000),
    ]);
  });

  testWidgets('falls back to the default palette for an empty one', (tester) async {
    await pumpReply(tester, _line, theme: const OpenUIThemeData(chartPalette: []));

    expect(_lineColor(tester), const Color(0xFF4078F5));
  });
}
