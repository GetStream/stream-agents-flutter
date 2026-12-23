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
