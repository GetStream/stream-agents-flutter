import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

void main() {
  testWidgets('a function call naming a catalog the surface lacks is a missing catalog', (tester) async {
    final surface = await pumpSurface(
      tester,
      components: [
        {
          'id': 'root',
          'component': 'Text',
          'text': {
            '@call': 'not',
            'catalogId': 'https://example.com/other.json',
            'args': {'value': true},
          },
        },
      ],
    );

    expect(surface.errors.single.code, A2UIErrorCode.catalogNotFound);
  });

  testWidgets('a function that fails while it runs is an execution error', (tester) async {
    final errors = <A2UIError>[];
    final host = testHost(errors: errors, open: (_) => throw StateError('no browser'));
    await showReplies(tester, host, {
      'm': a2uiReply([
        createSurface([
          {
            'id': 'root',
            'component': 'Button',
            'child': 'label',
            'action': {
              'functionCall': {
                '@call': 'openUrl',
                'args': {'url': 'https://example.com'},
              },
            },
          },
          {'id': 'label', 'component': 'Text', 'text': 'Open'},
        ]),
      ]),
    });

    await tester.tap(find.text('Open'));
    await tester.pump();

    expect(tester.takeException(), isStateError);
    expect(errors.single.code, A2UIErrorCode.executionError);
  });
}
