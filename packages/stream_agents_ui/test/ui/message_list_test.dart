import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../support/fake_router.dart';
import '../support/fake_stream_chat.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  group('MessageList', () {
    late FakeTestRouter router;
    late StreamAgents agents;
    late AgentSessionController controller;

    Future<void> showList(WidgetTester tester, {FakeStreamChat? chat, Widget? footer}) async {
      await tester.runAsync(() async {
        router = await FakeTestRouter.start();
        if (chat == null) {
          agents = StreamAgents(url: router.url, customerId: 'acme')
            ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
        } else {
          router.conversationId = 'messaging:c1';
          agents = StreamAgents(url: router.url, apiKey: 'key')
            // ignore: invalid_use_of_internal_member
            ..backend.chatUrl = chat.url
            ..setUser(const StreamUser(id: 'ada'), token: () async => chatToken('ada', 1));
        }
        controller = AgentSessionController(agents: agents);
        await controller.open();
      });
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await controller.close();
          controller.dispose();
          await agents.disconnect();
          agents.close();
          await router.close();
          await chat?.close();
        });
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MessageList(
              controller: controller,
              userMessageBuilder: (_, message) => Text('U:${message.text}'),
              assistantMessageBuilder: (_, message, _) => Text('A:${message.text}'),
              footer: footer,
            ),
          ),
        ),
      );
    }

    Future<void> ask(WidgetTester tester, String question, String reply, String turnId) async {
      await tester.runAsync(() async {
        await controller.createResponse(question);
        router.latestSocket
          ..send({'type': 'responding', 'turn_id': turnId})
          ..send({'type': 'responded', 'turn_id': turnId, 'text': reply});
        await waitUntil(() => controller.messages.value.any((m) => m.text == reply));
      });
      await tester.pumpAndSettle();
    }

    testWidgets('scrolls a new question to the top with 16 above it, turns 24 apart and the '
        'parts of a turn 16 apart', (tester) async {
      await showList(tester);
      await ask(tester, 'First question', 'First reply.', 't1');
      await ask(tester, 'Second question', 'Second reply.', 't2');

      final listTop = tester.getTopLeft(find.byType(MessageList)).dy;
      final firstReply = tester.getRect(find.text('A:First reply.'));
      final secondQuestion = tester.getRect(find.text('U:Second question'));
      final secondReply = tester.getRect(find.text('A:Second reply.'));

      expect(secondQuestion.top - listTop, moreOrLessEquals(16));
      expect(secondQuestion.top - firstReply.bottom, moreOrLessEquals(24));
      expect(secondReply.top - secondQuestion.bottom, moreOrLessEquals(16));
    });

    testWidgets('scrolls a new question taller than the list to the top with 16 above it', (
      tester,
    ) async {
      await showList(tester);
      await ask(tester, 'First question', 'First reply.', 't1');
      final tall = List.filled(60, 'line').join('\n');
      await ask(tester, tall, 'Second reply.', 't2');

      final listTop = tester.getTopLeft(find.byType(MessageList)).dy;
      expect(tester.getRect(find.text('U:$tall')).top - listTop, moreOrLessEquals(16));
    });

    testWidgets('keeps turns 24 apart where older messages loaded, with 16 above the oldest', (
      tester,
    ) async {
      late FakeStreamChat chat;
      Map<String, Object?> question(String text) => chatMessage(text, text: text, author: 'ada');
      await tester.runAsync(() async {
        chat = await FakeStreamChat.start(page: [for (var i = 0; i < 30; i++) question('q$i')]);
      });
      await showList(tester, chat: chat);
      await tester.pumpAndSettle();
      chat.answerQueries((_) => (201, chatPage([question('older')]), Duration.zero));
      await tester.runAsync(controller.loadOlderMessages);
      await tester.pumpAndSettle();
      final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      position.jumpTo(position.minScrollExtent);
      await tester.pumpAndSettle();

      final older = tester.getRect(find.text('U:older'));
      final listTop = tester.getTopLeft(find.byType(MessageList)).dy;
      expect(older.top - listTop, moreOrLessEquals(16));
      expect(tester.getRect(find.text('U:q0')).top - older.bottom, moreOrLessEquals(24));
    });

    testWidgets('leaves no gap for a footer that shows nothing', (tester) async {
      await showList(tester, footer: const SizedBox.shrink());
      await ask(tester, 'First question', 'First reply.', 't1');
      final tall = List.filled(60, 'line').join('\n');
      await ask(tester, 'Second question', tall, 't2');
      final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();

      final listBottom = tester.getBottomLeft(find.byType(MessageList)).dy;
      expect(listBottom - tester.getRect(find.text('A:$tall')).bottom, moreOrLessEquals(16));
    });
  });
}
