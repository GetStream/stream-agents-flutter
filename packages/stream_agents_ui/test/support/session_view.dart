// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import 'fake_chat.dart';
import 'fake_router.dart';
import 'fake_stream_chat.dart';
import 'live_engine.dart' show cid;

/// Shows [body] on a screen of an app.
Future<void> show(WidgetTester tester, Widget body) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: body)));
  await tester.pump();
}

/// Creates the controller of a preview, disposed at the end of the test.
AgentSessionController previewOf({
  List<AIMessage> messages = const [],
  Future<String> Function(String text)? onSend,
  SessionConnectionState? connection,
  ThinkingStatus status = const ThinkingStatusIdle(),
  bool isReconnecting = false,
  List<AIToolCallPart> activeToolCalls = const [],
}) {
  final controller = AgentSessionController.preview(
    messages: messages,
    onSend: onSend,
    connection: connection,
    status: status,
    isReconnecting: isReconnecting,
    activeToolCalls: activeToolCalls,
  );
  addTearDown(controller.dispose);
  return controller;
}

/// Starts a router, stopped at the end of the test, and what makes sessions at it.
///
/// What a session does runs off the test's clock, in [WidgetTester.runAsync].
Future<({FakeTestRouter router, StreamAgents agents})> startRouterFor(WidgetTester tester) async {
  final (:router, :agents) = (await tester.runAsync(() async {
    final router = await FakeTestRouter.start();
    final agents = StreamAgents(url: router.url, customerId: 'acme', apiKey: 'key')
      ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
    return (router: router, agents: agents);
  }))!;
  addTearDown(
    () => tester.runAsync(() async {
      agents.close();
      await router.close();
    }),
  );
  return (router: router, agents: agents);
}

/// Keeps the conversations of [agents] in a channel, whose first socket opens, and returns it.
///
/// Stream answers its later sockets with [answersNext].
Future<FakeChat> keepConversationFor(
  WidgetTester tester,
  FakeTestRouter router,
  StreamAgents agents, {
  List<ChatAnswer> answersNext = const [],
}) async {
  router.conversationId = cid;
  final chat = (await tester.runAsync(
    () => FakeChat.use(agents, router, cid: cid, answers: [ChatAnswer.connect, ...answersNext]),
  ))!;
  addTearDown(() => tester.runAsync(chat.dispose));
  return chat;
}

/// Creates a controller that starts to open what [createSession] makes, closed at the end of the
/// test.
Future<AgentSessionController> openingController(
  WidgetTester tester,
  Future<AgentSession> Function() createSession,
) async {
  final controller = (await tester.runAsync(
    () async => AgentSessionController.create(createSession: createSession),
  ))!;
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await controller.close();
      controller.dispose();
    });
  });
  return controller;
}

/// Creates a controller whose session, made by [agents], is open.
Future<AgentSessionController> openController(WidgetTester tester, StreamAgents agents) async {
  final controller = await openingController(tester, agents.chat);
  await tester.runAsync(controller.open);
  return controller;
}

/// Waits until [controller]'s session is open, and shows it.
Future<void> pumpUntilReady(WidgetTester tester, AgentSessionController controller) async {
  await pumpUntil(tester, () => controller.connection.value is SessionConnectionReady);
  await tester.pump();
}

/// Stops the socket of [controller]'s session for good, with a frame over its limit, and shows it.
Future<void> stopSocketFor(
  WidgetTester tester,
  AgentSessionController controller,
  FakeTestRouter router,
) async {
  final session = controller.session!;
  await tester.runAsync(() async => router.latestSocket.sendRaw('a' * (17 << 20)));
  await pumpUntil(tester, () => session.failure.value != null);
  await tester.pump();
}
