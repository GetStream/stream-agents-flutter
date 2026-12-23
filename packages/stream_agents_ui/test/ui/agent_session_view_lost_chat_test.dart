import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../support/fake_chat.dart';
import '../support/fake_router.dart';
import '../support/fake_stream_chat.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  testWidgets('a chat lost with messages on screen shows a banner with Retry only', (tester) async {
    await _showLostChat(tester);

    expect(find.text('Where is my order?'), findsOneWidget);
    expect(find.byType(MessageComposer), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Dismiss'), findsNothing);
  });

  testWidgets('Retry on a lost chat takes the banner away', (tester) async {
    final controller = await _showLostChat(tester);

    await tester.runAsync(controller.retry);
    await tester.pump();

    expect(find.text('Retry'), findsNothing);
    expect(find.text('Where is my order?'), findsOneWidget);
  });
}

// A conversation on screen whose chat Stream refused for good once it was open.
Future<AgentSessionController> _showLostChat(WidgetTester tester) async {
  const cid = 'messaging:agent-s1';
  final controller = (await tester.runAsync(() async {
    final router = await FakeTestRouter.start();
    addTearDown(() => tester.runAsync(router.close));
    router
      ..conversationId = cid
      ..page = ['Where is my order?'];
    final agents = StreamAgents(url: router.url, customerId: 'acme', apiKey: 'key');
    addTearDown(agents.close);
    final chat = await FakeChat.use(
      agents,
      router,
      cid: cid,
      answers: const [ChatAnswer.connect, ChatAnswer.refuse(code: 43, status: 401)],
    );
    addTearDown(() => tester.runAsync(chat.dispose));
    final controller = AgentSessionController.create(createSession: agents.chat);
    addTearDown(() => tester.runAsync(controller.close));
    await controller.open();
    chat.server.drop();
    await waitUntil(
      () => controller.connection.value is SessionConnectionFailed,
      timeout: const Duration(seconds: 15),
    );
    return controller;
  }))!;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: AgentSessionView(controller: controller)),
    ),
  );
  await tester.pump();
  return controller;
}
