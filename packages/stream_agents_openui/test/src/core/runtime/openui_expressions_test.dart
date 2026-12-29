import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';

void main() {
  void evaluatesTo(String expression, Object? expected, {String statements = ''}) {
    testWidgets('$expression is ${jsonEncode(expected)}', (tester) async {
      expect(await evaluate(tester, expression, statements: statements), expected);
    });
  }

  group('operators', () {
    for (final (expression, expected) in const [
      // Dividing by zero gives 0.
      ('7 / 0', 0),
      ('7 % 0', 0),
      // A remainder takes the sign of the dividend.
      ('-7 % 3', -1),
      ('7 % -3', 1),
      ('5.5 % 2', 1.5),
      // && and || give the operand that decides.
      ('0 && "x"', 0),
      ('1 && "x"', 'x'),
      ('"" || "y"', 'y'),
      ('"z" || "y"', 'z'),
      // + joins text, with null as nothing.
      ('"a" + null', 'a'),
      ('1 + 2 + "x"', '3x'),
      ('"" + [1, null, "a"]', '1,,a'),
      ('"" + {}', '[object Object]'),
      ('"" + true', 'true'),
      ('!0', true),
      ('!"x"', false),
      ('-"3"', -3),
      ('5 - 2', 3),
      ('"5" - 2', 3),
      // Other values as numbers.
      ('" 4.5 " * 1', 4.5),
      ('"abc" * 1', 0),
      ('true * 1', 1),
      ('[3] * 1', 0),
    ]) {
      evaluatesTo(expression, expected);
    }
  });

  group('equality', () {
    for (final (expression, expected) in const [
      ('1 == "1"', true),
      ('"a" == "b"', false),
      ('null == 0', false),
      ('null == null', true),
      ('null == {a: 1}.b', true),
      ('true == 1', true),
      ('"" == 0', true),
      ('"1,2" == [1, 2]', true),
      ('1 != "1"', false),
      ('1 != 2', true),
      ('-0 == 0', true),
      // Lists and objects are equal by content, NaN included.
      ('[1] == [1]', true),
      ('[1] == [2]', false),
      ('{a: 1, b: 2} == {b: 2, a: 1}', true),
      ('{a: 1, b: 2} == {a: 1, b: 3}', false),
      ('[1e400 - 1e400] == [1e400 - 1e400]', true),
    ]) {
      evaluatesTo(expression, expected);
    }
  });

  group('comparison', () {
    for (final (expression, expected) in const [
      ('1 < 2', true),
      ('2 < 1', false),
      ('2 >= 2', true),
      ('1 >= 2', false),
      ('2 <= 2', true),
      ('3 <= 2', false),
      ('3 > 2', true),
      ('2 > 2', false),
      ('"3" < 10', true),
    ]) {
      evaluatesTo(expression, expected);
    }
  });

  group('a condition', () {
    for (final (condition, expected) in const [
      ('""', 'no'),
      ('"0"', 'yes'),
      ('(1e400 - 1e400)', 'no'),
      ('[]', 'yes'),
      ('{}', 'yes'),
      ('{a: 1}.b', 'no'),
      ('null', 'no'),
    ]) {
      evaluatesTo('$condition ? "yes" : "no"', expected);
    }
  });

  group('reading a field or an index', () {
    // As a query gives them, which a program can't read before it runs.
    const rows = 'rows = Query("rows", {}, [{name: "a"}, {other: 1}])';

    for (final (expression, expected) in const [
      // A field of a list is read from every item.
      ('rows.name', ['a', null]),
      ('rows.length', 2),
      ('rows[1].name', null),
      ('rows[5]', null),
      ('rows["1"].other', 1),
    ]) {
      evaluatesTo(expression, expected, statements: rows);
    }

    for (final (expression, expected) in const [
      ('[1, 2].length', 2),
      ('[5, 6][1]', 6),
      ('[5][9]', null),
      ('[5][-1]', null),
      ('[5, 6][0.5]', null),
      ('"abc".length', 3),
      ('"😀".length', 2),
      ('"abc"[1]', 'b'),
      ('"abc"["01"]', null),
      ('{a: 1}.a', 1),
      ('{a: 1}.b', null),
      ('(1).a', null),
    ]) {
      evaluatesTo(expression, expected);
    }

    for (final (expression, expected) in const [
      ('head.typeName', 'CardHeader'),
      ('head.type', 'element'),
      ('head.props', {'title': 'T'}),
      ('head.partial', false),
      ('head.hasDynamicProps', true),
      ('head.statementId', null),
      ('head.other', null),
    ]) {
      evaluatesTo(expression, expected, statements: 'head = CardHeader("T")');
    }
  });

  group('built-in functions', () {
    for (final (expression, expected) in const [
      // Halves round up.
      ('@Round(2.5)', 3),
      ('@Round(-2.5)', -2),
      ('@Round(-2.6)', -3),
      ('@Round(0.49999999999999994)', 0),
      ('@Round(1234.5678, 2)', 1234.57),
      ('@Round(1234.5678, -2)', 1200),
      ('@Min([])', 0),
      ('@Max([])', 0),
      ('@Min([3, "1", 2])', 1),
      ('@Max([3, "7", true])', 7),
      ('@Count([4, 5])', 2),
      ('@Count("ab")', 0),
      ('@First([4, 5])', 4),
      ('@First([])', null),
      ('@Last([4, 5])', 5),
      ('@Last([])', null),
      ('@Sum([1, 2, "3"])', 6),
      ('@Sum([])', 0),
      ('@Avg([2, 4])', 3),
      ('@Avg([])', 0),
      ('@Abs(-3)', 3),
      ('@Abs("x")', 0),
      ('@Floor(-2.5)', -3),
      ('@Ceil(-2.5)', -2),
    ]) {
      evaluatesTo(expression, expected);
    }

    for (final (expression, expected) in [
      ('@Round(-0.4)', isNegativeZero),
      ('@Round(1e400 - 1e400)', isNaN),
      ('@Round(1e400)', double.infinity),
      ('@Min([1, 1e400 - 1e400])', isNaN),
      ('@Min([1e400 - 1e400, 1])', isNaN),
      ('@Max([1, 1e400 - 1e400])', isNaN),
      ('@Max([1e400 - 1e400, 1])', isNaN),
      ('@Min([0, -0])', isNegativeZero),
      ('@Min([-0, 0])', isNegativeZero),
      ('@Max([-0, 0])', isPositiveZero),
      ('@Max([0, -0])', isPositiveZero),
    ]) {
      testWidgets('$expression keeps what a number is', (tester) async {
        expect(await componentValue(tester, expression), expected);
      });
    }
  });

  group('@Sort', () {
    for (final (behavior, expression, expected) in const [
      ('compares numbers and numeric text as numbers', '@Sort([3, "10", 2, "1"], "")', ['1', 2, 3, '10']),
      (
        'compares text ignoring case first, then lower case before upper case',
        '@Sort(["b", "B", "a", "c"], "")',
        ['a', 'b', 'B', 'c'],
      ),
      (
        'descending keeps equal items in their order',
        '@Sort([{id: "x", n: 1}, {id: "y", n: 2}, {id: "z", n: 1}], "n", "desc").id',
        ['y', 'x', 'z'],
      ),
      (
        'reads the field at a path',
        '@Sort([{id: "x", a: {n: 2}}, {id: "y", a: {n: 1}}], "a.n").id',
        ['y', 'x'],
      ),
      (
        'orders accented letters next to their base letter',
        '@Sort(["zoe", "Émile", "eve", "Ana", "élan"], "")',
        ['Ana', 'élan', 'Émile', 'eve', 'zoe'],
      ),
      ('orders an accented letter after its base letter', '@Sort(["f", "é", "e"], "")', ['e', 'é', 'f']),
      ('gives a value that is not a list back as it is', '@Sort("text", "x")', 'text'),
    ]) {
      testWidgets(behavior, (tester) async {
        expect(await evaluate(tester, expression), expected);
      });
    }
  });

  group('@Filter', () {
    testWidgets('reads a list position in the field path', (tester) async {
      final value = await evaluate(
        tester,
        '@Count(@Filter([{l: [1, 2]}, {l: [3, 4]}], "l.1", "==", 4))',
      );

      expect(value, 1);
    });

    for (final (behavior, args, expected) in const [
      ('keeps the items equal to the value with ==', '"n", "==", "2"', [2]),
      ('keeps the items different from the value with !=', '"n", "!=", 2', [1, 3]),
      ('keeps the items above the value with >', '"n", ">", 1', [2, 3]),
      ('keeps the items below the value with <', '"n", "<", 2', [1]),
      ('keeps the items from the value up with >=', '"n", ">=", 2', [2, 3]),
      ('keeps the items up to the value with <=', '"n", "<=", 2', [1, 2]),
      ('keeps the items whose text holds the value with contains', '"s", "contains", "ea"', [2]),
      ('keeps every item when it contains null', '"s", "contains", null', [1, 2, 3]),
      ('keeps nothing for an unknown operator', '"n", "~", 1', <Object?>[]),
    ]) {
      testWidgets(behavior, (tester) async {
        final value = await evaluate(
          tester,
          '@Filter(rows, $args).n',
          statements: 'rows = [{n: 1, s: "apple"}, {n: 2, s: "pear"}, {n: 3, s: null}]',
        );

        expect(value, expected);
      });
    }
  });

  group('@Each', () {
    for (final (behavior, expression, expected) in const [
      ('evaluates its template once per item with the loop variable', '@Each([1, 2], "n", n * 10)', [10, 20]),
      ('takes the loop variable written without quotes', '@Each([1], x, x + 1)', [2]),
      (
        'with the variable of the one around it shadows it',
        '@Each([1, 2], "x", @Each([7], "x", x))',
        [
          [7],
          [7],
        ],
      ),
      ('over a value that is not a list gives no items', '@Each(5, "x", x)', <Object?>[]),
      ('evaluates a built-in call nested 40 deep', '@Each([1, 2, 3], "r", $_nestedAbs)', [1, 1, 1]),
      (
        'reads a total of the item in a nested loop as the total of its own group',
        '@Each([{v: [1, 2]}, {v: [3, 4]}], "g", @Sum(g.v))',
        [3, 7],
      ),
    ]) {
      testWidgets(behavior, (tester) async {
        expect(await evaluate(tester, expression), expected);
      });
    }

    // The items come from a query, whose name the loop variable hides.
    for (final (kind, expression, expected) in const [
      ('directly', '@Count(r)', [1, 2, 3]),
      ('through a ternary', '@Sum(true ? r : [])', [1, 3, 6]),
      ('through an index', '@Sum([r, r][0])', [1, 3, 6]),
      ('through a negation', '@Sum([-@Count(r)])', [-1, -2, -3]),
      ('through an object', '@Sum({a: r}.a)', [1, 3, 6]),
    ]) {
      testWidgets('hides a query of the name of its loop variable read $kind', (tester) async {
        final value = await evaluate(
          tester,
          '@Each(lists, "r", total)',
          statements: 'r = Query("tool", {}, [7, 8, 9, 10])\nlists = [[1], [1, 2], [1, 2, 3]]\ntotal = $expression',
        );

        expect(value, expected);
      });
    }
  });

  group("an item's value in what runs once it is tapped", () {
    for (final (behavior, items, template, expected) in const [
      ('in a negation', '[3]', '-n', -3),
      ('in an operation', '[3]', 'n + 1', 4),
      ('in a ternary', '[3]', 'n > 2 ? n : 0', 3),
      ('in a list', '[3]', '[n, 1]', [3, 1]),
      ('in an object', '[3]', '{v: n}', {'v': 3}),
      ('in a built-in call', '[3]', '@Sum([n, 1])', 4),
      ('as a field it holds', '[{name: "a"}]', 'n.name', 'a'),
      ('as a field it lacks', '[{name: "a"}]', '[n.name, n.other]', ['a', null]),
      ('as an index of it', '[[1, 2]]', 'n[1]', 2),
      ('as a boolean', '[true]', 'n', true),
      ('as text', '["a"]', 'n', 'a'),
      ('as a list', '[[1, 2]]', 'n', [1, 2]),
      ('as an object', '[{a: 1}]', 'n', {'a': 1}),
    ]) {
      testWidgets(behavior, (tester) async {
        final probe = ProbeComponent('probe', {'value': <String, Object?>{}});
        await pumpReply(
          tester,
          'rows = Query("rows", {}, $items)\n'
          'root = Card([Probe(\$x), Buttons(@Each(rows, "n", Button("Set", @Set(\$x, $template))))])',
          components: [probe],
        );

        await tester.tap(find.text('Set'));
        await tester.pump();

        expect(probe.received.last['value'], expected);
      });
    }
  });

  testWidgets(r'an assignment on a prop that takes no binding reads the $variable', (tester) async {
    expect(await evaluate(tester, r'$p = $value + "!"', statements: r'$p = "v"'), 'v');
  });

  testWidgets(r'an @Each template reads a $variable in a prop that takes no binding', (tester) async {
    await pumpReply(
      tester,
      '\$label = "hi"\nroot = Card([Table([Col("L", @Each([1, 2], "x", Label(\$label)))])])',
    );

    expect(find.text('hi'), findsNWidgets(2));
  });

  testWidgets(r'a $variable binds the prop that takes a binding and is read by another', (tester) async {
    await pumpReply(
      tester,
      '\$p = "hi"\nroot = Card([Form("f", Buttons([]), [FormControl("L", Input("n", \$p, "text", null, \$p))]), TextContent("p: " + \$p)])',
    );
    expect(tester.widget<TextField>(find.byType(TextField)).decoration!.hintText, 'hi');

    await tester.enterText(find.byType(TextField), 'typed');
    await tester.pump();

    expect(find.text('p: typed'), findsOneWidget);
  });
}

const _nestedAbs =
    '@Abs(@Abs(@Abs(@Abs(@Abs(@Abs(@Abs(@Abs(@Abs(@Abs('
    '@Abs(@Abs(@Abs(@Abs(@Abs(@Abs(@Abs(@Abs(@Abs(@Abs('
    '@Abs(@Abs(@Abs(@Abs(@Abs(@Abs(@Abs(@Abs(@Abs(@Abs('
    '@Abs(@Abs(@Abs(@Abs(@Abs(@Abs(@Abs(@Abs(@Abs(@Abs(-1'
    '))))))))))))))))))))))))))))))))))))))))';
