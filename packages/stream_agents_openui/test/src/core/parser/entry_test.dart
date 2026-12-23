import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';

void main() {
  // The texts the `Note` components of a reply of [program] received, and the
  // reply. The root component of its library is `Card`.
  Future<(List<Object?>, TestReply)> show(WidgetTester tester, String program) async {
    final note = ProbeComponent(
      'note',
      const {
        'text': {'type': 'string'},
      },
      required: const ['text'],
    );
    final reply = await pumpReply(tester, program, components: [note]);
    return ([for (final arguments in note.received) arguments['text']], reply);
  }

  testWidgets('the statement named root is the entry', (tester) async {
    final (texts, reply) = await show(tester, 'page = Card([Note("page")])\nroot = Note("root")');

    expect(texts, ['root']);
    expect(reply.errors, isEmpty);
  });

  testWidgets('without root, the first statement calling the root component renders, with a warning', (tester) async {
    final (texts, reply) = await show(tester, 'title = Note("a")\npage = Card([title])\nlater = Card([Note("b")])');
    final error = reply.errors.single;

    expect(texts, ['a']);
    expect((error.code, error.isWarning, error.statementId), (OpenUIErrorCode.noRoot, true, 'page'));
    expect(
      error.message,
      'No root statement. Rendering the first statement that calls the root component Card',
    );
  });

  testWidgets('a statement defined twice keeps the place of its first definition', (tester) async {
    final (texts, reply) = await show(
      tester,
      'a = Card([Note("first")])\nb = Card([Note("other")])\na = Card([Note("later")])',
    );

    expect(texts, ['later']);
    expect(reply.errors.single.statementId, 'a');
  });

  testWidgets('without root, one that fails its checks is reported as an error, not a warning', (tester) async {
    final (_, reply) = await show(tester, 'page = Card()');

    expect(
      reply.errors.map((error) => (error.code, error.isWarning)),
      [(OpenUIErrorCode.missingRequired, false), (OpenUIErrorCode.noRoot, false)],
    );
  });

  testWidgets('a state declaration is never the entry', (tester) async {
    final (texts, reply) = await show(tester, '\$tab = Card([Note("tab")])\npage = Card([Note("page")])');

    expect(texts, ['page']);
    expect(reply.errors.single.statementId, 'page');
  });

  testWidgets('without any entry, the error names the root component and no statement', (tester) async {
    final (texts, reply) = await show(tester, 'title = Note("a")');
    final error = reply.errors.single;

    expect(texts, isEmpty);
    expect((error.code, error.isWarning, error.statementId), (OpenUIErrorCode.noRoot, false, null));
    expect(error.message, 'No root statement, and no statement calls the root component Card');
  });

  for (final program in ['root = "hello"', r'root = $x + 1']) {
    testWidgets('$program, which can never be a component, is reported by the parser', (tester) async {
      final (_, reply) = await show(tester, program);
      final error = reply.errors.single;

      expect((error.source, error.code), (OpenUIErrorSource.parser, OpenUIErrorCode.noRoot));
      expect(error.message, 'root does not evaluate to a component');
    });
  }

  for (final program in ['root = Note(null)', 'root = page\npage = Note(null)']) {
    testWidgets('a root whose component failed its checks reports only that ($program)', (tester) async {
      final (texts, reply) = await show(tester, program);

      expect(texts, isEmpty);
      expect(reply.errors.map((error) => error.code), [OpenUIErrorCode.nullRequired]);
    });
  }

  testWidgets(r'a root such as $dark ? a : b shows the component it picks', (tester) async {
    const program = 'root = \$dark ? a : b\na = Note("dark")\nb = Note("light")';
    final (light, lightReply) = await show(tester, '\$dark = false\n$program');
    final (dark, darkReply) = await show(tester, '\$dark = true\n$program');

    expect([...light, ...dark], ['light', 'dark']);
    expect([...lightReply.errors, ...darkReply.errors], isEmpty);
  });
}
