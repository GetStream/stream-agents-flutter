import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  group('MessageList', () {
    late FakeTestRouter router;
    late StreamAgents agents;
    late AgentSessionController controller;

    Future<void> showList(WidgetTester tester) async {
      await tester.runAsync(() async {
        router = await FakeTestRouter.start();
        agents = StreamAgents(url: router.url, customerId: 'acme')
          ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
        controller = AgentSessionController(agents: agents);
        await controller.open();
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MessageList(
              controller: controller,
              userMessageBuilder: (_, message) => Text('U:${message.text}'),
              assistantMessageBuilder: (_, message, _) => Text('A:${message.text}'),
            ),
          ),
        ),
      );
    }

    Future<void> ask(WidgetTester tester, String question, String reply, String turnId) async {
      await tester.runAsync(() async {
        await controller.send(question);
        router.latestSocket
          ..send({'type': 'responding', 'turn_id': turnId})
          ..send({'type': 'responded', 'turn_id': turnId, 'text': reply});
        await waitUntil(() => controller.messages.value.any((m) => m.text == reply));
      });
      await tester.pumpAndSettle();
    }

    Future<void> closeList(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        await controller.close();
        controller.dispose();
        agents.close();
        await router.close();
      });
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

      expect(secondQuestion.top - listTop, 16);
      expect(secondQuestion.top - firstReply.bottom, 24);
      expect(secondReply.top - secondQuestion.bottom, 16);

      await closeList(tester);
    });
  });
}
