import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'a2ui_test_app.dart';

// The refine form of the Ohrid weekend example an agent is shown when it
// learns to write A2UI: a pace to pick one of, interests to pick several of,
// and a button that sends both to the agent.
void main() {
  testWidgets("the form's pickers draw their options as chips", (tester) async {
    await _pumpOhrid(tester);

    final chips = [
      for (final option in ['Relaxed', 'Packed', 'History', 'Food', 'Nature', 'Swimming'])
        find.ancestor(of: find.text(option), matching: find.byWidgetPredicate(_isChip)),
    ];
    expect(chips, everyElement(findsOneWidget));
  });

  testWidgets('picking a pace and an interest and updating sends both', (tester) async {
    final surface = await _pumpOhrid(tester);

    for (final option in ['Packed', 'Food', 'Update the plan']) {
      await tester.ensureVisible(find.text(option));
      await tester.tap(find.text(option));
      await tester.pump();
    }

    final action = surface.actions.single;
    expect((name: action.name, label: action.label), (name: 'update_plan', label: 'Update the plan'));
    expect(action.payload, {
      'surfaceId': 'ohrid-weekend',
      'sourceComponentId': 'update',
      'context': {
        'pace': ['packed'],
        'interests': ['food'],
      },
      'userMessage': 'Update the plan',
    });
  });
}

bool _isChip(Widget widget) {
  return widget is DecoratedBox &&
      widget.decoration is ShapeDecoration &&
      (widget.decoration as ShapeDecoration).shape is StadiumBorder;
}

Future<TestSurface> _pumpOhrid(WidgetTester tester) {
  return pumpSurface(tester, messages: [File('test/fixtures/ohrid_prompt_example.jsonl').readAsStringSync()]);
}
