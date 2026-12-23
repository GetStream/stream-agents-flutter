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

  testWidgets('the scroll button shows only while the end is below the screen, as a reply grows', (
    tester,
  ) async {
    late FakeTestRouter router;
    late StreamAgents agents;
    late AgentSessionController controller;

    await tester.runAsync(() async {
      router = await FakeTestRouter.start();
      agents = StreamAgents(url: router.url, customerId: 'acme')
        ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
      controller = AgentSessionController(agents: agents);
      await controller.open();

      await controller.createResponse('Hello');
      router.latestSocket
        ..send({'type': 'responding', 'turn_id': 't1'})
        ..send({'type': 'responded', 'turn_id': 't1', 'text': 'Hi.'});
      await waitUntil(() => controller.messages.value.any((m) => m.text == 'Hi.'));
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MessageList(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    final button = find.byTooltip('Scroll to latest');
    final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    double below() => position.maxScrollExtent - position.pixels;

    // The question scrolls to the top, which leaves room for its reply.
    await tester.runAsync(() => controller.createResponse('Tell me a story'));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(button, findsNothing);
    }
    expect(below(), 0);

    final story = 'Once upon a time there was a fox.\n\n' * 20;
    await tester.runAsync(() async {
      router.latestSocket
        ..send({'type': 'responding', 'turn_id': 't2'})
        ..send({'type': 'response_delta', 'turn_id': 't2', 'text': story});
      await waitUntil(() => controller.messages.value.last.text == story);
    });
    await tester.pump();
    expect(button, findsNothing);

    // The reply types itself out.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(below(), greaterThan(28));
    expect(button, findsOneWidget);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(below(), 0);
    expect(button, findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await controller.close();
      controller.dispose();
      agents.close();
      await router.close();
    });
  });
}
