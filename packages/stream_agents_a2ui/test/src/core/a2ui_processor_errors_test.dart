import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

void main() {
  testWidgets('the same problem twice is reported once', (tester) async {
    final surface = await pumpSurface(tester, messages: [_updateMissing('missing'), _updateMissing('missing')]);

    expect(surface.errors, hasLength(1));
  });

  testWidgets('two different problems are both reported', (tester) async {
    final surface = await pumpSurface(tester, messages: [_updateMissing('missing'), _updateMissing('other')]);

    expect(surface.errors, hasLength(2));
  });

  testWidgets("a problem is reported again once the reply's messages change rather than grow", (tester) async {
    final errors = <A2UIError>[];
    final host = testHost(errors: errors);
    await showDocuments(tester, host, {
      'm': a2uiDocument([createSurface(const [], surfaceId: 'a'), _updateMissing('missing')], isStreaming: true),
    });

    await showDocuments(tester, host, {
      'm': a2uiDocument([createSurface(const [], surfaceId: 'b'), _updateMissing('missing')], isStreaming: true),
    });

    expect(errors, hasLength(2));
  });

  testWidgets("a component's problem isn't reported while the reply's messages are applied", (tester) async {
    final errors = <A2UIError>[];
    final host = testHost(errors: errors);
    await showDocuments(tester, host, {
      'm': a2uiDocument([createSurface(const [])], isStreaming: true),
    });

    host.receive([
      replyMessage('m', a2uiDocument([createSurface(const []), _tripMap], isStreaming: true)),
    ]);

    expect(errors, isEmpty);
  });

  testWidgets("a component's problem is reported soon after the reply's messages are applied", (tester) async {
    final surface = await pumpSurface(tester, messages: [createSurface(const []), _tripMap]);

    expect(surface.errors.single.code, A2UIErrorCode.unknownComponentType);
  });

  testWidgets("a component's problem names its surface", (tester) async {
    final surface = await pumpSurface(tester, messages: [createSurface(const []), _tripMap]);

    expect(surface.errors.single.surfaceId, 's');
  });

  testWidgets("a component's problem found after the reply is removed isn't reported", (tester) async {
    final errors = <A2UIError>[];
    final host = testHost(errors: errors);
    await showDocuments(tester, host, {
      'm': a2uiDocument([createSurface(const [])], isStreaming: true),
    });

    host
      ..receive([
        replyMessage('m', a2uiDocument([createSurface(const []), _tripMap], isStreaming: true)),
      ])
      ..receive([]);
    await tester.pump();

    expect(errors, isEmpty);
  });

  testWidgets("a component's problem found before the reply's messages change isn't reported", (tester) async {
    final errors = <A2UIError>[];
    final host = testHost(errors: errors);
    await showDocuments(tester, host, {
      'm': a2uiDocument([createSurface(const [])], isStreaming: true),
    });

    host
      ..receive([
        replyMessage('m', a2uiDocument([createSurface(const []), _tripMap], isStreaming: true)),
      ])
      ..receive([
        replyMessage('m', a2uiDocument([createSurface(const [], surfaceId: 'other')], isStreaming: true)),
      ]);
    await tester.pump();

    expect(errors, isEmpty);
  });

  testWidgets('a component that holds itself is a recursion problem', (tester) async {
    final surface = await pumpSurface(
      tester,
      components: [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['root'],
        },
      ],
    );

    expect(surface.errors.map((error) => error.code), contains(A2UIErrorCode.recursionLimitExceeded));
  });

  testWidgets('components that hold each other are a recursion problem', (tester) async {
    final surface = await pumpSurface(
      tester,
      components: [
        {
          'id': 'root',
          'component': 'Column',
          'children': ['card'],
        },
        {'id': 'card', 'component': 'Card', 'child': 'root'},
      ],
    );

    expect(surface.errors.map((error) => error.code), contains(A2UIErrorCode.recursionLimitExceeded));
  });
}

final _tripMap = updateComponents([
  {'id': 'root', 'component': 'TripMap'},
]);

String _updateMissing(String surfaceId) => updateData('/title', 'Ohrid', surfaceId: surfaceId);
