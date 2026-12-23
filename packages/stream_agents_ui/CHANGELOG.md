## Upcoming

💥 Breaking

- `AgentSessionView.connectionFailedBuilder` builds from the `SessionConnectionFailed` the view
  shows, with its `message`, `cause` and `isOffline`, rather than from the `AgentsException`: read
  `failed.cause` for what it was given before.
- `AgentSessionController.status` and `AgentSessionSnapshot.status` are a `ThinkingStatus`, and
  `AgentSessionController.preview` takes one as `status`, rather than an `AIConversationStatus`:
  `ready` is `ThinkingStatusIdle`, `submitted` is `ThinkingStatusThinking`, `streaming` is
  `ThinkingStatusStreaming`, `error` is `ThinkingStatusError`, and `isAnswering` is `isBusy`.
  Older messages that failed to load are a `ThinkingStatusError` until the next question, where
  the status stayed `ready` before.
- `stream_agents_ui` no longer depends on `stream_chat`; it reads the conversation's channel
  itself. An app that also uses Stream Chat adds `stream_chat` on its own.
- `agents.useChat(client)` is removed. `session.chat()` and `session.shownToolCall(...)` are
  internal, `SessionChat` and `LiveReasoning` are no longer exported, and `AIMessage.message` is
  removed. Its replacements: `AgentSessionController.decideTool` answers a tool call approval,
  and an `AIMessage` carries what its `stream_chat` `Message` was read for: `role`, `text`, `parts`,
  `attachments`, `customData` and `canAsk`.
