import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_voice_internal/engine.dart';

import 'piccolo_voice_call.dart';

/// A call of `type:id` over PiccoloRTC that is not joined yet. Throws a [ConfigurationException]
/// in a browser or a desktop app, where PiccoloRTC has no calls.
VoiceCallJoining makePiccoloVoiceCall({
  required String type,
  required String id,
  required CallHost host,
}) {
  final isPhoneApp =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  if (!isPhoneApp) {
    throw const ConfigurationException(
      'voice over PiccoloRTC is for Android and iOS apps: here, use stream_agents_voice for calls '
      'over WebRTC',
    );
  }
  return PiccoloVoiceCall(callType: type, callId: id, host: host);
}
