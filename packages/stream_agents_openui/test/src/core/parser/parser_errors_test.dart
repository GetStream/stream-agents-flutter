import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';

void main() {
  Future<List<OpenUIError>> errorsOf(WidgetTester tester, String program) async {
    final panel = ProbeComponent(
      'panel',
      const {
        'title': {'type': 'string'},
        'body': <String, Object?>{},
      },
      required: const ['title'],
    );
    return (await pumpReply(tester, program, components: [panel, ProbeComponent('zeta', const {})])).errors;
  }

  testWidgets('a missing argument is reported in full, with the signature as a hint', (tester) async {
    expect(await errorsOf(tester, 'root = Panel()'), [
      const OpenUIError(
        source: OpenUIErrorSource.parser,
        code: OpenUIErrorCode.missingRequired,
        message: 'missing required field "/title" — signature: Panel(title*: string, body)',
        statementId: 'root',
        component: 'Panel',
        path: '/title',
        hint: 'Signature: Panel(title*, body) — * marks required',
      ),
    ]);
  });

  testWidgets('a null argument is reported in full, with the signature as a hint', (tester) async {
    expect(await errorsOf(tester, 'root = Panel(null)'), [
      const OpenUIError(
        source: OpenUIErrorSource.parser,
        code: OpenUIErrorCode.nullRequired,
        message: 'required field "/title" cannot be null — signature: Panel(title*: string, body)',
        statementId: 'root',
        component: 'Panel',
        path: '/title',
        hint: 'Signature: Panel(title*, body) — * marks required',
      ),
    ]);
  });

  testWidgets('an unknown component is reported with the components available', (tester) async {
    final error = (await errorsOf(tester, 'root = Panel("T", [n])\nn = Nope()')).single;
    const prefix = 'Available components: ';

    expect(
      (error.source, error.code, error.statementId, error.component, error.path),
      (OpenUIErrorSource.parser, OpenUIErrorCode.unknownComponent, 'n', 'Nope', null),
    );
    expect(error.message, 'Unknown component "Nope" — not found in catalog or builtins. ${error.hint}');
    expect(error.hint, startsWith(prefix));
    expect(
      error.hint!.substring(prefix.length).split(', '),
      unorderedEquals([...OpenUILibrary.chat.types, 'Panel', 'Zeta']),
    );
  });

  for (final (name, call) in [('Query', 'Query("t", {}, {})'), ('Mutation', 'Mutation("t", {})')]) {
    testWidgets('an inline $name is reported in full, with how to write it as a statement', (tester) async {
      expect(await errorsOf(tester, 'root = Panel("T", $call)'), [
        OpenUIError(
          source: OpenUIErrorSource.parser,
          code: OpenUIErrorCode.inlineReserved,
          message: '$name() must be declared as a top-level statement, not used inline as a value',
          statementId: 'root',
          component: name,
          hint: 'Declare as a top-level statement: myVar = $name(...)',
        ),
      ]);
    });
  }

  testWidgets('other problems have no hint', (tester) async {
    final errors = await errorsOf(tester, 'root = Panel(1, "B", "X")\n\$x = @Nope()');

    expect(errors.map((error) => (error.code, error.hint)), [
      (OpenUIErrorCode.typeMismatch, null),
      (OpenUIErrorCode.excessArgs, null),
      (OpenUIErrorCode.unknownFunction, null),
    ]);
  });

  testWidgets(r'a problem in the default of a $variable is reported against that variable', (tester) async {
    final error = (await errorsOf(tester, 'root = Panel("T")\n\$x = Nope("a")')).single;

    expect((error.code, error.statementId), (OpenUIErrorCode.unknownComponent, r'$x'));
  });

  testWidgets('a statement nothing uses is not checked', (tester) async {
    expect(await errorsOf(tester, 'root = Panel("T")\nunused = Nope()'), isEmpty);
  });

  testWidgets('a problem found after a reference is reported against the statement that holds it', (tester) async {
    final error = (await errorsOf(tester, 'root = Panel("T", t, "X")\nt = CardHeader("a")')).single;

    expect((error.code, error.statementId), (OpenUIErrorCode.excessArgs, 'root'));
  });

  testWidgets('text that is no program is reported with how to write one', (tester) async {
    final reply = await pumpReply(tester, 'Hello there');

    final error = reply.errors.single;
    expect((error.source, error.code), (OpenUIErrorSource.parser, OpenUIErrorCode.parseFailed));
    expect(error.message, 'Response could not be parsed as valid openui-lang');
    expect(error.hint, 'The entire response must be valid openui-lang code starting with root = Card(...)');
  });
}
