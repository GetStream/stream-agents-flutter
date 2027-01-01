# Flutter assistant

Juno, a personal assistant: conversations kept in a drawer, a chat that shows its thinking and
its steps, a voice mode you switch into and back out of, tools that run on the phone for the
things only the phone knows, and the person's own Gmail and Linear, connected in the chat the
first time the agent needs them. The app runs on iOS and Android.

```
agent.yaml           what runs the agent: models, voice, search, greeting
instructions.md      what the agent is told
configure/main.go    the backend half that runs once: syncs this directory to the router
backend/main.go      the backend half that stays up: Stream tokens, sending from Gmail, and how
                     the agent answers
a2ui/                how the agent writes interactive UI in A2UI, for the app's components
openui/              the same in OpenUI
lib/                 the phone half: Flutter over stream_agents_ui, stream_agents_voice, and Stream's AI components
ios/                 Runner, with the calendar and reminders over EventKit (AppDelegate.swift)
android/             the app, with the calendar over the calendar provider (CalendarChannel.kt)
```

## Run it

The agent runs on Stream's hosted router. You need the
[Stream CLI](https://getstream.io/cli/docs/install/), Go 1.25 or newer and Flutter. From this
directory, pick or create the Stream app the agent runs in, and write its API key and secret to
`.env`. Git ignores `.env` and the `.stream/` that `getstream init` writes.

```bash
cd examples/flutter_assistant
getstream init              # pick or create a Stream app
getstream agents credit     # shows the organization's balance, then claims $5 of trial credit
getstream env --target web  # writes STREAM_API_KEY and STREAM_API_SECRET to .env
```

Store the agent in that app. This is the [Go SDK](https://github.com/GetStream/stream-agents-go)
doing what a phone is not allowed to do, and it reads the key and secret from the environment:

```bash
set -a; source .env; set +a
go run ./configure
```

`configure` syncs the directory with the Go SDK, then patches on `visible_tools` and `skills`,
which `agent.yaml` has no field for: the first shows a step for the phone's own tools on a reply,
and the second adds `vision`, which looks through the phone's camera on a call. It also lists
the app's return URL (`Assistant.returnUrl`) in the app policy's `allowed_return_urls`: the router
refuses a session a phone opens with a `return_url` the policy doesn't list, with a 400. It leaves
the agent answering in Markdown, until the app's settings choose [interactive UI](#interactive-ui).
Run it again whenever `agent.yaml` or `instructions.md` changes.

Leave the backend running, with the same key and secret in its environment. It signs the Stream
token the phone is its user with, and sends mail through the person's Gmail connection, which only
a server may do. It also changes what the agent is told when the app's settings choose how it
answers.

It has no sign-in: anyone who can reach its port can get a token for any user, and send mail from
any Gmail connected to the app. Use a throwaway Stream app and a network you trust.

```bash
go run ./backend
```

It listens on `:8098`. Run the app with the same Stream key:

```bash
flutter run --dart-define=STREAM_API_KEY=<the STREAM_API_KEY in .env>
```

The app reaches the backend on `http://localhost:8098`, the phone's own localhost. The iOS
simulator shares the Mac's. On Android, a phone or an emulator, `adb reverse` hands it on to the
Mac's, so run this first, and again whenever the phone reconnects:

```bash
adb reverse tcp:8098 tcp:8098
```

To reach the Mac over the network instead, pass its address with
`--dart-define=BACKEND_URL=http://192.168.1.20:8098`.

The hosted router runs the agent's model, its voice and web search on the organization's credit,
so there are no provider keys to set.

### Against a local router

To try the app on a router change that is not deployed yet, run the router from a checkout of
[GetStream/Agents](https://github.com/GetStream/Agents) with `ROUTER_AUTH_MODE=noauth` and
`DEVELOPMENT=true` in its `.env`, so it reads the unsigned token the SDKs send with a customer
id. Connectors need `ROUTER_DEV_KEK`, so make one if `.env` has none, and only once: running it
again leaves the secrets already stored unreadable.

```bash
git clone https://github.com/GetStream/Agents && cd Agents
grep -q '^ROUTER_DEV_KEK=.' .env || echo "ROUTER_DEV_KEK=$(openssl rand -hex 32)" >> .env
docker compose up --build
```

Then, in a shell without the hosted app's `.env` loaded:

```bash
cd examples/flutter_assistant
STREAM_ACCELERATION_URL=http://localhost:8080 STREAM_ACCELERATION_CUSTOMER_ID=examples \
  go run ./configure
STREAM_API_SECRET=<the router's STREAM_API_SECRET> \
STREAM_ACCELERATION_URL=http://localhost:8080 STREAM_ACCELERATION_CUSTOMER_ID=examples \
  go run ./backend
flutter run --dart-define=STREAM_API_KEY=<the router's STREAM_API_KEY> \
  --dart-define=ROUTER_URL=http://localhost:8080 --dart-define=CUSTOMER_ID=examples
```

On Android, also run `adb reverse tcp:8080 tcp:8080`. On a device reaching the Mac over the
network, use the Mac's address in `ROUTER_URL` too.

A local router needs `GOOGLE_API_KEY` for the agent's model, and `DEEPGRAM_API_KEY` and
`INWORLD_API_KEY` for a call. Web search needs one of `EXA_API_KEY`, `TAVILY_API_KEY` or
`PERPLEXITY_API_KEY`. Gmail and Linear need what [Gmail and Linear](#gmail-and-linear) says.

Chat and voice UI come directly from `stream_agents_ui` and `stream_agents_voice`. The cards the
agent writes are drawn by the SDK's own renderers, `stream_agents_a2ui` (`A2UIRenderer`) and
`stream_agents_openui` (`OpenUIRenderer`), in an `AIUIHost` with the app's six trip components:
the chat's (`MessageList(ui:)`), and one of the call screen's own, freed when the call ends. A tap on a card is sent
with `AgentSessionController.send`, its label as the person's message. Cards take the brand's
accent from the app's `StreamTheme`, and its corners from `A2UITheme` and `OpenUITheme`. The reply
format (A2UI or OpenUI) is picked in Settings.

## Gmail and Linear

The agent binds `gmail` and `linear` as each person's own (`connectors:` in
`agent.yaml`). Ask "what are my most important Linear tickets?" before Linear is connected, and
the agent's Linear call waits for you to sign in. Its step in the reply asks you to connect
Linear, with Connect and Not now.

Connect opens the router's sign-in page with `flutter_web_auth_2`: in a web authentication sheet
on iOS, and on Android in an Auth Tab, or a Custom Tab where the browser has none, with the
handoff token in its fragment. You sign in at Linear, the router stores the grant, and it hands
the page back to the app's own scheme, `io.getstream.visionagents.flutterassistant:/connected`.
Every new conversation names that as its session's `return_url`, and the router takes one only in
reverse domain form (RFC 8252 section 7.1). The call that waited then carries on in the same
reply, on your own account, and the agent answers with the list. Later conversations use the
account with no sign-in.

Not now ends the call without it, and the agent says so. A sign-in refused at Linear, or one not
finished within ten minutes, ends it the same way, and stopping the reply ends it too.

The credentials stay sealed in the router, and the app never sees them. Every connector signs in
this way, Gmail included. The router writes the sign-in on the call's `ai_tool_call` step
(`awaiting_authorization`, with an `authorization`), `stream_agents_ui`'s `ToolAuthorizationCard`
shows it, `AgentSessionController`'s `onSignIn` handler (`agent_chat.dart`) opens its page, and Not
now calls `AgentSession.declineLogin`. On Android the page comes
back from a Custom Tab through `flutter_web_auth_2`'s `CallbackActivity`, registered for the
app's scheme in `AndroidManifest.xml`; iOS needs nothing registered.

The sign-in page must be one the phone can open. The card offers only an `https` page, or an
`http` one on the phone's own localhost: the iOS simulator, or Android with `adb reverse`, with
`ROUTER_PUBLIC_URL=http://localhost:8080`. A phone reaching the Mac over the network needs the
router behind `https`, such as a tunnel, as its `ROUTER_PUBLIC_URL`, since the card will not open
a cleartext page elsewhere and Linear takes a plain `http` redirect only on localhost.

To try the sign-in again, delete the person's connection in the Volt dashboard, under Library ›
Connectors › Connections, or with `DELETE /v1/agents/connections/{id}`.

On the hosted router `go run ./configure` binds both, and Linear signs in with no setup. Gmail
signs each person in with the app's own Google OAuth client: until the app has one, `configure`
warns, and the agent says Gmail cannot be connected. Set it as
[Sign-in and OAuth clients](https://getstream.io/agents/docs/connectors/sign-in/) says.

A local router takes, once, `ROUTER_CONNECTORS_ENABLED=true`, `ROUTER_DEV_KEK` and
`ROUTER_PUBLIC_URL` in the repo-root `.env` (restart the router after a change), and
`go run ./configure` again, which binds both:

- Linear needs nothing more, since its MCP server registers the router's client by itself
  (dynamic client registration).
- Gmail needs a Google OAuth client of your own, with
  `<ROUTER_PUBLIC_URL>/v1/agents/connectors/oauth/callback` as an authorized redirect URI and
  set as the app's own with `PUT /v1/agents/connectors/gmail/oauth-client`. Without one, the
  agent says Gmail cannot be connected here.

## What the app shows

- **Conversations** are the router's, in the drawer the menu button opens: `sessions.query()`
  lists this user's, `sessions.search` finds them by title, and the router titles each one as it
  goes. They are under Today, Yesterday, This week and then their month, by when they started.
  Pull the list down to read it again; swipe one away to delete it. A new chat opens its session
  as its first message is typed, since opening one takes seconds, and one left unsent is deleted
  again on leaving it. One that ended carries on when it is next asked something, with the
  phone's tools.
- **Chat** is rendered with `stream_agents_ui`'s self-contained `MessageList` and
  `MessageComposer` driven by `AgentSessionController` over the session's channel.
  `MessageList` lays it out in turns: a question moves to the top and shows at once, and
  its reply writes itself out below it, with the model's reasoning as it thinks (reassembled
  from the live updates by `LiveReasoning`), each tool call as it runs, and the answer streaming
  in. Older messages load as you scroll up. Under a finished reply you can copy, share and rate
  it; sharing opens the platform's share sheet, and ratings stay on the phone, as the router
  takes none yet. The composer floats over the bottom of the conversation, which fades away
  under it, and its options sheet has **Think harder**, which asks with a higher
  `reasoning_effort`.
- The surrounding app chrome (drawer, settings, app bar) uses `stream_core_flutter` alongside
  `StreamTheme` in light and dark, while chat/voice surfaces use `stream_agents_ui` and
  `stream_agents_voice`.
- **Photos** from the composer's button go with the question, shrunk to 1280 pixels across,
  turned the way the camera held them, and inline as JPEG data URIs (`Photos.trySources`). The question
  shows them at once; the router uploads them to the conversation's channel and writes them on
  the person's message, where the chat shows them, and the model sees them with that question's
  reply.
- **Voice mode** is the waveform beside the composer. It starts voice on the open conversation,
  so the agent joins its call with the chat so far, and everything said on the call lands back in
  the chat. The chat's socket stays open and runs the tools, and a tool that asks first asks on a
  card over the call; the call is followed by a second session with none. The agent is Stream's
  voice glow, moving with its voice in Stream's colors and with yours in red, with a word for
  what it is doing and captions a sentence at a time, paced to its voice. The microphone is asked for as voice mode opens. Hang up, the close button or Back take
  the agent off the call and go back to the chat.
- **The camera** button in voice mode shows Juno what the phone is pointing at, through the back
  lens, with a preview of it. Ask "what's this?" and the agent's `vision` skill asks the call's
  session to look (`get_video_frames`), which answers with pictures the camera takes then. Try it
  on a phone or the Android emulator, whose camera is a test scene; the iOS simulator has none.
- **Tools on the phone**, in `device_tools.dart`: `get_local_context` (date, time, timezone),
  `get_location` (asks first), `list_events` (the calendar), `add_reminder` (asks first) and
  `send_email` (asks first, showing who it goes to). A tool that asks first asks on its step in
  the reply. On iOS a reminder goes in Reminders; Android has no Reminders an app can add to, so
  there it is an event in the calendar new events go in, at the time it is due, with an alert
  then, and it takes a due time. `send_email` has the app's
  backend send it through the router's proxy for the person's Gmail (`POST /gmail/send`). A seat
  selector card adds `reserve_table` once it is written, while a card has a free table not yet
  booked (see [Interactive UI](#interactive-ui)).

The app is the user `juno-owner`, Alex. `assistant.dart` holds the whole configuration: the
backend's URL, the Stream key, the agent's name and the user, and a router and customer id of
your own when the agent is not on the hosted router.

## Interactive UI

The gear beside New chat in the drawer opens Settings, where **Replies** chooses how the agent
answers: in Markdown, or with interactive UI in A2UI or OpenUI. The backend keeps
the choice as what the agent is told (`GET` and `PUT /reply-format`), so the app has nothing to
switch: its `AIUIHost` has a renderer for each format, and a reply shows whichever UI it carries
in `custom.ai_ui`. A conversation keeps the instructions it started with, so the next new one is
the first to answer the new way, and earlier replies keep theirs. What the agent is told for
each format is in `a2ui/instructions.md` and `openui/instructions.md`.

With A2UI or OpenUI chosen, ask "Plan a weekend in Ohrid" and the reply is UI rather than text: a
map of the places, the person's own calendar for those days, place cards with their photos, and
follow-ups. The map, the place cards and the calendar are the app's own widgets
(`lib/trip_components.dart`), described in `assets/UIComponents.json`, and both formats place them. They load what they show on the phone: the photos
from Wikipedia and the calendar from the device, which the agent never sees. Tapping a place, a
follow-up or a form's button asks the agent again: the person's message says what they did in
words and carries the action as `custom.ai_ui_action` (`responses.create(uiAction:)`).

Ask "Where should we eat in Ohrid tonight?" for the other kind of card: a `RestaurantCard` per
venue, an `AvailabilityGauge` of how full the first one is and a `SeatSelector` of its tables,
also the app's own. Tapping a free table asks to reserve it.

- **A card brings its own tool.** The agent cannot book a table until a seat selector has been
  shown in the conversation: once a card is written, it offers its tables to the conversation,
  which gives its session `reserve_table` (`SeatSelectorComponent.reserveTable`) with
  `AgentSession.addTools`. Tapping a free table has the agent call it with the table's id and
  zone, as the card shows them, which asks first ("Reserve this table?", with the table it
  names) and books that table on the newest card that offers it free. Once you allow it that
  card turns into the booking: the table, the time and a confirmation code. Each card keeps its
  own booking, so a conversation that showed two venues can book at both, even when their
  tables share ids. Bookings are kept while the conversation is open: opened again, a card
  offers its tables again. Once no card has a free table left to book, the tool is taken back
  with `AgentSession.removeTool`. The router's
  `GET /v1/agents/sessions/{id}/tools`, with the backend's credentials, lists `reserve_table`
  as `session` while it is given.
- **The UI streams in over the socket.** The router sends a reply's UI on the session's socket
  as the model writes it (`ui_delta`, then `ui_completed`), and writes it on the reply's message
  in Chat later, on a slower tick. The SDK's `AgentSessionController` reads each turn's UI into its
  `LiveUI`, which shows it on the reply until the message's own `ai_ui` is complete. Each part
  of the card animates in as it arrives, and the reply's text gives way to it rather than
  jumping.
- **A change to the last card is a patch.** Asked to change the card it just wrote, the agent
  writes only the statements that change, in an ```` ```openui-patch ```` block. The router
  merges them into that card before it writes the message, and the SDK does the same with what
  streams in, so the reply shows the whole card, changed.
- **The UI shows on a call too.** In voice mode the agent says a sentence or two and writes the
  same UI, which the router keeps out of what is spoken. Voice mode shows the newest of it under
  the glow, from the call's session: it comes up from below and grows as it is written, moving
  the glow, and tapping it asks the agent as in the chat. A seat selector on a call is booked
  through the chat's copy of the same reply: tapping a table asks the agent, the chat's card
  brings the tool, and the booking shows on the chat's card. The animations follow the phone's
  reduce-motion setting.
- **Settings › Brand** chooses the accent and corners the UI wears: Stream Default, Ember
  Hospitality or Nordic Mobility (`brand_theme.dart`), kept between launches. Cards already on
  screen take it on at once: the brand is an `A2UITheme` and an `OpenUITheme` over the
  conversation, which the renderers read from the widget tree, as the app's widgets do. The
  agent writes the same UI whichever is chosen.

## What is not here yet

Each of these waits on Stream's Flutter AI components, the Dart SDK or the router, not on the
app.

- **Sources.** A reply lists what it read in `support_message.sources` only when a shown tool's
  result is a citations object, and the built-in search answers in prose, so a searched reply
  never carries any. Stream's Flutter AI components have no view for them yet either.
- **A tool's question asked of one device.** `AIClientIdentity` takes the install's id, but no
  SDK sends one to the router, so a question waiting for the person can be answered from any
  of their devices, on iOS and Android too.
- A sign-in is not asked for on a call: voice mode shows only the questions of the phone's
  tools, and a connector's sign-in waits on the reply's step in the chat. Connect it in writing
  first.
- Closing the sign-in page midway leaves its Connect button unable to open it again, because
  the router hands a sign-in to the first browser that opens it. Not now and asking again begin
  a fresh one.
- A sign-in goes back to the app that started the conversation, the `return_url` of its
  session: one started on iOS or Android goes back to that app, and one from before
  `return_url` to the dashboard, so the page never comes back here. Start a new chat.
- A card's UI makes room for itself in the chat a part at a time: Stream's components animate
  each part in, but not the reply growing around it, which the app cannot reach.
- The Think harder chip reads "Think harder" rather than iOS's shorter "Think", since
  `ChatOption` has no short title.
