## Upcoming

💥 Breaking

- `VoiceTheme.of` derives its defaults from the Stream design tokens of the ambient `StreamTheme`, rather than from `AITheme`'s colors, which are gone: an `accentPrimary` that differs from the default one tints the voice orb, which no longer takes a second color from a brand's `ColorScheme.secondary`. See `stream_agents_ui`'s changelog to migrate.
- `VoicePresence.statusLabel`, `VoiceSnapshot.statusLabel` and `describeAgentWork` are removed:
  `voiceStatusLabel(presence, VoiceTranslations.of(context), isJoined: ...)` says the status in
  the app's language.
- `VoiceControls.startLabel`, `VoiceCaptions.userLabel` and `VoiceCaptions.agentLabel` are nullable
  and default to the translations.

✅ Added

- Direct `tools:` parameter on `VoiceController.standalone` and `VoiceSession.start`, merged with
  `SessionOptions.tools`.
- `VoiceController.toolCalls` and `VoiceToolCalls`: tool-call progress on a call.
- `VoiceTranslations`, with `VoiceTranslationsDelegate`, `VoiceTranslationsScope` and the English
  `DefaultVoiceTranslations`: every text the voice views draw or read out, for an app to translate.
- `VoicePresence.isOver`: whether the call is over for this device.
- `voiceFailureMessage`: a failure the agent reported says which part failed (speech recognition,
  the model, voice synthesis), or what to do when its code tells (say it differently after a
  `prompt_injection`, wait when rate limited), and `VoiceView` shows it. `VoiceController` logs
  each such report whole with `dart:developer`.

🔄 Changed

- New wording: "Hang up", "Retry", "Microphone permission is required to talk to the agent." The
  visualizer reads an idle agent as "Ready", and nothing once the call is leaving, ended or failed.
- `VoiceController.leave()` doesn't stop voice when the agent already left the call.
- Moving a chat onto its call starts voice only when the agent is not on the call already.

🐞 Fixed

- `VoiceSession.caption` no longer captions the chat's last turn, written before the call.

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
