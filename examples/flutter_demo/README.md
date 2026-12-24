# Flutter demo

A support agent for Larkspur, a shop: it looks up the caller's orders, decides with its refund
skill and its knowledge of the shop's policy whether they are owed a refund, and refunds them
once they agree. The app talks to it in a Chat tab and a Voice tab, on iOS and Android.

```
agent.yaml           the agent's tools, as the app declares them
instructions.md      what the agent is told
skills/              the refund skill
knowledge/           the shop's policy, which the agent searches
configure/main.go    the backend half that runs once: stores the agent, its skill and knowledge
backend/main.go      the backend half that stays up: signs the device's Stream token
pubspec.yaml         builds the app against packages/ as it is in this checkout
lib/                 the phone half: chat, voice, and tools that run on the device
```

## Run it

The agent runs on Stream's hosted router. You need the
[Stream CLI](https://getstream.io/cli/docs/install/), Go 1.25 or newer and Flutter. From this
directory, pick or create the Stream app the agent runs in, and write its API key and secret to
`.env`. Git ignores `.env` and the `.stream/` that `getstream init` writes.

```bash
cd examples/flutter_demo
getstream init              # pick or create a Stream app
getstream env --target web  # writes STREAM_API_KEY and STREAM_API_SECRET to .env
set -a; source .env; set +a
go run ./configure
go run ./backend
```

`configure` stores the agent, its skill and its knowledge; run it again whenever this directory
changes. The backend signs the device's Stream token with the secret, does not start without
it, and listens on `:8099`. It has no sign-in: anyone who can reach its port can get a token for
any user. Use a throwaway Stream app and a network you trust. Then run the app on a simulator or
emulator, with the same key:

```bash
flutter run --dart-define=STREAM_API_KEY=<the STREAM_API_KEY in .env>
```

The iOS simulator reaches your Mac's localhost, and the Android emulator reaches it as
`10.0.2.2`, so it works as it stands. On a device, add `--dart-define=BACKEND_URL=...` with your
Mac's address on the network, for example `http://192.168.1.20:8099`.

To run it on a router of your own, run the router from a checkout of
[GetStream/Agents](https://github.com/GetStream/Agents) with `ROUTER_AUTH_MODE=noauth` and
`DEVELOPMENT=true` in its `.env`, run `configure` and `backend` with
`STREAM_ACCELERATION_URL=http://localhost:8080` and `STREAM_ACCELERATION_CUSTOMER_ID=examples`
(and the router's `STREAM_API_SECRET` for the backend), and run the app with
`--dart-define=ROUTER_URL=http://localhost:8080` and `--dart-define=CUSTOMER_ID=examples` beside
the router's `STREAM_API_KEY`. On the Android emulator, `localhost` is the emulator itself, so
use `http://10.0.2.2:8080` there, or run `adb reverse tcp:8080 tcp:8080` first.

The app depends on `packages/stream_agents_voice` (and `stream_agents_ui`) by path, so a change to
the SDK shows up in the app immediately without publishing it — with zero external AI or core UI
package dependencies.

The Chat tab runs on the agent's own model, as a call does: which model a session runs on is the
backend's to choose, and the router refuses a device that names one.

## What the app shows

- **Chat** is a text session: no call is joined, nothing is transcribed or spoken, and the
  replies still come through the same model with the same instructions, skills and knowledge a
  call would have had. The session is kept in a Stream Chat channel, which the router writes and
  the app shows with `stream_agents_ui`'s self-contained Material 3 UI (`AgentSessionView`):
  - `MessageList` lays the conversation out in turns. The reply streams in below the
    question without moving it, and `AIReplyActionsView` copies, shares, and rates each finished
    reply.
  - The model's reasoning shows as it thinks (`StreamingReasoningView`), reassembled from the
    live updates by `LiveReasoning`.
  - Each tool call shows as it runs (`AIToolCallView`).
  - What the agent is working on before it answers shows as `AITypingIndicatorView`.
  - `MessageComposer` asks and stops a reply, and `SuggestionsView` starts a conversation.
- The app is styled with Material 3 and `AITheme` + `VoiceTheme` in
  light and dark mode.
- **Voice** starts a session, which puts the agent on a call, and joins it over Stream Video as
  the same user, with the token `backend` signed. On Android the app asks for the microphone
  first; on iOS the system asks when the call first uses it.
  - The agent is Stream's voice glow (`VoiceGlow`). It moves with the agent's voice in
    Stream's blue and with yours in red. Who is talking comes from the call's audio levels:
    the agent first, and you only after a moment of talking and once the agent's echo has died
    away. Stream Video for Flutter has no per-frame audio level, so these are the levels the
    SFU reports, coarser than the iOS demo's meter: the glow follows the voices a little
    behind them.
  - Underneath it, a word says what the agent is doing: "Listening", "Thinking", "Working on
    refund decision", "Speaking".
  - The button at the top right picks the glow or Stream's voice wave (`VoiceWave`).
  - What is being said is captioned at the bottom, a sentence at a time: the agent's reply at
    the pace of its voice, what you said in italics once it is transcribed.
  - The call carries on while the Chat tab is shown, and ends with the hang-up button or when
    the agent leaves.
- **`lookup_order`** is a tool the model calls that runs in `lib/demo.dart`. Its data never
  leaves the phone; the agent asks, and only sees the answer. Ask about order `A-1042` or
  `A-1043`.
- **`issue_refund`** asks first. Ask for a refund on `A-1042`: once the refund skill says it is
  owed, the agent calls it, and the call waits for you.
  - In Chat the question is rendered inline on the reply's step (`ToolApprovalCard`), answered
    directly through `AgentSessionController.decideTool`.
  - On a call it is a card above the controls (`VoiceToolApprovalCard` / `ToolApprovalCard`),
    which shows the answer sending until the call moves on.
  - Choosing Refund runs the tool; choosing Not now tells the agent you declined.
