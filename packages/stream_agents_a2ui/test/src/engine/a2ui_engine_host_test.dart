import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../a2ui_test_app.dart';
import 'a2ui_reply_test_support.dart';

// The renderer behind the SDK's own AIUIHost, as an app shows it.
void main() {
  testWidgets("a read-only tool's JSON answer shows where the surface binds it", (tester) async {
    final harness = await _pump(tester, [
      {
        'id': 'root',
        'component': 'Text',
        'text': {'@call': 'temperature', 'args': <String, Object?>{}},
      },
    ]);
    await tester.pumpAndSettle();

    expect(find.text('21'), findsOneWidget);
    expect(harness.errors, isEmpty);
  });

  testWidgets("a button's event reaches the host's send, labeled with its text", (tester) async {
    final harness = await _pump(tester, buttonSaying('Book it'));

    await tester.tap(find.text('Book it'));
    await tester.pump();

    expect(harness.sent.single.label, 'Book it');
    expect(harness.sent.single.format, AIUIFormat.a2ui);
  });

  testWidgets("a button's link opens through the host's open", (tester) async {
    final harness = await _pump(tester, [
      {
        'id': 'root',
        'component': 'Button',
        'child': 'label',
        'action': {
          'functionCall': {
            '@call': 'openUrl',
            'args': {'url': 'https://ohrid.example/boat'},
          },
        },
      },
      {'id': 'label', 'component': 'Text', 'text': 'Book a boat'},
    ]);

    await tester.tap(find.text('Book a boat'));
    await tester.pump();

    expect(harness.opened, [Uri.parse('https://ohrid.example/boat')]);
  });
}

final class _Harness {
  final sent = <AIUIAction>[];
  final opened = <Uri>[];
  final errors = <A2UIError>[];
}

Future<_Harness> _pump(WidgetTester tester, List<Map<String, Object?>> components) async {
  final harness = _Harness();
  final host = AIUIHost(
    renderers: [A2UIRenderer(onError: (error, _) => harness.errors.add(error))],
    tools: [AgentTool(name: 'temperature', description: 'The temperature outside.', run: (_) async => '21')],
    readOnlyTools: const {'temperature'},
    send: (action) async => harness.sent.add(action),
    open: harness.opened.add,
  );
  addTearDown(host.dispose);
  final document = a2uiDocument([createSurface(components)]);
  await tester.pumpWidget(
    MaterialApp(
      home: Material(
        child: AIUIView(host: host, document: document, messageId: 'm1'),
      ),
    ),
  );
  return harness;
}
