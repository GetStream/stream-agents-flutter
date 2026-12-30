import 'package:stream_agents_voice_internal/engine.dart';

import 'make_sfu_call.dart';

/// Registers WebRTC as what voice calls are made over, unless a call engine is registered
/// already. Flutter calls it when an app with this package starts.
// ignore: avoid_classes_with_only_static_members, the shape Flutter's plugin registration calls.
abstract final class StreamAgentsVoiceWebRtc {
  /// Registers WebRTC calls. In a browser Flutter passes its registrar, which is not needed.
  static void registerWith([Object? registrar]) => VoiceCallBuilder.registerIfNeeded(makeSfuCall);
}
