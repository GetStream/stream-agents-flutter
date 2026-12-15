# Stream Agents Flutter SDK

<p align="center">
  <a href="https://pub.dev/packages/stream_agents_voice"><img src="https://img.shields.io/pub/v/stream_agents_voice.svg" alt="pub" /></a>
  <a href="https://dart.dev"><img src="https://img.shields.io/badge/Dart-3.12%2B-0175c2" alt="Dart 3.12+" /></a>
  <a href="https://flutter.dev"><img src="https://img.shields.io/badge/Flutter-3.44%2B-02569b" alt="Flutter 3.44+" /></a>
  <a href="https://getstream.io/agents/docs/"><img src="https://img.shields.io/badge/Platforms-iOS%20%7C%20Android%20%7C%20Web%20%7C%20Desktop-lightblue" alt="iOS | Android | Web | Desktop" /></a>
</p>

Flutter & Dart SDK for the open-source [Stream Agents Go framework](https://github.com/getstream/agents) — one codebase across iOS, Android, web, and desktop. You probably want to star the main repo.

* **Build quickly.** Build complex text, voice, and vision agents for support, legal, healthcare, and more (be sure to get the skills at [getstream.io/SKILL.md](https://getstream.io/SKILL.md)).
* **Sovereign AI.** No lock-in to specific model persistence or memory. Swap instantly when better models come out, or when you want a cheaper open model (or your own).
* **Performance and edge.** Fast Go backend — the hosted version runs on an edge network around the world for optimal performance, with WARP for fast audio.
* **Built for Flutter.** Drop-in Material 3 widgets with GLSL voice visualizers, streaming Generative UI (OpenUI & A2UI), chat + voice + camera in one continuous session, zero WebRTC in chat-only apps (`stream_agents_ui`), and a pure-Dart core (`stream_agents_core`).

**Features:** Material 3 widgets, ChangeNotifier state, Generative UI (OpenUI & A2UI), Voice & Telephony, Vision, On-device tools, Connectors (Slack, Linear, Gmail...), Sandboxes, Routing, Search, Cost controls, Progressive tool loading, Memory & knowledge, Video

Drop in `AgentSessionView` and `VoiceView` for a complete assistant experience, theme them with Stream's design tokens (`StreamTheme`), customize any slot with builders and `AITheme` / `VoiceTheme`, or build your own UI on top of `AgentSessionController` and `VoiceController`:

<table>
  <tr>
    <td align="center" valign="top" width="33%">
      <img src="docs/images/chat.png" alt="Chat UI with live reasoning, Markdown tables, and syntax-highlighted Dart code blocks" width="260" /><br />
      <strong>Chat, Reasoning &amp; Markdown</strong><br />
      <sub>Streaming text, collapsible reasoning, tables, LaTeX math, code blocks, dictation &amp; attachments</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <img src="docs/images/tools.png" alt="On-device tool calls, OAuth connector sign-in card, and human-in-the-loop approval card" width="260" /><br />
      <strong>Tools, Approvals &amp; OAuth</strong><br />
      <sub>Device tools, human-in-the-loop approval cards, and in-chat connector sign-in</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <img src="docs/images/voice.png" alt="Real-time VoiceView with GLSL VoiceGlow visualization, live captions, tool activity, and call controls" width="260" /><br />
      <strong>Real-Time Voice &amp; Vision</strong><br />
      <sub>GLSL-backed <code>VoiceGlow</code> / <code>VoiceWave</code>, live captions, tool activity &amp; camera vision</sub>
    </td>
  </tr>
</table>

Explore every public widget interactively — across light, dark, and custom brand themes with zero backend or WebRTC setup — in [`examples/widgetbook`](examples/widgetbook).

## Quick Links

- Quickstarts: build an agent and connect a Flutter app to it, with the backend in [Python](https://getstream.io/agents/docs/quickstart/?client=flutter&server=python), [Go](https://getstream.io/agents/docs/quickstart/?client=flutter&server=go-golang), [Node](https://getstream.io/agents/docs/quickstart/?client=flutter&server=javascript), [Ruby](https://getstream.io/agents/docs/quickstart/?client=flutter&server=ruby), [PHP](https://getstream.io/agents/docs/quickstart/?client=flutter&server=php), [.NET](https://getstream.io/agents/docs/quickstart/?client=flutter&server=dotnet-csharp) or [Rust](https://getstream.io/agents/docs/quickstart/?client=flutter&server=rust)
- [Documentation](https://getstream.io/agents/docs/): agents, sessions, tools, connectors and auth
- [State](https://getstream.io/agents/docs/state/?client=flutter): a custom UI on `AgentSessionController` and `VoiceController`
- [UI and theming](https://getstream.io/agents/docs/ui/?client=flutter): `StreamTheme`, `AITheme`, the slot builders and generative UI
- Sample apps: [`flutter_assistant`](examples/flutter_assistant) (Juno, a complete assistant with chat, voice, device tools, connectors, and generative UI), [`flutter_demo`](examples/flutter_demo) (a compact chat and voice demo with device tools), and [`widgetbook`](examples/widgetbook) (an interactive catalog of every UI widget)
- [`stream-flutter` agent skill](https://getstream.io/agent-skills/docs/skills/stream-flutter/): teaches Claude Code, Cursor or Codex to build with this SDK. Add it with `getstream skills stream-flutter`, or start from [getstream.io/SKILL.md](https://getstream.io/SKILL.md)
- [MCP server](https://getstream.io/cli/docs/mcp/): gives your coding agent access to your Stream apps

## Generative UI

Pair `AgentSessionView`'s format-agnostic `uiBuilder` (and `VoiceView.uiBuilder`) with [`stream_chat_flutter_ai_openui`](https://pub.dev/packages/stream_chat_flutter_ai_openui) and [`stream_chat_flutter_ai_a2ui`](https://pub.dev/packages/stream_chat_flutter_ai_a2ui) so agents can reply with interactive Flutter widgets instead of plain text — combining built-in components (charts, forms, tabs, callouts, follow-ups) with your own app-specific widgets:

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/images/genui-openui.png" alt="OpenUI generative UI card with grouped bar chart, callout, filter chips, and follow-up actions" width="280" /><br />
      <strong>Built-in OpenUI Components</strong><br />
      <sub>Charts, callouts, interactive forms, chips, and follow-up actions with zero custom widget code</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/images/genui-custom.png" alt="Custom Flutter widgets inside an OpenUI card: restaurant cards, availability gauge, and interactive table selector" width="280" /><br />
      <strong>Custom Native Flutter Widgets</strong><br />
      <sub>Mix your own branded widgets (<code>RestaurantCard</code>, <code>AvailabilityGauge</code>, <code>SeatSelector</code>) into agent replies</sub>
    </td>
  </tr>
</table>

Wire one or both renderers into `AgentSessionView` with `uiBuilder` (see [`examples/flutter_assistant/lib/agent_chat.dart`](examples/flutter_assistant/lib/agent_chat.dart) for a complete OpenUI + A2UI bridge):

```dart
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_chat_flutter_ai/stream_chat_flutter_ai.dart' as genui;
import 'package:stream_chat_flutter_ai_openui/stream_chat_flutter_ai_openui.dart';

final uiHost = genui.AIUIHost(
  components: MyCustomComponents.all,
  renderers: [OpenUIRenderer()],
  send: (action) => _session.sendUIAction(
    AIUIAction(
      messageId: action.messageId,
      format: AIUIFormat(action.format),
      name: action.name,
      label: action.label,
      payload: action.payload,
    ),
  ),
);

AgentSessionView(
  controller: _session,
  uiBuilder: (context, doc, messageId, _) => buildOpenUIView(uiHost, doc, messageId),
);
```


## Installation

```yaml
dependencies:
  stream_agents_ui: ^0.9.0
  # Only for real-time voice and camera vision. Leave it out for chat with no WebRTC.
  stream_agents_voice: ^0.9.0
```

Declare the platform permissions your app uses. The composer takes photos and dictates, and voice adds calls and camera vision:

- **iOS (`Info.plist`)**: `NSCameraUsageDescription` (the composer's Camera, and camera vision), `NSPhotoLibraryUsageDescription` (the system photo picker never asks for it, but App Store review requires it), `NSMicrophoneUsageDescription` (dictation and voice calls; iOS stops the app if it is missing when either starts), and `NSSpeechRecognitionUsageDescription` (dictation).
- **macOS**: the same `Info.plist` keys, and the `com.apple.security.device.audio-input` entitlement.
- **Android (`AndroidManifest.xml`)**: `RECORD_AUDIO` and a `<queries>` entry for the `android.speech.RecognitionService` intent (dictation); for voice, also `MODIFY_AUDIO_SETTINGS`, `CAMERA`, `BLUETOOTH_CONNECT`, `INTERNET`, and `ACCESS_NETWORK_STATE`.

Leave out the composer's `+` menu with `enableAttachments: false`, or its dictation with `enableVoiceDictation: false`.

## Quickstart

### 1. Create the client, a session and a response

Create `StreamAgents` with your Stream API key and set the user. In development, return a token from `getstream token jlahey --ttl 2h`. In production, fetch it from your backend; the callback is invoked again when the token expires.

```dart
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

final agents = StreamAgents(apiKey: 'your_api_key');

/// Call once at startup: reconnects the session on app lifecycle and network changes, and opens
/// sessions in the device's timezone.
void setUpAgents() {
  WidgetsFlutterBinding.ensureInitialized();
  StreamAgentsFlutter.ensureInitialized();
}

void signIn() {
  agents.setUser(const StreamUser(id: 'jlahey'), token: () async => 'your_user_token');
}

// Without any UI: ask something and print the answer as it arrives
Future<void> ask() async {
  final session = await agents.agent('my-agent').sessions.create();
  final events = session.events(); // take the stream before asking: it replays nothing
  await session.responses.create('Where is order 1042?');

  await for (final event in events) {
    if (event.kind == AgentEventKind.responseDelta) stdout.write(event.text);
    if (event.kind == AgentEventKind.responded) break;
  }
}
```

The same user and token sign in to Stream Chat and Stream Video. If your app already has a `StreamChatClient` or `StreamVideo`, hand them over with `agents.useChat(chatClient)` and `agents.useVideo(streamVideo)`.

### 2. Show a chat screen

`AgentSessionController` opens a session with the agent and holds the conversation: messages streaming in, reasoning, and tool calls. `AgentSessionView` renders it in Stream's design tokens, and its composer, with a `+` menu for photos and a microphone for dictation, calls `responses.create` for you:

```dart
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

void main() {
  setUpAgents();
  signIn(); // Call this when the user signs in
  runApp(
    MaterialApp(
      theme: ThemeData(extensions: [StreamTheme.light()]),
      darkTheme: ThemeData(brightness: Brightness.dark, extensions: [StreamTheme.dark()]),
      home: const AgentChatScreen(),
    ),
  );
}

class AgentChatScreen extends StatefulWidget {
  const AgentChatScreen({super.key});

  @override
  State<AgentChatScreen> createState() => _AgentChatScreenState();
}

class _AgentChatScreenState extends State<AgentChatScreen> {
  late final _session = AgentSessionController(agents: agents, agent: 'my-agent');

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Agent')),
    body: AgentSessionView(
      controller: _session,
      suggestions: const ['What can you help with?', "Summarize today's notes"],
    ),
  );
}
```

### 3. Add real-time voice

With `stream_agents_voice`, `_session.voice` is a call on the same session, so chat and voice share one transcript. Put your own voice button in the composer's field with `composerTrailingBuilder`, where it shows in the send button's place while there's nothing to send, and open `VoiceView` from it:

```dart
import 'dart:async'; // for unawaited
import 'package:stream_agents_voice/stream_agents_voice.dart';

// In _AgentChatScreenState
void _openVoice() {
  unawaited(
    Navigator.of(context)
        .push<void>(
          MaterialPageRoute(
            builder: (route) => Scaffold(
              body: VoiceView(
                voice: _session.voice,
                autoStart: true,
                onClose: () => Navigator.pop(route),
              ),
            ),
          ),
        )
        .whenComplete(_session.voice.leave),
  );
}

@override
Widget build(BuildContext context) => Scaffold(
  appBar: AppBar(title: const Text('Agent')),
  body: AgentSessionView(
    controller: _session,
    composerTrailingBuilder: (context, _) => IconButton.filled(
      tooltip: VoiceTranslations.of(context).talk,
      onPressed: _openVoice,
      icon: const Icon(Icons.graphic_eq_rounded),
    ),
  ),
);
```

On Android, request the microphone in `onRequestPermission`, such as with `permission_handler`; iOS asks automatically when the call starts. For a call without a chat screen, use `VoiceController.standalone(agents: agents, agent: 'my-agent')`. To let an agent with the `vision` skill see through the back camera, start with `await voice.start(camera: true)` or call `await voice.setCameraEnabled(true)` during the call.

### 4. Run tools on the phone

A tool you register in the app runs on the device, so it can use what only the phone knows. The agent only sees what the tool returns:

```dart
final lookupOrder = AgentTool(
  name: 'lookup_order',
  description: "Look up one of the user's orders by order number.",
  parameters: const {'order_id': ToolParam.string('The order number')},
  displayTitle: 'Looking up your order',
  run: (args) => orders.find(args.string('order_id')),
);

// In _AgentChatScreenState
late final _session = AgentSessionController(
  agents: agents,
  agent: 'my-agent',
  tools: [lookupOrder],
);
```

The agent's `agent.yaml` names the tool in a tool group and defines it with the same description and arguments:

```yaml
tools:
  - name: device
    tools: [lookup_order]
    definitions:
      - name: lookup_order
        description: Look up one of the user's orders by order number.
        display_title: Looking up your order
        parameters:
          type: object
          properties:
            order_id: {type: string, description: The order number}
          required: [order_id]
```

Pass `approval` to have the person allow each call before it runs. See [Client-side tools](https://getstream.io/agents/docs/tool-calling-and-dispatch/?client=flutter#client-side-tools).


## Run the demo apps

- **Component catalog (zero backend required):** Explore every widget in light, dark, and custom brand themes in [`examples/widgetbook`](examples/widgetbook):

  ```shell
  cd examples/widgetbook
  flutter pub get
  flutter run -d chrome   # or -d macos for Metal GLSL shader rendering
  ```

- **Full assistant ([`examples/flutter_assistant`](examples/flutter_assistant)):** Juno — chat, voice, camera vision, on-device Calendar/Reminders/Location tools, Gmail & Linear OAuth connectors, and OpenUI/A2UI generative UI. See [examples/flutter_assistant/README.md](examples/flutter_assistant/README.md) for backend and router setup.
- **Compact chat & voice demo ([`examples/flutter_demo`](examples/flutter_demo)):** Chat, voice (`VoiceGlow` and `VoiceWave`), and on-device order/refund tools with zero external UI dependencies. See [examples/flutter_demo/README.md](examples/flutter_demo/README.md).


## Requirements

Dart 3.12 and Flutter 3.44 or later, and iOS 15 or later (`image_picker_ios` requires it). Runs on iOS, Android, web, and desktop.

## Packages

Add only the packages your app needs. Each package re-exports the ones below it, and a chat-only app never downloads or links Stream Video / WebRTC.

| Package | What it provides | Depends on |
| --- | --- | --- |
| [`stream_agents_core`](packages/stream_agents_core) | The client (`StreamAgents`), sessions (`AgentSession`), tools (`AgentTool`), and conversation state in pure Dart — no Flutter, so it runs in a CLI, on a server, or in tests. | Pure Dart |
| [`stream_agents_ui`](packages/stream_agents_ui) | Drop-in Material 3 chat: `AgentSessionView`, `MessageList`, `MessageComposer`, reasoning, tool call, approval and OAuth cards, `AITheme`, and `AgentSessionController`, drawn with Stream's design tokens. No WebRTC. | `stream_agents_core`, `stream_chat`, `stream_core_flutter` |
| [`stream_agents_voice`](packages/stream_agents_voice) | Real-time voice and camera vision over Stream Video: `VoiceSession`, `VoiceController` (`session.voice`), `VoiceView`, `VoiceControls`, `VoiceGlow`, `VoiceWave`, and `VoiceTheme`. | `stream_agents_ui`, `stream_video_flutter` |

For interactive Generative UI replies, pair `stream_agents_ui` with [`stream_chat_flutter_ai_openui`](https://pub.dev/packages/stream_chat_flutter_ai_openui) and/or [`stream_chat_flutter_ai_a2ui`](https://pub.dev/packages/stream_chat_flutter_ai_a2ui).

## Development

From the repository root, with [Melos](https://melos.invertase.dev):

```shell
melos bootstrap
melos run lint:all
melos run test:all
```

The router this SDK talks to, its API spec, and the server SDKs are in [GetStream/Agents](https://github.com/GetStream/Agents). The package areas, regenerating the client, live tests, and releasing are in [DEVELOPMENT.md](DEVELOPMENT.md).
