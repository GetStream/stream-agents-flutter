import 'package:flutter_test/flutter_test.dart';
import 'package:stream_core_flutter/core.dart';

import '../../a2ui_test_app.dart';
import 'a2ui_layout_test_support.dart';

// A child that fills the width it is given, such as a text field, shares the
// free space of a row with a width as if its weight were 1.
void main() {
  testWidgets('a text beside a field keeps its own width', (tester) async {
    await pumpSurface(tester, components: _row([_text('Who'), _field('name')]));

    expect(tester.getSize(find.text('Who')).width, lessThan(100));
  });

  testWidgets('a field beside a text longer than the row keeps an equal share of it', (tester) async {
    await pumpSurface(
      tester,
      components: _row([
        _text('A caption long enough to fill the whole row on its own, and then some more words'),
        _field('name'),
      ]),
    );

    expect(tester.getSize(find.byType(StreamTextInput)).width, 196);
  });

  testWidgets('two fields without weights share the row equally', (tester) async {
    await pumpSurface(tester, components: _row([_field('first'), _field('last')]));

    final widths = tester
        .widgetList(find.byType(StreamTextInput))
        .map((field) => tester.getSize(find.byWidget(field)).width);
    expect(widths, [196, 196]);
  });

  testWidgets('a field without a weight shares the row with a weighted one as if its weight were 1', (tester) async {
    await pumpSurface(tester, components: _row([_field('first'), _field('last', weight: 2)]));

    final widths = [
      for (final field in tester.widgetList(find.byType(StreamTextInput))) tester.getSize(find.byWidget(field)).width,
    ];
    expect(widths.last, closeTo(widths.first * 2, 0.01));
  });

  testWidgets('a child that fills its width takes no free space of a column with a height', (tester) async {
    await _pumpColumnWithHeight(tester, [box('field', height: 20, fills: true), box('next', height: 20)]);

    expect(boxRect(tester, 'next').top - boxRect(tester, 'field').top, 28);
  });

  testWidgets('a child of a column with a height keeps its height beside one that fills its width', (tester) async {
    await _pumpColumnWithHeight(tester, [
      box('weighted', weight: 1),
      box('field', height: 20, fills: true),
      box('tall', height: 150),
    ]);

    expect(boxRect(tester, 'tall').height, 150);
  });

  testWidgets('a field in a column is as wide as the column', (tester) async {
    await pumpSurface(tester, components: inColumn([_field('name')]));

    expect(tester.getSize(find.byType(StreamTextInput)).width, 400);
  });
}

List<Map<String, Object?>> _row(List<Map<String, Object?>> children) {
  return [
    {
      'id': 'root',
      'component': 'Row',
      'children': [for (final child in children) child['id']],
    },
    ...children,
  ];
}

Map<String, Object?> _text(String text) => {'id': 'caption', 'component': 'Text', 'text': text};

Map<String, Object?> _field(String id, {double? weight}) {
  return {
    'id': id,
    'component': 'TextField',
    'label': id,
    'value': {'@path': '/$id'},
    'weight': ?weight,
  };
}

// Shows a column of [children] 300 high: a row stretches it to the height of
// the box beside it.
Future<void> _pumpColumnWithHeight(WidgetTester tester, List<Map<String, Object?>> children) {
  return pumpSurface(
    tester,
    components: [
      {
        'id': 'root',
        'component': 'Row',
        'children': ['beside', 'column'],
      },
      box('beside', width: 10, height: 300),
      {
        'id': 'column',
        'component': 'Column',
        'children': [for (final child in children) child['id']],
      },
      ...children,
    ],
    catalog: boxCatalog,
  );
}
