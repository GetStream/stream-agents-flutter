import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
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

// What [expression] evaluates to in a reply that also has the lines of
// [statements], as a component's builder reads it with
// [OpenUIComponentScope.value].
//
// Numbers are doubles as they were evaluated, so -0, NaN and the infinities
// are told apart, which an app component's arguments don't do.
Future<Object?> componentValue(
  WidgetTester tester,
  String expression, {
  String statements = '',
  List<TestTool> tools = const [],
}) async {
  Object? value;
  final library = OpenUILibrary.chat.replacing('Table', (context, scope) => scope.buildProp('columns')).replacing(
    'Col',
    (context, scope) {
      value = scope.value('data');
      return const SizedBox();
    },
  );
  await pumpReply(
    tester,
    '$statements\nroot = Card([Table([Col("", $expression)])])',
    library: library,
    tools: tools,
  );
  // A tool answers a query a few frames after the reply shows.
  for (var i = 0; i < 4 && tools.isNotEmpty; i += 1) {
    await tester.pump();
  }
  return value;
}

// The number -0, as [componentValue] gives it.
final Matcher isNegativeZero = isA<double>()
    .having((value) => value, 'value', 0)
    .having((value) => value.isNegative, 'isNegative', isTrue);

// The number 0, not -0, as [componentValue] gives it.
final Matcher isPositiveZero = isA<double>()
    .having((value) => value, 'value', 0)
    .having((value) => value.isNegative, 'isNegative', isFalse);
