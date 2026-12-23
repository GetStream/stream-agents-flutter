import 'dart:async';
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

  testWidgets('a conversation that opens on demand keeps the composer while the person writes', (
    tester,
  ) async {
    final (:router, :agents) = await _startRouter(tester);
    final controller = await _controller(
      tester,
      () => AgentSessionController.create(createSession: agents.chat, startsImmediately: false),
    );
    await _show(tester, controller);

    await tester.enterText(find.byType(TextField), 'Where is my order?');
    await tester.pump();

    expect(find.byType(MessageComposer), findsOneWidget);
  });

  testWidgets('a conversation opened before anything is asked shows only the connecting view', (
    tester,
  ) async {
    final (:router, :agents) = await _startRouter(tester);
    final controller = await _controller(
      tester,
      () => AgentSessionController.create(createSession: agents.chat, startsImmediately: false),
    );
    await _show(tester, controller);

    await tester.runAsync(
      () async => unawaited(controller.open().then<void>((_) {}, onError: (Object _) {})),
    );
    await tester.pump();

    expect(find.text('Connecting…'), findsOneWidget);
    expect(find.byType(MessageComposer), findsNothing);
  });
}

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
    // An open left running would end in another zone than the close's, which reports it.
    await pumpUntil(tester, () => controller.connection.value is! SessionConnectionConnecting);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await controller.close();
      controller.dispose();
    });
  });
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
