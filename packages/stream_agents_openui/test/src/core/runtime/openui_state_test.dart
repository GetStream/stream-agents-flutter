import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';

// A reply that shows the values of its `$variables` with a component of the
// app, in a host that kept [state] for it from before.
final class _Reply {
  _Reply(this._tester, {Object? state}) {
    addTearDown(host.dispose);
    host.setState(_id, state);
  }

  static const _id = 'reply';

  final WidgetTester _tester;
  final actions = <AIUIAction>[];
  final _probe = ProbeComponent('probe', {'value': <String, Object?>{}});
  late final host = AIUIHost(
    renderers: [OpenUIRenderer(library: OpenUILibrary.standard)],
    components: [_probe],
    send: (action) async => actions.add(action),
  );

  // What `Probe(…)` shows.
  Object? get value => _probe.received.last['value'];

  Object? get state => host.state(_id);

  Future<void> show(String program, {bool isStreaming = false}) async {
    final document = AIUIPart(format: AIUIFormat.openUI, content: program, isStreaming: isStreaming);
    await _tester.pumpWidget(testApp(AIUIView(host: host, document: document, messageId: _id)));
    await _tester.pump();
  }

  Future<void> type(String text) async {
    await _tester.enterText(find.byType(TextField), text);
    await _tester.pump();
  }

  Future<void> tap(String button) async {
    await _tester.tap(find.text(button));
    await _tester.pump();
  }
}

