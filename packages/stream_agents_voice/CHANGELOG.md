## Upcoming

💥 Breaking

- `LiveValue`, which held `VoiceSession`'s state, is replaced by `StateEmitter`. See
  `stream_agents_core`'s changelog. Stream Video has its own `StateEmitter`: in a file that imports
  both and uses the name, add `hide StateEmitter` to the Stream Video import.
- The voice widgets take their colors from Stream's design tokens, the ambient `StreamTheme`, rather than from `AITheme`'s colors, which are gone. The orb no longer takes a second color from a brand's `ColorScheme.secondary`. See `stream_agents_ui`'s changelog to migrate.
- `VoiceTheme` holds the voice components' themes, and `VoiceTheme.of` returns the registered theme, or an empty one, rather than one with every field filled in:
  - `visualizationTheme`, a `VoiceVisualizationThemeData`: `agentColors` is `colors` and `userColors` is `listeningColors`, which the orb takes while the agent listens rather than while the person speaks.
  - `captionsTheme`, a `VoiceCaptionsThemeData`: `captionBackgroundColor` is `backgroundColor`, `captionTextStyle` is `textStyle` and `captionSpeakerStyle` is `speakerStyle`.
  - `controlsTheme`, a `VoiceControlsThemeData`: `controlBackgroundColor` is `backgroundColor`, `controlForegroundColor` is `foregroundColor`, `activeControlBackgroundColor` is `activeBackgroundColor`, `activeControlForegroundColor` is `activeForegroundColor`, `endCallBackgroundColor` and `endCallForegroundColor` keep their names, and `controlSpacing` is `spacing`.
  - `contentPadding` is `VoiceView.padding`.
  - `VoiceTheme.maybeOf`, `defaultAgentColors`, `defaultDarkAgentColors`, `defaultUserColors` and `defaultDarkUserColors` are removed. `VoiceGlow` and `VoiceWave` take the `VoiceVisualizationTheme`'s `colors` when given none, and `VoiceVisualizationTheme.paletteOf` gives the palette for the agent listening (`listening: true`) to an app that draws its own.
  - `VoiceTheme.copyWith` and `VoiceTheme.lerp` are generated and return `ThemeExtension<VoiceTheme>`.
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
- `VoiceView` shows a header by default: who the call is with, and how long it has lasted. Replace
  it with `topBarBuilder`.
- `VoiceView` shows a "Talk" button before a call, and "Retry" after one that failed. A custom
  `controlsBuilder` needs its own button to start the call. A close button shows beside either only
  when `onClose` is given: without it, give the screen its own.
- `VoiceView` shows errors as text under the visualizer, rather than as a banner with a retry button.
- `VoiceView` shows the agent's UI and the approval card above the captions, rather than below
  them.
- The camera button is off by default. Updated the default `VoiceControls.showCamera` from `true` to
  `false`; on `VoiceView`, pass `showCamera: true`.
- `VoiceControls` no longer has a button that switches cameras. `VoiceCameraPreview` has one.
- Updated the default color of the camera button while it is on from the accent to
  `backgroundInverse`.
- The muted microphone button is always `textOnInverse` on `backgroundInverse`, and no longer takes
  `VoiceControlsThemeData.endCallBackgroundColor`.
- The hang-up button of `VoiceView` and `VoiceControls` declines a pending tool approval first.
- Updated `VoiceCaption.text` from the latest sentence to everything said so far in the turn.
- `VoiceCaptions` scrolls to the newest words once they pass `maxLines`, rather than cutting the
  older ones.
- Updated the `VoiceCaptions` defaults: `maxLines` from `2` to `4`, and `showSpeaker` from `true` to
  `false`.
- `VoiceCaptions` fills the available width, and no longer shows the person's words in italics.
- `VoiceCaptions` no longer has a screen reader announce the agent's words, which are heard.
- `VoiceCaptions.controller` says what the call is doing while nobody talks, such as "Thinking..."
  or "You're muted".
- Updated the default `VoiceView.showStatusLabel` from `true` to `false`.
- Updated the space `VoiceIndicator` takes up from 320 to 200 at its default `size`. The glow is as
  large as before.
- `VoicePresence.activeSkills` is empty while the agent or the person talks.
- `VoicePresence.speaker` stays the agent, at level 0, during a pause in its speech.
- The unnamed `AgentSessionController` constructor and `AIToolCallPart.displayName`, which this
  package re-exports, are removed. See `stream_agents_ui`'s changelog to migrate.
