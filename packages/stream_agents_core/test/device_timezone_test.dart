import 'package:stream_agents_core/internal.dart';
import 'package:test/test.dart';

void main() {
  test('ianaZone keeps IANA zones and UTC, and drops offsets and abbreviations', () {
    for (final zone in ['Europe/Amsterdam', 'Etc/GMT+5', 'UTC', 'GMT']) {
      expect(ianaZone(zone), zone);
    }
    for (final zone in ['GMT+05:30', 'CET', 'Japan', '']) {
      expect(ianaZone(zone), isNull);
    }
  });
}
