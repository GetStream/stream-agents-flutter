import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

void main() {
  testWidgets('a property bound to the data model is bound', (tester) async {
    final probe = await pumpPlan(tester, {'TextField'});

    expect(probe['email'].isBound('value'), isTrue);
  });

  testWidgets('a literal property is not bound', (tester) async {
    final probe = await pumpPlan(tester, {'Text'});

    expect(probe['title'].isBound('text'), isFalse);
  });

  testWidgets('a write changes the data model path the property is bound to', (tester) async {
    final probe = await pumpPlan(tester, {'TextField'});

    probe['email'].write('value', 'other@example.com');
    await tester.pump();

    expect(find.text('other@example.com'), findsOneWidget);
  });

  testWidgets("a write does nothing for a property that isn't bound", (tester) async {
    final probe = await pumpPlan(tester, {'Text'});

    probe['title'].write('text', 'Something else');
    await tester.pump();

    expect(find.text('A weekend in Ohrid'), findsOneWidget);
  });

  testWidgets("a write to a path that can't be written is reported", (tester) async {
    final surface = await pumpSurface(
      tester,
      components: [
        {
          'id': 'root',
          'component': 'TextField',
          'label': 'First name',
          'value': {'@path': '/name/first'},
        },
      ],
      data: {'name': 'Ana'},
    );

    await tester.enterText(find.byType(EditableText), 'Ana');
    await tester.pump();

    expect(surface.errors.single.code, A2UIErrorCode.dataError);
  });
}
