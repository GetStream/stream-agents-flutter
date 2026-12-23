import 'package:flutter/widgets.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../openui_program_test_support.dart';

// An app component of [definition] that draws nothing.
final class DefinedComponent extends AIUIComponent<Object?> {
  const DefinedComponent(this.definition);

  // An app component named [name] without parameters.
  DefinedComponent.named(String name, {String description = ''})
    : definition = AIUIComponentDefinition(name: name, description: description);

  @override
  final AIUIComponentDefinition definition;

  @override
  Object? readArguments(AIUIArguments arguments) => null;

  @override
  Widget build(BuildContext context, Object? arguments, AIUIComponentContext ui) => const SizedBox();
}

// The instructions for [library], the chat library by default, with the app's
// [components] and [tools].
String instructionsOf({
  OpenUILibrary? library,
  String? appInstructions,
  List<AIUIComponent<Object?>> components = const [],
  List<AIUIToolDefinition> tools = const [],
}) {
  final renderer = OpenUIRenderer(library: library, instructions: appInstructions);
  return renderer.capabilities(components, tools)['instructions']! as String;
}

// The lines that teach the app's [components], in order.
List<String> linesOf(List<AIUIComponent<Object?>> components) {
  final instructions = instructionsOf(components: components);
  final start = instructions.indexOf(_heading);
  if (start < 0) return const [];
  return instructions.substring(start + _heading.length).split('\n').takeWhile((line) => line.isNotEmpty).toList();
}

// The type a parameter of the JSON Schema [schema] is taught as.
String typeOf(Map<String, Object?> schema) {
  final line = linesOf([
    ProbeComponent('probe', {'value': schema}, required: ['value']),
  ]).single;
  return RegExp(r'^Probe\(value\??: (.*)\) — A test component\.$').firstMatch(line)!.group(1)!;
}

const _heading = '### App components\n';

// The titles of the sections of [instructions], in order.
List<String> sectionTitles(String instructions) => _titles(instructions, '## ');

// The titles of the component groups of [instructions], in order.
List<String> groupTitles(String instructions) => _titles(sectionOf(instructions, 'Component Signatures'), '### ');

// What [instructions] say under the section [title], up to the next section.
String sectionOf(String instructions, String title) => _under(instructions, '## ', title);

// The lines [instructions] have under the component group [title], up to the
// next group.
List<String> groupOf(String instructions, String title) {
  return _under(sectionOf(instructions, 'Component Signatures'), '### ', title).trimRight().split('\n');
}

// The line of [instructions] that teaches the component [name].
String componentLine(String instructions, String name) {
  return instructions.split('\n').singleWhere((line) => line.startsWith('$name('));
}

// The names of the components [instructions] teach, in order.
List<String> taughtComponents(String instructions) {
  final line = RegExp(r'^([A-Z]\w*)\(', multiLine: true);
  return [
    for (final match in line.allMatches(sectionOf(instructions, 'Component Signatures'))) match[1]!,
  ];
}

List<String> _titles(String text, String marker) => [
  for (final line in text.split('\n'))
    if (line.startsWith(marker)) line.substring(marker.length),
];

String _under(String text, String marker, String title) {
  final parts = '\n$text'.split('\n$marker$title\n');
  if (parts.length != 2) throw StateError('"$title" is there ${parts.length - 1} times');
  return parts.last.split('\n$marker').first;
}
