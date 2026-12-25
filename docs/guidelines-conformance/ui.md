# stream_agents_ui

Part of the [conformance report](README.md): how to read it is explained there.

675 findings from reading the code, and 488 places found by script.

## From reading the code

### Pass callbacks and builders a single details object

[Rule](../../style_guides/API_DESIGN.md#pass-callbacks-and-builders-a-single-details-object) · 23

- [ ] `lib/src/state/agent_session_controller.dart:173` `AgentSessionController.onSignIn`: onSignIn takes a bare String url. The tool call, the provider or the expiry cannot be added later without breaking every app, and the returned bool cannot say declined rather than closed. (**breaking**, M)
- [ ] `lib/src/state/agent_session_controller.dart:175` `AgentSessionController.onRate`: onRate is an inline function type with two positional arguments, repeated in the constructors, so a reason or a comment on a rating is a breaking change. It has no named typedef either. (**breaking**, M)
- [ ] `lib/src/state/agent_session_controller.dart:176` `AgentSessionController.onSessionStarted`: onSessionStarted is a ValueChanged&lt;String> with the bare session id, so nothing else about the session can be added. (**breaking**, S)
- [ ] `lib/src/state/agent_session_controller.dart:179` `AgentSessionController.preview.onSend`: onSend takes a bare String and returns a bare String, so a preview cannot see the attachments of the question or answer with parts, sources or generated UI. (**breaking**, S)
- [ ] `lib/src/ui/agent_session_view.dart:163` `AgentSessionView.connectionFailedBuilder`: Same (context, error, retry) shape as errorBuilder, with no room for whether a retry can help. (**breaking**, M)
- [ ] `lib/src/ui/agent_session_view.dart:170` `AgentSessionView.errorBuilder`: The dartdoc tells the app to read AgentSessionController.canRetry to know whether to show Retry: the missing field shows that (context, error, retry) already needs a sibling. (**breaking**, M)
- Share callback without details, as in ai_reply_actions_view.dart:77. (**breaking**, M)
  - [ ] `lib/src/ui/agent_session_view.dart:241` `AgentSessionView.onShare`
  - [ ] `lib/src/ui/assistant_message_item.dart:91` `AssistantMessageItem.onShare`
  - [ ] `lib/src/ui/message_list.dart:120` `MessageList.onShare`
- Bare attachment callback, as in message_list.dart:123. (**breaking**, M)
  - [ ] `lib/src/ui/agent_session_view.dart:262` `AgentSessionView.onAttachmentTap`
  - [ ] `lib/src/ui/assistant_message_item.dart:97` `AssistantMessageItem.onAttachmentTap`
  - [ ] `lib/src/ui/user_message_item.dart:33` `UserMessageItem.onAttachmentTap`
  - [ ] `lib/src/ui/user_message_item.dart:101` `MessageAttachmentsView.onAttachmentTap`
- [ ] `lib/src/ui/ai_markdown_image_loading.dart:24` `AIMarkdownImageLoading.custom`: The policy callback is an inline function type that gets only the Uri. The image description or the message cannot be added later; use a named typedef with a details object. (**breaking**, S)
- [ ] `lib/src/ui/ai_message_parts_view.dart:64` `AIMessagePartsView.onAuthorizeTool`: One callback serves both a first sign-in and a retry of a failed one, and gets only the call, so the app cannot tell which it is. (**breaking**, S)
- Bare rating callback, as in ai_reply_actions_view.dart:74. (**breaking**, M)
  - [ ] `lib/src/ui/ai_reply_actions_view.dart:31` `AIReplyActions.onRate`
  - [ ] `lib/src/ui/assistant_message_item.dart:88` `AssistantMessageItem.onRate`
- [ ] `lib/src/ui/ai_reply_actions_view.dart:35` `ReplyActionsOptions`: The input of a builder is named Options; the guide names it after its role, Props. (**breaking**, M)
- [ ] `lib/src/ui/ai_reply_actions_view.dart:74` `AIReplyActionsView.onRate`: The callback gets a bare rating, so feedback such as a reason or a comment cannot be added without a break. (**breaking**, M)
- [ ] `lib/src/ui/ai_reply_actions_view.dart:77` `AIReplyActionsView.onShare`: A share callback without details or context. A share sheet on iPad needs the position of the button, which cannot be added later without a break. (**breaking**, M)
- [ ] `lib/src/ui/message_composer_props.dart:20` `MessageComposerComponentProps`: Slot props are meant to be tweaked and passed on to a fromProps constructor, but there is no copyWith, so changing one field means listing all seven. (S)
- [ ] `lib/src/ui/message_list.dart:123` `MessageList.onAttachmentTap`: The callback gets a bare attachment: no context, no message, no result. This is the shape the guide's own history shows breaking in chat. (**breaking**, M)
- [ ] `lib/src/ui/tool_approval_card.dart:71` `ToolApprovalCard.onAnswer`: One answer is reported through three callbacks: onAnswer fires in addition to onApprove or onDecline, and fromRequest has no onAnswer. A single callback with a details object covers them. (**breaking**, M)

### Decide whether a set of values is closed before using an enum or `sealed`

[Rule](../../style_guides/API_DESIGN.md#decide-whether-a-set-of-values-is-closed-before-using-an-enum-or-sealed) · 7

- [ ] `lib/src/chat/ai_message.dart:18` `AIMessageRating`: Enum for a rating scale chosen by product. A neutral or graded rating would break exhaustive switches, and its docs do not ask for a wildcard branch. (**breaking**, S)
- [ ] `lib/src/chat/ai_message_parts.dart:249` `AIToolApprovalState`: Sealed set of submission states that will grow, for example with an expired request or one somebody else answered, and its docs do not ask for a wildcard branch. (**breaking**, M)
- [ ] `lib/src/chat/ai_message_parts.dart:409` `AIToolAuthorizationState`: Sealed set of sign-in states that will grow, for example with an expired or canceled sign-in, and its docs do not ask for a wildcard branch. (**breaking**, M)
- [ ] `lib/src/chat/ai_request_options.dart:245` `AIConversationStatus`: Enum of conversation states set by a product decision. A further state, such as waiting for the person or interrupted, breaks exhaustive switches, and `error` cannot carry what failed. (**breaking**, M)
- [ ] `lib/src/chat/ai_request_options.dart:263` `AIAgentActivityState`: Enum of what the agent is doing, which grows with every activity the router reports, such as searching, writing or using a file. A new value breaks an exhaustive switch in apps. (**breaking**, M)
- [ ] `lib/src/state/dictation_controller.dart:10` `DictationStatus`: Enum of dictation states and reasons it is unavailable. A further reason, such as a missing language or a busy microphone, breaks exhaustive switches in apps. (**breaking**, M)
- [ ] `lib/src/ui/message_list.dart:38` `MessageListAction`: What a reply offers is a product decision that will grow (share, edit, read aloud), so each new action breaks an exhaustive switch. (**breaking**, M)

### Model modes, not flags

[Rule](../../style_guides/API_DESIGN.md#model-modes-not-flags) · 4

- [ ] `lib/src/state/agent_session_controller.dart:45` `AgentSessionController.lazy`: The class docs name three connection modes, but they are chosen by combining `lazy`, a nullable `autoOpen` and `sessionId`, with combinations that mean nothing, such as lazy with a sessionId. (**breaking**, M)
- [ ] `lib/src/state/agent_session_controller.dart:47` `AgentSessionController.closeOnDispose`: What happens to the session on close is a mode with more than two outcomes (end it, detach it, delete an unused one), but a bool chooses it and the third outcome is implicit. (**breaking**, M)
- [ ] `lib/src/state/agent_session_controller.dart:650` `AgentSessionController.decideTool`: The answer is a bool `allowed`, although AIToolApprovalDecision is already an open type. "Always allow" would need a second method. (**breaking**, M)
- [ ] `lib/src/state/ai_conversation_list_controller.dart:18` `AIConversationListController.chatOnly`: chatOnly picks which conversations are listed. A second kind of filter would need another flag, and it overlaps with `filter`. (**breaking**, S)

### Group configuration into an options object

[Rule](../../style_guides/API_DESIGN.md#group-configuration-into-an-options-object) · 12

- [ ] `lib/src/chat/ai_request_options.dart:178` `AgentRequestOptions`: An options object without copyWith, so an app cannot adjust the options it was given and forward them. (S)
- [ ] `lib/src/state/agent_session_controller.dart:39` `AgentSessionController`: The constructor has 13 named parameters, and onSignIn, requestBuilder, onRate and closeOnDispose are repeated by create and fromSession. Every new option has to be added to each constructor. (**breaking**, M)
- [ ] `lib/src/state/agent_session_controller.dart:114` `AgentSessionController.preview`: The preview constructor spreads one snapshot of the state over 14 parameters. A named preview state object could grow in one place. (**breaking**, M)
- [ ] `lib/src/state/agent_session_controller.dart:508` `AgentSessionController.createResponse`: createResponse spreads the fields of AIRequestContext (text, attachments, chatOption, uiAction, isRegenerate) over its signature instead of taking the object that already describes a request. (**breaking**, M)
- [ ] `lib/src/ui/agent_session_view.dart:56` `AgentSessionView.new`: The constructor has 38 parameters. Builders, reply rendering, composer and banner settings each want an options class, so a new knob is a field there. (**breaking**, L)
- Repeats the Markdown settings of ai_markdown_body.dart:52. (**breaking**, L)
  - [ ] `lib/src/ui/agent_session_view.dart:79` `AgentSessionView.new`
  - [ ] `lib/src/ui/assistant_message_item.dart:25` `AssistantMessageItem.new`
  - [ ] `lib/src/ui/message_list.dart:61` `MessageList.new`
  - [ ] `lib/src/ui/streaming_message_view.dart:152` `StreamingMessageView.new`
- [ ] `lib/src/ui/ai_markdown_body.dart:52` `AIMarkdownBody.new`: The same Markdown settings (mathBuilder, fenceBuilder, codeHighlighter, imageLoading, useDollarDelimitersForMath, onTapLink) are repeated on five widgets and forwarded by hand. One Markdown options object would let a new setting reach all of them. (**breaking**, L)
- [ ] `lib/src/ui/message_composer.dart:78` `MessageComposer.new`: Seventeen settings are listed twice, here and in MessageComposer.standalone, and every new one has to be added to both. (**breaking**, M)
- [ ] `lib/src/ui/user_message_item.dart:15` `UserMessageItem.new`: Takes the text, attachments and pending state of a message spread over the signature instead of the message, so anything new on a message needs a new parameter; AssistantMessageItem takes the AIMessage. (**breaking**, M)

### Don't add abstract members to types consumers implement

[Rule](../../style_guides/API_DESIGN.md#dont-add-abstract-members-to-types-consumers-implement) · 1

- [ ] `lib/src/ui/ai_translations.dart:42` `AITranslations`: The dartdoc asks apps to implement the class and calls a release that adds a text minor although it breaks their build. The shared guide counts that as breaking; the Translations section of STYLE_GUIDE.md prescribes it, so the two guides need reconciling. (**breaking**, M)

### Wrap values that might grow

[Rule](../../style_guides/API_DESIGN.md#wrap-values-that-might-grow) · 4

- [ ] `lib/src/state/agent_session_controller.dart:274` `AgentSessionController.ratings`: Publishes a map to the bare AIMessageRating, so a comment, a reason or the state of saving a rating has nowhere to go. (**breaking**, M)
- [ ] `lib/src/state/dictation_controller.dart:119` `DictationController.start`: Returns Future&lt;void> and does nothing when a dictation cannot start, while SpeechRecognizer.start returns whether it started. Returning the result later is a breaking change. (**breaking**, S)
- [ ] `lib/src/ui/agent_session_view.dart:103` `AgentSessionView.suggestions`: Suggestions as bare strings, as in suggestions_view.dart:18. (**breaking**, M)
- [ ] `lib/src/ui/suggestions_view.dart:18` `SuggestionsView.suggestions`: A suggestion is a bare String in and out: an icon, an id, or a label different from the prompt cannot be added. SuggestionCard shows those fields are already wanted. (**breaking**, M)

### Tolerate values from a newer backend

[Rule](../../style_guides/API_DESIGN.md#tolerate-values-from-a-newer-backend) · 2

- [ ] `lib/src/chat/ai_message.dart:577` `_shownAttachment`: An attachment of a type this SDK does not know is dropped with no report, although MessageAttachmentKind is an open type that could carry it. Known types without a URL (lines 534, 551, 560, 573) disappear the same way. (**breaking**, M)
- [ ] `lib/src/chat/ai_message_parts.dart:860` `AIToolCallPart._live`: A tool call status the SDK does not know becomes `running` and its raw value is lost, though AIToolCallStatus is an open type that could keep it. The fallback isn't documented. (**breaking**, S)

### Lazy programming

[Rule](../../STYLE_GUIDE.md#lazy-programming) · 1

- [ ] `lib/src/chat/channel_sync.dart:103` `AIChannelSync.whenIdle`: whenIdle, isGenerating and the _idle bookkeeping behind them are used only by tests; nothing in the packages calls them. (S)

### Avoid duplicating state

[Rule](../../STYLE_GUIDE.md#avoid-duplicating-state) · 8

- [ ] `lib/src/chat/channel_sync.dart:83` `AIChannelSync._unanswered`: _unanswered tracks the same error and responding events that AgentSessionController._agentFailure tracks, so whether the agent failed to answer is kept twice. (M)
- [ ] `lib/src/state/agent_session_controller.dart:207` `AgentSessionController._previewConnected`: _previewConnected, _previewReconnecting and _previewOffline repeat what the _isConnected, _isReconnecting and _isOffline notifiers hold and have to be kept in step with them. (S)
- [ ] `lib/src/state/ai_conversation_list_controller.dart:146` `AIConversationListController.delete`: delete bumps _requestId to discard a load in flight, but that load is also the only code that resets _isLoading and _isLoadingMore. Deleting during a load leaves isLoading or isLoadingMore true, and loadMore blocked, until the next reload; the page is lost. (**breaking**, S)
- [ ] `lib/src/state/message_composer_controller.dart:67` `MessageComposerController.setGenerating`: The composer keeps its own copy of whether the agent is generating, which AgentSessionController pushes from `status` on every change. The conversation's status then has two sources, and anyone can set this one. (**breaking**, M)
- [ ] `lib/src/ui/message_composer.dart:230` `_MessageComposerState`: Four ValueNotifiers copy what the session and the composer controller already say (enabled, attachments, chosen option, expanded) and are kept in step by hand. (M)
- [ ] `lib/src/ui/streaming_message_view.dart:209` `_StreamingMessageViewState._displayText`: Copies the text of the TypewriterController and has to be kept in step by hand in several places. (S)
- [ ] `lib/src/ui/streaming_message_view.dart:218` `_StreamingMessageViewState._ensureController`: typingSpeed is copied into the controller once, so a changed typingSpeed is ignored while the reply streams. (**breaking**, S)
- [ ] `lib/src/ui/tool_calls_panel.dart:68` `_ToolCallsPanelState._effectiveShow`: Caches a value that build resolves again on line 113. (S)

### Getters should be cheap

[Rule](../../STYLE_GUIDE.md#getters-should-be-cheap) · 5

- [ ] `lib/src/chat/ai_message.dart:145` `MessageAttachment.hashCode`: hashCode reads every byte of an attached photo, and AIMessage.hashCode includes it. Hashing the length would do. (S)
- [ ] `lib/src/chat/ai_request_options.dart:106` `ComposerAttachment.hashCode`: hashCode reads every byte of a full-size photo each time it is needed. Hashing the length would do. (S)
- [ ] `lib/src/chat/channel_sync.dart:86` `AIChannelSync.isGenerating`: The getter walks all loaded messages, or all turns, on every read. (S)
- [ ] `lib/src/chat/channel_sync.dart:289` `AIChannelSync._answeredWhileAway`: The getter walks the messages back to the newest one shown on every read. (S)
- [ ] `lib/src/chat/chat_event.dart:28` `ChatEvent.message`: The getter parses the message and copies its custom data and attachments deeply on every read. (S)

### Layers

[Rule](../../STYLE_GUIDE.md#layers) · 1

- [ ] `lib/src/chat/ai_message_parts.dart:784` `AIToolCallPart.latestAnswer`: The docs of a chat model say what "the chat and the voice screen show", which ties this lower area to the ui area and to the voice package. (S)

### Avoid interleaving multiple concepts together

[Rule](../../STYLE_GUIDE.md#avoid-interleaving-multiple-concepts-together) · 1

- [ ] `lib/src/ui/ai_markdown_body.dart:288` `_ReplyMarkdown._tightenLists`: Walks the built widget tree, checks each child's type and rebuilds Column, Row, Flexible, DecoratedBox and Padding to remove spacing. A subclass of one of these returned by an app's math or fence builder is replaced by the base widget. (L)

### Prefer immutable data

[Rule](../../STYLE_GUIDE.md#prefer-immutable-data) · 1

- [ ] `lib/src/chat/ai_message_parts.dart:812` `AIToolCallPart.latestAnswer`: A static function that looks like a query writes into the caller's startedAt map and needs the same modifiable map each time. (**breaking**, M)

### Avoid secret (or global) state

[Rule](../../STYLE_GUIDE.md#avoid-secret-or-global-state) · 4

- [ ] `lib/src/chat/ai_request_options.dart:49` `ComposerAttachment._reads`: Two static Expandos keep read bytes beside an immutable value, so two equal attachments behave differently depending on which instance was read. The hidden state also feeds loadedBytes. (M)
- [ ] `lib/src/flutter/speech_recognizer.dart:36` `SpeechRecognizer.instance`: A mutable static singleton holds the state of the recognizer for the whole process and every DictationController reaches for it, so tests have to swap it with debugUse. (L)
- [ ] `lib/src/ui/ai_markdown_body.dart:31` `_fenceCache`: A mutable library-level cache of built widgets is shared by every conversation in the app, outlives them, and needs a debug function to be cleared in tests. Hold it in the state of the list or the reply. (M)
- [ ] `lib/src/ui/composer_media_picker.dart:18` `ComposerMediaPicker.instance`: A mutable static singleton that exists so tests can replace it. Pass the picker in instead. (M)

### Avoid APIs that encourage bad practices

[Rule](../../STYLE_GUIDE.md#avoid-apis-that-encourage-bad-practices) · 1

- [ ] `lib/src/chat/ai_message_parts.dart:575` `AIToolAuthorization.launchUrl`: Builds a URL as a string and parses it again, with a hand-written percent encoder (lines 578 to 594), instead of setting the fragment on the Uri. (S)

### Avoid heuristics and magic

[Rule](../../STYLE_GUIDE.md#avoid-heuristics-and-magic) · 4

- [ ] `lib/src/chat/ai_message.dart:541` `_shownAttachment`: An audio attachment without a MIME type gets 'audio/mp4', and a video one 'video/*' (line 566), so MessageAttachment.mimeType says something nobody sent. The docs call it optional and don't mention the guess. (**breaking**, S)
- [ ] `lib/src/chat/ai_message_parts.dart:768` `AIToolCallPart._authorizationFailedSummaries`: Decides whether a sign-in can be retried by comparing the summary with two English sentences of the router. A reworded or translated summary turns Retry off. (**breaking**, M)
- [ ] `lib/src/state/agent_session_controller.dart:754` `AgentSessionController._connectorName`: Guesses the connector's name by cutting the English prefix 'connect ' off the title when providerName is missing. (**breaking**, S)
- [ ] `lib/src/ui/message_list.dart:821` `_MessageListState.build`: Any bottom padding above 16 is taken as something lying over the list and moves the scroll button. The 16 repeats the default of the padding parameter here and on line 823, so changing that default shifts the button. (**breaking**, S)

### Only log actionable messages to the console

[Rule](../../STYLE_GUIDE.md#only-log-actionable-messages-to-the-console) · 6

- [ ] `lib/src/flutter/speech_recognizer.dart:343` `SpeechRecognizer._log`: Writes to dart:developer's log for conditions the code itself calls no fault, such as a device without a recognizer. The SDK has no logger, and these are not reported through the debug reporter. (S)
- [ ] `lib/src/ui/composer_attachments.dart:106` `_AttachmentPreviewState._load`: Prints with debugPrint directly instead of the package's debug reporter (reportPartIssue), so the message has no package prefix and the debugPartIssueReporter hook does not see it. The stack trace is dropped too. (S)
- debugPrint instead of the debug reporter, as in composer_attachments.dart:106. (S)
  - [ ] `lib/src/ui/composer_media_picker.dart:45` `ComposerMediaPicker._checkCamera`
  - [ ] `lib/src/ui/composer_media_picker.dart:48` `ComposerMediaPicker._checkCamera`
  - [ ] `lib/src/ui/composer_media_picker.dart:61` `ComposerMediaPicker.takePhoto`
  - [ ] `lib/src/ui/composer_media_picker.dart:78` `ComposerMediaPicker.pickPhotos`

### Avoid abandonware

[Rule](../../STYLE_GUIDE.md#avoid-abandonware) · 1

- [ ] `lib/src/ui/ai_translations.dart:605`: The comment at the end of the file describes the locale key pattern, which moved to translations_for_locale.dart; nothing follows it here. (S)

### Public libraries

[Rule](../../STYLE_GUIDE.md#public-libraries) · 24

- Hidden from the public export but not annotated @internal. (S)
  - [ ] `lib/src/chat/ai_message.dart:427` `extractStreamTurnId`
  - [ ] `lib/src/chat/ai_message.dart:436` `isAssistantStreamMessage`
  - [ ] `lib/src/chat/ai_message_parts.dart:89` `uiPartFromTurnUI`
  - [ ] `lib/src/chat/ai_message_parts.dart:94` `uiPartFromCustomData`
  - [ ] `lib/src/chat/ai_message_parts.dart:1141` `deepUnmodifiableJson`
  - [ ] `lib/src/chat/ai_message_parts.dart:1155` `deepCopyJson`
  - [ ] `lib/src/chat/ai_message_parts.dart:1169` `deepJsonEquals`
  - [ ] `lib/src/chat/ai_message_parts.dart:1189` `deepJsonHash`
  - [ ] `lib/src/chat/part_issues.dart:8` `debugPartIssueReporter`
  - [ ] `lib/src/chat/part_issues.dart:14` `reportPartIssue`
  - [ ] `lib/src/chat/part_issues.dart:25` `reportPartIssueOnce`
  - [ ] `lib/src/chat/part_issues.dart:36` `debugResetPartIssues`
  - [ ] `lib/src/flutter/flutter_device_timezone.dart:8` `ensureFlutterDeviceTimezone`
- [ ] `lib/src/flutter/flutter_device_signals.dart:15` `ensureFlutterDeviceSignals`: Exported to apps although it only sets core's internal deviceSignals; its docs mention an app installing its own factory, which an app cannot do through the public API. (**breaking**, S)
- [ ] `lib/src/flutter/flutter_device_signals.dart:26` `initStreamAgentsFlutter`: Exported beside StreamAgentsFlutter.ensureInitialized, which only calls it, so there are two public names for one thing. (**breaking**, S)
- [ ] `lib/src/flutter/flutter_device_signals.dart:47` `AppAndNetwork`: Exported to apps although it implements DeviceSignals and its methods take DeviceSignal, which only core's internal.dart exports. It should be hidden and marked @internal. (**breaking**, S)
- Not exported and not marked @internal. (S)
  - [ ] `lib/src/ui/ai_markdown_body.dart:38` `debugClearFenceCaches`
  - [ ] `lib/src/ui/generative_ui/openable_link.dart:9` `isOpenableLink`
  - [ ] `lib/src/ui/suggestion_card_deck_morph.dart:12` `DeckMorph`
  - [ ] `lib/src/ui/translations_for_locale.dart:9` `translationsForLocale`
- [ ] `lib/src/ui/generative_ui/ai_ui_schema.dart:13` `objectSchema`: Not exported and not marked @internal. Also parametersFromObjectSchema (39). (S)
- [ ] `lib/src/ui/generative_ui/json_fields.dart:3` `deepCopy`: Not exported and not marked @internal. Also deepUnmodifiable (14). (S)
- [ ] `lib/src/ui/math_syntax.dart:19` `MathInlineSyntax`: Not exported and not marked @internal. Also MathBlockSyntax (60) and the four constants above them. (S)
- [ ] `lib/src/ui/message_composer.dart:637` `ComposerFloats`: A public symbol under lib/src that the package does not export has no @internal annotation. (S)

### Package and area boundaries

[Rule](../../STYLE_GUIDE.md#package-and-area-boundaries) · 1

- [ ] `lib/src/flutter/flutter_device_timezone.dart:1`: flutter_timezone is not listed for the flutter area in tool/check_boundaries.dart, though every third-party package has to belong to one area there. (S)

### Avoid useless documentation

[Rule](../../STYLE_GUIDE.md#avoid-useless-documentation) · 13

- [ ] `lib/src/chat/ai_message.dart:29`: Constructor docs that only repeat the class name, with no hint of what to pass or that instances normally come from the SDK. Lines: 29, 80, 159. (S)
- [ ] `lib/src/chat/ai_message_parts.dart:34`: Constructor docs that only repeat the class name, with no hint of what to pass or that instances normally come from the SDK. Lines: 34, 151, 250, 256, 321, 410, 416, 428, 440, 452, 464, 493, 620. (S)
- [ ] `lib/src/chat/ai_request_options.dart:116`: Constructor docs that only repeat the class name, with no hint of what to pass or that instances normally come from the SDK. Lines: 116, 150, 211, 277, 309. (S)
- [ ] `lib/src/state/message_composer_controller.dart:7`: Constructor docs that only repeat the class name, with no hint of what to pass or that instances normally come from the SDK. Lines: 7. (S)
- [ ] `lib/src/ui/agent_session_view.dart:135` `AgentSessionView.backgroundColor`: Says no more than the name. It does not give the default. (S)
- [ ] `lib/src/ui/ai_markdown_body.dart:68` `AIMarkdownBody.onTapLink`: Says no more than the name. It does not say what a tap does without one. (S)
- [ ] `lib/src/ui/ai_typing_indicator_view.dart:17` `AITypingIndicatorView.padding`: The doc says no more than the name and the type. It does not give the default either. (S)
- [ ] `lib/src/ui/code_block_view.dart:81` `CodeBlockView.backgroundColor`: Says no more than the name. Also line 84. (S)
- [ ] `lib/src/ui/message_list.dart:122` `MessageList.onAttachmentTap`: Says no more than the name. Also lines 125 and 160. (S)
- Says no more than the name. (S)
  - [ ] `lib/src/ui/streaming_message_view.dart:192` `StreamingMessageView.onTapLink`
  - [ ] `lib/src/ui/suggestions_view.dart:23` `SuggestionsView.padding`
- [ ] `lib/src/ui/streaming_reasoning_view.dart:97` `StreamingReasoningView.maxExpandedHeight`: Says no more than the name. It does not give the default of 220. (S)
- [ ] `lib/src/ui/user_message_item.dart:23` `UserMessageItem.text`: Says no more than the name. Also lines 32, 93 and 100. (S)

### Public docs describe the contract, not implementation

[Rule](../../STYLE_GUIDE.md#public-docs-describe-the-contract-not-implementation) · 26

- [ ] `example/main.dart:30` `_ExampleState._agents`: The header comment says to pass STREAM_API_KEY, but nothing reads it: StreamAgents is built with neither apiKey nor customerId, and Backend throws an ArgumentError for that, so the example fails when its first build reads the controller. (S)
- [ ] `lib/src/chat/ai_message.dart:26` `AISource`: Says the source is "verified", but it is read from the message as it came and nothing verifies it. (S)
- [ ] `lib/src/chat/ai_message.dart:186` `AIUIAction.json`: Points at the deprecated AgentSessionController.send instead of createResponse. (S)
- [ ] `lib/src/chat/ai_message.dart:365` `AIMessage.hasVisibleContent`: Refers to replyShows, a function of the ui area, which means nothing to a reader of this class. (S)
- [ ] `lib/src/chat/ai_request_options.dart:9` `ComposerAttachment`: Says it is "a photo or file" and mentions file_picker, but a question is sent only if every attachment decodes as a photo, and toMessageAttachment always makes an image attachment. (S)
- [ ] `lib/src/chat/session_chat.dart:204` `LiveUI`: Names the router's ui_delta and ui_completed events and its internal write tick, which a caller never sees. (S)
- [ ] `lib/src/state/agent_session_controller.dart:17` `AgentSessionController`: "Directly owns the message list … with zero transport-wrapper indirection" describes how the class is built, not what it does for a caller. (S)
- [ ] `lib/src/state/agent_session_controller.dart:359` `AgentSessionController.open`: "channel synchronizer idempotently (single-flight)" names internals, and the docs do not say what the call returns while one is under way or what it throws when closed, on a preview, or on failure. (S)
- [ ] `lib/src/state/agent_session_controller.dart:792` `AgentSessionController.close`: "Disconnects channel sync" and "pre-warmed lazy session" name internals; the docs do not say that failing to end the session is ignored. (S)
- [ ] `lib/src/state/ai_conversation_list_controller.dart:9` `AIConversationListController`: "via a monotonic request counter" is an implementation detail. (S)
- [ ] `lib/src/ui/agent_session_builder.dart:149` `AgentSessionBuilder`: Implementation detail in public docs. Subscribing and detaching. (S)
- [ ] `lib/src/ui/agent_session_view.dart:52` `AgentSessionView`: Implementation detail in public docs. Which region subscribes to which slice of state. (S)
- [ ] `lib/src/ui/ai_markdown_body.dart:45` `AIMarkdownBody`: Describes how the widget works inside rather than what an app can observe. LRU RepaintBoundary cache and streaming ticks. (S)
- [ ] `lib/src/ui/ai_reply_actions_view.dart:54` `AIReplyActionsView`: Implementation detail in public docs. Flutter's built-in Clipboard. (S)
- [ ] `lib/src/ui/code_block_view.dart:78` `CodeBlockView.highlighter`: Does not say that code over 20,000 characters is shown without highlighting, which an app sees and cannot explain. (S)
- [ ] `lib/src/ui/conversation_theme.dart:72` `ConversationThemeData.messageActionColor`: Says the color applies to copy and regenerate; regenerate ignores it (ai_reply_actions_view.dart:137). (S)
- [ ] `lib/src/ui/generative_ui/ai_ui_component_context.dart:36` `AIUIComponentContext.openUrl`: Promises to say whether the link was opened, but returns true as soon as the host was asked, also when no app could open it. (S)
- [ ] `lib/src/ui/message_list.dart:53` `MessageList`: Implementation detail in public docs. Center sliver key, viewport pinning, rebuild isolation. (S)
- [ ] `lib/src/ui/session_error_state.dart:332` `userFacingErrorMessage`: Says other AgentsException values return their message, but a ReportedException from llm or sts returns agentCouldNotAnswer (line 351). (S)
- [ ] `lib/src/ui/sources_row.dart:12` `SourcesRow`: Implementation detail in public docs. url_launcher. (S)
- [ ] `lib/src/ui/streaming_message_view.dart:49` `TypewriterController`: Implementation detail in public docs. Common-prefix diffing. It also claims O(1) advancement, but each tick copies the whole revealed text (line 120), so a step grows with the length of the reply. (S)
- [ ] `lib/src/ui/streaming_message_view.dart:148` `StreamingMessageView`: Implementation detail in public docs. Which timers and controllers it allocates. (S)
- [ ] `lib/src/ui/streaming_reasoning_view.dart:24` `StreamingReasoningView`: Implementation detail in public docs. That it cancels its timers. (S)
- Implementation detail in public docs. SizedBox.shrink. (S)
  - [ ] `lib/src/ui/tool_approval_card.dart:25` `ToolApprovalCard`
  - [ ] `lib/src/ui/tool_calls_panel.dart:32` `ToolCallsPanel`
- [ ] `lib/src/ui/tool_approval_theme.dart:56` `ToolApprovalThemeData.messageStyle`: Says the style applies to the agent's reason; the card draws the reason in its own style (tool_approval_card.dart:168). (S)

### No cross-framework justification in comments

[Rule](../../STYLE_GUIDE.md#no-cross-framework-justification-in-comments) · 1

- [ ] `lib/src/ui/ai_translations.dart:580` `AITranslationsDelegate.isSupported`: Justifies returning true by how WidgetsApp checks its delegates in debug. (S)

### Introduce terms before using them

[Rule](../../STYLE_GUIDE.md#introduce-terms-before-using-them) · 4

- "Lazy" is not explained here either. (S)
  - [ ] `lib/src/ui/agent_session_builder.dart:82` `AgentSessionSnapshot.activeSessionId`
  - [ ] `lib/src/ui/agent_session_view.dart:155` `AgentSessionView.connectingBuilder`
  - [ ] `lib/src/ui/agent_session_view.dart:162` `AgentSessionView.connectionFailedBuilder`
- [ ] `lib/src/ui/agent_session_view.dart:49` `AgentSessionView`: Uses "lazy conversation" or "lazy session" without explaining or linking it. (S)

### Canonical terminology

[Rule](../../STYLE_GUIDE.md#canonical-terminology) · 11

- [ ] `lib/src/chat/ai_message_parts.dart:353` `AIToolApproval.reason`: Says "invoking the tool"; the guide prefers "call". (S)
- [ ] `lib/src/chat/channel_sync.dart:61` `AIChannelSync.onMessages`: Says "Callback invoked" (also lines 64 and 67); the guide prefers "call". (S)
- [ ] `lib/src/ui/ai_reply_actions_view.dart:73` `AIReplyActionsView.onRate`: Says "invoked" or "invokes" where the guide asks for "called". Also lines 76 and 79. (S)
- "Invoked" instead of "called". (S)
  - [ ] `lib/src/ui/ai_tool_call_view.dart:19` `AIToolCallView.onRetryAuthorization`
  - [ ] `lib/src/ui/message_composer.dart:22` `AIComposerSendCallback`
  - [ ] `lib/src/ui/message_list.dart:119` `MessageList.onShare`
  - [ ] `lib/src/ui/streaming_message_view.dart:195` `StreamingMessageView.onTypewriterStateChanged`
  - [ ] `lib/src/ui/suggestions_view.dart:20` `SuggestionsView.onSuggestionSelected`
  - [ ] `lib/src/ui/tool_calls_panel.dart:57` `ToolCallsPanel.onRetryAuthorization`
- [ ] `lib/src/ui/sources_row.dart:12` `SourcesRow`: "Invoked" instead of "called". Also line 27. (S)
- [ ] `lib/src/ui/streaming_reasoning_view.dart:100` `StreamingReasoningView.onExpandedChanged`: "Invoked" instead of "called". Also line 103. (S)

### Use correct grammar

[Rule](../../STYLE_GUIDE.md#use-correct-grammar) · 10

- [ ] `lib/src/chat/ai_message.dart:80` `MessageAttachment`: "an [MessageAttachment]" should be "a [MessageAttachment]". (S)
- [ ] `lib/src/chat/ai_message_parts.dart:9` `MessagePartKind`: "an [MessagePart]" should be "a [MessagePart]"; line 968 has the same. (S)
- "an" should be "a". (S)
  - [ ] `lib/src/ui/message_list.dart:60` `MessageList.new`
  - [ ] `lib/src/ui/session_error_state.dart:212` `SessionErrorState.new`
  - [ ] `lib/src/ui/sources_row.dart:15` `SourcesRow.new`
  - [ ] `lib/src/ui/suggestions_view.dart:9` `SuggestionsView.new`
  - [ ] `lib/src/ui/tool_calls_panel.dart:16` `ShowToolCalls.new`
- [ ] `lib/src/ui/tool_approval_card.dart:27` `ToolApprovalCard.new`: "an" should be "a". Also line 40. (S)
- [ ] `lib/src/ui/tool_authorization_card.dart:14` `ToolAuthorizationCard.new`: "Creates an" before a name that starts with a consonant sound. (S)
- [ ] `lib/src/ui/user_message_item.dart:14` `UserMessageItem.new`: "an" should be "a". Also line 85, MessageAttachmentsView. (S)

### Provide sample code

[Rule](../../STYLE_GUIDE.md#provide-sample-code) · 28

- [ ] `lib/src/chat/ai_request_options.dart:23` `ComposerAttachment.fromLoader`: Explains wrapping an XFile in words where two lines of code would do. (S)
- [ ] `lib/src/chat/session_chat.dart:201` `LiveUI`: Has to be used in a set order (observe, then overlay) with maps kept by identity, and has no sample. (S)
- [ ] `lib/src/state/agent_session_controller.dart:15` `AgentSessionController`: The main entry point of the package has three ways to open a session and no sample. (S)
- [ ] `lib/src/state/ai_conversation_list_controller.dart:7` `AIConversationListController`: A complex controller with no sample; that reload has to be called for the first page is not obvious. (S)
- No code sample. (S)
  - [ ] `lib/src/ui/agent_session_builder.dart:151` `AgentSessionBuilder`
  - [ ] `lib/src/ui/agent_session_view.dart:54` `AgentSessionView`
  - [ ] `lib/src/ui/ai_markdown_body.dart:50` `AIMarkdownBody`
  - [ ] `lib/src/ui/ai_message_parts_view.dart:19` `AIMessagePartsView`
  - [ ] `lib/src/ui/ai_reply_actions_view.dart:56` `AIReplyActionsView`
  - [ ] `lib/src/ui/ai_tool_call_view.dart:12` `AIToolCallView`
  - [ ] `lib/src/ui/ai_typing_indicator_view.dart:9` `AITypingIndicatorView`
  - [ ] `lib/src/ui/assistant_message_item.dart:23` `AssistantMessageItem`
  - [ ] `lib/src/ui/code_block_view.dart:60` `CodeBlockView`
  - [ ] `lib/src/ui/generative_ui/ai_ui_entrance.dart:20` `AIUIEntrance`
  - [ ] `lib/src/ui/generative_ui/ai_ui_host.dart:407` `AIUIView`
  - [ ] `lib/src/ui/message_list.dart:59` `MessageList`
  - [ ] `lib/src/ui/session_error_state.dart:108` `OfflineBanner`
  - [ ] `lib/src/ui/session_error_state.dart:211` `SessionErrorState`
  - [ ] `lib/src/ui/sources_row.dart:14` `SourcesRow`
  - [ ] `lib/src/ui/streaming_message_view.dart:150` `StreamingMessageView`
  - [ ] `lib/src/ui/streaming_reasoning_view.dart:26` `StreamingReasoningView`
  - [ ] `lib/src/ui/suggestions_view.dart:8` `SuggestionsView`
  - [ ] `lib/src/ui/tool_approval_card.dart:26` `ToolApprovalCard`
  - [ ] `lib/src/ui/tool_authorization_card.dart:13` `ToolAuthorizationCard`
  - [ ] `lib/src/ui/tool_calls_panel.dart:34` `ToolCallsPanel`
  - [ ] `lib/src/ui/user_message_item.dart:13` `UserMessageItem`
  - [ ] `lib/src/ui/user_message_item.dart:84` `MessageAttachmentsView`
- [ ] `lib/src/ui/ai_math_view.dart:11` `AIMathView`: A public widget whose dartdoc has no code sample. (S)

### Dartdoc-specific requirements

[Rule](../../STYLE_GUIDE.md#dartdoc-specific-requirements) · 1

- [ ] `lib/src/chat/ai_message_parts.dart:745` `AIToolCallPart.isAwaitingApproval`: targetUserId is in scope but in backticks (also lines 752 and 761); it takes square brackets. (S)

### Errors vs exceptions

[Rule](../../STYLE_GUIDE.md#errors-vs-exceptions) · 39

- A failure the SDK publishes is typed Object and holds the raw caught error, while every published failure is meant to be an AgentsException an app can switch over. (**breaking**, M)
  - [ ] `lib/src/chat/ai_message_parts.dart:307` `AIToolApprovalFailed.error`
  - [ ] `lib/src/chat/ai_message_parts.dart:480` `AIToolAuthorizationFailed.error`
- [ ] `lib/src/chat/ai_message_parts.dart:514` `AIToolAuthorization.fromJson`: A sign-in with no title or an unusable URL is dropped with no debug report, though it leaves a tool call waiting for a sign-in nobody can give. reportPartIssue exists for exactly this. (S)
- [ ] `lib/src/chat/ai_request_options.dart:308` `AIConversationCancelledException`: Public throwable that implements Exception directly instead of being an AgentsException case, so a caller switching over AgentsException misses what open() throws after an interrupt or a close. (**breaking**, M)
- [ ] `lib/src/chat/channel_message.dart:27` `ChannelMessage.fromJson`: A message with no id, and attachments or messages that are not objects (lines 53 and 69), are dropped without a debug report. (S)
- [ ] `lib/src/chat/chat_channel.dart:178` `ChatChannel._rewatch`: `on Object catch` treats a bug in parsing the answer as a failed watch and retries it; the stack trace is dropped. (S)
- [ ] `lib/src/chat/chat_connection.dart:296` `ChatConnection.leave`: `on Object` around stop-watching swallows every error, bugs included, without a report. (S)
- [ ] `lib/src/chat/chat_connection.dart:561` `ChatConnection._reopen`: `on Object` retries on every error but a refusal, so a bug in opening the socket is retried again and again and never reported. (S)
- [ ] `lib/src/chat/offline_error.dart:8` `isOfflineError`: Decides that the device is offline by searching error messages for phrases such as "offline" or "timed out", though callers are told never to classify a failure by its message. An app error that contains one of them reads as being offline. (**breaking**, M)
- [ ] `lib/src/chat/photos.dart:74` `Photos.trySources`: The ConfigurationException saying why a photo failed is discarded; only the attachment comes back, so neither the app nor a debug build learns the reason. (S)
- [ ] `lib/src/chat/photos.dart:101` `Photos.jpeg`: `on Object catch` around the app's own loader hides a bug in it: the stack trace is lost and the error survives only as text in a ConfigurationException, which trySources then drops too. (S)
- [ ] `lib/src/chat/photos.dart:118` `Photos.jpeg`: `on Object` turns every decoding failure (also lines 130 and 135), such as an unsupported format or no memory, into "is not a photo" and drops the original error and stack trace. (S)
- [ ] `lib/src/flutter/flutter_device_signals.dart:101` `AppAndNetwork._watchNetwork`: Every error of checkConnectivity and of the change stream (line 100) is swallowed. Only a missing plugin is expected there, so other failures stop network recovery unnoticed. (S)
- [ ] `lib/src/state/agent_session_controller.dart:428` `AgentSessionController._reopenChannel`: `on Object catch` publishes any error as the channel failing and drops the stack trace. (S)
- [ ] `lib/src/state/agent_session_controller.dart:583` `AgentSessionController.interrupt`: Catches StateError as normal control flow. An Error marks misuse and is not meant to be caught; whether the session can be interrupted needs a check instead. (M)
- [ ] `lib/src/state/agent_session_controller.dart:605` `AgentSessionController.loadOlderMessages`: `on Object catch` publishes any error as a failed load and drops the stack trace. (S)
- [ ] `lib/src/state/agent_session_controller.dart:678` `AgentSessionController.decideTool`: `on Object catch` stores any error, a bug included, as a failed decision, without its stack trace or a report. (S)
- [ ] `lib/src/state/agent_session_controller.dart:702` `AgentSessionController.connectTool`: Calling connectTool or authorizeTool without an onSignIn handler returns silently. That is misuse, or at least a dropped request, and nothing says so. (**breaking**, S)
- [ ] `lib/src/state/agent_session_controller.dart:720` `AgentSessionController._authorizeTool`: `on Object catch` around the app's onSignIn keeps the error in the card's state but drops the stack trace and never reports a bug in the app's callback. (S)
- [ ] `lib/src/state/agent_session_controller.dart:786` `AgentSessionController.declineToolAuthorization`: `on Object catch` stores any error, a bug included, as a failed decline, without its stack trace or a report. (S)
- [ ] `lib/src/state/agent_session_controller.dart:836` `AgentSessionController._performSend`: The app's requestBuilder (line 836) and onSessionStarted (called through _markUsed, line 835) run inside the try whose `on Object catch` turns anything into a TransportException. A bug in the app's callback is shown as the network failing (isOfflineError is true for it), and its stack trace is lost. (**breaking**, M)
- [ ] `lib/src/state/agent_session_controller.dart:919` `AgentSessionController._performPreviewSend`: `on Object catch` around the app's onSend turns a bug in it into a TransportException, which the views show as being offline; the stack trace is lost. (S)
- [ ] `lib/src/state/agent_session_controller.dart:1079` `AgentSessionController._doOpen`: The app's onSessionStarted is called inside the try of _doOpen, so an exception it throws is published as a failure to open the session, after the session did open, without its stack trace or a FlutterError report. (**breaking**, S)
- [ ] `lib/src/state/agent_session_controller.dart:1083` `AgentSessionController._doOpen`: `on Object catch (error)` publishes any error as a TransportException and drops the stack trace, so a bug inside the SDK reads as being offline. Only an Error from createSession is reported. (M)
- [ ] `lib/src/state/agent_session_controller.dart:1156` `AgentSessionController._discardSession`: Failing to detach, close or delete a session that did not finish opening is swallowed (lines 1163, 1166, 1167) without a report. (S)
- [ ] `lib/src/state/agent_session_controller.dart:1287` `AgentSessionController._checkNotClosed`: Calling open() after close() or dispose() is a call in an order that is always wrong, but it throws AIConversationCancelledException instead of a StateError. (**breaking**, S)
- [ ] `lib/src/state/agent_session_controller.dart:1440` `AgentSessionController._doClose`: An error from a lifecycle hook, such as the voice package failing to leave the call, is swallowed with `onError: (Object _) {}` and reported nowhere. (S)
- [ ] `lib/src/state/agent_session_controller.dart:1475` `AgentSessionController._release`: Failing to close, detach or delete the session is swallowed (lines 1478, 1479, 1481, 1483), so a session that keeps running on the router leaves no trace for the app. (M)
- `on Object catch (error)` turns every error, a bug included, into a TransportException, which reads as being offline, and drops the stack trace without a report. (S)
  - [ ] `lib/src/state/ai_conversation_list_controller.dart:82` `AIConversationListController.reload`
  - [ ] `lib/src/state/ai_conversation_list_controller.dart:115` `AIConversationListController.loadMore`
  - [ ] `lib/src/state/ai_conversation_list_controller.dart:160` `AIConversationListController.delete`
- [ ] `lib/src/state/message_composer_controller.dart:78` `MessageComposerController.addAttachments`: Attachments over maxAttachments are dropped without a report or a return value, so the caller cannot tell the person which ones were left out. (**breaking**, S)
- [ ] `lib/src/state/message_composer_controller.dart:99` `MessageComposerController.removeAttachmentAt`: An index out of range is ignored silently. A value that is never valid is misuse and should throw a RangeError or ArgumentError. (**breaking**, S)
- [ ] `lib/src/ui/ai_message_parts_view.dart:102` `AIMessagePartsView.build`: Without a controller and without onApproveTool or onDeclineTool the card still shows active buttons whose taps do nothing. The sign-in card checks for a handler first (line 132); this one does not. (**breaking**, S)
- [ ] `lib/src/ui/code_block_view.dart:195` `_CodeBlockViewState._highlight`: Catches everything the app's highlighter throws and shows plain text without reporting it, so a bug in the highlighter is invisible. Report it with FlutterError.reportError. A result whose text differs from the code (line 194) is dropped silently too. (S)
- [ ] `lib/src/ui/generative_ui/ai_ui_host.dart:176` `AIUIHost.runTool`: What the app's tool threw is replaced by an AIUIToolException without the original error or stack trace. An Error that carries a message, such as a StateError or ArgumentError, is not reported at all, though it is a bug in the tool. (M)
- [ ] `lib/src/ui/generative_ui/ai_ui_schema.dart:17` `objectSchema`: A second parameter with the same name is dropped without a report, though it is a mistake in the app's definition. Raise an ArgumentError or report it. (S)
- [ ] `lib/src/ui/message_composer.dart:366` `_MessageComposerState._send`: In a standalone composer without onSend, sending clears the text and photos and nothing receives them. The dropped input is not reported. (S)
- [ ] `lib/src/ui/reasoning_text.dart:82` `reasoningInlineSpans`: A bare on Object falls back to plain text and reports nothing, so a parser bug never surfaces. (S)

### Minimize the visibility scope of constants

[Rule](../../STYLE_GUIDE.md#minimize-the-visibility-scope-of-constants) · 9

- [ ] `lib/src/chat/offline_error.dart:8` `_offlineHints`: Used only inside isOfflineError, so it can be a local const. (S)
- [ ] `lib/src/chat/session_chat.dart:16` `_furthest`: Used only by LiveReasoning.read, so it can be a static const of that class. (S)
- [ ] `lib/src/state/dictation_controller.dart:217` `_endsInWhitespace`: Used only by _afterDraft for DictationController, so it can be a static field of that class. (S)
- Library-level constant used by one class. (S)
  - [ ] `lib/src/ui/ai_markdown_body.dart:29` `_kFenceCacheCapacity`
  - [ ] `lib/src/ui/composer_attach_menu.dart:205` `_disabledOpacity`
  - [ ] `lib/src/ui/streaming_reasoning_view.dart:18` `_kRevealFromStartLimit`
  - [ ] `lib/src/ui/suggestion_card_deck.dart:110` `_projection`
- [ ] `lib/src/ui/code_block_view.dart:54` `_kMaxHighlightChars`: Library-level constant used by one class. Also lines 55 and 56. (S)
- [ ] `lib/src/ui/message_list.dart:842` `_turnGap`: A library-level constant used by one class; make it a static const there. Also _partGap (843). (S)

### Avoid `if` chains or `?:` with enum values

[Rule](../../STYLE_GUIDE.md#avoid-if-chains-or--with-enum-values) · 20

- [ ] `lib/src/chat/ai_request_options.dart:259` `AIConversationStatus.isAnswering`: Tests two values with \|\|; an exhaustive switch would flag a status added later. (S)
- [ ] `lib/src/chat/channel_sync.dart:307` `AIChannelSync._activityOf`: The wildcard in a switch over the sealed ConversationState hides a state added later, which would show as no activity. (S)
- [ ] `lib/src/chat/chat_connection.dart:417` `ChatConnection._attempt`: `default` in a switch over the sealed connection state treats any state other than connected or disconnected as closed, and hides one added later. (S)
- [ ] `lib/src/chat/chat_connection.dart:576` `ChatConnection._close`: `default` in a switch over the sealed connection state hides one added later. (S)
- [ ] `lib/src/flutter/flutter_device_signals.dart:131` `AppAndNetwork._suspends`: Compares defaultTargetPlatform with two values instead of an exhaustive switch. (S)
- [ ] `lib/src/flutter/speech_recognizer.dart:245` `SpeechRecognizer._pauseFor`: The wildcard in a switch over TargetPlatform (also line 296 in normalizeLevel) hides a platform added later. (S)
- [ ] `lib/src/flutter/speech_recognizer.dart:274` `SpeechRecognizer._onError`: Tests two SpeechPhase values with \|\| (also line 260) instead of an exhaustive switch. (S)
- [ ] `lib/src/state/agent_session_controller.dart:1378` `AgentSessionController._computeStatus`: Tests AIAgentActivityState values with \|\|, so an activity added later silently counts as not working. (S)
- [ ] `lib/src/state/dictation_controller.dart:171` `DictationController._onTextEdited`: Tests two DictationStatus values with && instead of an exhaustive switch. (S)
- == on an enum instead of a switch. MessageRole. (S)
  - [ ] `lib/src/ui/agent_session_view.dart:808` `_DefaultConversationFooter._latestTurnHasVisibleAssistant`
  - [ ] `lib/src/ui/generative_ui/ai_ui_host.dart:239` `AIUIHost.receive`
- [ ] `lib/src/ui/ai_reply_actions_view.dart:142` `_AIReplyActionsViewState.build`: Compares an enum with == in an if or ?: instead of an exhaustive switch. AIMessageRating, also lines 146, 148, 151, 155 and 157. (S)
- Wildcard over a known enum. (S)
  - [ ] `lib/src/ui/composer_media_picker.dart:42` `ComposerMediaPicker._checkCamera`
  - [ ] `lib/src/ui/streaming_reasoning_view.dart:285` `_StreamingReasoningViewState._reportExpanded`
- [ ] `lib/src/ui/contrast.dart:12` `contrastingForeground`: == on an enum instead of a switch. Brightness. (S)
- [ ] `lib/src/ui/message_list.dart:399` `_MessageListState._groupTurns`: == on an enum instead of a switch. MessageRole, also line 934. (S)
- [ ] `lib/src/ui/streaming_message_view.dart:13` `_isDesktopDeviceOrWeb`: == on an enum instead of a switch. TargetPlatform, one == per platform. (S)
- [ ] `lib/src/ui/streaming_message_view.dart:254` `_StreamingMessageViewState._reportState`: A wildcard case over a statically known enum switches off the exhaustiveness check. (S)
- [ ] `lib/src/ui/tool_approval_card.dart:132` `ToolApprovalCard.build`: Reads the sealed submission state through a run of is checks and casts instead of one switch, so a state added later is missed without a warning. (M)
- [ ] `lib/src/ui/tool_authorization_card.dart:53` `ToolAuthorizationCard.build`: is checks on a sealed state instead of a switch. (M)

### Import conventions inside the package

[Rule](../../STYLE_GUIDE.md#import-conventions-inside-the-package) · 1

- [ ] `lib/src/ui/ai_reply_actions_view.dart:15`: No blank line between the package imports and the relative ones, and a stray one between two relative imports. (S)

### Dot shorthands

[Rule](../../STYLE_GUIDE.md#dot-shorthands) · 6

- [ ] `lib/src/chat/ai_message.dart:537`: Full enum or type names where a dot shorthand is asked for (named arguments and implicit returns). Lines: 537, 562. (S)
- [ ] `lib/src/chat/ai_message_parts.dart:997`: Full enum or type names where a dot shorthand is asked for (named arguments and implicit returns). Lines: 997. (S)
- [ ] `lib/src/chat/channel_sync.dart:276`: Full enum or type names where a dot shorthand is asked for (named arguments and implicit returns). Lines: 276, 302, 304. (S)
- [ ] `lib/src/flutter/speech_recognizer.dart:167`: Full enum or type names where a dot shorthand is asked for (named arguments and implicit returns). Lines: 167. (S)
- [ ] `lib/src/state/agent_session_controller.dart:875`: Full enum or type names where a dot shorthand is asked for (named arguments and implicit returns). Lines: 875, 892, 907, 1242. (S)
- [ ] `lib/src/state/dictation_controller.dart:165`: Full enum or type names where a dot shorthand is asked for (named arguments and implicit returns). Lines: 165. (S)

### Avoid `@visibleForTesting`

[Rule](../../STYLE_GUIDE.md#avoid-visiblefortesting) · 3

- Public clock parameter for tests. (**breaking**, S)
  - [ ] `lib/src/ui/streaming_reasoning_view.dart:107` `StreamingReasoningView.clock`
  - [ ] `lib/src/ui/tool_calls_panel.dart:52` `ToolCallsPanel.clock`
- [ ] `lib/src/ui/tool_authorization_card.dart:37` `ToolAuthorizationCard.clock`: A public parameter whose own dartdoc says it is for tests. It is API to support for good; read the clock package instead, as ai_ui_stage.dart does. (**breaking**, S)

### Never add timeouts, and avoid other race conditions

[Rule](../../STYLE_GUIDE.md#never-add-timeouts-and-avoid-other-race-conditions) · 1

- [ ] `lib/src/chat/chat_connection.dart:99` `ChatConnection`: The connect, send and receive deadlines of 15 and 30 seconds are unnamed literals and are documented nowhere, though they decide when a request fails. (S)

### Avoid magic numbers

[Rule](../../STYLE_GUIDE.md#avoid-magic-numbers) · 15

- [ ] `lib/src/chat/ai_message_parts.dart:263` `AIToolApprovalIdle.hashCode`: The hash codes 0x101 to 0x104 and 0x201 to 0x206 (lines 263, 279, 295, 315, 423, 435, 447, 459, 471, 487) are arbitrary numbers kept unique by hand; hashing the type would do. (S)
- [ ] `lib/src/chat/ai_message_parts.dart:591` `AIToolAuthorization._isFragmentSafe`: Bare hex ranges for digits and letters, with no comment on which characters or which specification they stand for. (S)
- [ ] `lib/src/chat/ai_message_parts.dart:948` `formatToolCallDuration`: 60000, 600 and 100 mix milliseconds and tenths of a second without names; Duration members would make the units clear. (S)
- Compares the event's context with the literals 'llm' and 'sts' although core has AgentErrorContext.llm and AgentErrorContext.sts. (S)
  - [ ] `lib/src/chat/channel_sync.dart:263` `AIChannelSync._onEvent`
  - [ ] `lib/src/state/agent_session_controller.dart:1177` `AgentSessionController._onAgentEvent`
- [ ] `lib/src/chat/session_chat.dart:175` `LiveReasoning._add`: Finds surrogate pairs with the masks 0xFC00, 0xD800 and 0xDC00 without saying so. Walking the runes would describe itself. (S)
- [ ] `lib/src/ui/ai_math_view.dart:108` `AIMathView.build`: Unnamed numbers. Font size factor 1.08, height 1.45, fallback size 15; also 32 passes on line 181. (S)
- [ ] `lib/src/ui/ai_reply_actions_view.dart:95` `_AIReplyActionsViewState._copy`: Unnamed numbers. 1500 ms for the copied state, 2 s for the same state in code_block_view.dart:289. (S)
- [ ] `lib/src/ui/ai_typing_indicator_view.dart:110` `_PulsingDots.build`: Unnamed numbers. Pulse formula and phase 0.9; also 1200 ms (28). (S)
- [ ] `lib/src/ui/composer_attach_button.dart:129` `_MessageComposerAttachButtonState.initState`: Unnamed numbers. 180 and 160 ms. (S)
- [ ] `lib/src/ui/message_composer.dart:613` `_MessageComposerState.build`: Unnamed numbers. Disabled opacity 0.5, where the attach menu uses 0.4 as the design's value. (S)
- [ ] `lib/src/ui/message_list.dart:306` `_MessageListState._onScroll`: Unnamed numbers with no word on where they come from. 28 px and 120 px scroll thresholds, 1 on line 259, 3 attempts on lines 326 and 353, 280 and 260 ms on lines 347 and 388. (S)
- [ ] `lib/src/ui/streaming_reasoning_view.dart:330` `_StreamingReasoningViewState.build`: Unnamed numbers. Default height 220 inline; also 1400 ms (235) and the opacity formula (385). (S)
- [ ] `lib/src/ui/suggestion_card_deck.dart:322` `_SuggestionCardDeckState._onLiftEnd`: Unnamed numbers. Drag thresholds 0.4, 0.6, 0.3, 0.55, velocity limit 12, resistance limits 30 and 60, and 24 on line 1165. (S)
- [ ] `lib/src/ui/tool_calls_panel.dart:98` `_ToolCallsPanelState._syncTicker`: Unnamed numbers. 100 ms refresh. (S)

### Common boilerplates for `operator ==` and `hashCode`

[Rule](../../STYLE_GUIDE.md#common-boilerplates-for-operator--and-hashcode) · 2

- [ ] `lib/src/chat/ai_message.dart:401` `AIMessage.hashCode`: == compares canAsk, authorId and _directReasoning, but hashCode leaves them out; the channel message branch (line 399) leaves out canAsk too. A field goes into both. (S)
- [ ] `lib/src/chat/ai_request_options.dart:149` `AIRequestContext`: An immutable public model without == and hashCode, unlike its siblings in this file. (S)

### Override `toString` on debuggable objects

[Rule](../../STYLE_GUIDE.md#override-tostring-on-debuggable-objects) · 1

- [ ] `lib/src/chat/ai_request_options.dart:204` `AgentRequestOptions.toString`: Prints `audio`, whose own toString prints its URL. For a voice note that is a base64 data URI, so the text holds the whole recording of what the person said. (S)

### Be explicit about `dispose()` and the object lifecycle

[Rule](../../STYLE_GUIDE.md#be-explicit-about-dispose-and-the-object-lifecycle) · 3

- [ ] `lib/src/state/agent_session_controller.dart:48` `AgentSessionController.composer`: The docs do not say that a composer passed in stays the caller's to dispose, while one made by default is disposed with the controller. (S)
- [ ] `lib/src/state/message_composer_controller.dart:9` `MessageComposerController.textEditingController`: The docs do not say that a TextEditingController passed in stays the caller's to dispose, while one made by default is disposed with this controller. (S)
- [ ] `lib/src/ui/generative_ui/ai_ui_stage.dart:150` `_AIUIEnteringState._comeIn`: The CurvedAnimation is never disposed; dispose only frees its controller. The other CurvedAnimations in this area are disposed. (S)

### Prefer early returns

[Rule](../../STYLE_GUIDE.md#prefer-early-returns) · 7

- [ ] `lib/src/ui/ai_tool_call_view.dart:103` `ToolCallRowContent.build`: Branches assign shared variables that are used after them. Return per case, or move the choice to a helper or a switch expression. indicator and status over five status branches, where any status added later reads as running. (S)
- [ ] `lib/src/ui/composer_attach_button.dart:351` `_MessageComposerAttachButtonState.build`: Shared variable assigned in branches and used after. button. (S)
- [ ] `lib/src/ui/message_composer.dart:601` `_MessageComposerState.build`: Shared variable assigned in branches and used after. inputPill and content are reassigned up to line 619. (S)
- [ ] `lib/src/ui/message_list.dart:610` `_MessageListState._buildTurnWidget`: Shared variable assigned in branches and used after. column. (S)
- [ ] `lib/src/ui/streaming_reasoning_view.dart:355` `_StreamingReasoningViewState.build`: Shared variable assigned in branches and used after. titleWidget and icon. (S)
- [ ] `lib/src/ui/tool_approval_card.dart:84` `ToolApprovalCard.build`: Shared variable assigned in branches and used after. data, name, handleApprove and handleDecline. (S)
- [ ] `lib/src/ui/user_message_item.dart:129` `MessageAttachmentsView._buildAttachment`: Shared variable assigned in branches and used after. image. (S)

### Make each test entirely self-contained

[Rule](../../STYLE_GUIDE.md#make-each-test-entirely-self-contained) · 15

- `late ChatHarness stream` is shared by all tests and filled in setUp. (M)
  - [ ] `test/chat/chat_channel_test.dart:16` `stream`
  - [ ] `test/chat/chat_connection_test.dart:16` `stream`
- [ ] `test/chat/session_chat_test.dart:36` `server`: `late FakeStreamChat server` is shared by the group and filled in setUp. (S)
- [ ] `test/flutter/flutter_platform_test.dart:11` `tempDir`: `late Directory tempDir` is shared and filled in setUp. (S)
- [ ] `test/flutter/speech_recognizer_test.dart:14` `speech`: Top-level `late` `speech` and `heard` in main are shared and filled in setUp. (M)
- [ ] `test/state/agent_session_controller_test.dart:18` `router`: `late router` and `agents` are shared by about 30 tests and filled in setUp. (M)
- [ ] `test/state/dictation_controller_test.dart:9` `speech`: Top-level `late FakeSpeech speech` in main is filled in setUp. (S)
- [ ] `test/ui/agent_session_view_test.dart:687` `router`: `late router` and `agents` are shared by the group and filled in setUp. (M)
- [ ] `test/ui/ai_markdown_image_loading_test.dart:15` `taps`: The `taps` list is shared by the group and cleared in setUp; create it per test in pumpReply. (S)
- `late composer` is shared by the group and filled in setUp. (S)
  - [ ] `test/ui/component_themes_test.dart:27` `composer`
  - [ ] `test/ui/component_themes_test.dart:131` `composer`
- [ ] `test/ui/composer_attach_menu_test.dart:67` `picker`: Top-level `late picker` in main and the global ComposerMediaPicker.instance are set in setUp for every test; install the fake per test with addTearDown. (M)
- [ ] `test/ui/composer_dictation_test.dart:13` `speech`: `late speech`, `late composer` and `sent` in main are shared by all tests and reset in setUp. (M)
- [ ] `test/ui/generative_ui/ai_ui_session_view_test.dart:104` `renderer`: `late renderer`, `controller`, `host` and `sent` are shared fields filled by start(). (M)
- [ ] `test/ui/message_list_test.dart:18` `router`: `late router`, `agents` and `controller` are shared by the group and assigned by showList. (M)

### Prefer more test files, avoid long test files

[Rule](../../STYLE_GUIDE.md#prefer-more-test-files-avoid-long-test-files) · 13

- [ ] `test/chat/channel_sync_test.dart:1`: 600 lines covering channel sync, pagination, tool decisions and photo encoding. Split into channel_sync_messages_test, channel_sync_activity_test, channel_sync_paging_test, decide_tool_test and photos_test. (M)
- [ ] `test/chat/session_chat_test.dart:1`: Four unrelated features in one file. Split into session_chat_open_test, shown_tool_call_test, live_reasoning_test and live_ui_test. (M)
- [ ] `test/flutter/flutter_platform_test.dart:1`: Guest file storage and Flutter initialization are unrelated. Split into file_guest_store_test and flutter_initialization_test. (S)
- [ ] `test/state/agent_session_controller_test.dart:1`: 1,230 lines covering many features. Split into session_controller_errors_test, session_controller_chat_retry_test, session_controller_open_test, session_controller_send_test, session_controller_sign_in_test, tool_call_tracking_test, offline_error_test, tool_call_duration_test and session_controller_create_test. (L)
- [ ] `test/ui/agent_session_view_test.dart:1`: 960 lines. Split into agent_session_view_slots_test, _failures_test, _tool_calls_test, _sources_test, _opening_test and agent_session_builder_test. (L)
- [ ] `test/ui/agent_session_view_test.dart:603`: MessageList and AgentSessionBuilder behavior is tested inside the AgentSessionView test file; move it to the MessageList tests. (S)
- [ ] `test/ui/ai_translations_test.dart:1`: Also tests userFacingErrorMessage, ToolApprovalCard titles and tool call rows. Move those to session_error_state_test, tool_approval_card_test and tool_call_view_test. (M)
- [ ] `test/ui/aligned_components_test.dart:1`: 870 lines covering unrelated widgets under a name that says nothing. Split into session_error_state_test, tool_calls_panel_test, math_and_markdown_test, streaming_message_view_test, tool_approval_card_test, tool_authorization_test and attachments_view_test. (L)
- [ ] `test/ui/component_themes_test.dart:1`: 580 lines of themes for nine components; split into one theme test file per component. (M)
- [ ] `test/ui/composer_attach_menu_test.dart:284`: The send button slot, the media picker camera check and theming are not attach menu behavior; move them to their own files. (M)
- [ ] `test/ui/composer_attachments_test.dart:206`: Send and stop button behavior is not about attachments; move it to a composer send test. (S)
- [ ] `test/ui/floating_composer_test.dart:316`: A connection failure in AgentSessionView is not FloatingComposer behavior; move it to the session view failure tests. (S)
- [ ] `test/ui/generative_ui/ai_ui_host_test.dart:483`: The AIUIComponentDefinition test belongs in its own file, not the host file. (S)

### Fake only at the seam

[Rule](../../STYLE_GUIDE.md#fake-only-at-the-seam) · 1

- [ ] `test/state/ai_conversation_list_controller_test.dart:13` `_FakeHttpClient`: The router is faked with a hand-written http.BaseClient instead of the loopback server, so request parsing is not exercised the same way. (M)

### Test through the public API

[Rule](../../STYLE_GUIDE.md#test-through-the-public-api) · 30

- [ ] `lib/src/ui/ai_typing_indicator_view.dart:9` `AITypingIndicatorView`: Public widget with no widget test of its main path or an edge case. (S)
- [ ] `lib/src/ui/assistant_message_item.dart:23` `AssistantMessageItem`: Public widget with no test of its own behavior; it is only used to show translated tooltips. (M)
- [ ] `lib/src/ui/generative_ui/ai_ui_entrance.dart:20` `AIUIEntrance`: Public widget with no widget test, including its documented reduce-motion and outside-generated-UI behavior. (M)
- [ ] `test/chat/ai_message_test.dart:3`: Imports lib/src/chat (channel_message, session_chat, hidden reporters) to test mapping and AIToolCallPart; controller messages show the same from Stream Chat frames. (L)
- [ ] `test/chat/channel_state_test.dart:1`: Tests the internal ChannelState and ChannelMessage through lib/src; the same merge rules show through AgentSessionController messages against FakeStreamChat. (L)
- [ ] `test/chat/channel_sync_test.dart:10`: Drives the internal AIChannelSync, ChatChannel and ChatConnection through lib/src with an ignore for internal members; AgentSessionController shows the same behavior. (L)
- [ ] `test/chat/chat_channel_test.dart:6`: Tests the internal ChatChannel and ChatConnection through lib/src. (L)
- [ ] `test/chat/chat_connection_test.dart:6`: Tests the internal ChatConnection through lib/src. (L)
- [ ] `test/chat/chat_event_test.dart:4`: Tests the internal codec, ChatEvent, ChannelMessage and ChannelId through lib/src. (L)
- [ ] `test/chat/chat_failures_test.dart:3`: Calls the internal reportingFailure and isChatServerAnswer from lib/src; a failed chat load on the controller shows the same errors. (M)
- [ ] `test/chat/session_chat_test.dart:7`: Tests the internal LiveReasoning, LiveUI, ChannelMessage and SessionChat through lib/src. (L)
- [ ] `test/chat/steady_retry_strategy_test.dart:1`: Tests the internal SteadyRetryStrategy through lib/src. (M)
- [ ] `test/flutter/flutter_platform_test.dart:6`: Imports lib/src/flutter although FileGuestStore and the device signals are exported by the main library, and reaches ensureFlutterDeviceTimezone, which is not. (M)
- [ ] `test/flutter/speech_recognizer_test.dart:7`: Tests SpeechRecognizer, which the main library hides, through lib/src; dictation in MessageComposer shows the same behavior. (L)
- [ ] `test/state/agent_session_controller_test.dart:7`: Imports lib/src/chat and lib/src/state where the main library exports almost everything used; only debugPartIssueReporter needs lib/src. (S)
- [ ] `test/state/ai_conversation_list_controller_test.dart:8`: Imports lib/src/state although AIConversationListController is exported by the main library. (S)
- [ ] `test/state/dictation_controller_test.dart:2`: Imports lib/src/state although DictationController is exported by the main library. (S)
- [ ] `test/ui/agent_session_view_test.dart:8`: Imports lib/src/chat, state and ui and AIStatusBanner although the main library and internal.dart export all of them. (S)
- Imports lib/src although everything it uses from there is exported by the main library. (S)
  - [ ] `test/ui/ai_markdown_image_loading_test.dart:4`
  - [ ] `test/ui/ai_markdown_lists_test.dart:4`
  - [ ] `test/ui/ai_translations_test.dart:7`
  - [ ] `test/ui/aligned_components_test.dart:7`
  - [ ] `test/ui/composer_attachments_test.dart:8`
  - [ ] `test/ui/composer_dictation_test.dart:6`
  - [ ] `test/ui/floating_composer_test.dart:7`
  - [ ] `test/ui/message_list_test.dart:7`
- [ ] `test/ui/component_themes_test.dart:4`: Imports lib/src, including composer_attach_menu.dart to find the internal ComposerAttachMenu. (S)
- [ ] `test/ui/composer_attach_menu_test.dart:8`: Imports lib/src/chat, state and ui although the main library exports them; only the picker and menu imports need lib/src. (S)
- [ ] `test/ui/generative_ui/ai_ui_host_test.dart:6`: Imports lib/src for debugPartIssueReporter and isOpenableLink; host.canOpen already shows the link rules. (M)
- [ ] `test/ui/suggestion_card_deck_test.dart:8`: Imports lib/src to test the DeckMorph layout math directly; widget positions show the same. (M)

### Avoid abbreviations

[Rule](../../STYLE_GUIDE.md#avoid-abbreviations) · 15

- "Ms" is an abbreviation of milliseconds, and the constructor takes an int where a Duration would say the unit; `duration` is a second getter for the same value. (**breaking**, S)
  - [ ] `lib/src/chat/ai_message_parts.dart:188` `AIReasoningPart.durationMs`
  - [ ] `lib/src/chat/ai_message_parts.dart:689` `AIToolCallPart.durationMs`
- [ ] `lib/src/chat/session_chat.dart:174` `LiveReasoning._add`: The local `cu` stands for code unit. (S)
- [ ] `lib/src/state/agent_session_controller.dart:836` `AgentSessionController._performSend`: Abbreviated locals: reqOptions (836), req (657), userMsg (873), m (634, 1370), act (1375). (S)
- [ ] `lib/src/ui/agent_session_view.dart:273` `AgentSessionView._isConnecting`: Abbreviated names such as ctrl, msg, cb, buf, idx, src or one-letter locals. ctrl throughout, err (483), msg (807), effectiveBg (565). (S)
- [ ] `lib/src/ui/ai_math_view.dart:137` `AIMathView._formatFraction`: Abbreviated names. n, d, buf, idx, src, ch. (S)
- [ ] `lib/src/ui/ai_message_parts_view.dart:103` `AIMessagePartsView.build`: Abbreviated names. cb and ctrl throughout. (S)
- [ ] `lib/src/ui/code_block_view.dart:242` `_CodeBlockViewState.build`: Abbreviated names. lang. (S)
- [ ] `lib/src/ui/message_list.dart:192` `_MessageListState._buildTranscriptListenable`: Abbreviated names. ctrl throughout, userMsg (428). (S)
- [ ] `lib/src/ui/sources_row.dart:50` `SourcesRow.build`: Abbreviated names. bg. (S)
- [ ] `lib/src/ui/streaming_message_view.dart:235` `_StreamingMessageViewState._isFinished`: Abbreviated names. ctrl (also 296, 316, 321), ai and bi (102). (S)
- [ ] `lib/src/ui/suggestion_card_deck.dart:927` `_RenderCardBody.performLayout`: Abbreviated names. c and p, also p and v in _RenderDeck.performLayout. (S)
- [ ] `lib/src/ui/suggestion_card_deck_morph.dart:43` `DeckMorph.frames`: Abbreviated names. p. (S)
- Abbreviated names. msg. (S)
  - [ ] `lib/src/ui/tool_approval_card.dart:163` `ToolApprovalCard.build`
  - [ ] `lib/src/ui/tool_authorization_card.dart:101` `ToolAuthorizationCard.build`

### Naming rules for callbacks and typedefs

[Rule](../../STYLE_GUIDE.md#naming-rules-for-callbacks-and-typedefs) · 22

- [ ] `lib/src/chat/channel_sync.dart:256`: Methods are named _onFoo, which is for callback properties; the method that handles one is handleFoo: _onConversationChanged (256), _onEvent (262). (S)
- [ ] `lib/src/chat/chat_channel.dart:48` `ChatChannel.changed`: A callback property named `changed`; callback properties are named onFoo. (S)
- [ ] `lib/src/chat/chat_channel.dart:128`: Methods are named _onFoo, which is for callback properties; the method that handles one is handleFoo: _onConnectionClosed (128). (S)
- [ ] `lib/src/chat/chat_connection.dart:463`: Methods are named _onFoo, which is for callback properties; the method that handles one is handleFoo: _onFrame (463), _onState (467), _onDevice (492), _onBackground (514), _onForeground (524). (S)
- [ ] `lib/src/flutter/speech_recognizer.dart:253`: Methods are named _onFoo, which is for callback properties; the method that handles one is handleFoo: _onStatus (253), _onError (265), _onSoundLevel (281). (S)
- [ ] `lib/src/state/agent_session_controller.dart:437`: Methods are named _onFoo, which is for callback properties; the method that handles one is handleFoo: _onSyncFailure (437), _onSyncMessages (1110), _onSyncActivity (1142), _onAgentEvent (1172), _onComposerChanged (1265). (S)
- [ ] `lib/src/state/dictation_controller.dart:155`: Methods are named _onFoo, which is for callback properties; the method that handles one is handleFoo: _onResult (155), _onTextEdited (169), _onRecognizerChanged (175). (S)
- [ ] `lib/src/state/message_composer_controller.dart:142`: Methods are named _onFoo, which is for callback properties; the method that handles one is handleFoo: _onTextChanged (142). (S)
- Inline function type instead of a typedef. (S)
  - [ ] `lib/src/ui/agent_session_builder.dart:164` `AgentSessionBuilder.builder`
  - [ ] `lib/src/ui/ai_message_parts_view.dart:47` `AIMessagePartsView.reasoningText`
  - [ ] `lib/src/ui/assistant_message_item.dart:82` `AssistantMessageItem.replyActionsBuilder`
  - [ ] `lib/src/ui/message_composer.dart:186` `MessageComposer.inputWrapper`
- [ ] `lib/src/ui/agent_session_view.dart:128` `AgentSessionView.suggestionsBuilder`: A public callback or builder with an inline function type; the guide prefers a documented typedef. Also lines 139, 147, 150, 163, 170, 179, 185, 189, 231, 234 and 238. (S)
- Method named onFoo. (S)
  - [ ] `lib/src/ui/agent_session_view.dart:860` `_SessionSelectorState._onChanged`
  - [ ] `lib/src/ui/code_block_view.dart:284` `_CopyCodeButtonState._onTap`
  - [ ] `lib/src/ui/composer_dictation_field.dart:123` `_DictationWaveformState._onTick`
  - [ ] `lib/src/ui/streaming_message_view.dart:224` `_StreamingMessageViewState._onTypewriterValueChanged`
- [ ] `lib/src/ui/message_list.dart:110` `MessageList.userMessageBuilder`: Inline function type instead of a typedef. Also lines 113 and 117. (S)
- [ ] `lib/src/ui/message_list.dart:299` `_MessageListState._onTranscriptChanged`: A method named onFoo. The guide keeps that name for properties; the method is handleFoo. Also _onScroll on line 303. (S)
- [ ] `lib/src/ui/streaming_reasoning_view.dart:245` `_StreamingReasoningViewState._onFoldStatus`: Method named onFoo. Also _onShown (633), _onTapLink (656) and _onScroll (674). (S)
- [ ] `lib/src/ui/suggestion_card_deck.dart:213` `_SuggestionCardDeckState._onExpansionChanged`: Method named onFoo. Also _onLiftStart (306), _onLiftUpdate (312), _onLiftEnd (317), _onScroll (339) and _onListRelease (362). (S)
- [ ] `lib/src/ui/suggestions_view.dart:21` `SuggestionsView.onSuggestionSelected`: Past tense; the guide prefers present tense, and SuggestionCardDeck uses onSelect for the same event. (**breaking**, S)

### Avoid double negatives in APIs

[Rule](../../STYLE_GUIDE.md#avoid-double-negatives-in-apis) · 11

- A bool getter that doesn't read as a check with is, has, can or should. (S)
  - [ ] `lib/src/flutter/flutter_device_signals.dart:131` `AppAndNetwork._suspends`
  - [ ] `lib/src/state/agent_session_controller.dart:297` `AgentSessionController.opensWhileWriting`
  - [ ] `lib/src/state/dictation_controller.dart:70` `DictationController._owns`
- [ ] `lib/src/state/agent_session_controller.dart:309` `AgentSessionController.failedToOpen`: A bool getter that doesn't read as a check with is, has, can or should; hasFailedToOpen would. (S)
- [ ] `lib/src/state/agent_session_controller.dart:479` `AgentSessionController._clearsOpenError`: Bool getter that doesn't read as a check; _makesSession (line 982) is the same. (S)
- [ ] `lib/src/ui/ai_typing_indicator_view.dart:34` `_AITypingIndicatorViewState.didChangeDependencies`: Bool named reduceMotion. Also lines 51 and 90. (S)
- [ ] `lib/src/ui/generative_ui/ai_ui_stage.dart:118` `_AIUIEnteringState._reduceMotion`: Bool named reduceMotion. (S)
- [ ] `lib/src/ui/message_list.dart:341` `_MessageListState._scrollToBottomAnimated`: Bool named reduceMotion. Also line 663. (S)
- [ ] `lib/src/ui/message_list.dart:933` `replyShows`: A public function that returns a bool does not read as a check with is, has, can or should. (**breaking**, S)
- [ ] `lib/src/ui/streaming_message_view.dart:283` `_StreamingMessageViewState._reduceMotion`: A bool named reduceMotion; the guide gives isMotionReduced as the name for exactly this check. (S)
- [ ] `lib/src/ui/streaming_reasoning_view.dart:125` `_StreamingReasoningViewState._reduceMotion`: Bool named reduceMotion. Also line 573. (S)

### Avoid "new" / "old" modifiers

[Rule](../../STYLE_GUIDE.md#avoid-new--old-modifiers) · 1

- [ ] `lib/src/ui/streaming_message_view.dart:78` `TypewriterController.updateText`: The parameter is named newText; also in the text setter on line 69. (S)

### Minimize inline comments

[Rule](../../STYLE_GUIDE.md#minimize-inline-comments) · 3

- [ ] `lib/src/state/agent_session_controller.dart:1113` `AgentSessionController._onSyncMessages`: "Clear optimistic pending message once …" restates the code; only the lines after it give a reason. (S)
- [ ] `lib/src/state/agent_session_controller.dart:1124` `AgentSessionController._onSyncMessages`: "Clear awaitingReply once a reply has appeared or settled." restates the condition that follows. (S)
- [ ] `lib/src/ui/message_list.dart:310` `_MessageListState._onScroll`: The comment restates the condition below it; the same on lines 646 and 669. (S)

### Comment empty closures to `setState`

[Rule](../../STYLE_GUIDE.md#comment-empty-closures-to-setstate) · 3

- [ ] `lib/src/ui/agent_session_builder.dart:196` `_AISessionBuilderState._handleChanged`: setState with an empty closure and no comment on what changed. (S)
- Empty setState closure without a comment. (S)
  - [ ] `lib/src/ui/message_list.dart:300` `_MessageListState._onTranscriptChanged`
  - [ ] `lib/src/ui/suggestion_card_deck.dart:219` `_SuggestionCardDeckState._onExpansionChanged`

### Order other class members in a way that makes sense

[Rule](../../STYLE_GUIDE.md#order-other-class-members-in-a-way-that-makes-sense) · 10

- [ ] `lib/src/chat/ai_message_parts.dart:768` `AIToolCallPart._authorizationFailedSummaries`: Static constants (also _finished, line 842) and static methods declared between instance methods. (S)
- [ ] `lib/src/chat/channel_sync.dart:180` `AIChannelSync._toldFailure`: A field declared in the middle of the methods. (S)
- [ ] `lib/src/chat/chat_connection.dart:366` `ChatConnection.letGo`: A static constant declared in the middle of the methods. (S)
- [ ] `lib/src/flutter/speech_recognizer.dart:60` `SpeechRecognizer._finalWait`: A static field declared between instance fields. (S)
- [ ] `lib/src/state/dictation_controller.dart:70` `DictationController._owns`: A getter declared between fields. (S)
- [ ] `lib/src/ui/ai_math_view.dart:116` `AIMathView`: Members are out of the guide's order. Static patterns, tables and helpers follow build. (S)
- [ ] `lib/src/ui/message_composer.dart:322` `_MessageComposerState.didChangeDependencies`: Out of order. It follows dispose. (S)
- [ ] `lib/src/ui/streaming_message_view.dart:273` `_StreamingMessageViewState.initState`: Out of order. initState and didChangeDependencies follow the helpers. (S)
- [ ] `lib/src/ui/suggestions_view.dart:73` `SuggestionsView._maxTextWidth`: Out of order. A static constant follows build. (S)
- [ ] `lib/src/ui/user_message_item.dart:212` `MessageAttachmentsView._photoSide`: Out of order. A static constant sits between methods. (S)

### Group methods by feature, not by visibility

[Rule](../../STYLE_GUIDE.md#group-methods-by-feature-not-by-visibility) · 1

- [ ] `lib/src/state/agent_session_controller.dart:794` `AgentSessionController.close`: Private helpers sit far from the only method that starts them: open (360) and _doOpen (1003), close (794) and _doClose (1426), _send (551) and _performSend (796), the constructors and _start (953). (M)

### Use braces for long function bodies

[Rule](../../STYLE_GUIDE.md#use-braces-for-long-function-bodies) · 33

- [ ] `lib/src/chat/ai_message.dart:188`: `=>` bodies that wrap onto more than one line and take a block instead (==, hashCode, toString and switch bodies not counted). Lines: 188, 358, 366, 415, 436, 499, 585. (S)
- [ ] `lib/src/chat/ai_message_parts.dart:54`: `=>` bodies that wrap onto more than one line and take a block instead (==, hashCode, toString and switch bodies not counted). Lines: 54, 540, 568, 590, 741, 746, 754, 763, 893, 995. (S)
- [ ] `lib/src/chat/ai_request_options.dart:89`: `=>` bodies that wrap onto more than one line and take a block instead (==, hashCode, toString and switch bodies not counted). Lines: 89. (S)
- [ ] `lib/src/chat/channel_state.dart:129`: `=>` bodies that wrap onto more than one line and take a block instead (==, hashCode, toString and switch bodies not counted). Lines: 129. (S)
- [ ] `lib/src/chat/chat_connection.dart:56`: `=>` bodies that wrap onto more than one line and take a block instead (==, hashCode, toString and switch bodies not counted). Lines: 56. (S)
- [ ] `lib/src/chat/photos.dart:145`: `=>` bodies that wrap onto more than one line and take a block instead (==, hashCode, toString and switch bodies not counted). Lines: 145, 148. (S)
- [ ] `lib/src/flutter/file_guest_store_stub.dart:19`: `=>` bodies that wrap onto more than one line and take a block instead (==, hashCode, toString and switch bodies not counted). Lines: 19, 24, 29. (S)
- [ ] `lib/src/flutter/flutter_device_signals.dart:131`: `=>` bodies that wrap onto more than one line and take a block instead (==, hashCode, toString and switch bodies not counted). Lines: 131. (S)
- [ ] `lib/src/flutter/flutter_device_timezone.dart:14`: `=>` bodies that wrap onto more than one line and take a block instead (==, hashCode, toString and switch bodies not counted). Lines: 14. (S)
- [ ] `lib/src/flutter/speech_recognizer.dart:342`: `=>` bodies that wrap onto more than one line and take a block instead (==, hashCode, toString and switch bodies not counted). Lines: 342. (S)
- [ ] `lib/src/state/agent_session_controller.dart:280`: `=>` bodies that wrap onto more than one line and take a block instead (==, hashCode, toString and switch bodies not counted). Lines: 280, 302, 345, 352, 356, 469, 476, 543, 688, 977, 1355, 1359. (S)
- [ ] `lib/src/state/ai_conversation_list_controller.dart:180`: `=>` bodies that wrap onto more than one line and take a block instead (==, hashCode, toString and switch bodies not counted). Lines: 180, 206, 210. (S)
- [ ] `lib/src/state/message_composer_controller.dart:121`: `=>` bodies that wrap onto more than one line and take a block instead (==, hashCode, toString and switch bodies not counted). Lines: 121. (S)
- [ ] `lib/src/ui/agent_session_builder.dart:32`: Arrow bodies that wrap over several lines instead of a block. (S)
- [ ] `lib/src/ui/agent_session_view.dart:273`: Wrapped arrow bodies. Also lines 704. (S)
- [ ] `lib/src/ui/ai_markdown_body.dart:288`: Wrapped arrow bodies. Also lines 342. (S)
- Wrapped arrow bodies. (S)
  - [ ] `lib/src/ui/ai_markdown_image_loading.dart:116`
  - [ ] `lib/src/ui/ai_math_view.dart:148`
  - [ ] `lib/src/ui/composer_attach_menu.dart:215`
  - [ ] `lib/src/ui/composer_media_picker.dart:84`
  - [ ] `lib/src/ui/generative_ui/ai_ui_arguments.dart:120`
  - [ ] `lib/src/ui/generative_ui/ai_ui_tool_definition.dart:31`
  - [ ] `lib/src/ui/generative_ui/openable_link.dart:24`
  - [ ] `lib/src/ui/message_composer.dart:332`
  - [ ] `lib/src/ui/message_list.dart:192`
  - [ ] `lib/src/ui/reasoning_text.dart:14`
  - [ ] `lib/src/ui/tool_approval_card.dart:247`
  - [ ] `lib/src/ui/user_message_item.dart:216`
- [ ] `lib/src/ui/ai_tool_call_view.dart:198`: Wrapped arrow bodies. Also lines 203. (S)
- [ ] `lib/src/ui/generative_ui/ai_ui_component_definition.dart:97`: Wrapped arrow bodies. Also lines 149, 171. (S)
- [ ] `lib/src/ui/generative_ui/ai_ui_host.dart:283`: Wrapped arrow bodies. Also lines 309, 361. (S)
- [ ] `lib/src/ui/previews.dart:39`: Wrapped arrow bodies. Also lines 57, 82, 97, 113, 127. (S)
- [ ] `lib/src/ui/suggestion_card_deck.dart:94`: Wrapped arrow bodies. Also lines 595. (S)

### Component structure

[Rule](../../STYLE_GUIDE.md#component-structure) · 41

- No theme for its colors and text styles, as in suggestion_card_deck.dart:703. (M)
  - [ ] `lib/src/ui/agent_session_view.dart:882` `_DefaultReconnectingBanner.build`
  - [ ] `lib/src/ui/ai_typing_indicator_view.dart:65` `_AITypingIndicatorViewState.build`
  - [ ] `lib/src/ui/session_empty_state.dart:27` `DefaultSessionEmptyState.build`
  - [ ] `lib/src/ui/session_error_state.dart:153` `OfflineBanner.build`
  - [ ] `lib/src/ui/session_error_state.dart:277` `SessionErrorState.build`
  - [ ] `lib/src/ui/sources_row.dart:50` `SourcesRow.build`
- [ ] `lib/src/ui/agent_session_view.dart:884` `_DefaultReconnectingBanner.build`: Row overflows at large text scales or with long texts, as in tool_approval_card.dart:191. (**breaking**, S)
- [ ] `lib/src/ui/ai_reply_actions_view.dart:141` `_AIReplyActionsViewState.build`: The chosen rating shows only through a filled icon and a color: the thumbs up and down buttons expose no selected state to a screen reader. (**breaking**, S)
- [ ] `lib/src/ui/ai_tool_call_view.dart:166` `ToolCallRowContent.build`: The Try again button sets minimumSize to zero with a shrink-wrapped tap target, so it is only as tall as its small text. (**breaking**, S)
- Label and child Text are both read out, as in session_error_state.dart:148. (**breaking**, S)
  - [ ] `lib/src/ui/ai_typing_indicator_view.dart:56` `_AITypingIndicatorViewState.build`
  - [ ] `lib/src/ui/session_error_state.dart:269` `SessionErrorState.build`
- [ ] `lib/src/ui/code_block_view.dart:240` `_CodeBlockViewState.build`: Row overflows at large text scales or with long texts, as in tool_approval_card.dart:191. The language label comes from the agent. (**breaking**, S)
- [ ] `lib/src/ui/code_block_view.dart:259` `_CodeBlockViewState.build`: Code takes the ambient text direction, so in an RTL app source code is laid out right to left, with punctuation and alignment flipped. It needs an explicit LTR direction. (**breaking**, S)
- [ ] `lib/src/ui/composer_attach_menu.dart:76` `ComposerAttachMenu.build`: The menu has a fixed width of 204 or 250 and its titles one line, so at large text scales most of an option title is cut off. (**breaking**, S)
- [ ] `lib/src/ui/composer_controls.dart:56` `ComposerActionButton.build`: The send and stop button reacts only on its 36 px circle; the padding around it is outside the InkWell, so the target is below 48. (**breaking**, S)
- [ ] `lib/src/ui/composer_controls.dart:98` `SelectedOptionChip.build`: EdgeInsets.fromLTRB(10, 4, 4, 4) is asymmetric, so under RTL the wide inset is on the clear button side instead of the leading side. Use EdgeInsetsDirectional. (**breaking**, S)
- [ ] `lib/src/ui/composer_controls.dart:99` `SelectedOptionChip.build`: Row overflows at large text scales or with long texts, as in tool_approval_card.dart:191. The option text comes from the app. (**breaking**, S)
- [ ] `lib/src/ui/composer_controls.dart:105` `SelectedOptionChip.build`: The button that clears the chosen chat option is a bare GestureDetector around an 18 px icon: it has no semantic label or button role, no tooltip, no translation member, and a tap target far below 48. (**breaking**, S)
- [ ] `lib/src/ui/composer_dictation_field.dart:120` `_DictationWaveformState.initState`: The waveform scrolls continuously from a Ticker without checking reduced motion. (**breaking**, S)
- [ ] `lib/src/ui/session_error_state.dart:148` `OfflineBanner.build`: Semantics has a label and also keeps the child Text nodes, which merge into the same node, so a screen reader says the text twice. Exclude the child texts or drop the label. (**breaking**, S)
- InkWell with no button or link role, as in suggestions_view.dart:51. (**breaking**, S)
  - [ ] `lib/src/ui/sources_row.dart:112` `_SourceChip.build`
  - [ ] `lib/src/ui/user_message_item.dart:184` `MessageAttachmentsView._buildAttachment`
- [ ] `lib/src/ui/streaming_reasoning_view.dart:542` `_ShimmerText.build`: The shimmer gradient always sweeps left to right (LinearGradient default begin and end), also under RTL. Use AlignmentDirectional ends. (**breaking**, S)
- [ ] `lib/src/ui/suggestion_card_deck.dart:185` `_SuggestionCardDeckState`: The deck never reads MediaQuery.disableAnimations: the open, close, pick and composing springs (animateWith, which ignores the platform flag), the scroll animations, the blur and the scale all play in full with reduced motion on. (**breaking**, M)
- [ ] `lib/src/ui/suggestion_card_deck.dart:703` `_DeckCard.build`: Draws fixed tokens for its colors and text styles with no theme data at all, so an app cannot restyle it; the guide asks for a &lt;name>_theme.dart or fields on an existing theme. (M)
- [ ] `lib/src/ui/suggestion_card_deck.dart:987` `_RenderCardBody.performLayout`: The card places its icon tile at the left padding and the titles to the right of it without a textDirection, so under RTL the icon stays on the left and the layout is not mirrored. (**breaking**, M)
- [ ] `lib/src/ui/suggestions_view.dart:51` `SuggestionsView.build`: A tappable InkWell without a role: a screen reader reads the text only, not that it is a button. Wrap it in Semantics(button: true), or link: true for a source. (**breaking**, S)
- [ ] `lib/src/ui/tool_approval_card.dart:191` `ToolApprovalCard.build`: Texts sit in a Row with no Flexible or wrap, so large text scales or long translations overflow it. Use Wrap or OverflowBar for buttons and Flexible for texts. The labels come from the agent, so their length is not bounded. (**breaking**, S)
- [ ] `lib/src/ui/tool_approval_card.dart:201` `ToolApprovalCard.build`: While an answer is being sent the button label is replaced by a spinner without a semantic label, so the button has no name for a screen reader. (**breaking**, S)
- Spinner without a label replaces the button text, as in tool_approval_card.dart:201. (**breaking**, S)
  - [ ] `lib/src/ui/tool_approval_card.dart:215` `ToolApprovalCard.build`
  - [ ] `lib/src/ui/tool_authorization_card.dart:147` `ToolAuthorizationCard.build`
  - [ ] `lib/src/ui/tool_authorization_card.dart:162` `ToolAuthorizationCard.build`
- [ ] `lib/src/ui/tool_authorization_card.dart:136` `ToolAuthorizationCard.build`: Row overflows at large text scales or with long texts, as in tool_approval_card.dart:191. The label contains the provider name. (**breaking**, S)
- [ ] `lib/src/ui/ui.dart:1`: No test under packages/stream_agents_ui/test uses TextDirection.rtl, while the guide asks for one per layout, so none of the RTL behavior in this area is covered. (L)
- [ ] `lib/src/ui/user_message_item.dart:157` `MessageAttachmentsView._buildAttachment`: A sent photo is an unlabeled GestureDetector: a screen reader gets no name for it and does not hear that it can be tapped, though AITranslations has attachedPhoto for the queued one. (**breaking**, S)
- [ ] `test/ui/ai_markdown_lists_test.dart:8` `AIMarkdownBody`: List indent and number placement are tested only left to right; no TextDirection.rtl test. (S)
- [ ] `test/ui/aligned_components_test.dart:66` `ToolCallsPanel`: Tool call and approval cards have no TextDirection.rtl test. (M)
- [ ] `test/ui/composer_attach_menu_test.dart:73` `MessageComposer`: The anchored attach menu has no TextDirection.rtl test. (S)
- [ ] `test/ui/composer_attachments_test.dart:168` `MessageComposer`: The remove control is placed and checked only left to right; no TextDirection.rtl test. (S)
- [ ] `test/ui/message_list_test.dart:74` `MessageList`: Message placement has no TextDirection.rtl test. (S)
- [ ] `test/ui/suggestion_card_deck_test.dart:71` `SuggestionCardDeck`: The card deck has no TextDirection.rtl test. (S)

### Theme system

[Rule](../../STYLE_GUIDE.md#theme-system) · 24

- [ ] `lib/src/ui/agent_session_view.dart:883` `_DefaultReconnectingBanner.build`: Literal spacing where a streamSpacing token exists, as in session_error_state.dart:69. Also lines 758 and 886. (S)
- [ ] `lib/src/ui/ai_markdown_body.dart:189` `_AIMarkdownBodyState._defaultStyleSheet`: Literal spacing where a streamSpacing token exists, as in session_error_state.dart:69. Also lines 178, 184 and 192. (S)
- [ ] `lib/src/ui/ai_reply_actions_view.dart:137` `_AIReplyActionsViewState.build`: Regenerate always uses textTertiary and ignores ConversationThemeData.messageActionColor, whose dartdoc names regenerate as one of the buttons it colors. (**breaking**, S)
- Literal spacing where a streamSpacing token exists, as in session_error_state.dart:69. (S)
  - [ ] `lib/src/ui/ai_tool_call_view.dart:165` `ToolCallRowContent.build`
  - [ ] `lib/src/ui/ai_typing_indicator_view.dart:61` `_AITypingIndicatorViewState.build`
  - [ ] `lib/src/ui/composer_attach_menu.dart:94` `ComposerAttachMenu.build`
  - [ ] `lib/src/ui/message_composer.dart:547` `_MessageComposerState.build`
  - [ ] `lib/src/ui/user_message_item.dart:53` `UserMessageItem.build`
- [ ] `lib/src/ui/ai_tool_call_view.dart:203` `ToolCallDefaults.containerDecoration`: The fill, edge and radius of the tool call surface are fixed: ToolCallThemeData has no backgroundColor or borderColor, unlike ToolApprovalThemeData. (S)
- [ ] `lib/src/ui/composer_attachments.dart:23` `ComposerAttachmentStrip._trayPadding`: Literal spacing where a streamSpacing token exists, as in session_error_state.dart:69. Also line 24. (S)
- [ ] `lib/src/ui/composer_dictation_field.dart:54` `ComposerDictationField.build`: Literal spacing where a streamSpacing token exists, as in session_error_state.dart:69. Also lines 58 and 76. (S)
- [ ] `lib/src/ui/message_composer.dart:654` `ComposerFadeColor`: A public InheritedWidget carries one color of the composer. Appearance belongs in the theme: this is a field of ComposerThemeData. It is also not an InheritedTheme, so captured themes lose it. (**breaking**, M)
- [ ] `lib/src/ui/message_list.dart:842` `_turnGap`: Literal spacing where a streamSpacing token exists, as in session_error_state.dart:69. Also lines 769 and 843. (S)
- [ ] `lib/src/ui/session_empty_state.dart:22` `DefaultSessionEmptyState.build`: Literal spacing where a streamSpacing token exists, as in session_error_state.dart:69. Also line 25. (S)
- [ ] `lib/src/ui/session_error_state.dart:65` `AIStatusBanner.build`: The edge is accentError at a hand-picked 25% opacity where OfflineBanner in the same file uses the borderError token. (**breaking**, S)
- [ ] `lib/src/ui/session_error_state.dart:69` `AIStatusBanner.build`: Spacing is written as numbers that equal design tokens (4 xxs, 8 xs, 12 sm, 16 md, 24 xl), so it does not follow an app's StreamSpacing. Read context.streamSpacing. Also lines 71, 158, 160, 176 and 282. (S)
- [ ] `lib/src/ui/sources_row.dart:21` `SourcesRow.maxChipWidth`: A size that only changes the appearance is a widget parameter rather than a theme field. (**breaking**, S)
- [ ] `lib/src/ui/tool_approval_card.dart:153` `ToolApprovalCard.build`: Literal spacing where a streamSpacing token exists, as in session_error_state.dart:69. Also line 193. (S)
- [ ] `lib/src/ui/tool_approval_card.dart:168` `ToolApprovalCard.build`: The reason is drawn in a fixed italic textTertiary style and ignores ToolApprovalThemeData.messageStyle, whose dartdoc says it styles the agent's reason. (**breaking**, S)
- [ ] `lib/src/ui/tool_approval_card.dart:186` `ToolApprovalCard.build`: The status text of an answered card uses fixed tokens; no field of ToolApprovalThemeData reaches it. (S)
- [ ] `lib/src/ui/tool_authorization_card.dart:86` `ToolAuthorizationCard.build`: Literal spacing where a streamSpacing token exists, as in session_error_state.dart:69. Also line 138. (S)
- Status text with fixed tokens, as in tool_approval_card.dart:186. (S)
  - [ ] `lib/src/ui/tool_authorization_card.dart:112` `ToolAuthorizationCard.build`
  - [ ] `lib/src/ui/tool_authorization_card.dart:124` `ToolAuthorizationCard.build`
  - [ ] `lib/src/ui/tool_authorization_card.dart:131` `ToolAuthorizationCard.build`

### Builder slots

[Rule](../../STYLE_GUIDE.md#builder-slots) · 13

- Slot without a props object, as in message_composer.dart:186. (**breaking**, S)
  - [ ] `lib/src/ui/agent_session_view.dart:144` `AgentSessionView.emptyBuilder`
  - [ ] `lib/src/ui/agent_session_view.dart:156` `AgentSessionView.connectingBuilder`
- [ ] `lib/src/ui/agent_session_view.dart:179` `AgentSessionView.messageListBuilder`: Slot without the default widget's inputs, as in message_list.dart:110. It gets a session snapshot, not the footer, empty content and settings of the default MessageList. (**breaking**, M)
- [ ] `lib/src/ui/agent_session_view.dart:185` `AgentSessionView.messageComposerBuilder`: Slot without the default widget's inputs, as in message_list.dart:110. It gets a session snapshot, not the trailing builder, attachment settings and focus node of the default composer. (**breaking**, M)
- Slot without the default widget's inputs, as in message_list.dart:110. (**breaking**, M)
  - [ ] `lib/src/ui/agent_session_view.dart:231` `AgentSessionView.userMessageBuilder`
  - [ ] `lib/src/ui/agent_session_view.dart:234` `AgentSessionView.assistantMessageBuilder`
- [ ] `lib/src/ui/ai_reply_actions_view.dart:35` `ReplyActionsOptions`: A replyActionsBuilder cannot rebuild the default: ReplyActionsOptions has no onShare and AIReplyActionsView has no constructor taking it. An app that sets both onShare and the builder loses its share callback silently. (**breaking**, M)
- [ ] `lib/src/ui/ai_reply_actions_view.dart:45` `ReplyActionsOptions.isLatestReply`: The value is always false when AssistantMessageItem builds the slot by itself, whether or not the reply is the latest, so a builder cannot tell unknown from no. The dartdoc admits it. (**breaking**, S)
- The slot props lack onShare and the default cannot be built from them, as in ai_reply_actions_view.dart:35. (**breaking**, M)
  - [ ] `lib/src/ui/assistant_message_item.dart:153` `AssistantMessageItem.build`
  - [ ] `lib/src/ui/message_list.dart:524` `_MessageListState._replyActions`
- [ ] `lib/src/ui/message_composer.dart:186` `MessageComposer.inputWrapper`: A builder slot that takes no props object: only a context, or a context and a child. It cannot learn anything more without a break. (**breaking**, S)
- [ ] `lib/src/ui/message_list.dart:110` `MessageList.userMessageBuilder`: The builder gets only the message, not the inputs of the default item (pending state, attachment handler, controller, Markdown settings), so an app cannot rebuild the default with a change. It needs a Props object. (**breaking**, M)
- [ ] `lib/src/ui/message_list.dart:113` `MessageList.assistantMessageBuilder`: Slot without the default widget's inputs, as in message_list.dart:110. It hands over a finished widget instead. (**breaking**, M)

### Icons

[Rule](../../STYLE_GUIDE.md#icons) · 5

- [ ] `lib/src/ui/ai_reply_actions_view.dart:135` `_AIReplyActionsViewState.build`: A Material icon where the guide asks for context.streamIcons. Its refresh and retry icons already exist; other missing glyphs are to be added to stream_core_flutter. (**breaking**, S)
- [ ] `lib/src/ui/ai_reply_actions_view.dart:143` `_AIReplyActionsViewState.build`: Material icon instead of context.streamIcons, as in ai_reply_actions_view.dart:135. Also lines 144, 152 and 153. (**breaking**, S)
- Material icon instead of context.streamIcons, as in ai_reply_actions_view.dart:135. (**breaking**, S)
  - [ ] `lib/src/ui/session_error_state.dart:116` `OfflineBanner.icon`
  - [ ] `lib/src/ui/session_error_state.dart:256` `SessionErrorState.build`
  - [ ] `lib/src/ui/user_message_item.dart:214` `MessageAttachmentsView._brokenImage`

### Translations

[Rule](../../STYLE_GUIDE.md#translations) · 3

- [ ] `lib/src/chat/ai_message_parts.dart:946` `formatToolCallDuration`: Builds a text the views show, with English units (m, s, ms), in a public function of the chat area. It belongs in the English default of AITranslations. (**breaking**, S)
- [ ] `lib/src/state/agent_session_controller.dart:745` `AgentSessionController.retryToolAuthorization`: Sends the English literal 'Please try connecting … again.' as the person's own question. It shows in their message bubble in every language, and comes from neither the agent nor AITranslations. (**breaking**, M)
- [ ] `lib/src/ui/ai_markdown_image_loading.dart:95` `_ImageLoadingSyntax.createNode`: An image that is not loaded shows as the literal English text "Image: ..." or "Image"; there is no AITranslations member for it, so it stays English in a translated app. (**breaking**, M)

### PREFER starting comments of a function or method with third-person verbs if its main purpose is a side effect

[Rule](../../EFFECTIVE_DART_DOC.md#prefer-starting-comments-of-a-function-or-method-with-third-person-verbs-if-its-main-purpose-is-a-side-effect) · 1

- [ ] `lib/src/ui/generative_ui/ai_ui_renderer.dart:38` `AIUIEngine.receive`: States an event instead of what the method does; the same on line 41 for remove. (S)

### PREFER starting a non-boolean variable or property comment with a noun phrase

[Rule](../../EFFECTIVE_DART_DOC.md#prefer-starting-a-non-boolean-variable-or-property-comment-with-a-noun-phrase) · 2

- [ ] `lib/src/ui/agent_session_view.dart:119` `AgentSessionView.suggestionCardsController`: A controller documented with "Whether". (S)
- [ ] `lib/src/ui/suggestion_card_deck.dart:81` `SuggestionCardDeck.controller`: The property is a controller, but the doc starts with "Whether", as if it were a bool. (S)

### DON'T write documentation for both the getter and setter of a property

[Rule](../../EFFECTIVE_DART_DOC.md#dont-write-documentation-for-both-the-getter-and-setter-of-a-property) · 2

- [ ] `lib/src/state/message_composer_controller.dart:42` `MessageComposerController.text`: Both the getter (line 39) and the setter are documented; dartdoc discards the second. (S)
- [ ] `lib/src/ui/streaming_message_view.dart:68` `TypewriterController.text`: Both the getter (line 65) and the setter are documented; dart doc drops the setter's text, which holds the part that matters. (S)

### DO use prose to explain parameters, return values, and exceptions

[Rule](../../EFFECTIVE_DART_DOC.md#do-use-prose-to-explain-parameters-return-values-and-exceptions) · 6

- [ ] `lib/src/state/agent_session_controller.dart:32` `AgentSessionController`: agent, tools, options, onSignIn, requestBuilder, onRate, onSessionStarted and composer are private fields or locals, and the docs of the constructor (also create, line 63) explain none of them. (S)
- [ ] `lib/src/state/agent_session_controller.dart:109` `AgentSessionController.preview`: Explains only two of the fourteen parameters. (S)
- [ ] `lib/src/state/ai_conversation_list_controller.dart:12` `AIConversationListController`: The parameters pageSize, filter, sort, chatOnly and searchDebounce are private fields and documented nowhere, and that sort does not apply to a search is not said. (S)
- The docs do not say that the call rethrows a failure besides publishing it to error, while delete only publishes it. (S)
  - [ ] `lib/src/state/ai_conversation_list_controller.dart:173` `AIConversationListController.pin`
  - [ ] `lib/src/state/ai_conversation_list_controller.dart:176` `AIConversationListController.unpin`
  - [ ] `lib/src/state/ai_conversation_list_controller.dart:179` `AIConversationListController.rename`

### Name tests based on the behavior being tested

[Rule](../../TESTING.md#name-tests-based-on-the-behavior-being-tested) · 9

- [ ] `test/chat/ai_message_test.dart:9`: The name starts with the method latestAnswer and packs two behaviors into a paragraph. (S)
- [ ] `test/state/agent_session_controller_test.dart:309`: "progressive attach supports retryOpen recovery, ..." names a mechanism and joins two unrelated behaviors. (S)
- [ ] `test/state/agent_session_controller_test.dart:601`: "supports preview mode, ..., and tool-call formatting" is a list of features, not a behavior. (S)
- [ ] `test/ui/agent_session_view_test.dart:23`: "renders in plain MaterialApp with ... slots, and voice button" is a list of parts, not a behavior. (S)
- [ ] `test/ui/agent_session_view_test.dart:328`: "supports preview slots, cited sources, ... swaps" lists features and widgets, not a behavior. (S)
- [ ] `test/ui/aligned_components_test.dart:16`: The name lists two widgets and "render ... and retry" instead of one behavior. (S)
- [ ] `test/ui/aligned_components_test.dart:147`: The name is a list of five classes and no behavior. (S)
- [ ] `test/ui/aligned_components_test.dart:391`: "handle states and callbacks" does not say what is expected. (S)
- [ ] `test/ui/aligned_components_test.dart:529`: The name is a list of members and past fixes, not a behavior. (S)

### One behavior per test

[Rule](../../TESTING.md#one-behavior-per-test) · 56

- [ ] `test/chat/ai_message_test.dart:9`: One test checks latestAnswer over several turns and the separate shown() filtering rules. (M)
- [ ] `test/chat/ai_message_test.dart:110`: One test checks roles, step order, turnId and four attachment kinds. (M)
- [ ] `test/chat/ai_message_test.dart:268`: One test checks live reasoning, live UI overlay, metadata and five invalid ai_ui shapes. (M)
- [ ] `test/chat/ai_message_test.dart:374`: One test checks equality under revisions and streamed UI, and source deduplication. (M)
- [ ] `test/chat/channel_sync_test.dart:105`: One test checks filtering and appending messages, live reasoning and streamed UI. (M)
- [ ] `test/chat/channel_sync_test.dart:188`: One test checks update coalescing, reasoning invalidation and disconnect. (M)
- [ ] `test/chat/channel_sync_test.dart:253`: One test checks incognito turn memoizing and opening an unwatched session. (M)
- [ ] `test/chat/channel_sync_test.dart:295`: One test checks thinking and skill activity and llm, sts and stt errors. (M)
- [ ] `test/chat/channel_sync_test.dart:373`: One test checks paging with full and short pages and two whenIdle cases. (M)
- [ ] `test/chat/channel_sync_test.dart:433`: One test checks an accepted decision, a forged call and a missing call. (M)
- [ ] `test/chat/channel_sync_test.dart:492`: One test checks resizing, order and failed photos. (M)
- [ ] `test/chat/chat_channel_test.dart:316`: One test checks failure on a refused connection, recovery and failure on a refused watch. (M)
- [ ] `test/chat/session_chat_test.dart:42`: One test checks sharing one connection and closing it on user change. (M)
- [ ] `test/chat/session_chat_test.dart:63`: One test checks bad channel ids and a missing apiKey. (M)
- [ ] `test/chat/session_chat_test.dart:102`: One test checks field reading, forged cards, newest reply, target user and argument shapes. (M)
- [ ] `test/chat/session_chat_test.dart:191`: One test checks seven separate window-stitching cases. (M)
- [ ] `test/chat/session_chat_test.dart:266`: One test checks offset validation and revision counting. (M)
- [ ] `test/chat/session_chat_test.dart:333`: One test checks overlay, caching, eligibility, turn id fallback and incremental updates. (M)
- [ ] `test/chat/session_chat_test.dart:408`: One test runs five separate scenarios. (M)
- [ ] `test/flutter/flutter_platform_test.dart:25`: One test checks writing, atomic overwrite, clearing and missing or corrupt files. (M)
- [ ] `test/flutter/flutter_platform_test.dart:81`: One test checks signal registration, timezone registration and safe cancel. (M)
- [ ] `test/flutter/speech_recognizer_test.dart:71`: One test checks keeping the final result after stop and dropping it after cancel. (S)
- [ ] `test/state/agent_session_controller_test.dart:32`: One test checks the error details and that Retry only dismisses it. (M)
- [ ] `test/state/agent_session_controller_test.dart:184`: One test checks eager open, send, rating, close and a lazy UI action. (M)
- [ ] `test/state/agent_session_controller_test.dart:259`: One test checks an unused lazy session and a used one. (M)
- [ ] `test/state/agent_session_controller_test.dart:309`: One test checks retryOpen recovery and an unreadable photo. (M)
- [ ] `test/state/agent_session_controller_test.dart:360`: One test checks trimming, reopening, a blank UI action and Stop before open. (M)
- [ ] `test/state/agent_session_controller_test.dart:400`: One test checks approvals and the reconnecting state. (M)
- [ ] `test/state/agent_session_controller_test.dart:443`: One test checks connecting and declining sign-ins. (M)
- [ ] `test/state/agent_session_controller_test.dart:601`: One test checks offline classification, duration formatting, AIToolCallPart, preview mode and live tool tracking. (M)
- [ ] `test/state/agent_session_controller_test.dart:862`: One test checks closeOnDispose true, false, dispose and lazy sessions. (M)
- [ ] `test/state/ai_conversation_list_controller_test.dart:56`: One test checks paging, chatOnly, a stale search race and the debounce. (M)
- [ ] `test/state/ai_conversation_list_controller_test.dart:217`: One test checks delete rollback, delete, pin, unpin, rename and a failed rename. (M)
- [ ] `test/ui/agent_session_view_test.dart:22`: One test checks the empty state, starters, header, footer, voice button and sending a starter. (M)
- [ ] `test/ui/agent_session_view_test.dart:98`: One test checks errorBuilder, reconnectingBuilder and the default SessionErrorState. (M)
- [ ] `test/ui/agent_session_view_test.dart:328`: One test checks tool calls, suggestions, composer slots, SourcesRow, attachments, MessageList and AgentSessionBuilder. (M)
- [ ] `test/ui/ai_translations_test.dart:116`: One test checks translated tool names, fallbacks, the agent title and a running call. (M)
- [ ] `test/ui/ai_translations_test.dart:161`: One test checks progress, summary, finished, declined and unnamed calls. (M)
- [ ] `test/ui/ai_translations_test.dart:274`: One test checks accepted key forms and a refused key. (M)
- [ ] `test/ui/ai_translations_test.dart:667`: One test checks three title fallbacks and the fromRequest constructor. (M)
- [ ] `test/ui/aligned_components_test.dart:15`: One test checks OfflineBanner, SessionErrorState offline and generic errors, and retry. (M)
- [ ] `test/ui/aligned_components_test.dart:66`: One test checks statuses, expired sign-in retry, the ticking duration and ShowToolCalls. (M)
- [ ] `test/ui/aligned_components_test.dart:146`: One test checks TeX formatting, markdown fences, reasoning, the composer menu, dictation and onShare. (M)
- [ ] `test/ui/aligned_components_test.dart:337`: One test checks fence caching and reduce-motion reveal, two different widgets. (M)
- [ ] `test/ui/aligned_components_test.dart:391`: One test checks every state of ToolApprovalCard and ToolAuthorizationCard. (M)
- [ ] `test/ui/aligned_components_test.dart:528`: One test checks elapsed time, canRetry rules, retry wiring and a trailing-slash attachment. (M)
- [ ] `test/ui/composer_attach_menu_test.dart:163`: One test checks that Camera adds a photo and that it is hidden without a camera. (S)
- [ ] `test/ui/composer_attach_menu_test.dart:330`: One test checks placement below a top field and a field with no room on either side. (S)
- [ ] `test/ui/composer_attach_menu_test.dart:381`: One test checks disabled item colors and the checkmark color. (S)
- [ ] `test/ui/composer_attachments_test.dart:206`: One test checks when send shows and that stop cancels. (S)
- [ ] `test/ui/floating_composer_test.dart:316`: One test checks Retry is tappable, the failure scrolls with little room and retry recovers. (S)
- [ ] `test/ui/generative_ui/ai_ui_host_test.dart:251`: One test checks thrown tool reasons and word or empty results. (S)
- [ ] `test/ui/generative_ui/ai_ui_host_test.dart:315`: One test checks passing arguments, a failing tool and an unknown tool. (S)
- [ ] `test/ui/reply_actions_test.dart:22`: One test checks regenerate asking again and four situations where it is hidden. (S)
- [ ] `test/ui/reply_actions_test.dart:72`: One test checks isLatestReply, rating through a custom row and empty actions. (S)
- [ ] `test/ui/suggestion_card_deck_test.dart:156`: One test checks picking a card, clearing on fold and closing on send. (S)

### Only include relevant details in a test

[Rule](../../TESTING.md#only-include-relevant-details-in-a-test) · 5

- [ ] `test/state/agent_session_controller_test.dart:83`: The keyed client, fake chat, controller and teardown (about 20 lines) are repeated inline in this and the next two tests, dwarfing the behavior. (M)
- Repeats the same inline chat, keyed client and teardown setup. (S)
  - [ ] `test/state/agent_session_controller_test.dart:119`
  - [ ] `test/state/agent_session_controller_test.dart:152`
- [ ] `test/ui/ai_translations_test.dart:292`: About 250 lines of messages, controllers and tree-walking helpers surround one assertion that nothing is left untranslated. (M)
- [ ] `test/ui/aligned_components_test.dart:230`: A 70-line PNG byte list sits in the middle of the test; extract it to a named fixture. (S)

### `group` is for shared preconditions, not for organizing a file

[Rule](../../TESTING.md#group-is-for-shared-preconditions-not-for-organizing-a-file) · 38

- [ ] `test/chat/ai_message_test.dart:8`: `group('AIToolCallPart')` is named after the class. (S)
- [ ] `test/chat/ai_message_test.dart:109`: `group('AIMessage')` is named after the class. (S)
- [ ] `test/chat/channel_state_test.dart:11`: `group('ChannelState')` is named after the class. (S)
- [ ] `test/chat/channel_sync_test.dart:104`: `group('AIChannelSync')` is named after the class. (S)
- [ ] `test/chat/channel_sync_test.dart:490`: `group('Photos & AgentRequestOptions')` is named after classes, and AgentRequestOptions is not tested in it. (S)
- [ ] `test/chat/chat_channel_test.dart:15`: `group('ChatChannel')` is named after the class. (S)
- [ ] `test/chat/chat_connection_test.dart:15`: `group('ChatConnection')` is named after the class. (S)
- [ ] `test/chat/chat_event_test.dart:17`: `group('ChatEvent')` is named after the class and also holds ChannelMessage.page and ChannelId tests. (S)
- [ ] `test/chat/session_chat_test.dart:35`: `group('chat')` is named after a method. (S)
- [ ] `test/chat/session_chat_test.dart:82`: `group('shownToolCall')` is named after a method. (S)
- [ ] `test/chat/session_chat_test.dart:180`: `group('LiveReasoning')` is named after the class. (S)
- [ ] `test/chat/session_chat_test.dart:312`: `group('LiveUI')` is named after the class. (S)
- [ ] `test/chat/steady_retry_strategy_test.dart:5`: `group('SteadyRetryStrategy')` is named after the class. (S)
- [ ] `test/flutter/flutter_platform_test.dart:10`: `group('FileGuestStore')` is named after the class. (S)
- [ ] `test/flutter/flutter_platform_test.dart:74`: `group('FlutterDeviceSignals')` is named after a class. (S)
- [ ] `test/state/agent_session_controller_test.dart:17`: `group('AgentSessionController')` is named after the class. (S)
- [ ] `test/state/ai_conversation_list_controller_test.dart:55`: `group('AIConversationListController')` is named after the class. (S)
- `group('AgentSessionView')` is named after the widget. (S)
  - [ ] `test/ui/agent_session_view_test.dart:21`
  - [ ] `test/ui/ai_markdown_image_loading_test.dart:181`
- [ ] `test/ui/agent_session_view_test.dart:686`: The group title leads with the widget name, and only part of it describes the shared precondition. (S)
- [ ] `test/ui/ai_markdown_image_loading_test.dart:14`: `group('AIMarkdownImageLoading')` is named after the class. (S)
- [ ] `test/ui/ai_translations_test.dart:60`: `group('AITranslations')` is named after the class. (S)
- [ ] `test/ui/ai_translations_test.dart:596`: `group('userFacingErrorMessage')` is named after a function. (S)
- [ ] `test/ui/ai_translations_test.dart:654`: `group('ToolApprovalCard')` is named after the widget. (S)
- [ ] `test/ui/component_themes_test.dart:26`: `group('composer')` organizes the file by component, not by a shared precondition. (S)
- [ ] `test/ui/component_themes_test.dart:130`: `group('attach menu')` organizes the file by component, not by a shared precondition. (S)
- [ ] `test/ui/component_themes_test.dart:176`: `group('conversation')` organizes the file by component, not by a shared precondition. (S)
- [ ] `test/ui/component_themes_test.dart:240`: `group('suggestions')` organizes the file by component, not by a shared precondition. (S)
- [ ] `test/ui/component_themes_test.dart:271`: `group('code block')` organizes the file by component, not by a shared precondition. (S)
- [ ] `test/ui/component_themes_test.dart:331`: `group('reasoning')` organizes the file by component, not by a shared precondition. (S)
- [ ] `test/ui/component_themes_test.dart:367`: `group('tool calls')` organizes the file by component, not by a shared precondition. (S)
- [ ] `test/ui/component_themes_test.dart:401`: `group('tool approval')` organizes the file by component, not by a shared precondition. (S)
- [ ] `test/ui/component_themes_test.dart:451`: `group('message attachments')` organizes the file by component, not by a shared precondition. (S)
- [ ] `test/ui/generative_ui/ai_ui_host_test.dart:127`: `group('AIUIHost')` is named after the class. (S)
- [ ] `test/ui/generative_ui/ai_ui_host_test.dart:483`: `group('AIUIComponentDefinition')` is named after the class. (S)
- [ ] `test/ui/generative_ui/ai_ui_session_view_test.dart:103`: `group('AgentSessionView(ui:)')` is named after a widget parameter. (S)
- [ ] `test/ui/message_list_test.dart:17`: `group('MessageList')` is named after the widget. (S)
- [ ] `test/ui/suggestion_card_deck_test.dart:40`: `group('DeckMorph')` is named after the class. (S)

## Found by script

### Imports the package's own files with `package:`. Use a relative import; another area is reached through its `<area>.dart`.

[Import conventions inside the package](../../STYLE_GUIDE.md#import-conventions-inside-the-package) · 41 · breaking: no

- [ ] `lib/src/state/agent_session_controller.dart`: 1
- [ ] `lib/src/state/ai_conversation_list_controller.dart`: 1
- [ ] `lib/src/state/dictation_controller.dart`: 1
- [ ] `lib/src/state/message_composer_controller.dart`: 1
- [ ] `lib/src/ui/agent_session_builder.dart`: 2
- [ ] `lib/src/ui/agent_session_view.dart`: 2
- [ ] `lib/src/ui/ai_message_parts_view.dart`: 2
- [ ] `lib/src/ui/ai_reply_actions_view.dart`: 1
- [ ] `lib/src/ui/ai_tool_call_view.dart`: 1
- [ ] `lib/src/ui/ai_translations.dart`: 1
- [ ] `lib/src/ui/assistant_message_item.dart`: 2
- [ ] `lib/src/ui/composer_attach_button.dart`: 2
- [ ] `lib/src/ui/composer_attachments.dart`: 2
- [ ] `lib/src/ui/composer_controls.dart`: 1
- [ ] `lib/src/ui/composer_dictation_button.dart`: 1
- [ ] `lib/src/ui/composer_dictation_field.dart`: 1
- [ ] `lib/src/ui/composer_media_picker.dart`: 1
- [ ] `lib/src/ui/composer_send_button.dart`: 1
- [ ] `lib/src/ui/generative_ui/ai_ui_component.dart`: 1
- [ ] `lib/src/ui/generative_ui/ai_ui_host.dart`: 1
- [ ] `lib/src/ui/generative_ui/ai_ui_renderer.dart`: 1
- [ ] `lib/src/ui/message_composer.dart`: 2
- [ ] `lib/src/ui/message_composer_props.dart`: 1
- [ ] `lib/src/ui/message_list.dart`: 2
- [ ] `lib/src/ui/previews.dart`: 2
- [ ] `lib/src/ui/session_error_state.dart`: 1
- [ ] `lib/src/ui/sources_row.dart`: 1
- [ ] `lib/src/ui/streaming_reasoning_view.dart`: 1
- [ ] `lib/src/ui/tool_approval_card.dart`: 1
- [ ] `lib/src/ui/tool_authorization_card.dart`: 1
- [ ] `lib/src/ui/tool_calls_panel.dart`: 1
- [ ] `lib/src/ui/user_message_item.dart`: 1

### Private members documented with `///`. Use `//`.

[Private members use `//`, not `///`](../../STYLE_GUIDE.md#private-members-use--not-) · 23 · breaking: no

- [ ] `lib/src/chat/ai_message_parts.dart`: `AIToolCallPart._live` (848), `_PartFields` (1098)
- [ ] `lib/src/chat/channel_sync.dart`: `AIChannelSync._answeredWhileAway` (285)
- [ ] `lib/src/chat/offline_error.dart`: `_offlineHints` (7)
- [ ] `lib/src/chat/photos.dart`: `Photos._concurrency` (23)
- [ ] `lib/src/chat/session_chat.dart`: `_furthest` (15), `LiveReasoning._add` (154), `LiveUI._showsLiveUI` (298)
- [ ] `lib/src/flutter/flutter_device_signals.dart`: `AppAndNetwork._current` (52), `AppAndNetwork._binding` (114), `AppAndNetwork._suspends` (129), `AppAndNetwork._isShown` (136)
- [ ] `lib/src/state/agent_session_controller.dart`: `AgentSessionController._shownAuthorizationCall` (1337)
- [ ] `lib/src/ui/ai_message_parts_view.dart`: `_toolName` (207)
- [ ] `lib/src/ui/ai_tool_call_view.dart`: `_toolName` (180)
- [ ] `lib/src/ui/composer_attach_button.dart`: `_MenuPlacement` (106), `_MessageComposerAttachButtonState._measure` (269)
- [ ] `lib/src/ui/composer_attachments.dart`: `_AttachmentPreview` (63)
- [ ] `lib/src/ui/message_list.dart`: `_MessageListState._turnCache` (175), `_MessageListState._asksAgain` (536)
- [ ] `test/chat/ai_message_test.dart`: `_message` (470), `_attachment` (491)
- [ ] `test/chat/session_chat_test.dart`: `_entry` (588)

### The first paragraph has more than one sentence. Move everything after the first sentence into its own paragraph.

[Dartdoc-specific requirements](../../STYLE_GUIDE.md#dartdoc-specific-requirements) · 142 · breaking: no

- [ ] `lib/src/chat/ai_message.dart`: `AIMessage.canAsk` (315)
- [ ] `lib/src/chat/ai_message_parts.dart`: `AIReasoningPart.status` (178), `AIToolCallPart.latestAnswer` (781), `AIToolCallPart.shown` (823)
- [ ] `lib/src/chat/ai_request_options.dart`: `AgentRequestOptions.maxOutputTokens` (182), `AIAgentActivity.text` (283), `AIAgentActivity.skills` (287)
- [ ] `lib/src/state/agent_session_controller.dart`: `AgentSessionController.fromSession` (90), `AgentSessionController.error` (324), `AgentSessionController.activeToolCalls` (333), `AgentSessionController.canSend` (343), `AgentSessionController.retry` (443), `AgentSessionController.canRetry` (466), `AgentSessionController.canClearError` (472), `AgentSessionController.clearError` (481), `AgentSessionController.createResponse` (500), `AgentSessionController.interrupt` (560)
- [ ] `lib/src/state/dictation_controller.dart`: `DictationController.isAvailable` (105), `DictationController.stop` (136)
- [ ] `lib/src/state/message_composer_controller.dart`: `MessageComposerController.maxAttachments` (29)
- [ ] `lib/src/ui/agent_session_view.dart`: `AgentSessionView.suggestionCards` (105), `AgentSessionView.suggestionCardsController` (119), `AgentSessionView.composerTrailingBuilder` (191), `AgentSessionView.enableVoiceDictation` (206), `AgentSessionView.imageLoading` (223), `AgentSessionView.showReconnectingBanner` (243), `AgentSessionView.showErrorBanner` (246), `AgentSessionView.showToolCalls` (249), `AgentSessionView.showReplyActions` (252)
- [ ] `lib/src/ui/ai_markdown_body.dart`: `AIMarkdownBody.mathBuilder` (78), `AIMarkdownBody.fenceBuilder` (81), `AIMarkdownBody.useDollarDelimitersForMath` (85), `AIMarkdownBody.imageLoading` (91)
- [ ] `lib/src/ui/ai_markdown_image_loading.dart`: `AIMarkdownImageLoading.custom` (18), `AIMarkdownImageLoading.hosts` (28), `AIMarkdownImageLoading.never` (36)
- [ ] `lib/src/ui/ai_message_parts_view.dart`: `AIMessagePartsView.canAsk` (38), `AIMessagePartsView.showToolCalls` (49)
- [ ] `lib/src/ui/ai_reply_actions_view.dart`: `ReplyActionsOptions.isLatestReply` (42)
- [ ] `lib/src/ui/ai_typing_indicator_view.dart`: `AITypingIndicatorView.text` (13)
- [ ] `lib/src/ui/assistant_message_item.dart`: `AssistantMessageItem.ui` (52), `AssistantMessageItem.imageLoading` (68), `AssistantMessageItem.onTapLink` (99)
- [ ] `lib/src/ui/attach_menu_theme.dart`: `AttachMenuThemeData.backgroundColor` (56), `AttachMenuThemeData.borderColor` (59), `AttachMenuThemeData.iconColor` (62), `AttachMenuThemeData.checkmarkColor` (65), `AttachMenuThemeData.optionTitleStyle` (68), `AttachMenuThemeData.optionDescriptionStyle` (71), `AttachMenuThemeData.optionOverlayColor` (75)
- [ ] `lib/src/ui/code_block_theme.dart`: `CodeBlockThemeData.backgroundColor` (50), `CodeBlockThemeData.headerBackgroundColor` (53), `CodeBlockThemeData.headerTextStyle` (57), `CodeBlockThemeData.textStyle` (61)
- [ ] `lib/src/ui/composer_attach_button.dart`: `MessageComposerAttachButton.enabled` (73)
- [ ] `lib/src/ui/composer_dictation_button.dart`: `MessageComposerDictationButton.enabled` (67)
- [ ] `lib/src/ui/composer_theme.dart`: `ComposerThemeData.backgroundColor` (65), `ComposerThemeData.borderColor` (68), `ComposerThemeData.textStyle` (71), `ComposerThemeData.placeholderStyle` (74), `ComposerThemeData.iconColor` (77), `ComposerThemeData.sendButtonBackgroundColor` (80), `ComposerThemeData.sendButtonIconColor` (84), `ComposerThemeData.chatOptionBackgroundColor` (88), `ComposerThemeData.chatOptionTextStyle` (91)
- [ ] `lib/src/ui/conversation_theme.dart`: `ConversationThemeData.userMessageBackgroundColor` (57), `ConversationThemeData.userMessageTextStyle` (60), `ConversationThemeData.assistantMessageTextStyle` (63), `ConversationThemeData.assistantMessageLinkColor` (66), `ConversationThemeData.assistantMessageTableBorderColor` (69), `ConversationThemeData.messageActionColor` (72), `ConversationThemeData.loadingIndicatorColor` (77), `ConversationThemeData.scrollButtonBackgroundColor` (81), `ConversationThemeData.scrollButtonIconColor` (85), `ConversationThemeData.scrollButtonBorderColor` (89)
- [ ] `lib/src/ui/floating_composer.dart`: `FloatingComposer` (10), `FloatingComposer.composer` (70)
- [ ] `lib/src/ui/generative_ui/ai_ui_component_definition.dart`: `AIUIComponentDefinition.parameters` (86)
- [ ] `lib/src/ui/generative_ui/ai_ui_host.dart`: `AIUIHosting.send` (32)
- [ ] `lib/src/ui/generative_ui/ai_ui_renderer.dart`: `AIUIRenderer.supports` (19), `AIUIRenderer.capabilities` (22)
- [ ] `lib/src/ui/generative_ui/ai_ui_tool_definition.dart`: `AIUIToolDefinition.toJson` (30)
- [ ] `lib/src/ui/message_attachments_theme.dart`: `MessageAttachmentsThemeData.imagePlaceholderColor` (52), `MessageAttachmentsThemeData.backgroundColor` (56), `MessageAttachmentsThemeData.borderColor` (59), `MessageAttachmentsThemeData.iconColor` (62), `MessageAttachmentsThemeData.nameStyle` (65)
- [ ] `lib/src/ui/message_composer.dart`: `MessageComposer.enableAttachments` (141), `MessageComposer.onPickAttachments` (149), `MessageComposer.enableVoiceDictation` (153), `MessageComposer.inputTrailingBuilder` (168), `MessageComposer.trailingBuilder` (181), `MessageComposer.hintText` (188), `MessageComposer.minLines` (195), `MessageComposer.maxLines` (198), `MessageComposer.textInputAction` (201), `MessageComposer.enabled` (204), `MessageComposer.safeArea` (207)
- [ ] `lib/src/ui/message_composer_props.dart`: `MessageComposerComponentProps.canSend` (63)
- [ ] `lib/src/ui/message_list.dart`: `MessageList.ui` (89), `MessageList.imageLoading` (102), `MessageList.showToolCalls` (128), `MessageList.showReplyActions` (131), `MessageList.actions` (134)
- [ ] `lib/src/ui/reasoning_theme.dart`: `ReasoningThemeData.titleStyle` (51), `ReasoningThemeData.textStyle` (55), `ReasoningThemeData.footnoteStyle` (58), `ReasoningThemeData.shimmerColor` (61), `ReasoningThemeData.ruleColor` (65), `ReasoningThemeData.maxExpandedHeight` (68)
- [ ] `lib/src/ui/session_error_state.dart`: `OfflineBanner.title` (123), `OfflineBanner.message` (126), `OfflineBanner.retryLabel` (129), `OfflineBanner.icon` (132), `SessionErrorState.isOffline` (231), `SessionErrorState.retryLabel` (240)
- [ ] `lib/src/ui/sources_row.dart`: `SourcesRow.maxChipWidth` (33)
- [ ] `lib/src/ui/streaming_message_view.dart`: `TypewriterController.typingSpeed` (58), `StreamingMessageView.mathBuilder` (174), `StreamingMessageView.imageLoading` (186), `StreamingMessageView.typingSpeed` (189)
- [ ] `lib/src/ui/streaming_reasoning_view.dart`: `StreamingReasoningView.expandedWhenDone` (91), `StreamingReasoningView.showsLiveReasoning` (94)
- [ ] `lib/src/ui/suggestion_card.dart`: `SuggestionCard.highlight` (37), `SuggestionCard.prompt` (44)
- [ ] `lib/src/ui/suggestion_card_deck.dart`: `SuggestionCardDeck.controller` (81)
- [ ] `lib/src/ui/suggestions_theme.dart`: `SuggestionsThemeData.backgroundColor` (44), `SuggestionsThemeData.textStyle` (47)
- [ ] `lib/src/ui/tool_approval_card.dart`: `ToolApprovalCard.toolName` (58)
- [ ] `lib/src/ui/tool_approval_theme.dart`: `ToolApprovalThemeData.titleStyle` (53), `ToolApprovalThemeData.messageStyle` (56), `ToolApprovalThemeData.backgroundColor` (60), `ToolApprovalThemeData.borderColor` (64), `ToolApprovalThemeData.accentColor` (67), `ToolApprovalThemeData.failureStyle` (71)
- [ ] `lib/src/ui/tool_call_theme.dart`: `ToolCallThemeData.titleStyle` (50), `ToolCallThemeData.detailStyle` (54), `ToolCallThemeData.accentColor` (57), `ToolCallThemeData.successColor` (60), `ToolCallThemeData.failureColor` (63)
- [ ] `lib/src/ui/tool_calls_panel.dart`: `ToolCallsPanel.showToolCalls` (48)
- [ ] `lib/src/ui/user_message_item.dart`: `UserMessageItem.isPending` (29)

### The doc of a `bool` doesn't start with "Whether".

[Documentation](../../STYLE_GUIDE.md#documentation) · 5 · breaking: no

- [ ] `lib/src/ui/ai_message_parts_view.dart`: `AIMessagePartsView.showToolCalls` (49)
- [ ] `lib/src/ui/assistant_message_item.dart`: `AssistantMessageItem.showToolCalls` (75)
- [ ] `lib/src/ui/message_composer.dart`: `MessageComposer.enabled` (204)
- [ ] `lib/src/ui/session_error_state.dart`: `SessionErrorState.isOffline` (231)
- [ ] `lib/src/ui/tool_calls_panel.dart`: `ToolCallsPanel.showToolCalls` (48)

### The doc says "you", "your" or "we".

[Use the passive voice; recommend, do not require](../../STYLE_GUIDE.md#use-the-passive-voice-recommend-do-not-require) · 7 · breaking: no

- [ ] `lib/src/ui/agent_session_view.dart`: 184
- [ ] `lib/src/ui/floating_composer.dart`: 14, 38
- [ ] `lib/src/ui/generative_ui/ai_ui_host.dart`: 233, 234
- [ ] `lib/src/ui/message_composer.dart`: 652
- [ ] `lib/src/ui/message_list.dart`: 932

### The doc says "simply".

[Use the passive voice; recommend, do not require](../../STYLE_GUIDE.md#use-the-passive-voice-recommend-do-not-require) · 1 · breaking: no

- [ ] `lib/src/ui/generative_ui/ai_ui_stage.dart`: 41

### The doc uses "e.g.", which Effective Dart asks to avoid. Write "such as" or "for example".

[Documentation](../../STYLE_GUIDE.md#documentation) · 17 · breaking: no

- [ ] `lib/src/chat/ai_message.dart`: 126, 174, 177
- [ ] `lib/src/chat/ai_message_parts.dart`: 347, 543, 546, 549, 669
- [ ] `lib/src/chat/ai_request_options.dart`: 33, 39, 119, 185
- [ ] `lib/src/state/message_composer_controller.dart`: 5, 26
- [ ] `lib/src/ui/agent_session_view.dart`: 214
- [ ] `lib/src/ui/code_block_view.dart`: 32
- [ ] `lib/src/ui/tool_authorization_card.dart`: 12

### British spelling in a comment or a Dart name. Values on the wire keep the backend's spelling and are not listed.

[Spelling](../../STYLE_GUIDE.md#spelling) · 45 · breaking: names: yes

- [ ] `lib/src/chat/ai_message_parts.dart`: 235, 776, 845, 855, 862
- [ ] `lib/src/chat/ai_request_options.dart`: 306, 308, 309, 310
- [ ] `lib/src/flutter/flutter_device_signals.dart`: 50, 79, 98, 107
- [ ] `lib/src/flutter/speech_recognizer.dart`: 68, 86
- [ ] `lib/src/state/agent_session_controller.dart`: 363, 848, 978, 1038, 1059, 1072, 1090, 1287, 1294
- [ ] `lib/src/state/dictation_controller.dart`: 150, 152, 206
- [ ] `lib/src/ui/agent_session_view.dart`: 429
- [ ] `lib/src/ui/ai_tool_call_view.dart`: 100, 105, 106
- [ ] `lib/src/ui/ai_translations.dart`: 211, 212, 426
- [ ] `lib/src/ui/composer_attach_button.dart`: 22
- [ ] `lib/src/ui/message_list.dart`: 57
- [ ] `lib/src/ui/suggestion_card_deck.dart`: 19, 28, 70, 73, 959
- [ ] `test/ui/aligned_components_test.dart`: 585

### Uses `++` or `--`.

[Prefer `+=` over `++`](../../STYLE_GUIDE.md#prefer--over-) · 90 · breaking: no

- [ ] `lib/src/chat/ai_message.dart`: 469, 489
- [ ] `lib/src/chat/ai_message_parts.dart`: 1180
- [ ] `lib/src/chat/channel_message.dart`: 131
- [ ] `lib/src/chat/channel_sync.dart`: 90, 293
- [ ] `lib/src/chat/chat_connection.dart`: 473
- [ ] `lib/src/chat/photos.dart`: 38, 50, 69, 80, 83
- [ ] `lib/src/chat/session_chat.dart`: 170, 271, 291
- [ ] `lib/src/flutter/file_guest_store_io.dart`: 39
- [ ] `lib/src/flutter/speech_recognizer.dart`: 218
- [ ] `lib/src/state/agent_session_controller.dart`: 636, 803, 948, 1369
- [ ] `lib/src/state/ai_conversation_list_controller.dart`: 67
- [ ] `lib/src/ui/agent_session_view.dart`: 806
- [ ] `lib/src/ui/ai_markdown_body.dart`: 117, 299
- [ ] `lib/src/ui/ai_math_view.dart`: 181, 217, 234, 243, 257, 260, 264, 265, 275, 283
- [ ] `lib/src/ui/ai_typing_indicator_view.dart`: 101
- [ ] `lib/src/ui/generative_ui/ai_ui_arguments.dart`: 212, 230
- [ ] `lib/src/ui/message_list.dart`: 737
- [ ] `lib/src/ui/reasoning_text.dart`: 167
- [ ] `lib/src/ui/streaming_reasoning_view.dart`: 222, 642
- [ ] `lib/src/ui/suggestion_card_deck.dart`: 479, 1106, 1147
- [ ] `lib/src/ui/tool_calls_panel.dart`: 99
- [ ] `test/chat/channel_sync_test.dart`: 81, 374, 375, 395
- [ ] `test/chat/chat_channel_test.dart`: 110, 356, 371
- [ ] `test/state/agent_session_controller_test.dart`: 66
- [ ] `test/support/chat_harness.dart`: 44, 123
- [ ] `test/support/fake_router.dart`: 87
- [ ] `test/support/fake_speech.dart`: 41, 56, 65, 71
- [ ] `test/support/fake_stream_chat.dart`: 221, 240
- [ ] `test/ui/aligned_components_test.dart`: 26, 30, 53, 343, 416, 417, 439, 440, 458, 459, 475, 476, 501, 502
- [ ] `test/ui/composer_attach_menu_test.dart`: 447
- [ ] `test/ui/composer_attachments_test.dart`: 41, 62, 100, 216
- [ ] `test/ui/floating_composer_test.dart`: 61, 81, 141, 177, 209, 221, 264
- [ ] `test/ui/message_list_test.dart`: 108

### Marked `@visibleForTesting`. Test through the public API, or prefix the name with `debug`.

[Avoid `@visibleForTesting`](../../STYLE_GUIDE.md#avoid-visiblefortesting) · 7 · breaking: no

- [ ] `lib/src/chat/chat_connection.dart`: `SteadyRetryStrategy` (585)
- [ ] `lib/src/chat/part_issues.dart`: `debugPartIssueReporter` (7), `debugResetPartIssues` (35)
- [ ] `lib/src/flutter/speech_recognizer.dart`: `SpeechRecognizer.debugUse` (39), `SpeechRecognizer.normalizeLevel` (291)
- [ ] `lib/src/ui/ai_markdown_body.dart`: `debugClearFenceCaches` (37)
- [ ] `lib/src/ui/reasoning_text.dart`: `ReasoningTextReveal.tick` (161)

### A private library-level constant without the `_k` prefix, where the same package uses `_k` elsewhere.

[Begin global constant names with the prefix `k`](../../STYLE_GUIDE.md#begin-global-constant-names-with-the-prefix-k) · 17 · breaking: no

- [ ] `lib/src/chat/ai_message_parts.dart`: `_uiCustomDataKey` (81), `_uiSupportedVersion` (84)
- [ ] `lib/src/chat/offline_error.dart`: `_offlineHints` (8)
- [ ] `lib/src/chat/session_chat.dart`: `_furthest` (16)
- [ ] `lib/src/ui/ai_markdown_body.dart`: `_bullets` (228)
- [ ] `lib/src/ui/composer_attach_menu.dart`: `_disabledOpacity` (205)
- [ ] `lib/src/ui/generative_ui/ai_ui_host.dart`: `_receiving` (386), `_removing` (387), `_building` (388), `_disposing` (389)
- [ ] `lib/src/ui/generative_ui/openable_link.dart`: `_spaces` (28)
- [ ] `lib/src/ui/message_list.dart`: `_turnGap` (842), `_partGap` (843)
- [ ] `lib/src/ui/previews.dart`: `_previewSuggestions` (49)
- [ ] `lib/src/ui/suggestion_card_deck.dart`: `_listTop` (108), `_projection` (110), `_tileSize` (865)

### The callback or builder takes several values, so the next one is a breaking change. Pass one details or props object.

[Pass callbacks and builders a single details object](../../style_guides/API_DESIGN.md#pass-callbacks-and-builders-a-single-details-object) · 14 · breaking: yes

- [ ] `lib/src/state/agent_session_controller.dart`: `AgentSessionController.new(_onRate)` (51), `AgentSessionController.create(_onRate)` (77), `AgentSessionController.fromSession(onRate)` (99), `AgentSessionController.preview(_onRate)` (128)
- [ ] `lib/src/ui/agent_session_builder.dart`: `AgentSessionBuilder.new(builder)` (156)
- [ ] `lib/src/ui/agent_session_view.dart`: `AgentSessionView.new(suggestionsBuilder)` (62), `AgentSessionView.new(connectionFailedBuilder)` (69), `AgentSessionView.new(errorBuilder)` (70), `AgentSessionView.new(assistantMessageBuilder)` (85)
- [ ] `lib/src/ui/ai_markdown_body.dart`: `MarkdownTapLinkCallback` (16), `MathBuilder` (19), `CodeFenceBuilder` (23)
- [ ] `lib/src/ui/message_composer.dart`: `AIComposerSendCallback` (22)
- [ ] `lib/src/ui/message_list.dart`: `MessageList.new(assistantMessageBuilder)` (71)

### A record type in the public API. Use a named class.

[Wrap values that might grow](../../style_guides/API_DESIGN.md#wrap-values-that-might-grow) · 4 · breaking: yes

- [ ] `lib/src/chat/ai_message_parts.dart`: `MessagePart.parseAll(attachments)` (1038)
- [ ] `lib/src/chat/photos.dart`: `Photos.trySources` (57)
- [ ] `lib/src/chat/session_chat.dart`: `LiveUIMessage` (198), `LiveUI.overlay(messages)` (267)

### A narrower type than needed: `EdgeInsetsGeometry` allows directional padding.

[Accept the most general type that works](../../style_guides/API_DESIGN.md#accept-the-most-general-type-that-works) · 4 · breaking: yes

- [ ] `lib/src/ui/agent_session_view.dart`: `AgentSessionView.new(padding)` (93), `AgentSessionView.padding` (259)
- [ ] `lib/src/ui/message_list.dart`: `MessageList.new(padding)` (81), `MessageList.padding` (158)

### A public class with no class modifier, so anyone can extend and implement it. Choose `final`, `base` or `interface`.

[Don't add abstract members to types consumers implement](../../style_guides/API_DESIGN.md#dont-add-abstract-members-to-types-consumers-implement) · 17 · breaking: yes

- [ ] `lib/src/state/dictation_controller.dart`: `DictationController` (40)
- [ ] `lib/src/state/message_composer_controller.dart`: `MessageComposerController` (6)
- [ ] `lib/src/ui/ai_theme.dart`: `AITheme` (36)
- [ ] `lib/src/ui/ai_translations.dart`: `AITranslations` (42), `DefaultAITranslations` (267), `AITranslationsDelegate` (551)
- [ ] `lib/src/ui/attach_menu_theme.dart`: `AttachMenuThemeData` (44)
- [ ] `lib/src/ui/code_block_theme.dart`: `CodeBlockThemeData` (41)
- [ ] `lib/src/ui/composer_theme.dart`: `ComposerThemeData` (51)
- [ ] `lib/src/ui/conversation_theme.dart`: `ConversationThemeData` (42)
- [ ] `lib/src/ui/message_attachments_theme.dart`: `MessageAttachmentsThemeData` (42)
- [ ] `lib/src/ui/reasoning_theme.dart`: `ReasoningThemeData` (40)
- [ ] `lib/src/ui/streaming_message_view.dart`: `TypewriterController` (51)
- [ ] `lib/src/ui/suggestion_card.dart`: `SuggestionCard` (13)
- [ ] `lib/src/ui/suggestions_theme.dart`: `SuggestionsThemeData` (40)
- [ ] `lib/src/ui/tool_approval_theme.dart`: `ToolApprovalThemeData` (42)
- [ ] `lib/src/ui/tool_call_theme.dart`: `ToolCallThemeData` (40)

### A long `&&`/`||` chain over separate checks. Write one early return per check.

[Prefer early returns](../../STYLE_GUIDE.md#prefer-early-returns) · 10 · breaking: no

- [ ] `lib/src/chat/ai_message_parts.dart`: `AIToolAuthorization._isFragmentSafe` (591), `AIToolCallPart.isAwaitingApproval` (747), `AIToolCallPart.isAwaitingAuthorization` (755)
- [ ] `lib/src/chat/chat_connection.dart`: `ChatFailed.isRefusal` (57)
- [ ] `lib/src/state/agent_session_controller.dart`: `AgentSessionController.isStartingSession` (303)
- [ ] `lib/src/ui/agent_session_view.dart`: `AgentSessionView._isConnecting` (274), `AgentSessionView._build` (461)
- [ ] `lib/src/ui/message_composer.dart`: `_MessageComposerState._isExpanded` (251)
- [ ] `lib/src/ui/message_composer_props.dart`: `MessageComposerComponentProps.canSend` (68)
- [ ] `lib/src/ui/streaming_message_view.dart`: `._isDesktopDeviceOrWeb` (14)

### The setter's argument isn't called `value`.

[Prefer naming the argument to a setter `value`](../../STYLE_GUIDE.md#prefer-naming-the-argument-to-a-setter-value) · 1 · breaking: no

- [ ] `lib/src/ui/streaming_message_view.dart`: `TypewriterController.text` (68)

### Paints a `BoxShadow` where Material elevation should be used.

[Elevation and shadows](../../STYLE_GUIDE.md#elevation-and-shadows) · 5 · breaking: visible change

- [ ] `lib/src/ui/ai_tool_call_view.dart`: 207
- [ ] `lib/src/ui/composer_attach_menu.dart`: 84
- [ ] `lib/src/ui/message_composer.dart`: 516
- [ ] `lib/src/ui/suggestion_card_deck.dart`: 707
- [ ] `lib/src/ui/tool_approval_card.dart`: 251

### Uses `setUp`. Call a local helper inside each test.

[Make each test entirely self-contained](../../STYLE_GUIDE.md#make-each-test-entirely-self-contained) · 14 · breaking: no

- [ ] `test/chat/chat_channel_test.dart`: 17
- [ ] `test/chat/chat_connection_test.dart`: 17
- [ ] `test/chat/session_chat_test.dart`: 37
- [ ] `test/flutter/flutter_platform_test.dart`: 13, 75
- [ ] `test/flutter/speech_recognizer_test.dart`: 17
- [ ] `test/state/agent_session_controller_test.dart`: 21
- [ ] `test/state/dictation_controller_test.dart`: 11
- [ ] `test/ui/agent_session_view_test.dart`: 690
- [ ] `test/ui/ai_markdown_image_loading_test.dart`: 16
- [ ] `test/ui/component_themes_test.dart`: 28, 132
- [ ] `test/ui/composer_attach_menu_test.dart`: 70
- [ ] `test/ui/composer_dictation_test.dart`: 17

### Uses `tearDown`. Use `addTearDown` where the resource is created.

[Make each test entirely self-contained](../../STYLE_GUIDE.md#make-each-test-entirely-self-contained) · 11 · breaking: no

- [ ] `test/chat/chat_channel_test.dart`: 18
- [ ] `test/chat/chat_connection_test.dart`: 18
- [ ] `test/chat/session_chat_test.dart`: 38
- [ ] `test/flutter/flutter_platform_test.dart`: 17, 76
- [ ] `test/state/agent_session_controller_test.dart`: 27
- [ ] `test/ui/agent_session_view_test.dart`: 696
- [ ] `test/ui/component_themes_test.dart`: 29, 133
- [ ] `test/ui/composer_attach_menu_test.dart`: 71
- [ ] `test/ui/composer_dictation_test.dart`: 23

### Waits with `Future.delayed`. Wait for the event, or use `fake_async`.

[Never add timeouts, and avoid other race conditions](../../STYLE_GUIDE.md#never-add-timeouts-and-avoid-other-race-conditions) · 12 · breaking: no

- [ ] `test/chat/channel_sync_test.dart`: 245
- [ ] `test/chat/chat_channel_test.dart`: 184
- [ ] `test/chat/chat_connection_test.dart`: 125, 156, 175, 194, 196, 226
- [ ] `test/support/fake_router.dart`: 274, 290
- [ ] `test/support/fake_stream_chat.dart`: 168
- [ ] `test/ui/agent_session_view_test.dart`: 785

### Puts its own timeout on a wait. The runner's timeout in `dart_test.yaml` already ends a hung test.

[Never add timeouts, and avoid other race conditions](../../STYLE_GUIDE.md#never-add-timeouts-and-avoid-other-race-conditions) · 1 · breaking: no

- [ ] `test/support/fake_router.dart`: 252

### No golden test

[Golden tests](../../STYLE_GUIDE.md#golden-tests) · 29

No golden test. The golden setup itself (`alchemist`, the test config, the `update_goldens` workflow) comes first.

- [ ] `AIMarkdownBody`
- [ ] `AIMathView`
- [ ] `AIMessagePartsView`
- [ ] `AIReplyActionsView`
- [ ] `AIToolCallView`
- [ ] `AITypingIndicatorView`
- [ ] `AIUIEntrance`
- [ ] `AIUIView`
- [ ] `AgentSessionView`
- [ ] `AssistantMessageItem`
- [ ] `CodeBlockView`
- [ ] `DefaultSessionEmptyState`
- [ ] `FloatingComposer`
- [ ] `MessageAttachmentsView`
- [ ] `MessageComposer`
- [ ] `MessageComposerAttachButton`
- [ ] `MessageComposerDictationButton`
- [ ] `MessageList`
- [ ] `OfflineBanner`
- [ ] `SessionErrorState`
- [ ] `SourcesRow`
- [ ] `StreamingMessageView`
- [ ] `StreamingReasoningView`
- [ ] `SuggestionCardDeck`
- [ ] `SuggestionsView`
- [ ] `ToolApprovalCard`
- [ ] `ToolAuthorizationCard`
- [ ] `ToolCallsPanel`
- [ ] `UserMessageItem`

### No Widgetbook use-case

[Component structure](../../STYLE_GUIDE.md#component-structure) · 6

Not used by name in `examples/widgetbook`; some show there inside a larger view.

- [ ] `MessageComposerAttachButton`
- [ ] `MessageComposerDictationButton`
- [ ] `FloatingComposer`
- [ ] `AIUIEntrance`
- [ ] `DefaultSessionEmptyState`
- [ ] `SuggestionCardDeck`
