import 'dart:async';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/session_error_state.dart' show AIStatusBanner;
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../support/fake_router.dart';
import '../support/fake_stream_chat.dart';
import '../support/session_view.dart';
import '../support/turn_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  testWidgets('a new conversation shows its empty state once open', (tester) async {
    final (router: _, :agents) = await startRouterFor(tester);
    final controller = await openingController(tester, agents.chat);
    await show(tester, AgentSessionView(controller: controller));
    final emptyWhileOpening = tester.any(find.byType(DefaultSessionEmptyState));

    await pumpUntilReady(tester, controller);

    expect(emptyWhileOpening, isFalse);
    expect(find.text('Connecting…'), findsNothing);
    expect(find.byType(DefaultSessionEmptyState), findsOneWidget);
  });

  testWidgets('an existing conversation shows as connecting until its socket opens', (
    tester,
  ) async {
    final (:router, :agents) = await startRouterFor(tester);
    await keepConversationFor(tester, router, agents);
    router
      ..page = ['m1']
      ..socketGate = Completer<void>();
    final controller = await openingController(
      tester,
      () => agents.sessions.attach('s9', start: false),
    );
    await show(tester, AgentSessionView(controller: controller));
    await pumpUntil(tester, () => controller.messages.value.isNotEmpty);
    await tester.pump();
    final connecting = tester.any(find.text('Connecting…'));

    router.socketGate!.complete();
    await pumpUntilReady(tester, controller);

    expect(connecting, isTrue);
    expect(find.text('Connecting…'), findsNothing);
  });

  testWidgets('a session that opens again shows as connecting over the conversation', (
    tester,
  ) async {
    final controller = previewOf(
      messages: [asking('m1'), reply('m2')],
      connection: const SessionConnectionConnecting(),
    );

    await show(tester, AgentSessionView(controller: controller));

    expect(find.text('Connecting…'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.byType(MessageComposer), findsOneWidget);
  });

  testWidgets('Retry of a stopped session with nothing sent shows only as connecting', (
    tester,
  ) async {
    final (:router, :agents) = await startRouterFor(tester);
    final again = Completer<void>();
    var made = 0;
    final controller = await openingController(tester, () async {
      if (made++ > 0) await again.future;
      return agents.chat();
    });
    await tester.runAsync(controller.open);
    await show(tester, AgentSessionView(controller: controller));
    await stopSocketFor(tester, controller, router);

    await tester.runAsync(() async => unawaited(controller.retry()));
    await tester.pump();

    expect(find.text('Connecting…'), findsOneWidget);
    expect(find.byType(AIStatusBanner), findsNothing);
    expect(find.byType(OfflineBanner), findsNothing);
    again.complete();
    await pumpUntilReady(tester, controller);
  });

  testWidgets('a dropped socket shows as reconnecting until it opens again', (tester) async {
    final (:router, :agents) = await startRouterFor(tester);
    final controller = await openController(tester, agents);
    await show(tester, AgentSessionView(controller: controller));
    router.socketGate = Completer<void>();

    await tester.runAsync(() => router.latestSocket.drop());
    await pumpUntil(tester, () => controller.isReconnecting.value);
    await tester.pump();
    final reconnecting = tester.any(find.text('Reconnecting…'));
    router.socketGate!.complete();
    await pumpUntil(tester, () => !controller.isReconnecting.value);
    await tester.pump();

    expect(reconnecting, isTrue);
    expect(find.text('Reconnecting…'), findsNothing);
  });

  testWidgets('reconnectingBuilder builds what shows while reconnecting', (tester) async {
    await show(
      tester,
      AgentSessionView(
        controller: previewOf(isReconnecting: true),
        reconnectingBuilder: (_, _) => const Text('Back in a moment'),
      ),
    );

    expect(find.text('Back in a moment'), findsOneWidget);
  });

  testWidgets('a question stopped while the session opens keeps the composer', (tester) async {
    final (:router, :agents) = await startRouterFor(tester);
    router.socketGate = Completer<void>();
    final controller = await openingController(tester, agents.chat);
    await show(tester, AgentSessionView(controller: controller));

    await _askAndStop(tester, controller);

    expect(controller.connection.value, const SessionConnectionConnecting());
    expect(find.text('Connecting…'), findsNothing);
    expect(find.byType(MessageComposer), findsOneWidget);
    router.socketGate!.complete();
    await pumpUntilReady(tester, controller);
  });

  testWidgets('a question stopped before the session fails to open is back in the composer', (
    tester,
  ) async {
    final (:router, :agents) = await startRouterFor(tester);
    router
      ..socketGate = Completer<void>()
      ..refuseSockets = true;
    final controller = await openingController(tester, agents.chat);
    await show(tester, AgentSessionView(controller: controller));
    await _askAndStop(tester, controller);

    router.socketGate!.complete();
    await pumpUntil(tester, () => controller.connection.value is SessionConnectionFailed);
    await tester.pump();

    expect(find.byType(SessionErrorState), findsNothing);
    expect(
      find.descendant(of: find.byType(MessageComposer), matching: find.text('Where is my order?')),
      findsOneWidget,
    );
  });

  testWidgets('a conversation whose channel is lost offers Retry', (tester) async {
    final (:router, :agents) = await startRouterFor(tester);

    await _losesItsChannel(tester, router, agents);

    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('Retry of a lost channel keeps the composer', (tester) async {
    final (:router, :agents) = await startRouterFor(tester);
    final controller = await _losesItsChannel(tester, router, agents);
    router.queryGate = Completer<void>();
    final queries = router.queried.length;

    await tester.runAsync(() async => unawaited(controller.retry()));
    await pumpUntil(tester, () => router.queried.length > queries);
    await tester.pump();

    expect(find.text('Connecting…'), findsNothing);
    expect(find.byType(MessageComposer), findsOneWidget);
    router.queryGate!.complete();
  });

  testWidgets('tapping Stop in the composer ends the wait for a reply', (tester) async {
    final (router: _, :agents) = await startRouterFor(tester);
    final controller = await openController(tester, agents);
    await show(tester, AgentSessionView(controller: controller));
    await tester.runAsync(() => controller.createResponse('Where is my order?'));
    await tester.pump();

    await tester.tap(find.byTooltip('Stop generating'));
    await tester.pump();

    expect(controller.status.value, const ThinkingStatusIdle());
    expect(find.byTooltip('Stop generating'), findsNothing);
  });
}

// Asks a question the session still opening holds, and stops it.
Future<void> _askAndStop(WidgetTester tester, AgentSessionController controller) async {
  await tester.runAsync(() async {
    unawaited(controller.createResponse('Where is my order?'));
    await controller.interrupt();
  });
  await tester.pump();
}

// An open conversation on screen whose channel Stream refused for good.
Future<AgentSessionController> _losesItsChannel(
  WidgetTester tester,
  FakeTestRouter router,
  StreamAgents agents,
) async {
  final chat = await keepConversationFor(
    tester,
    router,
    agents,
    answersNext: const [ChatAnswer.refuse(code: 43, status: 401)],
  );
  final controller = await openController(tester, agents);
  await show(tester, AgentSessionView(controller: controller));
  chat.server.drop();
  await pumpUntil(
    tester,
    () => controller.channelFailure.value != null,
    timeout: const Duration(seconds: 15),
  );
  await tester.pump();
  return controller;
}
