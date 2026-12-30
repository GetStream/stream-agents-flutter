import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/agent_session_controller.dart';
import 'package:stream_agents_ui/src/state/session_connection_state.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/fake_chat.dart';
import '../support/fake_router.dart';
import '../support/fake_stream_chat.dart';
import '../support/live_engine.dart';
import '../support/turn_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a channel Stream refuses for good fails the connection, keeping the session', () async {
    final (:live, chat: _, router: _) = await _losesItsChannel();

    expect(
      live.state.connection.value,
      isA<SessionConnectionFailed>()
          .having((failed) => failed.cause, 'cause', isA<TransportException>())
          .having((failed) => failed.message, 'message', contains('refused (43)')),
    );
    expect(live.state.session.value, isNotNull);
  });

  test('a lost channel says nothing of the socket', () async {
    final (:live, chat: _, router: _) = await _losesItsChannel();

    expect(live.state.isConnected.value, isTrue);
    expect(live.state.isReconnecting.value, isFalse);
  });

  test('Stop reaches the router with the channel lost', () async {
    final (:live, chat: _, :router) = await _losesItsChannel();

    await live.engine.interrupt();
    await waitUntil(() => commandsOf(router, 'interrupt').isNotEmpty);

    expect(commandsOf(router, 'interrupt'), hasLength(1));
  });

  test('Retry opens the channel again, Connecting meanwhile', () async {
    final (:live, :chat, router: _) = await _losesItsChannel();
    final states = <SessionConnectionState>[];
    live.state.connection.addListener(() => states.add(live.state.connection.value));

    await live.engine.retry();
    chat.receive('r1', 'It arrives.', userId: 'a1', fromAgent: true);
    await waitUntil(() => live.state.messages.value.isNotEmpty);

    expect(states, const [SessionConnectionConnecting(), SessionConnectionReady()]);
  });

  test('Retry keeps the session whose channel was lost', () async {
    final (:live, chat: _, :router) = await _losesItsChannel();
    final session = live.state.session.value;

    await live.engine.retry();

    expect(live.state.session.value, same(session));
    expect(router.createdBodies, hasLength(1));
  });

  test('Retry fails again when the channel is refused again', () async {
    final (:live, chat: _, router: _) = await _losesItsChannel(refusals: 2);

    await live.engine.retry();

    expect(live.state.connection.value, isA<SessionConnectionFailed>());
  });

  test('a question asked with the channel lost opens it again', () async {
    final (:live, chat: _, :router) = await _losesItsChannel();

    await live.engine.send(question);
    await waitUntil(() => live.state.connection.value is SessionConnectionReady);

    expect(questionsOf(router), [question.text]);
    expect(live.state.connection.value, const SessionConnectionReady());
  });

  test('a question goes with the channel refused again', () async {
    final (:live, chat: _, :router) = await _losesItsChannel(refusals: 2);

    await live.engine.send(question);
    await _waitUntilFailed(live);

    expect(questionsOf(router), [question.text]);
    expect(live.state.status.value, const ThinkingStatusThinking());
    expect(live.state.connection.value, isA<SessionConnectionFailed>());
  });

  test('a question asked with the channel lost does not wait for it to open', () async {
    final (:live, chat: _, :router) = await _losesItsChannelForNow();

    await live.engine.send(question).timeout(const Duration(seconds: 5));

    expect(questionsOf(router), [question.text]);
    expect(live.state.connection.value, const SessionConnectionConnecting());
    router.queryGate!.complete();
  });

  test('a question asked with the channel lost stays on screen until the chat shows it', () async {
    final (:live, chat: _, :router) = await _losesItsChannel();
    // A reply missed meanwhile, which a page read before the question is posted ends with.
    router
      ..page = ['m1']
      ..pageFromAgent = true
      ..responseGate = Completer<void>();

    final asking = live.engine.send(question);
    await waitUntil(() => router.asked.isNotEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final (pending, status) = (live.state.pendingMessage.value, live.state.status.value);
    router
      ..page = ['m1', 'q1']
      ..responseGate!.complete();
    await asking;
    await waitUntil(() => live.state.messages.value.isNotEmpty);

    expect(pending?.text, question.text);
    expect(status, const ThinkingStatusThinking());
    expect(live.state.messages.value.last.id, 'q1');
  });

  test('a question that fails to send with the channel lost opens it again', () async {
    final (:live, chat: _, :router) = await _losesItsChannel();
    router.failResponses = 500;

    await live.engine.send(question);
    await waitUntil(() => live.state.connection.value is SessionConnectionReady);

    expect(live.state.status.value, isA<ThinkingStatusError>());
  });

  test('an approval given with the channel lost does not wait for it to open', () async {
    final (:live, :chat, :router) = await _losesItsChannelForNow(
      whileOpen: (chat) => chat.receive(
        'r1',
        '',
        userId: 'a1',
        fromAgent: true,
        attachments: const [_approvalShown],
      ),
    );

    await live.engine.decideTool('c1', allowed: true).timeout(const Duration(seconds: 5));
    await waitUntil(() => commandsOf(router, 'tool_approval').isNotEmpty);

    expect(
      live.state.toolApprovalStates.value['c1'],
      const AIToolApprovalSent(AIToolApprovalDecision.allowed),
    );
    router.queryGate!.complete();
  });

  test('opening with the channel lost returns the session without waiting for it', () async {
    final (:live, chat: _, :router) = await _losesItsChannelForNow();

    final session = await live.engine.open().timeout(const Duration(seconds: 5));

    expect(session, same(live.state.session.value));
    expect(live.state.connection.value, const SessionConnectionConnecting());
    router.queryGate!.complete();
  });

  test('a question goes with the channel refused and the socket away', () async {
    final (:live, chat: _, :router) = await _losesItsChannel(refusals: 2);
    router.socketGate = Completer<void>();
    await router.latestSocket.drop();
    await waitUntil(() => live.state.isReconnecting.value);

    await live.engine.send(question);

    expect(questionsOf(router), [question.text]);
    expect(live.state.status.value, const ThinkingStatusThinking());
    router.socketGate!.complete();
  });

  test('stopping a question asked with the channel lost tells the router', () async {
    final (:live, chat: _, :router) = await _losesItsChannelForNow();
    await live.engine.send(question).timeout(const Duration(seconds: 5));

    await live.engine.interrupt();
    await waitUntil(() => commandsOf(router, 'interrupt').isNotEmpty);

    expect(live.returned, isEmpty);
    expect(live.state.status.value, const ThinkingStatusIdle());
    router.queryGate!.complete();
  });

  test('two questions asked with the channel lost open it again once', () async {
    final (:live, chat: _, :router) = await _losesItsChannelForNow();
    final queries = router.queried.length;

    await live.engine.send(question).timeout(const Duration(seconds: 5));
    await live.engine.send(question).timeout(const Duration(seconds: 5));
    await waitUntil(() => router.queried.length > queries);
    router.queryGate!.complete();
    await waitUntil(() => live.state.connection.value is SessionConnectionReady);

    // The channel lost before reads it too, as the chat it follows is back.
    expect(router.queried, hasLength(queries + 2));
  });

  test('one Retry opens the channel again and sends the question that failed', () async {
    final (:live, chat: _, :router) = await _losesItsChannel(refusals: 2);
    router.failResponses = 500;
    await live.engine.send(question);
    await _waitUntilFailed(live);
    final failed = live.state.status.value;
    router.failResponses = null;

    await live.engine.retry();
    await waitUntil(() => live.state.connection.value is SessionConnectionReady);

    expect(failed, isA<ThinkingStatusError>());
    expect(questionsOf(router), [question.text]);
    expect(live.state.connection.value, const SessionConnectionReady());
  });

  test('Retry sends the question that failed also with the channel refused again', () async {
    final (:live, chat: _, :router) = await _losesItsChannel(refusals: 3);
    router.failResponses = 500;
    await live.engine.send(question);
    await _waitUntilFailed(live);
    router.failResponses = null;

    await live.engine.retry();

    expect(questionsOf(router), [question.text]);
  });

  test('a question asked with the session stopped too fails and keeps the conversation', () async {
    final (:live, chat: _, :router) = await _losesItsChannel();
    await stopSocket(router, live.state);
    final session = live.state.session.value!;

    await live.engine.send(question);

    expect(
      live.state.status.value,
      isA<ThinkingStatusError>().having((e) => e.cause, 'cause', same(session.failure.value)),
    );
    expect(live.state.session.value, same(session));
    expect(router.createdBodies, hasLength(1));
  });

  test('Retry with the session stopped too opens another and sends the question', () async {
    final (:live, chat: _, :router) = await _losesItsChannel();
    await stopSocket(router, live.state);
    await live.engine.send(question);

    await live.engine.retry();

    expect(live.state.session.value?.id, 's2');
    expect(questionsOf(router), [question.text]);
  });

  test('an approval of a call the chat shows goes with the channel refused again', () async {
    final (:router, :agents) = await startRouter();
    final chat = await keepConversation(router, agents, answersNext: [_refused, _refused]);
    final live = liveEngine(agents.chat);
    await live.engine.open();
    chat.receive('r1', '', userId: 'a1', fromAgent: true, attachments: const [_approvalShown]);
    await waitUntil(() => live.state.messages.value.isNotEmpty);
    chat.server.drop();
    await _waitUntilFailed(live);

    await live.engine.decideTool('c1', allowed: true);
    await waitUntil(() => commandsOf(router, 'tool_approval').isNotEmpty);

    expect(
      live.state.toolApprovalStates.value['c1'],
      const AIToolApprovalSent(AIToolApprovalDecision.allowed),
    );
  });

  test('a sign-in is declined with the channel refused again', () async {
    final (:live, chat: _, :router) = await _losesItsChannel(refusals: 2);

    await live.engine.declineToolAuthorization('c1');
    await waitUntil(() => commandsOf(router, 'tool_approval').isNotEmpty);

    expect(live.state.toolAuthorizationStates.value['c1'], const AIToolAuthorizationDeclined());
  });

  test('an approval with the session stopped fails and keeps the conversation', () async {
    final (:live, chat: _, :router) = await _losesItsChannel();
    await stopSocket(router, live.state);
    final session = live.state.session.value;

    await live.engine.decideTool('c1', allowed: true);

    expect(live.state.toolApprovalStates.value['c1'], isA<AIToolApprovalFailed>());
    expect(live.state.session.value, same(session));
    expect(router.createdBodies, hasLength(1));
  });

  test('declining a sign-in with the session stopped fails and keeps the conversation', () async {
    final (:live, chat: _, :router) = await _losesItsChannel();
    await stopSocket(router, live.state);
    final session = live.state.session.value;

    await live.engine.declineToolAuthorization('c1');

    expect(live.state.toolAuthorizationStates.value['c1'], isA<AIToolAuthorizationFailed>());
    expect(live.state.session.value, same(session));
    expect(router.createdBodies, hasLength(1));
  });

  test('an approval given with the channel lost opens it again', () async {
    final (:live, chat: _, router: _) = await _losesItsChannel();

    await live.engine.decideTool('c1', allowed: true);
    await waitUntil(() => live.state.connection.value is SessionConnectionReady);

    expect(live.state.connection.value, const SessionConnectionReady());
  });

  test('a channel that follows the conversation again by itself is Ready', () async {
    final (:router, :agents) = await startRouter();
    final chat = await keepConversation(router, agents);
    final live = liveEngine(agents.chat);
    await live.engine.open();
    router.failQuery = true;
    chat.server.drop();
    await _waitUntilFailed(live);

    router.failQuery = false;
    await waitUntil(
      () => live.state.connection.value is! SessionConnectionFailed,
      timeout: const Duration(seconds: 25),
    );

    expect(live.state.connection.value, const SessionConnectionReady());
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('a channel back after the socket could not open leaves the connection failed', () async {
    final (:router, :agents) = await startRouter();
    final chat = await keepConversation(router, agents);
    router.refuseSockets = true;
    final live = liveEngine(() => agents.sessions.attach('s1', start: false));
    await expectLater(live.engine.open(), throwsA(isA<AgentsException>()));

    await _losesAndFindsItsChannel(router, chat);

    expect(live.state.connection.value, isA<SessionConnectionFailed>());
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('a channel back after the socket stopped for good shows why the session stopped', () async {
    final (:router, :agents) = await startRouter();
    final chat = await keepConversation(router, agents);
    final live = liveEngine(agents.chat);
    await live.engine.open();

    await _losesAndFindsItsChannel(
      router,
      chat,
      meanwhile: () async {
        await _waitUntilFailed(live);
        await stopSocket(router, live.state);
      },
    );

    expect(live.state.connection.value, const SessionConnectionReady());
    expect(live.state.error.value, same(live.state.session.value!.failure.value));
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('a failed Retry leaves the channel coming back by itself', () async {
    final (:router, :agents) = await startRouter();
    final chat = await keepConversation(router, agents);
    final live = liveEngine(agents.chat);
    await live.engine.open();
    router.failQuery = true;
    chat.server.drop();
    await _waitUntilFailed(live);

    await live.engine.retry();
    final retried = live.state.connection.value;
    router.failQuery = false;
    await waitUntil(
      () => live.state.connection.value is SessionConnectionReady,
      timeout: const Duration(seconds: 25),
    );
    chat.receive('r1', 'It arrives.', userId: 'a1', fromAgent: true);
    await waitUntil(() => live.state.messages.value.isNotEmpty);

    expect(retried, isA<SessionConnectionFailed>());
    expect(live.state.messages.value.single.text, 'It arrives.');
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('a Retry that fails once the channel is back by itself leaves it Ready', () async {
    final (:router, :agents) = await startRouter();
    final chat = await keepConversation(router, agents);
    final live = liveEngine(agents.chat);
    await live.engine.open();
    router.failQuery = true;
    chat.server.drop();
    await _waitUntilFailed(live);
    final refused = Completer<void>();
    var queries = 0;
    chat.server.answerQueries((request) async {
      if (!request.path.endsWith('/query')) return (200, '{}', Duration.zero);
      if (++queries > 1) return (201, chatPage([chatMessage('m1', text: 'm1')]), Duration.zero);
      await refused.future;
      return (500, '{"message":"query failed"}', Duration.zero);
    });

    final retrying = live.engine.retry();
    await waitUntil(
      () => live.state.messages.value.isNotEmpty,
      timeout: const Duration(seconds: 25),
    );
    final meanwhile = live.state.connection.value;
    refused.complete();
    await retrying;

    expect(meanwhile, const SessionConnectionConnecting());
    expect(live.state.connection.value, const SessionConnectionReady());
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('a channel lost while the socket still opens fails the open', () async {
    final (:router, :agents) = await startRouter();
    await keepConversation(router, agents);
    router
      ..page = ['m1']
      ..socketGate = Completer<void>();
    final live = liveEngine(() => agents.sessions.attach('s1', start: false));
    final opening = live.engine.open().then<Object>((s) => s, onError: (Object error) => error);
    await waitUntil(() => live.state.messages.value.isNotEmpty);

    await agents.disconnect();
    router.socketGate!.complete();

    expect(await opening, isA<AgentsException>());
    expect(live.state.connection.value, isA<SessionConnectionFailed>());
  });

  test('a channel opened again as the engine closes is let go, and shows nothing', () async {
    final (:live, :chat, :router) = await _losesItsChannel();
    router
      ..page = ['m1']
      ..queryGate = Completer<void>();
    final queries = router.queried.length;
    unawaited(live.engine.retry());
    await waitUntil(() => router.queried.length > queries);

    final closing = live.engine.close(null);
    router.queryGate!.complete();
    await closing;
    await waitUntil(() => chat.server.answered.any((r) => r.path.endsWith('/stop-watching')));

    expect(chat.server.watching('conn-2'), isEmpty);
    expect(live.state.messages.value, isEmpty);
  });

  test('a reply finished while the socket was away ends the wait once the channel opens', () async {
    final (:live, chat: _, :router) = await _losesItsChannel();
    router.latestSocket.send({'type': 'responding', 'turn_id': 't1'});
    await waitUntil(() => live.state.status.value.isBusy);
    router.socketGate = Completer<void>();
    await router.latestSocket.drop();
    await waitUntil(() => live.state.isReconnecting.value);
    router
      ..page = ['r1']
      ..pageFromAgent = true;

    await live.engine.retry();
    await waitUntil(() => live.state.messages.value.isNotEmpty);

    expect(live.state.isReconnecting.value, isTrue);
    expect(live.state.status.value, const ThinkingStatusIdle());
    router.socketGate!.complete();
  });

  test('closing as a lost channel opens again lets go of the session', () async {
    final (:live, :chat, router: _) = await _losesItsChannel();
    final session = live.state.session.value!;
    late final Future<void> closing;
    live.state.connection.addListener(() {
      if (live.state.connection.value is SessionConnectionConnecting) {
        closing = live.engine.close(null);
      }
    });

    await live.engine.retry();
    await closing;

    expect(chat.server.watching('conn-2'), isEmpty);
    expect(session.isConnected.value, isFalse);
  });

  test('opening from what listens as a lost channel opens again makes one attempt', () async {
    final (:live, chat: _, :router) = await _losesItsChannel();
    final queries = router.queried.length;
    late final Future<AgentSession> again;
    live.state.connection.addListener(() {
      if (live.state.connection.value is SessionConnectionConnecting) again = live.engine.open();
    });

    await live.engine.retry();
    await again;
    await pumpEventQueue();

    // The channel lost before reads it too, as the chat it follows is back.
    expect(router.queried, hasLength(queries + 2));
  });

  test('a question is no longer pending once the channel opened again shows it', () async {
    final (:router, :agents) = await startRouter();
    final chat = await keepConversation(router, agents, answersNext: [_refused]);
    router.page = ['m1'];
    final live = liveEngine(agents.chat);
    await live.engine.send(question);
    final pending = live.state.pendingMessage.value;
    chat.server.drop();
    await _waitUntilFailed(live);
    // Only as long as what was loaded before, so it isn't there being more messages that answers.
    router.page = ['q1'];

    await live.engine.retry();
    await waitUntil(() => live.state.messages.value.single.id == 'q1');

    expect(pending, isNotNull);
    expect(live.state.pendingMessage.value, isNull);
  });

  test('closing as a lost channel opens again does not wait for it', () async {
    final (:live, chat: _, :router) = await _losesItsChannel();
    final session = live.state.session.value!;
    router.queryGate = Completer<void>();
    final queries = router.queried.length;
    final retrying = live.engine.retry();
    await waitUntil(() => router.queried.length > queries);

    await live.engine.close(null).timeout(const Duration(seconds: 5));

    expect(session.isConnected.value, isFalse);
    router.queryGate!.complete();
    await retrying;
  });

  test('voice starts on the session also when its lost channel is refused again', () async {
    final (:router, :agents) = await startRouter();
    final chat = await keepConversation(router, agents, answersNext: [_refused, _refused]);
    final controller = AgentSessionController.create(createSession: agents.chat);
    addTearDown(() async {
      await controller.close();
      controller.dispose();
    });
    final session = await controller.open();
    chat.server.drop();
    await waitUntil(
      () => controller.connection.value is SessionConnectionFailed,
      timeout: const Duration(seconds: 15),
    );

    expect(await controller.openAndMarkUsed(), same(session));
  });

  test('a channel lost after the socket stopped for good leaves the connection Ready', () async {
    final (:router, :agents) = await startRouter();
    final chat = await keepConversation(router, agents, answersNext: [_refused]);
    final live = liveEngine(agents.chat);
    await live.engine.open();
    await stopSocket(router, live.state);

    chat.server.drop();
    await waitUntil(() => chat.server.auths.length == 2, timeout: const Duration(seconds: 15));
    await pumpEventQueue();

    expect(live.state.connection.value, const SessionConnectionReady());
  });
}

const _approvalShown = (
  type: 'ai_tool_call',
  id: 'c1',
  data: {'name': 'send_email', 'status': 'awaiting_approval'},
);

const _refused = ChatAnswer.refuse(code: 43, status: 401);

// An open conversation whose channel Stream refused for good, and refuses [refusals] times in all.
Future<({LiveEngine live, FakeChat chat, FakeTestRouter router})> _losesItsChannel({
  int refusals = 1,
}) async {
  final (:router, :agents) = await startRouter();
  final chat = await keepConversation(router, agents, answersNext: List.filled(refusals, _refused));
  final live = liveEngine(agents.chat);
  await live.engine.open();
  chat.server.drop();
  await _waitUntilFailed(live);
  return (live: live, chat: chat, router: router);
}

// An open conversation whose channel Stream refused, and doesn't answer about until the router's
// `queryGate` completes.
Future<({LiveEngine live, FakeChat chat, FakeTestRouter router})> _losesItsChannelForNow({
  void Function(FakeChat chat)? whileOpen,
}) async {
  final (:router, :agents) = await startRouter();
  final chat = await keepConversation(router, agents, answersNext: [_refused]);
  final live = liveEngine(agents.chat);
  await live.engine.open();
  if (whileOpen != null) {
    whileOpen(chat);
    await waitUntil(() => live.state.messages.value.isNotEmpty);
  }
  chat.server.drop();
  await _waitUntilFailed(live);
  router.queryGate = Completer<void>();
  return (live: live, chat: chat, router: router);
}

Future<void> _waitUntilFailed(LiveEngine live) => waitUntil(
  () => live.state.connection.value is SessionConnectionFailed,
  timeout: const Duration(seconds: 25),
);

// Has [chat] fail to be watched three times, when its channel says so, then follow the conversation
// again.
Future<void> _losesAndFindsItsChannel(
  FakeTestRouter router,
  FakeChat chat, {
  Future<void> Function()? meanwhile,
}) async {
  bool isQuery(ChatRequest request) => request.path.endsWith('/query');
  int asked() => chat.server.requests.where(isQuery).length;
  final before = asked();
  router.failQuery = true;
  chat.server.drop();
  await waitUntil(() => asked() >= before + 3, timeout: const Duration(seconds: 25));
  await meanwhile?.call();
  router.failQuery = false;
  final answered = router.queried.length;
  await waitUntil(() => router.queried.length > answered, timeout: const Duration(seconds: 25));
  await pumpEventQueue(times: 100);
  await Future<void>.delayed(const Duration(milliseconds: 100));
}
