import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../openui_test_reply.dart';

void main() {
  testWidgets('triggerAction runs the steps of the action', (tester) async {
    final reply = await _pump(tester, 'root = Stack([Button("Ask", @ToAssistant("Tell me more"))])');

    await tester.tap(find.text('Ask'));
    await tester.pump();

    expect(reply.actions.map((action) => (action.name, action.payload['message'])), [
      ('continue_conversation', 'Tell me more'),
    ]);
  });

  testWidgets('triggerAction writes a variable with a @Set step', (tester) async {
    await _pump(tester, '\$q = "here"\nroot = Stack([Button("Set", @Set(\$q, "there")), TextContent(\$q)])');

    await tester.tap(find.text('Set'));
    await tester.pump();

    expect(find.text('there', findRichText: true), findsOneWidget);
  });

  testWidgets('triggerAction continues the conversation with the label when there is no action', (tester) async {
    final reply = await _pump(tester, 'root = Stack([Button("Hello")])');

    await tester.tap(find.text('Hello'));
    await tester.pump();

    expect(reply.actions.map((action) => (action.name, action.label)), [('continue_conversation', 'Hello')]);
  });

  testWidgets('triggerAction runs with the state of the form the component is in', (tester) async {
    final reply = await _pump(
      tester,
      'root = Stack([Form("f", Buttons([Button("Go")]), [Input("n")])])',
      library: OpenUILibrary.standard.replacing('Button', _button()),
    );
    await tester.enterText(find.byType(EditableText), 'v');

    await tester.tap(find.text('Go'));
    await tester.pump();

    expect(reply.actions.single.payload['form'], 'f');
    expect(reply.actions.single.payload['values'], {
      'f': {
        'n': {'value': 'v', 'componentType': 'Input'},
      },
    });
  });

  testWidgets('triggerAction without inForm runs outside the form the component is in', (tester) async {
    final reply = await _pump(tester, 'root = Stack([Form("f", Buttons([Button("Go")]), [])])', inForm: false);

    await tester.tap(find.text('Go'));
    await tester.pump();

    expect(reply.actions.single.payload, isNot(contains('form')));
  });

  testWidgets('triggerAction runs nothing while the reply streams', (tester) async {
    late OpenUIComponentScope captured;
    final library = OpenUILibrary.standard.replacing('Button', (context, scope) {
      captured = scope;
      return const SizedBox();
    });
    final reply = await pumpReply(tester, 'root = Stack([Button("Hello")])', library: library, isStreaming: true);

    await captured.triggerAction('Hello');
    await tester.pump();

    expect(reply.actions, isEmpty);
  });

  testWidgets('triggerAction without validate runs while a field of the form fails', (tester) async {
    final reply = await _pump(tester, _formWithRequiredField);

    await tester.tap(find.text('Go'));
    await tester.pump();

    expect(reply.actions, hasLength(1));
  });

  testWidgets('triggerAction with validate runs nothing while a field of the form fails', (tester) async {
    final reply = await _pump(tester, _formWithRequiredField, validate: true);

    await tester.tap(find.text('Go'));
    await tester.pump();

    expect(reply.actions, isEmpty);
  });

  testWidgets('triggerAction with validate checks the form before a mutation', (tester) async {
    final save = TestTool('save');
    await _pump(
      tester,
      'm = Mutation("save", {})\n'
      'root = Stack([Form("f", Buttons([Button("Go", @Run(m))]), [Input("email", "", "text", {required: true})])])',
      validate: true,
      tools: [save],
    );

    await tester.tap(find.text('Go'));
    await tester.pump();

    expect(save.runs, isEmpty);
  });

  testWidgets('triggerAction with validate sends nothing to the assistant while a field of the form fails', (
    tester,
  ) async {
    final reply = await _pump(
      tester,
      'root = Stack([Form("f", Buttons([Button("Go", @ToAssistant("x"))]), [Input("email", "", "text", {required: true})])])',
      validate: true,
    );

    await tester.tap(find.text('Go'));
    await tester.pump();

    expect(reply.actions, isEmpty);
  });

  testWidgets('triggerAction with validate checks the form for a plan with a step that sends to the assistant', (
    tester,
  ) async {
    await _pump(
      tester,
      '\$q = "before"\n'
      r'root = Stack([TextContent($q), Form("f", Buttons([Button("Go", Action([@Set($q, "x"), @ToAssistant("y")]))]), [Input("email", "", "text", {required: true})])])',
      validate: true,
    );

    await tester.tap(find.text('Go'));
    await tester.pump();

    expect(find.text('before', findRichText: true), findsOneWidget);
  });

  testWidgets('triggerAction with validate runs a query while a field of the form fails', (tester) async {
    final list = TestTool('list', output: 'ok');
    await _pump(
      tester,
      'q = Query("list", {}, null)\n'
      'root = Stack([Form("f", Buttons([Button("Go", @Run(q))]), [Input("email", "", "text", {required: true})])])',
      validate: true,
      tools: [list],
    );
    final before = list.runs.length;

    await tester.tap(find.text('Go'));
    await tester.pump();

    expect(list.runs.length, before + 1);
  });

  testWidgets('triggerAction with validate runs once the fields of the form pass', (tester) async {
    final reply = await _pump(
      tester,
      _formWithRequiredField,
      library: OpenUILibrary.standard.replacing('Button', _button(validate: true)),
    );
    await tester.enterText(find.byType(EditableText), 'a@b.c');
    await tester.pump();

    await tester.tap(find.text('Go'));
    await tester.pump();

    expect(reply.actions, hasLength(1));
  });

  testWidgets('triggerAction with validate shows the error of a field that fails', (tester) async {
    await _pump(
      tester,
      'root = Stack([Form("f", Buttons([Button("Go")]), [FormControl("Email", Input("email", "", "text", {required: true}))])])',
      validate: true,
    );

    await tester.tap(find.text('Go'));
    await tester.pump();

    expect(find.text('This field is required'), findsOneWidget);
  });

  testWidgets('triggerAction with validate runs an action of @Set steps alone without checking the form', (
    tester,
  ) async {
    await _pump(
      tester,
      '\$q = "before"\n'
      r'root = Stack([TextContent($q), Form("f", Buttons([Button("Go", @Set($q, "x"))]), [Input("email", "", "text", {required: true})])])',
      validate: true,
    );

    await tester.tap(find.text('Go'));
    await tester.pump();

    expect(find.text('x', findRichText: true), findsOneWidget);
  });

  testWidgets('triggerAction with validate runs outside a form', (tester) async {
    final reply = await _pump(tester, 'root = Stack([Button("Hello")])', validate: true);

    await tester.tap(find.text('Hello'));
    await tester.pump();

    expect(reply.actions, hasLength(1));
  });

  testWidgets('triggerAction with validate runs without checking a form that left the tree', (tester) async {
    late OpenUIComponentScope captured;
    final library = OpenUILibrary.standard.replacing('Button', (context, scope) {
      captured = scope;
      return const SizedBox();
    });
    final reply = await pumpReply(tester, _formWithRequiredField, library: library);
    await tester.pumpWidget(const SizedBox());

    await captured.triggerAction('Go', validate: true);

    expect(reply.actions.single.payload['form'], 'f');
  });

  testWidgets('triggerAction completes once the action has run', (tester) async {
    late OpenUIComponentScope captured;
    final library = OpenUILibrary.standard.replacing('Button', (context, scope) {
      captured = scope;
      return const SizedBox();
    });
    final save = TestTool('save', holds: true);
    await pumpReply(
      tester,
      'm = Mutation("save", {})\nroot = Stack([Button("Go", @Run(m))])',
      library: library,
      tools: [save],
    );
    var completed = false;
    unawaited(captured.triggerAction('Go').then((_) => completed = true));
    await tester.pump();
    final completedWhileRunning = completed;

    save.runs.single.answer.complete('ok');
    await tester.pump();

    expect((completedWhileRunning, completed), (false, true));
  });

  testWidgets('triggerAction runs the action the named prop holds', (tester) async {
    final library = OpenUILibrary.chat.replacing('Table', (context, scope) => scope.buildProp('columns')).replacing(
      'Col',
      (context, scope) {
        return GestureDetector(
          onTap: () => scope.triggerAction('Col', name: 'data'),
          child: Text(scope.text('label') ?? ''),
        );
      },
    );
    final reply = await pumpReply(
      tester,
      'root = Card([Table([Col("Ask", @ToAssistant("from data"))])])',
      library: library,
    );

    await tester.tap(find.text('Ask'));
    await tester.pump();

    expect(reply.actions.single.payload['message'], 'from data');
  });
}

// A form whose required field is empty, with a `Go` button.
const _formWithRequiredField =
    'root = Stack([Form("f", Buttons([Button("Go")]), [Input("email", "", "text", {required: true})])])';

// A `Button` drawn as its label, which runs its action when tapped, checking
// the form first when [validate] is `true` and outside its form when [inForm]
// is `false`.
OpenUIComponentBuilder _button({bool validate = false, bool inForm = true}) {
  return (context, scope) {
    final label = scope.text('label') ?? '';
    return GestureDetector(
      onTap: () => scope.triggerAction(label, validate: validate, inForm: inForm),
      child: Text(label),
    );
  };
}

// Shows [program] with the standard library's `Button` drawn by [_button], or
// with [library] when given, and [tools] running its queries and mutations.
Future<TestReply> _pump(
  WidgetTester tester,
  String program, {
  bool validate = false,
  bool inForm = true,
  OpenUILibrary? library,
  List<TestTool> tools = const [],
}) {
  return pumpReply(
    tester,
    program,
    library: library ?? OpenUILibrary.standard.replacing('Button', _button(validate: validate, inForm: inForm)),
    tools: tools,
  );
}
