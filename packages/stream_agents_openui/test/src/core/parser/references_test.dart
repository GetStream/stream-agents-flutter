import 'package:flutter_test/flutter_test.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';

void main() {
  for (final (behavior, statements, expression, expected) in <(String, String, String, Object?)>[
    ('a reference to nothing is left out of a list', '', '[tbl, 1, tbl]', [1]),
    ('a reference to nothing is null elsewhere', '', '{a: tbl}', {'a': null}),
    ('a reference to a null statement leaves no hole in a list', 'a = null', '[a, 1]', [1]),
    ('a null written in a list stays', '', '[null, 1]', [null, 1]),
    (
      'a reference back to a statement being read is left out',
      'a = [1, b]\nb = [2, a]',
      'a',
      [
        1,
        [2],
      ],
    ),
    ('a reference back inside an operation is null', 'a = "a" + b\nb = "b" + a', 'a', 'ab'),
    (
      'a statement used twice is read twice',
      'a = [1]',
      '[a, a]',
      [
        [1],
        [1],
      ],
    ),
    ('a chain of references resolves', 'a = b\nb = c\nc = 5', 'a', 5),
    (r'a $variable gives its declared default', r'$count = 3', r'$count', 3),
    (r'a $variable declared from another statement gives its value', '\$count = c\nc = [4]', r'$count', [4]),
    (r'a $variable without a declaration is null', '', r'{a: $name}', {'a': null}),
  ]) {
    testWidgets(behavior, (tester) async {
      expect(await evaluate(tester, expression, statements: statements), expected);
    });
  }

  group('a reference inside', () {
    const statements = 'flag = true\nuser = {name: "x"}\nrows = [7]\nzero = 0';
    for (final (kind, expression, expected) in <(String, String, Object)>[
      ('a negation', '!flag', false),
      ('an operation', '1 + rows[0]', 8),
      ('a ternary', 'flag ? "a" : "b"', 'a'),
      ('a field read', 'user.name', 'x'),
      ('an index read', 'rows[zero]', 7),
      ('a call', '@Count(rows)', 1),
      ('a negation inside a call', '@Abs(!flag)', 0),
      ('a ternary inside a call', '@Abs(flag ? -2 : 3)', 2),
      ('a field read inside a call', '@Count([user.name])', 1),
      ('an object inside an operation', '({n: rows}).n[0] + 1', 8),
    ]) {
      testWidgets('$kind is replaced by its value', (tester) async {
        expect(await evaluate(tester, expression, statements: statements), expected);
      });
    }

    testWidgets('a step that sets a variable is replaced by its value', (tester) async {
      await pumpReply(
        tester,
        '\$p = "before"\nflag = "after"\n'
        r'root = Card([Buttons([Button("Go", @Set($p, flag))]), TextContent("Now " + $p)])',
      );
      await tester.tap(find.text('Go'));
      await tester.pump();

      expect(find.text('Now after'), findsOneWidget);
    });
  });

  testWidgets("@Each's loop variable wins over a statement of its name in the template", (tester) async {
    const statements = 'rows = [{name: "a"}, {name: "b"}]\nrow = {name: "outer"}';

    expect(await evaluate(tester, '@Each(rows, "row", row.name)', statements: statements), ['a', 'b']);
  });

  group('a query', () {
    testWidgets('is read as its defaults and then its result', (tester) async {
      final probe = ProbeComponent('probe', const {'value': <String, Object?>{}});
      await pumpReply(
        tester,
        'q = Query("list", {}, {rows: [1]})\nroot = Card([Probe(q.rows)])',
        components: [probe],
        tools: [
          TestTool(
            'list',
            output: {
              'rows': [2, 3],
            },
          ),
        ],
      );
      await tester.pumpAndSettle();

      expect(probe.received, [
        {
          'value': [1],
        },
        {
          'value': [2, 3],
        },
      ]);
    });

    testWidgets(r'named $x is a query, not a state variable', (tester) async {
      final list = TestTool('list', output: 1);
      await pumpReply(tester, '\$x = Query("list", {id: 1}, 0)\nroot = Card([CardHeader("T")])', tools: [list]);
      await tester.pumpAndSettle();

      expect(list.runs.single.arguments, {'id': 1});
    });

    testWidgets('evaluates the calls and operators in its arguments', (tester) async {
      final list = TestTool('list', output: 1);
      const arguments =
          '{negated: !@Count([1]), picked: true ? @Count([1, 2]) : 0, field: @First([{name: "x"}]).name, '
          'item: @First([[7]])[0], listed: [@Count([1])], added: @Count([1]) + 1}';
      await pumpReply(tester, 'q = Query("list", $arguments, 0)\nroot = Card([CardHeader("T")])', tools: [list]);
      await tester.pumpAndSettle();

      expect(list.runs.single.arguments, {
        'negated': false,
        'picked': 2,
        'field': 'x',
        'item': 7,
        'listed': [1],
        'added': 2,
      });
    });

    testWidgets(r'runs again when a $variable its arguments read changes, and for no other', (tester) async {
      final list = TestTool('list', output: 1);
      await pumpReply(
        tester,
        '\$read = "a"\n\$other = "a"\nq = Query("list", {on: \$read ? 1 : 2}, 0)\n'
        r'root = Card([Buttons([Button("Other", @Set($other, "b")), Button("Read", @Set($read, "b"))])])',
        tools: [list],
      );
      await tester.pumpAndSettle();
      expect(list.runs, hasLength(1));

      await tester.tap(find.text('Other'));
      await tester.pumpAndSettle();
      expect(list.runs, hasLength(1));

      await tester.tap(find.text('Read'));
      await tester.pumpAndSettle();
      expect(list.runs.map((run) => run.arguments), [
        {'on': 1},
        {'on': 1},
      ]);
    });
  });

  testWidgets('a mutation is read as its status, and runs its tool with its arguments', (tester) async {
    final save = TestTool('save', isReadOnly: false);
    await pumpReply(
      tester,
      'm = Mutation("save", {id: 1})\nroot = Card([TextContent("Save: " + m.status), Buttons([Button("Go", @Run(m))])])',
      tools: [save],
    );
    expect(find.text('Save: idle'), findsOneWidget);
    expect(save.runs, isEmpty);

    await tester.tap(find.text('Go'));
    await tester.pumpAndSettle();

    expect(find.text('Save: success'), findsOneWidget);
    expect(save.runs.single.arguments, {'id': 1});
  });
}
