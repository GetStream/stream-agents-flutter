import 'dart:math';

final _random = Random.secure();

/// A new random id (a version 4 UUID).
String randomUuid() {
  final bytes = [for (var i = 0; i < 16; i++) _random.nextInt(256)];
  bytes[6] = bytes[6] & 0x0f | 0x40;
  bytes[8] = bytes[8] & 0x3f | 0x80;
  final hex = [for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0')].join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
      '${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// How long to wait before the attempt after [attempt] failures, which is not at all after none.
Duration retryBackoff(int attempt) {
  if (attempt == 0) {
    return Duration.zero;
  }
  const maxBackoff = Duration(seconds: 3);
  final jitter = Duration(milliseconds: _random.nextInt(500));
  final calculated = const Duration(milliseconds: 200) * attempt + jitter;
  return calculated < maxBackoff ? calculated : maxBackoff;
}
