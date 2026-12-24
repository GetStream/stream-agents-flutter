import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import 'fake_router.dart';

/// Creates a controller that opens what [createSession] makes, closed at the end of the test.
AgentSessionController sessionController(
  Future<AgentSession> Function() createSession, {
  bool startsImmediately = false,
  Future<void> Function(AIMessage reply, AIMessageRating? rating)? onRate,
}) => closedAtTheEnd(
  AgentSessionController.create(
    createSession: createSession,
    startsImmediately: startsImmediately,
    onRate: onRate,
  ),
);

/// Closes and disposes [controller] at the end of the test, and returns it.
AgentSessionController closedAtTheEnd(AgentSessionController controller) {
  addTearDown(() async {
    await controller.close();
    controller.dispose();
  });
  return controller;
}

/// Stops the socket of [controller]'s session for good, with a frame over its limit.
Future<void> stopSocketOf(AgentSessionController controller, FakeTestRouter router) async {
  final session = controller.session!;
  router.latestSocket.sendRaw('a' * (17 << 20));
  await waitUntil(() => session.failure.value != null);
}
