import 'package:flutter/foundation.dart';

/// How long a call has lasted, such as `00:42`, or `01:00:42` from an hour.
@internal
String formatCallTime(Duration time) {
  String two(int value) => '$value'.padLeft(2, '0');
  final seconds = time.isNegative ? 0 : time.inSeconds;
  return [
    if (seconds >= 3600) two(seconds ~/ 3600),
    two(seconds ~/ 60 % 60),
    two(seconds % 60),
  ].join(':');
}
