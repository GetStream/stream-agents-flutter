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
/// cannot be in the same app. Without a plugin, joining a call sets [VoiceSession.failure] to a
/// [ConfigurationException].
///
/// ## With `stream_agents_piccolo`
///
/// An app that also has `stream_agents_piccolo` joins over PiccoloRTC on Android and iOS and over
/// WebRTC everywhere else. `streamAgentsVoiceRegister` in `register.dart` picks WebRTC for the
/// calls made after it, and `streamAgentsPiccoloRegister` of that package picks PiccoloRTC.
///
/// ## What the app declares
///
/// - Android: `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS`, `BLUETOOTH_CONNECT` and `INTERNET`, `CAMERA`
///   for the camera, and `POST_NOTIFICATIONS` for the notification of a call in the background.
/// - iOS: `NSMicrophoneUsageDescription`, `NSCameraUsageDescription` for the camera, and `audio` in
///   `UIBackgroundModes` for a call to go on while the app is in the background. The audio-only
///   plugin needs Swift Package Manager.
library;

export 'package:stream_agents_voice_internal/stream_agents_voice_internal.dart';
