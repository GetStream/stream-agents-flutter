import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/agent_session_state.dart';
import 'package:stream_agents_ui/src/state/live_agent_session_engine.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import 'fake_chat.dart';
import 'fake_router.dart';
import 'fake_stream_chat.dart';
import 'turn_state.dart';

/// The channel of a kept conversation of [startRouter]'s.
const cid = 'messaging:agent-s1';

/// A question given back, with the photos of it that could not be read.
typedef Returned = ({AIRequestContext question, List<ComposerAttachment> without});

/// An engine, the state it writes into and the questions it gave back.
typedef LiveEngine = ({
  LiveAgentSessionEngine engine,
  AgentSessionState state,
  List<Returned> returned,
});

/// A photo that cannot be read.
final unreadablePhoto = ComposerAttachment.fromLoader(
  name: 'cat.jpg',
  readBytes: () async => throw const FormatException('unreadable'),
);

/// What the router sends as the agent starts using the tool `send_email`.
const toolCallStarted = {
  'type': 'tool_call.started',
  'turn_id': 't1',
  'tool_call_id': 'c1',
  'tool': 'send_email',
  'status': 'in_progress',
};

/// What the router sends as the agent asks for the approval of the tool `send_email`.
const approvalAsked = {
  'type': 'tool_call',
  'id': 'c1',
  'name': 'send_email',
  'arguments': '{}',
  'run': true,
};

/// Starts a router, stopped at the end of the test, and what makes sessions at it.
Future<({FakeTestRouter router, StreamAgents agents})> startRouter() async {
  final router = await FakeTestRouter.start();
  addTearDown(router.close);
  final agents = StreamAgents(url: router.url, customerId: 'acme', apiKey: 'key')
    ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
  addTearDown(agents.close);
  return (router: router, agents: agents);
}

/// Keeps the conversations of [agents] in the channel [cid], and returns it.
///
/// Its first socket opens, and Stream answers the later ones with [answersNext].
Future<FakeChat> keepConversation(
  FakeTestRouter router,
  StreamAgents agents, {
  List<ChatAnswer> answersNext = const [],
}) async {
  router.conversationId = cid;
  final chat = await FakeChat.use(
    agents,
    router,
    cid: cid,
    answers: [ChatAnswer.connect, ...answersNext],
  );
  addTearDown(chat.dispose);
  return chat;
}

/// Creates an engine that opens what [createSession] makes, closed at the end of the test.
LiveEngine liveEngine(
  Future<AgentSession> Function() createSession, {
  bool closeOnDispose = true,
  Future<bool> Function(String url)? onSignIn,
  AgentRequestOptions Function(AIRequestContext request)? requestBuilder,
}) {
  final state = AgentSessionState();
  addTearDown(state.dispose);
  final returned = <Returned>[];
  final engine = LiveAgentSessionEngine(
    state,
    createSession: createSession,
    closeOnDispose: closeOnDispose,
    onReturned: (question, {without = const []}) =>
        returned.add((question: question, without: without)),
    onSignIn: onSignIn,
    requestBuilder: requestBuilder,
  );
  addTearDown(() => engine.close(null));
  return (engine: engine, state: state, returned: returned);
}

/// Makes a session with the tool `send_email`, which asks for approval.
Future<AgentSession> chatWithTool(StreamAgents agents) => agents.chat(
  options: SessionOptions(
    tools: [
      AgentTool(
        name: 'send_email',
        description: 'Send an email',
        approval: const ToolApproval('Send email?'),
        run: (_) => 'sent',
      ),
    ],
  ),
);

/// Asks [question] and waits until its reply is being written.
Future<void> streamReply(FakeTestRouter router, LiveEngine live) async {
  await live.engine.send(question);
  router.latestSocket
    ..send({'type': 'responding', 'turn_id': 't1'})
    ..send({'type': 'response_delta', 'turn_id': 't1', 'text': 'It arrives'});
  await waitUntil(() => live.state.status.value == const ThinkingStatusStreaming());
}

/// Stops the socket of the session in [state] for good, with a frame over its limit.
Future<void> stopSocket(FakeTestRouter router, AgentSessionState state) async {
  final session = state.session.value!;
  router.latestSocket.sendRaw('a' * (17 << 20));
  await waitUntil(() => session.failure.value != null);
}

/// Completes once [session] has heard an event of [kind], and what follows it had its turn.
Future<void> hears(AgentSession session, AgentEventKind kind) async {
  final heard = Completer<void>();
  final subscription = session.on(kind, (_) => heard.complete());
  await heard.future;
  await subscription.cancel();
  await pumpEventQueue();
}

/// The commands of [type] the router got.
Iterable<Map<String, Object?>> commandsOf(FakeTestRouter router, String type) =>
    router.commands.where((command) => command['type'] == type);

/// The texts of the questions the router got.
List<Object?> questionsOf(FakeTestRouter router) => [
  for (final asked in router.asked) asked['text'],
];
