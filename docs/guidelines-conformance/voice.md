# stream_agents_voice

Part of the [conformance report](README.md): how to read it is explained there.

208 findings from reading the code, and 127 places found by script.

## From reading the code

### Pass callbacks and builders a single details object

[Rule](../../style_guides/API_DESIGN.md#pass-callbacks-and-builders-a-single-details-object) · 6

- [ ] `lib/src/ui/voice_builder.dart:155` `VoiceBuilder.builder`: Takes a snapshot and a child as separate arguments after the context. (**breaking**, M)
- [ ] `lib/src/ui/voice_view.dart:80` `VoiceView.onRequestPermission`: The callback takes no arguments, though _handleStart knows whether the camera will be used. The app cannot tell whether to ask for the microphone or for the camera as well, and a new parameter breaks every callback. (**breaking**, M)
- [ ] `lib/src/ui/voice_view.dart:107` `VoiceView.captionBuilder`: Hands over a bare VoiceCaption, not a props object with what the default VoiceCaptions is built from, so nothing can be added to it later. (**breaking**, M)
- [ ] `lib/src/ui/voice_view.dart:126` `VoiceView.toolCallsBuilder`: Hands over a bare List of tool calls rather than a props object that could gain fields. (**breaking**, M)
- [ ] `lib/src/ui/voice_view.dart:129` `VoiceView.approvalBuilder`: Takes the request and the state as two arguments and no way to answer: the app has to reach for the controller to approve or decline. A props object could hold all of it. (**breaking**, M)
- [ ] `lib/src/ui/voice_view.dart:137` `VoiceView.errorBuilder`: Takes the exception and the retry callback as two arguments rather than one props object, so a dismiss action or a message cannot be added. (**breaking**, M)

### Decide whether a set of values is closed before using an enum or `sealed`

[Rule](../../style_guides/API_DESIGN.md#decide-whether-a-set-of-values-is-closed-before-using-an-enum-or-sealed) · 3

- [ ] `lib/src/rtc/connect_options.dart:4` `CameraFacing`: Public enum with only front and back, though an external or USB camera on web, desktop and tablets faces neither way. Adding that value breaks exhaustive switches. (**breaking**, M)
- [ ] `lib/src/rtc/voice_agent_state.dart:27` `VoiceAgentState`: Public enum for a product-defined set that will grow, such as reconnecting, muted or interrupted. VoicePresence.isOver already exists because the enum has no value for a call that is over. A new value breaks every exhaustive switch. (**breaking**, L)
- [ ] `lib/src/ui/voice_view.dart:24` `VoiceVisual`: Public enum of visualizer styles, a design set: a third visualizer breaks every exhaustive switch. The style could be an open class with static const presets. (**breaking**, M)

### Model modes, not flags

[Rule](../../style_guides/API_DESIGN.md#model-modes-not-flags) · 4

- [ ] `lib/src/rtc/voice_captions.dart:15` `VoiceCaption.isUser`: The same user-or-agent flag as VoiceSpeaker.isUser: a caption from a third participant has no value. A speaker type would hold it. (**breaking**, M)
- [ ] `lib/src/rtc/voice_speaker.dart:10` `VoiceSpeaker.isUser`: A bool splits speakers into the local user or the agent, so a third participant on the call, such as a human the agent hands off to, cannot be expressed. VoicePresence.isUserSpeaking follows from it. (**breaking**, M)
- [ ] `lib/src/state/voice_controller.dart:191` `VoiceController.isStarting`: isStarting and isJoined are two bools for one call phase, and leaving, ended and failed are read from other values. VoiceController.preview accepts both as true, which is not a state a call can be in. The controller could publish one phase value. (**breaking**, L)
- [ ] `lib/src/ui/voice_visualization_theme.dart:33` `VoiceVisualizationTheme.paletteOf`: The listening flag picks between two state palettes, so a palette for another agent state needs another flag. The parameter could be the VoiceAgentState itself. (**breaking**, S)

### Group configuration into an options object

[Rule](../../style_guides/API_DESIGN.md#group-configuration-into-an-options-object) · 1

- [ ] `lib/src/ui/voice_view.dart:46` `VoiceView.VoiceView`: The constructor has 20 parameters besides key, among them eight builders and four show flags. They belong in builders and configuration objects that can grow. (**breaking**, L)

### Wrap values that might grow

[Rule](../../style_guides/API_DESIGN.md#wrap-values-that-might-grow) · 1

- [ ] `lib/src/state/voice_controller.dart:221` `VoiceController.toolCalls`: The controller value is a bare List of AIToolCallPart, so nothing about the answer the calls belong to, such as its turn or whether it is done, can be added. (**breaking**, M)

### Lazy programming

[Rule](../../STYLE_GUIDE.md#lazy-programming) · 1

- [ ] `lib/src/ui/voice_view.dart:390` `_VoiceViewState.build`: VoiceView passes onStart, but VoiceControls only uses it when showStartWhenIdle is true, which VoiceView never sets. The parameter is dead, and an idle VoiceView offers no way to start a call. (S)

### Avoid duplicating state

[Rule](../../STYLE_GUIDE.md#avoid-duplicating-state) · 1

- [ ] `lib/src/rtc/voice_session.dart:108` `VoiceSession._closed`: _closed and _phase.step == CallStep.ended say the same thing: both are set together in dispose and in _leave, and four places check both. (S)

### Getters should be cheap

[Rule](../../STYLE_GUIDE.md#getters-should-be-cheap) · 4

- [ ] `lib/src/rtc/voice_session.dart:150` `VoiceSession.agentState`: The first read creates a controller and subscribes to the call, the failure and the conversation. A getter should not start work. (M)
- The first read subscribes to the session and can start a 33 ms periodic timer. (M)
  - [ ] `lib/src/rtc/voice_session.dart:168` `VoiceSession.presence`
  - [ ] `lib/src/rtc/voice_session.dart:188` `VoiceSession.caption`
- [ ] `lib/src/state/voice_controller.dart:26` `AgentSessionVoice.voice`: The first read creates a VoiceController and registers close and dispose hooks on the session, and it throws on a disposed controller. That is a method, not a getter. (**breaking**, M)

### Layers

[Rule](../../STYLE_GUIDE.md#layers) · 1

- [ ] `lib/src/rtc/voice_agent_state.dart:26` `VoiceAgentState`: The rtc area describes its enum by the motion that VoiceGlow and VoiceWave draw (shimmer, loader sweep, orbit), which belongs to the ui area above it. The values should say what the agent is doing. (S)

### Avoid secret (or global) state

[Rule](../../STYLE_GUIDE.md#avoid-secret-or-global-state) · 2

- [ ] `lib/src/state/voice_controller.dart:13` `_sessionVoiceControllers`: A library-level Expando holds the voice controller of every AgentSessionController, so which controller owns what is not visible from either object. (M)
- [ ] `lib/src/ui/voice_visualizations.dart:100` `_VoiceShaderStyle._programs`: Two mutable static maps (_programs and _loading) hold loaded shaders for the whole process, so tests share them and cannot reset them. (S)

### Design against a concrete use case

[Rule](../../STYLE_GUIDE.md#design-against-a-concrete-use-case) · 3

- [ ] `lib/src/rtc/voice_captions.dart:47` `VoiceCaptionTracker`: Public, with its static sentence helper, but only VoiceSession and unit tests use it; no example needs it. It fixes the pacing algorithm as API. (**breaking**, S)
- [ ] `lib/src/rtc/voice_speaker.dart:31` `VoiceSpeakerTracker`: Public, but only VoiceSession and unit tests use it; no example needs it. It fixes the echo and onset handling as API. (**breaking**, S)
- [ ] `lib/src/ui/voice_captions.dart:81` `VoiceCaptions.fitTail`: A text-fitting helper is public static API, though only this widget and its test call it. (**breaking**, S)

### Only log actionable messages to the console

[Rule](../../STYLE_GUIDE.md#only-log-actionable-messages-to-the-console) · 1

- [ ] `lib/src/state/voice_controller.dart:918` `_LoggedFailure.value`: Writes to developer.log in release builds too. The guide says there is no logger in the SDK, and reports go through a debug-only reporter that uses debugPrint. (S)

### Public libraries

[Rule](../../STYLE_GUIDE.md#public-libraries) · 9

- [ ] `lib/src/rtc/call_phase.dart:25` `CallPhase`: Not part of the public API, but it is not annotated @internal. CallStep in the same file is the same. (S)
- Not part of the public API, but it is not annotated @internal. (S)
  - [ ] `lib/src/rtc/camera_jpeg.dart:11` `cameraJpeg`
  - [ ] `lib/src/rtc/connect_options.dart:13` `facingModeOf`
  - [ ] `lib/src/rtc/connect_options.dart:23` `connectOptions`
  - [ ] `lib/src/rtc/voice_agent_state.dart:9` `voiceAgentState`
  - [ ] `lib/src/rtc/voice_captions.dart:36` `liveCaptionTurn`
  - [ ] `lib/src/rtc/voice_presence.dart:63` `computeVoicePresence`
- [ ] `lib/src/rtc/camera_shots.dart:18` `CameraShots`: Not part of the public API, but it is not annotated @internal. The CameraShot and CameraPicture typedefs in the file are the same. (S)
- [ ] `lib/src/ui/previews.dart:84` `aiVoiceViewSpeakingPreview`: Not part of the public API, but it is not annotated @internal. The other preview functions in the file (lines 103 to 142) are the same. (S)

### Avoid useless documentation

[Rule](../../STYLE_GUIDE.md#avoid-useless-documentation) · 5

- [ ] `lib/src/rtc/voice_speaker.dart:12` `VoiceSpeaker.level`: "The current audio level" does not say the range or the unit, which the visualizers need to be 0 to 1. (S)
- [ ] `lib/src/ui/voice_camera_preview.dart:33` `VoiceCameraPreview.fit`: Does not say what happens when it is null. (S)
- [ ] `lib/src/ui/voice_captions.dart:62` `VoiceCaptions.backgroundColor`: Does not say what it overrides or the default. The padding doc at line 65 does not say its default either. (S)
- [ ] `lib/src/ui/voice_view.dart:82` `VoiceView.backgroundColor`: Does not say the default, which is backgroundApp. (S)
- [ ] `lib/src/ui/voice_view.dart:545` `VoiceControls.snapshot`: "Optional pre-captured snapshot" does not say what it changes: with one, the buttons stop listening to the controller. (S)

### Public docs describe the contract, not implementation

[Rule](../../STYLE_GUIDE.md#public-docs-describe-the-contract-not-implementation) · 14

- [ ] `example/main.dart:1`: The header tells the reader to pass STREAM_API_KEY, but the code never reads it and creates StreamAgents without an apiKey. (S)
- [ ] `lib/src/rtc/voice_session.dart:162` `VoiceSession.presence`: The doc promises a human-readable status label, which VoicePresence no longer has: voiceStatusLabel makes it. (S)
- [ ] `lib/src/rtc/voice_session.dart:165` `VoiceSession.presence`: Lazy initialization and the periodic update timer are implementation, and are described in the public doc. The caption doc at line 185 repeats it. (S)
- [ ] `lib/src/rtc/voice_session.dart:363` `VoiceSession.setCameraEnabled`: Does not say that a call before the join is ignored, with facing dropped too, while setMuted remembers its value and switchCamera documents doing nothing. The controller method at voice_controller.dart line 547 has the same gap. (S)
- [ ] `lib/src/rtc/voice_session.dart:441` `VoiceSession.setSpeakerEnabled`: Says audio goes to the earpiece when enabled is false. Without one, _audioOutputFor picks the first output that is not the speaker, such as a headset. (S)
- [ ] `lib/src/state/voice_controller.dart:19` `AgentSessionVoice.voice`: Says the controller is lazily allocated and cached, which is how it is built rather than what a caller gets. (S)
- [ ] `lib/src/state/voice_controller.dart:97` `VoiceController.preview`: The doc says setSpeakerEnabled updates a ValueListenable in a preview. The method returns at once in a preview, and there is no listenable for the speaker. (S)
- The doc lists a status label among what presence holds, but VoicePresence has none. (S)
  - [ ] `lib/src/state/voice_controller.dart:184` `VoiceController.presence`
  - [ ] `lib/src/ui/voice_builder.dart:47` `VoiceSnapshot.presence`
- [ ] `lib/src/state/voice_controller.dart:406` `VoiceController.leave`: Names the private field _ownsSession, and says already-stopped errors are ignored while the code ignores every error of leaving and of stopVoice. (S)
- [ ] `lib/src/state/voice_controller.dart:579` `VoiceController.setCameraFacing`: Does not say that the lens is dropped when there is no voice session, though a preview controller applies it. (S)
- [ ] `lib/src/ui/voice_view.dart:42` `VoiceView`: Says audio-level updates never rebuild the controls or the camera preview. With controlsBuilder, cameraPreviewBuilder or topBarBuilder set, the slot is wrapped in a VoiceBuilder that rebuilds on every presence change. (S)
- [ ] `lib/src/ui/voice_view.dart:79` `VoiceView.onRequestPermission`: Described as a microphone and camera check, but it only runs before a start: turning the camera on during a call never asks. (S)
- [ ] `lib/src/ui/voice_visualizations.dart:16` `VoiceGlow`: Names the GLSL fragment shader file voice_glow.frag. VoiceWave does the same at line 51, and the library doc in stream_agents_voice.dart speaks of GLSL visualizers. (S)

### No cross-framework justification in comments

[Rule](../../STYLE_GUIDE.md#no-cross-framework-justification-in-comments) · 5

- [ ] `lib/src/rtc/voice_agent_state.dart:3` `voiceAgentState`: Refers to the voice views of Stream Chat, another SDK, though the views are in this package. (S)
- [ ] `lib/src/rtc/voice_presence.dart:7` `VoicePresence`: Defines the class by what the voice indicator of Stream Chat should show. That widget is in this package. (S)
- Attributes VoiceGlow and VoiceWave to Stream Chat, though they are in this package. (S)
  - [ ] `lib/src/rtc/voice_presence.dart:21` `VoicePresence.agentState`
  - [ ] `lib/src/rtc/voice_session.dart:143` `VoiceSession.agentState`
- [ ] `lib/src/ui/voice_translations.dart:369` `VoiceTranslationsDelegate.isSupported`: Justifies returning true by what WidgetsApp warns about in debug, which is a Flutter internal. (S)

### Avoid empty prose

[Rule](../../STYLE_GUIDE.md#avoid-empty-prose) · 1

- [ ] `lib/src/state/voice_controller.dart:50` `VoiceController`: "Unified", "seamlessly" and "without leaking sockets or overlapping hang-ups" say nothing a caller can use. The voice getter at line 17 opens with "First-class" and "seamless" too. (S)

### Canonical terminology

[Rule](../../STYLE_GUIDE.md#canonical-terminology) · 1

- [ ] `lib/src/ui/voice_view.dart:79` `VoiceView.onRequestPermission`: Says "invoked" where the guide asks for "called". Also at lines 140, 548 and 551. (S)

### Use correct grammar

[Rule](../../STYLE_GUIDE.md#use-correct-grammar) · 6

- [ ] `lib/src/ui/voice_builder.dart:8` `VoiceSnapshot`: The doc writes "an" before a name that starts with "Voice". Also at line(s) 11, 146 and 148. (S)
- [ ] `lib/src/ui/voice_camera_preview.dart:16` `VoiceCameraPreview`: The doc writes "an" before a name that starts with "Voice". (S)
- [ ] `lib/src/ui/voice_tool_approval_card.dart:7` `VoiceToolApprovalCard`: The doc writes "an" before a name that starts with "Voice". Also at line(s) 13. (S)
- [ ] `lib/src/ui/voice_translations.dart:287` `VoiceTranslationsScope`: The doc writes "an" before a name that starts with "Voice". Also at line(s) 291 and 341. (S)
- [ ] `lib/src/ui/voice_view.dart:32` `VoiceView`: The doc writes "an" before a name that starts with "Voice". Also at line(s) 45, 405, 417, 528 and 530. (S)
- [ ] `lib/src/ui/voice_visualizations.dart:19` `VoiceGlow`: The doc writes "an" before a name that starts with "Voice". Also at line(s) 54. (S)

### Provide sample code

[Rule](../../STYLE_GUIDE.md#provide-sample-code) · 6

- A widget or complex API without a code sample in its dartdoc. (S)
  - [ ] `lib/src/rtc/voice_session.dart:43` `VoiceSession`
  - [ ] `lib/src/state/voice_controller.dart:58` `VoiceController`
  - [ ] `lib/src/ui/voice_builder.dart:147` `VoiceBuilder`
  - [ ] `lib/src/ui/voice_captions.dart:14` `VoiceCaptions`
  - [ ] `lib/src/ui/voice_view.dart:44` `VoiceView`
- [ ] `lib/src/ui/voice_view.dart:404` `VoiceIndicator`: No code sample in the dartdoc. VoiceControls (line 529) has none either. (S)

### Errors vs exceptions

[Rule](../../STYLE_GUIDE.md#errors-vs-exceptions) · 13

- [ ] `lib/src/rtc/camera_shots.dart:71` `CameraShots.look`: A bare catch drops every error of taking a picture, bugs included, without a report. The agent gets fewer pictures and the app cannot find out why. (S)
- [ ] `lib/src/rtc/camera_shots.dart:84` `CameraShots.look`: A bare catch drops every error of encoding a picture, bugs included, without a report. (S)
- [ ] `lib/src/rtc/voice_session.dart:81` `VoiceSession.of`: Calling of before startVoice is a call in an order that is always wrong, which is a StateError. It throws a ConfigurationException, which callers are expected to handle. (**breaking**, S)
- [ ] `lib/src/rtc/voice_session.dart:252` `VoiceSession.join`: Joining after leave or end is always misuse, but it is published on failure as a ConfigurationException, so the view shows a developer mistake to the person instead of failing fast. (**breaking**, M)
- [ ] `lib/src/rtc/voice_session.dart:292` `VoiceSession.join`: Only the message of the VideoError is kept: CallFailedException drops its cause and stack trace. The same happens at lines 461 and 857. (M)
- [ ] `lib/src/rtc/voice_session.dart:310` `VoiceSession.join`: The stack trace of the caught exception is not taken, so the failure published from it cannot be traced. The same happens at lines 321, 338, 400, 434 and 480. (M)
- [ ] `lib/src/rtc/voice_session.dart:464` `VoiceSession.setSpeakerEnabled`: The default branch returns without setting failure, so the speaker change is dropped and nobody is told. (S)
- [ ] `lib/src/rtc/voice_session.dart:537` `VoiceSession._hangUpWhenEnded`: catchError takes every Object, app and SDK bugs included, turns it into a TransportException and drops the stack trace. (S)
- [ ] `lib/src/state/voice_controller.dart:339` `VoiceController._runStart`: on Object catch turns programming errors into a TransportException on failure and does not keep the stack trace. (M)
- [ ] `lib/src/state/voice_controller.dart:501` `VoiceController._performStop`: Every failure of end, close, leave and stopVoice is swallowed with an empty onError and reported nowhere (also lines 366, 377, 387, 393, 395, 503, 510, 514 and 520). The agent can stay on the call without the app knowing. (M)
- [ ] `lib/src/state/voice_controller.dart:634` `VoiceController._decideApproval`: Publishes a StateError inside AIToolApprovalFailed. A failure the SDK publishes is an AgentsException, and misuse is thrown rather than published. (S)
- [ ] `lib/src/state/voice_controller.dart:645` `VoiceController._decideApproval`: on Object catch shows a programming error on the approval card as a failed send, without its stack trace. (S)
- [ ] `lib/src/state/voice_controller.dart:685` `VoiceController._bindVoice`: Errors of the session event stream are dropped with an empty onError, so agent failures stop arriving and nothing says so. (S)

### Avoid `if` chains or `?:` with enum values

[Rule](../../STYLE_GUIDE.md#avoid-if-chains-or--with-enum-values) · 4

- The wildcard branch over the sealed ConversationState hides the exhaustiveness check. (S)
  - [ ] `lib/src/rtc/voice_agent_state.dart:22` `voiceAgentState`
  - [ ] `lib/src/rtc/voice_session.dart:635` `VoiceSession._updateVoiceActivity`
- [ ] `lib/src/rtc/voice_presence.dart:90` `computeVoicePresence`: The wildcard branch over the sealed ConversationState hides the exhaustiveness check, so a state added to core silently reads as idle. (S)
- [ ] `lib/src/rtc/voice_session.dart:420` `VoiceSession.switchCamera`: Picks the other lens with ?: over the CameraFacing enum, so a third value would silently become back. voice_controller.dart line 568 does the same. (S)

### Prefer explicit types on public APIs, avoid `dynamic`

[Rule](../../STYLE_GUIDE.md#prefer-explicit-types-on-public-apis-avoid-dynamic) · 2

- [ ] `lib/src/rtc/voice_captions.dart:59` `VoiceCaptionTracker.pace`: Public constants without a declared type: pace, linger (line 62) and finished (line 65). (S)
- [ ] `lib/src/rtc/voice_speaker.dart:41` `VoiceSpeakerTracker.echoTail`: Public constants without a declared type: echoTail and onset (line 44). (S)

### Avoid magic numbers

[Rule](../../STYLE_GUIDE.md#avoid-magic-numbers) · 3

- [ ] `lib/src/ui/voice_visualization_driver.dart:243` `VoiceVisualizationDriver.advance`: The easing rates and weights (0.08, 0.05, 0.07, 0.5, 0.1, 0.12 and the pairs in _scales at line 309 and the keyframes at line 341) have no names or explanation. (M)
- [ ] `lib/src/ui/voice_visualizations.dart:96` `_VoiceShaderStyle.contains`: The hit areas 0.32, 0.5 and 0.14 are not explained; they have to match the shape the shaders draw. (S)
- [ ] `lib/src/ui/voice_visualizations.dart:231` `_VoiceVisualizationState._sizeIn`: The fallback side of 240 for unbounded constraints has no name and is not documented on the widgets. (S)

### Perform dirty checks in setters

[Rule](../../STYLE_GUIDE.md#perform-dirty-checks-in-setters) · 1

- [ ] `lib/src/state/voice_controller.dart:916` `_LoggedFailure.value`: The setter writes a log entry as a side effect besides updating the value. (S)

### Common boilerplates for `operator ==` and `hashCode`

[Rule](../../STYLE_GUIDE.md#common-boilerplates-for-operator--and-hashcode) · 3

- operator == does not start with the identical check of the boilerplate. (S)
  - [ ] `lib/src/rtc/voice_captions.dart:22` `VoiceCaption.==`
  - [ ] `lib/src/rtc/voice_presence.dart:41` `VoicePresence.==`
  - [ ] `lib/src/rtc/voice_speaker.dart:16` `VoiceSpeaker.==`

### Be explicit about `dispose()` and the object lifecycle

[Rule](../../STYLE_GUIDE.md#be-explicit-about-dispose-and-the-object-lifecycle) · 2

- [ ] `lib/src/state/voice_controller.dart:58` `VoiceController`: The class doc does not say who disposes a controller made with VoiceController.standalone, or what dispose does to a running call. Only the voice getter covers the attached case. (S)
- [ ] `lib/src/ui/voice_view.dart:234` `_VoiceViewState._handleStart`: The controller is read before the permission prompt is awaited. If the widget gets another controller meanwhile, the previous one is started. (S)

### Prefer early returns

[Rule](../../STYLE_GUIDE.md#prefer-early-returns) · 2

- [ ] `lib/src/rtc/voice_captions.dart:96` `VoiceCaptionTracker.update`: nextText and nextIsUser are reassigned in nested branches and processed afterwards. A helper that returns the caption for a turn would remove them. (M)
- [ ] `lib/src/ui/voice_view.dart:253` `_VoiceViewState.build`: cameraWidget is a shared variable assigned in three if branches. A helper method could return from each branch. (S)

### Make each test entirely self-contained

[Rule](../../STYLE_GUIDE.md#make-each-test-entirely-self-contained) · 1

- [ ] `test/state/voice_controller_test.dart:16` `router`: `late router` and `agents` are shared by the group and filled in setUp. (M)

### Prefer more test files, avoid long test files

[Rule](../../STYLE_GUIDE.md#prefer-more-test-files-avoid-long-test-files) · 3

- [ ] `test/rtc/voice_rtc_units_test.dart:1`: Covers six unrelated classes and functions. Split into call_phase_test, connect_options_test, voice_agent_state_test, voice_presence_test, voice_speaker_tracker_test and voice_caption_tracker_test. (M)
- [ ] `test/state/voice_controller_test.dart:1`: 610 lines covering standalone, attached, failures, approvals, preview and session.voice. Split into voice_controller_lifecycle_test, voice_controller_failure_test, voice_controller_approval_test, voice_controller_preview_test and agent_session_voice_test. (M)
- [ ] `test/ui/voice_view_test.dart:1`: 710 lines. Split into voice_view_test, voice_controls_test, voice_tool_approval_card_test, voice_captions_test and voice_builder_test. (M)

### Test through the public API

[Rule](../../STYLE_GUIDE.md#test-through-the-public-api) · 4

- [ ] `test/rtc/voice_rtc_units_test.dart:8`: VoiceSpeakerTracker, VoiceCaptionTracker, VoicePresence, VoiceAgentState and CameraFacing are exported by the main library but imported through lib/src. (S)
- [ ] `test/state/voice_controller_test.dart:6`: Imports lib/src/rtc and lib/src/state although the main library exports both. (S)
- Imports lib/src/rtc, state and ui although the main library exports all three. (S)
  - [ ] `test/ui/voice_translations_test.dart:5`
  - [ ] `test/ui/voice_view_test.dart:7`

### Avoid abbreviations

[Rule](../../STYLE_GUIDE.md#avoid-abbreviations) · 5

- [ ] `lib/src/rtc/voice_session.dart:613` `VoiceSession._updateVoiceActivity`: One-letter closure parameter p for a participant, here and on line 614. (S)
- [ ] `lib/src/state/voice_controller.dart:163` `VoiceController._localParticipantSub`: Sub stands for subscription. (S)
- [ ] `lib/src/ui/voice_tool_approval_card.dart:28` `VoiceToolApprovalCard.build`: req stands for request, here and on line 29. (S)
- [ ] `lib/src/ui/voice_view.dart:574` `VoiceControls._buildControls`: defaultBg, defaultFg, activeBg, activeFg, endBg and endFg shorten background and foreground. effectiveBg at line 398 does too. (S)
- [ ] `lib/src/ui/voice_visualization_driver.dart:24` `VoiceMotion.sat`: sat, bright, react, dt, th, ts and tv shorten saturation, brightness, reactivity, the time step and the target color. (S)

### Naming rules for callbacks and typedefs

[Rule](../../STYLE_GUIDE.md#naming-rules-for-callbacks-and-typedefs) · 2

- [ ] `lib/src/state/voice_controller.dart:718` `VoiceController._onCallChanged`: A method named onFoo. _onConversationChanged (line 749) and _onSessionEvent (line 773) are too; the guide names them handleFoo. (S)
- [ ] `lib/src/ui/voice_view.dart:80` `VoiceView.onRequestPermission`: The callback and the eight builder slots of VoiceView are inline function types, so none can be documented or searched for by a typedef name. (M)

### Avoid double negatives in APIs

[Rule](../../STYLE_GUIDE.md#avoid-double-negatives-in-apis) · 1

- [ ] `lib/src/rtc/voice_session.dart:855` `VoiceSession._failed`: Returns a bool but does not read as a check, and it also publishes the failure as a side effect. (S)

### Minimize inline comments

[Rule](../../STYLE_GUIDE.md#minimize-inline-comments) · 4

- [ ] `lib/src/state/voice_controller.dart:284` `VoiceController._runStart`: Restates the await below it. (S)
- [ ] `lib/src/ui/voice_translations.dart:391`: A comment at the end of the file describes a pattern for the delegate keys that is no longer there. (S)
- [ ] `lib/src/ui/voice_view.dart:1`: The header says the file bridges internal helpers, but it belongs to an ignore_for_file that is not there, so it explains nothing. (S)
- [ ] `lib/src/ui/voice_view.dart:476` `VoiceIndicator.build`: Explains a TweenAnimationBuilder that the code does not have. (S)

### Comment empty closures to `setState`

[Rule](../../STYLE_GUIDE.md#comment-empty-closures-to-setstate) · 1

- [ ] `lib/src/ui/voice_builder.dart:187` `_AIVoiceBuilderState._handleChanged`: The empty setState closure has no comment saying what changed. (S)

### Order other class members in a way that makes sense

[Rule](../../STYLE_GUIDE.md#order-other-class-members-in-a-way-that-makes-sense) · 2

- [ ] `lib/src/rtc/voice_session.dart:202` `VoiceSession._agentState`: Fields are split in two blocks, before and after the getters that use them: lines 202 to 221 hold the second one. (S)
- [ ] `lib/src/ui/voice_visualization_driver.dart:335` `VoiceVisualizationDriver.bounceDuration`: A static constant sits near the end of the class, between methods. (S)

### Group methods by feature, not by visibility

[Rule](../../STYLE_GUIDE.md#group-methods-by-feature-not-by-visibility) · 2

- The build helper stands before build, which should head the block. (S)
  - [ ] `lib/src/ui/voice_captions.dart:174` `_VoiceCaptionsState._buildCaption`
  - [ ] `lib/src/ui/voice_view.dart:563` `VoiceControls._buildControls`

### Use braces for long function bodies

[Rule](../../STYLE_GUIDE.md#use-braces-for-long-function-bodies) · 9

- An arrow body that wraps over several lines. (S)
  - [ ] `example/main.dart:58` `_ExampleState.build`
  - [ ] `lib/src/rtc/call_phase.dart:53` `CallPhase.leave`
  - [ ] `lib/src/rtc/connect_options.dart:27` `connectOptions`
  - [ ] `lib/src/rtc/voice_session.dart:69` `VoiceSession.attach`
  - [ ] `lib/src/ui/voice_builder.dart:30` `VoiceSnapshot.fromController`
  - [ ] `lib/src/ui/voice_tool_approval_card.dart:20` `VoiceToolApprovalCard.build`
  - [ ] `lib/src/ui/voice_view.dart:240` `_VoiceViewState._retry`
- [ ] `lib/src/ui/previews.dart:41` `_previewFrame`: An arrow body that wraps over several lines. Also: 84, 123, 131 and 142. (S)
- [ ] `lib/src/ui/voice_visualizations.dart:42` `VoiceGlow.build`: An arrow body that wraps over several lines. Also: 77. (S)

### Component structure

[Rule](../../STYLE_GUIDE.md#component-structure) · 8

- [ ] `lib/src/ui/voice_camera_preview.dart:102` `VoiceCameraPreview.build`: The flip button is placed with top and right, so it stays on the right in RTL. (S)
- [ ] `lib/src/ui/voice_captions.dart:255` `_VoiceCaptionsState._buildCaption`: The Semantics label does not exclude the texts below it, so the live region reads the speaker and the caption twice: a semantics dump gives the label followed by both texts. (S)
- [ ] `lib/src/ui/voice_tool_calls.dart:20` `VoiceToolCalls.build`: The height is capped at a literal 132, so with a larger text scale fewer rows show, and no theme field or parameter changes it. (**breaking**, S)
- [ ] `lib/src/ui/voice_view.dart:44` `VoiceView`: No test of the voice widgets runs under TextDirection.rtl. (M)
- [ ] `lib/src/ui/voice_view.dart:404` `VoiceIndicator`: VoiceIndicator and VoiceControls are components of their own but live in voice_view.dart; the guide asks for one file per component. (S)
- [ ] `lib/src/ui/voice_view.dart:599` `VoiceControls._buildControls`: Semantics with a label wraps a FilledButton that already has that label, which gives two nested button nodes, the outer one without a tap action. (S)
- [ ] `lib/src/ui/voice_view.dart:717` `_ControlButton.build`: Semantics with the label wraps an IconButton whose tooltip is the same text. A semantics dump of this pattern gives two nested button nodes, the outer one without a tap action, so a screen reader meets each control twice. (S)
- [ ] `test/ui/voice_view_test.dart:56` `VoiceView`: No voice widget (VoiceView, VoiceControls, VoiceCaptions, VoiceToolCalls) has a TextDirection.rtl test. (M)

### Theme system

[Rule](../../STYLE_GUIDE.md#theme-system) · 8

- [ ] `lib/src/ui/voice_camera_preview.dart:47` `VoiceCameraPreview.build`: The default corner radius is a literal 16 rather than the radius token xl, which has that value. (S)
- [ ] `lib/src/ui/voice_camera_preview.dart:106` `VoiceCameraPreview.build`: The flip button takes its color from VoiceCaptionsTheme and the empty feed from VoiceControlsTheme, so styling the captions or controls changes the camera preview. It has no theme fields of its own. (**breaking**, M)
- [ ] `lib/src/ui/voice_camera_preview.dart:113` `VoiceCameraPreview.build`: The icon is hard-coded white at size 20, with no theme field. (**breaking**, S)
- [ ] `lib/src/ui/voice_captions.dart:188` `_VoiceCaptionsState._buildCaption`: The italic or normal style is applied after the theme unless the widget itself sets fontStyle, so a fontStyle set in VoiceCaptionsThemeData.textStyle is always overridden by the default. (**breaking**, S)
- [ ] `lib/src/ui/voice_view.dart:271` `_VoiceViewState.build`: The camera height of 220 and the generated UI height of 280 (line 334) are fixed literals an app cannot set. (**breaking**, M)
- [ ] `lib/src/ui/voice_view.dart:306` `_VoiceViewState.build`: Spacing of 16 is a literal here and at line 520, though the md token has that value. (S)
- [ ] `lib/src/ui/voice_view.dart:497` `VoiceIndicator.build`: The status label uses a literal size and weight rather than a text token, and no theme field sets its style. (**breaking**, S)
- [ ] `lib/src/ui/voice_view.dart:604` `VoiceControls._buildControls`: The icon sizes 22 and 26 and the button paddings (lines 610 and 727) are literals; VoiceControlsThemeData has colors and spacing only. (**breaking**, M)

### Builder slots

[Rule](../../STYLE_GUIDE.md#builder-slots) · 3

- [ ] `lib/src/ui/voice_view.dart:104` `VoiceView.visualizerBuilder`: The snapshot lacks the visual and showStatusLabel that the default VoiceIndicator is built from, so the slot cannot rebuild the default with a change. (**breaking**, M)
- [ ] `lib/src/ui/voice_view.dart:118` `VoiceView.controlsBuilder`: The snapshot does not hold the inputs of the default VoiceControls: the controller, onStart and onClose are missing. The app cannot rebuild or wrap the default from what the slot gives it. (**breaking**, M)
- [ ] `lib/src/ui/voice_view.dart:121` `VoiceView.cameraPreviewBuilder`: The default VoiceCameraPreview needs the controller, which the snapshot does not hold, so the slot cannot rebuild the default. (**breaking**, M)

### Icons

[Rule](../../STYLE_GUIDE.md#icons) · 1

- [ ] `example/main.dart:66`: Uses a Material Icons glyph rather than an icon of stream_core_flutter. (S)

### Name tests based on the behavior being tested

[Rule](../../TESTING.md#name-tests-based-on-the-behavior-being-tested) · 6

- [ ] `test/rtc/camera_shots_test.dart:104`: "handles missing camera, capture errors, ..." names cases without saying what is expected. (S)
- [ ] `test/state/voice_controller_test.dart:30`: "standalone start/leave lifecycle and open/start error capture into failure" names topics, not an expected behavior. (S)
- [ ] `test/state/voice_controller_test.dart:457`: "AgentSessionVoice lazily attaches ..." starts with a type and packs three behaviors. (S)
- [ ] `test/ui/voice_view_test.dart:105`: "renders orb/wave styles, default controls, ..." is a list of features. (S)
- [ ] `test/ui/voice_view_test.dart:305`: "supports preview autoStart, ... VoiceControls" lists members, not a behavior. (S)
- [ ] `test/ui/voice_view_test.dart:497`: "VoiceCaptions handles speaker/visibility/controller/fitTail rendering" names the widget and its members. (S)

### One behavior per test

[Rule](../../TESTING.md#one-behavior-per-test) · 29

- [ ] `test/rtc/camera_shots_test.dart:34`: One test checks cadence, timing from the ask and serial encoding in three scenarios. (M)
- [ ] `test/rtc/camera_shots_test.dart:103`: One test checks no camera, a failing capture, an owed frame and a replaced track. (M)
- [ ] `test/rtc/camera_shots_test.dart:170`: One test checks stop in four different states. (M)
- [ ] `test/rtc/camera_shots_test.dart:248`: One test checks landscape, portrait, small frames and non-images. (M)
- [ ] `test/rtc/voice_rtc_units_test.dart:19`: One test checks every CallPhase transition and staleness. (M)
- [ ] `test/rtc/voice_rtc_units_test.dart:46`: One test checks microphone, speaker and camera lens options. (M)
- [ ] `test/rtc/voice_rtc_units_test.dart:84`: One test checks over, connecting, speaking, skills and ready states. (M)
- [ ] `test/rtc/voice_rtc_units_test.dart:149`: One test checks agent priority, onset debounce, echo suppression and reset. (M)
- [ ] `test/rtc/voice_rtc_units_test.dart:334`: One test checks sentence slicing, pacing, flushing, lingering and reset. (M)
- [ ] `test/rtc/voice_session_test.dart:48`: One test checks VoiceSession.of, start and attach. (M)
- [ ] `test/rtc/voice_session_test.dart:102`: One test checks leave and end for five ownership cases. (M)
- [ ] `test/rtc/voice_session_test.dart:163`: One test checks streams closing on leave, on dispose after a failed join and on a handed-over session. (M)
- [ ] `test/rtc/voice_session_test.dart:240`: One test checks lazy state, camera no-ops and mute persistence. (M)
- [ ] `test/rtc/voice_session_test.dart:295`: One test checks a missing apiKey, missing user and two wrong video clients. (M)
- [ ] `test/rtc/voice_session_test.dart:411`: One test checks four separate join races. (M)
- [ ] `test/rtc/voice_session_test.dart:521`: One test checks a closed session and a permanent socket error. (M)
- [ ] `test/state/voice_controller_test.dart:30`: One test checks error capture, pre-start mute, leave and dispose. (M)
- [ ] `test/state/voice_controller_test.dart:80`: One test checks leave-before-restart ordering and end(). (M)
- [ ] `test/state/voice_controller_test.dart:204`: One test checks liveUITurn, tool call filtering and approve, decline and failed approvals. (M)
- [ ] `test/state/voice_controller_test.dart:337`: One test checks preview media controls, leave, end and preview approvals. (M)
- [ ] `test/state/voice_controller_test.dart:457`: One test runs eight separate numbered scenarios of session.voice. (M)
- [ ] `test/ui/component_themes_test.dart:101`: One test checks palette equality and lerp. (S)
- [ ] `test/ui/voice_view_test.dart:56`: One test checks drawing the card, sending its action and an unsupported format. (M)
- [ ] `test/ui/voice_view_test.dart:104`: One test checks both visual styles, default controls, hang up, caption rebuild isolation and the camera placeholder. (M)
- [ ] `test/ui/voice_view_test.dart:203`: One test checks five slot overrides and error retry. (M)
- [ ] `test/ui/voice_view_test.dart:305`: One test checks autoStart with permission, autoStart without, VoiceIndicator and VoiceControls. (M)
- [ ] `test/ui/voice_view_test.dart:396`: One test checks approving and declining. (M)
- [ ] `test/ui/voice_view_test.dart:497`: One test checks empty, agent, user, hidden speaker, controller binding, tail fitting and overrides. (M)
- [ ] `test/ui/voice_view_test.dart:636`: The VoiceBuilder test also checks VoiceSnapshot.audioLevel clamping. (S)

### Only include relevant details in a test

[Rule](../../TESTING.md#only-include-relevant-details-in-a-test) · 1

- [ ] `test/ui/voice_translations_test.dart:112`: Six preview controllers and tree-walking helpers, about 100 lines, surround one assertion that nothing is left untranslated. (M)

### `group` is for shared preconditions, not for organizing a file

[Rule](../../TESTING.md#group-is-for-shared-preconditions-not-for-organizing-a-file) · 13

- [ ] `test/rtc/camera_shots_test.dart:22`: `group('CameraShots')` is named after the class. (S)
- [ ] `test/rtc/camera_shots_test.dart:247`: `group('cameraJpeg')` is named after a function. (S)
- [ ] `test/rtc/voice_rtc_units_test.dart:18`: `group('Voice RTC units')` wraps the whole file by layer, not by a shared precondition. (S)
- [ ] `test/rtc/voice_session_test.dart:47`: `group('VoiceSession')` is named after the class. (S)
- [ ] `test/state/voice_controller_test.dart:15`: `group('VoiceController')` is named after the class. (S)
- [ ] `test/ui/component_themes_test.dart:21`: `group('visualization')` organizes the file by component, not by a shared precondition. (S)
- [ ] `test/ui/component_themes_test.dart:51`: `group('captions')` organizes the file by component, not by a shared precondition. (S)
- [ ] `test/ui/component_themes_test.dart:100`: `group('visualization theme')` organizes the file by component, not by a shared precondition. (S)
- [ ] `test/ui/component_themes_test.dart:135`: `group('controls')` organizes the file by component, not by a shared precondition. (S)
- [ ] `test/ui/voice_translations_test.dart:38`: `group('VoiceTranslations')` is named after the class. (S)
- [ ] `test/ui/voice_translations_test.dart:233`: `group('voiceStatusLabel')` is named after a function. (S)
- [ ] `test/ui/voice_translations_test.dart:287`: `group('voiceFailureMessage')` is named after a function. (S)
- [ ] `test/ui/voice_view_test.dart:55`: `group('VoiceView')` is named after the widget and also holds VoiceToolApprovalCard, VoiceCaptions and VoiceBuilder tests. (S)

## Found by script

### Imports the package's own files with `package:`. Use a relative import; another area is reached through its `<area>.dart`.

[Import conventions inside the package](../../STYLE_GUIDE.md#import-conventions-inside-the-package) · 14 · breaking: no

- [ ] `lib/src/state/voice_controller.dart`: 1
- [ ] `lib/src/ui/previews.dart`: 2
- [ ] `lib/src/ui/voice_builder.dart`: 2
- [ ] `lib/src/ui/voice_camera_preview.dart`: 1
- [ ] `lib/src/ui/voice_captions.dart`: 2
- [ ] `lib/src/ui/voice_tool_approval_card.dart`: 1
- [ ] `lib/src/ui/voice_translations.dart`: 1
- [ ] `lib/src/ui/voice_view.dart`: 2
- [ ] `lib/src/ui/voice_visualization_driver.dart`: 1
- [ ] `lib/src/ui/voice_visualizations.dart`: 1

### Private members documented with `///`. Use `//`.

[Private members use `//`, not `///`](../../STYLE_GUIDE.md#private-members-use--not-) · 25 · breaking: no

- [ ] `lib/src/rtc/camera_jpeg.dart`: `_longestSide` (16), `_quality` (19), `_jpegOf` (22)
- [ ] `lib/src/rtc/camera_shots.dart`: `CameraShots._owed` (30), `CameraShots._generation` (33), `CameraShots._stopped` (36)
- [ ] `lib/src/rtc/voice_session.dart`: `VoiceSession._meterInterval` (89), `VoiceSession._holding` (95), `VoiceSession._phase` (103), `VoiceSession._closed` (107), `VoiceSession._following` (110), `VoiceSession._hungUp` (113), `VoiceSession._agentFollowing` (206), `VoiceSession._speakers` (209), `VoiceSession._turnsBeforeCall` (218), `VoiceSession._sessionEnded` (347), `VoiceSession._hangUpWhenEnded` (517), `VoiceSession._setMicrophone` (773), `VoiceSession._look` (821), `VoiceSession._shot` (836), `_Holding` (891)
- [ ] `lib/src/state/voice_controller.dart`: `_idlePresence` (38), `_connectingPresence` (41), `_listeningPresence` (44), `_speakingPresence` (47)

### The first paragraph has more than one sentence. Move everything after the first sentence into its own paragraph.

[Dartdoc-specific requirements](../../STYLE_GUIDE.md#dartdoc-specific-requirements) · 35 · breaking: no

- [ ] `lib/src/rtc/voice_presence.dart`: `VoicePresence.isOver` (30)
- [ ] `lib/src/rtc/voice_session.dart`: `VoiceSession.setMuted` (350)
- [ ] `lib/src/state/voice_controller.dart`: `VoiceController.toolCalls` (218)
- [ ] `lib/src/ui/voice_camera_preview.dart`: `VoiceCameraPreview.borderRadius` (30)
- [ ] `lib/src/ui/voice_captions.dart`: `VoiceCaptions.maxLines` (52), `VoiceCaptions.userLabel` (71), `VoiceCaptions.agentLabel` (75)
- [ ] `lib/src/ui/voice_captions_theme.dart`: `VoiceCaptionsThemeData.backgroundColor` (45), `VoiceCaptionsThemeData.textStyle` (49), `VoiceCaptionsThemeData.speakerStyle` (52)
- [ ] `lib/src/ui/voice_controls_theme.dart`: `VoiceControlsThemeData.backgroundColor` (53), `VoiceControlsThemeData.foregroundColor` (56), `VoiceControlsThemeData.activeBackgroundColor` (59), `VoiceControlsThemeData.activeForegroundColor` (63), `VoiceControlsThemeData.endCallBackgroundColor` (67), `VoiceControlsThemeData.endCallForegroundColor` (71), `VoiceControlsThemeData.spacing` (75)
- [ ] `lib/src/ui/voice_tool_calls.dart`: `VoiceToolCalls` (4)
- [ ] `lib/src/ui/voice_view.dart`: `VoiceView.autoStart` (76), `VoiceView.padding` (85), `VoiceView.ui` (109), `VoiceView.toolCallsBuilder` (123), `VoiceView.onClose` (140), `VoiceIndicator.showStatusLabel` (443), `VoiceIndicator.size` (449), `VoiceControls.showStartWhenIdle` (554), `VoiceControls.showCamera` (557), `VoiceControls.startLabel` (560)
- [ ] `lib/src/ui/voice_visualization_theme.dart`: `VoiceVisualizationTheme.paletteOf` (30), `VoiceVisualizationThemeData.colors` (62), `VoiceVisualizationThemeData.listeningColors` (67)
- [ ] `lib/src/ui/voice_visualizations.dart`: `VoiceGlow.colors` (31), `VoiceGlow.audioLevel` (38), `VoiceWave.colors` (66), `VoiceWave.audioLevel` (73)

### British spelling in a comment or a Dart name. Values on the wire keep the backend's spelling and are not listed.

[Spelling](../../STYLE_GUIDE.md#spelling) · 1 · breaking: names: yes

- [ ] `test/state/voice_controller_test.dart`: 535

### Uses `++` or `--`.

[Prefer `+=` over `++`](../../STYLE_GUIDE.md#prefer--over-) · 20 · breaking: no

- [ ] `lib/src/rtc/voice_captions.dart`: 169
- [ ] `lib/src/rtc/voice_presence.dart`: 97
- [ ] `lib/src/state/voice_controller.dart`: 269, 427, 753, 865
- [ ] `lib/src/ui/voice_visualization_driver.dart`: 268, 277, 329, 342
- [ ] `lib/src/ui/voice_visualization_theme.dart`: 105
- [ ] `lib/src/ui/voice_visualizations.dart`: 208
- [ ] `test/rtc/camera_shots_test.dart`: 90
- [ ] `test/rtc/voice_session_test.dart`: 167, 191, 406
- [ ] `test/support/fake_router.dart`: 72
- [ ] `test/ui/voice_view_test.dart`: 161, 233, 327

### Marked `@visibleForTesting`. Test through the public API, or prefix the name with `debug`.

[Avoid `@visibleForTesting`](../../STYLE_GUIDE.md#avoid-visiblefortesting) · 1 · breaking: no

- [ ] `lib/src/state/voice_controller.dart`: `VoiceController.attached` (86)

### A private library-level constant without the `_k` prefix, where the same package uses `_k` elsewhere.

[Begin global constant names with the prefix `k`](../../STYLE_GUIDE.md#begin-global-constant-names-with-the-prefix-k) · 6 · breaking: no

- [ ] `lib/src/rtc/camera_jpeg.dart`: `_longestSide` (17), `_quality` (20)
- [ ] `lib/src/state/voice_controller.dart`: `_idlePresence` (39), `_connectingPresence` (42), `_listeningPresence` (45), `_speakingPresence` (48)

### The callback or builder takes several values, so the next one is a breaking change. Pass one details or props object.

[Pass callbacks and builders a single details object](../../style_guides/API_DESIGN.md#pass-callbacks-and-builders-a-single-details-object) · 3 · breaking: yes

- [ ] `lib/src/ui/voice_builder.dart`: `VoiceBuilder.new(builder)` (149)
- [ ] `lib/src/ui/voice_view.dart`: `VoiceView.new(approvalBuilder)` (65), `VoiceView.new(errorBuilder)` (66)

### A positional `bool` next to other parameters.

[Use named parameters for anything optional](../../style_guides/API_DESIGN.md#use-named-parameters-for-anything-optional) · 2 · breaking: yes

- [ ] `lib/src/rtc/voice_session.dart`: `VoiceSession.setCameraEnabled` (363)
- [ ] `lib/src/state/voice_controller.dart`: `VoiceController.setCameraEnabled` (547)

### A public class with no class modifier, so anyone can extend and implement it. Choose `final`, `base` or `interface`.

[Don't add abstract members to types consumers implement](../../style_guides/API_DESIGN.md#dont-add-abstract-members-to-types-consumers-implement) · 7 · breaking: yes

- [ ] `lib/src/ui/voice_captions_theme.dart`: `VoiceCaptionsThemeData` (41)
- [ ] `lib/src/ui/voice_controls_theme.dart`: `VoiceControlsThemeData` (41)
- [ ] `lib/src/ui/voice_theme.dart`: `VoiceTheme` (32)
- [ ] `lib/src/ui/voice_translations.dart`: `VoiceTranslations` (40), `DefaultVoiceTranslations` (146), `VoiceTranslationsDelegate` (340)
- [ ] `lib/src/ui/voice_visualization_theme.dart`: `VoiceVisualizationThemeData` (58)

### A long `&&`/`||` chain over separate checks. Write one early return per check.

[Prefer early returns](../../STYLE_GUIDE.md#prefer-early-returns) · 1 · breaking: no

- [ ] `lib/src/rtc/voice_session.dart`: `VoiceSession._isOver` (656)

### Uses `setUp`. Call a local helper inside each test.

[Make each test entirely self-contained](../../STYLE_GUIDE.md#make-each-test-entirely-self-contained) · 1 · breaking: no

- [ ] `test/state/voice_controller_test.dart`: 19

### Uses `tearDown`. Use `addTearDown` where the resource is created.

[Make each test entirely self-contained](../../STYLE_GUIDE.md#make-each-test-entirely-self-contained) · 1 · breaking: no

- [ ] `test/state/voice_controller_test.dart`: 25

### Waits with `Future.delayed`. Wait for the event, or use `fake_async`.

[Never add timeouts, and avoid other race conditions](../../STYLE_GUIDE.md#never-add-timeouts-and-avoid-other-race-conditions) · 5 · breaking: no

- [ ] `test/rtc/camera_shots_test.dart`: 62
- [ ] `test/rtc/voice_session_test.dart`: 109, 148
- [ ] `test/support/fake_router.dart`: 250, 266

### Puts its own timeout on a wait. The runner's timeout in `dart_test.yaml` already ends a hung test.

[Never add timeouts, and avoid other race conditions](../../STYLE_GUIDE.md#never-add-timeouts-and-avoid-other-race-conditions) · 5 · breaking: no

- [ ] `test/rtc/voice_session_test.dart`: 181, 209, 228, 233, 500

### No golden test

[Golden tests](../../STYLE_GUIDE.md#golden-tests) · 7

No golden test. The golden setup itself (`alchemist`, the test config, the `update_goldens` workflow) comes first. `VoiceGlow` and `VoiceWave` are exempt: a shader draws them.

- [ ] `VoiceCameraPreview`
- [ ] `VoiceCaptions`
- [ ] `VoiceControls`
- [ ] `VoiceIndicator`
- [ ] `VoiceToolApprovalCard`
- [ ] `VoiceToolCalls`
- [ ] `VoiceView`

### No Widgetbook use-case

[Component structure](../../STYLE_GUIDE.md#component-structure) · 1

Not used by name in `examples/widgetbook`.

- [ ] `VoiceToolCalls`
