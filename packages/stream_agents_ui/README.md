# Official Flutter SDK for Stream Agents

> Add AI chat agents to your Flutter app in minutes — powered by unified Flutter state
> controllers, drop-in Material widgets, headless builders, and Stream Chat persistence, with zero
> WebRTC native dependencies.

[![Pub](https://img.shields.io/pub/v/stream_agents_ui.svg)](https://pub.dev/packages/stream_agents_ui)

**Quick Links**

- [Register](https://dashboard.getstream.io/signup/) to get a Stream API key
- [Agent Skills](https://getstream.io/agent-skills/) to build with Stream from your AI coding agent
- [`stream_agents_voice`](https://pub.dev/packages/stream_agents_voice) for real-time voice calls and camera vision over Stream Video
- [`stream_agents_core`](https://pub.dev/packages/stream_agents_core) for pure-Dart CLI, server, and headless apps

---

## Quickstart

Add `stream_agents_ui` to your `pubspec.yaml`:

```yaml
dependencies:
  stream_agents_ui: ^0.9.0
```

> [!TIP]
> Need real-time voice or camera calls? Depend on `stream_agents_voice` instead — it re-exports
> everything from `stream_agents_ui` and adds `session.voice`, `VoiceController`, `VoiceView`,
> `VoiceGlow`, `VoiceWave`, `VoiceTheme`, and `VoiceSession`.

Initialize the Flutter platform hooks, configure `StreamAgents`, create an `AgentSessionController`,
and drop `AgentSessionView` straight into a plain `MaterialApp`:

```dart
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  StreamAgentsFlutter.ensureInitialized();

  final agents = StreamAgents(
    apiKey: 'your_api_key',
    user: const StreamUser(id: 'jlahey', name: 'Jim Lahey'),
    token: () => yourBackend.agentToken(),
  );
  final session = AgentSessionController.create(
    createSession: () => agents.agent('support').chat(),
  );

  runApp(
    MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('Support')),
        body: AgentSessionView(
          controller: session,
          suggestions: const ['Where is order A-1042?', 'I need a refund'],
        ),
      ),
    ),
  );
}
```

> [!TIP]
> Pass `createSession: agents.chat` to use your app's default agent. When
> disposing a screen-owned controller, call `session.dispose()` and `await agents.dispose()` on
> teardown (see [`example/main.dart`](example/main.dart) for a complete `StatefulWidget` example).

### Platform setup

A text-only conversation pulls in no WebRTC binaries or Android foreground-service permissions. The
composer takes photos and dictates, so declare:

- **iOS** (`Info.plist`): `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`,
  `NSMicrophoneUsageDescription`, and `NSSpeechRecognitionUsageDescription`, even if you turn both
  off: the code that uses them is still in the app. iOS 15 or later.
- **macOS**: `NSMicrophoneUsageDescription` and `NSSpeechRecognitionUsageDescription`, and the
  `com.apple.security.device.audio-input` entitlement.
- **Android** (`AndroidManifest.xml`): `INTERNET`, and for dictation `RECORD_AUDIO` and a `<queries>`
  entry for `android.speech.RecognitionService`.

Turn them off with `enableAttachments: false` and `enableVoiceDictation: false`. For voice calls and
camera vision, install `stream_agents_voice` and see its README for the rest.

---

## Custom UI & State Layer

Every drop-in widget in `stream_agents_ui` is a thin layer over Flutter `ChangeNotifier` /
`ValueListenable` state holders. You can customize individual slots, theme the built-in views, or
build a completely bespoke UI without ever wiring raw WebSockets, Stream Chat channels, or timers.

### `AgentSessionController`

`AgentSessionController` owns the full lifecycle of a conversation and exposes reactive
`ValueListenable`s (`messages`, `pendingMessage`, `status`, `connection`, `hasOlderMessages`,
`isLoadingOlderMessages`, `ratings`, `toolApprovalStates`, `toolAuthorizationStates`) and `composer`
(`MessageComposerController`) synchronously on frame 1:

- **Eager mode** (default): `AgentSessionController.create` opens the session `createSession` makes
  on construction.
- **Lazy mode** (`startsImmediately: false`): waits until the user sends a message, starts `voice`, or
  the app calls `open()`. To open it while the first message is written, call `open()` from a listener
  on `composer`. The SDK never deletes a session: delete one nothing was asked in with
  `agents.sessions.delete(id)` after `close()`.
- **Progressive attach** (`createSession: () => agents.sessions.attach(id, start: false)`): Stream Chat
  message history renders immediately while the live session socket opens in parallel. Pass
  `closeOnDispose: false` when the user should be able to come back to the conversation later, so
  `close()` / `dispose()` calls `session.detach()` instead of ending the session on the router.
- **Existing session** (`AgentSessionController.fromSession(session)`): follows a session the app
  already has, and detaches it on `close()` / `dispose()` unless `closeOnDispose` is `true`.
- **Chat → Voice handoff**: add `stream_agents_voice` to get `session.voice` (`VoiceController`)
  attached to the same session, keeping one socket, one transcript, and one tool approval flow
  across modes.

```dart
final session = AgentSessionController.create(
  createSession: () => agents.agent('support').chat(
    tools: [lookupOrder],
    // Also listed in the app policy's `allowed_return_urls`:
    options: const SessionOptions(returnUrl: 'com.example.app:/connected'),
  ),
  startsImmediately: false,
  onSignIn: (url) => launchOAuthBrowser(url),
  onRate: (reply, rating) => analytics.trackRating(reply.id, rating),
  requestBuilder: (request) => AgentRequestOptions(
    reasoningEffort: request.chatOption?.id == 'deep' ? 'high' : null,
  ),
);

// Send what the person did in a reply's generated UI, as their next question:
await session.createResponse(action.label, uiAction: action.json);
```

Granular `ValueListenable`s on `AgentSessionController`:
`isReconnecting`, `isOffline`, `activeToolCalls`, `pendingApprovals`, and `voiceCalls` (plus `session`,
`open()`, `retry()`, `clearError()`, `createResponse(...)`, `interrupt()`, `decideTool(...)`,
`connectTool(...)`, `close()`, and `dispose()`).

### Voice Calls (`stream_agents_voice`)

Real-time WebRTC voice calls and camera vision live in the companion
[`stream_agents_voice`](https://pub.dev/packages/stream_agents_voice) package (which re-exports
`stream_agents_ui`), providing `session.voice`, `VoiceController`, `VoiceView`, `VoiceGlow`,
`VoiceWave`, `VoiceCallBar`, `VoiceBuilder`, `VoiceCameraPreview`, `VoiceCaptions`,
`VoiceToolApprovalCard`, `VoiceTheme`, and `VoiceSession`.

### `AIConversationListController`

Build conversation history drawers and search screens with race-safe debounced search, cursor
pagination, optimistic delete with automatic rollback on failure, and pin/rename mutations:

```dart
final history = AIConversationListController(
  sessions: agents.agent('support').sessions,
  sort: const [SessionSort.pinned, SessionSort.lastMessageAt()],
  pageSize: 25,
);

await history.reload();
history.setQuery('refund'); // debounced; reloads immediately when cleared
if (history.hasMore) await history.loadMore();

await history.pin(sessionRecord);
await history.unpin(sessionRecord);
await history.rename(sessionRecord, 'Order A-1042 Refund');
await history.delete(sessionRecord); // optimistic removal with automatic rollback on error
```

### Headless Builder

Build completely custom UIs with immutable snapshots (`AgentSessionSnapshot`):

```dart
AgentSessionBuilder(
  controller: session,
  builder: (context, snapshot, _) => Text('${snapshot.messages.length} messages'),
);
```

### Slot Overrides, Building Blocks & Theming

`AgentSessionView` is 100% self-contained Material 3 — it works inside any plain `MaterialApp` with zero
theme wrappers, and lets you override individual regions without rewriting
the screen:

- **`AgentSessionView` slots**: `topBarBuilder`, `emptyBuilder`, `connectingBuilder`,
  `connectionFailedBuilder`, `headerBuilder`, `footerBuilder`, `errorBuilder`, `messageListBuilder`, `messageComposerBuilder`,
  `reconnectingBuilder`, `composerTrailingBuilder`, `userMessageBuilder`, `assistantMessageBuilder`,
  `replyActionsBuilder`, `voiceCallStatusBuilder`, `ui`, `fenceBuilder`, `mathBuilder`,
  `codeHighlighter`, `onPickAttachments`, `onShare`, plus `suggestions`, `suggestionCards`,
  `suggestionsBuilder`, `enableAttachments`, `enableVoiceDictation`, `imageLoading`, `actions`,
  `showToolCalls`, `backgroundColor`, `onAttachmentTap`, and `onTapLink`.
- **`MessageComposer` slots**: `leadingBuilder` in place of the `+` button, `inputTrailingBuilder` in
  place of the dictation button, and `trailingBuilder` for what shows while neither send nor stop does,
  such as a voice button. Return `null` to leave a slot empty.
- **Generative UI**: pass an `AIUIHost` as `ui:` to draw the cards an agent writes in its replies, with
  the renderers of [`stream_agents_openui`](https://pub.dev/packages/stream_agents_openui) and
  [`stream_agents_a2ui`](https://pub.dev/packages/stream_agents_a2ui) and your own `AIUIComponent`s.
- **Composable widgets**: assemble custom screens from `MessageList`, `MessageComposer`,
  `UserMessageItem`, `AssistantMessageItem`, `AIMarkdownBody`, `CodeBlockView`, `AIMathView`,
  `StreamingMessageView`, `StreamingReasoningView`, `ToolApprovalCard`, `ToolAuthorizationCard`,
  `ToolCallsPanel`, `AIReplyActionsView`, `SourcesRow`, `SuggestionsView`, `SuggestionCardDeck`,
  `AITypingIndicatorView`, `OfflineBanner`, `SessionErrorState`, and `FloatingComposer`.
- **Zero-network previews & tests**: instantiate `AgentSessionController.preview(...)` to drive any
  chat widget in Flutter `@Preview` entries and widget tests without a backend.
- **Theming**: the widgets are drawn with Stream's design tokens, from the `StreamTheme` on
  `ThemeData.extensions` (re-exported here), or its defaults for the app's brightness when there
  is none. Set your brand on its color scheme, and adjust a component, such as the composer,
  with `AITheme`:

```dart
MaterialApp(
  theme: ThemeData(
    extensions: [
      StreamTheme(
        colorScheme: StreamColorScheme.light(
          brand: .fromColor(const Color(0xFF6C5CE7), brightness: .light),
          accentPrimary: const Color(0xFF6C5CE7),
        ),
      ),
      const AITheme(composerTheme: ComposerThemeData(borderColor: Color(0xFFE5E7EB))),
    ],
  ),
  home: myHome,
);
```

---

## Client Tools & Approvals

Declare device-side tools with strongly typed JSON decoding (`AgentTool.typed<T>` and
`AgentTool.typedWithPictures<T>`), optional user confirmation prompts (`ToolApproval`), and error
redaction (`onToolError`):

```dart
class OrderLookup {
  OrderLookup.fromJson(Map<String, Object?> json) : orderId = json['order_id']! as String;
  final String orderId;
}

final lookupOrder = AgentTool.typed<OrderLookup>(
  name: 'lookup_order',
  description: "Look up one of the caller's orders by order number.",
  parameters: const {'order_id': ToolParam.string('The order number')},
  displayTitle: 'Checking order status',
  executor: ToolExecutor.client,
  approval: const ToolApproval(
    'Look up your order?',
    message: 'Shares order details from this device with the assistant.',
    allowTitle: 'Allow',
    declineTitle: 'Not now',
  ),
  fromJson: OrderLookup.fromJson,
  run: (args) => orders.find(args.orderId),
);

final inspectReceipt = AgentTool.typedWithPictures<OrderLookup>(
  name: 'inspect_receipt',
  description: 'Capture and send a photo of the paper receipt.',
  parameters: const {'order_id': ToolParam.string('The order number')},
  fromJson: OrderLookup.fromJson,
  run: (args) async => ToolOutput(
    text: 'Receipt for ${args.orderId}',
    images: [AgentImage(await camera.captureJpegDataUri())],
  ),
);

final agents = StreamAgents(
  apiKey: 'your_api_key',
  user: const StreamUser(id: 'jlahey', name: 'Jim Lahey'),
  token: () => yourBackend.agentToken(),
  // Redact internal exceptions before they reach the LLM or transcript:
  onToolError: (call, error) => 'Could not run ${call.name}. Please try again.',
);
```

Sessions open in the device's timezone once `StreamAgentsFlutter.ensureInitialized()` has run. Pass
`SessionOptions(timezone: ...)` to name another.

The agent's `agent.yaml` names each tool in a tool group and defines it with the same description, arguments and approval:

```yaml
tools:
  - name: device
    tools: [lookup_order, inspect_receipt]
    definitions:
      - name: lookup_order
        description: Look up one of the caller's orders by order number.
        display_title: Checking order status
        parameters:
          type: object
          properties:
            order_id: {type: string, description: The order number}
          required: [order_id]
        approval:
          title: Look up your order?
          message: Shares order details from this device with the assistant.
          allow_title: Allow
          decline_title: Not now
      - name: inspect_receipt
        description: Capture and send a photo of the paper receipt.
        parameters:
          type: object
          properties:
            order_id: {type: string, description: The order number}
          required: [order_id]
```

Inside a tool's `run` callback, check `AgentTool.isCancelled` or pass `AgentTool.cancelled` to an
abortable HTTP request to stop work early if the user interrupts or the call times out.

---

## Guest Sessions & Persistence

Let unauthenticated users start talking immediately and keep the same guest identity (and history)
across launches with `GuestStore`:

```dart
final store = FileGuestStore('${appDocsDir.path}/stream_guest.json');
final guest = await agents.guestUser(
  options: const GuestOptions(name: 'Ada'),
  store: store,
);
agents.setGuest(guest);

// Sign the guest out and clear stored credentials:
await agents.forgetGuest(store);
```

- `FileGuestStore` performs atomic UTF-8 file writes on `dart:io` platforms (and is safely stubbed
  on web). Use `MemoryGuestStore` for ephemeral or in-memory sessions.
- **Production mobile security:** a `GuestStore` persists both the guest token and its one-time
  refresh secret. For production iOS/Android apps, back `GuestStore` with a platform keystore such
  as `flutter_secure_storage` using `guestStorageKey`:

```dart
final class SecureGuestStore implements GuestStore {
  SecureGuestStore(this.storage);
  final FlutterSecureStorage storage;

  @override
  Future<String?> read() => storage.read(key: guestStorageKey);

  @override
  Future<void> write(String value) => storage.write(key: guestStorageKey, value: value);

  @override
  Future<void> clear() => storage.delete(key: guestStorageKey);
}
```

---

## Sharing Existing Stream Clients & Lower-Level Integration

The SDK reads each conversation's Stream Chat channel over a connection of its own, one per signed-in
user, so `stream_agents_ui` does not need `stream_chat`. An app that also uses Stream Chat adds
`stream_chat` itself and keeps its own client.

Call `await agents.dispose()` when tearing down `StreamAgents` to disconnect SDK-managed Stream
clients and close its HTTP client.

If you are rendering the channel yourself with `stream_chat`, without `AgentSessionController`,
`LiveUI` shows a reply's generated UI as it streams:

```dart
final live = LiveUI()..observe(conversation);
// The custom data to draw a reply with, by message id:
final overlaid = live.overlay([for (final m in messages) (id: m.id, custom: m.extraData)]);
```

For Stream Video (`agents.useVideo` and `VoiceSession`), install `stream_agents_voice`.

---

## Headless / Pure-Dart Core

`package:stream_agents_ui/stream_agents_ui.dart` re-exports everything from
[`stream_agents_core`](https://pub.dev/packages/stream_agents_core). For CLI tools, Dart servers,
background isolates, or non-UI workflows, depend directly on `stream_agents_core` (zero Flutter
dependencies) and drive sessions via `responses.create(...)`:

```dart
import 'package:stream_agents_core/stream_agents_core.dart';

final agents = StreamAgents(
  apiKey: 'your_api_key',
  user: const StreamUser(id: 'cli-user'),
  token: () => yourBackend.agentToken(),
);

final session = await agents.agent('support').chat();
await session.responses.create('What are your opening hours?');

await for (final conversation in session.conversation.stream) {
  if (conversation.turns.isNotEmpty) {
    print(conversation.turns.last.text);
  }
  if (conversation.state is Idle && conversation.turns.length >= 2) break;
}

await session.close();
await agents.dispose();
```

---

## License

Apache License 2.0. See [LICENSE](LICENSE).
