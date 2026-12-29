import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/internal.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/session_error_state.dart' show AIStatusBanner;
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../support/chat_harness.dart' show FakeDeviceSignals;
import '../support/fake_router.dart';
import '../support/session_view.dart';
import '../support/turn_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  testWidgets('a failure to open with nothing on screen fills it, with Retry', (tester) async {
    final controller = previewOf(connection: _failed);

    await show(tester, AgentSessionView(controller: controller));

    expect(find.byType(SessionErrorState), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byType(MessageComposer), findsNothing);
  });

  testWidgets('Retry of a failure that fills the screen opens again', (tester) async {
    final controller = previewOf(connection: _failed);
    await show(tester, AgentSessionView(controller: controller));

    await tester.tap(find.text('Retry'));
    await tester.pump();

    expect(find.byType(SessionErrorState), findsNothing);
    expect(find.byType(MessageComposer), findsOneWidget);
  });

  for (final (moment, isLostFirst) in [('before it', true), ('after it', false)]) {
    testWidgets('a failure that fills the screen keeps its words with the network lost $moment', (
      tester,
    ) async {
      final device = FakeDeviceSignals();
      deviceSignals = () => device;
      addTearDown(() => deviceSignals = NoopDeviceSignals.new);
      final controller = AgentSessionController.create(
        createSession: () async => throw const RouterException(503, 'agent unavailable'),
      );
      addTearDown(controller.dispose);

      if (isLostFirst) device.say(const NetworkLost('wifi'));
      await show(tester, AgentSessionView(controller: controller));
      device.say(const NetworkLost('wifi'));
      await tester.pump();

      expect(find.textContaining('agent unavailable'), findsOneWidget);
      expect(find.text("You're offline"), findsNothing);
    });
  }

  testWidgets('connectionFailedBuilder builds the failure that fills the screen', (tester) async {
    final controller = previewOf(
      connection: const SessionConnectionFailed(message: 'No network', isOffline: true),
    );

    await show(
      tester,
      AgentSessionView(
        controller: controller,
        connectionFailedBuilder: (_, props) =>
            Text('${props.failed.message}, offline: ${props.failed.isOffline}'),
      ),
    );

    expect(find.text('No network, offline: true'), findsOneWidget);
    expect(find.byType(MessageComposer), findsNothing);
  });

  testWidgets('connectionFailedBuilder can add to the default view', (tester) async {
    final controller = previewOf(
      connection: const SessionConnectionFailed(message: 'The agent is not available.'),
    );
    await show(
      tester,
      AgentSessionView(
        controller: controller,
        connectionFailedBuilder: (_, props) =>
            Column(children: [const Text('Contact support'), SessionErrorState.fromProps(props)]),
      ),
    );

    expect(find.text('Contact support'), findsOneWidget);
    expect(find.text('The agent is not available.'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pump();

    expect(find.byType(SessionErrorState), findsNothing);
    expect(find.byType(MessageComposer), findsOneWidget);
  });

  testWidgets('errorBuilder builds a failure to open above the composer', (tester) async {
    final controller = previewOf(connection: _failed);

    await show(
      tester,
      AgentSessionView(
        controller: controller,
        errorBuilder: (_, error, _) => Text('Mine: ${error.message}'),
      ),
    );

    expect(find.textContaining('Mine: '), findsOneWidget);
    expect(find.byType(MessageComposer), findsOneWidget);
  });

  testWidgets('what errorBuilder is given to retry opens again', (tester) async {
    final controller = previewOf(connection: _failed);
    await show(
      tester,
      AgentSessionView(
        controller: controller,
        errorBuilder: (_, _, retry) =>
            TextButton(onPressed: retry, child: const Text('Try once more')),
      ),
    );

    await tester.tap(find.text('Try once more'));
    await tester.pump();

    expect(controller.connection.value, const SessionConnectionReady());
    expect(find.text('Try once more'), findsNothing);
  });

  testWidgets('a failure to open with messages on screen can only be retried', (tester) async {
    final controller = previewOf(messages: [asking('m1')], connection: _failed);

    await show(tester, AgentSessionView(controller: controller));

    expect(find.byType(AIStatusBanner), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Dismiss'), findsNothing);
  });

  testWidgets('a question that failed to send can be retried or dismissed', (tester) async {
    final controller = await _askingInVain(tester);

    expect(controller.status.value, isA<ThinkingStatusError>());
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Dismiss'), findsOneWidget);
  });

  testWidgets('Dismiss of the first question brings the suggestions back', (tester) async {
    await _askingInVain(tester);

    await tester.tap(find.text('Dismiss'));
    await tester.pump();

    expect(find.byType(AIStatusBanner), findsNothing);
    expect(find.text('Track my order'), findsOneWidget);
  });

  testWidgets('an answer that failed says why also while the device is offline', (tester) async {
    final controller = AgentSessionController.preview(
      messages: [asking('m1')],
      isOffline: true,
      status: const ThinkingStatusError(message: 'The model is busy.', canRetry: false),
    );
    addTearDown(controller.dispose);

    await show(tester, AgentSessionView(controller: controller));

    expect(find.text('The model is busy.'), findsOneWidget);
  });

  testWidgets('the agent failing to answer can only be dismissed', (tester) async {
    final controller = previewOf(
      messages: [asking('m1')],
      status: const ThinkingStatusError(message: 'provider 500', canRetry: false),
    );

    await show(tester, AgentSessionView(controller: controller));

    expect(find.textContaining('provider 500'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Dismiss'), findsOneWidget);
  });

  testWidgets('an existing conversation whose socket fails shows only the failure', (tester) async {
    final (:router, :agents) = await startRouterFor(tester);
    router.refuseSockets = true;
    final controller = await openingController(
      tester,
      () => agents.sessions.attach('s9', start: false),
    );
    await show(tester, AgentSessionView(controller: controller));

    await pumpUntil(tester, () => controller.connection.value is SessionConnectionFailed);
    await tester.pump();

    expect(find.byType(SessionErrorState), findsOneWidget);
    expect(find.byType(MessageComposer), findsNothing);
  });

  testWidgets('a session that stopped shows its banner above the composer', (tester) async {
    final (:router, :agents) = await startRouterFor(tester);
    final controller = await openController(tester, agents);
    await show(tester, AgentSessionView(controller: controller));

    await stopSocketFor(tester, controller, router);

    expect(find.byType(SessionErrorState), findsNothing);
    expect(
      tester.getRect(find.byType(AIStatusBanner)).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(MessageComposer)).top),
    );
  });

  testWidgets('Retry of a session that stopped takes its banner away', (tester) async {
    final (:router, :agents) = await startRouterFor(tester);
    final controller = await openController(tester, agents);
    await show(tester, AgentSessionView(controller: controller));
    await stopSocketFor(tester, controller, router);

    // The new session's socket needs the real clock, which a tap would leave.
    await tester.runAsync(controller.retry);
    await tester.pump();

    expect(find.byType(AIStatusBanner), findsNothing);
  });

  testWidgets('a session that stopped offers Retry even once the agent failed to answer', (
    tester,
  ) async {
    final (:router, :agents) = await startRouterFor(tester);
    final controller = await openController(tester, agents);
    await show(tester, AgentSessionView(controller: controller));
    await tester.runAsync(
      () async => router.latestSocket.send({'type': 'error', 'context': 'llm', 'error': '500'}),
    );
    await pumpUntil(tester, () => controller.status.value is ThinkingStatusError);

    await stopSocketFor(tester, controller, router);

    expect(find.text('Retry'), findsOneWidget);
  });
}

const _failed = SessionConnectionFailed(
  message: 'agent unavailable',
  cause: RouterException(503, 'agent unavailable'),
);

// A conversation on screen whose first question failed to send.
Future<AgentSessionController> _askingInVain(WidgetTester tester) async {
  final controller = previewOf(
    onSend: (_) async => throw const RouterException(500, 'something went wrong'),
  );
  await show(
    tester,
    AgentSessionView(controller: controller, suggestions: const ['Track my order']),
  );
  await controller.createResponse('Where is my order?');
  await tester.pump();
  return controller;
}
