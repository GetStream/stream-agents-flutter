import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';
import 'app_component_lines.dart';

// How the chat and standard libraries describe their own components, to the
// agent and to the programs it writes.
void main() {
  // The scope of the one component of [type] in [program], also with an app
  // component added to the library.
  Future<OpenUIComponentScope> scopeOf(WidgetTester tester, String type, String program) async {
    late OpenUIComponentScope captured;
    final library = OpenUILibrary.chat.replacing(type, (context, scope) {
      captured = scope;
      return const SizedBox();
    });
    await pumpReply(tester, program, library: library, components: [ProbeComponent('probe', const {})]);
    return captured;
  }

  for (final (name, library, other) in [
    ('chat', OpenUILibrary.chat, 'Stack('),
    ('standard', OpenUILibrary.standard, 'SectionBlock('),
  ]) {
    test('every component of the $name library is taught on one line', () {
      final lines = instructionsOf(library: library).split('\n');

      for (final type in library.types) {
        expect(lines.where((line) => line.startsWith('$type(')), hasLength(1), reason: type);
      }
      expect(lines.where((line) => line.startsWith(other)), isEmpty);
    });
  }

  for (final (reason, line) in [
    (
      'optional props',
      'CardHeader(title?: string, subtitle?: string) — Header with optional title and subtitle',
    ),
    (
      'a prop that takes any value',
      'Col(label: string, data: any, type?: "string" | "number" | "action") — '
          'Column definition — holds label + data array',
    ),
    (
      'a prop that takes components',
      'Table(columns: Col[]) — Data table — column-oriented. Each Col holds its own data array.',
    ),
    (
      'a prop that takes one of several components',
      'OptionCard(value: string, title: string, subtitle?: string, topContent?: Icon | Image, disabled?: boolean) — '
          'A single selectable card inside an OptionCards group, with a value, title, optional subtitle and an '
          'optional Icon or Image on top.',
    ),
    (
      'an action prop',
      'Button(label: string, action?: ActionExpression, variant?: "primary" | "secondary" | "tertiary", '
          'type?: "normal" | "destructive", size?: "extra-small" | "small" | "medium" | "large") — Clickable button',
    ),
    (
      'an optional binding',
      'SwitchGroup(name: string, items: SwitchItem[], variant?: "clear" | "card" | "sunk", '
          r'value?: $binding<Record<string, boolean>>) — Group of switch toggles',
    ),
    (
      'a component without a description',
      'RadioItem(label: string, description: string, value: string)',
    ),
    (
      'fields with a default',
      'EntityList(rows?: {left: string, right: string, rightVariant?: "text" | "number"}[], '
          'size?: "small" | "default", header?: {left: string, right: string, rightVariant?: "text" | "number"}, '
          'footer?: {left: string, right: string, rightVariant?: "text" | "number"}) — '
          "Two-column key/value rows (left label, right value). size 'default' supports optional header and footer "
          "rows; rightVariant 'number' uses tabular numbers.",
    ),
  ]) {
    test('the line of a component shows $reason', () {
      expect(instructionsOf().split('\n'), contains(line));
    });
  }

  for (final (name, library, root) in [
    ('chat', OpenUILibrary.chat, 'Card'),
    ('standard', OpenUILibrary.standard, 'Stack'),
  ]) {
    testWidgets('a $name program without a root statement shows its first $root', (tester) async {
      final reply = await pumpReply(
        tester,
        'other = TextContent("other")\nbody = $root([TextContent("body")])',
        library: library,
      );

      expect(find.text('body', findRichText: true), findsOneWidget);
      expect(find.text('other', findRichText: true), findsNothing);
      expect(reply.errors.single.code, OpenUIErrorCode.noRoot);
    });
  }

  testWidgets('a component the library does not have is reported with the ones it has', (tester) async {
    final reply = await pumpReply(
      tester,
      'root = Card([Nope()])',
      components: [ProbeComponent('zeta', const {}), ProbeComponent('alpha', const {})],
    );

    final available = reply.errors.single.message.split('Available components: ').last.split(', ');
    expect(available, unorderedEquals([...OpenUILibrary.chat.types, 'Zeta', 'Alpha']));
  });

  testWidgets('the components available are listed each before the ones only it takes', (tester) async {
    final reply = await pumpReply(tester, 'root = Card([Nope()])');

    final message = reply.errors.single.message;
    expect(message, contains('Available components: Card, TextContent, MarkDownRenderer, CardHeader, '));
    expect(message, contains(', HorizontalBarChart, Series, RadarChart, '));
    expect(message, contains(', ScatterChart, ScatterSeries, Point, AreaChart, '));
  });

  testWidgets('the name of the shape of an action is not a component', (tester) async {
    final reply = await pumpReply(tester, 'root = Card([ActionExpression("x")])');

    expect(
      (reply.errors.single.code, reply.errors.single.component),
      (
        OpenUIErrorCode.unknownComponent,
        'ActionExpression',
      ),
    );
  });

  for (final action in ['"x"', '5', '{type: "open_url", url: "https://getstream.io"}', '@ToAssistant("x")']) {
    testWidgets('an action prop takes $action without a problem', (tester) async {
      final reply = await pumpReply(tester, 'root = Card([Buttons([Button("Go", $action)])])');

      expect(find.text('Go'), findsOneWidget);
      expect(reply.errors, isEmpty);
    });
  }

  testWidgets('a prop left out gets its default', (tester) async {
    final scope = await scopeOf(tester, 'EntityList', 'root = Card([EntityList()])');

    expect(scope.value('rows'), isEmpty);
    expect(scope.string('size'), 'default');
    expect(scope.value('header'), isNull);
  });

  testWidgets('a field left out gets its default', (tester) async {
    final scope = await scopeOf(tester, 'EntityList', 'root = Card([EntityList([{left: "a", right: "b"}], "small")])');

    expect(scope.value('rows'), [
      {'left': 'a', 'right': 'b', 'rightVariant': 'text'},
    ]);
    expect(scope.string('size'), 'small');
  });

  testWidgets('only a prop that takes a binding is bound to the variable it is given', (tester) async {
    final scope = await scopeOf(
      tester,
      'Input',
      r'''
$a = "hint"
$b = "text"
root = Card([Form("f", Buttons([]), [FormControl("L", Input("n", $a, "text", null, $b))])])
''',
    );

    expect(scope.string('placeholder'), 'hint');
    expect(scope.stateField('n', bindingProp: 'placeholder').isBound, isFalse);
    expect(scope.stateField('n', bindingProp: 'value').isBound, isTrue);
    expect(scope.stateField('n', bindingProp: 'value').value, 'text');
  });
}
