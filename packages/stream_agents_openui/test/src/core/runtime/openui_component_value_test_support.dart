import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';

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
