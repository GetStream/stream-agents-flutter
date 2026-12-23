import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/agent_session_controller.dart';
import 'package:stream_agents_ui/src/state/state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a rating is kept for its reply', () async {
    final controller = _previewWithReply();

    await controller.rate(_reply, AIMessageRating.positive);

    expect(controller.ratingOf('r1'), AIMessageRating.positive);
  });

  test('a rating of null takes the rating of the reply away', () async {
    final controller = _previewWithReply();
    await controller.rate(_reply, AIMessageRating.positive);

    await controller.rate(_reply, null);

    expect(controller.ratingOf('r1'), isNull);
  });

  test('each rating is handed to onRate', () async {
    final rated = <(String, AIMessageRating?)>[];
    final controller = _previewWithReply(
      onRate: (reply, rating) async => rated.add((reply.id, rating)),
    );

    await controller.rate(_reply, AIMessageRating.positive);
    await controller.rate(_reply, null);

    expect(rated, [('r1', AIMessageRating.positive), ('r1', null)]);
  });
}

final _reply = AIMessage(id: 'r1', role: MessageRole.assistant, text: 'It arrives tomorrow.');

AgentSessionController _previewWithReply({
  Future<void> Function(AIMessage reply, AIMessageRating? rating)? onRate,
}) {
  final controller = AgentSessionController.preview(messages: [_reply], onRate: onRate);
  addTearDown(controller.dispose);
  return controller;
}
