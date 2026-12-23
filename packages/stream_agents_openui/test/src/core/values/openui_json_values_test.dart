import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';
import '../runtime/openui_component_value_test_support.dart';

void main() {
  group("a tool's answer reads as the JSON it is", () {
    // What a component reads from a query whose tool answers the text [output].
    Future<Object?> read(WidgetTester tester, String output) async {
      Object? value;
      final host = AIUIHost(
        renderers: [
          OpenUIRenderer(
            library: OpenUILibrary.chat.replacing('Table', (context, scope) => scope.buildProp('columns')).replacing(
              'Col',
              (context, scope) {
                value = scope.value('data');
                return const SizedBox();
              },
            ),
          ),
        ],
        tools: [AgentTool(name: 'tool', description: 'A test tool', run: (_) async => output)],
        readOnlyTools: {'tool'},
        send: (_) async {},
      );
      addTearDown(host.dispose);
      const document = AIUIPart(
        format: AIUIFormat.openUI,
        content: 'q = Query("tool", {}, "none")\nroot = Card([Table([Col("", q)])])',
      );
      await tester.pumpWidget(testApp(AIUIView(host: host, document: document, messageId: 'reply')));
      for (var i = 0; i < 4; i += 1) {
        await tester.pump();
      }
      return value;
    }

    final cases = [
      for (final line in File('test/fixtures/node_json_parse.txt').readAsLinesSync())
        if (line.split(' => ') case [final input, final expected]) (jsonDecode(input) as String, expected),
    ];

    for (final (input, expected) in cases) {
      testWidgets(jsonEncode(input), (tester) async {
        final value = await read(tester, input);

        if (expected == 'ERR') {
          expect(value, input, reason: "text that isn't JSON reads as itself");
        } else {
          expect('OK ${_text(value)}', _expected(input, expected));
        }
      });
    }

    test('has the cases of the fixture', () => expect(cases, hasLength(21)));
  });

  testWidgets('each kind of JSON value a tool gives reads as it is', (tester) async {
    final tool = TestTool('tool', output: jsonDecode('[null, true, 1, 1.5, "a", [], {}]'));

    expect(
      await componentValue(tester, 'q', statements: 'q = Query("tool", {}, "none")', tools: [tool]),
      [null, true, 1.0, 1.5, 'a', <Object?>[], <String, Object?>{}],
    );
  });

  group("a tool's answer nested too deep fails the query:", () {
    Object? lists(int levels) => levels == 1 ? <Object?>[] : [lists(levels - 1)];
    Object? maps(int levels) => levels == 0 ? 1 : {'a': maps(levels - 1)};

    // The value of a query whose tool answers [output], and its error.
    Future<(Object?, OpenUIError?)> run(WidgetTester tester, Object? output) async {
      final probe = ProbeComponent('probe', {'value': <String, Object?>{}});
      final reply = await pumpReply(
        tester,
        'q = Query("tool", {}, "none")\nroot = Card([Probe(q == "none" ? "none" : "answered")])',
        components: [probe],
        tools: [TestTool('tool', output: output)],
      );
      for (var i = 0; i < 4; i += 1) {
        await tester.pump();
      }
      return (probe.received.last['value'], reply.errors.singleOrNull);
    }

    for (final (kind, nested) in [('lists', lists), ('maps', maps)]) {
      testWidgets('more than 512 levels of $kind', (tester) async {
        expect(await run(tester, nested(512)), ('answered', null));

        final (value, error) = await run(tester, nested(513));
        expect(value, 'none');
        expect(error!.code, OpenUIErrorCode.toolError);
        expect(error.message, contains('nested more than 512 levels deep'));
      });
    }
  });

  group('text written as JSON', () {
    // The id of a card block's item, as a plan that sends the item has it in
    // its JSON.
    Future<String> written(WidgetTester tester, String id) async {
      final reply = await pumpReply(
        tester,
        '\$t = ${jsonEncode(id)}\n'
        r'root = Card([ContextCardBlock([ContextCardItem($t, "Title", "Body")], "grid", true, Action([@ToAssistant("Pick")]))])',
      );
      await tester.tap(find.text('Body'));
      await tester.pump();
      final context = reply.actions.single.payload['context']! as String;
      return RegExp('"itemId":"(.*)","itemTitle"', dotAll: true).firstMatch(context)![1]!;
    }

    for (final (behavior, text, escaped) in const [
      ('escapes a quote', '"', r'\"'),
      ('escapes a backslash', r'\', r'\\'),
      ('escapes a backspace', '\b', r'\b'),
      ('escapes a form feed', '\f', r'\f'),
      ('escapes a line feed', '\n', r'\n'),
      ('escapes a carriage return', '\r', r'\r'),
      ('escapes a tab', '\t', r'\t'),
      ('escapes a control character, in lowercase hex', '\u001f', r'\u001f'),
      ('escapes a lone high surrogate', '\ud800', r'\ud800'),
      ('escapes a lone low surrogate', '\udc00', r'\udc00'),
      ('keeps a line separator', '\u2028', '\u2028'),
      ('keeps an emoji', '😀', '😀'),
    ]) {
      testWidgets(behavior, (tester) async {
        expect(await written(tester, 'x${text}y'), 'x${escaped}y');
      });
    }
  });
}

// What the fixture says [input] reads as, with its numbers as Dart writes them.
//
// `-0` differs: Dart's decoder reads it as the integer 0.
String _expected(String input, String fixture) {
  if (input == '-0') return 'OK num 0.0';
  return fixture.replaceAllMapped(RegExp(r'num ([^;\]}]+)'), (match) => 'num ${double.parse(match[1]!)}');
}

// [value] as the fixture writes it.
String _text(Object? value) => switch (value) {
  final double number => 'num $number',
  final String text => 'str units=${text.codeUnits.map((unit) => unit.toRadixString(16)).join(',')}',
  final List<Object?> items => '[${items.map(_text).join('; ')}]',
  final Map<String, Object?> fields =>
    '{${fields.entries.map((entry) => '${entry.key}:${_text(entry.value)}').join('; ')}}',
  _ => '$value',
};
