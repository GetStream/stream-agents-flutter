import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';

// A reply whose queries run the app's `list` tool, each run answered by the
// test, and which shows the value of `q` with a component of the app.
final class _Queries {
  _Queries._(this._tester, this.reply, this.list, this._probe);

  // Shows a reply of [statements] with [fields] and [buttons] below, and
  // waits until its queries have started.
  static Future<_Queries> pump(
    WidgetTester tester,
    String statements, {
    String fields = '',
    String buttons = '',
    Object? output,
    bool holds = true,
  }) async {
    final list = TestTool('list', output: output, holds: holds);
    final probe = ProbeComponent('probe', {'value': <String, Object?>{}});
    final reply = await pumpReply(
      tester,
      program(statements, fields: fields, buttons: buttons),
      library: OpenUILibrary.standard,
      components: [probe],
      tools: [list],
    );
    final queries = _Queries._(tester, reply, list, probe);
    await queries.settle();
    return queries;
  }

  static String program(String statements, {String fields = '', String buttons = ''}) =>
      '$statements\nroot = Stack([Probe(q), Buttons([$buttons]), $fields])';

  final WidgetTester _tester;
  final TestReply reply;
  final TestTool list;
  final ProbeComponent _probe;

  Object? get value => _probe.received.last['value'];

  Iterable<Map<String, Object?>> get arguments => list.runs.map((run) => run.arguments);

  // Whether the view shows that a query is loading.
  bool get isLoading => _tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity).first).opacity < 1;

  // Lets the frames and tool answers due now happen, without time passing.
  Future<void> settle() async {
    for (var i = 0; i < 4; i += 1) {
      await _tester.pump();
    }
  }

  Future<void> answer(int run, Object? output) async {
    list.runs[run].answer.complete(output);
    await settle();
  }

  Future<void> fail(int run, [String reason = 'no']) async {
    list.runs[run].answer.completeError(Exception(reason));
    await settle();
  }

  Future<void> elapse(Duration duration) async {
    await _tester.pump(duration);
    await settle();
  }

  Future<void> type(String text, {int field = 0}) async {
    await _tester.enterText(find.byType(TextField).at(field), text);
    await settle();
  }

  Future<void> tap(String button) async {
    await _tester.tap(find.text(button));
    await settle();
  }

  // Ends the reply, so its refresh timers stop before the test ends.
  void close() => reply.host.dispose();
}

const _debounce = Duration(milliseconds: 300);

const _bound = r'Input("s", "", "text", null, $s)';

