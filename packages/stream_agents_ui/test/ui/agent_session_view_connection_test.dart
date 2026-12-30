import 'dart:async';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/session_error_state.dart' show AIStatusBanner;
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../support/fake_router.dart';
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

  testWidgets('a conversation scrolled while its socket opens stays where it is', (tester) async {
    final (:router, :agents) = await startRouterFor(tester);
    await keepConversationFor(tester, router, agents);
    router
      ..page = [for (var i = 0; i < 40; i++) 'm$i']
      ..socketGate = Completer<void>();
    final controller = await openingController(
      tester,
      () => agents.sessions.attach('s9', start: false),
    );
    await show(tester, AgentSessionView(controller: controller));
    await pumpUntil(tester, () => controller.messages.value.isNotEmpty);
    await tester.pump(const Duration(seconds: 1));
    await tester.drag(find.byType(MessageList), const Offset(0, 800), warnIfMissed: false);
    await tester.pump(const Duration(seconds: 1));
    double scrolled() => tester
        .state<ScrollableState>(
          find.descendant(of: find.byType(MessageList), matching: find.byType(Scrollable)).first,
        )
        .position
        .pixels;
    final before = scrolled();

    router.socketGate!.complete();
    await pumpUntilReady(tester, controller);
    await tester.pump(const Duration(seconds: 1));

    expect(scrolled(), before);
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

  testWidgets('a drag on the connecting view scrolls the conversation under it', (tester) async {
    final controller = previewOf(
      messages: [
        for (var i = 0; i < 20; i++) ...[asking('m$i'), reply('r$i')],
      ],
      connection: const SessionConnectionConnecting(),
    );
    await show(tester, AgentSessionView(controller: controller));
    await tester.pump(const Duration(seconds: 1));
    final list = find.descendant(of: find.byType(MessageList), matching: find.byType(Scrollable));
    final position = tester.state<ScrollableState>(list.first).position;
    final end = position.pixels;

    await tester.dragFrom(tester.getCenter(find.text('Connecting…')), const Offset(0, 100));

    expect(position.pixels, lessThan(end));
  });

  testWidgets('Retry of a stopped session with nothing sent keeps the empty state', (tester) async {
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

    expect(find.byType(DefaultSessionEmptyState), findsOneWidget);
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

  testWidgets('a device without its network shows as offline, not as reconnecting', (tester) async {
    final controller = AgentSessionController.preview(
      messages: [asking('m1')],
      isReconnecting: true,
      isOffline: true,
    );
    addTearDown(controller.dispose);

    await show(tester, AgentSessionView(controller: controller));

    expect(find.byType(OfflineBanner), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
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
