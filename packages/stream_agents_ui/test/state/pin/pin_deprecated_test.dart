// Temporary: pins AgentSessionController's behaviour for its refactor, and is deleted at its end.
// ignore_for_file: deprecated_member_use_from_same_package, the deprecated members are what this pins.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../../support/fake_chat.dart';
import '../../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('error is a question that failed to send', () async {
    final (:router, :agents) = await _startRouter();
    await _refusingQuestions(router, agents);
    final controller = await _openController(agents);

    await controller.createResponse('Where is my order?');

    expect(controller.error.value, isA<RouterException>());
  });

  test('error is a failure to open', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _failingToOpen(router, agents);

    await waitUntil(() => controller.connection.value is SessionConnectionFailed);

    expect(controller.error.value, isA<RouterException>());
  });

  test("error is a session's socket that stopped for good", () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    final stopped = await _stopSocket(router, controller);

    expect(controller.error.value, same(stopped.failure.value));
  });

  test('error clears once a failed question is dismissed', () async {
    final (:router, :agents) = await _startRouter();
    await _refusingQuestions(router, agents);
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    controller.clearError();

    expect(controller.error.value, isNull);
  });

  test('canRetry is true for a question that failed to send', () async {
    final (:router, :agents) = await _startRouter();
    await _refusingQuestions(router, agents);
    final controller = await _openController(agents);

    await controller.createResponse('Where is my order?');

    expect(controller.canRetry, isTrue);
  });

  test('canRetry is false for the agent failing to answer', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    router.latestSocket.sendRaw(_llmError);
    await waitUntil(() => controller.status.value is ThinkingStatusError);

    expect(controller.canRetry, isFalse);
  });

  test('canClearError is true for a question that failed to send', () async {
    final (:router, :agents) = await _startRouter();
    await _refusingQuestions(router, agents);
    final controller = await _openController(agents);

    await controller.createResponse('Where is my order?');

    expect(controller.canClearError, isTrue);
  });

  // Changes in S3: Dismiss leaves a failure to open alone.
  test('canClearError is true for a failure to open', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _failingToOpen(router, agents);

    await waitUntil(() => controller.connection.value is SessionConnectionFailed);

    expect(controller.canClearError, isTrue);
  });

  test('canClearError is false with nothing failed', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    expect(controller.canClearError, isFalse);
  });

  test('activity is thinking while the agent answers', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    router.latestSocket.send({'type': 'responding', 'turn_id': 't1'});
    await waitUntil(() => controller.activity.value != null);

    expect(controller.activity.value, const AIAgentActivity(state: AIAgentActivityState.thinking));
  });

  test('activity names the skills the agent works with', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    await controller.createResponse('What is new in Sofia?');

    router.latestSocket.send({
      'type': 'delegated',
      'turn_id': 't1',
      'task_id': 'k1',
      'skill': 'web_search',
    });
    await waitUntil(() => controller.activity.value?.skills.isNotEmpty ?? false);

    expect(
      controller.activity.value,
      const AIAgentActivity(
        state: AIAgentActivityState.checkingExternalSources,
        skills: ['web_search'],
      ),
    );
  });

  // Changes in S3: the agent failing to answer no longer sets its own activity.
  test('activity is an error once the agent fails to answer', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    router.latestSocket.sendRaw(_llmError);
    await waitUntil(() => controller.status.value is ThinkingStatusError);

    expect(controller.activity.value, const AIAgentActivity(state: AIAgentActivityState.error));
  });

  test('isConnected is true once the session is open', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    await waitUntil(() => controller.session?.isConnected.value ?? false);

    expect(controller.isConnected.value, isTrue);
  });

  test('isConnected is false once closed', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    await controller.close();

    expect(controller.isConnected.value, isFalse);
  });

  test('isOpening is true until the session opens', () async {
    final (:router, :agents) = await _startRouter();

    final controller = _controller(createSession: agents.chat);

    expect(controller.isOpening.value, isTrue);
  });

  test('isOpening is false once the session is open', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    expect(controller.isOpening.value, isFalse);
  });

  // Changes in S3: isOpening stays true for as long as the connection is connecting.
  test(
    "isOpening turns false once an existing conversation's channel is in, while its socket still opens",
    () async {
      final (:router, :agents) = await _startRouter();
      router.socketGate = Completer<void>();
      final controller = _controller(
        createSession: () => agents.sessions.attach('existing-42', start: false),
      );

      await waitUntil(() => !controller.isOpening.value);

      expect(controller.connection.value, const SessionConnectionConnecting());
      router.socketGate!.complete();
    },
  );

  test('isOpening is false for a session that opens once asked, before it is', () async {
    final (:router, :agents) = await _startRouter();

    final controller = _controller(createSession: agents.chat, startsImmediately: false);

    expect(controller.isOpening.value, isFalse);
  });

  test('activeSessionId is the id of a session made by create once it opens', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    expect(controller.activeSessionId.value, 's1');
  });

  // Changes in S2: the unnamed constructor is removed.
  test('activeSessionId of a lazy session is null until a question is asked in it', () async {
    final (:router, :agents) = await _startRouter();
    final controller = AgentSessionController(agents: agents, lazy: true);
    addTearDown(() async {
      await controller.close();
      controller.dispose();
    });
    await controller.open();
    expect(controller.activeSessionId.value, isNull);

    await controller.createResponse('Hello Juno');

    expect(controller.activeSessionId.value, 's1');
  });

  // Changes in S2: the unnamed constructor is removed.
  test('activeSessionId of a sessionId attach is the id before it opens', () async {
    final (:router, :agents) = await _startRouter();

    final controller = AgentSessionController(agents: agents, sessionId: 'existing-42');
    addTearDown(() async {
      await controller.close();
      controller.dispose();
    });

    expect(controller.activeSessionId.value, 'existing-42');
  });

  test('canSend is true until close', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    expect(controller.canSend, isTrue);
  });

  test('canSend is false once closed', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    await controller.close();

    expect(controller.canSend, isFalse);
  });

  test('retryOpen opens again after a failure to open', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _failingToOpen(router, agents);
    await waitUntil(() => controller.connection.value is SessionConnectionFailed);
    router.failGet = false;

    await controller.retryOpen();

    expect(controller.connection.value, const SessionConnectionReady());
  });

  test('retryOpen publishes a new failure to error rather than throwing', () async {
    final (:router, :agents) = await _startRouter();
    final controller = _failingToOpen(router, agents);
    await waitUntil(() => controller.connection.value is SessionConnectionFailed);

    await controller.retryOpen();

    expect(controller.error.value, isA<RouterException>());
  });

  test('send asks the agent', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    await controller.send('Where is my order?');

    expect(router.asked.single['text'], 'Where is my order?');
  });

  test('stop shows Idle', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);
    await controller.createResponse('Where is my order?');

    await controller.stop();

    expect(controller.status.value, const ThinkingStatusIdle());
  });

  test('authorizeTool opens the sign-in page a message shows', () async {
    final opened = <String>[];
    final controller = AgentSessionController.preview(
      messages: [
        AIMessage(id: 'm-agent', role: MessageRole.assistant, text: '', parts: [_signInPart]),
      ],
      onSignIn: (url) async {
        opened.add(url);
        return true;
      },
    );
    addTearDown(controller.dispose);

    await controller.authorizeTool(controller.messages.value.single.parts.single.toolCall!);

    expect(opened, ['https://auth.example/linear']);
  });

  test('activeSessionId keeps the id once closed', () async {
    final (:router, :agents) = await _startRouter();
    final controller = await _openController(agents);

    await controller.close();

    expect(controller.activeSessionId.value, 's1');
  });
}

