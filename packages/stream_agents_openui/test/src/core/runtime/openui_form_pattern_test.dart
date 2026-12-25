import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';

// Whether a form lets [value] through a field whose `pattern` rule is
// [pattern].
Future<bool> _passes(WidgetTester tester, String pattern, String value) async {
  final reply = await pumpReply(
    tester,
    '\$text = ${jsonEncode(value)}\n\$rules = ${jsonEncode({'pattern': pattern})}\n'
    'root = Stack([Form("f", Buttons([Button("Send", @ToAssistant("Send"))]), '
    r'[FormControl("Field", Input("field", "", "text", $rules, $text))])])',
    library: OpenUILibrary.standard,
  );
  await tester.tap(find.text('Send'));
  await tester.pump();
  final passes = reply.actions.isNotEmpty;
  expect(find.text('Invalid format'), passes ? findsNothing : findsOneWidget);
  return passes;
}

void main() {
  group('a pattern matches as in JavaScript', () {
    for (final (pattern, input, expected) in [
      // Search, not a whole match.
      ('b', 'abc', true),
      ('d', 'abc', false),
      // Anchors at the input's ends only.
      (r'^abc$', 'abc', true),
      (r'^abc$', 'abcd', false),
      ('^b', 'ab', false),
      (r'a$', 'a\n', false),
      // Classes and their escapes.
      (r'^[a-c]+$', 'abcab', true),
      (r'^[a-c]+$', 'abd', false),
      (r'^[^0-9]+$', 'abc', true),
      (r'^[^0-9]+$', 'a1', false),
      (r'^[\w.-]+$', 'a_b.c-d', true),
      (r'^[]$', 'a', false),
      (r'^[^]$', 'x', true),
      (r'^\d{3}-\d{4}$', '555-1234', true),
      (r'^\d{3}-\d{4}$', '555-123', false),
      (r'^\D+$', 'abc', true),
      (r'^\s$', ' ', true),
      (r'^\S+$', 'a b', false),
      (r'^\W$', '-', true),
      // Word boundaries.
      (r'\bcat\b', 'a cat sat', true),
      (r'\bcat\b', 'concatenate', false),
      (r'\Bcat\B', 'concatenate', true),
      // `.` matches anything but a line terminator.
      ('^a.c', 'abc', true),
      ('^a.c', 'a\nc', false),
      ('^a.c', 'a\rc', false),
      ('^a.c', 'a\u2028c', false),
      // An empty group repeated matches the empty string.
      (r'^(?:)*a$', 'a', true),
      (r'^()*a$', 'a', true),
      (r'^(?:){3}a$', 'a', true),
      (r'^(?:)+$', 'b', false),
      // Alternation and groups.
      (r'^(cat|dog)s?$', 'dogs', true),
      (r'^(cat|dog)s?$', 'cow', false),
      (r'^(?:ab)+$', 'ababab', true),
      (r'^(?:ab)+$', 'aba', false),
      (r'^(?<year>\d{4})$', '2026', true),
      (r'^(?<$_a1>x)$', 'x', true),
      ('^(|a)b', 'b', true),
      // Counts, greedy or lazy.
      (r'^a{2,3}$', 'a', false),
      (r'^a{2,3}$', 'aaa', true),
      (r'^a{2,3}$', 'aaaa', false),
      (r'^a{2,}$', 'aaaaa', true),
      (r'^a{2}$', 'aa', true),
      (r'^a+?b$', 'aaab', true),
      (r'^a*?$', 'aa', true),
      // A brace that starts no count is a brace.
      (r'^a{,2}$', 'a{,2}', true),
      (r'^{}$', '{}', true),
      // Character escapes.
      (r'^\x41B\u{1F600}$', 'AB😀', true),
      (r'^\t\n$', '\t\n', true),
      (r'^\.\*$', '.*', true),
      (r'^\0$', '\u0000', true),
      (r'^[\0]$', '\u0000', true),
      (r'^\cA$', '\u0001', true),
      (r'^[\cA]$', '\u0001', true),
      (r'^\c1$', r'\c1', true),
      // The input is read by code point.
      (r'^.$', '😀', true),
      // Lookaheads right after a leading `^`.
      (r'^(?=.*\d)(?=.*[A-Z]).{8,}$', 'Password1', true),
      (r'^(?=.*\d)(?=.*[A-Z]).{8,}$', 'password1', false),
      (r'^(?=.*\d)(?=.*[A-Z]).{8,}$', 'Pass1', false),
      (r'^(?!admin).+$', 'user', true),
      (r'^(?!admin).+$', 'admin1', false),
      ('^(?=.*a)(?:b|c)', 'ba', true),
      ('^(?=.*a)(?:b|c)', 'ca', true),
      ('^(?=.*a)(?:b|c)', 'c', false),
      // A common email pattern.
      (r'^[^\s@]+@[^\s@]+\.[^\s@]+$', 'a@b.co', true),
      (r'^[^\s@]+@[^\s@]+\.[^\s@]+$', 'a@b', false),
    ]) {
      testWidgets('/$pattern/ ${expected ? 'matches' : 'does not match'} ${jsonEncode(input)}', (tester) async {
        expect(await _passes(tester, pattern, input), expected);
        // A pattern that isn't checked passes every value; none of these
        // matches this one.
        expect(await _passes(tester, pattern, '\n9\n'), isFalse);
      });
    }
  });

  // None of these patterns could match `~`, so a value of it passes only when
  // the pattern isn't checked.
  group('a pattern that is not checked, so any value passes, is one', () {
    for (final (pattern, why) in [
      ('(?<=a)b', 'with a lookbehind'),
      ('(?<!a)b', 'with a negative lookbehind'),
      (r'(a)\1', 'with a backreference'),
      (r'(?<x>a)\k<x>', 'with a named backreference'),
      ('a(?=b)', 'with a lookahead past the start'),
      ('(?=a)b', 'with a lookahead without a leading ^'),
      ('(?i)a', 'with an inline flag'),
      ('^(?=a)b|c', 'with an alternation after a leading lookahead'),
      (r'\01', 'with a legacy octal escape'),
      (r'[\1]', 'with a legacy octal escape in a class'),
      (r'[\c1]', 'with a legacy control escape in a class'),
      ('(?<1a>x)', 'with a group name starting with a digit'),
      ('(?<a-b>x)', 'with a group name with a hyphen'),
      (r'\p{L}', 'with a Unicode property escape'),
      ('(a', 'with an unclosed group'),
      ('a)', 'with an unopened group'),
      ('[a', 'with an unclosed class'),
      ('[z-a]', 'with a range out of order'),
      ('a{3,1}', 'with counts out of order'),
      ('*a', 'with nothing to repeat'),
      ('a**', 'with a doubled count'),
      (r'a\', 'with a trailing backslash'),
      // Longer than 1,000 code units.
      ('a' * 1001, 'that is too long'),
      // Past 1,000 items once its counts are written out.
      ('(?:a{100}){11}', 'that expands too far with nested counts'),
      ('a{0,600}b{0,600}x', 'that expands too far with optional counts'),
      ('a{1001}', 'that expands too far with one count'),
      ('a{99999999999999999999}', 'whose count is no integer Dart holds'),
      // Too much work to compile.
      ('[${'b' * 400}a]{0,590}x', 'with a long class counted many times'),
      ('(?:(?:|){300}){300}x', 'with an empty group counted many times'),
      ('(?:${'(?:' * 190}a${')?' * 190}){999}x', 'with nested optional groups counted many times'),
      ('(?:${'(?:' * 190}a${')*' * 190}){999}x', 'with nested repeated groups counted many times'),
    ]) {
      testWidgets('$why: ${pattern.length > 40 ? '${pattern.substring(0, 40)}…' : pattern}', (tester) async {
        expect(await _passes(tester, pattern, '~'), isTrue);
      });
    }
  });

  group('a pattern at a limit is still checked:', () {
    for (final (pattern, name) in [
      ('a' * 1000, '1,000 code units'),
      ('(?:a{100}){10}', '(?:a{100}){10}'),
      ('a{1000}', 'a{1000}'),
    ]) {
      testWidgets(name, (tester) async {
        expect(await _passes(tester, pattern, '~'), isFalse);
      });
    }
  });

  group('a long value', () {
    testWidgets('is matched up to 4,096 code units, and fails past them', (tester) async {
      expect(await _passes(tester, 'a', 'a' * 4096), isTrue);
      expect(await _passes(tester, 'a', 'a' * 4097), isFalse);
    });

    for (final (pattern, input) in [
      (r'(a+)+$', '${'a' * 4095}b'),
      (r'^(a|a)*$', '${'a' * 4095}b'),
      ('x.*x.*y', 'x' * 4096),
      (r'(\d*)*\d*\d*x', '1' * 4096),
    ]) {
      testWidgets('that backtracks under $pattern is decided', (tester) async {
        expect(await _passes(tester, pattern, input), isFalse);
      });
    }
  });
}
