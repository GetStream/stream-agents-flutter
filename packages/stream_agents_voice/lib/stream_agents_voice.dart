/// Voice calls with Stream Agents, with a camera the agent can look through.
///
/// Re-exports `package:stream_agents_ui/stream_agents_ui.dart` and adds [VoiceSession],
/// [VoiceController], `session.voice` ([AgentSessionVoice]), GLSL voice visualizers
/// ([VoiceGlow], [VoiceWave]), [VoiceTheme], and drop-in voice UI widgets
/// ([VoiceView], [VoiceIndicator], [VoiceControls], [VoiceCameraPreview], [VoiceCaptions],
/// [VoiceToolApprovalCard], and [VoiceBuilder]).
///
/// ## The WebRTC plugin
///
/// A call needs a WebRTC plugin, which the app adds rather than this package:
///
/// - An app without Stream Video adds `stream_webrtc_flutter_audio_only`.
/// - An app with Stream Video 2 adds none: calls use the plugin Stream Video brings.
/// - A desktop app needs Stream Video 2: the audio-only plugin is for Android and iOS.
/// - A browser needs none.
///
/// An app can have only one, since both hold the same native code: with two it does not build. If
/// this package brought one, no app could have it and Stream Video. A Stream Video older than 2
/// cannot be in the same app. Without a plugin an Android app does not build, and on iOS joining a
/// call sets [VoiceSession.failure] to a [ConfigurationException].
library;

export 'package:stream_agents_ui/stream_agents_ui.dart';
export 'src/rtc/rtc.dart';
export 'src/state/state.dart';
export 'src/ui/ui.dart';
