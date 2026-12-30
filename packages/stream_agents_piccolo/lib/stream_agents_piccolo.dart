/// Voice calls with Stream Agents over PiccoloRTC, with a camera the agent can look through.
///
/// Re-exports `package:stream_agents_ui/stream_agents_ui.dart` and adds [VoiceSession],
/// [VoiceController], `session.voice` ([AgentSessionVoice]), GLSL voice visualizers
/// ([VoiceGlow], [VoiceWave]), [VoiceTheme], and drop-in voice UI widgets
/// ([VoiceView], [VoiceIndicator], [VoiceControls], [VoiceCameraPreview], [VoiceCaptions],
/// [VoiceToolApprovalCard], and [VoiceBuilder]). It is the API of `stream_agents_voice`, so an
/// app's code is the same with either package.
///
/// Over PiccoloRTC, joining a call asks the person for the microphone also when it is joined
/// muted, and a microphone they do not allow is a [TransportException] in
/// [VoiceSession.failure]. A call that loses its connection keeps joining again, however long the
/// device is offline, until the call is over or the agent has left.
///
/// ## Where calls work
///
/// In Android and iOS apps. In a browser or a desktop app, joining a call sets
/// [VoiceSession.failure] to a [ConfigurationException]: `stream_agents_voice` has calls there.
///
/// An app with both packages joins over PiccoloRTC on Android and iOS and over WebRTC everywhere
/// else. `streamAgentsPiccoloRegister` in `register.dart` picks PiccoloRTC for the calls made
/// after it, and `streamAgentsVoiceRegister` of `stream_agents_voice` picks WebRTC.
///
/// ## What the app declares
///
/// - Android: `minSdk` 24, `CAMERA` for the camera, and `POST_NOTIFICATIONS` for the notification
///   of a call in the background.
/// - iOS: iOS 15, Swift Package Manager, `NSMicrophoneUsageDescription`,
///   `NSCameraUsageDescription` for the camera, and `audio` in `UIBackgroundModes` for a call to
///   go on while the app is in the background. A simulator needs an Apple silicon Mac.
library;

export 'package:stream_agents_voice_internal/stream_agents_voice_internal.dart';
