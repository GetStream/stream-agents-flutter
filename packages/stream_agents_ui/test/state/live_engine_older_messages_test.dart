import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

import '../support/fake_chat.dart';
import '../support/fake_router.dart';
import '../support/live_engine.dart';
import '../support/turn_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('older messages show as loading until their page is in', () async {
    final (:live, router: _, chat: _) = await _openWithOlderMessages();

    final loading = live.engine.loadOlderMessages();
    final meanwhile = live.state.isLoadingOlderMessages.value;
    await loading;

    expect(meanwhile, isTrue);
    expect(live.state.isLoadingOlderMessages.value, isFalse);
  });

  test('older messages that fail to load no longer show as loading', () async {
    final (:live, :router, chat: _) = await _openWithOlderMessages();
    router.failQuery = true;

    await live.engine.loadOlderMessages();

    expect(live.state.isLoadingOlderMessages.value, isFalse);
  });

  test('older messages asked for twice at once load one page', () async {
    final (:live, :router, chat: _) = await _openWithOlderMessages();
    final queries = router.queried.length;

    await Future.wait([live.engine.loadOlderMessages(), live.engine.loadOlderMessages()]);

    expect(router.queried, hasLength(queries + 1));
  });

  test('older messages can load again once Retry replaced a session still loading them', () async {
    final (:live, :router, chat: _) = await _openWithOlderMessages();
    final loaded = await _stopWhileOlderMessagesLoad(live, router);
    await live.engine.retry();
    final queries = router.queried.length;

    await live.engine.loadOlderMessages();

    expect(router.queried, hasLength(queries + 1));
    loaded.complete();
  });

  test('older messages that fail to load as Retry replaces the session show no failure', () async {
    final (:live, :router, chat: _) = await _openWithOlderMessages();
    final loaded = await _stopWhileOlderMessagesLoad(live, router);
    final opened = router.queryGate = Completer<void>();
    final queries = router.queried.length;
    final retrying = live.engine.retry();
    await waitUntil(() => router.queried.length > queries);

    router.failQuery = true;
    loaded.complete();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    router.failQuery = false;
    opened.complete();
    await retrying;

    expect(live.state.status.value, const ThinkingStatusIdle());
  });

  test('closing as older messages load no longer shows them as loading', () async {
    final (:live, router: _, chat: _) = await _openWithOlderMessages();
    unawaited(live.engine.loadOlderMessages());

    await live.engine.close(null);

    expect(live.state.isLoadingOlderMessages.value, isFalse);
  });

  test('a question answered after older messages failed to load shows no failure', () async {
    final (:live, :router, :chat) = await _openWithOlderMessages();
    router.failQuery = true;
    await live.engine.loadOlderMessages();

    await live.engine.send(question);
    chat
      ..receive('q1', question.text, userId: 'ada')
      ..receive('r1', 'It arrives tomorrow.', userId: 'a1', fromAgent: true);
    await waitUntil(() => live.state.messages.value.last.id == 'r1');

    expect(live.state.status.value, const ThinkingStatusIdle());
  });
}

// An open conversation with messages before the page it shows.
Future<({LiveEngine live, FakeTestRouter router, FakeChat chat})> _openWithOlderMessages() async {
  final (:router, :agents) = await startRouter();
  final chat = await keepConversation(router, agents);
  router.page = [for (var i = 0; i < 30; i++) 'm$i'];
  final live = liveEngine(agents.chat);
  await live.engine.open();
  return (live: live, router: router, chat: chat);
}

// Stops the session of [live] as it loads older messages, which are answered once the returned
// completer completes.
Future<Completer<void>> _stopWhileOlderMessagesLoad(LiveEngine live, FakeTestRouter router) async {
  final loaded = router.queryGate = Completer<void>();
  final queries = router.queried.length;
  unawaited(live.engine.loadOlderMessages());
  await waitUntil(() => router.queried.length > queries);
  router.queryGate = null;
  await stopSocket(router, live.state);
  return loaded;
}
