import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

// A reply whose messages change, rather than grow, starts its surfaces again.
void main() {
  testWidgets("a reply whose messages change removes the surfaces they don't create", (tester) async {
    final host = testHost();
    await showReplies(tester, host, {
      'm': a2uiReply([_titled('a', 'Ohrid')]),
    });

    await showReplies(tester, host, {
      'm': a2uiReply([_titled('b', 'Struga')]),
    });

    expect(find.text('Ohrid'), findsNothing);
    expect(find.text('Struga'), findsOneWidget);
  });

  testWidgets('a reply whose messages change creates its surfaces again', (tester) async {
    final errors = <A2UIError>[];
    final host = testHost(errors: errors);
    await showReplies(tester, host, {
      'm': a2uiReply([_titled('a', 'Ohrid')]),
    });

    await showReplies(tester, host, {
      'm': a2uiReply([_titled('a', 'Struga')]),
    });

    expect(find.text('Struga'), findsOneWidget);
    expect(errors, isEmpty);
  });
}

String _titled(String surfaceId, String title) => createSurface([
  {'id': 'root', 'component': 'Text', 'text': title},
], surfaceId: surfaceId);
