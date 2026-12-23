import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/session_connection_state.dart';

import '../support/fake_chat.dart';
import '../support/fake_router.dart';
import '../support/fake_stream_chat.dart';
import '../support/live_engine.dart';
import '../support/turn_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test(
    'a channel Stream refuses for good shows its failure, with the session still open',
    () async {
      final (:live, chat: _) = await _losesItsChannel();

      expect(live.state.channelFailure.value, isNotNull);
      expect(live.state.error.value, same(live.state.channelFailure.value));
      expect(live.state.connection.value, const SessionConnectionReady());
    },
  );

  test('Retry opens the channel again', () async {
    final (:live, :chat) = await _losesItsChannel();

    await live.engine.retry();
    chat.receive('r1', 'It arrives.', userId: 'a1', fromAgent: true);
    await waitUntil(() => live.state.messages.value.isNotEmpty);

    expect(live.state.channelFailure.value, isNull);
  });

  test('Retry shows the failure again when the channel is refused again', () async {
    final (:live, chat: _) = await _losesItsChannel(refusals: 2);

    await live.engine.retry();

    expect(live.state.channelFailure.value, isNotNull);
    expect(live.state.isOpening.value, isFalse);
  });

  test('Retry twice at once opens the channel again once', () async {
    final (:live, :chat) = await _losesItsChannel();
    final sockets = chat.server.auths.length;

    await Future.wait([live.engine.retry(), live.engine.retryOpen()]);

    expect(chat.server.auths, hasLength(sockets + 1));
  });

  test('an approval given while the channel opens again fails, saying so', () async {
    final (:live, :router, chat: _) = await _opensItsChannelAgain();

    await live.engine.decideTool('c1', allowed: true);

    expect(live.state.isOpening.value, isTrue);
    expect(
      live.state.toolApprovalStates.value['c1'],
      isA<AIToolApprovalFailed>().having(
        (state) => '${state.error}',
        'error',
        contains('opening again'),
      ),
    );
    router.queryGate!.complete();
  });

  test('a question asked while the channel opens again is sent', () async {
    final (:live, :router, chat: _) = await _opensItsChannelAgain();

    await live.engine.send(question);

    expect(questionsOf(router), [question.text]);
    router.queryGate!.complete();
  });

  test('a channel opened again as the engine closes is let go, and shows nothing', () async {
    final (:live, :router, :chat) = await _opensItsChannelAgain();
    router.page = ['m1'];

    final closing = live.engine.close(null);
    router.queryGate!.complete();
    await closing;
    await waitUntil(() => chat.server.answered.any((r) => r.path.endsWith('/stop-watching')));

    expect(chat.server.watching('conn-2'), isEmpty);
    expect(live.state.messages.value, isEmpty);
  });

  test('closing as the channel shows as opening again lets go of the session', () async {
    final (:live, :chat) = await _losesItsChannel();
    final session = live.state.session.value!;
    Future<void>? closing;
    live.state.isOpening.addListener(() {
      if (live.state.isOpening.value) closing = live.engine.close(null);
    });

    await live.engine.retry();
    await closing;
    await waitUntil(() => chat.server.answered.any((r) => r.path.endsWith('/stop-watching')));

    expect(chat.server.watching('conn-2'), isEmpty);
    expect(session.isConnected.value, isFalse);
    expect(live.state.isOpening.value, isFalse);
  });

  test('Retry from what listens as the channel opens again opens it once', () async {
    final (:live, :chat) = await _losesItsChannel();
    final sockets = chat.server.auths.length;
    final states = <SessionConnectionState>[];
    live.state.connection.addListener(() => states.add(live.state.connection.value));
    Future<void>? again;
    live.state.isOpening.addListener(() {
      if (live.state.isOpening.value) again = live.engine.retryOpen();
    });

    await live.engine.retry();
    await again;

    expect(chat.server.auths, hasLength(sockets + 1));
    expect(states, isEmpty);
  });

  test('a question is no longer pending once the channel opened again shows it', () async {
    final (:live, :chat) = await _losesItsChannel();
    await live.engine.send(question);
    final pending = live.state.pendingMessage.value;
    // Only as long as what was loaded before, so it isn't there being more messages that answers.
    chat.server.answerQueries(
      (_) =>
          (201, chatPage([chatMessage('q1', text: question.text, author: 'ada')]), Duration.zero),
    );

    await live.engine.retry();
    await waitUntil(() => live.state.messages.value.isNotEmpty);

    expect(pending, isNotNull);
    expect(live.state.pendingMessage.value, isNull);
  });

  test('another session in place of a stopped one follows its own channel', () async {
    final (:router, :agents) = await startRouter();
    await keepConversation(router, agents, answersNext: [_refused]);
    final live = liveEngine(() => agents.sessions.attach('s1', start: false));
    final session = await live.engine.open();
    router.latestSocket.sendRaw('a' * (17 << 20));
    await waitUntil(() => session.failure.value != null);
    await agents.disconnect();
    await waitUntil(() => live.state.channelFailure.value != null);

    await live.engine.retry();

    expect(live.state.session.value, isNot(same(session)));
  });
}

const _refused = ChatAnswer.refuse(code: 43, status: 401);

// An open conversation whose channel Stream refused for good, and refuses [refusals] times in all.
Future<({LiveEngine live, FakeChat chat})> _losesItsChannel({int refusals = 1}) async {
  final (:router, :agents) = await startRouter();
  final chat = await keepConversation(router, agents, answersNext: List.filled(refusals, _refused));
  final live = liveEngine(agents.chat);
  await live.engine.open();
  chat.server.drop();
  await waitUntil(
    () => live.state.channelFailure.value != null,
    timeout: const Duration(seconds: 15),
  );
  return (live: live, chat: chat);
}

// A conversation whose lost channel is being opened again, held by the router's `queryGate`.
Future<({LiveEngine live, FakeTestRouter router, FakeChat chat})> _opensItsChannelAgain() async {
  final (:router, :agents) = await startRouter();
  final chat = await keepConversation(router, agents, answersNext: [_refused]);
  final live = liveEngine(agents.chat);
  await live.engine.open();
  chat.server.drop();
  await waitUntil(
    () => live.state.channelFailure.value != null,
    timeout: const Duration(seconds: 15),
  );
  router.queryGate = Completer<void>();
  final queries = router.queried.length;
  unawaited(live.engine.retry());
  await waitUntil(() => router.queried.length > queries);
  return (live: live, router: router, chat: chat);
}
