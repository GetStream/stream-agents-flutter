import 'package:stream_agents_voice_internal/engine.dart';

import 'make_piccolo_voice_call.dart';

/// Registers PiccoloRTC as what voice calls are made over, in place of a call engine registered
/// already. Flutter calls it when an Android or iOS app with this package starts.
// ignore: avoid_classes_with_only_static_members, the shape Flutter's plugin registration calls.
abstract final class StreamAgentsPiccoloRtc {
  /// Registers PiccoloRTC calls.
  static void registerWith() => VoiceCallBuilder.make = makePiccoloVoiceCall;
}
