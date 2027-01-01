# stream_agents_core

100% pure-Dart client and reactive state layer for [Stream Agents](https://github.com/GetStream/Agents) — zero Flutter dependencies.

[![Pub](https://img.shields.io/pub/v/stream_agents_core.svg)](https://pub.dev/packages/stream_agents_core)

Use `stream_agents_core` directly in Dart CLI tools, backend/edge workers, background isolates,
pure-Dart tests, and web apps. Building a Flutter app? Depend on
[`stream_agents_ui`](https://pub.dev/packages/stream_agents_ui) (text/chat) or
[`stream_agents_voice`](https://pub.dev/packages/stream_agents_voice) (chat + real-time voice/camera)
instead — they re-export everything in `stream_agents_core` and add Flutter lifecycle/connectivity
hooks, `AgentSessionController`, `VoiceController`, `AIConversationListController`, Stream Chat sync,
Stream Video voice, and self-contained Flutter UI widgets.

---

## Installation

```yaml
dependencies:
  stream_agents_core: ^0.9.0
```

Or via the Dart CLI:

```shell
dart pub add stream_agents_core
```

---

## Quickstart

Create a `StreamAgents` client, open a session with `sessions.create()`, send a turn via
`responses.create`, and observe live updates through `session.conversation`
(`StateEmitter<Conversation>`):

```dart
import 'package:stream_agents_core/stream_agents_core.dart';

Future<void> main() async {
  final agents = StreamAgents(
    apiKey: 'your_api_key',
    user: const StreamUser(id: 'jlahey', name: 'Jim Lahey'),
    token: () => yourBackend.agentToken(),
    onToolError: (call, error) => 'Could not run ${call.name}.',
  );

  try {
    final session = await agents.agent('support').sessions.create();
    await session.responses.create('What are your opening hours?');

    await for (final conversation in session.conversation) {
      final latest = conversation.turns.lastOrNull;
      if (latest != null && latest.speaker.isAgent) {
        print(latest.text);
      }
      if (conversation.state is Idle && conversation.turns.length >= 2) break;
    }

    await session.close();
  } finally {
    await agents.dispose();
  }
}
```

### Connecting to a Regional or Local Router

- **Default hosted router:** `StreamAgents(apiKey: 'your_api_key', ...)` connects to the nearest
  healthy region automatically.
- **Pinned region:** pass `url: Backend.regionUrl('europe-west4')`.
- **Local no-auth router:** pass `url: Uri.parse('http://localhost:8080'), customerId: 'acme'`.

---

## Client Tools

Register local tools that run in your Dart process while the model runs in Stream's backend. Use
`AgentTool.typed<T>` (or `AgentTool.typedWithPictures<T>`) to decode JSON arguments into strongly
typed Dart objects:

```dart
class WeatherLookup {
  WeatherLookup.fromJson(Map<String, Object?> json) : location = json['location']! as String;
  final String location;
}

final weatherLookup = AgentTool.typed<WeatherLookup>(
  name: 'weather_lookup',
  description: 'Look up the current weather for a city or region.',
  parameters: const {'location': ToolParam.string('City or region')},
  fromJson: WeatherLookup.fromJson,
  run: (args) => weatherService.today(args.location),
);

final session = await agents.agent('support').sessions.create(
  options: SessionOptions(tools: [weatherLookup], timezone: 'Europe/Amsterdam'),
);
```

The agent's `agent.yaml` names the tool in a tool group and defines it with the same description and arguments:

```yaml
tools:
  - name: local
    tools: [weather_lookup]
    definitions:
      - name: weather_lookup
        description: Look up the current weather for a city or region.
        parameters:
          type: object
          properties:
            location: {type: string, description: City or region}
          required: [location]
```

- Set `onToolError` on `StreamAgents` to redact sensitive internal errors before they are returned to
  the model.
- Set `defaultTimezone` on `StreamAgents` to populate `SessionOptions.timezone` automatically when
  not specified per session. In a Flutter app, `StreamAgentsFlutter.ensureInitialized()` does it with
  the device's timezone.
- Pass `approval: const ToolApproval('...')` on a tool to pause execution in
  `session.approvals` until answered with `session.decide(...)`.
- Check `AgentTool.isCancelled` or listen to `AgentTool.cancelled` inside `run` to abort work when
  a call is interrupted or times out.
- Add or remove tools on a live session with `session.addTools([...])` and `session.removeTool(name)`.

---

## Managing Sessions, History & Branching

Query, search, fork, rewind, pin, rename, and delete conversations through `agents.sessions` (or
scoped to one agent via `agents.agent('support').sessions`):

```dart
final support = agents.agent('support').sessions;

// Filter + paginate with pinned conversations first:
final page = await support.query(
  filter: const SessionFilter.or([
    SessionFilter.projectId('billing'),
    SessionFilter.projectId('returns'),
  ]),
  sort: const [SessionSort.pinned, SessionSort.lastMessageAt()],
  limit: 20,
);
if (page.hasMore && page.nextCursor != null) {
  final nextPage = await support.query(cursor: page.nextCursor, limit: 20);
}

// Search by title, description, project, or agent name:
final found = await support.search('refund');

// Rewind a conversation to an earlier response, or fork a new branch from it:
final turns = (await session.responses.list()).items;
await session.responses.rewind(turns.first.id);

final forked = await session.fork(ForkOptions(responseId: turns.first.id));
final branch = await agents.sessions.attach(forked.id, tools: [weatherLookup]);

// Pin, rename, and delete:
await session.pin();
await session.update(title: 'Refund for order A-1042');
await agents.sessions.delete(forked.id);
```

### Reactive State & Low-Level Streams

- `session.conversation` (`StateEmitter<Conversation>`): current turns, streaming deltas, reasoning
  steps, and `ConversationState` (`Idle`, `Listening`, `Responding`, `Working`, `Ended`).
- `session.turnMessagesLive` (`StateEmitter<List<TurnMessage>>`): reactive channel-shaped messages
  useful for incognito or custom transcripts.
- `session.isConnected` (`StateEmitter<bool>`) and `session.failure`
  (`StateEmitter<AgentsException?>`): automatic resumable WebSocket reconnection state.
- `session.events()` and `session.on(AgentEventKind.error)`: raw typed event stream (including
  typed `AgentError` / `AgentErrorContext`).

---

## Logging

Logs are off by default. To see them in the console, add this to `main()`:

```dart
StreamLogger.configure(
  const StreamLogConfig(
    priority: StreamLogPriority.info,
  ),
);
```

Use `warning` to see only what failed, or `debug` for more detail. Stream Feeds shares this logger,
so its logs are turned on too; this SDK's tags start with `SA:`. Stream Video has its own
`StreamLogger`: in a file that imports both, add `hide StreamLogger` to the Stream Video import.

To choose what is logged and where it goes, pass a `filter` and a `handler`:

```dart
StreamLogger.configure(
  StreamLogConfig(
    // Only this SDK's logs.
    filter: const StreamLogFilter.prefix(
      {'SA:': StreamLogPriority.info},
      otherwise: StreamLogPriority.none,
    ),
    // To the console, and to your own logging.
    handler: StreamLogHandler.composite([
      const StreamLogHandler.console(),
      StreamLogHandler.from((record) => myLogger.log(record.message, record.error)),
    ]),
  ),
);
```

The SDK does not log tokens itself, but an error can hold a URL, what a tool was given, or whatever
your own code put in it.

---

## Flutter UI, Chat & Voice

For Flutter apps, switch your dependency to
[`stream_agents_ui`](https://pub.dev/packages/stream_agents_ui)
for text/chat or [`stream_agents_voice`](https://pub.dev/packages/stream_agents_voice) for chat +
real-time voice and camera vision. Together they re-export `stream_agents_core` and provide:

- Drop-in self-contained Flutter widgets: `AgentSessionView`, `MessageList`, `MessageComposer`,
  `ToolApprovalCard`, `VoiceView`, `VoiceCameraPreview`, `VoiceCaptions`, `AITheme`, and
  `VoiceTheme`
- Flutter state controllers: `AgentSessionController`, `VoiceController`,
  `AIConversationListController`, and `MessageComposerController`
- Reading the conversation's Stream Chat channel, and Stream Video voice calls (`VoiceSession`)
- Automatic Flutter app-lifecycle and network-connectivity reconnection via
  `StreamAgentsFlutter.ensureInitialized()`

---

## License

Apache License 2.0. See [LICENSE](LICENSE).
