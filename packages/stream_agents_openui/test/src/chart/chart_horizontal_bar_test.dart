import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../openui_test_reply.dart';
import 'chart_test_support.dart';

const _regions = 'root = HorizontalBarChart(["North", "South"], [Series("Won", [12, 18])])';

// A horizontal bar chart of [series] series over [count] categories.
String _rows(int count, {int series = 1, String variant = 'grouped'}) {
  final labels = [for (var i = 0; i < count; i++) '"Row $i"'].join(', ');
  final values = [for (var i = 0; i < count; i++) i + 1].join(', ');
  return 'root = HorizontalBarChart([$labels], '
      '[${[for (var s = 0; s < series; s++) 'Series("S$s", [$values])'].join(', ')}], "$variant")';
}

BarChart _chart(WidgetTester tester) => tester.widget<BarChart>(find.byType(BarChart));

// The width `fl_chart` reserves for the category labels, which it lays out as
// bottom titles before turning the chart.
double _categoryGutter(WidgetTester tester) => _chart(tester).data.titlesData.bottomTitles.sideTitles.reservedSize;

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('puts the first category at the top', (tester) async {
    await pumpReply(tester, _regions);

    expect(tester.getCenter(find.text('North')).dy, lessThan(tester.getCenter(find.text('South')).dy));
  });

  testWidgets('puts the value axis below the bars, its values running left to right', (tester) async {
    await pumpReply(tester, _regions);

    expect(tester.getCenter(find.text('0')).dy, greaterThan(tester.getCenter(find.text('South')).dy));
    expect(tester.getCenter(find.text('0')).dx, lessThan(tester.getCenter(find.text('10')).dx));
  });

  testWidgets('keeps its category labels at the left in a right-to-left layout', (tester) async {
    final reply = await pumpReply(tester, _regions);
    await showAgain(tester, reply, (view) => Directionality(textDirection: TextDirection.rtl, child: view));

    expect(tester.getCenter(find.text('North')).dx, lessThan(tester.getCenter(find.text('10')).dx));
    expect(tester.getCenter(find.text('0')).dx, lessThan(tester.getCenter(find.text('10')).dx));
  });

  testWidgets('stacks like a vertical bar chart: one rod per category', (tester) async {
    await pumpReply(tester, _rows(2, series: 2, variant: 'stacked'));

    expect(_chart(tester).data.barGroups.map((g) => g.barRods.length), [1, 1]);
  });

  group('height', () {
    testWidgets('grows a row per category', (tester) async {
      _tall(tester);
      await pumpReply(tester, _rows(10));

      // 34 per row plus 40 for the value axis.
      expect(plotOf(tester, BarChart).height, 10 * 34 + 40);
    });

    testWidgets('stays at least 160', (tester) async {
      await pumpReply(tester, _rows(2));

      expect(plotOf(tester, BarChart).height, 160);
    });

    testWidgets('stops at 1000', (tester) async {
      _tall(tester);
      await pumpReply(tester, _rows(40));

      expect(plotOf(tester, BarChart).height, 1000);
    });

    testWidgets("gives each row room for the category's grouped bars", (tester) async {
      _tall(tester);
      await pumpReply(tester, _rows(10, series: 4));

      // Four rods of 10 with 4 between them, plus 12 of air.
      expect(plotOf(tester, BarChart).height, 10 * (4 * 10 + 3 * 4 + 12) + 40);
    });

    testWidgets('narrows grouped bars that the 1000 cap leaves too little room', (tester) async {
      _tall(tester);
      await pumpReply(tester, _rows(30, series: 3));

      final group = _chart(tester).data.barGroups.first;
      final footprint = group.barRods.fold<double>(0, (sum, rod) => sum + rod.width) + 2 * group.barsSpace;
      expect(plotOf(tester, BarChart).height, 1000);
      expect(footprint, lessThan(1000 / 30));
    });

    testWidgets('keeps a stacked row 34 tall, one bar whatever the series', (tester) async {
      _tall(tester);
      await pumpReply(tester, _rows(10, series: 4, variant: 'stacked'));

      expect(plotOf(tester, BarChart).height, 10 * 34 + 40);
    });
  });

  group('category column', () {
    testWidgets('fits the widest label whole, narrower than the 40% cap', (tester) async {
      await pumpReply(tester, _regions);

      expect(tester.renderObject<RenderParagraph>(find.text('South')).didExceedMaxLines, isFalse);
      // 360 wide, less the plot's 16 right inset.
      expect(_categoryGutter(tester), lessThan((360 - 16) * 0.4 + 8));
    });

    testWidgets('takes at most 40% of the width, ellipsizing a label too long for it', (tester) async {
      const long = 'A category name far too long to show whole';
      await pumpReply(tester, 'root = HorizontalBarChart(["$long"], [Series("S", [1])])');

      expect(_categoryGutter(tester), (360 - 16) * 0.4 + 8);
      expect(tester.renderObject<RenderParagraph>(find.text(long)).didExceedMaxLines, isTrue);
    });

    testWidgets('widens with the text scale', (tester) async {
      final reply = await pumpReply(tester, _regions);
      final normal = _categoryGutter(tester);

      await showAgain(
        tester,
        reply,
        (view) => MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: view,
        ),
      );

      // The glyphs double; the letter spacing and the 8 between a label and
      // its bars don't.
      expect(_categoryGutter(tester) - 8, greaterThan((normal - 8) * 1.9));
    });
  });

  group('value axis', () {
    testWidgets('labels its round end', (tester) async {
      await pumpReply(tester, 'root = HorizontalBarChart(["A", "B"], [Series("S", [20, 5])])');

      expect(find.text('20'), findsOneWidget);
    });

    testWidgets("leaves a negative minimum's own label off", (tester) async {
      await pumpReply(tester, 'root = HorizontalBarChart(["A", "B"], [Series("S", [20, -1])])');

      // The axis counts in fives; side by side, "-1" would run into the "0".
      expect(find.text('-1'), findsNothing);
    });

    testWidgets("leaves the largest value's own label off", (tester) async {
      await pumpReply(tester, 'root = HorizontalBarChart(["A", "B"], [Series("S", [12, 23])])');

      // The axis counts in fives; side by side, "23" would run into "20".
      expect(find.text('20'), findsOneWidget);
      expect(find.text('23'), findsNothing);
    });
  });

  testWidgets('names two series in a legend, and a single series in none', (tester) async {
    await pumpReply(tester, 'root = HorizontalBarChart(["North"], [Series("Won", [12]), Series("Lost", [5])])');
    expect(find.text('Won'), findsOneWidget);
    expect(find.text('Lost'), findsOneWidget);

    await pumpReply(tester, _regions);
    expect(find.text('Won'), findsNothing);
  });
}
