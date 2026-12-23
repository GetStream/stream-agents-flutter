import 'package:stream_dart_webrtc/stream_dart_webrtc.dart';

/// The browser's own WebRTC, which needs no plugin.
WebRtcEngine? createDefaultWebRtcEngine() => BrowserWebRtcEngine();
