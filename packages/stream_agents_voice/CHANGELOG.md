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
- Removed the `stream_video_flutter` dependency. Calls use an audio-only client of our own:
  - Apps add `stream_webrtc_flutter_audio_only`, or nothing with Stream Video 2 or in a browser. An
    app can have only one WebRTC plugin, and Stream Video 1 cannot be in the same app.
  - Calls on macOS, Windows and Linux need Stream Video 2 in the app.
  - iOS apps need Swift Package Manager.
  - Android apps declare `INTERNET` and `POST_NOTIFICATIONS` themselves. Stream Video added them.
  - Removed `agents.useVideo`: calls use the user given to `setUser`.
  - Removed `VoiceController.localParticipant` and `VoiceSnapshot.localParticipant`.
    `VoiceCameraPreview` draws the camera.
  - Updated `call` of `VoiceSession`, `VoiceController` and `VoiceSnapshot` from Stream Video's
    `Call` to `VoiceCallSession`, which has the call's ids only.
  - Updated `VoiceCameraPreview.fit` from `VideoFit` to `BoxFit`.
- Updated `VoiceCameraPreview.voice` from `VoiceController` to `VoiceController?`: it is null in a
  preview made with `VoiceCameraPreview.fromSession`.
- The camera is no longer sent on the call: only the agent sees it. It is on Android and iOS only.
- Camera failures are in the new `cameraFailure` of `VoiceSession`, `VoiceController` and
  `VoiceSnapshot`, instead of `failure`.

✅ Added

- `VoiceCameraPreview.fromSession`: the camera preview for an app that has a `VoiceSession` and no
  `VoiceController`.
- Calls keep the microphone on in the background on Android, with a foreground service and a
  notification. Google Play asks apps to declare it in the Play Console. To opt out, remove
  `FOREGROUND_SERVICE_MICROPHONE` with `tools:node="remove"`.
- The notification's texts and icon can be overridden in the app's resources:
  `stream_ai_voice_call_title`, `stream_ai_voice_call_text`, `stream_ai_voice_call_channel` and
  `stream_agents_ic_call`.
- Direct `tools:` parameter on `VoiceController.standalone` and `VoiceSession.start`, merged with
  `SessionOptions.tools`.
- `VoiceView(ui:)`: an `AIUIHost` draws the interactive UI of the agent's latest turn on a call.
- `VoiceController.toolCalls` and `VoiceToolCalls`: tool-call progress on a call.
- `VoiceTranslations`, with `VoiceTranslationsDelegate`, `VoiceTranslationsScope` and the English
  `DefaultVoiceTranslations`: every text the voice views draw or read out, for an app to translate.
- `VoicePresence.isOver`: whether the call is over for this device.
- `voiceFailureMessage`: a failure the agent reported says which part failed (speech recognition,
  the model, voice synthesis), or what to do when its code tells (say it differently after a
  `prompt_injection`, wait when rate limited), and `VoiceView` shows it. `VoiceController` logs
  each such report whole with `dart:developer`.
- `VoiceVisualizationTheme`, `VoiceCaptionsTheme` and `VoiceControlsTheme` override the voice components' themes for the widgets below them.
- `streamAgentsVoiceRegister` in `register.dart`: has the calls made after it go over WebRTC, for
  an app with more than one package that carries voice calls.

🔄 Changed

- The agent sees what the camera showed when the question was asked, not pictures taken afterwards.
- The camera turns off when the app goes to the background.
- `VoiceView` shows a camera failure in a banner of its own, and gives it to `errorBuilder` with a
  `retry` that turns the camera on.
- `isCameraEnabled` is true only once the camera is on. `join(camera: true)` does not wait for it.
- Calls are left when they end or cannot be reconnected, and on `VoiceSession.dispose()` and
  `StreamAgents.disconnect()`. On Android also when the app is swiped away.
- A call left because another one was joined says so in `failure`.
- A call that cannot be reconnected leaves its `AgentSession` open. Call `VoiceSession.leave()` or
  `end()` to let go of it. `VoiceController` does it on the next `start()`, `leave()` or `dispose()`.
- Joining a call fails when the microphone is not allowed, unless it is joined muted.
- The name and image of `StreamUser` are no longer sent to the call.
- The voice palette follows the Agent SDK design: `accentPrimary` while the agent idles, listens, thinks or speaks, and `accentError` with `accentWarning` while the person speaks, rather than Stream's blue gradients and navy.
- Captions sit on `backgroundOverlayDarkStrong`, with `captionDefault` text.
- The call's buttons take their icons from the `StreamTheme`'s icon set.
- New wording: "Hang up", "Retry", "Microphone permission is required to talk to the agent." The
  visualizer reads an idle agent as "Ready", and nothing once the call is leaving, ended or failed.
- `VoiceController.leave()` doesn't stop voice when the agent already left the call.
- Moving a chat onto its call starts voice only when the agent is not on the call already.
- The voice session, controller, views and camera are in the new `stream_agents_voice_internal`,
  which this package exports. An app's imports and code stay as they are.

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
