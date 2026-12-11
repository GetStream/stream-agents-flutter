import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:stream_agents_core/internal.dart';

/// Registers the device's own IANA zone as the one a session is opened in, if [deviceTimezone] is
/// still the pure-Dart [noDeviceTimezone] default.
///
/// Idempotent: a zone reader a test or an app installed is not overwritten.
void ensureFlutterDeviceTimezone() {
  if (deviceTimezone == noDeviceTimezone) {
    deviceTimezone = _readDeviceTimezone;
  }
}

Future<String?> _readDeviceTimezone() async =>
    ianaZone((await FlutterTimezone.getLocalTimezone()).identifier);
