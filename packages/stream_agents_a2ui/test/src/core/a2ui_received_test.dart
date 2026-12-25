import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

// A shown reply follows what its host receives, though nothing builds its view
// again.
void main() {
  testWidgets('a root component that arrives shows', (tester) async {
    await _receive(tester, [createSurface(const [])], [updateComponents(_text('Ohrid'))]);

    expect(find.text('Ohrid'), findsOneWidget);
  });

  testWidgets('a root replaced by a component of another type shows the new one', (tester) async {
    await _receive(
      tester,
      [createSurface(planComponents, data: planData)],
      [updateComponents(_text('Replaced'))],
    );

    expect(find.text('Replaced'), findsOneWidget);
    expect(find.text('A weekend in Ohrid'), findsNothing);
  });

  testWidgets('a surface deleted and created again under its id shows the new one', (tester) async {
    await _receive(tester, [createSurface(_text('Ohrid'))], [deleteSurface(), createSurface(_text('Struga'))]);

    expect(find.text('Ohrid'), findsNothing);
    expect(find.text('Struga'), findsOneWidget);
  });

  testWidgets('a surface that grows past the component limit is hidden', (tester) async {
    await _receive(tester, [createSurface(_text('Ohrid'))], [updateComponents(listing(5000))]);

    expect(find.byType(Text), findsNothing);
  });

  testWidgets('a surface that comes back under the component limit shows', (tester) async {
    await _receive(tester, [createSurface(listing(5000))], [updateComponents(_text('Ohrid'))]);

    expect(find.text('Ohrid'), findsOneWidget);
  });
}

// Shows a reply of [shown], then has its host receive it with [added], without
// building its view again.
Future<void> _receive(WidgetTester tester, List<String> shown, List<String> added) async {
  final host = testHost(errors: <A2UIError>[]);
  await showDocuments(tester, host, {'m': a2uiDocument(shown, isStreaming: true)});
  host.receive([
    replyMessage('m', a2uiDocument([...shown, ...added], isStreaming: true)),
  ]);
  await tester.pump();
}

List<Map<String, Object?>> _text(String text) => [
  {'id': 'root', 'component': 'Text', 'text': text},
];
