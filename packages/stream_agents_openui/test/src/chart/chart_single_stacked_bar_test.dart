import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../openui_test_reply.dart';
import 'chart_test_support.dart';

const _palette = [Color(0xFF102030), Color(0xFF405060), Color(0xFF708090)];

// A single stacked bar of [values], named `Part 0`, `Part 1`… by position.
String _bar(List<num> values) =>
    'root = SingleStackedBarChart([${[for (var i = 0; i < values.length; i++) '"Part $i"'].join(', ')}], '
    '[${values.join(', ')}])';

// The bar is 360 wide less the 16 insets on either side.
const _width = 360 - 2 * 16;

void main() {
  testWidgets('makes each part as wide as its share, left to right in data order', (tester) async {
    await pumpReply(tester, _bar([50, 30, 20]), theme: const OpenUIThemeData(chartPalette: _palette));

    // Two 2-wide gaps to share out.
    const available = _width - 2 * 2;
    expect(
      chartPainting(tester),
      paints
        ..rect(rect: const Rect.fromLTWH(0, 0, available * 0.5, 24), color: _palette[0])
        ..rect(rect: const Rect.fromLTWH(available * 0.5 + 2, 0, available * 0.3, 24), color: _palette[1])
        ..rect(rect: const Rect.fromLTWH(available * 0.8 + 4, 0, available * 0.2, 24), color: _palette[2]),
    );
  });

  testWidgets('runs its parts right to left in a right-to-left layout, as its legend does', (tester) async {
    final reply = await pumpReply(tester, _bar([50, 30, 20]), theme: const OpenUIThemeData(chartPalette: _palette));
    await showAgain(tester, reply, (view) => Directionality(textDirection: TextDirection.rtl, child: view));

    const available = _width - 2 * 2;
    expect(
      chartPainting(tester),
      paints
        ..rect(rect: const Rect.fromLTWH(_width - available * 0.5, 0, available * 0.5, 24), color: _palette[0])
        ..rect(rect: const Rect.fromLTWH(available * 0.2 + 2, 0, available * 0.3, 24), color: _palette[1])
        ..rect(color: _palette[2]),
    );
    expect(tester.getCenter(find.text('Part 0')).dx, greaterThan(tester.getCenter(find.text('Part 2')).dx));
  });

  testWidgets('narrows the gaps rather than the parts when there are many', (tester) async {
    // 200 parts: 2-wide gaps would take 398, so they share half the bar instead.
    await pumpReply(tester, _bar(List.filled(200, 1)));

    const gap = _width / 2 / 199;
    const part = (_width - gap * 199) * (1 / 200);
    expect(
      chartPainting(tester),
      paints
        ..rect(rect: const Rect.fromLTWH(0, 0, part, 24))
        ..rect(rect: const Rect.fromLTWH(part + gap, 0, part, 24)),
    );
  });

  testWidgets('gives zero and negative values no part, and leaves them off the legend', (tester) async {
    await pumpReply(tester, _bar([40, 0, -5, 10]));

    expect(chartPainting(tester), paintsExactlyCountTimes(#drawRect, 2));
    expect(find.text('Part 0'), findsOneWidget);
    expect(find.text('Part 1'), findsNothing);
    expect(find.text('Part 2'), findsNothing);
    expect(find.text('Part 3'), findsOneWidget);
  });

  testWidgets('is one bar tall', (tester) async {
    await pumpReply(tester, _bar([1, 2]));

    // The 24-tall bar and 8 above and below it.
    expect(
      tester.getSize(find.ancestor(of: find.byType(CustomPaint), matching: find.byType(Container)).first).height,
      24 + 2 * 8,
    );
  });

  testWidgets('labels a part at or above 8% with its share, and leaves one under it unlabelled', (tester) async {
    // Wide enough for an 8% part to fit its label.
    final reply = await pumpReply(tester, _bar([92, 8]));
    await showAgainAt(tester, reply, 800);
    expect(chartPainting(tester), paintsExactlyCountTimes(#drawParagraph, 2));

    await reply.update(_bar([95, 5]));
    expect(chartPainting(tester), paintsExactlyCountTimes(#drawParagraph, 1));
  });

  testWidgets('labels each part in black or white, whichever reads better on it', (tester) async {
    const light = Color(0xFFFFEB3B);
    const dark = Color(0xFF1A237E);
    await pumpReply(tester, _bar([50, 50]), theme: const OpenUIThemeData(chartPalette: [light, dark]));

    expect(
      await _colorsAlongMiddle(tester),
      containsAll([
        for (final color in [light, Color.alphaBlend(Colors.black87, light), dark, Colors.white]) color.toARGB32(),
      ]),
    );
  });

  testWidgets('leaves off a label too wide for its part', (tester) async {
    final reply = await pumpReply(tester, _bar([90, 10]));
    // A 68-wide bar leaves the 10% part about 7 wide: no room for "10%".
    await showAgainAt(tester, reply, 100);

    expect(chartPainting(tester), paintsExactlyCountTimes(#drawParagraph, 1));
  });

  testWidgets('shows nothing with no positive value', (tester) async {
    await pumpReply(tester, _bar([0, -3]));

    expect(chartFinder, findsNothing);
    expect(find.text('Part 0'), findsNothing);
  });

  testWidgets('describes itself by its parts and the largest share', (tester) async {
    await pumpReply(tester, 'root = SingleStackedBarChart(["Chat", "None", "Refunds", "Video"], [60, 0, -10, 20])');

    expect(chartSummary(tester), 'Single stacked bar chart, 2 parts: Chat, Video, largest Chat at 75 percent');
  });
}

// The colors the reply's single stacked bar paints along its middle.
Future<Set<int>> _colorsAlongMiddle(WidgetTester tester) async {
  final bar = chartPainting(tester) as RenderCustomPaint;
  final recorder = ui.PictureRecorder();
  bar.painter!.paint(Canvas(recorder), bar.size);
  final (width, middle) = (bar.size.width.round(), bar.size.height ~/ 2);
  final bytes = await tester.runAsync(() async {
    final image = await recorder.endRecording().toImage(width, bar.size.height.round());
    return image.toByteData();
  });
  return {
    for (var x = 0; x < width; x++)
      // RGBA, to ARGB.
      0xFF000000 | bytes!.getUint32((middle * width + x) * 4) >> 8,
  };
}
