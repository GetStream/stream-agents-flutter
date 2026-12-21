import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_core_flutter/core.dart';

import '../../a2ui_test_app.dart';

void main() {
  testWidgets('an input shows its date in the device format', (tester) async {
    await pumpSurface(tester, components: [_input()], data: {'day': '2026-10-02'});

    expect(find.text(const DefaultMaterialLocalizations().formatShortDate(DateTime(2026, 10, 2))), findsOneWidget);
  });

  testWidgets('an input has no fill', (tester) async {
    await pumpSurface(tester, components: [_input()], data: {'day': '2026-10-02'});

    expect(_frameOf(tester).color, isNull);
  });

  testWidgets('an input is outlined in the border color', (tester) async {
    await pumpSurface(tester, components: [_input()], data: {'day': '2026-10-02'});

    expect((_frameOf(tester).shape as RoundedSuperellipseBorder).side.color, lightColors.borderDefault);
  });

  testWidgets('a required input left empty is outlined in the error color', (tester) async {
    await pumpSurface(
      tester,
      components: [_input(checks: _required)],
      data: const {},
    );

    expect((_frameOf(tester).shape as RoundedSuperellipseBorder).side.color, lightColors.accentError);
    expect(find.text('Pick a day.'), findsOneWidget);
  });

  testWidgets('a required input with a value is outlined in the border color', (tester) async {
    await pumpSurface(
      tester,
      components: [_input(checks: _required)],
      data: {'day': '2026-10-02'},
    );

    expect((_frameOf(tester).shape as RoundedSuperellipseBorder).side.color, lightColors.borderDefault);
  });

  testWidgets('an input is at least as tall as a person can tap', (tester) async {
    await pumpSurface(tester, components: [_input()], data: {'day': '2026-10-02'});

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });

  testWidgets('an input is as tall as a text field', (tester) async {
    await pumpSurface(
      tester,
      components: inColumn([
        _input(id: 'when'),
        // With an empty label, which the design system's field would draw
        // inside it.
        {
          'id': 'name',
          'component': 'TextField',
          'label': '',
          'value': {'@path': '/name'},
        },
      ]),
      data: {'day': '2026-10-02'},
    );

    expect(
      tester.getSize(_frame).height,
      tester.getSize(find.byType(StreamTextInput)).height,
    );
  });

  testWidgets('tapping an input of a date opens the date picker', (tester) async {
    await pumpSurface(tester, components: [_input()], data: {'day': '2026-10-02'});

    await tester.tap(find.byType(Icon));
    await tester.pumpAndSettle();

    expect(find.byType(DatePickerDialog), findsOneWidget);
  });

  testWidgets('picking a day writes it as a date', (tester) async {
    final surface = await pumpWithSend(tester, [_input(id: 'day')], data: {'day': '2026-10-02'});

    await _pickDay(tester, '15');

    expect((await sentDataModel(tester, surface))['day'], '2026-10-15');
  });

  testWidgets('closing the date picker writes nothing', (tester) async {
    final surface = await pumpWithSend(tester, [_input(id: 'day')], data: {'day': '2026-10-02'});
    await tester.tap(find.byType(Icon));
    await tester.pumpAndSettle();

    await tester.tap(find.text(const DefaultMaterialLocalizations().cancelButtonLabel));
    await tester.pumpAndSettle();

    expect((await sentDataModel(tester, surface))['day'], '2026-10-02');
  });

  testWidgets('an input of a date and a time opens the time picker after the day', (tester) async {
    await pumpSurface(
      tester,
      components: [_input(enableDate: true, enableTime: true)],
      data: {'day': '2026-10-02T19:30:00+05:45'},
    );

    await _pickDay(tester, '15');

    expect(find.byType(TimePickerDialog), findsOneWidget);
  });

  testWidgets("picking a day and a time writes them with the device's offset, at the time the value showed", (
    tester,
  ) async {
    final surface = await pumpWithSend(
      tester,
      [_input(id: 'day', enableDate: true, enableTime: true)],
      data: {'day': '2026-10-02T19:30:00+05:45'},
    );

    await _pickDay(tester, '15');
    await tester.tap(find.text(const DefaultMaterialLocalizations().okButtonLabel));
    await tester.pumpAndSettle();

    final shown = DateTime.utc(2026, 10, 2, 13, 45).toLocal();
    final picked = DateTime(2026, 10, 15, shown.hour, shown.minute);
    expect((await sentDataModel(tester, surface))['day'], _withDeviceOffset(picked));
  });

  testWidgets('a date and time written in UTC shows as the same moment on the device clock', (tester) async {
    await pumpSurface(
      tester,
      components: [_input(enableDate: true, enableTime: true)],
      data: {'day': '2026-10-02T17:30:00Z'},
    );

    final local = DateTime.utc(2026, 10, 2, 17, 30).toLocal();
    const localizations = DefaultMaterialLocalizations();
    final shown =
        '${localizations.formatShortDate(local)}, '
        '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
    expect(find.text(shown), findsOneWidget);
  });

  testWidgets('a time picked before the minimum on its day becomes the minimum', (tester) async {
    final surface = await pumpWithSend(
      tester,
      [_input(id: 'day', enableDate: true, enableTime: true, min: '2026-10-15T10:00:00')],
      data: {'day': '2026-10-15T08:00:00'},
    );

    await _pickDay(tester, '15');
    await tester.tap(find.text(const DefaultMaterialLocalizations().okButtonLabel));
    await tester.pumpAndSettle();

    final kept = DateTime(2026, 10, 15, 10);
    expect((await sentDataModel(tester, surface))['day'], _withDeviceOffset(kept));
  });

  testWidgets('a time picked after the maximum on its day becomes the maximum', (tester) async {
    final surface = await pumpWithSend(
      tester,
      [_input(id: 'day', enableDate: true, enableTime: true, max: '2026-10-15T17:00:00')],
      data: {'day': '2026-10-15T19:00:00'},
    );

    await _pickDay(tester, '15');
    await tester.tap(find.text(const DefaultMaterialLocalizations().okButtonLabel));
    await tester.pumpAndSettle();

    final kept = DateTime(2026, 10, 15, 17);
    expect((await sentDataModel(tester, surface))['day'], _withDeviceOffset(kept));
  });

  testWidgets('a time picked on a day before the maximum day keeps its time', (tester) async {
    final surface = await pumpWithSend(
      tester,
      [_input(id: 'day', enableDate: true, enableTime: true, max: '2026-10-15T17:00:00')],
      data: {'day': '2026-10-14T19:00:00'},
    );

    await _pickDay(tester, '14');
    await tester.tap(find.text(const DefaultMaterialLocalizations().okButtonLabel));
    await tester.pumpAndSettle();

    final kept = DateTime(2026, 10, 14, 19);
    expect((await sentDataModel(tester, surface))['day'], _withDeviceOffset(kept));
  });

  testWidgets('a time picked before a minimum time becomes the minimum', (tester) async {
    final surface = await pumpWithSend(
      tester,
      [_input(id: 'day', enableTime: true, min: '09:00:00')],
      data: {'day': '08:00:00'},
    );
    await tester.tap(find.byType(Icon));
    await tester.pumpAndSettle();

    await tester.tap(find.text(const DefaultMaterialLocalizations().okButtonLabel));
    await tester.pumpAndSettle();

    expect((await sentDataModel(tester, surface))['day'], '09:00:00');
  });

  testWidgets("a minimum that isn't a date is reported, and limits nothing", (tester) async {
    final surface = await pumpSurface(
      tester,
      // Bound, as a2ui_core rejects a written minimum that isn't a date.
      components: [
        {
          ..._input(),
          'min': {'@path': '/min'},
        },
      ],
      data: {'day': '2026-10-10', 'min': 'soon'},
    );

    await tester.tap(find.byType(Icon));
    await tester.pumpAndSettle();

    expect(tester.widget<DatePickerDialog>(find.byType(DatePickerDialog)).firstDate, DateTime(1900));
    expect(surface.errors.single.code, A2UIErrorCode.validationFailed);
  });

  testWidgets('a minimum after the maximum is reported', (tester) async {
    final surface = await pumpSurface(
      tester,
      components: [_input(min: '2026-10-20', max: '2026-10-05')],
      data: {'day': '2026-10-10'},
    );

    await tester.tap(find.byType(Icon));
    await tester.pumpAndSettle();

    expect(surface.errors.single.code, A2UIErrorCode.validationFailed);
  });

  testWidgets("the time picker is themed from the surface's theme", (tester) async {
    await pumpSurface(tester, components: [_input(enableTime: true)], data: {'day': '19:30:00'});

    await tester.tap(find.byType(Icon));
    await tester.pumpAndSettle();

    final picker = Theme.of(tester.element(find.byType(TimePickerDialog))).timePickerTheme;
    Color? selected(Color? color) => WidgetStateProperty.resolveAs(color, {WidgetState.selected});
    Color? unselected(Color? color) => WidgetStateProperty.resolveAs(color, const {});
    expect(picker.backgroundColor, lightColors.backgroundSurfaceCard);
    expect(picker.dialHandColor, lightColors.accentPrimary);
    expect(picker.dialBackgroundColor, lightColors.backgroundSurface);
    expect(picker.entryModeIconColor, lightColors.textSecondary);
    expect(selected(picker.hourMinuteTextColor), lightColors.accentPrimary);
    expect(unselected(picker.hourMinuteTextColor), lightColors.textPrimary);
    expect(unselected(picker.hourMinuteColor), lightColors.backgroundSurface);
    expect(selected(picker.dayPeriodTextColor), lightColors.accentPrimary);
    expect(unselected(picker.dayPeriodColor), Colors.transparent);
    expect(selected(picker.dialTextColor), lightColors.textOnAccent);
    expect(unselected(picker.dialTextColor), lightColors.textPrimary);
  });

  testWidgets('the date picker is themed with the accent color', (tester) async {
    await pumpSurface(tester, components: [_input()], data: {'day': '2026-10-02'});

    await tester.tap(find.byType(Icon));
    await tester.pumpAndSettle();

    expect(Theme.of(tester.element(find.byType(DatePickerDialog))).colorScheme.primary, lightColors.accentPrimary);
  });

  testWidgets('an input of a time opens only the time picker', (tester) async {
    await pumpSurface(tester, components: [_input(enableTime: true)], data: {'day': '19:30:00'});

    await tester.tap(find.byType(Icon));
    await tester.pumpAndSettle();

    expect(find.byType(DatePickerDialog), findsNothing);
  });

  testWidgets('picking a time writes it as a time', (tester) async {
    final surface = await pumpWithSend(tester, [_input(id: 'day', enableTime: true)], data: {'day': '19:30:00'});
    await tester.tap(find.byType(Icon));
    await tester.pumpAndSettle();

    await tester.tap(find.text(const DefaultMaterialLocalizations().okButtonLabel));
    await tester.pumpAndSettle();

    expect((await sentDataModel(tester, surface))['day'], '19:30:00');
  });

  testWidgets('an input with neither a date nor a time picks a date', (tester) async {
    await pumpSurface(tester, components: [_input(enableDate: false, enableTime: false)]);

    await tester.tap(find.byType(Icon));
    await tester.pumpAndSettle();

    expect(find.byType(DatePickerDialog), findsOneWidget);
  });

  testWidgets('the date picker starts at the minimum day', (tester) async {
    await pumpSurface(
      tester,
      components: [_input(min: '2026-10-05', max: '2026-10-20')],
      data: {'day': '2026-10-10'},
    );

    await tester.tap(find.byType(Icon));
    await tester.pumpAndSettle();

    expect(tester.widget<DatePickerDialog>(find.byType(DatePickerDialog)).firstDate, DateTime(2026, 10, 5));
  });

  testWidgets('the date picker ends at the maximum day', (tester) async {
    await pumpSurface(
      tester,
      components: [_input(min: '2026-10-05', max: '2026-10-20')],
      data: {'day': '2026-10-10'},
    );

    await tester.tap(find.byType(Icon));
    await tester.pumpAndSettle();

    expect(tester.widget<DatePickerDialog>(find.byType(DatePickerDialog)).lastDate, DateTime(2026, 10, 20));
  });

  testWidgets('the date picker starts at the minimum day for a value before it', (tester) async {
    await pumpSurface(
      tester,
      components: [_input(min: '2026-10-05', max: '2026-10-20')],
      data: {'day': '2026-09-01'},
    );

    await tester.tap(find.byType(Icon));
    await tester.pumpAndSettle();

    expect(tester.widget<DatePickerDialog>(find.byType(DatePickerDialog)).initialDate, DateTime(2026, 10, 5));
  });

  testWidgets("a date and time written without an offset is written back with the device's", (tester) async {
    final surface = await pumpWithSend(
      tester,
      [_input(id: 'day', enableDate: true, enableTime: true)],
      data: {'day': '2026-10-02T19:30:00'},
    );

    await _pickDay(tester, '15');
    await tester.tap(find.text(const DefaultMaterialLocalizations().okButtonLabel));
    await tester.pumpAndSettle();

    final picked = DateTime(2026, 10, 15, 19, 30);
    expect((await sentDataModel(tester, surface))['day'], _withDeviceOffset(picked));
  });

  testWidgets("a maximum time doesn't limit the days", (tester) async {
    await pumpSurface(
      tester,
      components: [_input(enableDate: true, enableTime: true, max: '17:00:00')],
      data: {'day': '2026-10-10T09:00:00Z'},
    );

    await tester.tap(find.byType(Icon));
    await tester.pumpAndSettle();

    expect(tester.widget<DatePickerDialog>(find.byType(DatePickerDialog)).lastDate, DateTime(2100, 12, 31));
  });

  testWidgets("a minimum time doesn't limit the days", (tester) async {
    await pumpSurface(
      tester,
      components: [_input(enableDate: true, enableTime: true, min: '09:00:00')],
      data: {'day': '2026-10-10T19:00:00Z'},
    );

    await tester.tap(find.byType(Icon));
    await tester.pumpAndSettle();

    expect(tester.widget<DatePickerDialog>(find.byType(DatePickerDialog)).firstDate, DateTime(1900));
  });

  testWidgets("a minimum after the maximum doesn't limit the days", (tester) async {
    await pumpSurface(
      tester,
      components: [_input(min: '2026-10-20', max: '2026-10-05')],
      data: {'day': '2026-10-10'},
    );

    await tester.tap(find.byType(Icon));
    await tester.pumpAndSettle();

    expect(tester.widget<DatePickerDialog>(find.byType(DatePickerDialog)).firstDate, DateTime(1900));
  });

  testWidgets('an input whose value is written as a date opens no picker, and is reported', (tester) async {
    final surface = await pumpSurface(
      tester,
      components: [
        {..._input(), 'value': '2026-10-02'},
      ],
    );

    await tester.tap(find.byType(Icon));
    await tester.pumpAndSettle();

    expect(find.byType(DatePickerDialog), findsNothing);
    expect(surface.errors.single.code, A2UIErrorCode.validationFailed);
  });

  testWidgets("a value that isn't a date shows as it is written", (tester) async {
    await pumpSurface(tester, components: [_input()], data: {'day': 'next Friday'});

    expect(find.text('next Friday'), findsOneWidget);
  });

  testWidgets('an input beside a text in a row without weights fills the rest of the row', (tester) async {
    await pumpSurface(
      tester,
      components: [
        {
          'id': 'root',
          'component': 'Row',
          'children': ['caption', 'day'],
        },
        {'id': 'caption', 'component': 'Text', 'text': 'Due'},
        _input(id: 'day'),
      ],
      data: {'day': '2026-10-02'},
    );

    expect(tester.getTopRight(_frame).dx, tester.getTopRight(find.byType(AIUIView)).dx);
  });

  testWidgets('an empty input writes nothing until the person picks', (tester) async {
    final surface = await pumpWithSend(tester, [_input(id: 'day')]);
    await tester.pump();

    expect((await sentDataModel(tester, surface))['day'], isNull);
  });

  testWidgets('an input is read as one button with its label and value', (tester) async {
    await pumpSurface(tester, components: [_input()], data: {'day': '2026-10-02'});

    final shown = const DefaultMaterialLocalizations().formatShortDate(DateTime(2026, 10, 2));
    expect(
      tester.getSemantics(find.bySemanticsLabel('Arrival, $shown')),
      isSemantics(isButton: true, hasTapAction: true),
    );
  });

  testWidgets("an input with the agent's label is read with its label and value", (tester) async {
    await pumpSurface(
      tester,
      components: [
        {
          ..._input(),
          'accessibility': {'label': 'Arrival day'},
        },
      ],
      data: {'day': '2026-10-02'},
    );

    final shown = const DefaultMaterialLocalizations().formatShortDate(DateTime(2026, 10, 2));
    expect(find.bySemanticsLabel('Arrival day, $shown'), findsOneWidget);
  });
}

