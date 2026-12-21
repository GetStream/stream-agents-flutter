import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import 'openui_test_reply.dart';

// Chat AI's example app's gallery shows these programs (test/fixtures/README.md), so each must read without a
// problem and draw.
void main() {
  const chartTypes = [
    'BarChart',
    'HorizontalBarChart',
    'LineChart',
    'AreaChart',
    'PieChart',
    'SingleStackedBarChart',
    'RadarChart',
    'RadialChart',
    'ScatterChart',
  ];
  // The chat library, each of whose charts is drawn as this package draws it,
  // inside a [_Chart].
  var library = OpenUILibrary.chat;
  for (final type in chartTypes) {
    library = library.replacing(type, (context, scope) => _Chart(child: scope.buildDefault()));
  }
  final files = Directory('test/fixtures/gallery').listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  test('the gallery has examples, one with every chart type', () {
    expect(files, isNotEmpty);
    final charts = File('test/fixtures/gallery/06_charts.oui').readAsStringSync();
    for (final type in chartTypes) {
      expect(charts, contains('$type('));
    }
    expect(charts, contains('"semiCircular"'));
  });

  for (final file in files) {
    testWidgets('${file.uri.pathSegments.last} reads without a problem and draws', (tester) async {
      final errors = <OpenUIError>[];
      final host = AIUIHost(
        renderers: [OpenUIRenderer(library: library, onError: (error, _) => errors.add(error))],
        send: (_) async {},
      );
      addTearDown(host.dispose);
      final document = AIUIPart(format: AIUIFormat.openUI, content: file.readAsStringSync());

      // The test font is wider than any real one, so a label that fits on a
      // device can overflow here; anything else reported is a problem.
      final problems = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        if (!details.exceptionAsString().contains('overflowed')) problems.add(details);
      };
      try {
        await tester.pumpWidget(testApp(AIUIView(host: host, document: document, messageId: 'r1')));
        await tester.pump(const Duration(seconds: 1));
      } finally {
        FlutterError.onError = previous;
      }

      expect(problems, isEmpty);
      expect(errors, isEmpty);
      expect(find.descendant(of: find.byType(AIUIView), matching: find.byType(RichText)), findsWidgets);
      if (file.path.endsWith('06_charts.oui')) {
        expect(find.byType(_Chart), findsNWidgets(10));
        for (final chart in tester.widgetList(find.byType(_Chart))) {
          expect(tester.getSize(find.byWidget(chart)).height, greaterThan(0));
        }
      }
    });
  }
}

// A chart of a reply.
class _Chart extends StatelessWidget {
  const _Chart({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
