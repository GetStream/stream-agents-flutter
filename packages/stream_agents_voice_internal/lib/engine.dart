/// What a call engine, a package that carries a voice call's audio, is written against:
/// [VoiceCallJoining] is what its call implements, and [VoiceCallBuilder] is where it registers
/// what makes one. The rest is there for an engine and its tests to use.
library;

export 'src/rtc/call/call_coordinator.dart';
export 'src/rtc/call/call_host.dart';
export 'src/rtc/call/call_service.dart';
export 'src/rtc/call/retry.dart';
export 'src/rtc/call/voice_call_joining.dart';
export 'src/rtc/call/voice_calls.dart' show BackendCallHost;