Map<String, Object?> _input({
  String id = 'root',
  bool? enableDate,
  bool? enableTime,
  String? min,
  String? max,
  List<Map<String, Object?>>? checks,
}) {
  return {
    'id': id,
    'component': 'DateTimeInput',
    'label': 'Arrival',
    'value': {'@path': '/day'},
    'enableDate': ?enableDate,
    'enableTime': ?enableTime,
    'min': ?min,
    'max': ?max,
    'checks': ?checks,
  };
}

const _required = [
  {
    'condition': {
      '@call': 'required',
      'args': {
        'value': {'@path': '/day'},
      },
    },
    'message': 'Pick a day.',
  },
];

// The outlined field of the input, around its icon.
final _frame = find
    .ancestor(
      of: find.byType(Icon),
      matching: find.byWidgetPredicate((widget) => widget is Container && widget.decoration is ShapeDecoration),
    )
    .first;

ShapeDecoration _frameOf(WidgetTester tester) => tester.widget<Container>(_frame).decoration! as ShapeDecoration;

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

Future<void> _pickDay(WidgetTester tester, String day) async {
  await tester.tap(find.byType(Icon));
  await tester.pumpAndSettle();
  await tester.tap(find.text(day));
  await tester.tap(find.text(const DefaultMaterialLocalizations().okButtonLabel));
  await tester.pumpAndSettle();
}
