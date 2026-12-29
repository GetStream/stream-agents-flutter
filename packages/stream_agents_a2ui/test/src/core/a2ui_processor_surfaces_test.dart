import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

void main() {
  testWidgets("a reply's surfaces show in the order they were created", (tester) async {
    await pumpSurface(tester, messages: [textSurface('b', 'Struga'), textSurface('a', 'Ohrid')]);

    expect(tester.getTopLeft(find.text('Struga')).dy, lessThan(tester.getTopLeft(find.text('Ohrid')).dy));
  });

  testWidgets('a deleteSurface message removes the surface', (tester) async {
    final surface = await pumpSurface(tester, messages: [textSurface('plan', 'Ohrid')], isStreaming: true);

    await surface.apply([deleteSurface(surfaceId: 'plan')]);

    expect(find.text('Ohrid'), findsNothing);
  });

  testWidgets('a surface deleted and created again under its id shows the new one', (tester) async {
    final surface = await pumpSurface(tester, messages: [textSurface('plan', 'Ohrid')], isStreaming: true);

    await surface.apply([deleteSurface(surfaceId: 'plan'), textSurface('plan', 'Struga')]);

    expect(find.text('Ohrid'), findsNothing);
    expect(find.text('Struga'), findsOneWidget);
  });

  testWidgets('a surface deleted and created again under its id keeps nothing of the old one', (tester) async {
    final field = [
      {
        'id': 'root',
        'component': 'TextField',
        'label': 'Email',
        'value': {'@path': '/email'},
      },
    ];
    final surface = await pumpSurface(tester, messages: [createSurface(field)], isStreaming: true);
    await tester.enterText(find.byType(EditableText), 'ada@example.com');

    await surface.apply([deleteSurface(), createSurface(field)]);

    expect(find.text('ada@example.com'), findsNothing);
  });
}
