import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../openui_test_reply.dart';

// An app component that keeps the arguments a program gave it.
//
// [parameters] is its JSON Schema `properties`, in order, of which [required]
// must be given. A program calls `item_box` as `ItemBox(…)`, anywhere a
// `Card` takes content.
final class ProbeComponent extends AIUIComponent<Map<String, Object?>> {
  ProbeComponent(String name, Map<String, Object?> parameters, {List<String> required = const []})
    : definition = AIUIComponentDefinition.fromJson({
        'name': name,
        'description': 'A test component',
        'parameters': {
          'type': 'object',
          'properties': parameters,
          'required': required,
          'x-order': [...parameters.keys],
        },
      });

  @override
  final AIUIComponentDefinition definition;

  // The arguments of each time it was built with new ones, oldest first.
  final received = <Map<String, Object?>>[];

  @override
  Map<String, Object?> readArguments(AIUIArguments arguments) {
    received.add(arguments.json);
    return arguments.json;
  }

  @override
  Widget build(BuildContext context, Map<String, Object?> arguments, AIUIComponentContext ui) => const SizedBox();
}

// What [expression] evaluates to in a reply that also has the lines of
// [statements], as an app component receives it in an argument of any type.
Future<Object?> evaluate(
  WidgetTester tester,
  String expression, {
  String statements = '',
  List<TestTool> tools = const [],
}) async {
  final probe = ProbeComponent('probe', {'value': <String, Object?>{}});
  await pumpReply(tester, '$statements\nroot = Card([Probe($expression)])', components: [probe], tools: tools);
  return probe.received.last['value'];
}
