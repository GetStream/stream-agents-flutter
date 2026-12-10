import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listen_lower_dart_sample/main.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

void main() {
  testWidgets('the message list follows the controller', (tester) async {
    final controller = AgentSessionController.preview(
      messages: [AIMessage(id: 'm1', role: MessageRole.user, text: 'hi')],
      onSend: (text) async => 'echo: $text',
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: MessageList(controller: controller))));
    expect(find.text('1 messages'), findsOneWidget);

    await tester.runAsync(() => controller.send('ping'));
    await tester.pump();

    expect(find.text('3 messages'), findsOneWidget);
    expect(find.text('echo: ping'), findsOneWidget);
  });
}
