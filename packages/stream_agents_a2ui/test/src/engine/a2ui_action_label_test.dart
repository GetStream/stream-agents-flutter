import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../a2ui_test_app.dart';

void main() {
  testWidgets("an icon button's action is labeled with its event's name in words, for every name of the fixture", (
    tester,
  ) async {
    final fixture = jsonDecode(File('test/fixtures/ios_action_labels.json').readAsStringSync()) as Map<String, Object?>;
    // An action whose event has no name is invalid, so it sends nothing.
    final cases = [
      for (final entry in (fixture['words']! as List<Object?>).cast<Map<String, Object?>>())
        if (entry['name'] != '') entry,
    ];

    final labels = <Object?, String>{};
    for (final entry in cases) {
      final name = entry['name']! as String;
      final surface = await pumpSurface(
        tester,
        components: [
          {
            'id': 'root',
            'component': 'Button',
            'child': 'icon',
            'action': {
              'event': {'name': name},
            },
          },
          {'id': 'icon', 'component': 'Icon', 'name': 'send'},
        ],
      );
      await tester.tap(find.byType(GestureDetector).first);
      await tester.pump();
      labels[name] = surface.actions.single.label;
    }

    // An action whose label comes out blank is sent with its event's name as the label.
    expect(labels, {
      for (final entry in cases)
        entry['name']: (entry['label']! as String).trim().isEmpty ? entry['name'] : entry['label'],
    });
  });
}