- `AgentTool`, `ToolApproval`, `StreamAgents.chat`, `StreamAgents.voice` and `Sessions.create`,
  which this package re-exports, take other parameters. See `stream_agents_core`'s changelog to
  migrate.

✅ Added

- `VoiceCameraPreview.fromSession`: the camera preview for an app that has a `VoiceSession` and no
  `VoiceController`.
- Calls keep the microphone on in the background on Android, with a foreground service and a
  notification. Google Play asks apps to declare it in the Play Console. To opt out, remove
  `FOREGROUND_SERVICE_MICROPHONE` with `tools:node="remove"`.
- The notification's texts and icon can be overridden in the app's resources:
  `stream_ai_voice_call_title`, `stream_ai_voice_call_text`, `stream_ai_voice_call_channel` and
  `stream_agents_ic_call`.
- Logs, off by default. See `stream_agents_core`'s changelog.
- `VoiceCallBar`: the call over the chat, with how long it has lasted, mute and hang up, for
  `AgentSessionView.topBarBuilder`. A tap on it goes back to the call's screen.
- A call of a chat's `voice` leaves a line in its conversation once it is over. See
  `stream_agents_ui`'s changelog.
- `VoiceView.title`: who the call is with, shown in the header. Defaults to "Assistant".
- `VoiceView.onOpenChat` and `VoiceControls.onOpenChat`: show a button that opens the chat during a
  call.
- `VoiceController.hasWaitingInChat` and `VoiceSnapshot.hasWaitingInChat`: whether the agent put
  something in the chat that waits for the person, such as interactive UI or a tool call to approve
  there. `VoiceController.chatOpened` says that the person has seen it. `VoiceController.preview`
  takes a `hasWaitingInChat`.
- While something waits in the chat, the chat button of `VoiceControls` and `VoiceView` has a dot,
  and a `VoiceView` with no `ui` says "I've put something in the chat", unless the text is large for
  the screen. A tap on either opens the chat. Replace the line, a `VoiceWaitingCaption`, with
  `VoiceView.waitingCaptionBuilder`, or wrap it there with `VoiceWaitingCaption.fromProps`.
- `VoiceView.onHangUp` and `VoiceControls.onHangUp`: replace what the hang-up button does. By
  default it leaves the call.
- `VoiceView.showCamera`: shows a button that turns the camera on and off.
- `VoiceController.callStartedAt` and `VoiceSnapshot.callStartedAt`: when this device joined the
  call. `VoiceController.preview` takes one.
- Direct `tools:` parameter on `VoiceController.standalone` and `VoiceSession.start`, merged with
  `SessionOptions.tools`.
- `VoiceView(ui:)`: an `AIUIHost` draws the interactive UI of the agent's latest turn on a call.
- `VoiceController.toolCalls`, `VoiceSnapshot.toolCalls`, `VoiceView.toolCallsBuilder` and
  `VoiceToolCalls`: tool-call progress on a call. A question the agent asks aloud shows "Say yes or
  no".
- `VoiceTranslations`, with `VoiceTranslationsDelegate`, `VoiceTranslationsScope` and the English
  `DefaultVoiceTranslations`: every text the voice views draw or read out, for an app to translate.
- `VoicePresence.isOver`: whether the call is over for this device.
- `voiceFailureMessage`: a failure the agent reported says which part failed (speech recognition,
  the model, voice synthesis), or what to do when its code tells (say it differently after a
  `prompt_injection`, wait when rate limited), and `VoiceView` shows it. `VoiceController` logs
  each such report whole with `dart:developer`.
- `VoiceVisualizationTheme`, `VoiceCaptionsTheme` and `VoiceControlsTheme` override the voice components' themes for the widgets below them.
- `VoiceController.create`: a voice controller whose `start` joins the call of the `VoiceSession`
  a function makes, such as with `VoiceSession.start` or `VoiceSession.attach`. `hangUp` leaves
  that voice session and `end` ends it, so one made with `VoiceSession.attach` is let go of and
  runs on.
- `VoiceController.hangUp`, `decideTool` and `close`. `close` hangs up and completes once the call
  is left; on a preview it does nothing.
