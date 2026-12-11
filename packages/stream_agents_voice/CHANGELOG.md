## Upcoming

💥 Breaking

- The voice widgets take their colors from Stream's design tokens, the ambient `StreamTheme`, rather than from `AITheme`'s colors, which are gone. See `stream_agents_ui`'s changelog to migrate.
- `VoiceTheme` holds the voice components' themes, and `VoiceTheme.of` returns the registered theme, or an empty one, rather than one with every field filled in:
  - `visualizationTheme`, a `VoiceVisualizationThemeData`: `agentColors` is `colors` and `userColors` is `listeningColors`.
  - `captionsTheme`, a `VoiceCaptionsThemeData`: `captionBackgroundColor` is `backgroundColor`, `captionTextStyle` is `textStyle` and `captionSpeakerStyle` is `speakerStyle`.
  - `controlsTheme`, a `VoiceControlsThemeData`: `controlBackgroundColor` is `backgroundColor`, `controlForegroundColor` is `foregroundColor`, `activeControlBackgroundColor` is `activeBackgroundColor`, `activeControlForegroundColor` is `activeForegroundColor`, `endCallBackgroundColor` and `endCallForegroundColor` keep their names, and `controlSpacing` is `spacing`.
  - `contentPadding` is `VoiceView.padding`.
  - `VoiceTheme.maybeOf`, `defaultAgentColors`, `defaultDarkAgentColors`, `defaultUserColors` and `defaultDarkUserColors` are removed. `VoiceGlow` and `VoiceWave` take the `VoiceVisualizationTheme`'s `colors` when given none, and `VoiceVisualizationTheme.paletteOf` gives the palette for a person speaking (`listening: true`) to an app that draws its own.
  - `VoiceTheme.copyWith` and `VoiceTheme.lerp` are generated and return `ThemeExtension<VoiceTheme>`.

✅ Added

- `VoiceVisualizationTheme`, `VoiceCaptionsTheme` and `VoiceControlsTheme` override the voice components' themes for the widgets below them.
- `VoiceController.toolCalls` and `VoiceToolCalls`: tool-call progress on a call.

🔄 Changed

- The voice palette follows the Agent SDK design: `accentPrimary` while the agent idles, listens, thinks or speaks, and `accentError` with `accentWarning` while the person speaks, rather than Stream's blue gradients and navy.
- Captions sit on `backgroundOverlayDarkStrong`, with `captionDefault` text.
- The call's buttons take their icons from the `StreamTheme`'s icon set.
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