void main() {
  // A program that declares `$name` as [name], after [declarations], and
  // shows it, `$other` and a field bound to `$name`.
  String program(String name, {String declarations = ''}) =>
      '$declarations\$name = "$name"\n'
      r'root = Stack([Probe([$name, $other]), Input("n", "", "text", null, $name), '
      r'Button("Set", @Set($name, "set")), Button("Reset", @Reset($name))])';

  group('a declared default', () {
    testWidgets('is followed as it changes while nothing was entered', (tester) async {
      final reply = _Reply(tester);
      await reply.show(program('X'), isStreaming: true);
      expect(reply.value, ['X', null]);

      await reply.show(program('Y'), isStreaming: true);
      expect(reply.value, ['Y', null]);
      await reply.show(program('Z'));
      expect(reply.value, ['Z', null]);
      expect(reply.state, isNull);
    });

    testWidgets('never replaces what the person entered', (tester) async {
      final reply = _Reply(tester);
      await reply.show(program('X'));
      await reply.type('typed');
      await reply.show(program('Y'));

      expect(reply.value, ['typed', null]);
    });

    testWidgets('is followed again after @Reset', (tester) async {
      final reply = _Reply(tester);
      await reply.show(program('X'));
      await reply.tap('Set');
      expect(reply.value, ['set', null]);
      await reply.tap('Reset');
      expect(reply.value, ['X', null]);

      await reply.show(program('Y'));
      expect(reply.value, ['Y', null]);
    });

    testWidgets('never replaces what the person entered, though its declaration went away for a while', (tester) async {
      final reply = _Reply(tester);
      await reply.show(program('X'));
      await reply.type('typed');
      await reply.show('root = Stack([Probe(1)])', isStreaming: true);
      expect(reply.value, 1);

      await reply.show(program('X'), isStreaming: true);
      expect(reply.value, ['typed', null]);
    });
  });

  group('kept state', () {
    testWidgets('wins over the declared defaults, as they change too', (tester) async {
      final reply = _Reply(tester, state: {r'$name': 'A'});
      await reply.show(program('X'), isStreaming: true);
      expect(reply.value, ['A', null]);

      await reply.show(program('Y', declarations: '\$other = 1\n'), isStreaming: true);
      expect(reply.value, ['A', 1]);
      await reply.show(program('Z', declarations: '\$other = 2\n'));
      expect(reply.value, ['A', 2]);
    });

    testWidgets('wins over a default that arrives after the reply started empty', (tester) async {
      final reply = _Reply(tester, state: {r'$name': 'A'});
      await reply.show('', isStreaming: true);
      await reply.show(program('X'), isStreaming: true);

      expect(reply.value, ['A', null]);
    });

    testWidgets('is replaced by what the person enters, which a later declaration keeps', (tester) async {
      final reply = _Reply(tester, state: {r'$name': 'A'});
      await reply.show(program('X'));
      await reply.type('B');
      await reply.show(program('X', declarations: '\$other = 1\n'));

      expect(reply.value, ['B', 1]);
    });

    testWidgets('gives a field its value, and keeps what is typed over it through a later declaration', (tester) async {
      const field = 'root = Stack([Input("f")])';
      final reply = _Reply(tester, state: {'f': 'A'});
      await reply.show(field);
      expect(find.widgetWithText(TextField, 'A'), findsOneWidget);

      await reply.type('B');
      await reply.show('\$other = 1\n$field');
      expect(find.widgetWithText(TextField, 'B'), findsOneWidget);
    });

    testWidgets('is the whole state once the person enters something', (tester) async {
      final first = _Reply(tester);
      await first.show(program('X', declarations: '\$other = 1\n'));
      expect(first.state, isNull);
      await first.type('typed');

      final second = _Reply(tester, state: first.state);
      await second.show(program('Y', declarations: '\$other = 2\n'));
      expect(second.value, ['typed', 1]);
    });
  });

  group('a field', () {
    testWidgets(r"writes its $variable through its binding's expression", (tester) async {
      final reply = _Reply(tester);
      await reply.show('\$q = ""\nroot = Stack([Probe(\$q), Input("q", "", "text", null, \$q = \$value + "!")])');
      await reply.type('hi');

      expect(reply.value, 'hi!');
    });

    testWidgets("writes what was entered when its binding's expression gives nothing", (tester) async {
      final reply = _Reply(tester);
      await reply.show(r'root = Stack([Probe($q), Input("q", "", "text", null, $q = $value[50])])');
      await reply.type('typed');

      expect(reply.value, 'typed');
    });
  });

  group('a password', () {
    testWidgets('named like a form never goes out as that form', (tester) async {
      final reply = _Reply(tester);
      await reply.show(
        'root = Stack([Input("f", "", "password"), Form("f", Buttons([Button("Go", @ToAssistant("Go"))]), [])])',
      );
      await reply.type('hunter2');
      await reply.tap('Go');

      expect(reply.actions.single.payload['form'], 'f');
      expect(reply.actions.single.payload.toString(), isNot(contains('hunter2')));
    });

    testWidgets(r'named like a $variable reads as nothing', (tester) async {
      final reply = _Reply(tester);
      await reply.show(r'root = Stack([Input("$p", "", "password"), Probe(["p", $p, $other]), Input("$other")])');
      final (password, other) = (find.byType(TextField).first, find.byType(TextField).last);
      await tester.enterText(password, 'hunter2');
      await tester.enterText(other, 'plain');
      await tester.pump();

      expect(reply.value, ['p', null, 'plain']);
    });

    testWidgets('is not kept for the next time the reply shows', (tester) async {
      const form =
          'root = Stack([Form("f", Buttons([]), [FormControl("U", Input("u")), FormControl("P", Input("p", "", "password"))])])';
      final first = _Reply(tester);
      await first.show(form);
      await tester.enterText(find.byType(TextField).last, 'hunter2');
      await tester.enterText(find.byType(TextField).first, 'ada');
      await tester.pump();

      final second = _Reply(tester, state: first.state);
      await second.show(form);
      expect(find.widgetWithText(TextField, 'ada'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'hunter2'), findsNothing);
    });
  });

  testWidgets(r'a $variable reads without the secret fields in it, at any depth', (tester) async {
    final value = await evaluate(
      tester,
      r'$v',
      statements:
          r'$v = {login: {user: {value: "ada", componentType: "Input"}, '
          'password: {value: "x", componentType: "Input", secret: true}, list: [{value: "y", secret: true}, 1]}}',
    );

    expect(value, {
      'login': {
        'user': {'value': 'ada', 'componentType': 'Input'},
        'list': [1],
      },
    });
  });
}
