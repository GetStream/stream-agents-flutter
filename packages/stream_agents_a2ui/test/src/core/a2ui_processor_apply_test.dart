import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';

import '../a2ui_test_app.dart';

// How a reply's messages are applied to its surfaces.
void main() {
  testWidgets('a createSurface message creates the surface it names', (tester) async {
    await pumpSurface(tester, messages: [_titled('plan')]);

    expect(find.text('plan'), findsOneWidget);
  });

  testWidgets('messages apply in order', (tester) async {
    await pumpSurface(
      tester,
      messages: [
        _titled('plan'),
        deleteSurface(surfaceId: 'plan'),
        _titled('next'),
      ],
    );

    expect(find.text('plan'), findsNothing);
    expect(find.text('next'), findsOneWidget);
  });

  testWidgets("a message that isn't JSON is skipped and the next applied", (tester) async {
    await pumpSurface(tester, messages: ['{curly}', _titled('plan')]);

    expect(find.text('plan'), findsOneWidget);
  });

  testWidgets("a message that isn't JSON is reported as skipped", (tester) async {
    final surface = await pumpSurface(tester, messages: ['{curly}', _titled('plan')]);

    expect(surface.errors.single.message, "A message of the reply's A2UI isn't a JSON object, so it was skipped.");
  });

  testWidgets('each message of a batch applies', (tester) async {
    await pumpSurface(
      tester,
      messages: [
        _batch([jsonDecode(_titled('plan')), jsonDecode(_titled('next'))]),
      ],
    );

    expect(find.text('plan'), findsOneWidget);
    expect(find.text('next'), findsOneWidget);
  });

  testWidgets("a batch item that isn't an object is reported", (tester) async {
    final surface = await pumpSurface(
      tester,
      messages: [
        _batch(['text', jsonDecode(_titled('plan'))]),
      ],
    );

    expect(surface.errors.single.code, A2UIErrorCode.validationFailed);
  });

  testWidgets("each batch item that isn't an object is reported by its place and kind", (tester) async {
    final surface = await pumpSurface(
      tester,
      messages: [
        _batch(['text', 7, null]),
      ],
    );

    expect(surface.errors.map((error) => error.message), [
      "Item 1 of the A2UI batch isn't an object: it is a string.",
      "Item 2 of the A2UI batch isn't an object: it is a number.",
      "Item 3 of the A2UI batch isn't an object: it is null.",
    ]);
  });

  testWidgets("the rest of a batch applies after an item that isn't an object", (tester) async {
    await pumpSurface(
      tester,
      messages: [
        _batch(['text', jsonDecode(_titled('plan'))]),
      ],
    );

    expect(find.text('plan'), findsOneWidget);
  });

  testWidgets('a batch item that is not an object is reported for the whole message', (tester) async {
    final surface = await pumpSurface(
      tester,
      messages: [
        _batch(['text']),
      ],
    );

    expect(surface.errors.single.path, '');
  });

  testWidgets('a message whose version is spelled v1.0 applies', (tester) async {
    await pumpSurface(tester, messages: [_titled('plan', version: 'v1.0')]);

    expect(find.text('plan'), findsOneWidget);
  });

  testWidgets('the messages of a batch with spelled versions apply', (tester) async {
    await pumpSurface(
      tester,
      messages: [
        _batch([jsonDecode(_titled('plan', version: 'v1'))]),
      ],
    );

    expect(find.text('plan'), findsOneWidget);
  });

  testWidgets('a message of version v0.9 is reported at its version', (tester) async {
    final surface = await pumpSurface(tester, messages: [_titled('plan', version: 'v0.9')]);

    expect(surface.errors.single.path, '/version');
  });

  testWidgets('nothing of a message of version v0.9 applies', (tester) async {
    await pumpSurface(tester, messages: [_titled('plan', version: 'v0.9')]);

    expect(find.text('plan'), findsNothing);
  });

  testWidgets("an update for a surface that doesn't exist is an integrity error", (tester) async {
    final surface = await pumpSurface(tester, messages: [updateData('/title', 'Ohrid', surfaceId: 'plan')]);

    expect(surface.errors.single.code, A2UIErrorCode.integrityError);
  });

  testWidgets("an update for a surface that doesn't exist is reported with that surface's id", (tester) async {
    final surface = await pumpSurface(tester, messages: [updateData('/title', 'Ohrid', surfaceId: 'plan')]);

    expect(surface.errors.single.surfaceId, 'plan');
  });

  testWidgets('a second createSurface for the same surface is an integrity error', (tester) async {
    final surface = await pumpSurface(tester, messages: [_titled('plan'), _titled('plan')]);

    expect(surface.errors.single.code, A2UIErrorCode.integrityError);
  });

  testWidgets("a surface naming a catalog the renderer doesn't have is reported", (tester) async {
    final surface = await pumpSurface(tester, messages: [_titled('plan', catalogId: 'unknown')]);

    expect(surface.errors.single.code, A2UIErrorCode.catalogNotFound);
    expect(surface.errors.single.surfaceId, 'plan');
    expect(find.text('plan'), findsNothing);
  });

  testWidgets('a surface naming the basic catalog is created', (tester) async {
    await pumpSurface(tester, messages: [_titled('plan', catalogId: A2UIRenderer.basicCatalogId)]);

    expect(find.text('plan'), findsOneWidget);
  });

  testWidgets('messages keep applying after one that is reported', (tester) async {
    await pumpSurface(
      tester,
      messages: [
        updateData('/title', 'Ohrid', surfaceId: 'missing'),
        _titled('plan'),
      ],
    );

    expect(find.text('plan'), findsOneWidget);
  });

  testWidgets("a surface that names no catalog is drawn from the renderer's catalog", (tester) async {
    await pumpSurface(tester, messages: [_titled('plan', catalogId: null)]);

    expect(find.text('plan'), findsOneWidget);
  });

  testWidgets("a surface whose catalog is null is drawn from the renderer's catalog", (tester) async {
    await pumpSurface(
      tester,
      messages: [
        jsonEncode({
          'version': '1.0',
          'createSurface': {
            'surfaceId': 'plan',
            'catalogId': null,
            'components': [
              {'id': 'root', 'component': 'Text', 'text': 'plan'},
            ],
          },
        }),
      ],
    );

    expect(find.text('plan'), findsOneWidget);
  });

  testWidgets('a message that holds a messages list beside its message key is reported', (tester) async {
    final surface = await pumpSurface(
      tester,
      messages: [
        jsonEncode({
          'version': '1.0',
          'createSurface': {'surfaceId': 'plan', 'catalogId': A2UIRenderer.defaultCatalogId},
          'messages': <Object?>[],
        }),
      ],
    );

    expect(surface.errors.single.code, A2UIErrorCode.validationFailed);
  });

  testWidgets('a malformed function call from the agent is INVALID_FUNCTION_CALL', (tester) async {
    final surface = await pumpSurface(tester, messages: [_callRendererFunctionWithoutCall]);

    expect(surface.errors.single.code, A2UIErrorCode.invalidFunctionCall);
  });

  testWidgets('a malformed function call from the agent names no surface', (tester) async {
    final surface = await pumpSurface(tester, messages: [_callRendererFunctionWithoutCall]);

    expect(surface.errors.single.surfaceId, isNull);
  });
}

final _callRendererFunctionWithoutCall = jsonEncode({
  'version': '1.0',
  'callRendererFunction': {'functionCallId': 'call-1'},
});

// The message that creates surface [surfaceId], whose root shows its id.
String _titled(String surfaceId, {String version = '1.0', String? catalogId = A2UIRenderer.defaultCatalogId}) =>
    jsonEncode({
      'version': version,
      'createSurface': {
        'surfaceId': surfaceId,
        'catalogId': ?catalogId,
        'components': [
          {'id': 'root', 'component': 'Text', 'text': surfaceId},
        ],
      },
    });

String _batch(List<Object?> messages) => jsonEncode({'messages': messages});