const _llmError =
    '{"type":"error","context":"llm","code":"rate_limit_exceeded","error":"too many requests"}';

final _signInPart = MessagePart(
  id: 'waiting',
  kind: MessagePartKind.toolCall,
  payload: const {
    'id': 'waiting',
    'name': 'linear__list_issues',
    'status': 'awaiting_authorization',
    'authorization': {'title': 'Connect Linear', 'url': 'https://auth.example/linear'},
  },
);

Future<({FakeTestRouter router, StreamAgents agents})> _startRouter() async {
  final router = await FakeTestRouter.start();
  addTearDown(router.close);
  final agents = StreamAgents(url: router.url, customerId: 'acme')
    ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
  addTearDown(agents.close);
  return (router: router, agents: agents);
}

AgentSessionController _controller({
  required Future<AgentSession> Function() createSession,
  bool startsImmediately = true,
  AgentRequestOptions Function(AIRequestContext request)? requestBuilder,
}) {
  final controller = AgentSessionController.create(
    createSession: createSession,
    startsImmediately: startsImmediately,
    requestBuilder: requestBuilder,
  );
  addTearDown(() async {
    await controller.close();
    controller.dispose();
  });
  return controller;
}

Future<AgentSessionController> _openController(
  StreamAgents agents, {
  AgentRequestOptions Function(AIRequestContext request)? requestBuilder,
}) async {
  final controller = _controller(createSession: agents.chat, requestBuilder: requestBuilder);
  await controller.open();
  return controller;
}

AgentSessionController _failingToOpen(FakeTestRouter router, StreamAgents agents) {
  router.failGet = true;
  return _controller(createSession: () => agents.sessions.attach('existing-42', start: false));
}

// A frame over the socket's limit stops following the session for good.
Future<AgentSession> _stopSocket(FakeTestRouter router, AgentSessionController controller) async {
  await waitUntil(() => controller.session?.isConnected.value ?? false);
  final session = controller.session!;
  router.latestSocket.send({'type': 'response_delta', 'turn_id': 't1', 'text': 'a' * (17 << 20)});
  await waitUntil(() => session.failure.value != null);
  return session;
}

// A kept conversation, whose channel shows the conversation, with the router refusing questions.
Future<void> _refusingQuestions(FakeTestRouter router, StreamAgents agents) async {
  router
    ..conversationId = 'messaging:agent-s1'
    ..failResponses = 500;
  final chat = await FakeChat.use(agents, router.url, cid: 'messaging:agent-s1');
  addTearDown(chat.dispose);
}
