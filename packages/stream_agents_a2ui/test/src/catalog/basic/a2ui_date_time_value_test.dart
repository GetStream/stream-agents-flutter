import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../a2ui_test_app.dart';

// The values a DateTimeInput writes when a person picks, and how it reads the
// values an agent writes, seen in what it shows.
void main() {
  group('writing', () {
    testWidgets('a date is written as its day', (tester) async {
      final surface = await _pumpInput(tester, '2026-09-20');

      await _pickDay(tester, '25');

      expect((await sentDataModel(tester, surface))['day'], '2026-09-25');
    });

    testWidgets('a time is written as its hours and minutes, with no seconds', (tester) async {
      final surface = await _pumpInput(tester, '19:30:45', enableTime: true);
      await tester.tap(find.byType(Icon));
      await tester.pumpAndSettle();

      await tester.tap(find.text(_localizations.okButtonLabel));
      await tester.pumpAndSettle();

      expect((await sentDataModel(tester, surface))['day'], '19:30:00');
    });

    testWidgets("a date and time is written with the device's offset from UTC", (tester) async {
      final surface = await _pumpInput(tester, '2026-09-20T19:30:00', enableDate: true, enableTime: true);

      await _pickDay(tester, '25');
      await tester.tap(find.text(_localizations.okButtonLabel));
      await tester.pumpAndSettle();

      expect((await sentDataModel(tester, surface))['day'], _withDeviceOffset(DateTime(2026, 9, 25, 19, 30)));
    });

    testWidgets('a year before 1000 is written with four digits', (tester) async {
      final surface = await _pumpInput(tester, '0976-01-01', min: '0976-01-01', max: '0976-01-31');

      await _pickDay(tester, '2');

      expect((await sentDataModel(tester, surface))['day'], '0976-01-02');
    });
  });

  group('reading', () {
    testWidgets('a date is read as that day', (tester) async {
      await _pumpInput(tester, '2026-10-02');

      expect(find.text(_localizations.formatShortDate(DateTime(2026, 10, 2))), findsOneWidget);
    });

    testWidgets('a time with seconds is read as that time', (tester) async {
      await _pumpInput(tester, '19:00:30', enableTime: true);

      expect(find.text(_time(DateTime(1970, 1, 1, 19))), findsOneWidget);
    });

    testWidgets('a time without seconds is read as that time', (tester) async {
      await _pumpInput(tester, '19:00', enableTime: true);

      expect(find.text(_time(DateTime(1970, 1, 1, 19))), findsOneWidget);
    });

    testWidgets('a date and time without an offset is read as it is written', (tester) async {
      await _pumpInput(tester, '2026-10-02T19:00:00', enableDate: true, enableTime: true);

      expect(find.text(_dateAndTime(DateTime(2026, 10, 2, 19))), findsOneWidget);
    });

    testWidgets('a date and time with Z is read at no offset', (tester) async {
      await _pumpInput(tester, '2026-10-02T19:00:00Z', enableDate: true, enableTime: true);

      expect(find.text(_dateAndTime(DateTime.utc(2026, 10, 2, 19).toLocal())), findsOneWidget);
    });

    testWidgets('a date and time with an offset is read with it, at its own clock', (tester) async {
      await _pumpInput(tester, '2026-10-02T19:00:00.123+05:30', enableDate: true, enableTime: true);

      expect(find.text(_dateAndTime(DateTime.utc(2026, 10, 2, 13, 30).toLocal())), findsOneWidget);
    });

    testWidgets('a negative offset without a colon is read', (tester) async {
      await _pumpInput(tester, '2026-10-02T19:00:00-0400', enableDate: true, enableTime: true);

      expect(find.text(_dateAndTime(DateTime.utc(2026, 10, 2, 23).toLocal())), findsOneWidget);
    });

    testWidgets('a date and time without seconds is read', (tester) async {
      await _pumpInput(tester, '2026-10-02T19:00', enableDate: true, enableTime: true);

      expect(find.text(_dateAndTime(DateTime(2026, 10, 2, 19))), findsOneWidget);
    });

    testWidgets('a date and time with a space between them is read', (tester) async {
      await _pumpInput(tester, '2026-10-02 19:00', enableDate: true, enableTime: true);

      expect(find.text(_dateAndTime(DateTime(2026, 10, 2, 19))), findsOneWidget);
    });

    testWidgets('an offset of 18 hours is read', (tester) async {
      await _pumpInput(tester, '2026-10-02T19:00:00+18:00', enableDate: true, enableTime: true);

      expect(find.text(_dateAndTime(DateTime.utc(2026, 10, 2, 1).toLocal())), findsOneWidget);
    });

    testWidgets('an offset of 18 hours behind UTC is read', (tester) async {
      await _pumpInput(tester, '2026-10-02T19:00:00-18:00', enableDate: true, enableTime: true);

      expect(find.text(_dateAndTime(DateTime.utc(2026, 10, 3, 13).toLocal())), findsOneWidget);
    });

    for (final (description, value) in [
      ("a day that doesn't exist isn't read", '2026-02-30'),
      ("a time that doesn't exist isn't read", '24:00'),
      ("an offset of more than 18 hours isn't read", '2026-10-02T19:00:00+18:01'),
      ("an offset of more than 18 hours behind UTC isn't read", '2026-10-02T19:00:00-20:00'),
      ("an offset of more than 59 minutes isn't read", '2026-10-02T19:00:00+05:75'),
      ("a text that isn't a date isn't read", 'tomorrow'),
    ]) {
      testWidgets('$description, and shows as it is written', (tester) async {
        await _pumpInput(tester, value);

        expect(find.text(value), findsOneWidget);
      });
    }

    testWidgets("an empty text isn't read, and shows nothing", (tester) async {
      await _pumpInput(tester, '');

      expect(find.text(''), findsOneWidget);
    });
  });

  // A run of the reference parser, at the time zones it was run in; see the
  // fixtures' README. Only the rows with an offset, or in UTC, name one
  // instant whatever zone this test runs in, and only those with a date: a
  // time alone is read on a day of the parser's own.
  final rows = (jsonDecode(File('test/fixtures/ios_date_values.json').readAsStringSync()) as List<Object?>)
      .cast<Map<String, Object?>>()
      .where((row) => row['kind'] == 'parse' && row['epoch'] != null && (row['input']! as String).contains('-'))
      .where((row) => row['zone'] == 'UTC' || _hasOffset(row['input']! as String))
      .toList();

  test('the reference run has rows to compare', () {
    expect(rows, isNotEmpty);
  });

  for (final row in rows) {
    final input = row['input']! as String;
    testWidgets('$input in ${row['zone']} shows the instant the reference run reads', (tester) async {
      final isDate = !input.contains(':');
      await _pumpInput(tester, input, enableDate: true, enableTime: !isDate);

      final instant = DateTime.fromMillisecondsSinceEpoch((row['epoch']! as num).floor() * 1000, isUtc: true);
      // A value without an offset shows as it is written, which the reference
      // run read in UTC.
      final shown = _hasOffset(input) ? instant.toLocal() : instant;
      expect(find.text(isDate ? _localizations.formatShortDate(shown) : _dateAndTime(shown)), findsOneWidget);
    });
  }
}

