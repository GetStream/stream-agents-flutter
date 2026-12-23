import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';

// The Ohrid weekend example of the Stream agent backend's prompt, shown with
// the chat library plus the app's three components (test/fixtures/README.md),
// as it streams in.
void main() {
  final program = File('test/fixtures/ohrid_prompt_example.oui').readAsStringSync();

  for (final (label, ends) in [
    ('one character at a time', [for (var end = 1; end <= program.length; end += 1) end]),
    ('a line at a time', [for (final line in '\n'.allMatches(program)) line.end]),
    ('in random pieces', _randomEnds(program.length)),
  ]) {
    testWidgets('the Ohrid example arriving $label ends as it reads in one piece, with no errors', (tester) async {
      final reply = await _pumpOhrid(tester, '');
      for (final end in ends) {
        await reply.reply.update(program.substring(0, end));
      }
      await reply.reply.update(program, isStreaming: false);
      final streamed = await _shown(tester, reply.probes);
      expect(reply.reply.errors, isEmpty);

      final whole = await _pumpOhrid(tester, program, isStreaming: false);
      expect(streamed, await _shown(tester, whole.probes));
    });
  }

  testWidgets('the Ohrid example shows its first parts while the rest arrives', (tester) async {
    final lines = const LineSplitter().convert(program);
    await _pumpOhrid(tester, '${lines.take(lines.length ~/ 2).join('\n')}\n');

    expect(find.text('A weekend in Ohrid', findRichText: true), findsOneWidget);
    expect(find.text('Update the plan', findRichText: true), findsNothing);
  });
}

List<int> _randomEnds(int length) {
  final random = Random(1173);
  final ends = <int>[];
  for (var end = 0; end < length;) {
    ends.add(end = min(length, end + 1 + random.nextInt(12)));
  }
  return ends;
}

// Every text on screen in order, and what each of the app's components got
// last, with each day's tab open.
Future<List<String>> _shown(WidgetTester tester, List<ProbeComponent> probes) async {
  final shown = <String>[];
  for (final day in ['Saturday', 'Sunday']) {
    await tester.tap(find.text(day));
    await tester.pumpAndSettle();
    shown
      ..addAll(tester.widgetList<RichText>(find.byType(RichText)).map((text) => text.text.toPlainText()))
      ..add(jsonEncode({for (final probe in probes) probe.name: probe.received.lastOrNull}));
  }
  return shown;
}

Future<({TestReply reply, List<ProbeComponent> probes})> _pumpOhrid(
  WidgetTester tester,
  String program, {
  bool isStreaming = true,
}) async {
  tester.view.physicalSize = Size(400 * tester.view.devicePixelRatio, 4000 * tester.view.devicePixelRatio);
  addTearDown(tester.view.reset);
  final decoded = jsonDecode(File('test/fixtures/ohrid_app_components.json').readAsStringSync()) as List<Object?>;
  final probes = [
    for (final definition in decoded.cast<Map<String, Object?>>())
      if (definition case {'name': final String name, 'parameters': final Map<String, Object?> parameters})
        ProbeComponent(
          name,
          parameters['properties']! as Map<String, Object?>,
          required: [...?(parameters['required'] as List<Object?>?)?.cast<String>()],
        ),
  ];
  final reply = await pumpReply(tester, program, isStreaming: isStreaming, components: probes);
  return (reply: reply, probes: probes);
}
