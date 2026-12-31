import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';

const _exceeded = 'evaluation budget of 200000 steps exceeded; the output was cut short';

// Ten items to make a loop long, written as a list's contents.
const _ten = '1, 2, 3, 4, 5, 6, 7, 8, 9, 10';

// Loops that build a million items.
const _tooMuch =
    '@Each([$_ten], "a", @Each([$_ten], "b", @Each([$_ten], "c", '
    '@Each([$_ten], "d", @Each([$_ten], "e", @Each([$_ten], "f", f))))))';

// [count] items, each what [item] gives.
List<Object?> _items(int count, Object? Function(int index) item) => [for (var i = 0; i < count; i += 1) item(i)];

// What [expression] evaluates to in a reply whose `$variables` hold [state],
// and the problems with the reply.
//
// The state comes from the app's tools, as a program can't write lists this
// long.
Future<(Object?, List<OpenUIError>)> _run(
  WidgetTester tester,
  String expression, {
  Map<String, Object?> state = const {},
}) async {
  final probe = ProbeComponent('probe', {'value': <String, Object?>{}});
  final reply = await pumpReply(
    tester,
    [
      for (final name in state.keys) ...['\$$name = []', '$name = Query("$name", {}, [])'],
      'load = Button("Load", Action([${[for (final name in state.keys) '@Set(\$$name, $name)'].join(', ')}]))',
      'root = Card([Probe($expression), Buttons([load])])',
    ].join('\n'),
    components: [probe],
    tools: [for (final MapEntry(:key, :value) in state.entries) TestTool(key, output: value)],
  );
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
  await tester.tap(find.text('Load'));
  await tester.pump();
  return (probe.received.last['value'], reply.errors);
}

