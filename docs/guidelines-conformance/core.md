# stream_agents_core

Part of the [conformance report](README.md): how to read it is explained there.

392 findings from reading the code, and 529 places found by script.

## From reading the code

### Pass callbacks and builders a single details object

[Rule](../../style_guides/API_DESIGN.md#pass-callbacks-and-builders-a-single-details-object) · 7

- [ ] `lib/src/backend.dart:194` `Backend.onToolError`: An inline function type with two positional arguments and no stack trace; adding one, or making the answer asynchronous, breaks every app. It has no typedef either. (**breaking**, M)
- [ ] `lib/src/backend.dart:277` `Backend.setUser`: The token provider takes no arguments and so cannot know which user it is asked for or whether the last token was refused, which is a plausible payload. The signature is repeated in StreamAgents (lines 50 and 115). (**breaking**, M)
- [ ] `lib/src/stream_agents.dart:51` `StreamAgents.new`: Repeats the inline two-argument onToolError signature of Backend, here and on lines 95 and 96, so it cannot gain a stack trace or context without breaking apps. (**breaking**, M)
- [ ] `lib/src/tools.dart:223` `ToolHandler`: The handler receives only the arguments, so it cannot learn the call id, the turn or the cancellation; cancellation had to go into zone-based statics on AgentTool instead. A details object could carry all of it. (**breaking**, L)
- [ ] `lib/src/tools.dart:226` `ToolOutputHandler`: Takes a bare argument map, so nothing else about the call can be passed later without a breaking change. (**breaking**, M)
- [ ] `lib/src/tools.dart:229` `ToolPictureHandler`: Takes bare ToolArguments, so nothing else about the call can be passed later without a breaking change. (**breaking**, M)
- [ ] `lib/src/tools.dart:357` `AgentTool.typed`: The typed handler receives only the decoded arguments; the call's id, turn and cancellation have no way in. Same in typedWithPictures (line 380). (**breaking**, M)

### Decide whether a set of values is closed before using an enum or `sealed`

[Rule](../../style_guides/API_DESIGN.md#decide-whether-a-set-of-values-is-closed-before-using-an-enum-or-sealed) · 9

- [ ] `lib/src/conversation.dart:11` `Speaker`: The router can transfer a conversation to another agent or target, so the set can grow, and each addition breaks exhaustive switches. AgentSpeaker is a singleton that cannot say which agent. (**breaking**, M)
- [ ] `lib/src/conversation.dart:56` `TurnUI.format`: The UI formats are a backend set (openui, a2ui) typed as String, with a constant for only one of them. (**breaking**, S)
- [ ] `lib/src/conversation.dart:236` `TurnStep`: What an agent does in a turn will grow with the router (searches, handoffs, files), and each new subclass breaks every exhaustive switch. The dartdoc doesn't tell apps to keep a wildcard branch. (**breaking**, M)
- [ ] `lib/src/conversation.dart:329` `ConversationState`: The agent's activities are a product decision and will grow (speaking, waiting for approval), and each new state breaks exhaustive switches; no dartdoc asks for a wildcard branch. (**breaking**, M)
- [ ] `lib/src/errors.dart:66` `RouterException.type`: A backend-defined set of kinds that apps branch on is a bare String with its values only in prose; code on line 71 is the same. An extension type over String would name them. (**breaking**, M)
- [ ] `lib/src/models.dart:489` `ImageDetail`: The detail levels come from the model providers and will grow; as an enum a new level is breaking and an app cannot send one this SDK does not know. (**breaking**, S)
- [ ] `lib/src/models.dart:1037` `ScheduledTask.deliverTo`: A backend-defined set (conversation, sms, whatsapp, imessage, phone) typed as bare String and listed only in prose; deliveredTo on line 1281 is the same. An extension type with constants is the shape for it. (**breaking**, M)
- [ ] `lib/src/models.dart:1185` `ScheduledTaskNext`: The ways to move an occurrence are the backend's to add (an explicit skip, for one). Its subclasses are public, so a third is a breaking change, unlike SessionFilter, whose subclasses are private. (**breaking**, S)
- [ ] `lib/src/tools.dart:232` `ToolExecutor`: The executors are a set the router defines, so a new one breaks every exhaustive switch; an extension type over String fits, as the package uses for its other router names. (**breaking**, S)

### Group configuration into an options object

[Rule](../../style_guides/API_DESIGN.md#group-configuration-into-an-options-object) · 8

- [ ] `lib/src/models.dart:434` `GuestOptions`: An options class without copyWith. An app cannot derive one set of guest options from another. (S)
- [ ] `lib/src/models.dart:506` `SessionOptions`: An options class without copyWith. It has 16 fields and only an internal withTools, so an app cannot derive one set of options from another. (S)
- [ ] `lib/src/models.dart:672` `SessionMemory`: An options class without copyWith. An app cannot derive one set of memory options from another. (S)
- [ ] `lib/src/models.dart:703` `ForkOptions`: An options class without copyWith. An app cannot derive one set of fork options from another. (S)
- [ ] `lib/src/models.dart:964` `ScheduledTaskQuery`: An options class without copyWith. Asking for the next page means rebuilding the whole query to change its cursor. (S)
- [ ] `lib/src/sessions.dart:307` `Responses.create`: Five optional settings of a question (images, audio, token cap, effort, UI action) sit on the method and the list is growing; they belong in an options class. (**breaking**, M)
- [ ] `lib/src/sessions.dart:313` `Responses.create`: uiAction is an entity with documented fields (message_id, format, name, payload) but is taken as an untyped map; it should be a value class. (**breaking**, S)
- [ ] `lib/src/stream_agents.dart:44` `StreamAgents.new`: Eight optional settings on the client constructor, six of them repeated on Backend, so each new one has to be added twice. (**breaking**, M)

### Accept the most general type that works

[Rule](../../style_guides/API_DESIGN.md#accept-the-most-general-type-that-works) · 2

- [ ] `lib/src/audio_notes.dart:62` `AudioNotes.fromBytes`: Requires a Uint8List, while the length check and base64Encode only need a List&lt;int>. (S)
- [ ] `lib/src/errors.dart:270` `ReportedException.context`: Typed String although it is filled from AgentError.context, an AgentErrorContext; handing out the specific type would give apps its named constants. (**breaking**, S)

### Wrap values that might grow

[Rule](../../style_guides/API_DESIGN.md#wrap-values-that-might-grow) · 5

- [ ] `lib/src/agent_session.dart:246` `AgentSession.approvals`: The published value is a bare List of requests, so it cannot gain a sibling such as which request is being answered or why one went away. (**breaking**, M)
- [ ] `lib/src/agent_session.dart:250` `AgentSession.turnMessagesLive`: The published value is a bare List of messages and cannot gain a sibling field. (**breaking**, M)
- [ ] `lib/src/agent_session.dart:723` `AgentSession.decide`: Returns void and does nothing when the call is not waiting, so the caller cannot tell an answer that was sent from one that was dropped. Returning a result later is breaking. (**breaking**, S)
- [ ] `lib/src/agent_session.dart:780` `AgentSession.decideShown`: Returns void whether the answer was sent, the call was already answered or the tool is not known here; the caller cannot tell these apart. (**breaking**, S)
- [ ] `lib/src/turn_message.dart:48` `TurnMessage.reasoning`: A Map from step id to text cannot carry anything else about a round of thinking, such as its duration, without changing type. (**breaking**, S)

### Avoid duplicating state

[Rule](../../STYLE_GUIDE.md#avoid-duplicating-state) · 2

- [ ] `lib/src/agent_session.dart:145` `AgentSession._turnMessages`: Live state derived from the conversation, approvals and connection, kept in step by hand through _syncTurnMessages at each place that changes them; a missed call leaves it stale. (M)
- [ ] `lib/src/agent_session.dart:614` `AgentSession._onCall`: Whether the session is on a call is read from session.callId here and from the conversation in isOnCall (line 273), whose doc says callId is only what this device last heard, so the two can disagree. (M)

### Getters should be cheap

[Rule](../../STYLE_GUIDE.md#getters-should-be-cheap) · 6

- [ ] `lib/src/agent_event.dart:292` `AgentEvent.toolCallState`: Builds a new object and parses up to three dates on every read; a session reads it twice for each finished call. (S)
- [ ] `lib/src/agent_event.dart:547` `ToolCall.argumentValues`: Decodes the JSON arguments on every read. (S)
- [ ] `lib/src/agent_session.dart:250` `AgentSession.turnMessagesLive`: The first read computes all messages and switches on recomputing them for every later event, a side effect of a getter. (**breaking**, S)
- [ ] `lib/src/conversation.dart:142` `Turn.toolCalls`: Builds a new list over all steps on every read. (S)
- [ ] `lib/src/tools.dart:335` `AgentTool.cancelled`: Outside a call each read creates another future that never completes, instead of returning an existing one. (S)
- [ ] `lib/src/turn_message.dart:198` `TurnMessages.turnMessages`: Regroups and rebuilds every message of the conversation on every read; it is work for a method. (**breaking**, S)

### Layers

[Rule](../../STYLE_GUIDE.md#layers) · 14

- [ ] `lib/src/agent_session.dart:111` `AgentSession.camera`: Core documents a member by the class of stream_agents_voice that sets it. (S)
- [ ] `lib/src/agent_session.dart:773` `AgentSession.decideShown`: The security advice points at AgentSessionController.decideTool of stream_agents_ui, which a pure-Dart caller does not have. (S)
- [ ] `lib/src/backend.dart:198` `Backend.defaultTimezone`: Core's contract is explained by StreamAgentsFlutter.ensureInitialized of stream_agents_ui. (S)
- Names useVideo, an API of stream_agents_voice. (S)
  - [ ] `lib/src/backend.dart:295` `Backend.clearUser`
  - [ ] `lib/src/stream_agents.dart:127` `StreamAgents.clearUser`
- [ ] `lib/src/device_timezone.dart:5` `deviceTimezone`: Names the Flutter package's initializer. (S)
- [ ] `lib/src/device_watch.dart:39` `deviceSignals`: Names AppAndNetwork and ensureFlutterDeviceSignals of stream_agents_ui. (S)
- [ ] `lib/src/errors.dart:301` `CallFailedException`: Only stream_agents_voice throws it, for answers of Stream Video; core knows about the layer above. (**breaking**, M)
- [ ] `lib/src/errors.dart:313` `UnreadablePhotosException`: Attachments of a message are a concept of stream_agents_ui, the only package that throws this; it sits here because the base class is sealed. (**breaking**, M)
- Names StreamAgentsFlutter.ensureInitialized of stream_agents_ui. (S)
  - [ ] `lib/src/models.dart:588` `SessionOptions.timezone`
  - [ ] `lib/src/stream_agents.dart:101` `StreamAgents.defaultTimezone`
- [ ] `lib/src/stream_agents.dart:149` `StreamAgents.voice`: Points at VoiceSession.join of stream_agents_voice. (S)
- [ ] `lib/src/turn_message.dart:13` `TurnMessage`: The whole type reshapes a conversation into the records the chat components of stream_agents_ui read: a convenience for the layer above, placed in core. (**breaking**, L)
- [ ] `lib/src/turn_message.dart:43` `TurnMessage.steps`: The payload is defined only as "the record MessagePart.parseAll reads", a class of stream_agents_ui, so core's own contract lives in the package above it. (S)

### Core docs must not reference UI

[Rule](../../STYLE_GUIDE.md#core-docs-must-not-reference-ui) · 23

- [ ] `lib/src/agent_event.dart:327` `AgentEvent.connectorScopeRequired`: Tells the app to open a web authentication sheet. (S)
- [ ] `lib/src/agent_event.dart:649` `ToolCallState.custom`: Describes the data by a card under the message. (S)
- [ ] `lib/src/agent_session.dart:74` `AgentSession`: Defines the session as "state a UI can build from". (S)
- [ ] `lib/src/agent_session.dart:76` `AgentSession`: Explains LiveValue by a widget that rebuilds. (S)
- [ ] `lib/src/agent_session.dart:760` `AgentSession.decideShown`: Speaks of an approval card shown from the channel. (S)
- [ ] `lib/src/agent_session.dart:775` `AgentSession.decideShown`: Speaks of posting a card instead of a tool call step. (S)
- [ ] `lib/src/agent_session.dart:860` `AgentSession.addTools`: Explains the method by tools a card brings. (S)
- [ ] `lib/src/agent_session.dart:1034` `AgentSession.detach`: Explains detaching by a call's screen over a chat. (S)
- [ ] `lib/src/agent_session.dart:1544` `ToolApprovalRequest.preview`: Documented as being for widget previews. (S)
- [ ] `lib/src/conversation.dart:65` `TurnUI.content`: Describes streaming by a card that grows and reflows. (S)
- [ ] `lib/src/conversation.dart:111` `Turn.id`: Explains the stable id by a keyed list that keeps its row. (S)
- [ ] `lib/src/conversation.dart:361` `Working`: Says the skills are named so a view can say what about. (S)
- [ ] `lib/src/conversation.dart:498` `Conversation.withoutTurn`: Calls a turn's UI content a card. (S)
- [ ] `lib/src/conversation.dart:776` `Conversation.apply`: The comment argues from what stays on screen. (S)
- [ ] `lib/src/errors.dart:275` `ReportedException.message`: Explains the non-empty message by a banner showing it. (S)
- [ ] `lib/src/live_value.dart:6` `LiveValue`: Explains the first event by a widget with no blank frame, and by what a view wants (line 9). (S)
- [ ] `lib/src/live_value.dart:49` `LiveValueController.stream`: Explains the cached stream by a StreamBuilder rebuilt by its parent. (S)
- [ ] `lib/src/models.dart:446` `GuestOptions.fresh`: Explains the option by a "not me" button. (S)
- [ ] `lib/src/sessions.dart:80` `Sessions.search`: Explains the empty text by a search box nobody has typed in. (S)
- [ ] `lib/src/sessions.dart:153` `Sessions.attach`: Names another screen as a use, and on line 159 a screen that shows the channel. (S)
- [ ] `lib/src/stream_agents.dart:169` `StreamAgents.guestUser`: Explains GuestOptions.fresh by a "not me" button. (S)
- [ ] `lib/src/tools.dart:525` `ToolApproval.allowTitle`: Defined as the label of a button instead of the words for allowing the call. (S)
- [ ] `lib/src/tools.dart:528` `ToolApproval.declineTitle`: Defined as the label of a button instead of the words for declining the call. (S)

### Avoid secret (or global) state

[Rule](../../STYLE_GUIDE.md#avoid-secret-or-global-state) · 7

- [ ] `lib/src/agent_session.dart:1464` `routerHangsUpTimeout`: A mutable top-level variable that the main library exports, since the export only hides three other names: any app can change how long every session's close waits. It belongs in Reconnection or a constructor argument. (**breaking**, S)
- [ ] `lib/src/conversation.dart:1168` `_openUIBaseCache`: A process-wide mutable cache holds up to four parsed programs of any conversation, also after its session closed. (M)
- [ ] `lib/src/device_timezone.dart:6` `deviceTimezone`: A mutable global that stream_agents_ui overwrites at startup and Sessions reads when it opens a session. (M)
- [ ] `lib/src/device_watch.dart:41` `deviceSignals`: A mutable global factory that stream_agents_ui overwrites at startup; every DeviceWatch reads it in its constructor instead of being given its signals. (M)
- [ ] `lib/src/recovery.dart:10` `handoverWindow`: A mutable top-level variable read inside Recovery.on, so tests change it for every session in the process. (S)
- [ ] `lib/src/socket.dart:250` `shortestHealthcheckInterval`: A mutable top-level variable read inside SessionSocket, so tests change it for every socket in the process. (S)
- [ ] `lib/src/tools.dart:322` `AgentTool.isCancelled`: The current call is hidden zone state read through statics (also cancelled on line 335): a helper's answer depends on who called it, and is silently false outside the zone. (**breaking**, L)

### Avoid APIs that encourage bad practices

[Rule](../../STYLE_GUIDE.md#avoid-apis-that-encourage-bad-practices) · 1

- [ ] `lib/src/agent_event.dart:479` `ConnectorScopeRequired.authorizationUrl`: The fragment is built by interpolating the token without encoding it, so a token with & or = in it is read wrongly. (S)

### Public libraries

[Rule](../../STYLE_GUIDE.md#public-libraries) · 9

- Left out of the package's export but not annotated @internal. (S)
  - [ ] `lib/src/agent_session.dart:31` `CameraPicture`
  - [ ] `lib/src/agent_session.dart:34` `CameraHandler`
  - [ ] `lib/src/backend.dart:17` `streamClient`
  - [ ] `lib/src/backend.dart:23` `userAgent`
  - [ ] `lib/src/backend.dart:806` `expireBackendToken`
  - [ ] `lib/src/errors.dart:147` `withoutCredentials`
  - [ ] `lib/src/live_value.dart:20` `LiveValueController`
- [ ] `lib/src/guests.dart:54` `Guests`: Left out of the package's export but not annotated @internal. The same goes for RememberedGuest, readGuest and writeGuest. (S)
- [ ] `lib/src/sessions.dart:420` `openSession`: Left out of the package's export but not annotated @internal. The same goes for the other top-level names of the file that are not exported. (S)

### Documentation

[Rule](../../STYLE_GUIDE.md#documentation) · 9

- [ ] `lib/src/agent_session.dart:101` `AgentSession.responses`: A property doc should open with a noun phrase for what it is, not "Asking the agent something". (S)
- [ ] `lib/src/agent_session.dart:680` `AgentSession.events`: Throws have to be documented in prose. The StateError for a session opened with watch false is not documented here or on the method on. (S)
- [ ] `lib/src/agent_session.dart:713` `AgentSession.interrupt`: Throws have to be documented in prose. Documents only the SocketClosedException, not the StateError before start or with watch false. (S)
- [ ] `lib/src/agent_session.dart:852` `AgentSession.declineLogin`: Throws have to be documented in prose. Documents neither the StateError nor the SocketClosedException it can throw. (S)
- [ ] `lib/src/agent_session.dart:870` `AgentSession.addTools`: Throws have to be documented in prose. Documents neither the StateError with watch false nor the RouterException for a refused name. (S)
- [ ] `lib/src/conversation.dart:31` `ParticipantSpeaker.participant`: Says only when it is null, never what the participant is. (S)
- [ ] `lib/src/models.dart:579` `SessionOptions.memory`: A property doc should open with a noun phrase, not "Has the agent remember". (S)
- [ ] `lib/src/models.dart:720` `ForkOptions.responseId`: A property doc should open with a noun phrase; this one is an instruction and never says the value is a response's id. (S)
- [ ] `lib/src/models.dart:1045` `ScheduledTask.nextRunAt`: Says only when it is null, never that it is the time of the next run. (S)

### Avoid useless documentation

[Rule](../../STYLE_GUIDE.md#avoid-useless-documentation) · 8

- The doc only repeats the member's name and says nothing a reader could not guess. (S)
  - [ ] `lib/src/agent_event.dart:522` `ToolCall.id`
  - [ ] `lib/src/agent_session.dart:1555` `ToolApprovalRequest.id`
  - [ ] `lib/src/backend.dart:72` `StreamCredentials.user`
  - [ ] `lib/src/models.dart:164` `Session.createdAt`
  - [ ] `lib/src/models.dart:1023` `ScheduledTask.id`
  - [ ] `lib/src/models.dart:1070` `ScheduledTask.createdAt`
  - [ ] `lib/src/models.dart:1264` `ScheduledTaskRun.id`
  - [ ] `lib/src/router.dart:49` `SearchHit.url`

### Public docs describe the contract, not implementation

[Rule](../../STYLE_GUIDE.md#public-docs-describe-the-contract-not-implementation) · 9

- [ ] `lib/src/agent_session.dart:77` `AgentSession`: Describes the internal read loop, and points at it with "below", which means nothing on a dartdoc page. (S)
- [ ] `lib/src/conversation.dart:386` `Conversation`: The class doc argues the internal design (no network, testable, the socket around it) instead of the value's contract. (S)
- [ ] `lib/src/conversation.dart:1133` `Conversation.==`: The public doc of operator == lists private bookkeeping and links to the private _resumedAt. (S)
- [ ] `lib/src/errors.dart:189` `SocketClosedException.code`: Lists a frame over the size limit as a cause of code 0, but that ends with an UnreadableException, and leaves out the real one: a socket dropped for silence or a lost network. (S)
- [ ] `lib/src/live_value.dart:9` `LiveValue`: Tells how the Flutter packages adapt the class, which is a design note and not part of its contract. (S)
- [ ] `lib/src/models.dart:143` `Session.title`: Describes a single title as "the labels a person finds the conversation by". (S)
- [ ] `lib/src/models.dart:597` `SessionOptions.watch`: Says decide throws a StateError with watch false. It does not: approvals is always empty there, so decide returns before it checks for a socket. (S)
- [ ] `lib/src/tools.dart:319` `AgentTool.isCancelled`: Says a call is cancelled when the session loses its socket, but a dropped socket is opened again and running tools carry on; only a socket that stopped for good cancels them. (S)
- [ ] `lib/src/turn_message.dart:55` `TurnMessage.messages`: Refers to AIToolApprover, which exists nowhere in the repository. (S)

### Introduce terms before using them

[Rule](../../STYLE_GUIDE.md#introduce-terms-before-using-them) · 3

- [ ] `lib/src/models.dart:1055` `ScheduledTask.consecutiveFailures`: Refers to a run that failed with already_called without saying what that means; again on line 1122. (S)
- [ ] `lib/src/tools.dart:502` `ToolApproval`: "The install to address it to" uses a term the package defines nowhere. (S)
- [ ] `lib/src/turn_message.dart:8` `TurnMessage`: "A kept one" (a message of a conversation stored in Stream Chat) is never defined; conversation.dart line 269 uses it too. (S)

### Leave breadcrumbs in the comments

[Rule](../../STYLE_GUIDE.md#leave-breadcrumbs-in-the-comments) · 8

- [ ] `lib/src/agent_session.dart:80` `AgentSession`: Apps cannot construct it, but the class doc doesn't say it is obtained from Sessions.create, Sessions.attach or StreamAgents.chat. (S)
- [ ] `lib/src/agent_session.dart:1541` `ToolApprovalRequest`: Apps can construct only a preview of it, but the class doc doesn't say it is obtained from AgentSession.approvals. (S)
- [ ] `lib/src/router.dart:79` `SearchRouter`: Apps cannot construct it, but the class doc doesn't say it is obtained from StreamAgents.router. (S)
- [ ] `lib/src/scheduled_tasks.dart:13` `ScheduledTasks`: Apps cannot construct it, but the class doc doesn't say it is obtained from StreamAgents.scheduledTasks. (S)
- [ ] `lib/src/sessions.dart:30` `Sessions`: Apps cannot construct it, but the class doc doesn't say it is obtained from StreamAgents.sessions or Agent.sessions. (S)
- [ ] `lib/src/sessions.dart:269` `Responses`: Apps cannot construct it, but the class doc doesn't say it is obtained from AgentSession.responses or Sessions.responses. (S)
- [ ] `lib/src/stream_agents.dart:220` `Agent`: Apps cannot construct it, but the class doc doesn't say it is obtained from StreamAgents.agent. (S)
- [ ] `lib/src/turn_message.dart:13` `TurnMessage`: Apps cannot construct it, but the class doc doesn't say it is obtained from AgentSession.turnMessages. (S)

### Canonical terminology

[Rule](../../STYLE_GUIDE.md#canonical-terminology) · 6

- [ ] `lib/src/agent_event.dart:371` `AgentErrorContext.tool`: Says "invocation handling" where the rest of the API says call. (S)
- [ ] `lib/src/agent_event.dart:511` `ToolCall.new`: Says "tool invocation request" where the rest of the API says call. (S)
- [ ] `lib/src/device_watch.dart:56` `DeviceWatch.lost`: Says "Invoked with"; the guide prefers "Called with". (S)
- The typedef doc describes running a tool instead of starting with "Signature for". (S)
  - [ ] `lib/src/tools.dart:221` `ToolHandler`
  - [ ] `lib/src/tools.dart:225` `ToolOutputHandler`
  - [ ] `lib/src/tools.dart:228` `ToolPictureHandler`

### Provide sample code

[Rule](../../STYLE_GUIDE.md#provide-sample-code) · 7

- [ ] `lib/src/agent_session.dart:80` `AgentSession`: The central class of the package has no sample showing how to start, ask, follow and close a session. (S)
- The sample is indented by four spaces instead of being a fenced dart block. (S)
  - [ ] `lib/src/guests.dart:15` `GuestStore`
  - [ ] `lib/src/models.dart:778` `SessionFilter`
  - [ ] `lib/src/stream_agents.dart:19` `StreamAgents`
  - [ ] `lib/src/tools.dart:265` `AgentTool.withPictures`
  - [ ] `lib/src/tools.dart:328` `AgentTool.cancelled`
  - [ ] `lib/src/tools.dart:346` `AgentTool.typed`

### Dartdoc-specific requirements

[Rule](../../STYLE_GUIDE.md#dartdoc-specific-requirements) · 4

- [ ] `lib/src/command.dart:10` `Command`: AgentEvent is not in scope in this file, so the reference does not resolve. (S)
- [ ] `lib/src/conversation.dart:309` `ToolCallStep.id`: AgentSession is not in scope in this file, so the reference does not resolve; use backticks, as for approvals on the same line. (S)
- [ ] `lib/src/models.dart:539` `SessionOptions.startVoice`: AgentSession is not in scope in this file, so the reference does not resolve. (S)
- [ ] `lib/src/models.dart:667` `SessionMemory`: Backend is not in scope in this file, so the reference does not resolve. (S)

### Use asserts liberally to detect contract violations

[Rule](../../STYLE_GUIDE.md#use-asserts-liberally-to-detect-contract-violations) · 1

- [ ] `lib/src/models.dart:396` `Guest.new`: guestOf builds a Guest straight from the router's answer, so these asserts validate network data: an empty id or token crashes debug builds and passes silently in release. (S)

### Errors vs exceptions

[Rule](../../STYLE_GUIDE.md#errors-vs-exceptions) · 23

- [ ] `lib/src/agent_event.dart:547` `ToolCall.argumentValues`: Arguments that are not valid JSON, or not an object, become an empty map without a word, so a caller cannot tell a malformed call from one with no arguments; AgentSession then runs the tool with that fallback. (**breaking**, M)
- [ ] `lib/src/agent_session.dart:361` `AgentSession._connected`: The stream error handler takes no stack trace, so the failure published for the session has lost where it came from. (S)
- [ ] `lib/src/agent_session.dart:459` `AgentSession._readOnCall`: on Object swallows a TypeError or an error of the app's token provider as if the network were down, and reports nothing. (S)
- [ ] `lib/src/agent_session.dart:551` `AgentSession._reconnect`: An Error from the app's token provider is wrapped in a TransportException without its stack trace, so an app bug reads as "could not get through". (M)
- [ ] `lib/src/agent_session.dart:587` `AgentSession._stillGoing`: An Error from the app's token provider is published as a TransportException and its stack trace is dropped, as in _reconnect. (S)
- [ ] `lib/src/agent_session.dart:669` `AgentSession._askAgain`: Any error of asking the question again, a bug in the app's token provider included, is discarded without a report. (S)
- [ ] `lib/src/agent_session.dart:1272` `AgentSession._show`: Every error of the camera handler, a bug included, is swallowed and told to the model as "nothing recent"; neither the error nor its stack trace is reported. (S)
- [ ] `lib/src/agent_session.dart:1318` `AgentSession._run`: The tool runs on argumentValues, which is an empty map when the arguments could not be decoded, so a fallback value drives a side effect. A malformed call should be answered with an error instead of running the tool. (**breaking**, M)
- [ ] `lib/src/agent_session.dart:1326` `AgentSession._run`: A bare catch around the app's tool turns any bug in it into a message for the model and drops the stack trace; the app gets only the error through onToolError, and nothing at all when that is unset. (M)
- [ ] `lib/src/audio_notes.dart:74` `AudioNotes.fromBytes`: A malformed mimeType argument is never valid, so it is an ArgumentError rather than a ConfigurationException. (**breaking**, S)
- [ ] `lib/src/backend.dart:760` `Backend._requirePath`: An id that is empty, "." or ".." is never valid, which is caller misuse and calls for an ArgumentError, not an AgentsException. (**breaking**, S)
- [ ] `lib/src/backend.dart:775` `Backend._requireStreamIdentity`: Asking for Stream credentials before setUser is a call in the wrong order: it throws a ConfigurationException here and a StateError for the same mistake in _token (line 605). (**breaking**, S)
- [ ] `lib/src/errors.dart:27` `AgentsException.reporting`: Turns every unknown object, an app's StateError or TypeError included, into a TransportException ("could not get through") and has no parameter for the stack trace, so every caller loses it. (M)
- [ ] `lib/src/guests.dart:209` `readGuest`: A stored guest that cannot be read, here or at the null return on line 193, is dropped without a report, and the fallback mints a new guest that overwrites the stored one and loses its conversations. (M)
- [ ] `lib/src/models.dart:536` `SessionOptions.configId`: Naming both agent and configId is documented as always refused, but nothing here checks it: the request is sent and the router says no instead of an ArgumentError before sending. (**breaking**, S)
- [ ] `lib/src/sessions.dart:185` `Sessions._open`: A throwing defaultTimezone or deviceTimezone is swallowed as "no timezone", so a bug in the app's callback shows only as an agent reading dates in the wrong zone. (S)
- [ ] `lib/src/sessions.dart:214` `Sessions._open`: A failed close after a failed start is swallowed unreported, although it leaves an agent running with nobody on it. (S)
- [ ] `lib/src/socket.dart:65` `SessionSocket.open`: The original exception and its stack trace are replaced by a RefusedUpgrade holding only text. (S)
- [ ] `lib/src/socket.dart:71` `SessionSocket.open`: The cause becomes a String and the stack trace is lost, while TransportException.cause is documented as the socket's own error. (**breaking**, S)
- [ ] `lib/src/socket.dart:177` `SessionSocket._take`: A frame that is not JSON or has no type is skipped silently; dropped input has to be reported. (M)
- [ ] `lib/src/tools.dart:17` `ToolArguments.string`: An argument the model left out or mistyped can happen to a correct app at runtime, yet it is raised as an ArgumentError, the type for caller misuse. The same holds for every reader of ToolArguments (lines 17 to 88). (**breaking**, M)
- [ ] `lib/src/tools.dart:432` `toolFailure`: An exception thrown by the app's own onToolError is swallowed and replaced with "&lt;tool> failed"; the app never learns that its callback is broken. (S)
- [ ] `lib/src/wire.dart:165` `HttpWire._sendOnce`: On a timeout the cause is a String instead of the TimeoutException, while TransportException.cause is documented as the HTTP client's error. (**breaking**, S)

### Avoid `if` chains or `?:` with enum values

[Rule](../../STYLE_GUIDE.md#avoid-if-chains-or--with-enum-values) · 4

- [ ] `lib/src/agent_session.dart:1371` `AgentSession._deliver`: Three ifs in a row over _phase decide what happens to a result; an exhaustive switch would catch a new phase. (S)
- [ ] `lib/src/device_watch.dart:92` `DeviceWatch._on`: The wildcard on the sealed DeviceSignal reads any signal added later as "the device moved to another network". (S)
- [ ] `lib/src/device_watch.dart:94` `DeviceWatch._on`: default on the Decision enum turns off the exhaustiveness check: none and wake can be named instead. (S)
- [ ] `lib/src/recovery.dart:248` `Recovery.letsGo`: Compares the enum with == and \|\| instead of an exhaustive switch. (S)

### Prefer explicit types on public APIs, avoid `dynamic`

[Rule](../../STYLE_GUIDE.md#prefer-explicit-types-on-public-apis-avoid-dynamic) · 2

- [ ] `lib/src/conversation.dart:15` `Speaker.agent`: The inferred type is AgentSpeaker, the implementing class, instead of Speaker, the type its consumers accept. (**breaking**, S)
- [ ] `lib/src/conversation.dart:333` `ConversationState.idle`: The inferred type is the subclass Idle instead of ConversationState; the same for listening, responding and ended (lines 336, 339, 342). (**breaking**, S)

### Guidelines for `extension`s

[Rule](../../STYLE_GUIDE.md#guidelines-for-extensions) · 2

- [ ] `lib/src/conversation.dart:1147` `TurnUI._isBase`: A private extension on a class declared in the same file; a private getter on TurnUI would do. (S)
- [ ] `lib/src/turn_message.dart:193` `TurnMessages`: A public extension on AgentSession, a class of this package that already imports TurnMessage; a regular member would do. (**breaking**, S)

### Dot shorthands

[Rule](../../STYLE_GUIDE.md#dot-shorthands) · 1

- [ ] `lib/src/conversation.dart:590` `Conversation.apply`: Named arguments spell out a type that is obvious: ConversationState on lines 590, 737 and 825, Speaker on lines 587, 964, 981 and 1071. (S)

### Common boilerplates for `operator ==` and `hashCode`

[Rule](../../STYLE_GUIDE.md#common-boilerplates-for-operator--and-hashcode) · 3

- [ ] `lib/src/agent_event.dart:213` `AgentEvent`: An immutable model with a const constructor but no equality. (S)
- [ ] `lib/src/agent_session.dart:1541` `ToolApprovalRequest`: Marked @immutable and published in a LiveValue, which skips equal values, but it has no equality. (S)
- [ ] `lib/src/models.dart:948` `ListPage`: An immutable model with a const constructor but no equality, unlike every other model in the file. (S)

### Override `toString` on debuggable objects

[Rule](../../STYLE_GUIDE.md#override-tostring-on-debuggable-objects) · 17

- Has no toString, so it reads as "Instance of" in logs and test failures. (S)
  - [ ] `lib/src/agent_event.dart:10` `Participant`
  - [ ] `lib/src/conversation.dart:27` `ParticipantSpeaker`
  - [ ] `lib/src/conversation.dart:346` `Idle, Listening, Responding, Ended`
  - [ ] `lib/src/conversation.dart:391` `Conversation`
  - [ ] `lib/src/models.dart:948` `ListPage`
  - [ ] `lib/src/models.dart:1141` `ScheduledTaskSchedule`
  - [ ] `lib/src/models.dart:1196` `ScheduledTaskNextAt, ScheduledTaskNextAfter`
  - [ ] `lib/src/models.dart:1228` `ScheduledTaskQuietHours`
- [ ] `lib/src/audio_notes.dart:29` `AgentAudio.toString`: Prints the URL, which for a voice note is the recording itself as a data URI of up to 8 MiB. (S)
- [ ] `lib/src/conversation.dart:231` `Turn.toString`: Prints the turn's whole text, which on a participant's turn is what a person wrote. (S)
- Prints the name and the custom data of the person. (S)
  - [ ] `lib/src/models.dart:429` `Guest.toString`
  - [ ] `lib/src/models.dart:460` `GuestOptions.toString`
- [ ] `lib/src/models.dart:485` `AgentImage.toString`: Prints the URL, which for a photo is the picture itself as a data URI. (S)
- Prints the conversation's title, which a person may have written. (S)
  - [ ] `lib/src/models.dart:663` `SessionOptions.toString`
  - [ ] `lib/src/models.dart:769` `ForkOptions.toString`
- [ ] `lib/src/tools.dart:495` `ToolOutput.toString`: Prints the tool's whole output and its pictures as data URIs. (S)
- [ ] `lib/src/turn_message.dart:189` `TurnMessage.toString`: Prints the message's whole text, which can be what a person wrote. (S)

### Be explicit about `dispose()` and the object lifecycle

[Rule](../../STYLE_GUIDE.md#be-explicit-about-dispose-and-the-object-lifecycle) · 3

- [ ] `example/example.dart:32` `main`: The session is closed only on the success path; if asking or the stream throws, it keeps running on the router. (S)
- [ ] `lib/src/agent_session.dart:80` `AgentSession`: Holds a socket, a subscription and timers, but the class doc doesn't say who has to call close or detach. (S)
- [ ] `lib/src/stream_agents.dart:208` `StreamAgents.dispose`: Leaves sessions still following a conversation running, with their sockets, timers and reconnect loops, although Backend tracks them; "Sessions close on their own" on close (line 203) suggests otherwise. (**breaking**, M)

### Prefer early returns

[Rule](../../STYLE_GUIDE.md#prefer-early-returns) · 6

- [ ] `lib/src/agent_session.dart:529` `AgentSession._reconnect`: A nested conditional clamps the wait over five lines instead of a helper with early returns. (S)
- [ ] `lib/src/agent_session.dart:1268` `AgentSession._show`: pictures is a shared variable set in the try and again in the catch, then processed; a helper that returns the list would do. (S)
- [ ] `lib/src/conversation.dart:689` `Conversation.apply`: owing is assigned in four branches and processed after them; a helper that returns from each branch fits the rule. (S)
- [ ] `lib/src/conversation.dart:858` `Conversation._resting`: A nested conditional over separate checks, wrapped over five lines, instead of one early return per check. (S)
- [ ] `lib/src/sessions.dart:180` `Sessions._open`: timezone is reassigned across an if, a try and a catch before it is used; a helper that returns the zone would do. (S)
- [ ] `lib/src/tools.dart:429` `toolFailure`: formatted is set in the try and again in the catch, then processed after both. (S)

### Reactive state

[Rule](../../STYLE_GUIDE.md#reactive-state) · 2

- [ ] `lib/src/agent_session.dart:98` `AgentSession.session`: The session changes with update, pin, startVoice and stopVoice, but is a plain getter, as is title: nothing tells a listener, and there is no LiveValue for it. (**breaking**, M)
- [ ] `lib/src/backend.dart:257` `Backend.user`: The user is state with a current value that changes with setUser and clearUser, but it is a plain getter with no LiveValue to observe. (**breaking**, M)

### Make each test entirely self-contained

[Rule](../../STYLE_GUIDE.md#make-each-test-entirely-self-contained) · 6

- [ ] `test/client_test.dart:39`: `late` `router` and `agents` at the top of main are shared by every test and filled in setUp; use a local helper with addTearDown. (M)
- [ ] `test/keyed_router_posture_test.dart:35` `agents`: `late agents` is shared and filled in setUp; use a local helper with addTearDown. (S)
- [ ] `test/live_test.dart:28` `agents`: `late agents` is shared by every test and filled in setUp. (S)
- [ ] `test/live_test.dart:29` `opened`: The `opened` list collects sessions across tests and is cleared in tearDown; register each session with addTearDown instead. (S)
- [ ] `test/posture_test.dart:25`: `late router` and `agents` are filled in setUp for a single test; create them in the test. (S)
- [ ] `test/recovery_test.dart:8` `now`: `late Duration now` is shared by the tests in the group and reassigned by fresh(). (S)

### Prefer more test files, avoid long test files

[Rule](../../STYLE_GUIDE.md#prefer-more-test-files-avoid-long-test-files) · 3

- [ ] `test/client_test.dart:1`: 2,750 lines covering unrelated features. Split into backend_auth_test, token_renewal_test, router_errors_test, session_create_test, session_manage_test, session_query_test, responses_test, guest_user_test, guest_renewal_test, forget_guest_test, search_router_test, scheduled_tasks_test, audio_notes_test and value_equality_test. (L)
- [ ] `test/conversation_test.dart:1`: 1,700 lines covering many features. Split into conversation_replies_test, conversation_failures_test, typed_echo_test, delegated_skills_test, reasoning_steps_test, tool_steps_test, openui_turns_test, resume_test and agent_event_test. (L)
- [ ] `test/session_test.dart:1`: 3,770 lines covering many features. Split into session_open_test, question_rollback_test, session_events_test, session_lifecycle_test, client_tools_test, tool_cancellation_test, tool_approvals_test, shown_tool_calls_test, dynamic_tools_test, camera_frames_test, reconnect_test, healthcheck_test, ask_again_test, sign_out_test, device_signals_test, on_call_test and unstarted_session_test. (L)

### Test through the public API

[Rule](../../STYLE_GUIDE.md#test-through-the-public-api) · 10

- [ ] `test/browser_test.dart:4`: Imports lib/src/backend.dart although Backend is exported by the main library. (S)
- [ ] `test/client_test.dart:7`: Imports lib/src/backend.dart for expireBackendToken and streamClient; token expiry can be driven by a 401 from the test router. (M)
- [ ] `test/client_test.dart:8`: Imports lib/src/generated/api.dart to build api.GuestUser values for the internal Guests test. (S)
- [ ] `test/client_test.dart:9`: Imports lib/src/guests.dart to test Guests.renewing and retainedRenewalCount directly instead of through guestUser. (M)
- [ ] `test/recovery_test.dart:3`: Imports lib/src/recovery.dart and tests the Recovery state machine and Decision directly; device signals driven through AgentSession show the same behavior. (L)
- [ ] `test/region_test.dart:4`: Imports lib/src/wire.dart to drive HttpWire; a StreamAgents call with the same httpClient sends the same requests. (M)
- [ ] `test/session_test.dart:9`: Imports lib/src to override routerHangsUpTimeout and reach Reconnection; test through exports or an internal.dart contract. (M)
- [ ] `test/session_test.dart:10`: Imports generated api and lib/src/wire.dart to build Sessions over an HttpWire with a short time limit by hand. (M)
- [ ] `test/session_test.dart:11`: Imports lib/src/recovery.dart to override the global handoverWindow. (S)
- [ ] `test/session_test.dart:12`: Imports lib/src/socket.dart to override the global shortestHealthcheckInterval. (S)

### Avoid abbreviations

[Rule](../../STYLE_GUIDE.md#avoid-abbreviations) · 6

- [ ] `lib/src/backend.dart:356` `Backend.wsProtocol`: ws for WebSocket, also in wsAuthPrefix on line 360. (S)
- [ ] `lib/src/backend.dart:365` `Backend.unsignedToken`: b64 names a local function that encodes without padding; spell out what it does. (S)
- [ ] `lib/src/conversation.dart:1162` `_openUIIdent`: Ident for identifier, here and in byIdent and ident down to line 1305. (S)
- [ ] `lib/src/conversation.dart:1226` `_splitOpenUIStatements`: stmts and ch (line 1250) for statements and character. (S)
- [ ] `lib/src/conversation.dart:1291` `_parseOpenUIAssignment`: rhs, stmt and prev (line 1294) for right-hand side, statement and previous. (S)
- [ ] `lib/src/tools.dart:96` `ToolParam`: Param is short for parameter in a public type name, beside AgentTool.parameters. Check the name against the other Agents SDKs before changing it. (**breaking**, M)

### Naming rules for callbacks and typedefs

[Rule](../../STYLE_GUIDE.md#naming-rules-for-callbacks-and-typedefs) · 3

- [ ] `lib/src/conversation.dart:521` `Conversation.onCall`: A method named onFoo that is not a callback: it returns a copy of the conversation with isOnCall set. (S)
- [ ] `lib/src/conversation.dart:529` `Conversation.onCallAnswering`: A method named onFoo that is not a callback; it returns a bool and does not read as a check either. (S)
- [ ] `lib/src/recovery.dart:33` `NetworkAvailable.onCall`: A bool property named onFoo, a form reserved for function types; the public API calls the same thing isOnCall. (S)

### Avoid double negatives in APIs

[Rule](../../STYLE_GUIDE.md#avoid-double-negatives-in-apis) · 6

- [ ] `lib/src/agent_event.dart:531` `ToolCall.run`: A bool named with a bare verb does not read as a check, and it clashes with AgentTool.run, which is a function. (**breaking**, S)
- [ ] `lib/src/agent_event.dart:534` `ToolCall.approved`: A bool that does not read as a check, unlike isFinished or isDone in the same package. (**breaking**, S)
- [ ] `lib/src/backend.dart:248` `Backend.anonymous`: An internal bool getter that does not read as a check; isAnonymous would. (S)
- [ ] `lib/src/guests.dart:114` `Guests.holds`: A bool method that does not read as a check with is, has, can or should. (S)
- [ ] `lib/src/models.dart:746` `ForkOptions.withoutHistory`: A negative boolean: convert.dart has to turn true into messages: false. A positive name such as includeHistory, defaulting to true, reads straight. (**breaking**, S)
- [ ] `lib/src/recovery.dart:247` `Recovery.letsGo`: A bool method named as an action; letsGoOnOpening (line 252) and mayTry (line 256) also lack is, has, can or should. (S)

### Minimize inline comments

[Rule](../../STYLE_GUIDE.md#minimize-inline-comments) · 2

- The comment restates the check below it. (S)
  - [ ] `lib/src/agent_session.dart:312` `AgentSession._start`
  - [ ] `lib/src/socket.dart:74` `SessionSocket.open`

### Order other class members in a way that makes sense

[Rule](../../STYLE_GUIDE.md#order-other-class-members-in-a-way-that-makes-sense) · 3

- [ ] `lib/src/agent_session.dart:95` `AgentSession`: Getters, a late field, a mutable property and private state alternate over lines 95 to 216 instead of being grouped. (S)
- [ ] `lib/src/backend.dart:356` `Backend`: Static constants and a static helper sit between instance methods, and fields are split around methods and getters. (S)
- [ ] `lib/src/errors.dart:56` `RouterException`: The message getter sits between the final fields set by the constructor. (S)

### Use braces for long function bodies

[Rule](../../STYLE_GUIDE.md#use-braces-for-long-function-bodies) · 14

- [ ] `lib/src/agent_event.dart:267`: Expression bodies wrap over several lines where the guide asks for a block: bodies of getters such as error, toolCall and toolCallState. (S)
- [ ] `lib/src/agent_session.dart:1426`: Expression bodies wrap over several lines where the guide asks for a block: _resuming, on, declineLogin and _computeTurnMessages. (S)
- [ ] `lib/src/backend.dart:285`: Expression bodies wrap over several lines where the guide asks for a block: setGuest, _letGo and _join. (S)
- [ ] `lib/src/command.dart:68`: Expression bodies wrap over several lines where the guide asks for a block: the toJson methods and _parts. (S)
- [ ] `lib/src/conversation.dart:501`: Expression bodies wrap over several lines where the guide asks for a block: withoutTurn, _resting, _callsOf, _isCalling, _ended and _cutOff. (M)
- [ ] `lib/src/convert.dart:13`: Expression bodies wrap over several lines where the guide asks for a block: every converter, up to 31 lines long. (M)
- [ ] `lib/src/errors.dart:93`: Expression bodies wrap over several lines where the guide asks for a block: RouterException.toString, _words and the message getters. (S)
- [ ] `lib/src/guests.dart:216`: Expression bodies wrap over several lines where the guide asks for a block: writeGuest. (S)
- [ ] `lib/src/models.dart:816`: Expression bodies wrap over several lines where the guide asks for a block: the toJson methods of the filters and the longer toString methods. (S)
- [ ] `lib/src/scheduled_tasks.dart:64`: Expression bodies wrap over several lines where the guide asks for a block: update, get, pause and resume. (S)
- [ ] `lib/src/sessions.dart:107`: Expression bodies wrap over several lines where the guide asks for a block: update, addSessionTools, _startedNothing and _requestId. (S)
- [ ] `lib/src/stream_agents.dart:115`: Expression bodies wrap over several lines where the guide asks for a block: setUser, router and guestUser. (S)
- [ ] `lib/src/tools.dart:197`: Expression bodies wrap over several lines where the guide asks for a block: the ToolArguments readers, toSchema, typed and typedWithPictures. (M)
- [ ] `lib/src/turn_message.dart:158`: Expression bodies wrap over several lines where the guide asks for a block: _status, _approval and turnMessages. (S)

### Name tests based on the behavior being tested

[Rule](../../TESTING.md#name-tests-based-on-the-behavior-being-tested) · 11

- [ ] `test/client_test.dart:2271`: The name is a list of types and features, not a behavior, and the test sits in the ScheduledTasks group although none of it is about scheduled tasks. (M)
- [ ] `test/conversation_test.dart:1590`: The name starts with a type and joins two unrelated behaviors instead of saying what is expected. (S)
- [ ] `test/recovery_test.dart:15`: "initial, offline, and network-switch transitions" names a topic, not an expected behavior. (S)
- [ ] `test/recovery_test.dart:43`: "cellular settle rules across ..." lists situations without saying what is expected. (S)
- [ ] `test/recovery_test.dart:87`: "app foreground, background, and grace period transitions" names a topic. (S)
- [ ] `test/recovery_test.dart:125`: "combined network and lifecycle interactions" says nothing about what should happen. (S)
- [ ] `test/recovery_test.dart:157`: "pause and untilMayTry wake-up and cancellation mechanics" names methods, not behavior. (S)
- [ ] `test/session_test.dart:704`: The name lists operations ("supports close, delete, update, pin, voice toggle, and fork") without saying what is expected of them. (S)
- [ ] `test/session_test.dart:3442`: The name lists members ("supports defaultTimezone, onToolError, ...") instead of a behavior. (S)
- [ ] `test/stream_clients_test.dart:447`: The name lists types and four unrelated behaviors. (S)
- [ ] `test/tools_test.dart:60`: "supports value equality" does not say which values are equal or unequal. (S)

### One behavior per test

[Rule](../../TESTING.md#one-behavior-per-test) · 91

- [ ] `test/client_test.dart:54`: One test checks the package version, default and region URLs, missing auth, customer-id headers, socket URIs and HTTP client ownership. (M)
- [ ] `test/client_test.dart:188`: One test checks empty path ids, refused redirects and the 16 MiB response cap. (M)
- [ ] `test/client_test.dart:237`: One test checks token caching across requests, switching user and retrying a failed token provider. (M)
- [ ] `test/client_test.dart:297`: One test runs five separate 401 renewal scenarios, each with its own router. (M)
- [ ] `test/client_test.dart:416`: One test checks unreadable JSON, a dozen error envelopes, unreachable host, TLS failure and an invalid header. (M)
- [ ] `test/client_test.dart:572`: One test checks session options, memory, incognito, returnUrl, configId and tool declarations. (M)
- [ ] `test/client_test.dart:730`: One test checks watched tools, unwatched sessions and voice start and stop. (M)
- [ ] `test/client_test.dart:836`: One test checks pin, update, stop, delete, path encoding, fork and unknown enum values. (M)
- [ ] `test/client_test.dart:904`: One test checks deferred attach and attach refused by the router. (M)
- [ ] `test/client_test.dart:936`: One test checks agent scoping, a table of filters and every sort combination. (M)
- [ ] `test/client_test.dart:1080`: One test checks cursor paging and pinnedAt parsing. (M)
- [ ] `test/client_test.dart:1117`: One test checks an empty search, a scoped search and text beside $or. (M)
- [ ] `test/client_test.dart:1172`: One test checks images, reasoning options and uiAction on a new response. (M)
- [ ] `test/client_test.dart:1251`: One test checks turn listing, unknown statuses, item paging and unknown item kinds. (M)
- [ ] `test/client_test.dart:1324`: One test checks empty response ids and rewind success and refusal. (M)
- [ ] `test/client_test.dart:1374`: One test checks minting, reuse, stored-record validation, unmodifiable maps and auth headers. (M)
- [ ] `test/client_test.dart:1506`: One test runs six separate guest renewal scenarios. (M)
- [ ] `test/client_test.dart:1678`: One test runs five separate forgetGuest scenarios. (M)
- [ ] `test/client_test.dart:1810`: One test runs five separate scenarios about renewals after sign-out, user switches and failing stores. (M)
- [ ] `test/client_test.dart:1962`: One test checks the anonymous-disallowed 401 and 429 Retry-After parsing. (M)
- [ ] `test/client_test.dart:2043`: One test checks task parsing, invalid fields and list query filters. (M)
- [ ] `test/client_test.dart:2153`: One test checks update, pause, resume, delete and run paging. (M)
- [ ] `test/client_test.dart:2271`: One test covers filter equality, AudioNotes, audio responses, guest renewal bookkeeping, client constructor rules and equality of about 20 types. (M)
- [ ] `test/conversation_test.dart:73`: One test checks delta streaming, unknown events, unseen turns and empty final text. (M)
- [ ] `test/conversation_test.dart:124`: One test checks ending on leave, failure fields, equality and when a failure is cleared. (M)
- [ ] `test/conversation_test.dart:211`: One test checks completion, pending work, interruption and prompt-injection refusals. (M)
- [ ] `test/conversation_test.dart:288`: One test checks heard turns, echo deduplication in many orders and turn retraction. (M)
- [ ] `test/conversation_test.dart:455`: One test checks verbatim lines, interruptions before and after speech and the speaking notification. (M)
- [ ] `test/conversation_test.dart:518`: One test checks concurrent skills, pending work and owed versus quiet settlements. (M)
- [ ] `test/conversation_test.dart:612`: One test checks skills against interruption, speech, echoes, ended state and LiveValueController. (M)
- [ ] `test/conversation_test.dart:725`: One test checks reasoning timing across text, tools, UI, empty deltas and unseen turns. (M)
- [ ] `test/conversation_test.dart:806`: One test checks step order, legacy frames, unseen turns and id collisions. (M)
- [ ] `test/conversation_test.dart:945`: One test checks patching, line gating, multiline statements, interruption and customData. (M)
- [ ] `test/conversation_test.dart:1101`: One test checks a dozen separate patch-base scenarios. (M)
- [ ] `test/conversation_test.dart:1309`: One test checks settled and unnamed replies and lost skills. (M)
- [ ] `test/conversation_test.dart:1345`: One test checks six ways a reply with work to come stays open or ends. (M)
- [ ] `test/conversation_test.dart:1429`: One test checks the isOnCall flag and which replies end when voice stops. (M)
- [ ] `test/conversation_test.dart:1458`: One test checks malformed payloads, event kinds, unknown values and duration edge cases. (M)
- [ ] `test/conversation_test.dart:1501`: One test checks tool arguments, connector authorization URLs and error context constants. (M)
- [ ] `test/conversation_test.dart:1590`: One test checks ToolCallState equality, Conversation equality and repeated OpenUI patches. (M)
- [ ] `test/keyed_router_posture_test.dart:70`: The test has no assertion; it passes as long as query() does not throw, which the name does not make visible in the code. (S)
- [ ] `test/live_value_test.dart:8`: One test checks replay, dedupe, fan-out, cancel mid-dispatch, pause and close. (M)
- [ ] `test/recovery_test.dart:15`: One test checks first readings, loss, return and network switches. (M)
- [ ] `test/recovery_test.dart:43`: One test checks five separate cellular scenarios. (M)
- [ ] `test/recovery_test.dart:87`: One test checks watching, background, grace and foreground. (M)
- [ ] `test/recovery_test.dart:125`: One test runs two separate combined scenarios. (M)
- [ ] `test/recovery_test.dart:157`: One test checks untilMayTry and four behaviors of pause. (M)
- [ ] `test/session_test.dart:57`: One test checks the socket query in customer-id mode, API-key mode and for voice with watch: false. (M)
- [ ] `test/session_test.dart:112`: One test checks optimistic turns, request ids and six kinds of failure that keep the turn. (M)
- [ ] `test/session_test.dart:241`: One test runs about a dozen separate rollback scenarios for a failed question. (M)
- [ ] `test/session_test.dart:497`: One test checks transcript folding, on() handlers, tool call state and slow-reader backpressure. (M)
- [ ] `test/session_test.dart:649`: One test checks interrupt, two kinds of router-ended session and the oversized frame limit. (M)
- [ ] `test/session_test.dart:703`: One test checks update, pin, voice, fork, close, delete and five ways /stop can go. (M)
- [ ] `test/session_test.dart:859`: One test checks untyped, typed and picture tools, argument validation and request ids. (M)
- [ ] `test/session_test.dart:1101`: One test checks cancellation from tool_cancel, close, detach and socket loss. (M)
- [ ] `test/session_test.dart:1199`: One test checks per-call cancellation and a call arriving during close. (M)
- [ ] `test/session_test.dart:1334`: One test checks allow, picture allow, decline, router cancel and declineLogin. (M)
- [ ] `test/session_test.dart:1463`: One test checks the waiting step, the cancelled step, the allowed step and close while waiting. (M)
- [ ] `test/session_test.dart:1533`: One test checks refused authors, an empty agentId and allowed and declined shown calls. (M)
- [ ] `test/session_test.dart:1631`: One test checks server-owned tools, missing arguments, deduplication and approvals across reconnect. (M)
- [ ] `test/session_test.dart:1830`: One test checks addTools, removeTool and re-adding a freed name. (M)
- [ ] `test/session_test.dart:1865`: One test checks refusal of a new name, ordering of concurrent adds and refusal of an owned name. (M)
- [ ] `test/session_test.dart:1903`: One test checks several unsettled add and remove scenarios. (M)
- [ ] `test/session_test.dart:2132`: One test checks empty capture, camera error, run: false, cancel, close and a missing handler. (M)
- [ ] `test/session_test.dart:2232`: One test checks reconnect on drops and close codes for text sessions and calls. (M)
- [ ] `test/session_test.dart:2359`: One test checks the healthcheck watchdog, interval clamping and silence without healthchecks. (M)
- [ ] `test/session_test.dart:2408`: One test checks backoff growth, backoff reset and endless retry. (M)
- [ ] `test/session_test.dart:2475`: One test checks re-asking, its expiry window and two close() waits. (M)
- [ ] `test/session_test.dart:2566`: One test checks tool result replay, commands sent while away and three acknowledging frames. (M)
- [ ] `test/session_test.dart:2644`: One test checks token redial, session lookup outcomes and token provider errors. (M)
- [ ] `test/session_test.dart:2756`: One test checks sign-out, sign-out while reconnecting, user switch and first sign-in. (M)
- [ ] `test/session_test.dart:2831`: One test checks a refused first socket, a failing token provider and close() with a hanging provider. (M)
- [ ] `test/session_test.dart:2936`: One test checks close() and detach() in five different socket states. (M)
- [ ] `test/session_test.dart:3042`: One test checks network loss and recovery, moving to cellular and a handover after an outage. (M)
- [ ] `test/session_test.dart:3096`: One test checks background grace, sessions on a call and retrying start(). (M)
- [ ] `test/session_test.dart:3175`: One test checks voice requests made here and voice stopped during a lossy resume. (M)
- [ ] `test/session_test.dart:3234`: One test checks idempotent start, close and detach before start, refusal recovery and token caching. (M)
- [ ] `test/session_test.dart:3331`: One test checks token redial, user change during the token fetch and close during refresh. (M)
- [ ] `test/session_test.dart:3442`: One test checks default timezone, onToolError, typedWithPictures, forwarding getters and turnMessagesLive. (M)
- [ ] `test/stream_clients_test.dart:47`: One test checks sharing one client per kind and retrying a failed open. (M)
- [ ] `test/stream_clients_test.dart:82`: One test checks missing configuration, customer id, profile fields, guests and clearUser. (M)
- [ ] `test/stream_clients_test.dart:139`: One test checks same-user token, user switch, sign-out and forgetGuest. (M)
- [ ] `test/stream_clients_test.dart:208`: One test checks token caching, the renewer and concurrent refresh. (M)
- [ ] `test/stream_clients_test.dart:250`: One test checks a given client without a key and across user changes and close. (M)
- [ ] `test/stream_clients_test.dart:291`: One test checks six separate user-transition races. (M)
- [ ] `test/stream_clients_test.dart:447`: One test checks constructor asserts, equality, redacted toString and disconnect(). (M)
- [ ] `test/tools_test.dart:118`: One test checks the parameter schema, the approval title and running the handler. (S)
- [ ] `test/tools_test.dart:162`: One test checks withPictures and typed tools one after the other. (S)
- [ ] `test/turn_message_test.dart:60`: One test checks generating state, merging turns into a message and asking over a reply. (M)
- [ ] `test/turn_message_test.dart:127`: One test checks running, declined, failed, stopped and unknown call payloads. (M)
- [ ] `test/turn_message_test.dart:179`: One test checks customData and several equality cases. (M)

### Only include relevant details in a test

[Rule](../../TESTING.md#only-include-relevant-details-in-a-test) · 1

- [ ] `test/session_test.dart:148`: The local `checkStays` helper builds three different client setups behind nullable flags, so what each call exercises is hard to see. (M)

### `group` is for shared preconditions, not for organizing a file

[Rule](../../TESTING.md#group-is-for-shared-preconditions-not-for-organizing-a-file) · 25

- [ ] `test/client_test.dart:52`: `group('Backend')` organizes the file by class or method, not by a shared precondition. (S)
- [ ] `test/client_test.dart:570`: `group('Sessions')` organizes the file by class or method, not by a shared precondition. (S)
- [ ] `test/client_test.dart:1170`: `group('Responses')` organizes the file by class or method, not by a shared precondition. (S)
- [ ] `test/client_test.dart:1363`: `group('StreamAgents.guestUser')` organizes the file by class or method, not by a shared precondition. (S)
- [ ] `test/client_test.dart:2012`: `group('SearchRouter')` organizes the file by class or method, not by a shared precondition. (S)
- [ ] `test/client_test.dart:2039`: `group('ScheduledTasks')` organizes the file by class or method, not by a shared precondition. (S)
- [ ] `test/conversation_test.dart:72`: `group('Conversation')` is named after the class. (S)
- [ ] `test/conversation_test.dart:1457`: `group('AgentEvent')` is named after the class. (S)
- [ ] `test/live_value_test.dart:7`: `group('LiveValueController')` is named after the class. (S)
- [ ] `test/recovery_test.dart:7` `Recovery`: `group('Recovery')` is named after the class. (S)
- [ ] `test/session_test.dart:54`: `group('AgentSession')` wraps the whole file in a group named after the class. (S)
- [ ] `test/session_test.dart:55`: Nested group organizes the file by feature, not by a shared precondition. (S)
- [ ] `test/session_test.dart:858`: `group('client tools')` organizes the file by feature; it belongs in its own file. (S)
- [ ] `test/session_test.dart:1293`: `group('tool approvals and login decline')` organizes the file by feature. (S)
- [ ] `test/session_test.dart:1787`: `group('dynamic tools')` organizes the file by feature. (S)
- [ ] `test/session_test.dart:1993`: `group('camera frame requests')` organizes the file by feature. (S)
- [ ] `test/session_test.dart:2231`: `group('socket drops, reconnect, gap recovery, and healthchecks')` organizes the file by feature. (S)
- [ ] `test/session_test.dart:2643`: `group('token renewal, refusal, close races, and sign-out')` organizes the file by feature. (S)
- [ ] `test/session_test.dart:3028`: `group('device signals integration')` organizes the file by feature. (S)
- [ ] `test/session_test.dart:3170`: `group('isOnCall')` is named after a member. (S)
- [ ] `test/stream_clients_test.dart:45`: `group('Stream clients')` wraps the whole file by feature, not by a shared precondition. (S)
- [ ] `test/tools_test.dart:5`: `group('ToolParam')` is named after the class. (S)
- [ ] `test/tools_test.dart:71`: `group('ToolArguments')` is named after the class. (S)
- [ ] `test/tools_test.dart:117`: `group('AgentTool')` is named after the class. (S)
- [ ] `test/turn_message_test.dart:8`: `group('TurnMessage')` is named after the class. (S)

## Found by script

### Private members documented with `///`. Use `//`.

[Private members use `//`, not `///`](../../STYLE_GUIDE.md#private-members-use--not-) · 194 · breaking: no

- [ ] `lib/src/agent_event.dart`: `_longestMilliseconds` (689)
- [ ] `lib/src/agent_session.dart`: `_bufferedEvents` (23), `_resumable` (68), `_routerRestarting` (71), `AgentSession._watch` (126), `AgentSession._tools` (130), `AgentSession._unsettled` (133), `AgentSession._changingTools` (138), `AgentSession._running` (148), `AgentSession._cancelled` (152), `AgentSession._answered` (155), `AgentSession._allowedShown` (159), `AgentSession._phase` (168), `AgentSession._cursor` (176), `AgentSession._awaiting` (179), `AgentSession._askingAgain` (182), `AgentSession._kept` (185), `AgentSession._dropped` (189), `AgentSession._reconnecting` (193), `AgentSession._hungUp` (196), `AgentSession._retryWait` (199), `AgentSession._openedAt` (202), `AgentSession._released` (207), `AgentSession._stopped` (211), `AgentSession._recovery` (214), `AgentSession._connected` (348), `AgentSession._open` (375), `AgentSession._read` (419), `AgentSession._readOnCall` (445), `AgentSession._dropping` (468), `AgentSession._reconnect` (491), `AgentSession._stillGoing` (569), `AgentSession._gaveUp` (599), `AgentSession._resuming` (605), `AgentSession._onCall` (613), `AgentSession._watchDevice` (616), `AgentSession._lost` (632), `AgentSession._letGoIfAway` (639), `AgentSession._askAgain` (646), `AgentSession._events` (682), `AgentSession._took` (950), `AgentSession._release` (1059), `AgentSession._stopQuietly` (1067), `AgentSession._stop` (1078), `AgentSession._withdraw` (1089), `AgentSession._oneAtATime` (1112), `AgentSession._held` (1146), `AgentSession._answer` (1210), `AgentSession._show` (1251), `AgentSession._run` (1303), `AgentSession._reply` (1337), `AgentSession._cancelRunning` (1358), `AgentSession._deliver` (1366), `AgentSession._send` (1389), `AgentSession._stopFollowing` (1399), `_Awaiting` (1454), `_cameraTool` (1458), `_opening` (1466), `_stopping` (1470), `_mostPictures` (1474), `_nothingRecent` (1477)
- [ ] `lib/src/backend.dart`: `_TokenProvider` (27), `Backend._region` (138), `Backend._given` (219), `Backend._built` (222), `Backend._leaving` (225), `Backend._live` (229), `Backend._fetchedToken` (236), `Backend._detachAll` (315), `Backend._disconnecting` (562), `Backend._tokenFor` (716), `Backend._dropToken` (747), `Backend._requirePath` (753), `Backend._requireStreamIdentity` (767), `_Identity` (779), `_letGo` (809)
- [ ] `lib/src/command.dart`: `_parts` (130)
- [ ] `lib/src/conversation.dart`: `Turn._think` (162), `Turn._tracked` (199), `Conversation._uiWritten` (440), `Conversation._resumedAt` (443), `Conversation._delegated` (446), `Conversation._cut` (450), `Conversation._unheard` (453), `Conversation._unspoken` (459), `Conversation._echoed` (463), `Conversation._owed` (469), `Conversation._onCallReports` (476), `Conversation._settledCommands` (852), `Conversation._resting` (856), `Conversation._rested` (864), `Conversation._owing` (867), `Conversation._isStopped` (873), `Conversation._callsOf` (877), `Conversation._isCalling` (885), `Conversation._hasStopped` (890), `Conversation._endedOpenReplies` (893), `Conversation._owesReply` (905), `Conversation._typedAndUnheard` (914), `Conversation._noteAfter` (934), `Conversation._answering` (938), `Conversation._write` (956), `Conversation._amend` (973), `Conversation._ended` (999), `Conversation._refused` (1005), `Conversation._settleUI` (1016), `Conversation._writeUI` (1030), `_Delegation` (1151), `_PendingUI` (1154), `_Keep` (1157), `_openUIBaseCache` (1166), `_mergeOpenUIStatements` (1192), `_splitOpenUIStatements` (1223), `_keep` (1307)
- [ ] `lib/src/convert.dart`: `_set` (159), `_millis` (162), `_date` (247), `_dateOrNull` (251)
- [ ] `lib/src/device_watch.dart`: `_backgroundGrace` (5), `_networkSettle` (9)
- [ ] `lib/src/errors.dart`: `_words` (135)
- [ ] `lib/src/guests.dart`: `Guests._maxRetainedRenewals` (57), `Guests._renewals` (62), `Guests._generations` (73), `Guests._counted` (76), `Guests._undone` (79)
- [ ] `lib/src/recovery.dart`: `Recovery._started` (120), `Recovery._network` (128), `Recovery._current` (131), `Recovery._lostAt` (134), `Recovery._settling` (137), `Recovery._woken` (155), `Recovery._settle` (226)
- [ ] `lib/src/scheduled_tasks.dart`: `_named` (124)
- [ ] `lib/src/sessions.dart`: `_itemPage` (15), `_unnamedTurn` (18), `Sessions._backend` (37), `Sessions._agent` (41), `_named` (437), `_startedNothing` (440), `_requestId` (457)
- [ ] `lib/src/socket.dart`: `SessionSocket._heard` (33), `SessionSocket._interval` (36), `SessionSocket._end` (134), `SessionSocket._take` (173), `SessionSocket._healthcheck` (187), `SessionSocket._watch` (205), `SessionSocket._tooLarge` (219), `_opening` (239), `_largestFrame` (242), `_healthchecksMissed` (245), `_longest` (252), `_connectionLost` (255)
- [ ] `lib/src/tools.dart`: `_currentCall` (398), `_callKey` (401), `_mostFailureUnits` (410), `_clipped` (452)
- [ ] `lib/src/turn_message.dart`: `TurnMessage._status` (148)
- [ ] `lib/src/wire.dart`: `HttpWire._sendFollowingRegion` (88), `_Watched` (183), `_largestBody` (232), `_bodyOf` (235), `_anonymousGuestRefused` (251), `_bodyLimit` (257), `_wrongRegion` (261), `_refusalOf` (265), `_envelopeOf` (301), `_text` (314)
- [ ] `test/client_test.dart`: `_withKeyed` (18), `_UnclearableStore` (2690), `_SlowClearStore` (2704), `_ScriptedClearStore` (2728)
- [ ] `test/keyed_router_posture_test.dart`: `_sign` (23)
- [ ] `test/live_test.dart`: `_agent` (20), `_user` (24), `_until` (282)
- [ ] `test/posture_test.dart`: `_clientAccessible` (10)
- [ ] `test/region_test.dart`: `_refusal` (165), `_HostedRouter` (178)
- [ ] `test/router_names_test.dart`: `_documented` (14)
- [ ] `test/session_test.dart`: `_withRouter` (20), `_readPast` (36), `_delta` (43), `_quickReconnect` (47), `_LateClient` (3683), `_DecodingClient` (3710), `_CopyingClient` (3726), `_shortLimit` (3745), `_Refusal` (3748), `_Device` (3756)
- [ ] `test/stream_clients_test.dart`: `_Peer` (6), `_Peers` (14), `_until` (33)
- [ ] `test/support/router.dart`: `_upgrade` (164)

### The first paragraph has more than one sentence. Move everything after the first sentence into its own paragraph.

[Dartdoc-specific requirements](../../STYLE_GUIDE.md#dartdoc-specific-requirements) · 93 · breaking: no

- [ ] `lib/src/agent_event.dart`: `AgentEventKind.said` (178), `AgentEventKind.speaking` (182), `AgentEventKind.healthcheck` (202), `AgentEvent.connectorScopeRequired` (320), `ConnectorScopeRequired.authorizationUrl` (472), `ToolCall.requestId` (539), `ToolCallStatus.isFinished` (591), `ToolCallState.custom` (649)
- [ ] `lib/src/agent_session.dart`: `AgentSession.failure` (240), `AgentSession.start` (286), `AgentSession.decideShown` (757), `AgentSession.declineLogin` (848), `AgentSession.addTools` (860), `AgentSession.removeTool` (910), `AgentSession.close` (975), `ShownToolCall.writtenBy` (1508), `ShownToolCall.targetUserId` (1513), `ShownToolCall.requestId` (1517), `ShownToolCall.turnId` (1521)
- [ ] `lib/src/backend.dart`: `Backend.url` (167), `Backend.defaultTimezone` (196)
- [ ] `lib/src/conversation.dart`: `TurnUI.content` (64), `Turn.id` (110), `Conversation.turns` (421)
- [ ] `lib/src/errors.dart`: `AgentsException.message` (20), `RouterException.reason` (48), `RouterException.type` (62), `RouterException.code` (68), `RouterException.docUrl` (73), `RouterException.retryAfterSeconds` (81), `TransportException.description` (116)
- [ ] `lib/src/models.dart`: `Session.id` (85), `Session.callId` (89), `Session.conversationId` (121), `Session.title` (143), `Session.team` (152), `AgentResponseStatus.refused` (236), `AgentResponse` (241), `AgentResponse.said` (265), `Guest.custom` (408), `SessionOptions.id` (527), `SessionOptions.configId` (535), `SessionOptions.startVoice` (538), `SessionOptions.title` (542), `SessionOptions.description` (545), `SessionOptions.projectId` (548), `SessionOptions.custom` (552), `SessionOptions.incognito` (555), `SessionOptions.toolTimeout` (562), `SessionOptions.memory` (579), `SessionOptions.timezone` (584), `SessionMemory.filter` (676), `SessionMemory.appId` (682), `ForkOptions.withoutHistory` (744), `SessionSort.pinned` (924), `ScheduledTaskQuery` (962), `ScheduledTaskQuery.limit` (977), `ScheduledTaskQuery.cursor` (980), `ScheduledTask.consecutiveFailures` (1054), `ScheduledTask.sessionId` (1061), `ScheduledTaskState.failed` (1121), `ScheduledTaskSchedule` (1139), `ScheduledTaskSchedule.at` (1152), `ScheduledTaskSchedule.after` (1156), `ScheduledTaskSchedule.repeat` (1159), `ScheduledTaskSchedule.timezone` (1163), `ScheduledTaskQuietHours` (1225), `ScheduledTaskRun.deliveredTo` (1279), `ScheduledTaskRun.error` (1295)
- [ ] `lib/src/router.dart`: `SearchRouter.config` (86), `SearchRouter.search` (92)
- [ ] `lib/src/scheduled_tasks.dart`: `ScheduledTasks.get` (40), `ScheduledTasks.update` (44)
- [ ] `lib/src/sessions.dart`: `Sessions.pin` (119), `Sessions.close` (126), `Sessions.stopVoice` (135), `Sessions.attach` (152), `Responses.list` (340)
- [ ] `lib/src/stream_agents.dart`: `StreamAgents.defaultTimezone` (99), `StreamAgents.chat` (132), `StreamAgents.close` (203), `Agent.sessions` (227)
- [ ] `lib/src/tools.dart`: `ToolParam.required` (157), `ToolHandler` (221), `AgentTool` (248), `AgentTool.name` (283), `AgentTool.run` (292), `AgentTool.displayTitle` (299), `AgentTool.executor` (303), `AgentTool.approval` (306), `AgentTool.timeout` (310), `ToolApproval.title` (515), `ToolApproval.reasonArgument` (521)

### The doc of a `bool` doesn't start with "Whether".

[Documentation](../../STYLE_GUIDE.md#documentation) · 5 · breaking: no

- [ ] `lib/src/models.dart`: `Session.isIncognito` (158), `GuestOptions.fresh` (444), `SessionOptions.startVoice` (538), `SessionOptions.incognito` (555), `ForkOptions.withoutHistory` (744)

### The doc says "you", "your" or "we".

[Use the passive voice; recommend, do not require](../../STYLE_GUIDE.md#use-the-passive-voice-recommend-do-not-require) · 13 · breaking: no

- [ ] `lib/src/agent_session.dart`: 855, 860, 910, 1089, 1539
- [ ] `lib/src/conversation.dart`: 957
- [ ] `lib/src/models.dart`: 549, 573, 676, 679, 682
- [ ] `lib/src/stream_agents.dart`: 149, 176

### The doc says "simply".

[Use the passive voice; recommend, do not require](../../STYLE_GUIDE.md#use-the-passive-voice-recommend-do-not-require) · 1 · breaking: no

- [ ] `lib/src/errors.dart`: 182

### British spelling in a comment or a Dart name. Values on the wire keep the backend's spelling and are not listed.

[Spelling](../../STYLE_GUIDE.md#spelling) · 65 · breaking: names: yes

- [ ] `lib/src/agent_event.dart`: 106, 107, 112, 588, 589, 592
- [ ] `lib/src/agent_session.dart`: 148, 152, 153, 699, 768, 800, 1183, 1311, 1313, 1337, 1342, 1351
- [ ] `lib/src/conversation.dart`: 710, 875, 906, 908
- [ ] `lib/src/models.dart`: 234, 1026
- [ ] `lib/src/recovery.dart`: 258, 259, 265, 271, 272, 274, 276
- [ ] `lib/src/tools.dart`: 295, 316, 318, 322, 324, 329, 335, 404, 405
- [ ] `lib/src/turn_message.dart`: 125, 154
- [ ] `test/conversation_test.dart`: 615
- [ ] `test/live_value_test.dart`: 52
- [ ] `test/recovery_test.dart`: 172, 191
- [ ] `test/session_test.dart`: 1106, 1202, 1440, 1490, 1688, 1737, 2167
- [ ] `test/turn_message_test.dart`: 138, 167

### Uses `++` or `--`.

[Prefer `+=` over `++`](../../STYLE_GUIDE.md#prefer--over-) · 50 · breaking: no

- [ ] `lib/src/agent_session.dart`: 693, 1205, 1446
- [ ] `lib/src/conversation.dart`: 1249, 1269, 1271, 1292, 1297
- [ ] `lib/src/equality.dart`: 14
- [ ] `lib/src/guests.dart`: 99, 156
- [ ] `lib/src/sessions.dart`: 459
- [ ] `test/client_test.dart`: 122, 249, 285, 304, 324, 396, 2376, 2380, 2389, 2401, 2403, 2406
- [ ] `test/live_value_test.dart`: 76
- [ ] `test/region_test.dart`: 52, 60
- [ ] `test/session_test.dart`: 621, 1051, 1077, 1802, 1808, 2424, 2651, 3310, 3339, 3355, 3407, 3454, 3467, 3477, 3489, 3507, 3548, 3601, 3627
- [ ] `test/stream_clients_test.dart`: 53, 66, 213, 234

### Marked `@visibleForTesting`. Test through the public API, or prefix the name with `debug`.

[Avoid `@visibleForTesting`](../../STYLE_GUIDE.md#avoid-visiblefortesting) · 4 · breaking: no

- [ ] `lib/src/agent_session.dart`: `routerHangsUpTimeout` (1463)
- [ ] `lib/src/guests.dart`: `Guests.retainedRenewalCount` (70)
- [ ] `lib/src/recovery.dart`: `handoverWindow` (9)
- [ ] `lib/src/socket.dart`: `shortestHealthcheckInterval` (249)

### A library-level constant without the `k` prefix. Prefer a constant on the class it belongs to.

[Begin global constant names with the prefix `k`](../../STYLE_GUIDE.md#begin-global-constant-names-with-the-prefix-k) · 3 · breaking: exported ones: yes

- [ ] `lib/src/backend.dart`: `streamClient` (17), `userAgent` (23)
- [ ] `lib/src/guests.dart`: `guestStorageKey` (36)

### A private library-level constant without the `_k` prefix, where the same package uses `_k` elsewhere.

[Begin global constant names with the prefix `k`](../../STYLE_GUIDE.md#begin-global-constant-names-with-the-prefix-k) · 23 · breaking: no

- [ ] `lib/src/agent_event.dart`: `_longestMilliseconds` (692)
- [ ] `lib/src/agent_session.dart`: `_bufferedEvents` (28), `_resumable` (69), `_routerRestarting` (72), `_cameraTool` (1460), `_opening` (1468), `_stopping` (1472), `_mostPictures` (1475), `_nothingRecent` (1478)
- [ ] `lib/src/conversation.dart`: `_maxOpenUIBaseCache` (1169)
- [ ] `lib/src/device_watch.dart`: `_backgroundGrace` (7), `_networkSettle` (12)
- [ ] `lib/src/sessions.dart`: `_itemPage` (16), `_unnamedTurn` (19)
- [ ] `lib/src/socket.dart`: `_opening` (240), `_largestFrame` (243), `_healthchecksMissed` (246), `_longest` (253), `_connectionLost` (256)
- [ ] `lib/src/tools.dart`: `_mostFailureUnits` (411)
- [ ] `lib/src/wire.dart`: `_largestBody` (233), `_anonymousGuestRefused` (253), `_bodyLimit` (259)

### The callback or builder takes several values, so the next one is a breaking change. Pass one details or props object.

[Pass callbacks and builders a single details object](../../style_guides/API_DESIGN.md#pass-callbacks-and-builders-a-single-details-object) · 3 · breaking: yes

- [ ] `lib/src/backend.dart`: `Backend.new(onToolError)` (124)
- [ ] `lib/src/stream_agents.dart`: `StreamAgents.new(onToolError)` (51), `StreamAgents.onToolError(handler)` (96)

### A record type in the public API. Use a named class.

[Wrap values that might grow](../../style_guides/API_DESIGN.md#wrap-values-that-might-grow) · 1 · breaking: yes

- [ ] `lib/src/turn_message.dart`: `TurnMessage.steps` (45)

### An optional positional parameter in the public API.

[Use named parameters for anything optional](../../style_guides/API_DESIGN.md#use-named-parameters-for-anything-optional) · 5 · breaking: yes

- [ ] `lib/src/agent_event.dart`: `AgentEvent.new` (214)
- [ ] `lib/src/agent_session.dart`: `AgentSession.fork` (968)
- [ ] `lib/src/conversation.dart`: `ParticipantSpeaker.new` (28)
- [ ] `lib/src/scheduled_tasks.dart`: `ScheduledTasks.list` (20)
- [ ] `lib/src/sessions.dart`: `Sessions.fork` (143)

### A long `&&`/`||` chain over separate checks. Write one early return per check.

[Prefer early returns](../../STYLE_GUIDE.md#prefer-early-returns) · 1 · breaking: no

- [ ] `lib/src/conversation.dart`: `Conversation._writeUI` (1048)

### The setter's argument isn't called `value`.

[Prefer naming the argument to a setter `value`](../../STYLE_GUIDE.md#prefer-naming-the-argument-to-a-setter-value) · 3 · breaking: no

- [ ] `lib/src/live_value.dart`: `LiveValueController.value` (31)
- [ ] `lib/src/stream_agents.dart`: `StreamAgents.onToolError` (96), `StreamAgents.defaultTimezone` (106)

### Uses `setUp`. Call a local helper inside each test.

[Make each test entirely self-contained](../../STYLE_GUIDE.md#make-each-test-entirely-self-contained) · 5 · breaking: no

- [ ] `test/client_test.dart`: 42, 932
- [ ] `test/keyed_router_posture_test.dart`: 37
- [ ] `test/live_test.dart`: 37
- [ ] `test/posture_test.dart`: 28

### Uses `tearDown`. Use `addTearDown` where the resource is created.

[Make each test entirely self-contained](../../STYLE_GUIDE.md#make-each-test-entirely-self-contained) · 4 · breaking: no

- [ ] `test/client_test.dart`: 47
- [ ] `test/keyed_router_posture_test.dart`: 45
- [ ] `test/live_test.dart`: 42
- [ ] `test/posture_test.dart`: 33

### A group inside a group. Split the file.

[Use `group` sparingly, only for tight clusters](../../STYLE_GUIDE.md#use-group-sparingly-only-for-tight-clusters) · 12 · breaking: no

- [ ] `test/client_test.dart`: 929
- [ ] `test/conversation_test.dart`: 1304
- [ ] `test/session_test.dart`: 55, 858, 1293, 1787, 1993, 2231, 2643, 3028, 3170, 3227

### Waits with `Future.delayed`. Wait for the event, or use `fake_async`.

[Never add timeouts, and avoid other race conditions](../../STYLE_GUIDE.md#never-add-timeouts-and-avoid-other-race-conditions) · 30 · breaking: no

- [ ] `test/client_test.dart`: 250
- [ ] `test/live_test.dart`: 290
- [ ] `test/session_test.dart`: 784, 2269, 2388, 2397, 2426, 2443, 2463, 2503, 2519, 2541, 2746, 2807, 2975, 2997, 3055, 3079, 3082, 3108, 3115, 3125, 3140, 3162
- [ ] `test/stream_clients_test.dart`: 20, 40, 235, 305, 481
- [ ] `test/support/router.dart`: 256

### Puts its own timeout on a wait. The runner's timeout in `dart_test.yaml` already ends a hung test.

[Never add timeouts, and avoid other race conditions](../../STYLE_GUIDE.md#never-add-timeouts-and-avoid-other-race-conditions) · 14 · breaking: no

- [ ] `test/live_test.dart`: 71, 241
- [ ] `test/live_value_test.dart`: 93
- [ ] `test/session_test.dart`: 1139, 1161, 1175, 1193, 2377, 2561, 3303, 3665
- [ ] `test/support/router.dart`: 116, 221, 228