void main() {
  testWidgets('a query reads its defaults, then its result', (tester) async {
    final queries = await _Queries.pump(tester, 'q = Query("list", {}, {rows: []})');
    expect(queries.value, {'rows': <Object?>[]});
    expect(queries.isLoading, isTrue);

    await queries.answer(0, {
      'rows': [1],
    });

    expect(queries.value, {
      'rows': [1],
    });
    expect(queries.isLoading, isFalse);
  });

  group('two queries that share a fetch', () {
    for (final (behavior, first, second, runs) in [
      ('have the same arguments in another order', '{b: 1, a: {d: 2, c: 3}}', '{a: {c: 3, d: 2}, b: 1}', 1),
      ('do not have other arguments', '{a: 1}', '{a: 2}', 2),
      ('do not have NaN where the other has null', '{a: 1e400 - 1e400}', '{a: null}', 2),
      ('do not have Infinity where the other has -Infinity', '{a: 1e400}', '{a: -1e400}', 2),
      ('do not have an array where the other has text', '{a: [1]}', '{a: "[1]"}', 2),
      (r'do not read other $variables', r'{a: $x ? 1 : 1}', r'{a: $y ? 1 : 1}', 2),
    ]) {
      testWidgets(behavior, (tester) async {
        final queries = await _Queries.pump(
          tester,
          '\$x = 1\n\$y = 1\nq = Query("list", $first)\np = Query("list", $second)',
        );

        expect(queries.list.runs, hasLength(runs));
      });
    }
  });

  group('changed arguments', () {
    const program = '\$s = "a"\nq = Query("list", {s: \$s})';

    testWidgets('fetch once they stay the same for 300 ms, keeping the data shown', (tester) async {
      final queries = await _Queries.pump(tester, program, fields: _bound);
      await queries.answer(0, 'first');

      await queries.type('ab');
      await queries.elapse(const Duration(milliseconds: 200));
      await queries.type('abc');
      await queries.elapse(const Duration(milliseconds: 299));
      expect(queries.list.runs, hasLength(1));
      expect(queries.value, 'first');
      expect(queries.isLoading, isTrue);

      await queries.elapse(const Duration(milliseconds: 1));
      expect(queries.arguments, [
        {'s': 'a'},
        {'s': 'abc'},
      ]);
      expect(queries.value, 'first');
    });

    testWidgets('drop a result for the ones before', (tester) async {
      final queries = await _Queries.pump(tester, program, fields: _bound);
      await queries.type('b');
      await queries.answer(0, 'stale');
      expect(queries.value, isNull);
      expect(queries.isLoading, isTrue);

      await queries.elapse(_debounce);
      await queries.answer(1, 'fresh');
      expect(queries.value, 'fresh');
    });

    testWidgets('that come back to ones being fetched use that fetch', (tester) async {
      final queries = await _Queries.pump(tester, program, fields: _bound);
      await queries.answer(0, 'a');
      await queries.type('b');
      await queries.elapse(_debounce);
      await queries.type('c');
      await queries.type('b');
      await queries.answer(1, 'b');
      await queries.elapse(_debounce);

      expect(queries.value, 'b');
      expect(queries.isLoading, isFalse);
      expect(queries.list.runs, hasLength(2));
    });

    testWidgets(r'fetch when only a $variable they read changes', (tester) async {
      final queries = await _Queries.pump(tester, '\$s = "a"\nq = Query("list", {n: \$s.length})', fields: _bound);
      await queries.answer(0, 1);
      await queries.type('b');
      await queries.elapse(_debounce);

      expect(queries.arguments, [
        {'n': 1},
        {'n': 1},
      ]);
    });
  });

  testWidgets('a query run again while it fetches is fetched once more when it is done', (tester) async {
    final queries = await _Queries.pump(tester, 'q = Query("list")', buttons: 'Button("Again", @Run(q))');
    await queries.tap('Again');
    await queries.tap('Again');
    expect(queries.list.runs, hasLength(1));

    await queries.answer(0, 1);
    expect(queries.list.runs, hasLength(2));
    await queries.answer(1, 2);
    expect(queries.list.runs, hasLength(2));
    expect(queries.value, 2);
  });

  group('refresh', () {
    testWidgets('never runs more often than every 5 seconds', (tester) async {
      final queries = await _Queries.pump(tester, 'q = Query("list", {}, null, 1)', holds: false);
      await queries.elapse(const Duration(milliseconds: 4999));
      expect(queries.list.runs, hasLength(1));

      await queries.elapse(const Duration(milliseconds: 1));
      expect(queries.list.runs, hasLength(2));
      await queries.elapse(const Duration(seconds: 5));
      expect(queries.list.runs, hasLength(3));
      queries.close();
    });

    for (final (seconds, period) in const [
      ('30', Duration(seconds: 30)),
      ('1000000000000', Duration(milliseconds: 2147483647)),
    ]) {
      testWidgets('of every $seconds seconds runs after $period', (tester) async {
        final queries = await _Queries.pump(tester, 'q = Query("list", {}, null, $seconds)', holds: false);
        await queries.elapse(period - const Duration(milliseconds: 1));
        expect(queries.list.runs, hasLength(1));

        await queries.elapse(const Duration(milliseconds: 1));
        expect(queries.list.runs, hasLength(2));
        queries.close();
      });
    }

    testWidgets('stops when the reply no longer has the query', (tester) async {
      final queries = await _Queries.pump(tester, 'q = Query("list", {}, null, 10)', holds: false);
      await queries.reply.update('root = Stack([TextContent("x")])');
      await queries.elapse(const Duration(seconds: 30));

      expect(queries.list.runs, hasLength(1));
    });
  });

  testWidgets('a query that comes while the app is in the background shows as loading and fetches once it is back', (
    tester,
  ) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final queries = await _Queries.pump(tester, 'q = 1');

    _moveTo(tester, _toBackground);
    await queries.reply.update(_Queries.program('q = Query("list")'));
    // No frame is drawn in the background.
    await queries.elapse(const Duration(seconds: 1));
    expect(queries.list.runs, isEmpty);

    _moveTo(tester, _toForeground);
    expect(queries.list.runs, isEmpty);
    await tester.pump();
    expect(queries.isLoading, isTrue);
    await queries.settle();
    expect(queries.list.runs, hasLength(1));
    await queries.answer(0, 'ok');
    expect(queries.value, 'ok');
  });

  group('a failed query', () {
    const program = '\$s = "A"\nq = Query("list", {s: \$s}, "none")';

    testWidgets('reports the query, its tool and the reason, and reads its defaults', (tester) async {
      final queries = await _Queries.pump(tester, 'q = Query("list", {}, "none")');
      await queries.fail(0, 'list is down');

      expect(queries.reply.errors, const [
        OpenUIError(
          source: OpenUIErrorSource.query,
          code: OpenUIErrorCode.toolError,
          message: 'Query "list" failed: list is down',
          statementId: 'q',
          component: 'Query',
          toolName: 'list',
        ),
      ]);
      expect(queries.value, 'none');
      expect(queries.isLoading, isFalse);
    });

    testWidgets(r'is not fetched again when other $variables change', (tester) async {
      final queries = await _Queries.pump(tester, '\$s = ""\nq = Query("list")', fields: _bound);
      await queries.fail(0);

      for (final text in ['a', 'ab', 'abc']) {
        await queries.type(text);
        await queries.elapse(_debounce);
      }

      expect(queries.list.runs, hasLength(1));
      expect(queries.reply.errors, hasLength(1));
      expect(queries.isLoading, isFalse);
    });

    testWidgets('is fetched again when its arguments change, and not again once it failed on them', (tester) async {
      final queries = await _Queries.pump(
        tester,
        '\$t = ""\n$program',
        fields: '$_bound, Input("t", "", "text", null, \$t)',
      );
      await queries.fail(0);
      await queries.type('B');
      await queries.elapse(_debounce);
      expect(queries.list.runs, hasLength(2));
      await queries.fail(1);

      await queries.type('x', field: 1);
      await queries.elapse(_debounce);
      expect(queries.list.runs, hasLength(2));
    });

    for (final otherSucceeds in [true, false]) {
      testWidgets(
        'is fetched again on returning to its arguments after others that ${otherSucceeds ? 'succeeded' : 'failed'}',
        (tester) async {
          final queries = await _Queries.pump(tester, program, fields: _bound);
          await queries.fail(0);
          await queries.type('B');
          await queries.elapse(_debounce);
          otherSucceeds ? await queries.answer(1, 'ok') : await queries.fail(1, 'other');
          await queries.type('A');
          await queries.elapse(_debounce);

          expect(queries.arguments.map((arguments) => arguments['s']), ['A', 'B', 'A']);
        },
      );
    }

    group('beside another query', () {
      // The agent writes the reply again with other arguments.
      Future<void> rewrite(_Queries queries, {required int q, required int p}) async {
        await queries.reply.update(_Queries.program('q = Query("list", {k: $q})\np = Query("list", {k: $p})'));
        await queries.settle();
      }

      testWidgets('is not fetched again when the other one leaves its arguments', (tester) async {
        final queries = await _Queries.pump(tester, 'q = Query("list", {k: 1})\np = Query("list", {k: 1})');
        await queries.fail(0);
        await rewrite(queries, q: 1, p: 2);
        await queries.elapse(_debounce);
        expect(queries.arguments, [
          {'k': 1},
          {'k': 2},
        ]);

        await queries.answer(1, 'ok');
        await rewrite(queries, q: 1, p: 3);
        await queries.elapse(_debounce);
        expect(queries.arguments.skip(2), [
          {'k': 3},
        ]);
      });

      testWidgets('is not fetched again for the other one that reached its arguments as it waited to fetch', (
        tester,
      ) async {
        final queries = await _Queries.pump(tester, 'q = Query("list", {k: 1})\np = Query("list", {k: 1})');
        await queries.answer(0, 'ok');
        await rewrite(queries, q: 2, p: 1);
        await queries.elapse(const Duration(milliseconds: 200));
        await rewrite(queries, q: 2, p: 2);
        await queries.elapse(const Duration(milliseconds: 100));
        expect(queries.list.runs, hasLength(2));

        await queries.fail(1);
        await queries.elapse(_debounce);
        expect(queries.list.runs, hasLength(2));
      });
    });

    testWidgets('is fetched again by @Run, and reads what that gives', (tester) async {
      final queries = await _Queries.pump(
        tester,
        '\$s = ""\nq = Query("list", {}, "none")',
        fields: _bound,
        buttons: 'Button("Again", @Run(q))',
      );
      await queries.fail(0);
      await queries.tap('Again');
      expect(queries.list.runs, hasLength(2));
      await queries.fail(1);
      await queries.type('a');
      await queries.elapse(_debounce);
      expect(queries.list.runs, hasLength(2));

      await queries.tap('Again');
      await queries.answer(2, 'ok');
      expect(queries.value, 'ok');
      await queries.type('ab');
      await queries.elapse(_debounce);
      expect(queries.list.runs, hasLength(3));
    });

    testWidgets('is not reported again when the reply is rewritten, once it succeeded', (tester) async {
      const statements = 'q = Query("list")';
      const buttons = 'Button("Again", @Run(q))';
      final queries = await _Queries.pump(tester, statements, buttons: buttons);
      await queries.fail(0);
      await queries.tap('Again');
      await queries.answer(1, 'ok');
      await queries.reply.update('x = 1\n${_Queries.program(statements, buttons: buttons)}');
      await queries.settle();

      expect(queries.reply.errors, hasLength(1));
    });

    testWidgets('is fetched again by @Run while it was already fetching', (tester) async {
      final queries = await _Queries.pump(tester, 'q = Query("list")', buttons: 'Button("Again", @Run(q))');
      await queries.tap('Again');
      await queries.fail(0);

      expect(queries.list.runs, hasLength(2));
    });

    testWidgets('is retried by its refresh, which keeps running', (tester) async {
      final queries = await _Queries.pump(tester, 'q = Query("list", {}, null, 5)');
      await queries.fail(0);
      await queries.elapse(const Duration(seconds: 5));
      expect(queries.list.runs, hasLength(2));
      await queries.fail(1);
      await queries.elapse(const Duration(seconds: 5));

      expect(queries.list.runs, hasLength(3));
      queries.close();
    });

    testWidgets('is not retried while the app is in the background, and is again once it is back', (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final queries = await _Queries.pump(tester, 'q = Query("list", {}, null, 5)');
      await queries.fail(0);
      _moveTo(tester, _toBackground);
      await queries.elapse(const Duration(seconds: 30));
      expect(queries.list.runs, hasLength(1));

      _moveTo(tester, _toForeground);
      await queries.elapse(const Duration(seconds: 5));
      expect(queries.list.runs, hasLength(2));
      queries.close();
    });
  });

  testWidgets('a query that succeeded is not fetched again when other values change', (tester) async {
    final queries = await _Queries.pump(tester, '\$s = ""\nq = Query("list")', fields: _bound);
    await queries.answer(0, null);
    await queries.type('a');
    await queries.elapse(_debounce);

    expect(queries.list.runs, hasLength(1));
  });

  testWidgets('a query answered after its reply is gone changes nothing', (tester) async {
    final queries = await _Queries.pump(tester, 'q = Query("list", {}, "none")');
    queries.close();
    await queries.answer(0, 'late');

    expect(queries.value, 'none');
    expect(queries.reply.errors, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a query no longer refreshes once its reply has no text', (tester) async {
    final queries = await _Queries.pump(tester, 'q = Query("list", {}, null, 10)', holds: false);
    // Received by the host alone, as when nothing builds the reply's view again.
    queries.reply.host.receive([
      AIMessage(
        id: TestReply.messageId,
        role: MessageRole.assistant,
        text: '',
        parts: [MessagePart.ui(const AIUIPart(format: AIUIFormat.openUI, content: ''))],
      ),
    ]);
    await queries.settle();
    for (var i = 0; i < 3; i += 1) {
      await queries.elapse(const Duration(seconds: 10));
    }

    expect(queries.list.runs, hasLength(1));
    queries.close();
  });
}

// The states an app goes through to the background and back.
const _toBackground = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
const _toForeground = [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed];

void _moveTo(WidgetTester tester, List<AppLifecycleState> states) =>
    states.forEach(tester.binding.handleAppLifecycleStateChanged);
