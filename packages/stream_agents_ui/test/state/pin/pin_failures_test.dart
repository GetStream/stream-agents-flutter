// Temporary: pins AgentSessionController's behaviour for its refactor, and is deleted at its end.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../../support/fake_chat.dart';
import '../../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a question that fails to send shows an error Retry can help with', () async {
    final (:router, :agents) = await _startRouter();
    await _refusingQuestions(router, agents);
    final controller = await _openController(agents);

    await controller.createResponse('Where is my order?');

    expect(
      controller.status.value,
      isA<ThinkingStatusError>()
          .having((s) => s.cause, 'cause', isA<RouterException>())
          .having((s) => s.canRetry, 'canRetry', isTrue),
    );
  });

  test('a question that fails to send stays pending', () async {
    final (:router, :agents) = await _startRouter();
    await _refusingQuestions(router, agents);
    final controller = await _openController(agents);

    await controller.createResponse('Where is my order?');

    expect(controller.pendingMessage.value?.text, 'Where is my order?');
  });

  test('Retry sends a question that failed to send once', () async {
    final (:router, :agents) = await _startRouter();
    await _refusingQuestions(router, agents);
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    router.failResponses = null;
    await controller.retry();

    expect([for (final asked in router.asked) asked['text']], ['Where is my order?']);
  });

  test('Retry of a question that failed to send shows Thinking', () async {
    final (:router, :agents) = await _startRouter();
    await _refusingQuestions(router, agents);
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    router.failResponses = null;
    await controller.retry();

    expect(controller.status.value, const ThinkingStatusThinking());
  });

  test('Dismiss takes back a question that failed to send', () async {
    final (:router, :agents) = await _startRouter();
    await _refusingQuestions(router, agents);
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    controller.clearError();

    expect(
      (controller.pendingMessage.value, controller.status.value),
      (null, const ThinkingStatusIdle()),
    );
  });

  test('Dismiss of a question that failed to send leaves the composer empty', () async {
    final (:router, :agents) = await _startRouter();
    await _refusingQuestions(router, agents);
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    controller.clearError();

    expect(controller.composer.text, isEmpty);
  });

  test(
    'photos that cannot be read fail the question with an error Retry cannot help with',
    () async {
      final (:router, :agents) = await _startRouter();
      final controller = await _openController(agents);

      await controller.createResponse('Please read this', attachments: [_unreadable]);

      expect(
        controller.status.value,
        isA<ThinkingStatusError>()
            .having((s) => s.cause, 'cause', isA<UnreadablePhotosException>())
            .having((s) => s.canRetry, 'canRetry', isFalse),
      );
    },
  );

  test('photos that cannot be read are not sent', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    await controller.createResponse('Please read this', attachments: [_unreadable]);

    expect(router.asked, isEmpty);
  });

  test(
    'Dismiss puts a question with unreadable photos back into the composer without them',
    () async {
      final (:router, :agents) = await _startRouter();
      final controller = await _openController(agents);
      await controller.createResponse('Please read this', attachments: [_unreadable]);

      controller.clearError();

      expect(controller.composer.text, 'Please read this');
      expect(controller.composer.attachments, isEmpty);
    },
  );

  test('Retry dismisses a question with unreadable photos', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    await controller.createResponse('Please read this', attachments: [_unreadable]);

    await controller.retry();

    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('Retry of a question with unreadable photos sends nothing', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    await controller.createResponse('Please read this', attachments: [_unreadable]);

    await controller.retry();

    expect(router.asked, isEmpty);
  });

  test('the agent failing to answer shows an error Retry cannot help with', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    router.latestSocket.sendRaw(_llmError);
    await waitUntil(() => controller.status.value is ThinkingStatusError);

    expect(
      controller.status.value,
      isA<ThinkingStatusError>()
          .having((s) => s.message, 'message', 'too many requests')
          .having(
            (s) => s.cause,
            'cause',
            isA<ReportedException>().having((e) => e.context, 'context', 'llm'),
          )
          .having((s) => s.canRetry, 'canRetry', isFalse),
    );
  });

  test('the agent failing to answer stops the wait for its reply', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    router.latestSocket.sendRaw(_llmError);
    await _heard(controller, AgentEventKind.error);

    expect(controller.status.value, isNot(const ThinkingStatusThinking()));
  });

  test('Retry dismisses the agent failing to answer', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    router.latestSocket.sendRaw(_llmError);
    await waitUntil(() => controller.status.value is ThinkingStatusError);

    await controller.retry();

    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('Retry of the agent failing to answer asks nothing', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    router.latestSocket.sendRaw(_llmError);
    await waitUntil(() => controller.status.value is ThinkingStatusError);

    await controller.retry();

    expect(router.asked, isEmpty);
  });

  test('the agent answering again clears its failure to answer', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    router.latestSocket.sendRaw(_llmError);
    await waitUntil(() => controller.status.value is ThinkingStatusError);

    router.latestSocket.send({'type': 'responding', 'turn_id': 't2'});
    await _heard(controller, AgentEventKind.responding);

    expect(controller.status.value, isNot(isA<ThinkingStatusError>()));
  });

  test('a speech-to-text error is not the agent failing to answer', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    router.latestSocket.sendRaw('{"type":"error","context":"stt","error":"provider 500"}');
    await _heard(controller, AgentEventKind.error);

    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('older messages that fail to load show an error Retry can help with', () async {
    final (:router, :agents) = await _startRouter();
    final (:controller, chat: _) = await _keptConversation(router, agents);
    router.failQuery = true;

    await controller.loadOlderMessages();

    expect(
      controller.status.value,
      isA<ThinkingStatusError>().having((s) => s.canRetry, 'canRetry', isTrue),
    );
  });

  test('Retry loads older messages again', () async {
    final (:router, :agents) = await _startRouter();
    final (:controller, chat: _) = await _keptConversation(router, agents);
    router.failQuery = true;
    await controller.loadOlderMessages();
    router.failQuery = false;
    final queries = router.queried.length;

    await controller.retry();

    expect(
      (router.queried.length, controller.status.value),
      (queries + 1, const ThinkingStatusIdle()),
    );
  });

  test('loading older messages shows it is loading until the page is in', () async {
    final (:router, :agents) = await _startRouter();
    final (:controller, chat: _) = await _keptConversation(router, agents);

    final loading = controller.loadOlderMessages();
    final whileLoading = controller.isLoadingOlderMessages.value;
    await loading;

    expect(whileLoading, isTrue);
    expect(controller.isLoadingOlderMessages.value, isFalse);
  });

  test('a question asked after older messages failed to load is not shown as failed', () async {
    final (:router, :agents) = await _startRouter();
    final (:controller, :chat) = await _keptConversation(router, agents);
    router.failQuery = true;
    await controller.loadOlderMessages();

    await controller.createResponse('Where is my order?');
    chat
      ..receive('q1', 'Where is my order?', userId: 'ada')
      ..receive('r1', 'It arrives tomorrow.', userId: 'a1', fromAgent: true);
    await waitUntil(() => controller.messages.value.lastOrNull?.text == 'It arrives tomorrow.');

    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('Dismiss of the first question that failed to send leaves nothing on screen', () async {
    final (:router, :agents) = await _startRouter();
    await _refusingQuestions(router, agents);
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    controller.clearError();

    expect(controller.hasMessages.value, isFalse);
  });

  test('Dismiss clears older messages that failed to load', () async {
    final (:router, :agents) = await _startRouter();
    final (:controller, chat: _) = await _keptConversation(router, agents);
    router.failQuery = true;
    await controller.loadOlderMessages();

    controller.clearError();

    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('loading older messages while a page loads asks for it once', () async {
    final (:router, :agents) = await _startRouter();
    final (:controller, chat: _) = await _keptConversation(router, agents);
    final queries = router.queried.length;

    await Future.wait([controller.loadOlderMessages(), controller.loadOlderMessages()]);

    expect(router.queried, hasLength(queries + 1));
  });
}

const _llmError =
    '{"type":"error","context":"llm","code":"rate_limit_exceeded","error":"too many requests"}';

final _unreadable = ComposerAttachment.fromBytes(
  bytes: Uint8List.fromList([1, 2, 3]),
  name: 'notes.pdf',
  path: 'notes.pdf',
);

Future<({FakeTestRouter router, StreamAgents agents})> _startRouter() async {
  final router = await FakeTestRouter.start();
  addTearDown(router.close);
  final agents = StreamAgents(url: router.url, customerId: 'acme', apiKey: 'key')
    ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
  addTearDown(agents.close);
  return (router: router, agents: agents);
}

Future<AgentSessionController> _openController(
  StreamAgents agents, {
  AgentRequestOptions Function(AIRequestContext request)? requestBuilder,
}) async {
  final controller = AgentSessionController.create(
    createSession: agents.chat,
    requestBuilder: requestBuilder,
  );
  addTearDown(() async {
    await controller.close();
    controller.dispose();
  });
  await controller.open();
  return controller;
}

Future<({AgentSessionController controller, FakeChat chat})> _keptConversation(
  FakeTestRouter router,
  StreamAgents agents,
) async {
  router
    ..conversationId = 'messaging:agent-s1'
    ..page = [for (var i = 0; i < 30; i++) 'm$i'];
  final chat = await FakeChat.use(agents, router, cid: 'messaging:agent-s1');
  addTearDown(chat.dispose);
  final controller = await _openController(agents);
  await waitUntil(() => controller.hasOlderMessages.value);
  return (controller: controller, chat: chat);
}

// A kept conversation, whose channel shows the conversation, with the router refusing questions.
Future<void> _refusingQuestions(FakeTestRouter router, StreamAgents agents) async {
  router
    ..conversationId = 'messaging:agent-s1'
    ..failResponses = 500;
  final chat = await FakeChat.use(agents, router, cid: 'messaging:agent-s1');
  addTearDown(chat.dispose);
}

// Completes once the session has heard a frame of [kind] and the controller has had its turn.
Future<void> _heard(AgentSessionController controller, AgentEventKind kind) async {
  final heard = Completer<void>();
  final subscription = controller.session!.on(kind, (_) {
    if (!heard.isCompleted) heard.complete();
  });
  await heard.future;
  await subscription.cancel();
  await pumpEventQueue();
}
