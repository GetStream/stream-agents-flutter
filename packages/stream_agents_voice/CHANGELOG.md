## Upcoming

💥 Breaking

- `VoiceTheme.of` derives its defaults from the Stream design tokens of the ambient `StreamTheme`, rather than from `AITheme`'s colors, which are gone: an app's own `accentPrimary` tints the voice orb. See `stream_agents_ui`'s changelog to migrate.

✅ Added

- `VoiceController.toolCalls` and `VoiceToolCalls`: tool-call progress on a call.

🔄 Changed

- `VoiceController.leave()` doesn't stop voice when the agent already left the call.

🐞 Fixed

- The voice palette follows the `StreamTheme`'s brightness rather than the Material theme's.

## 0.9.0

Released with the repository's `v0.9.0`. Initial release of `stream_agents_voice`, extracting
real-time voice and camera vision from `stream_agents_ui` into a dedicated package so text-only
Flutter apps carry zero WebRTC / Stream Video dependencies.

✅ Added

- Re-exports `package:stream_agents_ui/stream_agents_ui.dart` (and `stream_agents_core`) for a
  single dependency and import in voice or chat + voice apps.
- `AgentSessionVoice` extension adding `session.voice` on `AgentSessionController` for lazy,
  lifecycle-bound chat-to-voice handoff over a single session socket.
- `VoiceController` (`.standalone`, `.preview`), `VoiceSession` (`start`, `attach`, `of`, with
  `call`, `isMuted`, `isCameraEnabled`, `failure`, and `agentState` `LiveValue`s), `VideoClients`
  (`agents.useVideo`), `CameraFacing`, `VoicePresence`, `VoiceCaption`, `VoiceCaptionTracker`,
  `VoiceSpeaker`, `VoiceSpeakerTracker`, and `describeAgentWork`.
- Self-contained voice UI widgets, theming, and GLSL visualizers: `VoiceTheme`, `VoiceView`,
  `VoiceIndicator`, `VoiceControls`, `VoiceBuilder`, `VoiceSnapshot`, `VoiceGlow`, `VoiceWave`,
  `VoiceCameraPreview`, `VoiceCaptions`, and `VoiceToolApprovalCard`.
