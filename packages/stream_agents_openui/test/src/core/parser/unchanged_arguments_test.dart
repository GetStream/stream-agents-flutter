import 'package:flutter_test/flutter_test.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';

// An `@Set` step hands its expression over unevaluated, so the expressions
// themselves are compared when the reply is read again.
void main() {
  for (final (kind, expression, changed) in [
    ('a string', '"a"', '"b"'),
    ('a number', '1', '2'),
    ('NaN', '1e', '1'),
    ('a boolean', 'true', 'false'),
    ('null', 'null', '0'),
    ('a list', '[1]', '[2]'),
    ('an object, by key', '{a: 1}', '{b: 1}'),
    ('an object, by value', '{a: 1}', '{a: 2}'),
    ('a state variable', r'$a', r'$b'),
    ('a query', 'q', 'm'),
    ('an operation, by operator', '1 + 2', '1 - 2'),
    ('an operation, by operand', '1 + 2', '1 + 3'),
    ('a negation', '!1', '-x'),
    ('a ternary', r'$a ? 1 : 2', r'$a ? 1 : 3'),
    ('a field read', r'$a.b', r'$a.c'),
    ('an index read', r'$a[0]', r'$a[1]'),
    ('a binding', r'$a = 1', r'$b = 1'),
    ('a built-in call, by name', r'@Count($a)', r'@First($a)'),
    ('a built-in call, by argument', r'@Count($a)', r'@Count($b)'),
    ('a component, by name', 'CardHeader("t")', 'TextContent("t")'),
    ('a component, by argument', 'CardHeader("t")', 'CardHeader("u")'),
  ]) {
    testWidgets('a component is given its arguments again only when they change ($kind)', (tester) async {
      String program(String expression) =>
          'root = Card([Probe(@Set(\$p, $expression))])\nx = 1\n\$a = 0\n\$b = 0\n'
          'q = Query("list", {}, 1)\nm = Mutation("save", {})';
      final probe = ProbeComponent('probe', const {'value': <String, Object?>{}});
      final reply = await pumpReply(
        tester,
        program(expression),
        components: [probe],
        tools: [TestTool('list', output: 1), TestTool('save')],
      );
      await tester.pump();
      final before = probe.received.length;

      await reply.update('${program(expression)}\nother = 1');
      expect(probe.received, hasLength(before));

      await reply.update(program(changed));
      expect(probe.received, hasLength(before + 1));
      expect(probe.received.last, isNot(probe.received.first));
    });
  }
}
