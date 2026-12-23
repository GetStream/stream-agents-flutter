import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

// Reference splits of 33 texts, from test/fixtures/README.md: a reply of each
// text shows what a reply of its reference messages, one per line, shows. Both
// follow messages that create the surfaces `a` and `b` the texts change.
void main() {
  final cases = _cases();

  test('the fixture holds the cases it was made with', () {
    expect(cases, hasLength(33));
  });

  for (final MapEntry(key: name, value: fixture) in cases.entries) {
    testWidgets('a reply of $name is read as its reference split', (tester) async {
      final input = fixture['input']! as String;
      final messages = (fixture['messages']! as List<Object?>).cast<String>();

      final shown = await _shown(tester, input);
      final expected = await _shown(tester, messages.map(_plain).join('\n'));

      expect(shown.texts, expected.texts);
      expect(shown.errors, expected.errors);
    });
  }
}

// [message] on one line, with no brace, quote or backslash inside its strings
// but as a Unicode escape, so reading it doesn't depend on how those are read.
String _plain(String message) {
  final Object? decoded;
  try {
    decoded = jsonDecode(message);
  } on FormatException {
    return message;
  }
  return jsonEncode(decoded).replaceAllMapped(RegExp(r'"((?:[^"\\]|\\.)*)"'), (string) {
    final text = string[1]!.replaceAllMapped(RegExp(r'\\["\\]|[{}]'), (match) {
      final unit = match[0]!.codeUnits.last;
      return '\\u${unit.toRadixString(16).padLeft(4, '0')}';
    });
    return '"$text"';
  });
}

// What a reply still being written of [content] shows and reports.
Future<({List<String> texts, List<A2UIError> errors})> _shown(WidgetTester tester, String content) async {
  final errors = <A2UIError>[];
  final host = testHost(errors: errors);
  await showReplies(tester, host, {
    'm': AIUIPart(
      format: AIUIFormat.a2ui,
      version: A2UIRenderer.version,
      isStreaming: true,
      content: '$_surfaces\n$content',
    ),
  });
  await tester.pump();
  final texts = [
    for (final text in tester.widgetList<Text>(find.byType(Text))) text.data ?? text.textSpan!.toPlainText(),
  ];
  // A host shows a reply only while it is on screen.
  await tester.pumpWidget(const SizedBox());
  return (texts: texts, errors: errors);
}

// Surface `a` showing `/t`, and surface `b`.
final _surfaces = [
  createSurface(
    [
      {
        'id': 'root',
        'component': 'Text',
        'text': {'@path': '/t'},
      },
    ],
    surfaceId: 'a',
    data: {'t': 'A'},
  ),
  createSurface([
    {'id': 'root', 'component': 'Text', 'text': 'B'},
  ], surfaceId: 'b'),
].join('\n');

Map<String, Map<String, Object?>> _cases() {
  final json = jsonDecode(File('test/fixtures/ios_a2ui_stream_messages.json').readAsStringSync());
  return (json as Map<String, Object?>).cast();
}
