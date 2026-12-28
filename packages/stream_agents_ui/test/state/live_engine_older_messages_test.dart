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
