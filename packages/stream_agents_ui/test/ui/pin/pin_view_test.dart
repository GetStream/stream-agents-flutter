// Temporary: pins AgentSessionView's behaviour for the controller's refactor, and is deleted at its end.
import 'dart:async';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/session_error_state.dart' show AIStatusBanner;
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../../support/fake_chat.dart';
import '../../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  testWidgets('a new conversation shows only the connecting view while it opens', (tester) async {
    final (:router, :agents) = await _startRouter(tester);
    final controller = await _controller(
      tester,
      () => AgentSessionController.create(createSession: agents.chat),
    );

    await _show(tester, controller);

    expect(find.text('Connecting…'), findsOneWidget);
    expect(find.byType(MessageComposer), findsNothing);
    await _waitUntilReady(tester, controller);
  });

  testWidgets('a new conversation shows the composer once open', (tester) async {
    final (:router, :agents) = await _startRouter(tester);
    final controller = await _controller(
      tester,
      () => AgentSessionController.create(createSession: agents.chat),
    );
    await _show(tester, controller);

    await _waitUntilReady(tester, controller);

    expect(find.byType(MessageComposer), findsOneWidget);
  });

  testWidgets('a new conversation shows its suggestions once open', (tester) async {
    final (:router, :agents) = await _startRouter(tester);
    final controller = await _controller(
      tester,
      () => AgentSessionController.create(createSession: agents.chat),
    );
    await _show(tester, controller);

    await _waitUntilReady(tester, controller);

    expect(find.text('Track my order'), findsOneWidget);
  });

  testWidgets('an existing conversation shows the connecting view until its socket opens', (
    tester,
  ) async {
    final (:router, :agents) = await _startRouter(tester);
    router.socketGate = Completer<void>();
    final controller = await _controller(
      tester,
      () => AgentSessionController.create(
        createSession: () => agents.sessions.attach('s9', start: false),
      ),
    );
    await _show(tester, controller);
    await pumpUntil(tester, () => controller.session != null);
    await tester.pump();

    expect(find.text('Connecting…'), findsOneWidget);
    router.socketGate!.complete();
    await _waitUntilReady(tester, controller);
  });

  testWidgets('a failure to open with nothing on screen fills the screen', (tester) async {
    final (:router, :agents) = await _startRouter(tester);
    router.failGet = true;
    final controller = await _controller(
      tester,
      () => AgentSessionController.create(
        createSession: () => agents.sessions.attach('s9', start: false),
      ),
    );
    await _show(tester, controller);

    await pumpUntil(tester, () => controller.connection.value is SessionConnectionFailed);
    await tester.pump();

    expect(find.byType(SessionErrorState), findsOneWidget);
    expect(find.byType(MessageComposer), findsNothing);
  });

  testWidgets('a failure to open with nothing on screen offers Retry', (tester) async {
    final (:router, :agents) = await _startRouter(tester);
    router.failGet = true;
    final controller = await _controller(
      tester,
      () => AgentSessionController.create(
        createSession: () => agents.sessions.attach('s9', start: false),
      ),
    );
    await _show(tester, controller);

    await pumpUntil(tester, () => controller.connection.value is SessionConnectionFailed);
    await tester.pump();

    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('a failure to open with messages on screen shows a banner with Retry', (
    tester,
  ) async {
    final controller = _failedPreviewWithMessages();
    await _show(tester, controller);

    expect(find.byType(AIStatusBanner), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  // Changes in S3: a failure to open offers Retry only.
  testWidgets('a failure to open with messages on screen offers Dismiss', (tester) async {
    final controller = _failedPreviewWithMessages();
    await _show(tester, controller);

    expect(find.text('Dismiss'), findsOneWidget);
  });

  testWidgets('a question that failed to send shows a banner with Retry', (tester) async {
    final (:router, :agents) = await _startRouter(tester);
    await _refusingQuestions(tester, router, agents);
    final controller = await _openController(tester, agents);
    await _show(tester, controller);

    await tester.runAsync(() => controller.createResponse('Where is my order?'));
    await tester.pump();

    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('a question that failed to send shows a banner with Dismiss', (tester) async {
    final (:router, :agents) = await _startRouter(tester);
    await _refusingQuestions(tester, router, agents);
    final controller = await _openController(tester, agents);
    await _show(tester, controller);

    await tester.runAsync(() => controller.createResponse('Where is my order?'));
    await tester.pump();

    expect(find.text('Dismiss'), findsOneWidget);
  });

  testWidgets('Dismiss on a question that failed to send takes the banner away', (tester) async {
    final (:router, :agents) = await _startRouter(tester);
    await _refusingQuestions(tester, router, agents);
    final controller = await _openController(tester, agents);
    await _show(tester, controller);
    await tester.runAsync(() => controller.createResponse('Where is my order?'));
    await tester.pump();

    await tester.tap(find.text('Dismiss'));
    await tester.pump();

    expect(find.byType(AIStatusBanner), findsNothing);
  });

  testWidgets('the agent failing to answer shows a banner without Retry', (tester) async {
    final (:router, :agents) = await _startRouter(tester);
    final controller = await _openController(tester, agents);
    await _show(tester, controller);

    await tester.runAsync(() async => router.latestSocket.sendRaw(_llmError));
    await pumpUntil(tester, () => controller.status.value is ThinkingStatusError);
    await tester.pump();

    expect(find.byType(AIStatusBanner), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('a session whose socket stopped shows Retry', (tester) async {
    final (:router, :agents) = await _startRouter(tester);
    final controller = await _openController(tester, agents);
    await _show(tester, controller);

    await tester.runAsync(
      () async => router.latestSocket.send({
        'type': 'response_delta',
        'turn_id': 't1',
        'text': 'a' * (17 * 1024 * 1024),
      }),
    );
    await pumpUntil(tester, () => controller.session?.failure.value != null);
    await tester.pump();

    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('a session whose socket stopped shows its banner above the composer', (tester) async {
    final (:router, :agents) = await _startRouter(tester);
    final controller = await _openController(tester, agents);
    await _show(tester, controller);

    await tester.runAsync(
      () async => router.latestSocket.send({
        'type': 'response_delta',
        'turn_id': 't1',
        'text': 'a' * (17 * 1024 * 1024),
      }),
    );
    await pumpUntil(tester, () => controller.session?.failure.value != null);
    await tester.pump();

    expect(
      tester.getRect(find.byType(AIStatusBanner)).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(MessageComposer)).top),
    );
  });

  testWidgets('a dropped socket shows the reconnecting banner', (tester) async {
    final (:router, :agents) = await _startRouter(tester);
    final controller = await _openController(tester, agents);
    await _show(tester, controller);
    final gate = router.socketGate = Completer<void>();

    await tester.runAsync(() => router.latestSocket.drop());
    await pumpUntil(tester, () => !(controller.session?.isConnected.value ?? true));
    await tester.pump();

    expect(find.text('Reconnecting…'), findsOneWidget);
    gate.complete();
    await pumpUntil(tester, () => controller.session?.isConnected.value ?? false);
  });

  testWidgets('the composer offers Stop while the agent answers', (tester) async {
    final (:router, :agents) = await _startRouter(tester);
    final controller = await _openController(tester, agents);
    await _show(tester, controller);

    await tester.runAsync(() => controller.createResponse('Where is my order?'));
    await tester.pump();

    expect(find.byTooltip('Stop generating'), findsOneWidget);
  });

  testWidgets('tapping Stop shows Idle', (tester) async {
    final (:router, :agents) = await _startRouter(tester);
    final controller = await _openController(tester, agents);
    await _show(tester, controller);
    await tester.runAsync(() => controller.createResponse('Where is my order?'));
    await tester.pump();

    await tester.tap(find.byTooltip('Stop generating'));
    await tester.pump();

    expect(controller.status.value, const ThinkingStatusIdle());
  });

  testWidgets('the composer offers Send once something is written', (tester) async {
    final (:router, :agents) = await _startRouter(tester);
    final controller = await _openController(tester, agents);
    await _show(tester, controller);

    await tester.enterText(find.byType(TextField), 'Where is my order?');
    await tester.pump();

    expect(find.byTooltip('Send'), findsOneWidget);
  });

  testWidgets('a question stopped while the session opens keeps the composer', (tester) async {
    final (:router, :agents) = await _startRouter(tester);
    router.socketGate = Completer<void>();
    final controller = await _controller(
      tester,
      () => AgentSessionController.create(createSession: agents.chat),
    );
    await _show(tester, controller);
    unawaited(controller.createResponse('Where is my order?'));
    await tester.pump();

    await controller.interrupt();
    await tester.pump();

    expect(find.byType(MessageComposer), findsOneWidget);
    router.socketGate!.complete();
    await _waitUntilReady(tester, controller);
  });

  // Changes in S2: the session no longer opens while the person writes.
  testWidgets('a conversation that opens once written in keeps the composer while it opens', (
    tester,
  ) async {
    final (:router, :agents) = await _startRouter(tester);
    router.socketGate = Completer<void>();
    final controller = await _controller(
      tester,
      () => AgentSessionController.create(
        createSession: () => agents.sessions.attach('s9', start: false),
        startsImmediately: false,
      ),
    );
    await _show(tester, controller);

    await tester.runAsync(() async => controller.composer.textEditingController.text = 'Where');
    await tester.pump();

    expect(controller.connection.value, const SessionConnectionConnecting());
    expect(find.byType(MessageComposer), findsOneWidget);
    router.socketGate!.complete();
    await _waitUntilReady(tester, controller);
  });

  // Changes in S2: the session no longer opens while the person writes.
  testWidgets(
    'a conversation that opens once written in shows its failure to open above the composer',
    (tester) async {
      final (:router, :agents) = await _startRouter(tester);
      router.failGet = true;
      final controller = await _controller(
        tester,
        () => AgentSessionController.create(
          createSession: () => agents.sessions.attach('s9', start: false),
          startsImmediately: false,
        ),
      );
      await _show(tester, controller);

      await tester.runAsync(() async => controller.composer.textEditingController.text = 'Where');
      await pumpUntil(tester, () => controller.connection.value is SessionConnectionFailed);
      await tester.pump();

      expect(find.byType(SessionErrorState), findsNothing);
      expect(find.byType(MessageComposer), findsOneWidget);
    },
  );

  testWidgets('Dismiss of the first question that failed to send shows the suggestions again', (
    tester,
  ) async {
    final (:router, :agents) = await _startRouter(tester);
    await _refusingQuestions(tester, router, agents);
    final controller = await _openController(tester, agents);
    await _show(tester, controller);
    await tester.runAsync(() => controller.createResponse('Where is my order?'));
    await tester.pump();

    await tester.tap(find.text('Dismiss'));
    await tester.pump();

    expect(find.text('Track my order'), findsOneWidget);
  });
}

const _llmError =
    '{"type":"error","context":"llm","code":"rate_limit_exceeded","error":"too many requests"}';

Future<({FakeTestRouter router, StreamAgents agents})> _startRouter(WidgetTester tester) async {
  final started = await tester.runAsync(() async {
    final router = await FakeTestRouter.start();
    final agents = StreamAgents(url: router.url, customerId: 'acme')
      ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
    return (router: router, agents: agents);
  });
  final (:router, :agents) = started!;
  addTearDown(() async {
    await tester.runAsync(() async {
      agents.close();
      await router.close();
    });
  });
  return (router: router, agents: agents);
}

Future<AgentSessionController> _controller(
  WidgetTester tester,
  AgentSessionController Function() make,
) async {
  final controller = (await tester.runAsync(() async => make()))!;
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await controller.close();
      controller.dispose();
    });
  });
  return controller;
}

Future<AgentSessionController> _openController(
  WidgetTester tester,
  StreamAgents agents, {
  AgentRequestOptions Function(AIRequestContext request)? requestBuilder,
}) async {
  final controller = await _controller(
    tester,
    () => AgentSessionController.create(createSession: agents.chat, requestBuilder: requestBuilder),
  );
  await tester.runAsync(controller.open);
  return controller;
}

AgentSessionController _failedPreviewWithMessages() {
  final controller = AgentSessionController.preview(
    messages: [AIMessage(id: 'm-user', role: MessageRole.user, text: 'Hi')],
    connection: const SessionConnectionFailed(
      message: 'agent unavailable',
      cause: RouterException(503, 'agent unavailable'),
    ),
  );
  addTearDown(controller.dispose);
  return controller;
}

Future<void> _show(WidgetTester tester, AgentSessionController controller) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: AgentSessionView(controller: controller, suggestions: const ['Track my order']),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _waitUntilReady(WidgetTester tester, AgentSessionController controller) async {
  await pumpUntil(tester, () => controller.session?.isConnected.value ?? false);
  await tester.pump();
}

// A kept conversation, whose channel shows the conversation, with the router refusing questions.
Future<void> _refusingQuestions(
  WidgetTester tester,
  FakeTestRouter router,
  StreamAgents agents,
) async {
  router
    ..conversationId = 'messaging:agent-s1'
    ..failResponses = 500;
  final chat = (await tester.runAsync(
    () => FakeChat.use(agents, router.url, cid: 'messaging:agent-s1'),
  ))!;
  addTearDown(() => tester.runAsync(chat.dispose));
}
