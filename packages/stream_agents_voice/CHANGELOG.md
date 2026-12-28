## Upcoming

💥 Breaking

- The voice widgets take their colors from Stream's design tokens, the ambient `StreamTheme`, rather than from `AITheme`'s colors, which are gone. The orb no longer takes a second color from a brand's `ColorScheme.secondary`. See `stream_agents_ui`'s changelog to migrate.
- `VoiceTheme` holds the voice components' themes, and `VoiceTheme.of` returns the registered theme, or an empty one, rather than one with every field filled in:
  - `visualizationTheme`, a `VoiceVisualizationThemeData`: `agentColors` is `colors` and `userColors` is `listeningColors`, which the orb takes while the agent listens rather than while the person speaks.
  - `captionsTheme`, a `VoiceCaptionsThemeData`: `captionBackgroundColor` is `backgroundColor`, `captionTextStyle` is `textStyle` and `captionSpeakerStyle` is `speakerStyle`.
  - `controlsTheme`, a `VoiceControlsThemeData`: `controlBackgroundColor` is `backgroundColor`, `controlForegroundColor` is `foregroundColor`, `activeControlBackgroundColor` is `activeBackgroundColor`, `activeControlForegroundColor` is `activeForegroundColor`, `endCallBackgroundColor` and `endCallForegroundColor` keep their names, and `controlSpacing` is `spacing`.
  - `contentPadding` is `VoiceView.padding`.
  - `VoiceTheme.maybeOf`, `defaultAgentColors`, `defaultDarkAgentColors`, `defaultUserColors` and `defaultDarkUserColors` are removed. `VoiceGlow` and `VoiceWave` take the `VoiceVisualizationTheme`'s `colors` when given none, and `VoiceVisualizationTheme.paletteOf` gives the palette for the agent listening (`listening: true`) to an app that draws its own.
  - `VoiceTheme.copyWith` and `VoiceTheme.lerp` are generated and return `ThemeExtension<VoiceTheme>`.
- `AIToolCallPart`, which `VoiceController.toolCalls`, `VoiceBuilder.toolCalls` and
  `VoiceView.toolCallsBuilder` give, has no `displayName`, and keeps what a running call is doing
  in `progress` rather than in `displayTitle` and `summary`. See `stream_agents_ui`'s changelog to
  migrate.
- `VoiceToolApprovalCard` names a tool without a title through `AITranslations.toolName`, in the
  app's language and in sentence case (`Web search`), as the chat's approval card does, rather
  than as `web search`.
- `VoiceIndicator.isUserSpeaking` is removed: the indicator takes `listeningColors` while its `state` is `VoiceAgentState.listening`.
- `VoicePresence.statusLabel`, `VoiceSnapshot.statusLabel` and `describeAgentWork` are removed:
  `voiceStatusLabel(presence, VoiceTranslations.of(context), isJoined: ...)` says the status in
  the app's language.
- `VoiceControls.startLabel`, `VoiceCaptions.userLabel` and `VoiceCaptions.agentLabel` are nullable
  and default to the translations.
- `VoiceCaptions.textStyle` and `speakerStyle` are laid over the theme's and the default style, rather than replacing them: one that sets only a size keeps the color.
- `VoiceView.uiBuilder` is removed: `VoiceView(ui:)` draws the latest turn's UI with an
  `AIUIHost`, or draw it yourself from `VoiceController.liveUITurn` with an `AIUIView`.
- A turn whose `TurnUI` names no `format` shows no UI, rather than OpenUI.
- `stream_agents_ui`, which this package re-exports, no longer depends on `stream_chat`:
  `agents.useChat(client)` and `AIMessage.message` are removed, `SessionChat` and
  `LiveReasoning` are no longer exported, and `LiveUI.overlay(...)` takes a `List<LiveUIMessage>`.
  See `stream_agents_ui`'s changelog to migrate.
- `VoiceView` shows a header: who the call is with, and how long it has lasted. `topBarBuilder`
  replaces it.
- `VoiceView` shows "Talk" before a call and "Retry" after one that failed, in place of mute and
  hang up. A `controlsBuilder` of the app's own needs a button that starts the call.
- `VoiceView` shows why a call failed, or that the microphone was refused, as text under the
  visualizer, rather than as a banner with a retry button. The agent's UI, its tool calls and a
  tool's question are there too, above the captions rather than under them.
- Updated the default `showCamera` of `VoiceControls` from `true` to `false`: the camera button is
  opt-in, on `VoiceView` too. The buttons no longer include one that switches lenses, which is on
  `VoiceCameraPreview`, and the camera's is `backgroundInverse` while it is on, not the accent.
- `VoiceControlsThemeData.endCallBackgroundColor` no longer colors the muted microphone, which is
  `textOnInverse` on `backgroundInverse`.
