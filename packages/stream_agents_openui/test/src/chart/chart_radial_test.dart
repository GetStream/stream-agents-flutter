import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../openui_test_reply.dart';
import 'chart_test_support.dart';

const _palette = [Color(0xFF102030), Color(0xFF405060)];

// A radial chart of [values], named `Ring 0`, `Ring 1`… by position.
String _radial(List<num> values) =>
    'root = RadialChart([${[for (var i = 0; i < values.length; i++) '"Ring $i"'].join(', ')}], [${values.join(', ')}])';

// The center of the rings, relative to the painter.
Offset _center(WidgetTester tester) =>
    tester.getSize(find.descendant(of: chartFinder, matching: find.byType(CustomPaint))).center(Offset.zero);

void main() {
  testWidgets('draws a track and an arc per value', (tester) async {
    await pumpReply(tester, _radial([40, 30, 20]));

    expect(chartPainting(tester), paintsExactlyCountTimes(#drawCircle, 3));
    expect(chartPainting(tester), paintsExactlyCountTimes(#drawArc, 3));
  });

  testWidgets("puts the first value's ring outermost, taking the palette in order", (tester) async {
    await pumpReply(tester, _radial([10, 40]), theme: const OpenUIThemeData(chartPalette: _palette));

    // In a 204-tall plot the outer ring's center line sits half its 11-wide
    // stroke inside the 102 radius, and the next ring 16 further in.
    expect(
      chartPainting(tester),
      paints
        ..arc(
          color: _palette[0],
          rect: Rect.fromCircle(center: _center(tester), radius: 102 - 5.5),
        )
        ..arc(
          color: _palette[1],
          rect: Rect.fromCircle(center: _center(tester), radius: 102 - 16 - 5.5),
        ),
    );
  });

  testWidgets('sweeps three quarters of a turn for the largest value, and a smaller one in proportion', (
    tester,
  ) async {
    await pumpReply(tester, _radial([40, 20]));

    expect(
      chartPainting(tester),
      paints
        ..arc(sweepAngle: 1.5 * math.pi, startAngle: -math.pi / 2)
        ..arc(sweepAngle: 0.75 * math.pi, startAngle: -math.pi / 2),
    );
  });

  testWidgets('gives zero and negative values no ring, and leaves them off the legend', (tester) async {
    await pumpReply(tester, _radial([40, 0, -5, 10]));

    expect(chartPainting(tester), paintsExactlyCountTimes(#drawArc, 2));
    expect(find.text('Ring 0'), findsOneWidget);
    expect(find.text('Ring 1'), findsNothing);
    expect(find.text('Ring 2'), findsNothing);
    expect(find.text('Ring 3'), findsOneWidget);
  });

  testWidgets('shows nothing with no positive value', (tester) async {
    await pumpReply(tester, _radial([0, -3]));

    expect(chartFinder, findsNothing);
    expect(find.text('Ring 0'), findsNothing);
  });

  testWidgets('thins its rings to fit many values rather than dropping any', (tester) async {
    await pumpReply(tester, _radial([7, 6, 5, 4, 3, 2, 1]));

    // (102 − 12) / 7 between rings, 11/16 of that for the stroke; a paint
    // stores its stroke width in single precision.
    expect(chartPainting(tester), paints..circle(strokeWidth: Float32List.fromList([(102 - 12) / 7 * 11 / 16]).single));
    expect(chartPainting(tester), paintsExactlyCountTimes(#drawCircle, 7));
  });

  testWidgets('draws nothing when the plot has no room for a ring', (tester) async {
    final reply = await pumpReply(tester, _radial([40]));
    await showAgainAt(tester, reply, 40);
    // The legend overflows a chart this narrow.
    expect(tester.takeException(), isA<FlutterError>().having((e) => e.message, 'message', contains('overflowed')));

    expect(chartPainting(tester), paintsExactlyCountTimes(#drawCircle, 0));
    expect(chartPainting(tester), paintsExactlyCountTimes(#drawArc, 0));
  });

  testWidgets("draws the track in the theme's subtle fill", (tester) async {
    const track = Color(0xFF13579B);
    await pumpReply(tester, _radial([40]), theme: const OpenUIThemeData(subtleFill: track));

    expect(chartPainting(tester), paints..circle(color: track));
  });

  testWidgets('names a single ring in a legend, and one the data left unnamed by its number', (tester) async {
    await pumpReply(tester, _radial([40]));
    expect(find.text('Ring 0'), findsOneWidget);

    await pumpReply(tester, 'root = RadialChart(["Chat", ""], [40, 20])');
    expect(find.text('Chat'), findsOneWidget);
    expect(find.text('Slice 2'), findsOneWidget);
  });
}
