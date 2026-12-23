import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import '../support/turn_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('a preview starts with the messages it is given', () {
    final controller = _disposed(
      AgentSessionController.preview(messages: [asking('m1'), reply('m2')]),
    );

    expect([for (final message in controller.messages.value) message.id], ['m1', 'm2']);
  });

  test('a preview starts with the tool calls it is given and when they began', () {
    final startedAt = DateTime.utc(2026, 12, 23);
    final call = AIToolCallPart(id: 'c1', name: 'search_docs', startedAt: startedAt);

    final controller = _disposed(AgentSessionController.preview(activeToolCalls: [call]));

    expect(controller.activeToolCalls.value, [call]);
    expect(controller.toolCallStartTimes.value, {'c1': startedAt});
  });

  test('a preview of a failure for want of a network is offline', () {
    final controller = _disposed(
      AgentSessionController.preview(
        connection: const SessionConnectionFailed(message: 'No network', isOffline: true),
      ),
    );

    expect(controller.isOffline.value, isTrue);
  });

  test('a preview made busy starts with its composer on stop', () {
    final controller = _disposed(
      AgentSessionController.preview(status: const ThinkingStatusStreaming()),
    );

    expect(controller.composer.isGenerating, isTrue);
  });

  test('a preview answers a UI action as a question', () async {
    final controller = _disposed(
      AgentSessionController.preview(onSend: (text) async => 'Echo: $text'),
    );

    await controller.createResponse('Select Tokyo', uiAction: const {'name': 'select'});

    expect(controller.messages.value.last.text, 'Echo: Select Tokyo');
  });
}

AgentSessionController _disposed(AgentSessionController controller) {
  addTearDown(controller.dispose);
  return controller;
}