- The hang-up button of `VoiceView` and `VoiceControls` declines a tool's pending question first.
- `VoiceCaption.text` is everything said so far in the turn, rather than the latest sentence.
- `VoiceCaptions` grows to `maxLines` and then scrolls to the newest words, rather than cutting the
  older ones. Updated its default `maxLines` from `2` to `4`, and its default `showSpeaker` from
  `true` to `false`. It fills the width it has, and what the person says is no longer in italics.
- `VoiceCaptions.controller` says what the call is doing while nobody talks, such as
  "Connecting...", "Thinking..." or "You're muted", and keeps the room of up to two lines.
- Updated the default `showStatusLabel` of `VoiceView` from `true` to `false`.
- `VoiceIndicator` is laid out in 200 of the 320 its canvas takes, without the clear space around
  the glow.
- `VoicePresence.activeSkills` is empty while the agent or the person talks, and
  `VoicePresence.speaker` stays the agent, at level 0, in a pause of its voice.

✅ Added

- `VoiceView(title:)`: who the call is with, in the header. Defaults to "Assistant".
- `VoiceView(onOpenChat:)` and `VoiceControls(onOpenChat:)`: a button that opens the chat while the
  call goes on.
- `VoiceView(onHangUp:)` and `VoiceControls(onHangUp:)`: what the hang-up button does in place of
  leaving the call.
- `VoiceView(showCamera:)`: a button that turns the camera on and off.
- `VoiceController.callStartedAt` and `VoiceSnapshot.callStartedAt`: when this device joined the
  call. `VoiceController.preview` takes one.
- Direct `tools:` parameter on `VoiceController.standalone` and `VoiceSession.start`, merged with
  `SessionOptions.tools`.
- `VoiceView(ui:)`: an `AIUIHost` draws the interactive UI of the agent's latest turn on a call.
- `VoiceController.toolCalls` and `VoiceToolCalls`: tool-call progress on a call. A tool's question
  that the agent asks aloud says "Say yes or no" (`AIToolCallPart.isAskedAloud`).
- `VoiceTranslations`, with `VoiceTranslationsDelegate`, `VoiceTranslationsScope` and the English
  `DefaultVoiceTranslations`: every text the voice views draw or read out, for an app to translate.
- `VoicePresence.isOver`: whether the call is over for this device.
- `voiceFailureMessage`: a failure the agent reported says which part failed (speech recognition,
  the model, voice synthesis), or what to do when its code tells (say it differently after a
  `prompt_injection`, wait when rate limited), and `VoiceView` shows it. `VoiceController` logs
  each such report whole with `dart:developer`.
- `VoiceVisualizationTheme`, `VoiceCaptionsTheme` and `VoiceControlsTheme` override the voice components' themes for the widgets below them.

🔄 Changed

- Deprecated `VoiceView.onClose` and `VoiceControls.onClose`, `VoiceCaptionTracker.sentence` and
  `VoiceCaptions.fitTail`, removed in 1.0.0. Use `onHangUp`, `VoiceController.caption` and
  `VoiceCaptions`.
- The visualizer is `accentPrimary` whoever talks, rather than Stream's blue gradients and navy.
  `VoiceVisualizationThemeData.listeningColors` defaults to `colors`.
- Captions are `bodyDefault` on `backgroundSurfaceSubtle`, rather than white on a dark overlay.
- The call's buttons are 64 wide, up from 54. One that does nothing until the call is joined is
  grayed out.
- `VoiceToolApprovalCard` has a layout of its own, with two buttons as wide as each other, says
  "Don't Allow" by default, and writes the agent's reason as a sentence above the message.
- `VoiceController.presence` holds each state for a moment rather than flickering, and stays
  `thinking` from the end of what the person said until the agent's voice is heard, for up to ten
  seconds.
- `VoiceController.leave` and `end` reset `isMuted`, so the next call starts with the microphone
  on.
- The call's buttons take their icons from the `StreamTheme`'s icon set.
- New wording: "Hang up", "Retry", "Microphone permission is required to talk to the agent." The
  visualizer reads an idle agent as "Ready", and nothing once the call is leaving, ended or failed.
- `VoiceController.leave()` doesn't stop voice when the agent already left the call.
- Moving a chat onto its call starts voice only when the agent is not on the call already.

🐞 Fixed

- `VoiceSession.caption` no longer captions the chat's last turn, written before the call.
- The voice palette follows the `StreamTheme`'s brightness rather than the Material theme's.

🐞 Fixed

- A call the router refuses with a 429, such as `concurrency_limited`, asks to wait rather than
  showing the router's own text.
- `VoiceController.failure` keeps the `type` and `docUrl` of a failure the agent reports.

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
