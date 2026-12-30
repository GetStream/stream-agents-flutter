import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_voice_internal/engine.dart';
import 'package:stream_webrtc_interface/stream_webrtc_interface.dart';

import 'engine.dart';
import 'sfu_call.dart';

/// A call of `type:id` over WebRTC that is not joined yet. Throws a [ConfigurationException] in an
/// app without a WebRTC plugin.
VoiceCallJoining makeSfuCall({required String type, required String id, required CallHost host}) =>
    SfuCall(callType: type, callId: id, host: host, engine: _engine());

WebRtcEngine _engine() {
  if (!WebRtcEngine.isRegistered) {
    if (createDefaultWebRtcEngine() case final engine?) {
      WebRtcEngine.instance = engine;
    } else {
      throw ConfigurationException(switch (defaultTargetPlatform) {
        TargetPlatform.android || TargetPlatform.iOS =>
          'voice needs a WebRTC plugin in the app: add stream_webrtc_flutter_audio_only to its '
              'pubspec.yaml, or use the one Stream Video 2 brings',
        _ => 'voice needs Stream Video 2 in a desktop app, for the WebRTC plugin it brings',
      });
    }
  }
  return WebRtcEngine.instance;
}
