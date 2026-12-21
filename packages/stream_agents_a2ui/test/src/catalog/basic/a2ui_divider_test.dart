import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../a2ui_test_app.dart';
import 'a2ui_layout_test_support.dart';

void main() {
  testWidgets('a divider is a line 1 high across the width it is given', (tester) async {
    await _pumpDivider(tester);

    expect(tester.getSize(_line()), const Size(300, 1));
  });

  testWidgets('a divider is horizontal without an axis', (tester) async {
    await _pumpDivider(tester, axis: null);

    expect(tester.getSize(_line()).height, 1);
  });

  testWidgets('a divider is in the border color', (tester) async {
    await _pumpDivider(tester);

    expect(tester.widget<ColoredBox>(_line()).color, lightColors.borderDefault);
  });

  testWidgets('a vertical divider is 1 wide, down the height of the row around it', (tester) async {
    await _pumpDividerInRow(tester, axis: 'vertical');

    expect(tester.getSize(_line()), const Size(1, 24));
  });

  testWidgets('a divider whose axis is bound is drawn along the bound axis', (tester) async {
    await _pumpDividerInRow(tester, axis: {'@path': '/axis'}, data: {'axis': 'vertical'});

    expect(tester.getSize(_line()).width, 1);
  });

  testWidgets('a divider follows a change to its axis', (tester) async {
    final surface = await _pumpDividerInRow(tester, axis: 'horizontal');

    await surface.apply([
      updateComponents([
        {'id': 'divider', 'component': 'Divider', 'axis': 'vertical'},
      ]),
    ]);

    expect(tester.getSize(_line()).width, 1);
  });
}

// The line a divider draws, in the border color.
Finder _line() => find.byWidgetPredicate((widget) => widget is ColoredBox && widget.color == lightColors.borderDefault);

// Shows a root divider along [axis] in a surface 300 wide.
Future<TestSurface> _pumpDivider(WidgetTester tester, {String? axis = 'horizontal'}) {
  return pumpSurface(
    tester,
    components: [
      {'id': 'root', 'component': 'Divider', 'axis': ?axis},
    ],
    width: 300,
  );
}

// Shows a divider along [axis] after an icon image in a root row 300 wide.
Future<TestSurface> _pumpDividerInRow(
  WidgetTester tester, {
  required Object axis,
  Map<String, Object?> data = const {},
}) {
  return pumpSurface(
    tester,
    components: [
      {
        'id': 'root',
        'component': 'Row',
        'children': ['icon', 'divider'],
      },
      iconImage('icon'),
      {'id': 'divider', 'component': 'Divider', 'axis': axis},
    ],
    data: data,
    width: 300,
    mediaUrl: (url) => null,
  );
}
