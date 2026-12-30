import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../support/fake_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  final streaming = find.byWidgetPredicate(
    (widget) => widget is StreamingMessageView && widget.expectMoreText,
    skipOffstage: false,
  );
  String shown(WidgetTester tester) => tester
      .widgetList<RichText>(
        find.descendant(
          of: streaming,
          matching: find.byType(RichText, skipOffstage: false),
          skipOffstage: false,
        ),
      )
      .map((widget) => widget.text.toPlainText())
      .join();

  testWidgets('a new streaming reply types from its first character', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: StreamingMessageView(
            text: 'Your order arrives Friday.',
            expectMoreText: true,
            typingSpeed: Duration(milliseconds: 10),
          ),
        ),
      ),
    );
    expect(shown(tester), isEmpty);

    await tester.pump(const Duration(milliseconds: 100));
    expect(shown(tester), 'Your order');
  });

  testWidgets(
    'a streaming reply scrolled back into view shows what it received and types the rest',
    (tester) async {
      late FakeTestRouter router;
      late StreamAgents agents;
      late AgentSessionController controller;
      Future<void> receive(String type, String turn, String text) => tester.runAsync(() async {
        router.latestSocket
          ..send({'type': 'responding', 'turn_id': turn})
          ..send({'type': type, 'turn_id': turn, 'text': text});
        await waitUntil(() => controller.messages.value.last.text.endsWith(text));
      });

      await tester.runAsync(() async {
        router = await FakeTestRouter.start();
        agents = StreamAgents(url: router.url, customerId: 'acme')
          ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
        controller = AgentSessionController.create(createSession: agents.chat);
        await controller.open();
        await controller.createResponse('First question');
      });
      addTearDown(() async {
        await controller.close();
        controller.dispose();
        agents.close();
        await router.close();
      });
      await receive('responded', 't1', 'A finished reply. ' * 200);
      await tester.runAsync(() => controller.createResponse('Second question'));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: MessageList(controller: controller)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      final received = List.filled(1000, 'word').join(' ');
      await receive('response_delta', 't2', received);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(shown(tester).length, inExclusiveRange(0, received.length));

      final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      position.jumpTo(position.minScrollExtent);
      await tester.pump();
      expect(streaming, findsNothing);
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      expect(shown(tester), received);

      const more = ' and one more sentence.';
      await receive('response_delta', 't2', more);
      await tester.pump();
      expect(shown(tester), received);
      final typingSpeed = tester.widget<StreamingMessageView>(streaming).typingSpeed;
      await tester.pump(typingSpeed * more.length);
      expect(shown(tester), received + more);
    },
  );
}
