import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';

void main() {
  group('statements', () {
    for (final (behavior, statements, expected) in <(String, String, Object)>[
      ('a line that does not start with a name is skipped', '1 = 2\nb = 3', {'a': null, 'b': 3}),
      ('a name without = after it is skipped', 'a 1\nb = 3', {'a': null, 'b': 3}),
      ('a statement with nothing after = is dropped', 'a =\nb = 3', {'a': null, 'b': 3}),
      (
        'a line break inside brackets continues the statement',
        'a = [1,\n2]\nb = 3',
        {
          'a': [1, 2],
          'b': 3,
        },
      ),
      ('a next line starting with ? continues the statement', 'a = 1\n  ? 4\n  : 5\nb = 3', {'a': 4, 'b': 3}),
      ('a next line starting with : continues an open ternary', 'a = 0 ? 4\n  : 5\nb = 3', {'a': 5, 'b': 3}),
      ('a next line starting with : without an open ternary is skipped', 'a = 1\n: 2\nb = 3', {'a': 1, 'b': 3}),
      ('blank lines between the parts of a ternary are allowed', 'a = 0\n\n  ? 4\n\n  : 5\nb = 3', {'a': 5, 'b': 3}),
      ('a name defined twice takes the later definition', 'a = 1\nb = 3\na = 2', {'a': 2, 'b': 3}),
    ]) {
      testWidgets(behavior, (tester) async {
        expect(await evaluate(tester, '{a: a, b: b}', statements: statements), expected);
      });
    }

    testWidgets('a long run of blank lines before ? is read in linear time', (tester) async {
      final stopwatch = Stopwatch()..start();
      final value = await evaluate(tester, '[a, b]', statements: 'a = 0${'\n' * 200000}? 1 : 2\nb = 3');

      // Linear, this takes milliseconds; quadratic, about half a minute.
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 5)));
      expect(value, [2, 3]);
    });
  });

  group('a reply cut off', () {
    for (final (behavior, argument, expected) in [
      ('inside a double-quoted string keeps the text so far', '"partial', 'partial'),
      ('inside a single-quoted string keeps the text so far', "'partial", 'partial'),
      ('in the middle of an escape keeps the backslash', r'"x\', r'x\'),
      (
        'inside nested brackets closes them innermost first',
        '[{x: (1',
        [
          {'x': 1},
        ],
      ),
      ('inside a call and a list closes both', '[1, @Count([4, 5', [1, 2]),
    ]) {
      testWidgets(behavior, (tester) async {
        final probe = ProbeComponent('probe', const {'value': <String, Object?>{}});
        await pumpReply(tester, 'root = Probe($argument', components: [probe]);

        expect(probe.received.single, {'value': expected});
      });
    }

    // An enum value is checked only in a reply that isn't cut off.
    for (final (behavior, program, codes) in [
      ('a reply with nothing open is whole', 'root = Choice("([{")', [OpenUIErrorCode.typeMismatch]),
      ('a reply with a bracket open is cut off', 'root = Choice("a"', <OpenUIErrorCode>[]),
      ('a reply with a string open is cut off', 'root = Choice("a")\nb = "c', <OpenUIErrorCode>[]),
      ('a closing bracket of another kind leaves a bracket open', 'root = Choice("a")\nb = [1)', <OpenUIErrorCode>[]),
    ]) {
      testWidgets(behavior, (tester) async {
        final choice = ProbeComponent('choice', const {
          'value': {
            'enum': ['active'],
          },
        });
        final reply = await pumpReply(tester, program, components: [choice]);

        expect(choice.received, hasLength(1));
        expect(reply.errors.map((error) => error.code), codes);
      });
    }
  });
}