void main() {
  group('a reply that takes too many steps to evaluate', () {
    testWidgets('has one problem, that says it exceeded the budget', (tester) async {
      final (_, errors) = await _run(tester, _tooMuch);

      final error = errors.single;
      expect(error.source, OpenUIErrorSource.runtime);
      expect(error.code, OpenUIErrorCode.runtimeError);
      expect(error.component, 'Probe');
      expect(error.message, 'Evaluating prop "value" on Probe failed: $_exceeded');
      expect(error.hint, 'Check the expression used for prop "value"');
    });

    testWidgets('has the problem on the root when picking the root runs out', (tester) async {
      final reply = await pumpReply(
        tester,
        'root = @Count($_tooMuch) > 0 ? Card([CardHeader("x")]) : Card([CardHeader("y")])',
      );

      expect(
        reply.errors.map((error) => (error.code, error.statementId, error.message)),
        contains((OpenUIErrorCode.runtimeError, 'root', 'Evaluating root failed: $_exceeded')),
      );
    });

    testWidgets('is one of more than 200,000 steps', (tester) async {
      // Each item of this loop takes three steps.
      final (within, noErrors) = await _run(tester, r'@Each($rows, "r", 1)', state: {'rows': _items(66000, (_) => 0)});
      expect(within, hasLength(66000));
      expect(noErrors, isEmpty);

      final (_, errors) = await _run(tester, r'@Each($rows, "r", 1)', state: {'rows': _items(67000, (_) => 0)});
      expect(errors.single.message, endsWith(_exceeded));
    });

    testWidgets('is not one that takes as many over several updates', (tester) async {
      final probe = ProbeComponent('probe', {'value': <String, Object?>{}});
      final reply = await pumpReply(
        tester,
        '\$n = 0\n\$rows = ${_items(15000, (_) => 0)}\n'
        r'root = Card([Probe(@Count(@Each($rows, "r", r + 1 + 1)) + $n), Buttons([Button("Add", @Set($n, $n + 1))])])',
        components: [probe],
      );

      for (var i = 0; i < 3; i += 1) {
        await tester.tap(find.text('Add'));
        await tester.pump();
      }

      expect(probe.received.last['value'], 15003);
      expect(reply.errors, isEmpty);
    });
  });

  group('what is within the budget', () {
    // Evaluates [expression] with [state], and checks it gives
    // [expected] with no problem.
    void evaluates(
      String behavior,
      String expression,
      Map<String, Object?> Function() state,
      Object? Function() expected,
    ) {
      testWidgets(behavior, (tester) async {
        final (value, errors) = await _run(tester, expression, state: state());

        expect(errors, isEmpty);
        expect(value, expected());
      });
    }

    for (final count in [500, 2000, 4000]) {
      evaluates(
        'a share of the total in each of $count rows',
        r'@Each($rows, "r", r.v / @Sum($rows.v))',
        () => {
          'rows': _items(count, (_) => {'v': 1}),
        },
        () => List.filled(count, 1 / count),
      );
    }

    evaluates(
      'a share of a total that loops with the same name',
      r'@Each($rows, "r", r.v / @Sum(@Each($rows, "r", r.v)))',
      () => {
        'rows': _items(2000, (_) => {'v': 1}),
      },
      () => List.filled(2000, 1 / 2000),
    );

    evaluates(
      'a count of a large field of each row',
      r'@Each($rows, "r", @Count(r.data))',
      () => {
        'rows': _items(60, (_) => {'data': List.filled(3000, 0)}),
      },
      () => List.filled(60, 3000),
    );

    evaluates(
      "a sum of each row's own list",
      r'@Each($rows, "r", @Sum(r.data))',
      () => {
        'rows': _items(40, (_) => {'data': List.filled(3500, 1)}),
      },
      () => List.filled(40, 3500),
    );

    evaluates(
      'a sum of 210,000 items outside any loop',
      r'@Sum($rows)',
      () => {'rows': _items(210000, (_) => 1)},
      () => 210000,
    );

    evaluates(
      'a sum of 210,000 items that reads no row, in each row of a loop',
      r'@Each([1, 2], "r", @Sum($rows))',
      () => {'rows': _items(210000, (_) => 1)},
      () => [210000, 210000],
    );

    evaluates(
      'four totals of the same 100,000 items',
      r'"" + @Sum($rows) + @Avg($rows) + @Max($rows) + @Min($rows)',
      () => {'rows': _items(100000, (_) => 1)},
      () => '100000111',
    );

    evaluates(
      'a count of a 12,000-item list in each of 1,000 rows, as a count walks no list',
      r'@Each($rows, "r", @Count(r.big ? $a : $b))',
      () => {
        'rows': _items(1000, (i) => {'big': i.isEven}),
        'a': List.filled(12000, 0),
        'b': List.filled(11000, 0),
      },
      () => _items(1000, (i) => i.isEven ? 12000 : 11000),
    );

    evaluates(
      'a count of 2,000 rows for each of 10 categories',
      r'@Each($categories, "c", @Count(@Filter($rows, "category", "==", c)))',
      () => {
        'rows': _items(2000, (i) => {'category': 'c${i % 10}'}),
        'categories': _items(10, (i) => 'c$i'),
      },
      () => List.filled(10, 200),
    );

    evaluates(
      'a count of the rows past a computed threshold, in each of 4,000 rows',
      r'@Each($rows, "r", @Count(@Filter($rows, "v", ">", 1 + 1)))',
      () => {
        'rows': _items(4000, (i) => {'v': i}),
      },
      () => List.filled(4000, 3997),
    );
  });

  group('what runs out of steps', () {
    for (final (behavior, expression) in [
      ('a filter of every row for each row', r'@Each($rows, "r", @Count(@Filter($rows, "v", "==", r.v)))'),
      (
        'a filter of every row for each row of a nested loop',
        r'@Each($rows, "r", @Each([1], "c", @Count(@Filter($rows, "v", "==", r.v))))',
      ),
      (
        "a filter of every row's field for each row",
        r'@Each($rows, "r", @Count(@Filter($rows.v, "", "==", r.v)))',
      ),
    ]) {
      testWidgets(behavior, (tester) async {
        final (_, errors) = await _run(
          tester,
          expression,
          state: {
            'rows': _items(1000, (i) => {'v': i}),
          },
        );

        expect(errors.single.message, endsWith(_exceeded));
      });
    }
  });

  group('an expression that runs out of steps', () {
    testWidgets("in a mutation's arguments keeps the mutation from running, and says why", (tester) async {
      final book = TestTool('book', isReadOnly: false);
      final reply = await pumpReply(
        tester,
        'm = Mutation("book", {who: $_tooMuch})\nroot = Card([Buttons([Button("Book", @Run(m))])])',
        tools: [book],
      );
      expect(reply.errors, isEmpty);

      await tester.tap(find.text('Book'));
      await tester.pump();

      expect(book.runs, isEmpty);
      final error = reply.errors.single;
      expect(error.source, OpenUIErrorSource.mutation);
      expect(error.code, OpenUIErrorCode.runtimeError);
      expect((error.statementId, error.component, error.toolName), ('m', 'Mutation', 'book'));
      expect(error.message, 'Mutation "book" did not run: $_exceeded');
    });

    testWidgets(r'in an @Set says why, naming its $variable', (tester) async {
      final reply = await pumpReply(
        tester,
        '\$a = ""\nroot = Card([Buttons([Button("Go", @Set(\$a, $_tooMuch))])])',
      );

      await tester.tap(find.text('Go'));
      await tester.pump();

      expect(reply.errors.single.statementId, r'$a');
      expect(reply.errors.single.message, 'Evaluating @Set of "\$a" failed: $_exceeded');
    });

    testWidgets(r"in a field's binding says why, naming its $variable", (tester) async {
      final reply = await pumpReply(
        tester,
        '\$q = ""\nroot = Stack([Input("q", "", "text", null, \$q = @Count($_tooMuch))])',
        library: OpenUILibrary.standard,
      );
      expect(reply.errors, isEmpty);

      await tester.enterText(find.byType(EditableText), 'hi');
      await tester.pump();

      expect(reply.errors.single.statementId, r'$q');
      expect(reply.errors.single.message, 'Evaluating the binding of "\$q" failed: $_exceeded');
    });

    testWidgets("in a query's tool says why", (tester) async {
      final reply = await pumpReply(
        tester,
        'q = Query("" + @Count($_tooMuch), {}, null)\nroot = Card([CardHeader("x")])',
      );

      final error = reply.errors.firstWhere((error) => error.code == OpenUIErrorCode.runtimeError);
      expect((error.source, error.statementId, error.component), (OpenUIErrorSource.runtime, 'q', 'Query'));
      expect(error.message, 'Evaluating Query "q" failed: $_exceeded');
    });
  });
}
