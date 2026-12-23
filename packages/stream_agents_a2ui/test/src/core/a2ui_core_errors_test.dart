import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';

import '../a2ui_test_app.dart';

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
}
