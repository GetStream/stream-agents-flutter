import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../openui_test_reply.dart';
import 'chart_test_support.dart';

const _pie = 'root = PieChart(["A", "B", "C"], [50, 30, 20])';
const _donut = 'root = PieChart(["A", "B", "C"], [50, 30, 20], "donut")';
const _semicircle = 'root = PieChart(["A", "B", "C"], [50, 30, 20], "pie", "semiCircular")';

PieChartData _data(WidgetTester tester) => tester.widget<PieChart>(find.byType(PieChart)).data;

List<String> _titles(WidgetTester tester) => [for (final section in _data(tester).sections) section.title];

// A pie of [count] slices named P0, P1…, each worth 1.
String _slices(int count) =>
    'root = PieChart([${[for (var i = 0; i < count; i++) '"P$i"'].join(', ')}], [${List.filled(count, 1).join(', ')}])';

// The WCAG contrast ratio between two relative luminances, from 1 to 21.
double _contrast(double a, double b) {
  final (lighter, darker) = a > b ? (a, b) : (b, a);
  return (lighter + 0.05) / (darker + 0.05);
}

// The plot is 220 tall with 8 above and below, and 360 wide with 16 on either
// side, so a full pie gets a radius of 102.
void main() {
  group('a full pie', () {
    testWidgets('starts its first slice at the top, with no hole', (tester) async {
      await pumpReply(tester, _pie);

      // fl_chart counts degrees clockwise from the right.
      expect((_data(tester).startDegreeOffset, _data(tester).centerSpaceRadius), (-90, 0));
    });

    testWidgets('reaches the edge of its plot, centered in it', (tester) async {
      await pumpReply(tester, _pie);

      expect(_data(tester).sections.first.radius, 102);
      expect(tester.getRect(find.byType(PieChart)).center.dx, plotOf(tester, PieChart).center.dx);
    });
  });

  group('a donut', () {
    testWidgets('starts its first slice at the top', (tester) async {
      await pumpReply(tester, _donut);

      expect(_data(tester).startDegreeOffset, -90);
    });

    testWidgets('has a hole 0.58 of its radius, the ring filling the rest', (tester) async {
      await pumpReply(tester, _donut);

      expect(_data(tester).centerSpaceRadius, closeTo(102 * 0.58, 1e-9));
      expect(_data(tester).sections.first.radius, closeTo(102 * (1 - 0.58), 1e-9));
    });

    testWidgets('carries its shares on its slices', (tester) async {
      await pumpReply(tester, _donut);

      expect(_titles(tester), ['50%', '30%', '20%']);
    });
  });

  group('a semicircle', () {
    testWidgets('starts at the left, with no hole', (tester) async {
      await pumpReply(tester, _semicircle);

      expect((_data(tester).startDegreeOffset, _data(tester).centerSpaceRadius), (180, 0));
    });

    testWidgets('leaves the bottom half to an invisible slice as big as the rest', (tester) async {
      await pumpReply(tester, _semicircle);

      final filler = _data(tester).sections.last;
      expect((filler.value, filler.color, filler.showTitle), (50 + 30 + 20, Colors.transparent, false));
    });

    testWidgets('can be a donut', (tester) async {
      await pumpReply(tester, 'root = PieChart(["A", "B", "C"], [50, 30, 20], "donut", "semiCircular")');

      // 328 wide (360 less the 16 insets) gives a radius of 164.
      expect(_data(tester).centerSpaceRadius, closeTo(164 * 0.58, 1e-9));
    });

    testWidgets('has a plot as tall as its radius when narrow, its flat side on the bottom', (tester) async {
      await pumpReply(tester, _semicircle);

      // A radius of 164, under the 204 the height allows, plus 8 above and below.
      final plot = plotOf(tester, PieChart);
      expect(plot.height, 164 + 2 * 8);
      expect(tester.getRect(find.byType(PieChart)).center, Offset(plot.center.dx, plot.bottom - 8));
    });

    testWidgets('stops its radius at the plot height when wide', (tester) async {
      final reply = await pumpReply(tester, _semicircle);
      await showAgainAt(tester, reply, 600);

      // 600 wide would allow a radius of 284; the 220 height allows 204.
      expect(plotOf(tester, PieChart).height, 220);
    });

    testWidgets('narrower than its insets has no radius, not a negative one', (tester) async {
      final reply = await pumpReply(tester, _semicircle);
      await showAgainAt(tester, reply, 10);

      expect(plotOf(tester, PieChart).height, 2 * 8);
    });
  });

  group('percentages', () {
    testWidgets('label each slice with its rounded share', (tester) async {
      await pumpReply(tester, _slices(6));

      expect(_titles(tester), List.filled(6, '17%'));
    });

    testWidgets('leave slices under 8% unlabelled, and label one at exactly 8%', (tester) async {
      await pumpReply(tester, 'root = PieChart(["Chat", "Video", "Feeds", "Other"], [85, 8, 4, 3])');

      expect(_titles(tester), ['85%', '8%', '', '']);
      expect(_data(tester).sections.map((s) => s.showTitle), [true, true, false, false]);
    });

    testWidgets('leave a negative slice out of the total, the slices and the legend', (tester) async {
      await pumpReply(tester, 'root = PieChart(["Sales", "Refunds"], [5, -3])');

      expect(_titles(tester), ['100%'], reason: 'not 5 / (5 - 3) = 250%');
      expect(find.text('Sales'), findsOneWidget);
      expect(find.text('Refunds'), findsNothing);
    });
  });

  group('slice labels', () {
    testWidgets('are chosen for contrast against their own slice', (tester) async {
      await pumpReply(
        tester,
        _pie,
        theme: const OpenUIThemeData(chartPalette: [Color(0xFF000080), Color(0xFFFFFF00), Color(0xFF000080)]),
      );

      final sections = _data(tester).sections;
      expect(sections[0].titleStyle?.color, Colors.white, reason: 'navy slice');
      expect(sections[1].titleStyle?.color, Colors.black87, reason: 'yellow slice');
    });

    testWidgets('clear 4.5:1 on every default palette color', (tester) async {
      await pumpReply(tester, _slices(8));

      final sections = _data(tester).sections;
      expect(sections.map((s) => s.color).toSet(), hasLength(8));
      for (final section in sections) {
        final slice = section.color;
        final label = Color.alphaBlend(section.titleStyle!.color!, slice);
        expect(
          _contrast(slice.computeLuminance(), label.computeLuminance()),
          greaterThanOrEqualTo(4.5),
          reason: 'the 11px label on $slice must clear WCAG AA for small text',
        );
      }
    });
  });

  group('legend', () {
    testWidgets('names every slice in the default palette', (tester) async {
      await pumpReply(tester, _pie);

      expect(
        [
          for (final name in ['A', 'B', 'C']) legendSwatch(tester, name),
        ],
        const [
          Color(0xFF4078F5),
          Color(0xFF1CB59E),
          Color(0xFFFA9E29),
        ],
      );
    });

    testWidgets('gives a slice the data left unnamed a numbered name', (tester) async {
      await pumpReply(tester, 'root = PieChart(["A", "   "], [1, 1])');

      expect(find.text('Slice 2'), findsOneWidget);
    });

    testWidgets('lists at most ten entries, the tenth counting the rest', (tester) async {
      await pumpReply(tester, _slices(14));

      expect(find.text('P8'), findsOneWidget);
      expect(find.text('P9'), findsNothing);
      expect(find.text('+5 more'), findsOneWidget);
    });

    testWidgets('lists exactly ten entries in full', (tester) async {
      await pumpReply(tester, _slices(10));

      expect(find.text('P9'), findsOneWidget);
      expect(find.textContaining('more'), findsNothing);
    });
  });

  testWidgets('shows nothing when no slice is above zero', (tester) async {
    await pumpReply(tester, 'root = PieChart(["A", "B"], [0, -2], "pie", "semiCircular")');

    expect(find.byType(PieChart), findsNothing);
    expect(chartFinder, findsNothing);
  });
}
