## Upcoming

💥 Breaking

- `VoicePresence.statusLabel`, `VoiceSnapshot.statusLabel` and `describeAgentWork` are removed:
  `voiceStatusLabel(presence, VoiceTranslations.of(context))` says the status in the app's
  language, and `VoicePresence.isOnCall` tells a call that is on from one that is not.
- `VoiceControls.startLabel`, `VoiceCaptions.userLabel` and `VoiceCaptions.agentLabel` are nullable
  and default to the translations.

✅ Added

- `VoiceController.toolCalls` and `VoiceToolCalls`: tool-call progress on a call.
- `VoiceTranslations`, with `VoiceTranslationsDelegate`, `VoiceTranslationsScope` and the English
  `DefaultVoiceTranslations`: every text the voice views draw or read out, for an app to translate.
- `voiceFailureMessage`: a failure the agent reported says which part failed (speech recognition,
  the model, voice synthesis), as on Kotlin, and `VoiceView` shows it.

🔄 Changed

- The wording follows Swift's: "Hang up", "Retry", "Microphone permission is required to talk to
  the agent." The visualizer reads an idle agent as "Ready".
- `VoiceController.leave()` doesn't stop voice when the agent already left the call.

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
