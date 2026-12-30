import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../openui_test_reply.dart';

const _line = 'root = LineChart(["Jan", "Feb"], [Series("Sales", [10, 25])])';

Color _lineColor(WidgetTester tester) =>
    tester.widget<LineChart>(find.byType(LineChart)).data.lineBarsData.single.color!;

void main() {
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
}
