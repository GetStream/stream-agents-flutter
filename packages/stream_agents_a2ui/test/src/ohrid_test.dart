import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import 'a2ui_test_app.dart';

// The Ohrid weekend example an agent is shown when it learns to write A2UI:
// seven messages, one per line, creating the surface `ohrid-weekend` in the
// app's catalog and placing the app's own TripMap, CalendarCheck and PlaceCard
// components, which this package's catalog doesn't have yet.
void main() {
  test('the example has seven messages, one per line', () {
    final lines = _example().trim().split('\n');

    expect(lines, hasLength(7));
    expect(lines.map(jsonDecode), everyElement(isA<Map<String, Object?>>()));
  });

  testWidgets('the first line creates the ohrid-weekend surface', (tester) async {
    final surface = await pumpSurface(tester, messages: [_prefix(lines: 1)], isStreaming: true);

    await surface.apply([
      updateComponents([
        {'id': 'root', 'component': 'Text', 'text': 'Ohrid'},
      ], surfaceId: 'ohrid-weekend'),
    ]);

    expect(find.text('Ohrid'), findsOneWidget);
    expect(surface.errors, isEmpty);
  });

  testWidgets("the example reports only the app's components the catalog doesn't have", (tester) async {
    final surface = await pumpSurface(tester, messages: [_example()]);
    await tester.pump();

    expect({for (final error in surface.errors) error.code}, {A2UIErrorCode.unknownComponentType});
  });

  testWidgets('the second line cut in half shows nothing yet', (tester) async {
    final text = _example();
    final secondLineStart = text.indexOf('\n') + 1;
    final secondLineEnd = text.indexOf('\n', secondLineStart);
    final half = secondLineStart + (secondLineEnd - secondLineStart) ~/ 2;

    final surface = await pumpSurface(tester, messages: [text.substring(0, half)], isStreaming: true);

    expect(find.byType(AIUIEntrance), findsNothing);
    expect(surface.errors, isEmpty);
  });

  testWidgets('the example written a character at a time only grows: what was picked stays, and each problem is '
      'reported once', (tester) async {
    final text = _example();
    final errors = <A2UIError>[];
    final actions = <AIUIAction>[];
    final host = AIUIHost(
      renderers: [A2UIRenderer(onError: (error, _) => errors.add(error))],
      send: (action) async => actions.add(action),
    );
    addTearDown(host.dispose);
    final document = ValueNotifier(_document(''));
    await tester.pumpWidget(
      surfaceApp(
        ValueListenableBuilder(
          valueListenable: document,
          builder: (context, document, _) => AIUIView(host: host, document: document, messageId: 'm1'),
        ),
      ),
    );
    Future<void> write(int end, {bool isStreaming = true}) async {
      document.value = _document(text.substring(0, end), isStreaming: isStreaming);
      host.receive([
        AIMessage(id: 'm1', role: MessageRole.assistant, text: '', parts: [MessagePart.ui(document.value)]),
      ]);
      await tester.pump();
    }

    final formEnd = text.indexOf('\n', text.indexOf('"id":"refine"'));
    for (var end = 0; end <= formEnd; end += 1) {
      await write(end);
    }
    await tester.ensureVisible(find.text('Packed'));
    await tester.tap(find.text('Packed'));
    for (var end = formEnd + 1; end <= text.length; end += 1) {
      await write(end);
    }
    await write(text.length, isStreaming: false);
    await tester.ensureVisible(find.text('Update the plan'));
    await tester.tap(find.text('Update the plan'));
    await tester.pump();

    expect((actions.single.payload['context']! as Map<String, Object?>)['pace'], ['packed']);
    expect(errors, isNotEmpty);
    expect(errors, hasLength(errors.toSet().length));
  });

  testWidgets('the data model holds the pace the first line gives', (tester) async {
    final surface = await pumpSurface(tester, messages: [_example()]);

    await tester.ensureVisible(find.text('Update the plan'));
    await tester.tap(find.text('Update the plan'));
    await tester.pump();

    expect((surface.actions.single.payload['context']! as Map<String, Object?>)['pace'], ['relaxed']);
  });
}

String _example() => File('test/fixtures/ohrid_prompt_example.jsonl').readAsStringSync();

String _prefix({required int lines}) => _example().split('\n').take(lines).join('\n');

AIUIPart _document(String content, {bool isStreaming = true}) {
  return AIUIPart(format: AIUIFormat.a2ui, version: A2UIRenderer.version, isStreaming: isStreaming, content: content);
}
