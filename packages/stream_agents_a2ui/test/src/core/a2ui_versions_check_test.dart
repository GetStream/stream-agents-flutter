import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';

import '../a2ui_test_app.dart';

void main() {
  for (final version in ['1', '1.0.0', 'v1', 'v1.0']) {
    testWidgets('a message of version $version is read as 1.0', (tester) async {
      final surface = await pumpSurface(tester, messages: [_withVersion(createSurface(_title), version)]);

      expect(find.text('Ohrid'), findsOneWidget);
      expect(surface.errors, isEmpty);
    });
  }

  testWidgets('a message whose version is rewritten keeps the rest of it', (tester) async {
    await pumpSurface(
      tester,
      messages: [
        createSurface(_title),
        createSurface([
          {'id': 'root', 'component': 'Text', 'text': 'Kept'},
        ], surfaceId: 'other'),
        _withVersion(deleteSurface(), 'v1.0'),
      ],
    );

    expect(find.text('Ohrid'), findsNothing);
    expect(find.text('Kept'), findsOneWidget);
  });

  testWidgets('a message with no version is reported at the path /version', (tester) async {
    final surface = await pumpSurface(tester, messages: [_message(version: null)]);

    expect(surface.errors.single.path, '/version');
  });

  testWidgets('a message with no version is reported as VALIDATION_FAILED', (tester) async {
    final surface = await pumpSurface(tester, messages: [_message(version: null)]);

    expect(surface.errors.single.code, A2UIErrorCode.validationFailed);
  });

  testWidgets('the report of a message with no version names the version read', (tester) async {
    final surface = await pumpSurface(tester, messages: [_message(version: null)]);

    expect(surface.errors.single.message, contains('"version": "1.0"'));
  });

  testWidgets('the report of a message of version v0.9 names it', (tester) async {
    final surface = await pumpSurface(tester, messages: [_message(version: 'v0.9')]);

    expect(surface.errors.single.message, contains("'v0.9'"));
  });

  testWidgets('the report of a message of another version names the version read', (tester) async {
    final surface = await pumpSurface(tester, messages: [_message(version: 'v0.9')]);

    expect(surface.errors.single.message, contains('reads A2UI 1.0'));
  });

  testWidgets('a message with two message keys is reported for the whole message', (tester) async {
    final surface = await pumpSurface(tester, messages: [_twoKeys]);

    expect(surface.errors.single.path, '');
  });

  testWidgets('a message of another version is reported at the path /version', (tester) async {
    final surface = await pumpSurface(tester, messages: [_message(version: '2.0')]);

    expect(surface.errors.single.path, '/version');
  });

  testWidgets('a version written as a number is reported', (tester) async {
    final surface = await pumpSurface(tester, messages: [_message(version: 1)]);

    expect(surface.errors.single.message, contains("version '1'"));
  });

  testWidgets('a version spelled in capitals is reported, and its message not applied', (tester) async {
    final surface = await pumpSurface(tester, messages: [_withVersion(createSurface(_title), 'V1.0')]);

    expect(surface.errors.single.path, '/version');
    expect(find.text('Ohrid'), findsNothing);
  });

  for (final key in ['beginRendering', 'surfaceUpdate', 'dataModelUpdate']) {
    testWidgets('$key, from an earlier version of A2UI, is reported as not supported in 1.0', (tester) async {
      final surface = await pumpSurface(
        tester,
        messages: [
          jsonEncode({
            'version': '1.0',
            key: {'surfaceId': 'plan'},
          }),
        ],
      );

      expect(surface.errors.single.message, "The action '$key' is not supported in protocol version 1.0.");
    });
  }

  testWidgets('the report of a message with two message keys names them', (tester) async {
    final surface = await pumpSurface(tester, messages: [_twoKeys]);

    expect(surface.errors.single.message, contains('createSurface, deleteSurface'));
  });

  testWidgets('the report of a message with no message key names its keys', (tester) async {
    final surface = await pumpSurface(
      tester,
      messages: [
        jsonEncode({'version': '1.0', 'other': 1}),
      ],
    );

    expect(surface.errors.single.message, 'Unknown A2UI message type. Keys: other, version');
  });

  testWidgets("a message whose message key doesn't hold an object is reported at that key", (tester) async {
    final surface = await pumpSurface(
      tester,
      messages: [
        jsonEncode({'version': '1.0', 'deleteSurface': 'plan'}),
      ],
    );

    expect(surface.errors.single.path, '/deleteSurface');
  });

  testWidgets('a message reported for its version names the surface it names', (tester) async {
    final surface = await pumpSurface(tester, messages: [_message(version: 'v0.9')]);

    expect(surface.errors.single.surfaceId, 'plan');
  });

  testWidgets('a message reported for its version that names no surface names none', (tester) async {
    final surface = await pumpSurface(
      tester,
      messages: [
        jsonEncode({'version': 'v0.9', 'other': 1}),
      ],
    );

    expect(surface.errors.single.surfaceId, isNull);
  });

  testWidgets('the version is checked before the message keys', (tester) async {
    final surface = await pumpSurface(
      tester,
      messages: [
        jsonEncode({
          'version': 'v0.8',
          'beginRendering': {'surfaceId': 'plan'},
        }),
      ],
    );

    expect(surface.errors.single.path, '/version');
  });
}

const _title = [
  {'id': 'root', 'component': 'Text', 'text': 'Ohrid'},
];

final _twoKeys = jsonEncode({
  'version': '1.0',
  'createSurface': {'surfaceId': 'plan'},
  'deleteSurface': {'surfaceId': 'plan'},
});

String _message({required Object? version}) => jsonEncode({
  'version': ?version,
  'deleteSurface': {'surfaceId': 'plan'},
});

String _withVersion(String message, Object version) {
  return jsonEncode({...jsonDecode(message) as Map<String, Object?>, 'version': version});
}
