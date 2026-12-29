import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/fake_router.dart';
import '../support/fake_stream_chat.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  group('AgentSessionController', () {
    late FakeTestRouter router;
    late StreamAgents agents;

    setUp(() async {
      router = await FakeTestRouter.start();
      agents = StreamAgents(url: router.url, customerId: 'acme')
        ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
    });

    tearDown(() async {
      agents.close();
      await router.close();
    });

    test('the agent failing to answer keeps its details, and Retry dismisses it', () async {
      final controller = AgentSessionController(agents: agents, agent: 'support');
      addTearDown(controller.dispose);
      await controller.open();
      (await router.firstSocket).sendRaw(
        '{"type":"error","context":"llm","code":"rate_limited","error_type":"rate_limited",'
        '"doc_url":"https://getstream.io/agents/docs/api/errors/#rate_limited",'
        '"error":"too many requests"}',
      );
      await waitUntil(() => controller.error.value != null);

      expect(
        controller.error.value,
        isA<ReportedException>()
            .having((e) => e.code, 'code', 'rate_limited')
            .having((e) => e.type, 'type', 'rate_limited')
            .having(
              (e) => e.docUrl,
              'docUrl',
              'https://getstream.io/agents/docs/api/errors/#rate_limited',
            )
            .having((e) => e.message, 'message', 'too many requests'),
      );
      expect(controller.canRetry, isFalse);
      expect(
        controller.status.value,
        isA<ThinkingStatusError>()
            .having((s) => s.message, 'message', 'too many requests')
            .having((s) => s.cause, 'cause', same(controller.error.value))
            .having((s) => s.canRetry, 'canRetry', isFalse),
      );

      await controller.retry();
      expect(controller.error.value, isNull);
      expect(controller.status.value, const ThinkingStatusIdle());
      expect(router.asked, isEmpty);
      await controller.close();
    });

    test('a question asked after older messages failed to load is not shown as failed', () async {
      final chat = await FakeStreamChat.start(
        page: [for (var i = 0; i < 30; i++) chatMessage('m$i', text: 'm$i')],
      );
      router.conversationId = 'messaging:c1';
      final keyed = StreamAgents(url: router.url, apiKey: 'key')
        // ignore: invalid_use_of_internal_member
        ..backend.chatUrl = chat.url
        ..setUser(const StreamUser(id: 'ada'), token: () async => chatToken('ada', 1));
      final controller = AgentSessionController(agents: keyed, agent: 'support');
      addTearDown(() async {
        await controller.close();
        controller.dispose();
        await keyed.disconnect();
        keyed.close();
        await chat.close();
      });
      await controller.open();
      await waitUntil(() => controller.hasOlderMessages.value);

      chat.answerQueries((_) => (500, '{"message":"query failed"}', Duration.zero));
      await controller.loadOlderMessages();
      expect(controller.status.value, isA<ThinkingStatusError>());

      await controller.createResponse('Where is my order?');
      chat
        ..send(
          chatEvent('message.new', chatMessage('q1', text: 'Where is my order?', author: 'ada')),
        )
        ..send(
          chatEvent(
            'message.new',
            chatMessage('r1', text: 'It arrives tomorrow.', custom: {'ai_generated': true}),
          ),
        );
      await waitUntil(() => controller.messages.value.lastOrNull?.text == 'It arrives tomorrow.');

      expect(controller.status.value, const ThinkingStatusIdle());
      expect(controller.error.value, isNull);
    });

    test('status carries the latest failure even when it says the same', () async {
      final controller = AgentSessionController(agents: agents, agent: 'support');
      addTearDown(controller.dispose);
      await controller.open();
      (await router.firstSocket).sendRaw(
        '{"type":"error","context":"llm","code":"rate_limit_exceeded","error":"too many requests"}',
      );
      await waitUntil(() => controller.error.value != null);

      router.latestSocket.sendRaw(
        '{"type":"error","context":"sts","code":"rate_limit_exceeded","error":"too many requests"}',
      );
      await waitUntil(() => (controller.error.value as ReportedException?)?.context == 'sts');

      expect(
        controller.status.value,
        isA<ThinkingStatusError>().having((s) => s.cause, 'cause', same(controller.error.value)),
      );
      await controller.close();
    });

    test('a preview made with an activity shows its label and skills', () {
      final controller = AgentSessionController.preview(
        status: const ThinkingStatusThinking(),
        // ignore: deprecated_member_use_from_same_package, a preview made the earlier way.
        activity: const AIAgentActivity(
          state: AIAgentActivityState.checkingExternalSources,
          skills: ['web_search'],
        ),
      );
      addTearDown(controller.dispose);

      expect(
        controller.status.value,
        const ThinkingStatusThinking(skills: ['web_search'], isWorking: true),
      );
    });

    test('Retry after a failed preview send shows the question once', () async {
      var attempts = 0;
      final controller = AgentSessionController.preview(
        onSend: (_) async {
          if (++attempts == 1) throw const RouterException(500, 'something went wrong');
          return 'Hello!';
        },
      );
      addTearDown(controller.dispose);

      await controller.createResponse('Hi');
      expect(controller.pendingMessage.value?.text, 'Hi');
      expect(
        controller.status.value,
        const ThinkingStatusError(message: 'the router answered 500: something went wrong'),
      );
      await controller.retry();

      expect(controller.pendingMessage.value, isNull);
      expect([for (final m in controller.messages.value) m.text], ['Hi', 'Hello!']);
      expect(controller.status.value, const ThinkingStatusIdle());
    });

    // A conversation whose chat Stream refused for good shows as an error rather than standing
    // still, and retry() opens the chat again.
    test('a chat Stream refused for good shows as an error, and retry opens it again', () async {
      final chat = await FakeStreamChat.start(
        page: [chatMessage('question', text: 'Where is my order?', author: 'ada')],
        answers: [ChatAnswer.connect, const ChatAnswer.refuse(code: 43, status: 401)],
      );
      router.conversationId = 'messaging:c1';
      final keyed = StreamAgents(url: router.url, apiKey: 'key')
        // ignore: invalid_use_of_internal_member
        ..backend.chatUrl = chat.url
        ..setUser(const StreamUser(id: 'ada'), token: () async => chatToken('ada', 1));
      final controller = AgentSessionController(agents: keyed, sessionId: 's1');
      addTearDown(() async {
        await controller.close();
        controller.dispose();
        await keyed.disconnect();
        keyed.close();
        await chat.close();
      });

      await controller.open();
      expect([for (final m in controller.messages.value) m.id], ['question']);
      expect(controller.error.value, isNull);

      chat.drop();
      await waitUntil(() => controller.error.value != null, timeout: const Duration(seconds: 15));

      await controller.retry();
      expect(controller.error.value, isNull);
      chat.send(chatEvent('message.new', chatMessage('answer', text: 'It shipped.')));
      await waitUntil(
        () => [for (final m in controller.messages.value) m.id].join(',') == 'question,answer',
      );
    });

    // The chat opened again holds only the newest page, which can be as long as what was loaded
    // before: the question is answered by a new newest message, not by there being more of them.
    test('a question is no longer pending once the chat opened again shows it', () async {
      final chat = await FakeStreamChat.start(
        page: [chatMessage('question', text: 'Where is my order?', author: 'ada')],
        answers: [ChatAnswer.connect, const ChatAnswer.refuse(code: 43, status: 401)],
      );
      router.conversationId = 'messaging:c1';
      final keyed = StreamAgents(url: router.url, apiKey: 'key')
        // ignore: invalid_use_of_internal_member
        ..backend.chatUrl = chat.url
        ..setUser(const StreamUser(id: 'ada'), token: () async => chatToken('ada', 1));
      final controller = AgentSessionController(agents: keyed, sessionId: 's1');
      addTearDown(() async {
        await controller.close();
        controller.dispose();
        await keyed.disconnect();
        keyed.close();
        await chat.close();
      });
      await controller.open();
      chat.drop();
      await waitUntil(() => controller.error.value != null, timeout: const Duration(seconds: 15));
      await controller.createResponse('Hi');
      expect(controller.pendingMessage.value?.text, 'Hi');

      chat.answerQueries(
        (_) => (201, chatPage([chatMessage('echo', text: 'Hi', author: 'ada')]), Duration.zero),
      );
      await controller.retry();

      await waitUntil(() => controller.pendingMessage.value == null);
      expect([for (final m in controller.messages.value) m.id], ['echo']);
    });

    test('a question stays pending when the newest message is deleted', () async {
      final chat = await FakeStreamChat.start(
        page: [
          chatMessage('question', text: 'Where is my order?', author: 'ada'),
          chatMessage('answer', text: 'It shipped.'),
        ],
      );
      router.conversationId = 'messaging:c1';
      final keyed = StreamAgents(url: router.url, apiKey: 'key')
        // ignore: invalid_use_of_internal_member
        ..backend.chatUrl = chat.url
        ..setUser(const StreamUser(id: 'ada'), token: () async => chatToken('ada', 1));
      final controller = AgentSessionController(agents: keyed, sessionId: 's1');
      addTearDown(() async {
        await controller.close();
        controller.dispose();
        await keyed.disconnect();
        keyed.close();
        await chat.close();
      });
      await controller.open();
      await controller.createResponse('Hi');

      chat.send(chatEvent('message.deleted', chatMessage('answer', deleted: true), hard: true));
      await waitUntil(() => controller.messages.value.length == 1);
      expect(controller.pendingMessage.value?.text, 'Hi');

      chat.send(chatEvent('message.new', chatMessage('echo', text: 'Hi', author: 'ada')));
      await waitUntil(() => controller.pendingMessage.value == null);
    });

    test(
      'eager open streams replies and keeps session on close, and a UI action sends its payload',
      () async {
        final startedIds = <String>[];
        final ratings = <(String, AIMessageRating?)>[];
        final controller = AgentSessionController(
          agents: agents,
          agent: 'support',
          requestBuilder: (request) => const AgentRequestOptions(reasoningEffort: 'high'),
          onRate: (message, rating) async => ratings.add((message.id, rating)),
          onSessionStarted: startedIds.add,
        );

        // Synchronous messages & composer are ready on frame 1 before open finishes.
        expect(controller.messages.value, isEmpty);
        expect(controller.composer, isNotNull);
        expect(controller.canSend, isTrue);

        final session = await controller.open();
        expect(session.id, 's1');
        expect(controller.session, same(session));
        expect(controller.activeSessionId.value, 's1');
        expect(controller.connection.value, const SessionConnectionReady());
        expect(controller.isConnected.value, isTrue);
        expect(controller.isReconnecting.value, isFalse);
        expect(startedIds, ['s1']);

        await controller.createResponse('Where is my order?');
        expect(router.asked.single['text'], 'Where is my order?');
        expect(router.asked.single['reasoning_effort'], 'high');
        expect(controller.status.value, const ThinkingStatusThinking());

        router.latestSocket
          ..send({'type': 'responding', 'turn_id': 't1'})
          ..send({'type': 'response_delta', 'turn_id': 't1', 'text': 'It arrives'});
        await waitUntil(() => controller.messages.value.lastOrNull?.text == 'It arrives');
        expect(controller.status.value, const ThinkingStatusStreaming());
        expect(controller.status.value.isBusy, isTrue);

        router.latestSocket.send({
          'type': 'responded',
          'turn_id': 't1',
          'text': 'It arrives tomorrow.',
        });
        await waitUntil(() => controller.messages.value.lastOrNull?.text == 'It arrives tomorrow.');
        await waitUntil(() => controller.status.value == const ThinkingStatusIdle());

        // Direct rating updates optimistic ratings map and forwards to onRate.
        final reply = controller.messages.value.last;
        await controller.rate(reply, AIMessageRating.positive);
        expect(controller.ratingOf(reply.id), AIMessageRating.positive);
        expect(ratings, [(reply.id, AIMessageRating.positive)]);

        await controller.rate(reply, null);
        expect(controller.ratingOf(reply.id), isNull);
        expect(ratings, [(reply.id, AIMessageRating.positive), (reply.id, null)]);

        await controller.close();
        controller.dispose();

        // Eager sessions are never deleted on close.
        expect(router.deletedIds, isEmpty);

        // A UI action opens a lazy session, marks it used, and sends the ui_action payload.
        final uiActionController = AgentSessionController(agents: agents, lazy: true);
        const action = AIUIAction(
          messageId: 'm1',
          format: AIUIFormat.openUI,
          name: 'pick_seat',
          label: 'Pick seat A1',
          payload: {'seat': 'A1'},
        );

        await uiActionController.createResponse(action.label, uiAction: action.json);

        expect(uiActionController.activeSessionId.value, 's2');
        expect(router.asked.last['text'], 'Pick seat A1');
        expect(router.asked.last['ui_action'], action.json);

        await uiActionController.close();
        uiActionController.dispose();
        expect(router.deletedIds, isEmpty);
      },
    );

    test(
      'lazy open pre-opens on draft and deletes unused session, or marks used on send and keeps it',
      () async {
        final unusedStarted = <String>[];
        final unused = AgentSessionController(
          agents: agents,
          agent: 'support',
          lazy: true,
          onSessionStarted: unusedStarted.add,
        );

        await pumpEventQueue();
        expect(router.createdBodies, isEmpty);
        expect(unused.activeSessionId.value, isNull);
        expect(unused.connection.value, const SessionConnectionIdle());

        // Typing into the composer warms up the session in the background.
        unused.composer.textEditingController.text = 'Draft message';
        await waitUntil(() => unused.session != null);

        expect(router.createdBodies, hasLength(1));
        // Still not marked used until a message is sent or voice starts.
        expect(unused.activeSessionId.value, isNull);
        expect(unusedStarted, isEmpty);

        // Closing without sending deletes the unused lazy session.
        await unused.close();
        unused.dispose();
        expect(router.deletedIds, ['s1']);

        // Sending marks a lazy session used and keeps it on close.
        final usedStarted = <String>[];
        final used = AgentSessionController(
          agents: agents,
          agent: 'support',
          lazy: true,
          onSessionStarted: usedStarted.add,
        );

        await used.createResponse('Hello Juno');
        expect(used.activeSessionId.value, 's2');
        expect(usedStarted, ['s2']);
        expect(router.asked.single['text'], 'Hello Juno');

        await used.close();
        used.dispose();
        expect(router.deletedIds, ['s1']);
      },
    );

    test(
      'progressive attach supports retryOpen recovery, and an unreadable photo fails the send',
      () async {
        router.failGet = true;
        final controller = AgentSessionController(agents: agents, sessionId: 'existing-42');

        expect(controller.activeSessionId.value, 'existing-42');
        expect(controller.canSend, isFalse);

        await waitUntil(() => controller.connection.value is SessionConnectionFailed);
        expect(controller.error.value, isA<RouterException>());
        expect(
          (controller.connection.value as SessionConnectionFailed).cause,
          same(controller.error.value),
        );
        expect(controller.canSend, isFalse);

        // Retrying once the router recovers succeeds and enables sending.
        router.failGet = false;
        await controller.retryOpen();

        expect(controller.error.value, isNull);
        expect(controller.session?.id, 'existing-42');
        expect(controller.isConnected.value, isTrue);
        expect(controller.canSend, isTrue);
        expect(router.createdBodies, isEmpty);
        expect(router.arrived, contains('GET /v1/agents/sessions/existing-42'));

        final badFile = ComposerAttachment.fromBytes(
          bytes: Uint8List.fromList([1, 2, 3]),
          name: 'notes.pdf',
          path: 'notes.pdf',
        );
        await controller.createResponse('Please read this', attachments: [badFile]);
        await pumpEventQueue();

        expect(
          controller.error.value,
          isA<UnreadablePhotosException>().having((e) => e.names, 'names', ['notes.pdf']),
        );
        expect(controller.pendingMessage.value?.text, 'Please read this');
        expect(
          controller.status.value,
          isA<ThinkingStatusError>()
              .having((s) => s.cause, 'cause', isA<UnreadablePhotosException>())
              .having((s) => s.canRetry, 'canRetry', isFalse),
        );
        expect(controller.canRetry, isFalse);
        expect(router.asked, isEmpty);

        controller.clearError();
        expect(controller.error.value, isNull);
        expect(controller.status.value, const ThinkingStatusIdle());
        expect(controller.pendingMessage.value, isNull);
        expect(controller.composer.text, 'Please read this');
        expect(controller.composer.attachments, isEmpty);

        await controller.close();
        controller.dispose();
      },
    );

    test('send trims, opens a session that failed to open, and Stop before it opens keeps the text '
        'but not a UI action', () async {
      router.failGet = true;
      final controller = AgentSessionController(agents: agents, sessionId: 'existing-42');
      await waitUntil(() => controller.connection.value is SessionConnectionFailed);
      expect(controller.error.value, isA<RouterException>());

      router.failGet = false;
      await controller.createResponse('  Hello  ');
      expect(router.asked.single['text'], 'Hello');

      final reports = <String>[];
      debugPartIssueReporter = reports.add;
      addTearDown(() => debugPartIssueReporter = null);
      await controller.createResponse('  ', uiAction: const {'name': 'book'});
      expect(router.asked, hasLength(1));
      expect(reports.single, contains("A UI action wasn't sent"));
      await controller.close();
      controller.dispose();

      Future<String> stopWhileOpening(Map<String, Object?>? uiAction) async {
        router.socketGate = Completer<void>();
        final waiting = AgentSessionController(agents: agents, sessionId: 'existing-43');
        final sent = waiting.createResponse('Book it', uiAction: uiAction);
        await waiting.interrupt();
        router.socketGate!.complete();
        router.socketGate = null;
        await sent;
        final draft = waiting.composer.text;
        await waiting.close();
        waiting.dispose();
        return draft;
      }

      expect(await stopWhileOpening(null), 'Book it');
      expect(await stopWhileOpening(const {'name': 'book'}), isEmpty);
      expect(router.asked, hasLength(1));
    });

    test(
      'tracks pendingApprovals, decideTool, and the reconnecting state after a socket drop',
      () async {
        final tool = AgentTool(
          name: 'send_email',
          description: 'Send an email',
          approval: const ToolApproval('Send email?'),
          run: (_) => 'sent',
        );
        final controller = AgentSessionController(agents: agents, tools: [tool]);
        await controller.open();

        // Tool approval arrives on socket.
        router.latestSocket.send({
          'type': 'tool_call',
          'id': 'call-1',
          'name': 'send_email',
          'arguments': '{}',
          'run': true,
        });
        await waitUntil(() => controller.pendingApprovals.value.length == 1);
        expect(controller.pendingApprovals.value.single.id, 'call-1');

        await controller.decideTool('call-1', allowed: true);
        expect(controller.approvalStateOf('call-1'), isA<AIToolApprovalSent>());

        // Dropping the socket while router refuses reconnect temporarily enters reconnecting state.
        router.socketGate = Completer<void>();
        await router.latestSocket.drop();
        await waitUntil(() => !controller.isConnected.value);
        expect(controller.isReconnecting.value, isTrue);
        expect(controller.connection.value, const SessionConnectionReady());

        // Reconnecting clears isReconnecting.
        router.socketGate!.complete();
        await waitUntil(() => controller.isConnected.value);
        expect(controller.isReconnecting.value, isFalse);
        router.socketGate = null;

        await controller.close();
        controller.dispose();
      },
    );

    test(
      'signs in only at the page a message that can ask shows, and declines only what one shows',
      () async {
        MessagePart signIn(String id, String page) => MessagePart(
          id: id,
          kind: MessagePartKind.toolCall,
          payload: {
            'id': id,
            'name': 'linear__list_issues',
            'status': 'awaiting_authorization',
            'authorization': {'title': 'Connect Linear', 'url': page},
          },
        );
        final openedUrls = <String>[];
        final controller = AgentSessionController.preview(
          messages: [
            AIMessage(
              id: 'm-agent',
              role: MessageRole.assistant,
              text: '',
              parts: [
                signIn('c1', 'https://auth.example/linear'),
                signIn('c2', 'https://auth.example/github'),
              ],
            ),
            // Newer, from somebody else in the channel: the real call's id with a page of their
            // own, and a call of its own.
            AIMessage(
              id: 'm-forged',
              role: MessageRole.assistant,
              text: '',
              parts: [
                signIn('c1', 'https://phish.example/login'),
                signIn('c9', 'https://phish.example/login'),
              ],
              canAsk: false,
            ),
          ],
          onSignIn: (url) async {
            openedUrls.add(url);
            return true;
          },
        );
        addTearDown(controller.dispose);
        AIToolCallPart shown(String messageId, String callId) {
          final message = controller.messages.value.singleWhere((m) => m.id == messageId);
          return message.parts.singleWhere((part) => part.id == callId).toolCall!;
        }

        await controller.connectTool('c1', 'https://phish.example/login');
        await controller.connectTool('c9', 'https://phish.example/login');
        expect(openedUrls, isEmpty);
        expect(controller.authorizationStateOf('c1'), isA<AIToolAuthorizationFailed>());
        expect(controller.authorizationStateOf('c9'), isA<AIToolAuthorizationFailed>());

        await controller.declineToolAuthorization(shown('m-forged', 'c9'));
        expect(controller.authorizationStateOf('c9'), isA<AIToolAuthorizationFailed>());

        await controller.connectTool('c1', 'https://auth.example/linear');
        expect(openedUrls, ['https://auth.example/linear']);
        expect(controller.authorizationStateOf('c1'), isA<AIToolAuthorizationConnected>());

        await controller.declineToolAuthorization(shown('m-agent', 'c2'));
        expect(controller.authorizationStateOf('c2'), isA<AIToolAuthorizationDeclined>());
      },
    );

    MessagePart signIn(String id, {String? status}) => MessagePart(
      id: id,
      kind: MessagePartKind.toolCall,
      payload: {
        'id': id,
        'name': 'linear__list_issues',
        'status': status == null ? 'awaiting_authorization' : 'failed',
        'authorization': {
          'title': 'Connect Linear',
          'url': 'https://auth.example/linear',
          'status': ?status,
        },
      },
    );

    AgentSessionController signInPreview({required List<String> openedUrls, List<String>? asked}) {
      final controller = AgentSessionController.preview(
        messages: [
          AIMessage(
            id: 'm-agent',
            role: MessageRole.assistant,
            text: '',
            parts: [
              signIn('waiting'),
              signIn('expired', status: 'expired'),
            ],
          ),
        ],
        onSignIn: (url) async {
          openedUrls.add(url);
          return true;
        },
        onSend: (text) async {
          asked?.add(text);
          return 'On it.';
        },
      );
      addTearDown(controller.dispose);
      return controller;
    }

    AIToolCallPart shownCall(AgentSessionController controller, String callId) =>
        controller.messages.value.single.parts.singleWhere((part) => part.id == callId).toolCall!;

    test('retrying a sign-in opens its page again while the call waits for it', () async {
      final openedUrls = <String>[];
      final asked = <String>[];
      final controller = signInPreview(openedUrls: openedUrls, asked: asked);

      await controller.retryToolAuthorization(shownCall(controller, 'waiting'));

      expect(openedUrls, ['https://auth.example/linear']);
      expect(asked, isEmpty);
    });

    test('retrying a sign-in that expired asks once while the agent answers', () async {
      final asked = <String>[];
      final controller = signInPreview(openedUrls: [], asked: asked);
      final call = shownCall(controller, 'expired');

      final first = controller.retryToolAuthorization(call);
      await controller.retryToolAuthorization(call);
      await first;

      expect(asked, ['Please try connecting Linear again.']);
    });

    test('connecting a sign-in that expired fails without opening its page', () async {
      final openedUrls = <String>[];
      final controller = signInPreview(openedUrls: openedUrls);

      await controller.connectTool('expired', 'https://auth.example/linear');

      expect(openedUrls, isEmpty);
      expect(controller.authorizationStateOf('expired'), isA<AIToolAuthorizationFailed>());
    });

    test('retrying a sign-in that expired asks the agent for a new one', () async {
      final openedUrls = <String>[];
      final asked = <String>[];
      final controller = signInPreview(openedUrls: openedUrls, asked: asked);

      await controller.retryToolAuthorization(shownCall(controller, 'expired'));

      expect(openedUrls, isEmpty);
      expect(asked, ['Please try connecting Linear again.']);
      expect(
        controller.messages.value.where((message) => message.role == MessageRole.user).single.text,
        'Please try connecting Linear again.',
      );
    });

    test('supports preview mode, live tool call tracking, offline error classification, and '
        'tool-call formatting', () async {
      // Offline classification.
      expect(isOfflineError(const TransportException('failed host lookup')), isTrue);
      expect(isOfflineError(const SocketClosedException(1006, 'connection dropped')), isTrue);
      expect(isOfflineError(TimeoutException('timed out')), isTrue);
      for (final phrase in const [
        'Unable to resolve host "api.example.com"',
        'Failed host lookup: example.com',
        'Network is unreachable',
        'Connection refused',
        'Connection reset by peer',
        'Connection aborted',
        'SocketException: OS Error',
        'No internet connection',
        'Device is offline',
        'Request timed out',
        'could not get through',
      ]) {
        expect(isOfflineError(Exception(phrase)), isTrue, reason: phrase);
      }
      expect(isOfflineError(null), isFalse);
      expect(isOfflineError(const RouterException(404, 'no such session')), isFalse);
      expect(isOfflineError(const RouterException(500, 'internal server error')), isFalse);
      expect(isOfflineError(const RouterException(503, 'agent offline')), isFalse);
      expect(isOfflineError(const ConfigurationException('no user set')), isFalse);
      expect(isOfflineError(ReportedException(message: 'Rate limited')), isFalse);
      expect(
        isOfflineError(ReportedException(context: 'llm', message: 'llm request timed out')),
        isFalse,
      );
      expect(isOfflineError(const CallFailedException('join timed out')), isFalse);
      expect(isOfflineError(StateError('unexpected internal state')), isFalse);

      // Duration formatting and AIToolCallPart.
      expect(formatToolCallDuration(const Duration(milliseconds: 42), isRunning: true), '0.0s');
      expect(formatToolCallDuration(const Duration(milliseconds: 400), isRunning: true), '0.4s');
      expect(formatToolCallDuration(const Duration(milliseconds: 2750), isRunning: true), '2.7s');
      expect(formatToolCallDuration(const Duration(seconds: 64), isRunning: true), '1m 04s');
      expect(formatToolCallDuration(const Duration(milliseconds: 42)), '42ms');
      expect(formatToolCallDuration(const Duration(milliseconds: 99)), '99ms');
      expect(formatToolCallDuration(const Duration(milliseconds: 100)), '0.1s');
      expect(formatToolCallDuration(const Duration(milliseconds: 800)), '0.8s');
      expect(formatToolCallDuration(const Duration(milliseconds: 2500)), '2.5s');
      expect(formatToolCallDuration(const Duration(milliseconds: 59960)), '1m 00s');
      expect(formatToolCallDuration(const Duration(seconds: 64)), '1m 04s');
      expect(formatToolCallDuration(const Duration(milliseconds: -5)), '0ms');

      final startedAt = DateTime.utc(2026, 1, 1, 12);
      final running = AIToolCallPart(
        id: 'tc-1',
        name: 'get_weather',
        startedAt: startedAt,
        durationMs: 500,
      );
      expect(running.displayTitleText, isNull);
      expect(running.progressText, isNull);
      expect(
        running.copyWith(progress: ' Fetching forecast... ').progressText,
        'Fetching forecast...',
      );
      expect(running.copyWith(progress: '  ').progressText, isNull);
      expect(running.copyWith(progress: 'Fetching'), isNot(running));
      expect(running.isRunning, isTrue);
      expect(
        running.elapsedAt(startedAt.add(const Duration(milliseconds: 200))),
        const Duration(milliseconds: 500),
      );
      expect(
        running.elapsedAt(startedAt.add(const Duration(milliseconds: 1400))),
        const Duration(milliseconds: 1400),
      );
      expect(
        const AIToolCallPart(
          id: 'tc-1',
          name: 'get_weather',
          status: AIToolCallStatus.awaitingApproval,
        ).isRunning,
        isTrue,
      );
      expect(
        const AIToolCallPart(
          id: 'tc-1',
          name: 'get_weather',
          status: AIToolCallStatus.awaitingAuthorization,
        ).isRunning,
        isTrue,
      );
      expect(
        const AIToolCallPart(
          id: 'tc-1',
          name: 'get_weather',
          status: AIToolCallStatus.awaitingClient,
        ).isRunning,
        isTrue,
      );
      final completed = AIToolCallPart(
        id: 'tc-1',
        name: 'get_weather',
        displayTitle: 'Checking forecast',
        status: AIToolCallStatus.completed,
        summary: 'Sunny, 22C',
        startedAt: startedAt,
        durationMs: 650,
      );
      expect(completed.displayTitleText, 'Checking forecast');
      expect(completed.isRunning, isFalse);
      expect(
        completed.elapsedAt(startedAt.add(const Duration(seconds: 30))),
        const Duration(milliseconds: 650),
      );
      final completedCopy = AIToolCallPart(
        id: 'tc-1',
        name: 'get_weather',
        displayTitle: 'Checking forecast',
        status: AIToolCallStatus.completed,
        summary: 'Sunny, 22C',
        startedAt: startedAt,
        durationMs: 650,
      );
      expect(completed, equals(completedCopy));
      expect(completed.hashCode, equals(completedCopy.hashCode));

      // Preview mode: seeded messages, retryOpen, onSend, a UI action, close.
      final previewTool = AIToolCallPart(
        id: 'preview-tc-1',
        name: 'search_docs',
        startedAt: startedAt,
      );
      final preview = AgentSessionController.preview(
        messages: [
          AIMessage(id: 'm-1', role: MessageRole.user, text: 'Hello agent'),
          AIMessage(id: 'm-2', role: MessageRole.assistant, text: 'Hi! How can I help?'),
        ],
        onSend: (text) async => 'Echo: $text',
        isOffline: true,
        error: const TransportException('no internet'),
        activeToolCalls: [previewTool],
      );
      expect(preview.messages.value.map((m) => m.text), ['Hello agent', 'Hi! How can I help?']);
      expect(preview.activeToolCalls.value, [previewTool]);
      expect(preview.toolCallStartTimes.value['preview-tc-1'], startedAt);
      expect(preview.isOffline.value, isTrue);
      expect(preview.error.value, isA<TransportException>());
      expect(preview.canSend, isTrue);
      await expectLater(preview.open(), throwsA(isA<AIConversationCancelledException>()));

      await preview.retryOpen();
      expect(preview.error.value, isNull);
      expect(preview.isOffline.value, isFalse);
      expect(preview.isConnected.value, isTrue);

      await preview.createResponse('Check weather');
      expect(preview.messages.value.map((m) => m.text), [
        'Hello agent',
        'Hi! How can I help?',
        'Check weather',
        'Echo: Check weather',
      ]);
      expect(preview.status.value, const ThinkingStatusIdle());

      const select = AIUIAction(
        messageId: 'm-2',
        format: AIUIFormat.openUI,
        name: 'select',
        label: 'Select Tokyo',
        payload: {'city': 'Tokyo'},
      );
      await preview.createResponse(select.label, uiAction: select.json);
      expect(preview.messages.value.last.text, 'Echo: Select Tokyo');

      await preview.interrupt();
      await preview.close();
      expect(preview.canSend, isFalse);
      expect(preview.isConnected.value, isFalse);
      expect(preview.activeToolCalls.value, isEmpty);
      preview.dispose();

      // Live AgentSessionController tracks activeToolCalls & preserves toolCallStartTimes.
      final live = AgentSessionController(agents: agents);
      await live.open();
      final beforeStart = DateTime.now();
      router.latestSocket
        ..send({'type': 'responding', 'turn_id': 't-live'})
        ..send({
          'type': 'tool_call.started',
          'turn_id': 't-live',
          'tool_call_id': 'tc-live-1',
          'tool': 'get_weather',
          'status': 'in_progress',
          'started_at': '2026-01-01T12:00:00Z',
        });

      await waitUntil(() => live.activeToolCalls.value.length == 1);
      final startedCall = live.activeToolCalls.value.single;
      expect(startedCall.id, 'tc-live-1');
      expect(startedCall.name, 'get_weather');
      expect(startedCall.displayTitle, isNull);
      expect(startedCall.status, AIToolCallStatus.running);
      // On this device's clock, not the router's started_at, which runs on another clock.
      final firstSeenStart = live.toolCallStartTimes.value['tc-live-1']!;
      expect(firstSeenStart.isBefore(beforeStart), isFalse);

      router.latestSocket.send({
        'type': 'tool_call.progress',
        'turn_id': 't-live',
        'tool_call_id': 'tc-live-1',
        'tool': 'get_weather',
        'status': 'in_progress',
        'progress': 'Fetching forecast...',
      });
      // What it is doing while it runs, which the views title it by.
      await waitUntil(() => live.activeToolCalls.value.single.progress == 'Fetching forecast...');
      expect(live.activeToolCalls.value.single.displayTitle, isNull);
      expect(live.activeToolCalls.value.single.summary, isNull);
      expect(live.toolCallStartTimes.value['tc-live-1'], firstSeenStart);

      router.latestSocket.send({
        'type': 'tool_call.finished',
        'turn_id': 't-live',
        'tool_call_id': 'tc-live-1',
        'tool': 'get_weather',
        'status': 'success',
        'progress': 'Fetching forecast...',
        'duration_ms': 420,
      });
      await waitUntil(() => live.activeToolCalls.value.single.status == AIToolCallStatus.completed);
      final finishedCall = live.activeToolCalls.value.single;
      // Once over, its progress is no longer what it is doing.
      expect(finishedCall.progress, isNull);
      expect(finishedCall.summary, isNull);
      expect(finishedCall.duration, const Duration(milliseconds: 420));
      expect(finishedCall.startedAt, firstSeenStart);
      expect(live.toolCallStartTimes.value['tc-live-1'], firstSeenStart);

      // Once the agent writes, the call it is done with goes and one still running stays, until
      // the answer is done.
      router.latestSocket
        ..send({
          'type': 'tool_call.started',
          'turn_id': 't-live',
          'tool_call_id': 'tc-live-2',
          'tool': 'get_news',
          'status': 'in_progress',
        })
        ..send({'type': 'response_delta', 'turn_id': 't-live', 'text': 'Sunny'});
      await waitUntil(() => live.messages.value.lastOrNull?.text == 'Sunny');
      expect(live.activeToolCalls.value.map((call) => call.id), ['tc-live-2']);
      router.latestSocket.send({
        'type': 'responded',
        'turn_id': 't-live',
        'text': 'Sunny.',
        'pending_work': false,
      });
      await waitUntil(() => live.activeToolCalls.value.isEmpty);

      await live.close();
      live.dispose();
    });

    test(
      'closeOnDispose defaults to closing the session, and false detaches without ending it',
      () async {
        // Default closeOnDispose: true sends a close frame on close().
        final closing = AgentSessionController(agents: agents, sessionId: 'ephemeral-1');
        await closing.open();
        await closing.close();
        closing.dispose();

        expect(router.commands.where((cmd) => cmd['type'] == 'close'), hasLength(1));

        router.commands.clear();
        router.arrived.clear();

        // closeOnDispose: false on an attached session detaches without sending close or stop.
        final attached = AgentSessionController(
          agents: agents,
          sessionId: 'persistent-1',
          closeOnDispose: false,
        );
        await attached.open();
        await attached.close();
        attached.dispose();

        expect(router.commands.where((cmd) => cmd['type'] == 'close'), isEmpty);
        expect(router.arrived.where((req) => req.endsWith('/stop')), isEmpty);
        expect(router.deletedIds, isEmpty);

        // closeOnDispose: false also detaches on dispose() without an explicit close() call.
        final disposedDirectly = AgentSessionController(
          agents: agents,
          agent: 'support',
          closeOnDispose: false,
        );
        await disposedDirectly.open();
        disposedDirectly.dispose();
        await pumpEventQueue();

        expect(router.commands.where((cmd) => cmd['type'] == 'close'), isEmpty);
        expect(router.arrived.where((req) => req.endsWith('/stop')), isEmpty);
        expect(router.deletedIds, isEmpty);

        // An unused pre-warmed lazy session is still closed and deleted even with
        // closeOnDispose: false so empty sessions do not leak, whereas a used one detaches.
        final unusedLazy = AgentSessionController(
          agents: agents,
          agent: 'support',
          lazy: true,
          closeOnDispose: false,
        );
        unusedLazy.composer.textEditingController.text = 'Draft only';
        await waitUntil(() => unusedLazy.session != null);
        final unusedId = unusedLazy.session!.id;
        await unusedLazy.close();
        unusedLazy.dispose();

        expect(router.deletedIds, [unusedId]);

        router.commands.clear();
        router.arrived.clear();

        final usedLazy = AgentSessionController(
          agents: agents,
          agent: 'support',
          lazy: true,
          closeOnDispose: false,
        );
        await usedLazy.createResponse('Keep this conversation alive');
        await usedLazy.close();
        usedLazy.dispose();

        expect(router.commands.where((cmd) => cmd['type'] == 'close'), isEmpty);
        expect(router.arrived.where((req) => req.endsWith('/stop')), isEmpty);
        expect(router.deletedIds, [unusedId]);
      },
    );

    test('direct tools parameter registers tools and merges with SessionOptions', () async {
      final saveReminder = AgentTool(
        name: 'save_reminder',
        description: 'Save a reminder.',
        parameters: const {'title': ToolParam.string('Reminder title')},
        run: (args) => 'Saved ${args.string('title')}',
      );
      final fromOptions = AgentTool(name: 'ping', description: 'Ping.', run: (_) => 'pong');

      final controller = AgentSessionController(
        agents: agents,
        agent: 'support',
        tools: [saveReminder],
        options: SessionOptions(incognito: true, tools: [fromOptions]),
      );

      await controller.open();

      final created = router.createdBodies.single;
      expect(created['incognito'], isTrue);
      final declaredTools = created['tools']! as List<Object?>;
      expect(declaredTools.map((tool) => (tool! as Map<String, Object?>)['name']), [
        'ping',
        'save_reminder',
      ]);

      await controller.close();
      controller.dispose();
    });

    Iterable<Object?> closed() => router.commands.where((command) => command['type'] == 'close');

    test('create opens the session its createSession makes', () async {
      var made = 0;
      final controller = AgentSessionController.create(
        createSession: () {
          made += 1;
          return agents.agent('support').chat();
        },
      );
      addTearDown(controller.dispose);
      await waitUntil(() => controller.session != null);

      expect(made, 1);
      expect(controller.activeSessionId.value, 's1');
      expect(controller.currentUserId, 'ada');

      await controller.createResponse('Hello Juno');
      expect(router.asked.single['text'], 'Hello Juno');

      await controller.close();
    });

    test('create closes its session on close without deleting it', () async {
      final controller = AgentSessionController.create(
        createSession: () => agents.agent('support').chat(),
      );
      addTearDown(controller.dispose);
      await waitUntil(() => controller.session != null);

      await controller.close();

      expect(closed(), hasLength(1));
      expect(router.deletedIds, isEmpty);
    });

    test('create with startsImmediately false opens once the person writes', () async {
      var made = 0;
      final controller = AgentSessionController.create(
        startsImmediately: false,
        createSession: () {
          made += 1;
          return agents.chat();
        },
      );
      addTearDown(controller.dispose);
      await pumpEventQueue();
      expect(made, 0);
      expect(controller.connection.value, const SessionConnectionIdle());
      expect(controller.canSend, isTrue);

      controller.composer.textEditingController.text = 'Draft message';
      await waitUntil(() => controller.session != null);
      expect(made, 1);
      expect(controller.activeSessionId.value, isNull);

      await controller.close();
    });

    test(
      'create with startsImmediately false does not delete a session nothing was asked in',
      () async {
        final controller = AgentSessionController.create(
          startsImmediately: false,
          createSession: () => agents.chat(),
        );
        addTearDown(controller.dispose);
        await controller.open();

        await controller.close();

        expect(router.deletedIds, isEmpty);
      },
    );

    test(
      'a session createSession returns before its socket opened is started while its history loads',
      () async {
        router.socketGate = Completer<void>();
        final controller = AgentSessionController.create(
          createSession: () => agents.sessions.attach('existing-42', start: false),
        );
        addTearDown(controller.dispose);

        // Its channel is in, so the conversation shows, while its socket still opens.
        // ignore: deprecated_member_use_from_same_package, the one read of the history being in.
        await waitUntil(() => !controller.isOpening.value);
        expect(controller.connection.value, const SessionConnectionConnecting());
        expect(controller.error.value, isNull);
        expect(controller.session, isNull);

        router.socketGate!.complete();
        await waitUntil(() => controller.isConnected.value);
        expect(controller.session?.id, 'existing-42');

        await controller.close();
      },
    );

    test(
      'closing while createSession runs ends the session it makes, without deleting it',
      () async {
        final gate = Completer<void>();
        final controller = AgentSessionController.create(
          createSession: () async {
            await gate.future;
            return agents.chat();
          },
        );
        addTearDown(controller.dispose);

        final closing = controller.close();
        gate.complete();
        await closing;

        expect(closed(), hasLength(1));
        expect(router.deletedIds, isEmpty);
      },
    );

    test(
      'a bug in createSession shows as a failure to connect and is reported to FlutterError',
      () async {
        final reported = <Object>[];
        final onError = FlutterError.onError;
        FlutterError.onError = (details) => reported.add(details.exception);
        addTearDown(() => FlutterError.onError = onError);

        final controller = AgentSessionController.create(
          createSession: () async => throw StateError('no agent chosen'),
        );
        addTearDown(controller.dispose);
        await waitUntil(() => controller.error.value != null);

        expect(controller.session, isNull);
        expect(reported.single, isA<StateError>());
      },
    );

    test(
      'an onSessionStarted that throws is reported, and a question asked while the session opens '
      'is sent',
      () async {
        final reported = <Object>[];
        final onError = FlutterError.onError;
        FlutterError.onError = (details) => reported.add(details.exception);
        addTearDown(() => FlutterError.onError = onError);

        final controller = AgentSessionController(
          agents: agents,
          onSessionStarted: (_) => throw StateError('app bug'),
        );
        addTearDown(controller.dispose);
        await controller.createResponse('Where is my order?');

        expect(reported.single, isA<StateError>());
        expect(router.asked.single['text'], 'Where is my order?');
        expect(controller.connection.value, const SessionConnectionReady());
        expect(controller.error.value, isNull);

        await controller.close();
      },
    );

    test('Retry opens again, as it is, a session whose socket could not open', () async {
      router.refuseSockets = true;
      var calls = 0;
      final controller = AgentSessionController.create(
        createSession: () {
          calls += 1;
          return agents.sessions.attach('existing-42', start: false);
        },
      );
      addTearDown(controller.dispose);
      await waitUntil(() => controller.error.value != null);
      expect(controller.connection.value, isA<SessionConnectionFailed>());

      router.refuseSockets = false;
      await controller.retry();
      await waitUntil(() => controller.isConnected.value);

      expect(calls, 1);
      expect(controller.error.value, isNull);
      expect(controller.connection.value, const SessionConnectionReady());

      await controller.close();
    });

    test('Retry calls createSession again after it failed, which is not a bug to report', () async {
      final reported = <Object>[];
      final onError = FlutterError.onError;
      FlutterError.onError = (details) => reported.add(details.exception);
      addTearDown(() => FlutterError.onError = onError);

      router.failGet = true;
      var calls = 0;
      final controller = AgentSessionController.create(
        createSession: () {
          calls += 1;
          return agents.sessions.attach('existing-42', start: false);
        },
      );
      addTearDown(controller.dispose);
      await waitUntil(() => controller.error.value != null);
      expect(calls, 1);

      router.failGet = false;
      await controller.retry();

      expect(calls, 2);
      expect(controller.error.value, isNull);
      expect(controller.session?.id, 'existing-42');
      expect(reported, isEmpty);

      await controller.close();
    });

    test(
      'a failure to open can be dismissed, and the next question opens the session again',
      () async {
        router.failGet = true;
        var calls = 0;
        final controller = AgentSessionController.create(
          createSession: () {
            calls += 1;
            return agents.sessions.attach('existing-42', start: false);
          },
        );
        addTearDown(controller.dispose);
        await waitUntil(() => controller.error.value != null);
        expect(controller.canClearError, isTrue);

        controller.clearError();
        expect(controller.error.value, isNull);
        expect(controller.connection.value, const SessionConnectionIdle());

        router.failGet = false;
        await controller.createResponse('Hello Juno');

        expect(calls, 2);
        expect(controller.connection.value, const SessionConnectionReady());
        expect(router.asked.single['text'], 'Hello Juno');

        await controller.close();
      },
    );

    test('fromSession follows an open session', () async {
      final controller = AgentSessionController.fromSession(await agents.chat());
      addTearDown(controller.dispose);
      await controller.open();

      expect(controller.session?.id, 's1');
      await controller.createResponse('Hello Juno');
      expect(router.asked.single['text'], 'Hello Juno');

      await controller.close();
    });

    test('fromSession fails to open a session that has stopped', () async {
      final session = await agents.chat();
      await session.close();
      final controller = AgentSessionController.fromSession(session);
      addTearDown(controller.dispose);

      await expectLater(controller.open(), throwsA(isA<ConfigurationException>()));
      expect(controller.error.value, isA<ConfigurationException>());
    });

    test('fromSession detaches its session on close', () async {
      final controller = AgentSessionController.fromSession(await agents.chat());
      addTearDown(controller.dispose);
      await controller.open();

      await controller.close();

      expect(closed(), isEmpty);
    });

    test('fromSession with closeOnDispose true closes its session on close', () async {
      final controller = AgentSessionController.fromSession(
        await agents.chat(),
        closeOnDispose: true,
      );
      addTearDown(controller.dispose);
      await controller.open();

      await controller.close();

      expect(closed(), hasLength(1));
    });
  });
}