const _localizations = DefaultMaterialLocalizations();

bool _hasOffset(String text) => RegExp(r'(Z|[+-]\d\d:\d\d)$').hasMatch(text);

String _time(DateTime wall) => _localizations.formatTimeOfDay(TimeOfDay.fromDateTime(wall));

String _dateAndTime(DateTime wall) => '${_localizations.formatShortDate(wall)}, ${_time(wall)}';

// [wall] as a date and time with the device's offset from UTC, or Z at none.
String _withDeviceOffset(DateTime wall) {
  String digits(int value, int width) => '$value'.padLeft(width, '0');
  final minutes = wall.timeZoneOffset.inMinutes;
  final offset = minutes == 0
      ? 'Z'
      : '${minutes < 0 ? '-' : '+'}${digits(minutes.abs() ~/ 60, 2)}:${digits(minutes.abs() % 60, 2)}';
  return '${digits(wall.year, 4)}-${digits(wall.month, 2)}-${digits(wall.day, 2)}'
      'T${digits(wall.hour, 2)}:${digits(wall.minute, 2)}:00$offset';
}

// Shows an input of [value], bound to `/day`, above a Send button, on a
// surface that sends its data model with an action.
Future<TestSurface> _pumpInput(
  WidgetTester tester,
  String value, {
  bool? enableDate,
  bool? enableTime,
  String? min,
  String? max,
}) {
  return pumpSurface(
    tester,
    messages: [
      createSurface(
        [
          {
            'id': 'root',
            'component': 'Column',
            'children': ['day', 'send'],
          },
          {
            'id': 'day',
            'component': 'DateTimeInput',
            'label': 'Arrival',
            'value': {'@path': '/day'},
            'enableDate': ?enableDate,
            'enableTime': ?enableTime,
            'min': ?min,
            'max': ?max,
          },
          {
            'id': 'send',
            'component': 'Button',
            'child': 'send_label',
            'action': {
              'event': {'name': 'send'},
            },
          },
          {'id': 'send_label', 'component': 'Text', 'text': 'Send'},
        ],
        data: {'day': value},
        sendDataModel: true,
      ),
    ],
  );
}

Future<void> _pickDay(WidgetTester tester, String day) async {
  await tester.tap(find.byType(Icon));
  await tester.pumpAndSettle();
  await tester.tap(find.text(day));
  await tester.tap(find.text(_localizations.okButtonLabel));
  await tester.pumpAndSettle();
}