- `LiveUI.overlay(...)` takes a `List<LiveUIMessage>`, each message's id and custom data
  (`messages.map((m) => (id: m.id, custom: m.extraData)).toList()` for `stream_chat`'s `Message`s),
  rather than a `List<Message>`. A message's overlay is kept by the identity of its custom map.
- The widgets take their colors from Stream's design tokens: the `StreamTheme` of `stream_core_flutter` on `ThemeData.extensions`, or its defaults for the app's brightness when there is none. `stream_agents_ui` depends on `stream_core_flutter` and re-exports `StreamTheme`, `StreamColorScheme` and `StreamThemeExtension`.
- Removed `AIToolCallPart.displayName`, which named an untitled call in English whatever the app's
  locale. Use `call.displayTitleText ?? AITranslations.of(context).toolName(call.name)`.
- The calls `AIToolCallPart.latestAnswer` returns keep what a running call is doing in `progress`,
  rather than in `displayTitle` with the tool's name moved into `summary`. On those calls
  `displayTitle` is the agent's title and `summary` only says why a call failed. Tool calls read
  from a reply's message parts are unchanged: their `summary` still holds a running call's progress.
  The tool calls panel titles a running call by its progress, with the call's title or tool name
  under it, as before.
- `AITheme` holds only component themes, on top of those tokens, and each component theme has a widget that overrides it for the widgets below it, such as `ComposerTheme`:
  - Removed its token fields (`backgroundColor`, `surfaceColor`, `surfaceSubtleColor`, `borderColor`, `borderSubtleColor`, `primaryColor`, `onPrimaryColor`, `textPrimaryColor`, `textSecondaryColor`, `textTertiaryColor`, `errorColor`, `successColor`, `warningColor`), its `AITheme.light()`, `AITheme.dark()` and `AITheme.brand()` factories, `AITheme.maybeOf` and `toThemeData()`.
  - `AITheme.of` returns the registered theme, or an empty one, rather than one with every field filled in.
  - `AITheme.copyWith` and `AITheme.lerp` are generated and return `ThemeExtension<AITheme>`, as `ThemeExtension`'s own do; cast back to `AITheme` to read a component theme from the result.
  - Its component fields moved into the component themes, named after the other Agent SDKs':

| Before | After |
|---|---|
| `composerFillColor` | `composerTheme.backgroundColor` |
| `composerBorderColor` | `composerTheme.borderColor` |
| `composerIconColor` | `composerTheme.iconColor` |
| `composerSendColor` | `composerTheme.sendButtonBackgroundColor` |
| `composerActionForegroundColor` | `composerTheme.sendButtonIconColor`, which left unset is black or white to read on a `sendButtonBackgroundColor` of the app's own |
| `composerStopColor` | gone: the stop button takes the send button's colors, as in the Agent SDK design |
| `userBubbleColor` | `conversationTheme.userMessageBackgroundColor` |
| `userBubbleTextStyle` | `conversationTheme.userMessageTextStyle` |
| `assistantTextStyle` | `conversationTheme.assistantMessageTextStyle` |
| `codeBlockBackgroundColor` | `codeBlockTheme.backgroundColor` |
| `codeBlockHeaderColor` | `codeBlockTheme.headerBackgroundColor` |
| `codeBlockLabelColor` | the color of `codeBlockTheme.headerTextStyle` |
| `codeBlockTextColor` | the color of `codeBlockTheme.textStyle` |
| `reasoningRuleColor` | `reasoningTheme.ruleColor` |
| `reasoningAccentColor` | `reasoningTheme.shimmerColor` |
| `reasoningMaxExpandedHeight` | `reasoningTheme.maxExpandedHeight` |
| `suggestionBackgroundColor` | `suggestionsTheme.backgroundColor` |
| `suggestionTextStyle` | `suggestionsTheme.textStyle` |
| `suggestionBorderColor` | gone: suggestions have no edge |

- The voice palette follows the `StreamTheme`'s `accentPrimary`, where `AITheme.brand` used to tint it, and no longer takes a second color from a brand's `ColorScheme.secondary`. `VoiceTheme` changed too: see `stream_agents_voice`'s changelog.
- `MessageComposer.onVoicePressed` and `AgentSessionView.onVoicePressed` are gone: the SDK no longer draws a voice button. Build the app's own button with `MessageComposer.trailingBuilder`, or with `AgentSessionView.composerTrailingBuilder`.
- `MessageComposer`'s `+` button opens the attach menu of the Agent SDK design rather than a bottom sheet: from the top, Camera, where the device has one, then Photos, then the chat options. It opens above the field, or below it when there is more room there, and scrolls when it can't show whole. Its items read `AITranslations.camera` and `photos`. Tapping the button again or anywhere outside, going back, or Escape closes the menu.
- The `+` button shows by default, and Photos opens the system photo picker for up to what the composer still takes, with no library permission, and Camera the camera, through `image_picker`. An app drops its own picker, or passes it as `onPickAttachments` to use it for Photos instead. `AIAttachmentPicker`, the type of `onPickAttachments`, takes the room left in the composer as a second argument, `limit`; photos past it are not added. Set `enableAttachments: false`, on `MessageComposer` or `AgentSessionView`, to show no `+` button.
- `stream_agents_ui` depends on `image_picker` and `device_info_plus`. Every iOS app sets `NSPhotoLibraryUsageDescription` and `NSCameraUsageDescription` in its `Info.plist`, even one that hides the `+` button: App Store review asks for both from any app that includes `image_picker`. Photos still asks for no library access while the app runs.
- `MessageComposer` follows the Agent SDK design's field: the `+` button sits at its start and the send button at its end, inside it. The `+` is a 32 icon button with no fill or edge that shows a cross on `backgroundSelected` while its menu is open. Empty and unfocused, the field is one line; focused or holding something, its text spans it and the buttons sit in a row below. With no button to put in that row, the field stays a single row that grows with its text.
- `MessageComposer.leading` and `trailing`, widgets placed before and after the field, are now `leadingBuilder` and `trailingBuilder`, which build their widget from the composer's props and place it inside the field. `leadingBuilder` builds what sits at the start of the field, in place of the `+` button. `trailingBuilder` builds what sits in the send button's place whenever neither the send nor the stop button shows, such as a voice button. To keep a widget outside the field, such as the `+` button, place it beside the composer in a `Row`.

```dart
// Before
MessageComposer(session: session, trailing: voiceButton)

// After
MessageComposer(session: session, trailingBuilder: (context, props) => voiceButton)

// The `+` outside the field
Row(
  crossAxisAlignment: CrossAxisAlignment.end,
  children: [
    MessageComposerAttachButton(controller: session.composer),
    Expanded(child: MessageComposer(session: session, enableAttachments: false)),
  ],
)
```

- `MessageComposer` dictates with the device's speech recognizer, through `speech_to_text`: a microphone button in its field, before the send button, starts and stops it. While it listens, the field shows a waveform of the microphone in place of the text, a button that cancels the dictation and puts the text back in place of the `+` button, and the stop and send buttons. What is heard goes after the text. Stop shows "Transcribing…" until the last of what was heard comes in, then the field with it; Send does the same, then sends it all. Set `enableVoiceDictation: false`, on `MessageComposer` or `AgentSessionView`, to show no microphone button. It recognizes the device's language and stops after the platform's default pause; to set a `locale` or a `silenceTimeout`, build `MessageComposerDictationButton.fromProps(props, locale: …, silenceTimeout: …)` in the new `inputTrailingBuilder`. The static `DictationController.requestPermission()` asks for the permissions ahead of the first dictation.
- `MessageComposer.onDictate` and `isDictating`, and `AgentSessionView`'s, are gone with the built-in dictation.
- `MessageComposer.allowSendWhileGenerating` is gone: while the agent replies, the send button's place always holds the stop button.
- An app declares why it dictates, even one that sets `enableVoiceDictation: false`, as the speech recognizer is still linked: `NSMicrophoneUsageDescription` and `NSSpeechRecognitionUsageDescription` in its iOS and macOS `Info.plist`, which iOS requires before it asks, plus the `com.apple.security.device.audio-input` entitlement on macOS, and `RECORD_AUDIO` and a `<queries>` entry for `android.speech.RecognitionService` in its Android manifest.
- `AgentSessionView` floats the composer, suggestions and error banner over the conversation, which scrolls on beneath them. A list from `messageListBuilder` keeps clear of them with `MediaQuery.paddingOf(context).bottom`.
- `MessageList` adds the bottom of `MediaQuery.padding` on top of its `padding`, so its last turn keeps clear of a composer floating over it. Unlike a `ListView`, which uses that padding only in place of a null `padding`, it adds it to an explicit one too. Above a composer in a `Column`, wrap the `MessageList` in `MediaQuery.removePadding`, or it keeps the bottom safe area clear twice:

  ```dart
  // Before
  Column(children: [
    Expanded(child: MessageList(controller: controller)),
    MessageComposer(session: controller),
  ]);

  // After
  Column(children: [
    Expanded(
      child: MediaQuery.removePadding(
        context: context,
        removeBottom: true,
        child: MessageList(controller: controller),
      ),
    ),
    MessageComposer(session: controller),
  ]);
  ```
- `MessageComposer`'s `padding` is 16 on every side, after the Agent SDK design. It was `EdgeInsets.fromLTRB(12, 8, 12, 12)`: pass that to keep the old spacing.
- `AITypingIndicatorView.text`, `OfflineBanner.retryLabel` and `SessionErrorState.retryLabel` are
  nullable and default to the translations.
- `AIAgentActivity.text` is no longer set to "Working on …": `AIAgentActivity.skills` names the
  skills instead. A view that showed `activity.text` shows
  `activity.text ?? AITranslations.of(context).workingOn(activity.skills)`; the views show `text`
  over `skills` when both are set.
- `userFacingErrorMessage` requires the `translations` its texts come from: pass
  `AITranslations.of(context)`.
- Photos that could not be read fail the send with `UnreadablePhotosException`, said with
  `AITranslations.photosNotRead`, rather than a `ConfigurationException`.
- `replyActionsBuilder` on `MessageList`, `AgentSessionView` and `AssistantMessageItem` builds from
  `ReplyActionsOptions`: the reply, whether it is the latest, and its `AIReplyActions`.
- A question that failed to send stays shown with the error, rather than going back to the
  composer: Retry sends it again and Dismiss takes it back. One whose photos could not be read
  offers no Retry, and Dismiss puts it back in the composer without those photos.
- `AgentSessionController.sendUIAction` is removed: use `createResponse(action.label, uiAction:
  action.json)`, which shows, fails and is retried like any question.
- `AgentSessionController.send` sends its text trimmed, and nothing without text or an attachment.
  It waits for a session still opening, and opens again one that failed to open.
- `AgentSessionController.stop` takes back a question waiting for its session, and puts its text
  in the composer unless it carried a `uiAction`.
- `AIMessage.uiDocument` and `AIUIDocument` are removed: a reply's UI is its last part,
  `MessagePart.ui` (`AIUIPart`).
- `AIUIPart.content` is always a `String`, JSON as its text. UI with no or a blank `format` is
  none rather than OpenUI, and a blank `version` is none.
- `AIMessage.parts` ends with the reply's `ui` part, when it wrote UI: a view of its own that goes
  through the parts skips it, as `part.ui != null`. `MessagePart.tryParse` returns `null` for an
  `ai_ui` attachment, since a reply's UI comes from its custom data.
- A reply with only UI, and no text, steps, attachments or sources, is left out of `MessageList`
  when no renderer of its `ui:` host reads it, or there is no host. Debug builds say why.
- `AssistantMessageItem` shows the reply actions once the reply's UI has finished streaming too,
  and for a reply with only attachments.
- `uiBuilder` and `AIUIBuilder` are removed from `AgentSessionView`, `MessageList` and
  `AssistantMessageItem`. An `AIUIHost` given as `ui:` draws a reply's UI; to draw a format of
  your own, give the host an `AIUIRenderer` for it.
- `AIUIAction.toJson()` is the `json` getter.
- `AgentRequestOptions.uiAction` is removed: pass `uiAction` to `createResponse`.
- `AgentSessionController.retry` acts on what failed, in this order: it opens again a session that
  failed to open, sending the question that waited for it, or whose socket stopped for good, which
  another session from `createSession` replaces; it sends again a question that failed to send, and
  loads again older messages that failed to load; and it opens again the chat that stopped following
  the conversation. A replacement that carries on the same session, as
  `agents.sessions.attach(id, start: false)` makes, keeps the conversation and a question still
  waiting for its reply, and a new one starts an empty conversation. An error trying again cannot
  help with (`canRetry` false on `ThinkingStatusError`) is dismissed instead. A Retry tapped while
  one runs waits for it.
- `AgentSessionController.clearError` leaves a failure to open alone, and `canClearError` is false
  for one: it stays until `retry` or the next question opens the session again. A banner of your
  own offers Retry for a `SessionConnectionFailed`, and Dismiss only for a `ThinkingStatusError`.
- `AgentSessionController.session` is the session as soon as `createSession` made it, or the one
  given to `fromSession`, rather than only once it is open, and `null` once the controller is
  closed. Read `connection` to tell whether it is open.
- Removed the unnamed `AgentSessionController` constructor: make the controller with
  `AgentSessionController.create`, or with `AgentSessionController.fromSession` for a session the
  app already has. The controller no longer opens a session while the person writes, no longer
  deletes one nothing was asked in, and keeps one that failed to open, which the next attempt opens
  again. An app that wants a session opened while the first message is written, or an unused one
  deleted, does it itself:

| Before | After |
|---|---|
| `AgentSessionController(agents: agents)` | `AgentSessionController.create(createSession: agents.chat)` |
| `agent: 'support'` | `createSession: () => agents.agent('support').chat()` |
| `sessionId: id` | `createSession: () => agents.sessions.attach(id, tools: tools, start: false)` |
| `tools:` and `options:` | `createSession: () => agents.chat(tools: tools, options: options)` |
| `autoOpen: false` | `startsImmediately: false` |
| `lazy: true` | `startsImmediately: false`: the session opens once the person asks something, starts voice or `open` is called. To open it while the first message is written, call `open` from a listener on `composer` |
| a `lazy` session nothing was asked in, deleted on `close` | `agents.sessions.delete(id)` after `close`, in the app |
| Retry after the session's socket stopped for good carried the conversation on | a `createSession` that attaches to the session it made first, with `agents.sessions.attach(id, tools: tools, start: false)` |
| `onSessionStarted` | listen to the controller and read `session` and `messages` |

- `MessageComposer` is enabled unless `enabled` says otherwise, rather than following the
  session: pass `enabled` to disable it. Regenerate shows whenever the agent is not answering,
  while the session connects included.
- A send that failed while offline shows in the error banner, with Retry and Dismiss, rather than
  in `OfflineBanner`.

Migrating:

```dart
// Before
MaterialApp(
  theme: AITheme.brand(primary: brand).toThemeData(),
  darkTheme: AITheme.brand(primary: brand, brightness: Brightness.dark).toThemeData(),
);

// After
MaterialApp(
  theme: ThemeData(
    extensions: [
      StreamTheme(
        colorScheme: StreamColorScheme.light(
          brand: .fromColor(brand, brightness: .light),
          accentPrimary: brand,
        ),
      ),
    ],
  ),
  darkTheme: ThemeData(
    brightness: Brightness.dark,
    extensions: [
      StreamTheme(
        colorScheme: StreamColorScheme.dark(
          brand: .fromColor(brand, brightness: .dark),
          accentPrimary: brand,
        ),
      ),
    ],
  ),
);
```

The `brand` swatch tints what follows the brand rather than the accent, such as the person's message bubble, and links and the subtle accents follow `accentPrimary`. `accentPrimary: brand` keeps the brand's exact color, which the swatch shifts onto its scale. `textOnAccent` is the color on `accentPrimary`, and stays white: an app whose accent is light sets `textOnAccent: Colors.black` too.

`toThemeData()` also set Material's `colorScheme`, scaffold and app bar from those colors. An app whose own Material widgets relied on it sets them on its `ThemeData`, from the same `StreamColorScheme` (`examples/flutter_demo` shows one way).

A color read from `AITheme.of(context)` is read from `context.streamColorScheme`: `primaryColor` is `accentPrimary`, `onPrimaryColor` is `textOnAccent`, `backgroundColor` is `backgroundApp`, `surfaceColor` is `backgroundSurface`, `surfaceSubtleColor` is `backgroundSurfaceSubtle`, `borderColor` is `borderDefault`, `borderSubtleColor` is `borderSubtle`, `textPrimaryColor`, `textSecondaryColor` and `textTertiaryColor` are `textPrimary`, `textSecondary` and `textTertiary`, and `errorColor`, `successColor` and `warningColor` are `accentError`, `accentSuccess` and `accentWarning`. A component's own colors and text styles stay on `AITheme`'s component themes; a text style set there is laid over the token-colored default, so one that sets only a size keeps its color.

✅ Added

- `AgentSessionController.hasMessages`: whether the conversation shows anything, a message or a
  question waiting to be sent.
- `AIUIHost` and `AIUIView`: draw the UI an agent writes in its replies (A2UI or OpenUI Lang) with
  the renderers of `stream_agents_a2ui` and `stream_agents_openui`, and send what the person does
  in it back with `AgentSessionController.createResponse(action.label, uiAction: action.json)`.
  `AgentSessionView`, `MessageList` and `AssistantMessageItem` take one as `ui:`.
- `AIUIAction.customData`: the action under `ai_ui_action`, for a chat that carries it on the
  person's message.
- `AIUIComponent` and `AIUIComponentDefinition`: the app's own components the agent places, with
  `AIUIArguments`, `AIUIParameter`, `AIUIParameterType`, `AIUIComponentEvent`,
  `AIUIComponentContext` and `AIUIEntrance`.
- `AIUIRenderer` and `AIUIEngine`: draw a format of the app's own. `AIUIHosting` is what a renderer
  and the app's components reach of the host.
- `AIUIToolDefinition` and `AIUIToolException`: the app's tools a reply's UI runs on the device
  through `AIUIHost(tools:)`.
- `MessagePart.ui` and `AIUIPart`: a reply's UI, the last of its parts.
- `replyShows`: whether a reply shows anything given the `ui:` host, for an app that lists replies
  itself.
- `AITranslations`, with `AITranslationsDelegate`, `AITranslationsScope` and the English
  `DefaultAITranslations`: every text the chat views draw or read out, for an app to translate.
- `AITranslations.toolName`: what a tool call the agent gave no title is named, from the tool's raw
  name, such as `get_weather`. The English `DefaultAITranslations` puts it in words
  (`Get weather`); a translation that extends it can fall back to `super.toolName(name)`.
- `AITranslations.connecting`, "Connecting…", under the spinner of `AgentSessionView`'s default
  connecting view.
- `AIToolCallPart.progress`, what a running call says it is doing, and `displayTitleText` and
  `progressText`, the non-blank title and progress or `null`.
- What screen readers say for a tool call's status, opening and closing a round of reasoning, an
  attached photo, and older messages loading.
- "Checking sources…" while the agent checks outside sources without naming a skill.
- `AIMarkdownImageLoading` (`never`, the default, `hosts`, `custom`; HTTPS only) and an
  `imageLoading` parameter on `AgentSessionView`, `MessageList`, `AssistantMessageItem`,
  `StreamingMessageView` and `AIMarkdownBody`.
- `UserMessageItem.isPending` and `MessageAttachmentsView.isPending`: while the message is still
  being sent, a photo with nothing to show yet shows a photo placeholder rather than a broken image.
- `AgentSessionView.composerTrailingBuilder`, which builds a widget in the default composer's field from `MessageComposerTrailingProps`, in the send button's place whenever neither the send nor the stop button shows.
- `DefaultSessionEmptyState`, shown by `MessageList` and `AgentSessionView` before the first
  message when the app gives no empty content: "How can I help?" / "Ask anything to start the
  conversation", as in the Agent SDK design, from `AITranslations.emptyTitle` and `emptyMessage`.
- `actions` on `MessageList` and `AgentSessionView`: `MessageListAction.rate`, on by default, and
  `MessageListAction.regenerate`, which asks the latest reply's question again while the agent is
  not answering, for a question with no attachments.
- The error banner above the composer has a Dismiss button, `AITranslations.dismiss`, for a failed
  send, the agent failing to answer, and a failed load of older messages.
- The agent failing to answer shows in the error banner, "The agent couldn't answer."
  (`AITranslations.agentCouldNotAnswer`), with Dismiss and no Retry.
- `AgentSessionController.canClearError`: whether `clearError` clears the current error, for an
  app's own banner to offer Dismiss, and `canRetry`: whether `retry` can help with it.
- `AgentSessionController.createResponse(uiAction:)` and `AIRequestContext.uiAction`.
- `AIMessage.authorId` is the id of the user who wrote the message in Stream Chat.
- A failed load of older messages shows in the error banner.
- `MessageComposer.leadingBuilder` and `trailingBuilder`, two slots in the field built from `MessageComposerComponentProps`: its controller, `onSendPressed`, `onStopPressed`, `onPickAttachments`, focus node, whether it is enabled, and `canSend`. `leadingBuilder` builds what sits at the start of the field in place of the `+` button, from `MessageComposerLeadingProps`; `trailingBuilder` builds what sits in the send button's place whenever neither the send nor the stop button shows, from `MessageComposerTrailingProps`, and is empty by default. The builders run again as the composer changes, so they can read `props.controller` directly; one that returns `null` leaves its slot empty.
- `MessageComposerAttachButton`, the `+` button, for an app to place outside the field.
- Dictation in `MessageComposer`: `enableVoiceDictation` on `MessageComposer` and `AgentSessionView`; `MessageComposer.inputTrailingBuilder`, a slot after the text and before the send button's place, from `MessageComposerInputTrailingProps`, in place of the dictation button; `MessageComposerDictationButton`, with `.fromProps`, `locale` and `silenceTimeout`; `DictationController`, to `start`, `stop` or `cancel` a dictation, and read its `status`, a `DictationStatus` (`idle`, `starting`, `dictating`, `transcribing`, `permissionDenied` or `unavailable`), with `isDictating`, `isStarting` and `isAvailable`; the static `DictationController.requestPermission`, to ask ahead of the first dictation, which returns the `DictationStatus` it found; `MessageComposerComponentProps.dictation`, the composer's own, whose `canSend` is also true while it dictates; and `AITranslations.cancelDictation` and `transcribing`.
- `SuggestionCardDeck`, suggestions for a new conversation as `SuggestionCard`s: a folded stack under a header, centred in the room above the composer, which a tap or a finger opens into a scrolling list of full cards, each with the words of its body named by `highlight` underlined with dots, and a button. Tapping an open card or its button picks it and hands it to `onSelect` at once; the card moves to the top without its button, and the header and the other cards fade, until the deck closes. Pulling the open list down past its top folds it back. An optional `ExpansibleController` opens and closes it from outside, and `isComposing` blurs the cards other than a picked one away while the person writes. `AITranslations.showSuggestions` labels the folded stack for screen readers.
- `AgentSessionView.suggestionCards`: before the first message, a `SuggestionCardDeck` in the conversation's place, under the empty state, in place of the `suggestions` chips. It shows while a message can be sent. Picking a card puts its prompt in the session's composer, to send as it is or change first, and focuses the default composer; closing the deck takes the prompt and the focus back unless the prompt was changed. The cards hide while the composer holds something, or while the default composer has focus with a keyboard on screen. An optional `suggestionCardsController` opens and closes the deck from outside, such as from a close button in the top bar.
- `FloatingComposer`, which floats a composer over a screen of your own built around `MessageList`, as `AgentSessionView` does. A `MessageComposer` in it fades what scrolls beneath it into the page under its field: `backgroundApp`, or the color of a `ComposerFadeColor` above it for a page of another color. Anything else that floats with it paints its own background.
- Component themes on `AITheme`, each with a widget that overrides it for the widgets below it: `composerTheme` (`ComposerTheme`), `conversationTheme` (`ConversationTheme`), `codeBlockTheme` (`CodeBlockTheme`), `reasoningTheme` (`ReasoningTheme`), `suggestionsTheme` (`SuggestionsTheme`), `toolCallTheme` (`ToolCallTheme`), `toolApprovalTheme` (`ToolApprovalTheme`), `messageAttachmentsTheme` (`MessageAttachmentsTheme`) and `attachMenuTheme` (`AttachMenuTheme`), the menu the composer's `+` button opens, whose items' icons, titles and descriptions resolve by state, such as disabled, along with their highlight while pressed or hovered and the chosen chat option's check. Besides the fields that moved from `AITheme`, they set the composer's text, placeholder, icons and chat-option chip; the agent's links, tables, reply actions, spinners and scroll-to-end button; the reasoning's title, text and footnote; the tool calls' and approval cards' text and colors; and the photos and files in a sent message. An accent or send color of the app's own gets a black or white foreground, whichever reads on it.
- `AgentSessionController.create`, which opens the session a `createSession` function makes, and calls it again on retry after it threw, returned a session that has stopped, which fails the open, or the session's socket stopped for good. With `startsImmediately: false` the session opens once the person asks something or starts voice, or when `open` is called.
- `AgentSessionController.fromSession`, which follows a session that is already open, failing to open if it has stopped, and detaches it on `close` and `dispose` unless `closeOnDispose` is `true`.
- `AgentSessionController.connection`, a `SessionConnectionState`: `SessionConnectionIdle` until a session that opens on demand is needed, `SessionConnectionConnecting` while it opens, `SessionConnectionReady` once its conversation shows and its socket is open, and `SessionConnectionFailed`, with the failure's `message`, `cause` and `isOffline`, when it could not open. A socket that drops or stops after that leaves it ready: the session's `isConnected` and `failure` say so. A failure to open stays until `retry` or the next question opens the session again. `AgentSessionSnapshot.connection` and the `connection` parameter of `AgentSessionController.preview` carry it too.
- `AgentSessionController.createResponse`, `interrupt` and `connectTool(toolCallId, url)`, the names for asking the agent, stopping its reply and signing in for a connector's tool call. `createResponse` takes what `send` took, `uiAction` included. `connectTool` opens the page only while the call waits for the sign-in.
- `AgentSessionController.retryToolAuthorization`, which opens a connector's sign-in page again while its call still waits for it, and once the sign-in expired or failed asks the agent to start a new one, with a question sent as the person's, such as "Please try connecting Gmail again." It asks nothing while an earlier one is on its way or the agent answers, so a second tap doesn't ask twice.
- `ThinkingStatus`, what the agent is doing about the latest question: `ThinkingStatusIdle`,
  `ThinkingStatusThinking` (with `label`, `skills`, `isWorking`), `ThinkingStatusStreaming` or
  `ThinkingStatusError` (with `message`, `cause`, `canRetry`).

🔄 Changed

- `AgentSessionController.open` returns a future that fails with `AIConversationCancelledException`
  once the controller is closed, rather than throwing.
- `AgentSessionController.activeSessionId` and `AgentSessionSnapshot.activeSessionId` (deprecated)
  are the session's id once it opens, for every controller: no longer before then for a
  conversation attached by its id, nor only once something was asked in a session that opens on
  demand.
- A question asked before the session is open waits for it to open, and one asked after it failed
  to open opens it again.
- Stop ends the reply at once: `status` is idle and the stop button goes when it is tapped, rather
  than when the reply is marked done, once the session was told to stop. What the agent was doing
  is not shown again until it answers again, fails to, or the person asks again.
- `AgentSessionView` decides its error banner from the session's `failure`, `status`, `connection`
  and the chat no longer following the conversation, in that order, except that a failure to open the session again comes before the
  session's `failure`. A failure to open shown in the banner, with messages on screen, offers Retry
  only. A failure with no `cause` shows its `message`, and reaches an `errorBuilder` as a
  `ReportedException` with it. An error from `status` shows once the agent stops thinking or
  writing, rather than at once.
- The failure screen shows for any failure to open with nothing on screen, one without a `cause`
  included, and reads as offline when the failure to open or what failed since is offline.
- While the session connects with messages on screen, as after Retry, while a conversation's
  socket opens after its history showed, or when a question is asked before the session opened,
  `AgentSessionView` shows its connecting view over the conversation, in the room above the
  composer, which stays.
- `AgentSessionSnapshot.hasMessages` counts a question waiting to be sent too.
- `AgentSessionSnapshot`'s `isConnected`, `isReconnecting`, `canSend`, `activeSessionId` and `error`
  are optional.
- Deprecated `AgentSessionController.error`, `canRetry`, `canClearError`, `AgentSessionSnapshot.error`
  and the `error` parameter of `AgentSessionController.preview`. Use `status` for a question, the
  answer or older messages (`ThinkingStatusError`, with `canRetry`), `connection` for opening
  (`SessionConnectionFailed`) and the session's `failure` for its socket. A chat that no longer
  follows the conversation shows only in `error`.
- Deprecated `AgentSessionController.retryOpen`. Use `retry`.
- Deprecated `AgentSessionController.canSend` and `AgentSessionSnapshot.canSend`: a question can be
  asked until the controller is closed.
- Deprecated `AgentSessionController.isConnected`, `AgentSessionSnapshot.isConnected` and the
  `isConnected` parameter of `AgentSessionController.preview`. Use the session's `isConnected`.
- Deprecated `AgentSessionController.activeSessionId` and `AgentSessionSnapshot.activeSessionId`.
  Use the session's `id`.
- Deprecated `AIAgentActivity` and `AIAgentActivityState`. Use `status`.
- `CodeBlockView.codeTextStyle` is laid over the theme's and the default style, as the component
  themes' styles are, rather than replacing them: one that sets only a size keeps the color.
- `MessageComposer`'s send button shows only when there is text or a photo to send and the composer is enabled, rather than faded.
- `MessageComposer`'s `+` button opens its menu while the agent replies too, so photos and a chat option can go with the next message as it is written.
- `AgentSessionView` shows its connecting view above the composer and the `suggestions` chips while a session with nothing in it and nothing sent yet opens, its socket included, so a new conversation can be written in meanwhile: a question asked then is sent once the session is open. If the session can't open, only the failure with its retry shows, without the composer, the suggestions or the error banner, with `showErrorBanner` on and the default error banner or a `connectionFailedBuilder`.
- A question stopped while the session opens goes back into the composer when the session then fails to open, as it does once the session opens, and Retry opens the session again without sending it. The failure shows in the error banner above the composer.
- `connectionFailedBuilder` fills the screen below the top bar and header rather than the room above the composer, and `connectingBuilder` is kept clear of the composer, so a builder that padded itself for the composer no longer needs to.
- The stop button shown while the agent replies is a filled circle in the send button's colors, after the Agent SDK design, rather than red.
- `MessageComposer`'s add, send and stop icons are the Agent SDK design's.
- `MessageComposer`'s attach menu fades and shrinks into its corner when closed, rather than vanishing. With `MediaQueryData.disableAnimations` on, it only fades.
- `MessageList` and `AgentSessionView` show `DefaultSessionEmptyState` before the first message,
  where they were blank. To keep them blank, pass `emptyContent: const SizedBox.shrink()` to
  `MessageList`, or `emptyBuilder: (_) => const SizedBox.shrink()` to `AgentSessionView`.
- Finished tool calls go once the agent writes; a reply keeps its failures.
- A Stream Chat failure reads as its own message instead of its fields:
  "could not get through: Connect failed with error: "api_key not valid"" rather than a
  `StreamWebSocketError(…, data: ErrorResponse(…))` dump.
- The error banner above the composer is a tint of the error color with a hairline of it, with a
  filled error icon, the message in the primary text color at 13, and Retry and Dismiss as text
  buttons.
- `MessageComposer` follows the Agent SDK design: a 24 corner, the design's elevation-3 shadow and an edge in `borderDefault` (`#565656` in dark mode), `bodyDefault` text rather than 15, and an inverse chip for the selected chat option.
- The person's messages follow the Agent SDK design: the brand's tint (`brand.shade100`, with text in `shade900`), 20 corners with a square bottom-end one, and `bodyDefault` text. The agent's replies are `bodyDefault`, with links in `textLink`.
- The agent's reply follows the Agent SDK design. Its headings are smaller: the first level is `headingSm`, the size of the reply's text, and the others `headingXs`, a step smaller than the text, where they ran from 22 down to 13. Its paragraphs, headings, lists, code and tables are 12 apart (`spacing.sm`), with no space between the items of a list, and its bullets are `•`, `◦` and then `⁃` by depth, the item's text 24 in. The parts of a reply, such as its reasoning, tool calls and answer, are 16 apart (`spacing.md`), and the buttons under it 8.
- `AIReplyActionsView` follows the Agent SDK design: small, secondary, ghost `StreamButton`s, 32 circles with 20 icons, 8 apart in a 48 row with 4 above and below. Their icons are the foreground of a secondary ghost button, `textPrimary` unless the app's `StreamButtonTheme` sets it, rather than `textTertiary`; `ConversationThemeData.messageActionColor` overrides it. The row starts 6 before its leading edge, the button's inset around its icon, so the first icon lines up with the reply's text.
- The spinners are `textSecondary`.
- The button that scrolls to the end of the conversation is a bordered circle centred on the composer's top edge, rather than a Material floating action button at the right.
- The photos and files in a sent message take 16 corners, and files sit on a `backgroundElevation1` card with a `borderDefault` edge and a `captionEmphasis` name.
- `ToolApprovalCard` and `ToolAuthorizationCard` follow the Agent SDK design: a raised `backgroundElevation1` card with the elevation-1 shadow and a 12 corner, a `captionEmphasis` title and `metadataDefault` message.
- Tool calls follow the Agent SDK design: they sit on a raised `backgroundElevation1` surface with the elevation-1 shadow, their titles are `captionDefault`, their outcomes and durations `textSecondary`, and a call waiting for approval or sign-in is `accentPrimary` rather than `accentWarning`.
- Reasoning follows the Agent SDK design: its text is `captionDefault` in `textSecondary`, its links `textLink`, and while the model thinks the header shimmers, and the rule beside the open reasoning shows, in `textPrimary` rather than `accentPrimary`. Its header lines up with the reply: the set's filled sparkle, a `captionEmphasis` title and a `textTertiary` chevron, 8 apart, and the indent and the rule show only beside the open reasoning.
- Code blocks follow light and dark like the rest of the conversation rather than keeping a dark frame: `backgroundSurfaceSubtle` under a `backgroundSurface` bar, with `textPrimary` code and an 8 corner. `CodeHighlightRequest.brightness` follows them, so a `CodeHighlighter` should handle both.
- Suggestions follow the Agent SDK design: cards on `backgroundSurface` with no edge, `captionDefault` text in `textPrimary` on up to two lines, 16 corners and 16 padding.
- `SourcesRow`, `AITypingIndicatorView`, `AIMathView`, `SessionErrorState`, `OfflineBanner`, the error banner and the reconnecting banner take Stream's radius, spacing and type scales, and the error states the error tokens (`backgroundErrorSubtle`, `accentErrorSubtle`, `borderError`) rather than `accentError` at an opacity.
- The widgets' icons come from the `StreamTheme`'s icon set (`context.streamIcons`) wherever it has one, so an app's own `StreamIcons` reach them. The thumbs of `AIReplyActionsView`, the offline and broken-photo icons, the reasoning icon and the dictation mic keep Material's, which the set lacks.
- Photos queued in `MessageComposer` follow the Agent SDK design, drawn with `stream_core_flutter`'s composer attachment tile: 72 tiles with a 12 corner and a hairline edge, 16 apart, and a solid remove control with a ring that inverts in dark mode and takes taps across a 48 target. Its colors come from the `StreamTheme`.
- In dark mode, edges and the reasoning rail are `borderDefault` (`#565656`), as in the design, rather than `#323232`.
- `AgentSessionView`'s error banner shows what `userFacingErrorMessage` returns.
- Link previews Stream adds to a message's text are no longer shown as attachments.
- A message Stream marks shadowed (its author is shadow banned) is left out of the conversation,
  as a deleted one is, and a message Stream marks deleted in any way counts as deleted.
- A conversation whose Stream Chat channel stops following it, as when Stream refuses the user's
  token for good or watching it keeps failing, shows as `AgentSessionController.error`, and
  `retry()` opens the channel again. Watching it again clears the error once it succeeds.
- The last screen showing a conversation to close stops Stream watching its channel.
- A failure the agent reported, or Stream Video or Stream Chat's server answered with, is never
  taken for being offline, whatever its message says.
- New wording: "Ask anything", "Add attachments", "Send", "Scroll to latest", "Thought process",
  "Cancelled" for a declined tool call, "Your answer couldn't be sent. Try again." and
  "Authorization didn't complete. Please try again."
- An approval the agent gave no title reads the tool's name, or "Approve action" without one,
  rather than "Allow … ?".
- A reply's Markdown loads no image unless `imageLoading` allows it: each other one shows as an
  "Image: …" link to its address, or as text when that is not a web address.
- `AIReplyActionsView` shows regenerate before the thumbs, and "Copied" for 1.5 seconds.
- `StreamAgentsFlutter.ensureInitialized()` registers the device's IANA zone, read with
  `flutter_timezone`, so sessions are opened in it unless the app names another.
- Deprecated `AgentSessionController.isOpening`, `AgentSessionSnapshot.isOpening` and the `isOpening` parameter of `AgentSessionController.preview`. Use `connection`.
- `AgentSessionController.isOpening` and `AgentSessionSnapshot.isOpening` (deprecated) stay true
  until the session's socket is open too, rather than only until its history loaded, and turn false
  as soon as the controller is closed. They are true too while a chat that stopped following the
  conversation is opened again.
- Deprecated `AgentSessionController.activity`, `AgentSessionSnapshot.activity`, the `activity`
  parameter of `AgentSessionController.preview`, and `AIConversationStatus`. Use `status`.
- `AgentSessionView`'s typing indicator names the skills the agent uses, or that it checks
  sources, while it works on an answer and not once the answer is being written.
- When the agent fails to answer while skills it handed work to still run, `status` is
  `ThinkingStatusThinking` with those skills until they finish, and the `ThinkingStatusError` then.
  The deprecated `activity` is `checkingExternalSources` until then too, rather than `error`, and
  `clearError` now clears its `error`.
- The agent failing to answer shows in `status` also while the question still waits to show in the
  conversation, rather than once it shows.
- Deprecated `AgentSessionController.send`, `stop` and `authorizeTool`. Use `createResponse`, `interrupt`, and `connectTool` or `retryToolAuthorization`. `authorizeTool` still opens the sign-in page again for a sign-in that can be tried again, by the rule below.
- "Try again" shows on a connector's tool call only once the call itself failed or was cancelled, and its sign-in failed or expired or, having no status, the call's summary says the sign-in expired or did not go through. `AIToolCallPart.canRetryAuthorization` says which, and a reply keeps such a call among its tool calls by the same rule. A call that still waits for a sign-in that failed or expired keeps its sign-in card, which says so, and `AIToolCallPart.isAwaitingAuthorization` is true for it.
- "Try again" on a connector sign-in that expired or failed calls `AgentSessionController.retryToolAuthorization` rather than opening the same page again, and shows on the reply once the agent is done rather than under the answer while it is written. An `onAuthorizeTool` of the app's own is still called instead.

🐞 Fixed

- A step or source an agent wrote with no `id` takes one from its place on the message, rather
  than a random one that changed each time the message was read. Such a tool call no longer shows
  approval or sign-in buttons, since nothing could answer it. `MessagePart.payload` now holds
  the attachment's own fields too, and `AIMessage.customData` only the message's custom data.
- The composer no longer stays on stop when the reply comes in through Stream Chat while the
  session's socket is down.
- The widgets take every color from Stream's design tokens, and no longer from the app's Material `ColorScheme`: an app without one no longer gets Material's purple in the buttons, spinners, text selection, markdown and the chat-option sheet. The buttons of `ToolApprovalCard`, `ToolAuthorizationCard`, `SessionErrorState` and `OfflineBanner` are `stream_core_flutter`'s `StreamButton`.
- `MessageList`'s `emptyContent` scrolls rather than overflowing when it is taller than the room left for it.
- Photos scrolled to the side of `MessageComposer`'s field go under its rounded corners and edge, rather than over them.
- `MessageComposer` shows a photo added with `ComposerAttachment.fromLoader`, rather than a placeholder, and reads it once for both the preview and the send. A read that fails is tried again.
- Photos in a sent message are decoded near the size they're shown, and one that can't be decoded shows a placeholder. Photos from a URL are cached.
- With `showToolCalls: false`, a tool's sign-in that failed or expired still shows in the reply,
  so the person can try it again.
- A question waiting to show in the conversation is no longer dropped when older messages load
  meanwhile, or when the history of a conversation still opening arrives, nor shown twice when an
  earlier message is removed. It waits until the newest message is one that was not there when
  the question was sent.
- In a conversation with no channel, a question the router refused, or that never left the device,
  no longer disappears: it stays on screen with its error.
- In a conversation with no channel, `status` no longer stays on thinking once the agent has
  answered a question of photos alone.
- A question asked right after stopping another one no longer disappears, nor has its reply stopped,
  when the stopped one was still waiting for the session or on its way to the agent.
- A question that fails to send after another one was asked no longer takes the place of the newer
  one, which `retry` then sent twice.
- `AgentSessionController.close` called from a listener of the controller no longer calls itself
  until the stack overflows.
- `AgentSessionController.close` called from a listener of one value, such as `status` or `messages`,
  no longer leaves others, such as `isReconnecting` or `pendingMessage`, as they were.
- `AgentSessionController.close` clears `status` and `pendingMessage` at once, and nothing more of
  the conversation shows from then on, also while a voice call is still being left or an answer to a
  tool call is under way.
- `AgentSessionController.open`, `close` or `dispose` called from a listener as `connection` turns to
  `SessionConnectionConnecting` no longer leaves a session open.
- A `MessageComposerController` left on stop by a disposed conversation is back on send as soon as
  another `AgentSessionController` is made with it.

## 0.9.0

Released with the repository's `v0.9.0`. Replaces the legacy monolithic `stream_agents` package for
Flutter text and chat apps with zero WebRTC dependencies.

💥 Breaking

- **Standardized package name (`stream_agents_ui`)**: renamed from `stream_agents` to
  `stream_agents_ui` (`package:stream_agents_ui/stream_agents_ui.dart`) to match the three-package
  workspace (`stream_agents_core`, `stream_agents_ui`, `stream_agents_voice`).
- **Self-contained Material 3 UI (zero external AI/Core UI dependencies)**: `stream_agents_ui` no
  longer depends on `stream_chat_flutter_ai` or `stream_core_flutter`. All chat UI widgets,
  message models, streaming markdown/math/code blocks, reasoning panels, tool approval & OAuth
  cards, and theming now live directly in `stream_agents_ui`: `AgentSessionView`, `MessageList`,
  `MessageComposer`, `MessageComposerController`, `AgentSessionBuilder`, `AIMessage`, `AISource`,
  `AIUIDocument`, `AIUIAction`, `ToolApprovalCard`, `ToolAuthorizationCard`, `ToolCallsPanel`,
  `AIToolCallView`, `ShowToolCalls`, `AIMathView`, `SourcesRow`, `SuggestionsView`,
  `SessionErrorState`, `OfflineBanner`, and `AITheme`.
- **WebRTC / Voice split into `stream_agents_voice`**: `stream_agents_ui` no longer depends on
  `stream_video_flutter` or `stream_webrtc_flutter`. `VoiceSession`, `VideoClients` (`useVideo`),
  `VoiceController`, `session.voice` (via `AgentSessionVoice`), `VoiceTheme`, `VoiceView`,
  `VoiceIndicator`, `VoiceControls`, `VoiceBuilder`, `VoiceSnapshot`, `VoiceGlow`, `VoiceWave`,
  `VoiceCameraPreview`, `VoiceCaptions`, and `VoiceToolApprovalCard` now live in
  `package:stream_agents_voice/stream_agents_voice.dart`, which re-exports `stream_agents_ui`.
  Text-only apps depend on `stream_agents_ui` with zero WebRTC native binaries; voice apps depend on
  `stream_agents_voice`.
- `AgentSessionController.preview` no longer accepts a `voice:` parameter; pass
  `VoiceController.preview(...)` directly to `VoiceView(voice: ...)` or access
  `previewSession.voice` from `stream_agents_voice`.
- `VoiceState` and `VoiceSession.state` are removed: `VoiceSession` has `call`, `isMuted`,
  `isCameraEnabled` and `failure`, each a `LiveValue` of its own. `voice.call` was the call and
  is now a `LiveValue`: read `voice.call.value`, and `voice.call.value != null` for `isJoined`.
- `TurnUI` says whether the model is still writing it with `isStreaming`, rather than a
  `status` string: `ui.status == 'streaming'` is now `ui.isStreaming`, and the constructor takes
  `isStreaming:` in place of `status:`. `toWireJson()` is the `customData` getter, the map a
  message's `ai_ui` field holds, as before. `raw` is removed.
- `session.toolCalls` and `session.toolCallsForTurn(turnId)` are removed: a turn's calls are
  `turn.toolCalls`, in order, each as the router last reported it, so
  `session.toolCallsForTurn(turn.id)` is now `turn.toolCalls`. Find one call by its id among the
  turns of `session.conversation`.
- `ToolCallStep` holds the call as the router last reported it: `ToolCallStep(call:, at:)`, with
  `step.call` a `ToolCallState`. `step.name` is now `step.call.tool`, `step.status` is
  `step.call.status`, a `ToolCallStatus`, `step.summary` is `step.call.progress` and
  `step.duration` is `step.call.duration`. `ToolCallStepStatus` is removed: compare with the
  `ToolCallStatus` constants, so `running` is `inProgress` or `waiting` and `completed` is
  `success`. Its status also says when a call waits for a person (`waiting`) or was
  `cancelled`, which `running` and `failed` stood for before. A router from before 2026-11-18,
  which sends no `tool_call.*` frames, shows no tool steps.
- `AgentEventKind`, `ToolCallStatus`, `SessionState`, `SessionMode`, `SessionModality`,
  `AgentResponseStatus`, `ResponseItemKind`, `ScheduledTaskState`, `ScheduledTaskCreatedBy`,
  `ScheduledTaskRunTrigger` and `ScheduledTaskRunState` are extension types that implement
  `String` rather than enums: each value is the router's name for it. A value the router added
  after this SDK shipped keeps its name, where it used to read as `unknown` (an event kind as
  null). Everything a Dart enum has is gone: `unknown`, `values` (and so `values.byName`),
  `name`, `index`, a `switch` with no `default` compiling as exhaustive, and passing one where
  an `Enum` is taken (`EnumName`, `Enum.compareByIndex`). `wire` on `AgentEventKind` and
  `ToolCallStatus` is gone too. Compare with the constants
  (`status == AgentResponseStatus.completed`), use the value itself as a `String` where its name
  is wanted (`'${session.state}'` for `session.state.name`), and give a `switch` over one a
  `default` case.
- `ResponseStatus` is now `AgentResponseStatus`, and `ItemKind` is now `ResponseItemKind`, after
  the types they belong to (`AgentResponse.status`, `ResponseItem.kind`).
- `AgentEvent.kind` is never null: an event with no constant has `AgentEventKind(type)`. Where
  `kind == null` picked out events the SDK had no name for, compare `kind` with the kinds handled.
- `ResponseItem.type` is removed: `item.kind` is the same string.
- `AgentResponse.status`, `ResponseItem.kind`, `Session.modality`, `ScheduledTask.state` and
  `createdBy`, and `ScheduledTaskRun.trigger` and `state` are required by their constructors,
  which defaulted them to `unknown`. `Session.mode` defaults to `SessionMode('')`, none reported.
- `StreamAgents.attach` is now `Sessions.attach`: `agents.sessions.attach(id, tools:, start:)`.
- `Sessions.stop(id)` is now `Sessions.close(id)`. It still stops the session, and
  `AgentSession.close()` still closes one held here.
- `AgentSession.fork` returns the new `Session` rather than an unstarted `AgentSession`, and
  no longer waits for a change of tools under way. Follow the fork with
  `agents.sessions.attach(fork.id, tools:)`, passing this session's tools to answer their
  calls.
- `Session.incognito` is now `Session.isIncognito`. `SessionOptions.incognito` and
  `ForkOptions.incognito` keep their names.
- `Backend.forgetGuest` is `@internal`: sign a guest out with `agents.forgetGuest(store)`.
- `Conversation.withoutTurn` and `Conversation.withState` are `@internal`: the SDK keeps
  `session.conversation` up to date, so read it rather than deriving one.
- `Sessions.query` and `search` take a `SessionFilter` rather than a map:
  `filter: SessionFilter.or([SessionFilter.projectId('a'), SessionFilter.projectId('b')])`.
  `SessionFilter` has `projectId`, `projectIdIn`, `agent`, `and` and `or`. Search words with
  `search(text, filter:)`, which sets the text beside the filter: a filter can no longer hold
  `text`.
- `SessionSort` is built from `SessionSort.lastMessageAt({ascending})` and `SessionSort.pinned`
  rather than a field name: `SessionSort(field: 'pinned')` is `SessionSort.pinned`, and
  `SessionSort(field: 'last_message_at', direction: 1)` is
  `SessionSort.lastMessageAt(ascending: true)`. Its `field` and `direction` are `@internal`, and
  a sort the router refuses, such as `review_score` or `relevance`, can no longer be written.
- `TokenProvider` is no longer exported: `setUser(user, token:)` takes a
  `Future<String> Function()`, written as a closure as before. `stream_video` exports a
  `TokenProvider` class, which an app naming the type had to hide.
- `Command` and its cases (`InterruptCommand`, `ToolResultCommand`, `ToolApprovalCommand`,
  `CloseCommand`) and `SessionSocket` are no longer exported, and `Backend.socketUri` is
  `@internal`: follow a session with `AgentSession`, whose `interrupt`, `decide`, `decideShown`,
  `declineLogin` and `close` send them. `stream_chat` exports a `Command` of its own.
- `LiveValueController` is no longer exported: state is read through `LiveValue`, and only the
  SDK writes it.
- `AgentSession.say` is removed. The router refuses `say` from a user's, a guest's or an
  anonymous device: it speaks nothing and sends an `error` event. Have your backend make the
  agent say something (`POST /v1/agents/sessions/{id}/say`); `interrupt()` still stops what the
  agent is saying.
- `mergeOpenUIStatements` is private: `Turn.ui` holds a reply's OpenUI program with its
  patches already merged.
- Every `failure` the SDK publishes is an `AgentsException`. `Conversation.failure` is an
  `AgentsException?` holding a `ReportedException`, rather than the `error` frame's text: read
  `failure.message` for a person, and branch on its `code` (`prompt_injection`, `invalid_image`)
  and `context` (`stt`, `llm`, `tts`, `edge`). `VoiceSession.failure` is an `AgentsException?`
  rather than an `Object?`: what Stream Video, the microphone or the camera threw is a
  `TransportException` with it as `cause`.
- `CallFailure` is now `CallFailedException`, an `AgentsException`: a call Stream Video would not
  join or change, with what it said as `message`.
- `AgentsException` has three more cases, `ReportedException`, `CallFailedException` and
  `ConfigurationException`, and an abstract `message`, so a `switch` over it with no `default`
  needs the new cases and a class implementing it needs `message`.
- `RouterErrorType` is removed, and `RouterException.type` is the `String?` the router wrote, so
  a kind it adds later still reads: compare strings, `e.type == 'rate_limited'` where it was
  `e.type == RouterErrorType.rateLimited`, and `'not_found'`, `'invalid_request'` and so on.
- `RouterException.docUrl` is the `String?` the router wrote rather than a parsed `Uri?`: call
  `Uri.parse(docUrl)` where a `Uri` is needed.
- `SocketClosedException.code` is an `int` rather than an `int?`: 1006 when the socket ended
  without a close code, where it was null.
- `ConfigurationException` replaces `StateError` and `ArgumentError` where a correct app can meet
  the refusal at runtime: `session.chat()` on a session that keeps no transcript, on a client
  connected as somebody else or on a client still connected once no user is set;
  `session.chat()` and `streamCredentials()` with no Stream key or no user; a Stream client let
  go while it opens; `guestUser` on a router
  that admits no anonymous callers; `decideShown`'s refusals, for a call the agent did not write,
  one waiting for another user or a session with no agent; an empty, `.` or `..` id; and
  `responses.items(responseId: '')`, `unwind(responseId: '')` and `rewind('')`. Catch
  `ConfigurationException` (or `AgentsException`) there instead.
- `VoiceSession.join` no longer throws its refusals: no user set, no Stream key and no client
  handed over, a video client connected as somebody else or one let go while it opens, and a
  join after `leave` or `end` or once the session ended each set `VoiceSession.failure` to a
  `ConfigurationException`. `join` threw a `StateError` or an `ArgumentError` for the first
  ones, and published a `StateError` for the last.
- `AgentSession.connection` is removed, and with it `Connection`, `NotStarted`, `Connected` and
  `Disconnected`. `isConnected` is a `LiveValue<bool>` and `failure` a
  `LiveValue<AgentsException?>`: read `.value`, or listen to `.stream` where code listened to
  `connection.stream`. A session is over once `conversation.state` is `ConversationState.ended`;
  wait for that where code waited for `Disconnected`.
- `LiveUI.overlay` returns the custom data of each reply that shows the socket's UI, by message
  id (`Map<String, Map<String, Object?>>`), rather than the messages with `ai_ui` copied in. A
  message missing from it shows its own. Show each message as
  `message.copyWith(extraData: live[message.id] ?? message.extraData)`, where
  `live = liveUI.overlay(messages)`. While neither a message nor its turn's UI changes, its
  custom data is the same map, so what you built from a reply can be kept while its map is
  identical.

🔄 Changed

- Requests and sockets follow the router's new auth contract. A request sends its token as
  `Authorization: Bearer`, and a socket sends it as the `stream-auth.<token>` subprotocol beside
  `stream-agents.v1`, so `Backend.socketUri` no longer puts any credential in the URL. With a
  `customerId`, the SDK sends an unsigned token naming the app and the user, which a router reads
  only in `noauth` mode with `DEVELOPMENT=true`; a `proxy`-mode router now refuses it.
- A session's socket that drops is opened again by itself, carrying on after the last event it
  read: a connection lost, a close with any code but 1000, three of the router's healthcheck
  intervals with nothing read, the device losing or changing its network, or 10 seconds with the
  app in the background. It is tried until it opens, with growing waits up to 25 seconds and
  none while the device is offline or the app in the background, unless a call keeps it running.
  `isConnected` is false meanwhile, `failure` stays null, readers of `events()` read on and are
  sent a `resumed` event, and tool results are sent again on the socket that opens. `failure` is
  set, and the conversation ends, only when the router refuses it for good, or a call's socket
  is closed as the router goes down. It used to end the conversation on any drop.
- `interrupt` and `decide` while the socket is opened again throw the
  `SocketClosedException` it dropped with.
- A question the router stopped answering while it restarted is asked once more, if it was asked
  in the last five minutes; a conversation kept in Stream Chat shows the person's message twice.
- `close()` while the socket is opened again stops the session with a request, once an opening
  under way is over. A socket that drops while `close()` waits for the router to hang up no
  longer sets `failure`, and the session is stopped with a request, since the close may not
  have arrived.
- `clearUser()`, `forgetGuest()` and `setUser()` with another user detach every session opened
  as the last one, as `detach()` does: its socket closes and its tools stop answering, while the
  conversation stays on the router. The first user set detaches a session opened before any
  was. The same user with a new token keeps them. They used to go on following the
  conversation with the last user's token.
- A frame over 16 MiB ends the conversation with an `UnreadableException` rather than a
  `SocketClosedException`.
- The package depends on `connectivity_plus` (`^7.0.0`), which Stream Video already brought, to
  hear the device lose its network. On Android it needs `ACCESS_NETWORK_STATE`, which the
  README already lists.
- `VoiceSession.leave` and `end` keep `isMuted` as it was. In 0.8.0 they set it to false.
- A `VoiceSession` join that works clears `failure`. In 0.8.0 it set it to the session's failure.
- A `VoiceSession` mute or camera change that works leaves `failure` as it is. In 0.8.0 it set it
  to the session's failure.
- A line the agent says as written, a call's greeting above all, is its turn in `conversation`,
  finished. It was left out, so a call's transcript began with the person's answer. One cut off
  before any of it was heard, as when the voice refused it, is taken back out.
- A `TurnMessage` keeps a tool call's step as the router keeps it in Stream Chat: the tool's
  `display_title`, its progress as `summary` while it runs, `cancelled` for a call that was
  stopped or declined, with the reason it was declined as `summary`, and `duration_ms` once it
  ended.
- `scheduledTasks.list` sends whatever state `ScheduledTaskQuery.state` names, one with no
  constant included, and leaves an empty one out. It used to throw an `ArgumentError` for
  `ScheduledTaskState.unknown`. A router that does not know the state refuses it with a
  `RouterException`.
- `RouterException.message` is a sentence for a person, "the router answered 404: no such
  session (request …)": read `reason` for the router's own words, which `message` was.
- `TransportException` reads "could not get through: …" with the cause's own words, rather than
  "could not reach the router: …" with its type name and URL, since on a voice session it also
  holds what Stream Video or the device failed with.
- Refusal texts read as they do across the SDKs: "connect it as the same user", "Stream Chat and
  Video need the app's Stream key and a user: build StreamAgents with apiKey and call setUser",
  "an api key needs a user token to go with it; call setUser first", and an id that names
  another path says so.
- `guestUser(store:)` hands back the remembered guest until their token expires, rather than
  renewing it in its last minute. A request whose token expires on the way is answered 401 and
  sent again with a renewed one, as before.

✅ Added

- `AgentSessionController` (with `closeOnDispose`, eager/lazy open, progressive attach, and
  `.preview`), `AIConversationListController`, and `MessageComposerController` - unified Flutter
  state holders with direct Stream Chat channel sync and zero external UI kit dependencies.
- `StreamAgentsFlutter.ensureInitialized()` and `FileGuestStore` - automatic Flutter app-lifecycle
  and network-connectivity reconnection, plus atomic file-backed guest persistence on `dart:io`.
- `AITheme` (`.light()`, `.dark()`, `.brand(primary:)`, `.toThemeData()`) - unified Material 3
  theming for Stream Agents chat widgets.
- `VoiceSession.agentState` - what the agent is doing on the call, for `VoiceGlow` and
  `VoiceWave` (in `stream_agents_voice`).
- `TurnUI.openUI` - the format OpenUI Lang is written in, the one whose patches are merged.
- `Turn.toolCalls` - the tools the agent called in a turn, in order, each as the router last
  reported it: the ones to show under that turn's message.
- `VoiceSession.of(session)` - joins the call of a chat moved onto it with `startVoice()`, on the
  chat's own session: no second socket, so its tools and approvals stay on one session. `leave`
  leaves the call only and the session goes on being followed; `end` closes it. A session held
  in writing has no call to join, and `of` throws a `ConfigurationException`.
- `AgentEventKind.said`, `speaking`, `modelCall`, `toolApprovalIgnored`, `toolResultIgnored`,
  `connectorUnavailable`, `resumed` and `healthcheck` - name frames the router already sends,
  which `kind` used to read as null.
- `AgentResponseStatus.refused` - a turn the prompt injection screen refused, which used to read
  as `unknown`.
- `AgentEventKind.speechStarted` and `speechStopped` - a participant started or stopped
  speaking, with the `line_id` their `hearing` and `heard` carry.
- `AgentEventKind(name)` and the other open types' constructors - name a value with no constant,
  such as `chat.on(const AgentEventKind('added_later'), handler)`.
- `AgentsException.message` - what went wrong, for a person to read, on every case: show it
  rather than `toString()`, which names the type.
- `RouterException.reason` - the router's own words, which `message` used to be.
- `ReportedException` - what the agent reported going wrong in the conversation, with the `code`
  a program branches on, the `context` that failed and a `message` that is never empty.
- `CallFailedException` - a call Stream Video would not join or change.
- `ConfigurationException` - what was asked for cannot be done as things stand, such as a
  session that ended, a client connected as somebody else or an empty id.
- `AgentTool.isCancelled` and `AgentTool.cancelled` - whether the call a tool's `run` is running
  for was cancelled, and a future that completes when it is, to pass to what the tool waits on
  (`http.AbortableRequest(abortTrigger: AgentTool.cancelled)`). A call is cancelled when the
  router stops waiting for it, its timeout passed or the person interrupted it, and when its
  session closes, detaches, is deleted or loses its socket. Before, the tool ran to the end and
  its result was thrown away.

🐞 Fixed

- Tool approval and authorization cards are only rendered on messages authored by the session's
  agent (`Session.agentId`), matching `shownToolCall` / `decideShown` trust checks.
- `responses.create` - a question whose guest token could not be renewed, so that it throws a
  `GuestRenewalException`, is taken back out of the conversation, as a token the app's provider
  could not give already was. It stayed before.
- A tool that threw told the model the error's `toString()`, so a `StateError('the order service
  is down')` reached it as "Bad state: the order service is down". The model is now told the
  error's message alone, cut to 1,024 characters with an ellipsis.
- A tool that threw an `AgentsException`, such as a `RouterException` from a call it made, told
  the model its `toString()`, "RouterException: the router answered 503: …". The model is now told
  its `message`, "the router answered 503: …".
- `LiveUI.overlay` showed a turn's UI that had no content, such as one whose `ui_completed`
  carried none, blanking the card of a reply still being written. A reply now keeps its own
  text and UI until its turn's UI has content.
- `Conversation` - a question typed on a call showed twice when the reply to it, or to an earlier
  one, began before the router heard it back, and the same words typed twice showed three times.
  Each now shows once. A question that carries what the person did in a card is still the one
  they typed, and one answered in writing is not taken for the same words said later on a call.

## 0.8.0

Released with the repository's v0.8.0.

💥 Breaking

- The user is set on the client rather than built into it. `StreamAgents(...)` and `Backend(...)`
  take no `userId` or `token`: build the client once, then `setUser(StreamUser(id:, name:,
  image:), token:)` names the user, `setGuest(guest)` acts as a guest and `clearUser()` signs
  out. `withUser` and `withGuest` are removed. `StreamCredentials.userId` is now `user.id`, and
  `Backend.userId` is `backend.user?.id`. A request, a chat or a call with no user set, or on a
  Stream client connected as somebody else, is a `StateError` rather than an `ArgumentError`.
- The HTTP client is the `Backend`'s: `Backend(httpClient:)` takes it, `StreamAgents(httpClient:)`
  hands it on, and `StreamAgents.withBackend(backend)` no longer takes one. `close()` closes it
  when the SDK made it.
- `GuestUser` is now `Guest`, and `guestUser` takes its name, custom and `fresh` as a
  `GuestOptions` value: `guestUser(options: GuestOptions(name: 'Ada'), store: store)`.
- `AgentImage.detail` is an `ImageDetail` (`auto`, `low`, `high`) rather than a string:
  `detail: 'high'` is now `detail: ImageDetail.high`.
- `AgentSession.rewind` is removed: call `session.responses.rewind`.
- `AgentSession.interim` is removed, with nothing in its place: no session asks for
  `hearing` events while somebody is part way through saying something.
- `ResponseItem.sessionId` is removed: read items through `session.responses`, whose
  `sessionId` names the session.
- The constructors of `AgentSession`, `Sessions`, `ScheduledTasks` and `SearchRouter`, and
  `Backend`'s `headers`, `requestUri`, `give`, `shared`, `disconnectStream` and `anonymous`,
  are `@internal`. Open sessions with `sessions.create`, `chat`, `voice` and `attach`, and hand
  Stream clients over with `useChat` and `useVideo`.
- `Backend.token` is private: the token provider is still passed as `token:`, and
  `streamCredentials()` hands over a fetched token.
- `Sessions.agent` is private: it is the name passed to `agents.agent(name)`.
- `VoiceCallView` and `AgentVideoView` are removed: the package ships no widgets. Draw the
  call's controls over `voice.state` with `setMuted`, `setCameraEnabled` and `end`, and call
  `voice.join()` yourself. Render the call's video from `VoiceState.call` with
  `stream_video_flutter`, added to the app's own dependencies.
- `AgentsException` has a fifth case, `GuestRenewalException`: a guest's token not renewed for
  them, because they were signed out or replaced meanwhile, or the router answered with somebody
  new. A `switch` over every case needs one more.
- `VoiceState.isJoining` and `isEnded` are removed. A join is under way until `voice.join()`
  returns; after `leave` or `end`, `join` joins nothing and sets `VoiceState.failure` to a
  `StateError` saying why.
- `VoiceSession.setMuted` before the call is joined is kept, and `join` turns the microphone on
  only if not muted. It was dropped before, and `join` always turned the microphone on.
- `VoiceSession.setMuted` while the call is being joined reaches the call as soon as it is joined.
  It was dropped before.
- A `VoiceSession` whose session ends while the call is joined, closed from another screen or
  ended by the router, leaves the call, and `VoiceState.failure` is a `StateError` saying so.
- `VoiceSession.join` once its session has ended joins nothing, and sets `VoiceState.failure` to
  a `StateError` saying so. It joined the call before.
- A `VoiceSession` whose session socket dropped while the call is joined keeps the call, since
  the agent may still be on it, and `VoiceState.failure` is the session's failure. A join, mute
  or camera change that works keeps it.
- `sessions.create` opens the session and follows it, as `chat` and `voice` do: it returns an
  `AgentSession` once the socket is open, and answers the device's tools. It returned a `Session`
  row before; read that as `session.session`. `chat` and `voice` are now `sessions.create` with
  `startVoice` false and true.
- `responses.create` takes the question back out of `conversation` only when the router refused
  it (a `RouterException` with a 4xx) or it never left the device: the token provider failed,
  also when asked again after a 401, or no connection could be opened. After a 5xx, or a
  connection lost once the question was on its way, the question stays, since the turn may
  have started and its answer may still arrive. In a browser, or with an `httpClient` that
  reads the question before connecting or sends a copy of it, every network failure of the
  question's own request keeps it. It was taken back on any failure before.
- A line heard on a call that repeats the one before it is shown, so "yes" said twice shows
  twice. Only the echo of a question typed here is skipped.
- `Conversation.said` clears `failure`, as the next reply and the next line heard already did.
- Any `Exception` the HTTP client throws, a failed TLS handshake or an app-supplied client's own
  included, is a `TransportException` with it as `cause`, except a `FormatException` for a
  request it would not build, such as a header value with a newline. Only a `ClientException`
  or a timeout was before; the rest reached the caller as they were. An `Error` an
  app-supplied client throws still does, and takes the question back.
- A request that got no answer within 30 seconds, and that the HTTP client had not started
  sending, is never sent later, and its question is taken back.
- `voice` follows the session and declares its tools whatever `SessionOptions.watch` says.
- `session.close()` no longer throws when the router is out of reach or refuses: it lets go of
  everything here, then tells the router as a best effort. A session whose socket did not carry
  the close, one the router ended or that did not hang up within 5 seconds included, is stopped
  with a request once an opening under way is over. It waits at most 15 seconds for the opening
  and 30 for the request, a token provider that never answers included. Closing a deleted
  session sends nothing.
- `sessions.create`, `chat` and `voice` stop the session when its socket cannot open for any
  reason, such as the token provider throwing, not only when the router refuses it.
- `RouterException.isServerSideOnly` is true only for a 403 with code `server_side_only`; a
  suspended account or an app that admits no guests is a 403 that is not.
- A socket the router closes with no code ends the session normally: `failure` stays null, as
  for 1000.
- An empty, `.` or `..` id throws an `ArgumentError` before anything is sent.
- A tool call's `duration` is zero when `duration_ms` is no number a `Duration` holds, rather
  than throwing; `LiveReasoning` ignores a window at an offset no thinking could reach.
- The session socket's URL carries `X-Stream-Client`, so the router counts it under the SDK.
- `AgentsException` has a sixth case, `FellBehindException`, so a `switch` over it with no
  `default` needs it. A listener of `session.events()` that falls 256 events behind reads the
  ones it holds, in order, and then gets a `FellBehindException` (`events` says how many) where
  its stream used to end as though the conversation had. The session goes on, and `events()`
  again reads what comes next.
- `responses.items(responseId: '')` and `unwind(responseId: '')` throw an `ArgumentError`
  before anything is sent. An empty id is a turn the router named none for (an incognito or
  speech-to-speech session, or the retry of a request id already taken), and it used to read
  every turn in the session as that one's. Read `items()` with no id for the whole session, or
  follow `session.events()`.

🔄 Changed

- `session.start()` - a socket the router refused leaves the session as it was: the conversation
  does not end, `connection` stays not started with no `failure`, `events()` listeners stay, and
  calling `start()` again tries again. `say`, `interrupt` and the other commands throw a
  `StateError` meanwhile, as before `start()`, where they threw a `SocketClosedException`.
  Before, it ended the conversation and every later `start()` threw the same error. A refused
  socket is dialled once more with a fresh token before `start()` throws, since an expired token
  is the likeliest reason for it.
- `session.on(kind, handler)` calls its handler for every event of its kind, however far a
  paused subscription fell behind, where it used to stop once 256 events of any kind waited.
- `forgetGuest` also clears the user, so signing a guest out is one call, and `Backend.forgetGuest`
  does the same. It also disconnects the Stream Chat and Video clients the SDK connected for them.
  A guest from the store set again afterwards keeps the token they came with.
- `StreamCredentials` and `Guest` never print their token: `toString()` shows who they are and
  `[redacted]`.
- `Guest` equality also compares `name`, `custom` and `expiresAt`, not only `id` and `token`.
- `StreamUser` with an empty id, and `Guest` with an empty id or token, fail an assert where
  they are made. A stored guest with either empty is unreadable, so a new one is minted.
- `StreamCredentials` are equal when the key, the user and the token are, so a renewed token is
  a new credential. They were equal only to themselves.
- `useChat` and `useVideo` keep the app's client whoever `setUser` names next. A client connected
  as somebody other than the user set, or still connected once no user is set, is refused by
  `session.chat()` and `VoiceSession.join()` rather than when it is handed over.

✅ Added

- `FellBehindException` - what a listener of `session.events()` that fell 256 events behind
  gets after the events it held.
- `StreamUser` - the user's id, name and image. Stream Chat and Stream Video show the name and
  picture.
- `setUser`, `setGuest` and `clearUser` - change who one `StreamAgents` (or `Backend`) acts for
  while the app runs, such as on sign-in and sign-out. `Backend.user` is who it acts for.
  Signing out with `clearUser`, or `setUser` with another user, disconnects the Stream Chat and
  Video clients the SDK connected for the last user, and `session.chat()` or `voice.join()` still
  waiting on one throws a `StateError`; a new token for the same user keeps them.
- `GuestOptions` - a new guest's name and custom data, and `fresh` to mint one whatever is
  remembered.
- `Backend(httpClient:)` - the HTTP client the router is asked over; one passed in is the app's
  and is never closed.
- `Backend.close()` - closes the HTTP client, if the `Backend` made it.
- `StreamUser` equality - equal when the id, the name and the image are.
- `ToolCall.run` - whether this device is the one to run a tool call; every watcher of a session
  is sent every call.
- `ImageDetail` - how closely the model looks at an `AgentImage`: `auto`, `low` or `high`.
- `agents.attach(sessionId, start: false)` - returns before the socket opens, so a screen can
  show the conversation's channel meanwhile; `session.start()` then opens it.
- `SessionOptions.watch` - false opens a session with no socket and no tools declared; turns go
  through `responses.create`, and `say`, `interrupt`, `events` and `addTools` throw a
  `StateError` saying so.
- `session.detach()` - closes this device's socket and leaves the session running, for a
  screen following a conversation something else holds.
- `StreamAgents.scheduledTasks` - list, change, pause, resume and delete the user's scheduled tasks.
- `session.interrupt(requestId:)` - stops only the reply answering that request.
- `session.say(text, interrupt: true)` - stops what the agent is saying first.
- `session.addTools` and `session.removeTool` - change a running session's tools.
- `AgentTool.typed` - a tool whose arguments its `fromJson` reads into a class of yours.
- `ToolCallState.displayTitle` and `title` - what a call is doing: its latest progress update
  while it runs, such as "Comparing 40 flights", otherwise its display title, such as "Checking
  the weather", falling back to the tool's name.
- `session.toolCallsForTurn(turnId)` - the calls one agent turn made, to show under its message.
- `session.shownToolCall(messages, toolCallId)` - the tool call the agent's own reply in the
  channel shows waiting for this user, for `decideShown`. A card another member posted, or one
  asking somebody else, is never read, so its arguments never reach a tool on this device.
- `ShownToolCall.writtenBy` and `targetUserId` - who wrote the message showing the call, and
  whom its step waits for. `writtenBy` is required. `decideShown` throws an `ArgumentError`, and
  sends and runs nothing, for a call written by anybody but `Session.agentId` or waiting for
  another user than `backend.user`, and a `StateError` on a session whose `agentId` is empty.
- `ConnectorScopeRequired.authorizationUrl` - what an app opens to finish a connector step-up, in
  a session opened with a `returnUrl` in the app's own scheme.

🐞 Fixed

- `session.start()` - off the web, a router that cannot be reached throws a `TransportException`
  and can be started again. It threw the platform's own exception, the session never started,
  and `chat` and `voice` left the session they had opened running on the router; they now stop
  it, as for a refused socket.
- A guest from `guestUser(store:)` kept working only a day: once the router refused their token,
  every request failed until the app restarted, and asking for the guest again sent the expired
  token. `setGuest` now renews the token through the store when the router refuses it, a guest
  from a store asks for guests anonymously with the refresh secret, and two renewals at once
  spend the secret once.
- A guest signed out with `forgetGuest`, or replaced by a fresh guest, while their token was
  being renewed was written back to the store, so the next launch signed them in again. The
  renewal now leaves the store as it is, and the request or `guestUser` call it was for throws a
  `GuestRenewalException`, which `VoiceSession.join` reports in `VoiceState.failure`.
- Once the token expired, the Stream Chat and Video clients the SDK built each renewed it, the
  second throwing away the token the first had just been handed. The second now takes it, so an
  expiry costs one renewal (for a guest, one refresh secret) rather than two.

## 0.7.0

First release of `stream_agents`, the Flutter client for Stream Agents, versioned with the
repository's 0.7.0 release. It holds what were
`stream_agents_core`, `stream_agents_chat` and `stream_agents_rtc`, with the same API, behind one
import: `package:stream_agents/stream_agents.dart`.

🔄 Changed

- It is a Flutter package, so a CLI or a server-side Dart process, which could use
  `stream_agents_core` and `stream_agents_chat`, cannot use it.
- An app gets `stream_chat` and `stream_video_flutter` with it whether it writes or talks, so
  both must resolve beside the app's own dependencies.

✅ Added

- `StreamAgents` - the client for one user: opens a written or spoken conversation with an agent
  (`agent(name).chat()`, `agent(name).voice()`), finds past conversations (`sessions`) and signs
  in guests (`guestUser`).
- `AgentSession` - one conversation: send a message with `responses.create`, follow it with
  `conversation`, and `rewind`, `fork`, `update`, `close` or `delete` it.
- `Conversation` - the transcript and what the agent is doing, as a `LiveValue` that a
  `StreamBuilder` renders.
- `AgentTool` - tools that run on the device; the agent sees only what they return.
  `AgentTool.withPictures` returns pictures as well as text.
- Tool approvals with `session.decide`, and connector sign-ins with `SessionOptions.returnUrl`
  and `session.declineLogin`.
- `SessionOptions` - memory of the user across sessions, the time zone, incognito sessions and
  the other settings of a session.
- `session.chat()` - the Stream Chat `Channel` a text or voice session is kept in, to render with
  `stream_chat_flutter_ai` or read with `stream_chat`.
- `agents.useChat(client)` - opens the channels on the app's own `StreamChatClient`. Without it,
  the SDK connects one for the user and reuses it for that user's sessions, and
  `agents.disconnect()` closes it.
- `LiveReasoning` - puts an agent's reasoning back together, step by step, from the live
  message updates.
- `VoiceSession` - starts a spoken conversation (`VoiceSession.start`) or attaches to one already
  running (`VoiceSession.attach`), and joins this device to the agent's call: `join`, `setMuted`,
  `setCameraEnabled`, `leave` and `end`.
- `VoiceCallView` - the call's controls: mute, camera and hang up.
- `AgentVideoView` - the device camera with the agent's video inset beside it.
- The agent can look through the camera: with the camera on, the session answers the agent's
  vision skill with pictures of the call's video, taken when it asks.
- `agents.useVideo(client)` - joins the calls on the app's own `StreamVideo`. Without it, the SDK
  connects one for the user and reuses it for that user's calls, and `agents.disconnect()` closes
  it.
