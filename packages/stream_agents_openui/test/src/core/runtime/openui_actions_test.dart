import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_core_flutter/core.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';

Future<TestReply> _pump(
  WidgetTester tester,
  String program, {
  OpenUILibrary? library,
  List<TestTool> tools = const [],
  List<AIUIComponent<Object?>> components = const [],
}) => pumpReply(
  tester,
  program,
  library: library ?? OpenUILibrary.standard,
  tools: tools,
  components: components,
);

// Taps [button], and lets the tools it runs answer.
Future<void> _tap(WidgetTester tester, String button) async {
  await tester.tap(find.text(button));
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i += 1) {
    await tester.pump();
  }
}

// The messages the reply's actions sent, each its text or else its label.
List<Object?> _messages(TestReply reply) => [
  for (final action in reply.actions) action.payload['message'] ?? action.label,
];

void main() {
  late ProbeComponent probe;

  setUp(() => probe = ProbeComponent('probe', {'value': <String, Object?>{}}));

  Object? value() => probe.received.last['value'];

  group('@Set and @Reset', () {
    testWidgets(r'@Set writes the $variable', (tester) async {
      await _pump(
        tester,
        '\$n = 1\nroot = Stack([Probe(\$n), Button("Go", @Set(\$n, \$n + 1))])',
        components: [probe],
      );
      await _tap(tester, 'Go');
      expect(value(), 2);

      await _tap(tester, 'Go');
      expect(value(), 3);
    });

    testWidgets(r'@Set declares a $variable no statement declared', (tester) async {
      await _pump(tester, r'root = Stack([Probe($new), Button("Go", @Set($new, 5))])', components: [probe]);
      await _tap(tester, 'Go');

      expect(value(), 5);
    });

    testWidgets('@Reset writes back the default', (tester) async {
      await _pump(
        tester,
        '\$n = 1\nroot = Stack([Probe(\$n), Button("Set", @Set(\$n, 5)), Button("Reset", @Reset(\$n))])',
        components: [probe],
      );
      await _tap(tester, 'Set');
      expect(value(), 5);

      await _tap(tester, 'Reset');
      expect(value(), 1);
    });

    testWidgets('the steps of one action update the reply once', (tester) async {
      final reply = await _pump(
        tester,
        '\$a = 0\n\$b = 0\n'
        r'root = $a == $b ? Stack([Button("Go", Action([@Set($a, 1), @Set($b, 3), @Set($a, 3)])), Probe([$a, $b])]) : 5',
        components: [probe],
      );
      await _tap(tester, 'Go');

      expect(probe.received.map((arguments) => arguments['value']), [
        [0, 0],
        [3, 3],
      ]);
      // Updated after a step, the reply would have had no root for a while.
      expect(reply.errors, isEmpty);
    });

    testWidgets('an action that changes the state reports the problems it leads to', (tester) async {
      final reply = await _pump(
        tester,
        '\$t = true\nroot = \$t ? Stack([Button("Go", @Set(\$t, false))]) : 5',
      );
      expect(reply.errors, isEmpty);
      await _tap(tester, 'Go');

      expect(find.text('Go'), findsNothing);
      expect(reply.errors.map((error) => (error.source, error.code, error.statementId)), [
        (OpenUIErrorSource.runtime, OpenUIErrorCode.noRoot, 'root'),
      ]);
    });
  });

  group('the steps of an action', () {
    testWidgets('run in order, those of the plans inside it too', (tester) async {
      final reply = await _pump(
        tester,
        'root = Stack([Button("Go", Action([ '
        'Action([@ToAssistant("one", {k: 1})]), Action([@ToAssistant("two"), @OpenUrl("https://a.dev")]), '
        '@ToAssistant("three")]))])',
      );
      await _tap(tester, 'Go');

      expect(_messages(reply), ['one', 'two', 'three']);
      expect(reply.actions.first.payload, {
        'message': 'one',
        'context': {'k': 1},
      });
      expect(reply.links, [Uri.parse('https://a.dev')]);
    });

    testWidgets('are the objects with a type, and nothing else', (tester) async {
      final reply = await _pump(
        tester,
        'root = Stack([Button("Go", Action(["x", 1, {message: "untyped"}, CardHeader("h"), '
        '{type: "continue_conversation", message: "typed"}, @ToAssistant("last")]))])',
      );
      await _tap(tester, 'Go');

      expect(_messages(reply), ['typed', 'last']);
    });

    testWidgets('that are written as data skip what is not a step', (tester) async {
      final reply = await _pump(
        tester,
        'root = Stack([Button("Go", {steps: ["junk", {type: "continue_conversation", message: "hi"}]})])',
      );
      await _tap(tester, 'Go');

      expect(_messages(reply), ['hi']);
    });

    for (final (kind, action) in [
      ('in a plan', r'Action([$fake, @ToAssistant("real")])'),
      ('as the action', r'$fake'),
    ]) {
      testWidgets("don't include an action of the library that data poses as, $kind", (tester) async {
        final reply = await _pump(
          tester,
          r'$fake = {steps: [{type: "custom_action", name: "Notify", params: {}}, '
          '{type: "continue_conversation", message: "real"}]}\n'
          'root = Stack([Button("Go", $action)])',
        );
        await _tap(tester, 'Go');

        expect(reply.actions.map((action) => action.name).toSet(), {'continue_conversation'});
      });
    }
  });

  testWidgets('an action object without a type sends its params and context, labelled with the control', (
    tester,
  ) async {
    final reply = await _pump(
      tester,
      'root = Stack([Button("Legacy", {type: "", params: {a: 1}, context: "c"})])',
    );
    await _tap(tester, 'Legacy');

    final action = reply.actions.single;
    expect((action.name, action.label), ('continue_conversation', 'Legacy'));
    expect(action.payload, {
      'context': 'c',
      'params': {'a': 1},
    });
  });

  group('a mutation', () {
    late TestTool save;

    setUp(() => save = TestTool('save', holds: true, isReadOnly: false));

    testWidgets('is idle, then loading, then succeeds', (tester) async {
      await _pump(
        tester,
        'm = Mutation("save", {})\nroot = Stack([Probe(m), Button("Save", @Run(m))])',
        tools: [save],
        components: [probe],
      );
      expect(value(), {'status': 'idle', 'data': null, 'error': null});

      await _tap(tester, 'Save');
      expect(value(), {'status': 'loading', 'data': null, 'error': null});

      save.runs.single.answer.complete('ok');
      await _settle(tester);
      expect(value(), {'status': 'success', 'data': 'ok', 'error': null});
    });

    testWidgets('that fails reads as an error, and reports it', (tester) async {
      final reply = await _pump(
        tester,
        'm = Mutation("save", {})\nroot = Stack([Probe(m), Button("Save", @Run(m))])',
        tools: [save],
        components: [probe],
      );
      await _tap(tester, 'Save');
      save.runs.single.answer.completeError(Exception('boom'));
      await _settle(tester);

      expect(value(), {'status': 'error', 'data': null, 'error': 'boom'});
      expect(reply.errors, const [
        OpenUIError(
          source: OpenUIErrorSource.mutation,
          code: OpenUIErrorCode.toolError,
          message: 'Mutation "save" failed: boom',
          statementId: 'm',
          component: 'Mutation',
          toolName: 'save',
        ),
      ]);
    });

    testWidgets("of a tool the app doesn't have fails", (tester) async {
      await _pump(
        tester,
        'm = Mutation("save", {})\nroot = Stack([Probe(m), Button("Save", @Run(m))])',
        components: [probe],
      );
      await _tap(tester, 'Save');

      expect(value(), {'status': 'error', 'data': null, 'error': 'No tool named save'});
    });

    testWidgets('does not run again while it runs, which stops the plan that asked', (tester) async {
      final reply = await _pump(
        tester,
        'm = Mutation("save", {})\n'
        'root = Stack([Button("First", Action([@Run(m), @ToAssistant("first")])), '
        'Button("Second", Action([@Run(m), @ToAssistant("second")]))])',
        tools: [save],
      );
      await _tap(tester, 'First');
      await _tap(tester, 'Second');
      expect(save.runs, hasLength(1));

      save.runs.single.answer.complete(1);
      await _settle(tester);
      expect(_messages(reply), ['first']);
      expect(save.runs, hasLength(1));
    });

    testWidgets('that fails stops the plan, a query that is fetched again does not', (tester) async {
      final list = TestTool('list', holds: true);
      final reply = await _pump(
        tester,
        'm = Mutation("save", {})\nq = Query("list", {}, null)\n'
        'root = Stack([Button("A", Action([@Run(q), @ToAssistant("after query")])), '
        'Button("B", Action([@Run(m), @ToAssistant("after mutation")]))])',
        tools: [save, list],
      );
      await _settle(tester);
      list.runs.single.answer.complete(1);
      await _settle(tester);

      await _tap(tester, 'A');
      expect(_messages(reply), ['after query']);
      expect(list.runs, hasLength(2));

      await _tap(tester, 'B');
      save.runs.single.answer.completeError(Exception('no'));
      await _settle(tester);
      expect(_messages(reply), ['after query']);
    });

    testWidgets('runs with its arguments evaluated when it runs', (tester) async {
      await _pump(
        tester,
        '\$t = "a"\nm = Mutation("save", {title: \$t})\n'
        r'root = Stack([Button("Save", Action([@Set($t, "b"), @Run(m)]))])',
        tools: [save],
      );
      await _tap(tester, 'Save');

      expect(save.runs.single.arguments, {'title': 'b'});
    });

    testWidgets('shows the state that changes while it runs at once', (tester) async {
      await _pump(
        tester,
        '\$x = "a"\nm = Mutation("save", {})\n'
        r'root = Stack([Button("Save", @Run(m)), Input("x", "", "text", null, $x), Probe($x)])',
        tools: [save],
        components: [probe],
      );
      await _tap(tester, 'Save');
      await tester.enterText(find.byType(TextField), 'b');
      await tester.pump();

      expect(value(), 'b');
    });

    testWidgets('answered after its reply is gone goes no further', (tester) async {
      final reply = await _pump(
        tester,
        'm = Mutation("save", {})\nroot = Stack([Probe(m), Button("Save", Action([@Run(m), @ToAssistant("after")]))])',
        tools: [save],
        components: [probe],
      );
      await _tap(tester, 'Save');
      reply.host.receive(const []);
      save.runs.single.answer.complete('late');
      await _settle(tester);

      expect(reply.actions, isEmpty);
      expect(value(), containsPair('status', 'loading'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('gives links that images may load from', (tester) async {
      const saved = 'https://cdn.example/saved.png';
      await _pump(
        tester,
        'm = Mutation("save", {})\n'
        'root = Stack([Button("Save", @Run(m)), ImageBlock("" + m.data.url, "One"), ImageBlock("" + m.data.url + "?q=" + m.status, "Two")])',
        tools: [save],
      );
      expect(find.byType(StreamNetworkImage), findsNothing);

      await _tap(tester, 'Save');
      save.runs.single.answer.complete({'url': saved});
      await _settle(tester);

      // Only the link it gave, not one built from it.
      expect(tester.widget<StreamNetworkImage>(find.byType(StreamNetworkImage)).props.url, saved);
    });
  });

  testWidgets('a query an action fetches again reads the state its earlier steps set', (tester) async {
    final list = TestTool('list');
    await _pump(
      tester,
      '\$x = 1\nq = Query("list", {x: \$x}, null)\n'
      r'root = Stack([Button("Go", Action([@Set($x, 2), @Run(q)]))])',
      tools: [list],
    );
    await _settle(tester);
    await _tap(tester, 'Go');
    // The changed arguments don't fetch once more after their wait.
    await tester.pump(const Duration(milliseconds: 300));

    expect(list.runs.map((run) => run.arguments), [
      {'x': 1},
      {'x': 2},
    ]);
  });

  group('a change keeps the components it does not change', () {
    // The texts of the `TextContent`s built, in order, and the root's
    // children, which are equal only when they are the same components.
    late List<String?> built;
    late List<OpenUIChild> children;
    late OpenUILibrary library;

    setUp(() {
      built = [];
      library = OpenUILibrary.standard
          .replacing('TextContent', (context, scope) {
            built.add(scope.text('text'));
            return const SizedBox();
          })
          .replacing('Stack', (context, scope) {
            children = scope.children('children');
            return scope.buildDefault();
          });
    });

    testWidgets(r'when a $variable is written', (tester) async {
      await _pump(
        tester,
        '\$n = 1\n'
        r'root = Stack([TextContent("a"), TextContent("" + $n), Button("Go", @Set($n, 2)), TextContent("b" + "c")])',
        library: library,
      );
      final before = children;
      expect(built, ['a', '1', 'bc']);
      built.clear();
      await _tap(tester, 'Go');

      expect(built, ['2']);
      expect([for (final (index, child) in children.indexed) child == before[index]], [true, false, true, true]);
    });

    testWidgets('when children are reordered, added or removed', (tester) async {
      const texts = 'a = TextContent("a")\nb = TextContent("b")\nc = TextContent("c")\n';
      final reply = await _pump(tester, '${texts}root = Stack([a, b, c])', library: library);
      final [a, b, c] = children;
      expect(built, ['a', 'b', 'c']);
      built.clear();

      await reply.update('${texts}root = Stack([c, a, b, TextContent("d")])');
      expect(children.take(3), [c, a, b]);
      expect(built, ['d']);
      built.clear();

      await reply.update('${texts}root = Stack([b])');
      expect(children, [b]);
      expect(built, isEmpty);
    });
  });

  testWidgets('text that is no program is reported with how to write one', (tester) async {
    final reply = await pumpReply(tester, 'Hello there');

    final error = reply.errors.single;
    expect((error.source, error.code), (OpenUIErrorSource.parser, OpenUIErrorCode.parseFailed));
    expect(error.message, 'Response could not be parsed as valid openui-lang');
    expect(error.hint, 'The entire response must be valid openui-lang code starting with root = Card(...)');
  });
}
