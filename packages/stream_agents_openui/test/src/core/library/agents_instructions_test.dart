import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../../openui_test_reply.dart';
import 'app_component_lines.dart';
import 'instructions_test_support.dart';

// The instructions the Stream agent backend gives its model for the trip
// assistant (test/fixtures/README.md), against the ones a renderer gives for
// the same components. The backend's have its own preamble, examples, rules and
// notes, and keep the library's notes and rules on components it leaves out.
void main() {
  final config = jsonDecode(File('test/fixtures/agents_prompt.json').readAsStringSync()) as Map<String, Object?>;
  List<String> strings(String key) => (config[key]! as List<Object?>).cast<String>();
  final leftOut = OpenUILibrary.chat.types.where((type) => !strings('keep').contains(type)).toList();
  final library = OpenUILibrary.chat.removing(leftOut);
  final components = [
    for (final definition
        in jsonDecode(File('test/fixtures/ohrid_app_components.json').readAsStringSync()) as List<Object?>)
      DefinedComponent(AIUIComponentDefinition.fromJson(definition! as Map<String, Object?>)),
  ];
  final expected = File('test/fixtures/agents_instructions.md').readAsStringSync().trimRight();
  final instructions = instructionsOf(library: library, components: components);

  // The lines of [section] a renderer gives too.
  List<String> shared(String section) {
    final mention = RegExp('\\b(${leftOut.join('|')})\\b');
    final own = {...strings('notes'), for (final rule in strings('rules')) '- $rule'};
    return [
      for (final line in section.split('\n'))
        if (!own.contains(line) && !(line.startsWith('- ') && mention.hasMatch(line))) line,
    ];
  }

  test('the library keeps the components the backend keeps', () {
    expect(library.types, unorderedEquals(strings('keep')));
  });

  for (final title in [
    'Syntax Rules',
    'Action — Button Behavior',
    'Hoisting & Streaming (CRITICAL)',
    'Important Rules',
  ]) {
    test("$title: the same as the backend's", () {
      expect(sectionOf(instructions, title), sectionOf(expected, title));
    });
  }

  for (final title in ['Component Signatures', 'Final Verification']) {
    test("$title: the same as the backend's, but for its own notes and rules", () {
      expect(sectionOf(instructions, title).split('\n'), shared(sectionOf(expected, title)));
    });
  }

  testWidgets("the program of the backend's example draws with no errors", (tester) async {
    tester.view.physicalSize = Size(400 * tester.view.devicePixelRatio, 4000 * tester.view.devicePixelRatio);
    addTearDown(tester.view.reset);
    final program = strings('examples').single.split('```openui-lang\n').last.split('\n```').first;

    final reply = await pumpReply(tester, program, library: library, components: components);

    expect(reply.errors, isEmpty);
    for (final text in ['A weekend in Ohrid', 'Coffee by the harbour', 'Good to know', 'Find a hotel by the lake']) {
      expect(find.textContaining(text, findRichText: true), findsWidgets, reason: text);
    }
  });
}
