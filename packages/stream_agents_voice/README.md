# Official Flutter Voice SDK for Stream Agents

> Add real-time AI voice calls and camera vision to your Flutter app — powered by Stream Video
> WebRTC, unified `VoiceController` state, seamless chat-to-voice handoff (`session.voice`), and
> drop-in voice UI widgets.

[![Pub](https://img.shields.io/pub/v/stream_agents_voice.svg)](https://pub.dev/packages/stream_agents_voice)

`stream_agents_voice` re-exports everything from [`stream_agents_ui`](https://pub.dev/packages/stream_agents_ui)
(and [`stream_agents_core`](https://pub.dev/packages/stream_agents_core)), so voice and chat+voice
apps only need a single dependency and a single import. For text-only Flutter apps with zero WebRTC
native binaries, depend on `stream_agents_ui` directly.

---

## Quickstart

Add `stream_agents_voice` to your `pubspec.yaml`:

```yaml
dependencies:
  stream_agents_voice: ^0.9.0
```

Initialize the Flutter platform hooks, configure `StreamAgents`, create an `AgentSessionController`,
and drop `AgentSessionView` + `VoiceView` straight into a plain `MaterialApp`:

```dart
import 'package:flutter/material.dart';
import 'package:stream_agents_voice/stream_agents_voice.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  StreamAgentsFlutter.ensureInitialized();

  final agents = StreamAgents(
    apiKey: 'your_api_key',
    user: const StreamUser(id: 'jlahey', name: 'Jim Lahey'),
    token: () => yourBackend.agentToken(),
  );
  final session = AgentSessionController.create(
    createSession: () => agents.agent('support').sessions.create(),
  );

  runApp(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Support')),
          body: AgentSessionView(
            controller: session,
            suggestions: const ['Where is order A-1042?', 'I need a refund'],
            composerTrailingBuilder: (context, _) => IconButton.filled(
              tooltip: 'Talk',
              icon: const Icon(Icons.graphic_eq_rounded),
              onPressed: () {
                session.voice.start();
                Navigator.of(context)
                    .push<void>(
                      MaterialPageRoute(
                        builder: (route) => Scaffold(
                          appBar: AppBar(), // the way back when a call fails to start
                          body: VoiceView(
                            voice: session.voice,
                            visual: VoiceVisual.glow,
                            onHangUp: () => Navigator.pop(route),
                          ),
                        ),
                      ),
                    )
                    .whenComplete(session.voice.hangUp);
              },
            ),
          ),
        ),
      ),
    ),
  );
}
```

### Platform setup

Declare microphone and camera permissions for voice calls and optional camera vision:

- **Android** (`AndroidManifest.xml`): `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS`, `CAMERA`,
  `BLUETOOTH_CONNECT`, `INTERNET`, and `ACCESS_NETWORK_STATE`, and for the chat's dictation a
  `<queries>` entry for `android.speech.RecognitionService`.
- **iOS** (`Info.plist`): `NSMicrophoneUsageDescription` and `NSCameraUsageDescription`, and for the
  chat's dictation and photos `NSSpeechRecognitionUsageDescription` and
  `NSPhotoLibraryUsageDescription`.

See [Stream Video's Flutter setup](https://getstream.io/video/docs/flutter/) for full native
configuration.

---

## Voice State & UI Components

### Chat-to-Voice Handoff & Standalone Voice (`VoiceController`)

Access `session.voice` (from `AgentSessionVoice`) on any `AgentSessionController` for zero-boilerplate
chat-to-voice handoff on the same socket and transcript, or create a standalone voice controller
with `VoiceController.create`:

```dart
final voice = VoiceController.create(() => VoiceSession.start(agents, agent: 'support'));

// Single-step start + Stream Video call join (errors publish to voice.failure):
await voice.start(camera: true, facing: CameraFacing.back);

// Device controls:
await voice.toggleMute();
await voice.toggleCamera();
await voice.switchCamera();
await voice.setSpeakerEnabled(true);

// Tool call approvals during a voice call:
if (voice.pendingApproval.value case final request?) {
  await voice.decideTool(request.id, allowed: true); // or allowed: false to decline
}

// Leave the call (keeps an attached chat session alive) or end the session outright:
await voice.hangUp();
await voice.end();
```

### Drop-in & Headless Voice Widgets

- **`VoiceView`**: Full voice call screen with GLSL orb (`VoiceVisual.glow` / `VoiceGlow`)
  or waveform (`VoiceVisual.wave` / `VoiceWave`) visualizer, live captions, camera preview,
  live generative UI (`ui`, an `AIUIHost` of the call's own), tool calls & approvals, permission &
  error texts, and slot overrides (`topBarBuilder`, `visualizerBuilder`, `captionBuilder`,
  `controlsBuilder`, `cameraPreviewBuilder`, `toolCallsBuilder`, `approvalBuilder`,
  `waitingCaptionBuilder`, `errorBuilder`). Pass `showCamera: true` for a camera button.
- **`VoiceCallBar`**: Keeps the call at hand while the person is in the chat. Open the chat from
  `VoiceView.onOpenChat` without hanging up, and show the bar in `AgentSessionView.topBarBuilder`.
- **`VoiceBuilder` / `VoiceSnapshot`**: Headless builder exposing immutable voice snapshots
  for bespoke voice UIs.
- **Building blocks**: `VoiceGlow`, `VoiceWave`, `VoiceIndicator`, `VoiceControls`,
  `VoiceCameraPreview`, `VoiceCaptions`, `VoiceToolCalls`, and `VoiceToolApprovalCard`.
- **Zero-network previews & tests**: instantiate `VoiceController.preview(...)` (or access
  `previewSession.voice` on `AgentSessionController.preview(...)`).
- **Theming**: the widgets take their colors from the Stream design tokens of the ambient
  `StreamTheme` (re-exported from `stream_agents_ui`), so an app's own `accentPrimary` tints the voice
  screens. Add a `VoiceTheme` to `ThemeData.extensions` to adjust a component, such as its
  `visualizationTheme` for a palette of its own.

### Lower-Level RTC Primitives

For direct Stream Video integration without `VoiceController`, `stream_agents_voice` exports:
`VoiceSession` (`start`, `attach`, `of`), `agents.useVideo(client)`, `CameraFacing`,
`VoicePresence`, `voiceStatusLabel`, `VoiceCaption`, `VoiceCaptionTracker`, `VoiceSpeaker`, and
`VoiceSpeakerTracker`.

---

## License

Apache License 2.0. See [LICENSE](LICENSE).
