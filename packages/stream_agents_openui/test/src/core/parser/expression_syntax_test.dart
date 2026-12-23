import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';

void main() {
  // What the statement `v = source` evaluates to, after those of [statements].
  Future<Object?> valueOf(WidgetTester tester, String source, {String statements = ''}) {
    return evaluate(tester, 'v', statements: '$statements\nv = $source');
  }

  group('a string', () {
    for (final (behavior, source, expected) in [
      ('in double quotes decodes its JSON escapes', r'"q\"d\\b\tt\u0041"', 'q"d\\b\ttA'),
      ('in double quotes that is not valid JSON keeps its raw text', r'"a\x"', r'a\x'),
      ('in double quotes with a raw line break keeps its raw text', '"line one\nline two"', 'line one\nline two'),
      (r"in single quotes reads \' \\ \n and \t", r"'it\'s \\ \n \t'", "it's \\ \n \t"),
      ('in single quotes passes any other escaped character through', r"'\q'", 'q'),
    ]) {
      testWidgets(behavior, (tester) async {
        expect(await valueOf(tester, source), expected);
      });
    }

    testWidgets('keeps a lone surrogate escape', (tester) async {
      expect((await valueOf(tester, r'"\ud800"'))! as String, String.fromCharCode(0xd800));
    });
  });

  group('a number', () {
    for (final (behavior, source, expected) in [
      ('after a value and a minus is subtracted', '[1 -2]', [-1]),
      ('after a minus elsewhere is negative', '[-5, 3 * -2]', [-5, -6]),
      ('reads its fraction and exponent', '[1.5, 1.5e3, 2E+2, 25e-1]', [1.5, 1500, 200, 2.5]),
      ('with a dangling exponent is NaN', '"" + 1e', 'NaN'),
      ('ends at a point without a digit after it', '"a" + 1.x', 'a'),
    ]) {
      testWidgets(behavior, (tester) async {
        expect(await valueOf(tester, source), expected);
      });
    }
  });

  group('a name', () {
    for (final (behavior, statements, source, expected) in [
      (
        'of a statement starts with a letter of either case or _',
        'Rows = 1\nrow = 2\n_x9 = 3',
        '[Rows, row, _x9]',
        [1, 2, 3],
      ),
      (r'with a $ is a state variable', r'$count = 3', r'$count', 3),
      ('without its @ is a reference even when it is a built-in function', 'Count = "mine"', 'Count([1, 2])', 'mine'),
      ('that is true, false or null is that value', '', '[true, false, null]', [true, false, null]),
    ]) {
      testWidgets(behavior, (tester) async {
        expect(await valueOf(tester, source, statements: statements), expected);
      });
    }

    testWidgets(r'needs a letter after its $, which is skipped otherwise', (tester) async {
      expect(await valueOf(tester, r'$1'), 1);
    });
  });

  group('an operator', () {
    for (final (source, expected) in <(String, Object)>[
      ('7 + 2', 9),
      ('7 - 2', 5),
      ('7 * 2', 14),
      ('7 / 2', 3.5),
      ('7 % 2', 1),
      ('[1 == 1, 1 == 2]', [true, false]),
      ('[1 != 1, 1 != 2]', [false, true]),
      ('[2 > 1, 1 > 1]', [true, false]),
      ('[1 < 2, 1 < 1]', [true, false]),
      ('[1 >= 1, 0 >= 1]', [true, false]),
      ('[1 <= 1, 2 <= 1]', [true, false]),
      ('[1 && 2, 0 && 2]', [2, 0]),
      ('[1 || 2, 0 || 2]', [1, 2]),
      ('[1 & 2, 0 & 2]', [2, 0]),
      ('[1 | 2, 0 | 2]', [1, 2]),
      ('!1', false),
      ('0 ? "a" : "b"', 'b'),
    ]) {
      testWidgets('$source gives $expected', (tester) async {
        expect(await valueOf(tester, source), expected);
      });
    }

    testWidgets('- negates what is not a number literal', (tester) async {
      expect(await valueOf(tester, '-x', statements: 'x = 3'), -3);
    });
  });

  group('precedence:', () {
    const names = 'a = {b: false}\nm = [0, [7]]\ntwo = 2';
    for (final (behavior, source, expected) in <(String, String, Object)>[
      ('* binds tighter than +', '1 + 2 * 3', 7),
      ('+ binds tighter than a comparison', '1 + 2 > 3', false),
      ('a comparison binds tighter than ==', '1 > 2 == true', false),
      ('== binds tighter than &&', '2 == 2 && 3', 3),
      ('&& binds tighter than ||', '1 || 0 && 0', 1),
      ('|| binds tighter than ?:', '1 || 0 ? "c" : "d"', 'c'),
      ('! binds tighter than *', '!0 * 2', 2),
      ('- before a name binds tighter than +', '-two + 1', -1),
      ('a member read binds tighter than !', '!a.b', true),
      ('?: groups to the right', '1 ? "b" : 0 ? "d" : "e"', 'b'),
      ('subtraction groups to the left', '10 - 2 - 3', 5),
      ('parentheses group', '(1 + 2) * 3', 9),
      ('indexes chain', 'm[1][0]', 7),
    ]) {
      testWidgets(behavior, (tester) async {
        expect(await valueOf(tester, source, statements: names), expected);
      });
    }
  });

  group('a field read', () {
    for (final (kind, source) in [
      ('a name', 'a.x'),
      ('a type name', 'a.Card'),
      ('digits', 'a.0'),
      ('a string', 'a."two words"'),
      (r'a $name, without its $', r'a.$s'),
    ]) {
      testWidgets('takes $kind', (tester) async {
        const object = 'a = {x: 1, Card: 1, 0: 1, "two words": 1, s: 1}';

        expect(await valueOf(tester, source, statements: object), 1);
      });
    }
  });

  testWidgets(r'object keys are names, strings, numbers as text, types and $names without their $', (tester) async {
    expect(await valueOf(tester, r'{name: 1, "quoted key": 2, 2: 3, 1e21: 4, Card: 5, $s: 6}'), {
      'name': 1,
      'quoted key': 2,
      '2': 3,
      '1e+21': 4,
      'Card': 5,
      's': 6,
    });
  });

  testWidgets('the last of two equal keys in an object wins', (tester) async {
    expect(await valueOf(tester, '{a: 1, a: 2}'), {'a': 2});
  });

  testWidgets('commas between items are optional and a trailing one is ignored', (tester) async {
    expect(await valueOf(tester, '[1 2, 3,]'), [1, 2, 3]);
  });

  testWidgets('commas between arguments are optional and a trailing one is ignored', (tester) async {
    final pair = ProbeComponent('pair', const {'a': <String, Object?>{}, 'b': <String, Object?>{}});
    final reply = await pumpReply(tester, 'root = Pair(1 2,)', components: [pair]);

    expect(pair.received.single, {'a': 1, 'b': 2});
    expect(reply.errors, isEmpty);
  });

  testWidgets('spaces, tabs and carriage returns only separate', (tester) async {
    expect(await evaluate(tester, '[a,\tb]', statements: 'a \t= 1 \t\r\nb = 2\r'), [1, 2]);
  });

  testWidgets('characters that mean nothing are skipped', (tester) async {
    expect(await valueOf(tester, '[1 ; 😀 , 2 ~ ]'), [1, 2]);
  });

  testWidgets('what follows a complete expression is ignored', (tester) async {
    expect(await valueOf(tester, '1 2'), 1);
  });

  testWidgets('an expression that starts with nothing it can is null', (tester) async {
    expect(await evaluate(tester, '{v: v, next: next}', statements: 'v = )\nnext = 1'), {'v': null, 'next': 1});
  });

  testWidgets('Action is a call without its @', (tester) async {
    expect(await valueOf(tester, 'Action([])'), {'steps': <Object?>[]});
  });

  testWidgets(r'a field bound with $name = expression sets the variable to what the expression gives', (tester) async {
    await pumpReply(
      tester,
      'root = Card([Form("f", Buttons([Button("Go")]), [FormControl("Name", '
      r'Input("name", "", "text", null, $greeting = "Hi " + $value))]), TextContent("Greeting: " + $greeting)])',
    );
    await tester.enterText(find.byType(EditableText), 'Ana');
    await tester.pump();

    expect(find.text('Greeting: Hi Ana'), findsOneWidget);
  });

  testWidgets('any run of characters is read without failing', (tester) async {
    final random = Random(42);
    const alphabet = 'aZ09_\$@"\'\\()[]{},:=.?+-*/%!<>&| \t\r\n#😀';
    final probe = ProbeComponent('probe', const {'value': <String, Object?>{}});
    final reply = await pumpReply(tester, '', components: [probe]);

    for (var i = 0; i < 2000; i += 1) {
      final text = String.fromCharCodes([
        for (var length = random.nextInt(40); length > 0; length -= 1)
          alphabet.codeUnitAt(random.nextInt(alphabet.length)),
      ]);
      await reply.update('root = Probe($text');
      expect(tester.takeException(), isNull, reason: text);
    }
    await reply.update('root = Probe("Still here")');

    expect(probe.received.last, {'value': 'Still here'});
  });
}
