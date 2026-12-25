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

  testWidgets('a conversation that opens at once shows the connecting view above the composer', (
    tester,
  ) async {
    final (:router, :agents) = await _startRouter(tester);
    final controller = await _controller(
      tester,
      () => AgentSessionController.create(createSession: agents.chat),
    );

    await _show(tester, controller);

    _expectConnectingAboveComposer(tester);
  });

  testWidgets('a conversation keeps its suggestions while it opens', (tester) async {
    final (:router, :agents) = await _startRouter(tester);
    final controller = await _controller(
      tester,
      () => AgentSessionController.create(createSession: agents.chat),
    );

    await _show(tester, controller);

    expect(find.text('Track my order'), findsOneWidget);
  });

  testWidgets('a question sent from the composer while the session opens is asked once', (
    tester,
  ) async {
    final (:router, :agents) = await _startRouter(tester);
    router.socketGate = Completer<void>();
    final controller = await _controller(
      tester,
      () => AgentSessionController.create(createSession: agents.chat),
    );
    await _show(tester, controller);

    await tester.enterText(find.byType(TextField), 'Where is my order?');
    await tester.pump();
    await tester.runAsync(() => tester.tap(find.byTooltip('Send')));
    router.socketGate!.complete();
    await pumpUntil(tester, () => router.asked.isNotEmpty);
    await pumpUntil(tester, () => controller.pendingMessage.value == null);

    expect(router.asked.map((question) => question['text']), ['Where is my order?']);
  });

  testWidgets('a conversation that opens on a question shows it above the composer meanwhile', (
    tester,
  ) async {
    final (:router, :agents) = await _startRouter(tester);
    router.socketGate = Completer<void>();
    final controller = await _controller(
      tester,
      () => AgentSessionController.create(createSession: agents.chat, startsImmediately: false),
    );
    await _show(tester, controller);

    await tester.runAsync(() async => unawaited(controller.createResponse('Where is my order?')));
    await tester.pump();

    expect(
      tester.getRect(find.text('Where is my order?')).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(MessageComposer)).top),
    );
    router.socketGate!.complete();
  });

  testWidgets('a conversation on screen that the app opens keeps its empty state and composer', (
    tester,
  ) async {
    final (:router, :agents) = await _startRouter(tester);
    final controller = await _controller(
      tester,
      () => AgentSessionController.create(createSession: agents.chat, startsImmediately: false),
    );
    await _show(tester, controller);

    await tester.runAsync(() async => _open(controller));
    await tester.pump();

    expect(find.byType(DefaultSessionEmptyState), findsOneWidget);
    expect(find.byType(MessageComposer), findsOneWidget);
  });

  testWidgets('a conversation on screen that fails to open keeps its draft and suggestions', (
    tester,
  ) async {
    final (:router, :agents) = await _startRouter(tester);
    router.refuseSockets = true;
    final controller = await _controller(
      tester,
      () => AgentSessionController.create(createSession: agents.chat, startsImmediately: false),
    );
    await _show(tester, controller);
    await tester.enterText(find.byType(TextField), 'Where is');

    await tester.runAsync(() async => _open(controller));
    await pumpUntil(tester, () => controller.connection.value is SessionConnectionFailed);
    await tester.pump();

    expect(find.text('Where is'), findsOneWidget);
    expect(find.text('Track my order'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('a conversation opened as the first message is written keeps the keyboard', (
    tester,
  ) async {
    final (:router, :agents) = await _startRouter(tester);
    final controller = await _controller(
      tester,
      () => AgentSessionController.create(createSession: agents.chat, startsImmediately: false),
    );
    controller.composer.addListener(() => _open(controller));
    await _show(tester, controller);
    await tester.showKeyboard(find.byType(TextField));

    // Off the fake clock, which would hold the open's timers past the test.
    await tester.runAsync(() async => controller.composer.textEditingController.text = 'Where');
    await tester.pump();

    expect(controller.connection.value, const SessionConnectionConnecting());
    expect(tester.testTextInput.isVisible, isTrue);
  });
}

void _open(AgentSessionController controller) =>
    unawaited(controller.open().then<void>((_) {}, onError: (Object _) {}));

void _expectConnectingAboveComposer(WidgetTester tester) => expect(
  tester.getRect(find.text('Connecting…')).bottom,
  lessThanOrEqualTo(tester.getRect(find.byType(MessageComposer)).top),
);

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