- `VoiceSession.resume`: the same as `VoiceSession.attach`.

🔄 Changed

- The agent sees what the camera showed when the question was asked, not pictures taken afterwards.
- The camera turns off when the app goes to the background.
- `VoiceView` shows a camera failure as a text of its own under the visualizer, and gives it to
  `errorBuilder` with a `retry` that turns the camera on.
- `isCameraEnabled` is true only once the camera is on. `join(camera: true)` does not wait for it.
- Calls are left when they end or cannot be reconnected, and on `VoiceSession.dispose()` and
  `StreamAgents.disconnect()`. On Android also when the app is swiped away.
- A call left because another one was joined says so in `failure`.
- A call that cannot be reconnected leaves its `AgentSession` open. Call `VoiceSession.leave()` or
  `end()` to let go of it. `VoiceController` does it on the next `start()`, `hangUp()` or `dispose()`.
- Joining a call fails when the microphone is not allowed, unless it is joined muted.
- The name and image of `StreamUser` are no longer sent to the call.
- Deprecated `VoiceView.onClose` and `VoiceControls.onClose`. Use `onHangUp`.
- Deprecated `VoiceController.standalone`. Use
  `VoiceController.create(() => VoiceSession.start(agents, ...))`.
- Deprecated `VoiceController.leave`. Use `hangUp`.
- Deprecated `VoiceController.approve` and `decline`. Use `decideTool(request.id, allowed: ...)`.
- Deprecated `VoiceControls.snapshot`. The buttons follow `voice` without it.
- Deprecated `VoiceCaptionTracker.sentence` and `VoiceCaptions.fitTail`. Use
  `VoiceController.caption` and `VoiceCaptions`.
- Updated the default color of the visualizer from Stream's blue gradients to `accentPrimary`,
  whoever is talking.
- Updated the captions from white text on a dark overlay to `bodyDefault` on
  `backgroundSurfaceSubtle`.
- Updated the width of the call's buttons from 54 to 64.
- The camera and chat buttons are disabled until the call is joined.
- `VoiceToolApprovalCard` has its own layout, with two buttons of the same width.
- `VoiceToolApprovalCard` titles a tool call without a title with the tool's name (`Web search`,
  from `AITranslations.toolName`), rather than with "Allow web search?".
- Updated the default decline label of `VoiceToolApprovalCard` from "Decline" to "Don't Allow".
- `VoiceController.presence` holds each state for a moment, rather than flickering between them.
- `VoiceController.presence` stays `thinking` from the end of what the person said until the
  agent's voice is heard. A reply that is written and not heard counts as thinking for ten seconds.
- `VoiceController.leave` and `end` turn the microphone back on for the next call.
- Updated `VoiceController.start` after a call that failed from joining the same voice session
  again to leaving it and joining a new one. A voice session of its own starts a new session; a
  chat's `voice` keeps the chat's session, and does not start voice again while the agent is still on
  the call.
- A call that fails turns the microphone back on. A mute set after that holds for the next start.
- Updated hanging up a chat's `voice` from stopping voice while the call is left to stopping it
  once the call is left. A hang-up that overtakes a `start` while the chat's session opens stops
  voice too, when the agent is on the call.
- Updated `VoiceController.end` on a chat's `voice`, called while `start` still opens the chat's
  session, or while it puts the agent on the call and that fails, from closing the chat's session
  to leaving it open, with the agent taken off the call.
- The call's buttons take their icons from the `StreamTheme`'s icon set.
- New wording: "Hang up", "Retry", "Microphone permission is required to talk to the agent." Screen
  readers read an idle visualizer as "Ready" rather than "Idle".
- `VoiceController.leave()` doesn't stop voice when the agent already left the call.
- Moving a chat onto its call starts voice only when the agent is not on the call already.

🐞 Fixed

- `VoiceSession.caption` no longer captions the chat's last turn, written before the call.
- Hanging up or ending while `VoiceController.start` waits for an earlier hang-up starts no call.
- `VoiceController.start` after a hang-up that overtook an earlier start starts a call, rather than
  doing nothing until that start is over.
- A call the router refuses with a 429, such as `concurrency_limited`, asks to wait rather than
  showing the router's own text.
- `VoiceController.failure` keeps the `type` and `docUrl` of a failure the agent reports.
- Screen readers find each of the call's buttons once, rather than twice.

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
