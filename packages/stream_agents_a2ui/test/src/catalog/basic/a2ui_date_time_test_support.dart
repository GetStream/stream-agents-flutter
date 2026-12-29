import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// [wall], a local date and time on a whole minute, as a DateTimeInput writes
// it: with the device's offset from UTC, or Z at none.
String withDeviceOffset(DateTime wall) {
  final minutes = wall.timeZoneOffset.inMinutes;
  String two(int value) => '$value'.padLeft(2, '0');
  final offset = minutes == 0
      ? 'Z'
      : '${minutes < 0 ? '-' : '+'}${two(minutes.abs() ~/ 60)}:${two(minutes.abs() % 60)}';
  return '${wall.toIso8601String().split('.').first}$offset';
}

// Opens the input's picker, picks [day] of the month shown and confirms it.
Future<void> pickDay(WidgetTester tester, String day) async {
  await tester.tap(find.byType(Icon));
  await tester.pumpAndSettle();
  await tester.tap(find.text(day));
  await tester.tap(find.text(const DefaultMaterialLocalizations().okButtonLabel));
  await tester.pumpAndSettle();
}
