/// Reads the device's IANA zone, such as `Europe/Amsterdam`, for a session opened with no
/// `SessionOptions.timezone` and no `StreamAgents.defaultTimezone`.
///
/// Pure Dart cannot name the zone, so it reads none by default. Flutter apps register the
/// device's own via `StreamAgentsFlutter.ensureInitialized()`.
Future<String?> Function() deviceTimezone = noDeviceTimezone;

/// The pure-Dart [deviceTimezone], which reads no zone.
Future<String?> noDeviceTimezone() async => null;

/// [identifier] when it reads as an IANA zone, a region and a place such as `Europe/Amsterdam`, or
/// UTC under either of its names, and null when it does not: a device set to a bare offset, such as
/// `GMT+05:30`, names no zone the router knows, and the router refuses the session with it. A
/// legacy name with no region, such as `Japan` or `EST`, is dropped too.
String? ianaZone(String identifier) =>
    identifier.contains('/') || identifier == 'UTC' || identifier == 'GMT' ? identifier : null;
