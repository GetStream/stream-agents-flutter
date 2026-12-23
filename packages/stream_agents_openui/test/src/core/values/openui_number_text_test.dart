import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../openui_program_test_support.dart';
import '../runtime/openui_component_value_test_support.dart';

void main() {
  group('a number joined to text', () {
    final cases = [
      for (final line in _lines('node_number_to_string.txt'))
        if (line.split(' => ') case [final input, final expected]) (input, expected),
    ];

    for (final (input, expected) in [
      ...cases,
      ('(1e400 - 1e400)', 'NaN'),
      ('1e400', 'Infinity'),
      ('-1e400', '-Infinity'),
    ]) {
      testWidgets('$input is written $expected', (tester) async {
        expect(await evaluate(tester, '"" + $input'), expected);
      });
    }

    test('has the cases of the fixture', () => expect(cases, hasLength(32)));
  });

  group('text read as a number', () {
    // What `text` is as a number, written as the fixture writes it. Text that
    // is no number counts as 0 in arithmetic, but equals no number.
    Future<String> read(WidgetTester tester, String text) async {
      final value = await componentValue(
        tester,
        r'[$t * 1, $t == $t * 1, "" + $t * 1]',
        statements: '\$t = ${jsonEncode(text)}',
      );
      final list = value! as List<Object?>;
      final number = list[0]! as double;
      if (list[1] == false) return 'NaN';
      return number == 0 && number.isNegative ? '-0' : list[2]! as String;
    }

    final cases = [
      for (final line in _lines('node_to_number.txt'))
        if (line.split(' => ') case [final input, final expected]) (jsonDecode(input) as String, expected),
    ];

    for (final (input, expected) in [
      ...cases,
      // Past 2^53 a prefixed literal is summed digit by digit, rounding at each.
      ('0x200000000000018', '144115188075855870'),
      ('0x1fffffffffffff', '9007199254740991'),
      ('0x20000000000001', '9007199254740992'),
      ('0b111111111111111111111111111111111111111111111111111111111111', '1152921504606847000'),
      ('0o7777777777777777777777', '73786976294838210000'),
    ]) {
      testWidgets('${jsonEncode(input)} is $expected', (tester) async {
        expect(await read(tester, input), expected);
      });
    }

    test('has the cases of the fixture', () => expect(cases, hasLength(39)));

    testWidgets('is Infinity for a hexadecimal literal past the largest double', (tester) async {
      expect(await read(tester, '0x${'f' * 300}'), 'Infinity');
    });

    testWidgets('is read in linear time for a prefixed literal of a million digits', (tester) async {
      final stopwatch = Stopwatch()..start();
      await read(tester, '0o1${'0' * 1000000}');

      // Linear, this takes well under a second; quadratic, about half a minute.
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 10)));
    });
  });
}

List<String> _lines(String fixture) => File('test/fixtures/$fixture').readAsLinesSync();
