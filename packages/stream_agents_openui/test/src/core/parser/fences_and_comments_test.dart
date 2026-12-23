import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';

void main() {
  // What the component of a reply of [text] received, and the reply.
  Future<(Object?, TestReply)> read(WidgetTester tester, String text) async {
    final probe = ProbeComponent('probe', const {'value': <String, Object?>{}});
    final reply = await pumpReply(tester, text, components: [probe]);
    return (probe.received.lastOrNull?['value'], reply);
  }

  group('code fences', () {
    for (final (behavior, text, expected) in <(String, String, Object)>[
      (
        'the blocks are read together, without the prose around them',
        'Intro\n```openui-lang\na = 1\n```\nmiddle = 9\n```\nroot = Probe([a, middle])\n```\nend',
        [1],
      ),
      (
        'a fence inside a double-quoted string closes no block',
        '```\nroot = Probe("use ``` here")\n```',
        'use ``` here',
      ),
      ('a fence inside a double-quoted string opens no block', 'Use "```" to fence.\n```\nroot = Probe(1)\n```', 1),
      ('a block whose closing fence is missing runs to the end', 'Plan:\n```openui-lang\na = 1\nroot = Probe(a)', 1),
      ('a fence inside a multi-line string is text', 'root = Probe("x\n```\n")', 'x\n```\n'),
      (
        'a program in its block is read after prose with a line like a statement',
        'Your bill:\nTotal = 20\n```openui-lang\nroot = Probe(1)\n```',
        1,
      ),
      (
        'a block that ends without a line break is not joined to the next',
        '```\na = 1```\n```\nroot = Probe(a)\n```',
        1,
      ),
      ('a program in an unclosed block is read after a comparison', 'x == 1\n```openui\nroot = Probe(1)', 1),
    ]) {
      testWidgets(behavior, (tester) async {
        expect((await read(tester, text)).$1, expected);
      });
    }

    for (final (behavior, text) in [
      ('only an opening fence', '```'),
      ('an opening fence whose line has not ended', 'Plan:\n```openui-lang'),
      ('an opening fence with nothing after its line', 'Here:\n```\n'),
      ('an empty block', '```\n```'),
      ('a block without a line break', '```root = Probe(1)```'),
      ('a fence line of prose after prose', 'Plan:\n```Enjoy!'),
      ('white space and comments only', ' \n// root = Probe(1)\n# here\n'),
    ]) {
      testWidgets('$behavior holds no program', (tester) async {
        final (value, reply) = await read(tester, text);

        expect(value, isNull);
        expect(reply.errors.single.code, OpenUIErrorCode.parseFailed);
      });
    }

    testWidgets('an empty reply shows nothing and reports nothing', (tester) async {
      final (value, reply) = await read(tester, '');

      expect(value, isNull);
      expect(reply.errors, isEmpty);
    });
  });

  group('comments', () {
    for (final (behavior, statements, expected) in <(String, String, Object)>[
      ('a // comment is removed', 'a = 1   // + 1\nb = 2', [1, 2]),
      ('a # comment is removed', '# a = 5\na = 1 # + 1\nb = 2', [1, 2]),
      ('a single / divides', 'a = 6 / 2\nb = 2', [3, 2]),
      ('a comment ends at its line feed, after a carriage return', 'a = 1 // x\r\nb = 2', [1, 2]),
      ('markers inside double-quoted strings are kept', 'a = "x // y # z"\nb = 2', ['x // y # z', 2]),
      ('markers inside single-quoted strings are kept', "a = 'x // y # z'\nb = 2", ['x // y # z', 2]),
      (
        'a string open at the end of a line keeps protecting the next line',
        'a = "one\n// still the string"\nb = 2',
        ['one\n// still the string', 2],
      ),
      (
        'an escaped quote does not close a string',
        r'a = "say \" // kept"'
            '\nb = 2',
        ['say " // kept', 2],
      ),
    ]) {
      testWidgets(behavior, (tester) async {
        expect(await evaluate(tester, '[a, b]', statements: statements), expected);
      });
    }
  });
}
