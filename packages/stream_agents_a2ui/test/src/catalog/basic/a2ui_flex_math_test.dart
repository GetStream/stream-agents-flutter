import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../a2ui_test_app.dart';
import 'a2ui_layout_test_support.dart';

// A row lays its children out as the reference does for the same lengths
// (`test/fixtures/ios_a2ui_flex.json`): the lengths it gives them and where it
// places them.
void main() {
  final fixture = jsonDecode(File('test/fixtures/ios_a2ui_flex.json').readAsStringSync()) as Map<String, Object?>;

  test('the fixture has the slot and offset cases', () {
    expect([(fixture['slots']! as List).length, (fixture['offsets']! as List).length], [12, 12]);
  });

  for (final raw in fixture['slots']! as List<Object?>) {
    final example = raw! as Map<String, Object?>;
    // A row's children are always 8 apart.
    if (example['spacing'] != 8) continue;
    testWidgets("the free space is shared as the reference shares it, in case ${example['name']}", (tester) async {
      final natural = _doubles(example['natural']);
      final weights = _doubles(example['weights']);
      final boxes = [
        for (var index = 0; index < natural.length; index += 1)
          box('b$index', width: natural[index], height: natural[index], least: 0, weight: weights[index]),
      ];
      final available = (example['available'] as num?)?.toDouble();
      // A column in a chat has no height, so it is the flex without a length.
      await pumpSurface(
        tester,
        components: available == null ? inColumn(boxes) : _row(boxes),
        catalog: boxCatalog,
        width: available ?? 400,
      );

      final rects = [for (var index = 0; index < natural.length; index += 1) boxRect(tester, 'b$index')];
      expect(
        [
          for (final rect in rects)
            if (available == null) rect.height else rect.width,
        ],
        _closeTo(_doubles(example['slots'])),
      );
    });
  }

  for (final raw in fixture['offsets']! as List<Object?>) {
    final example = raw! as Map<String, Object?>;
    // Justify stretch gives each child a share of the free space, so it never
    // has the free space this case places children in.
    if (example['justify'] == 'stretch') continue;
    testWidgets("the children are placed where the reference places them, in case ${example['name']}", (tester) async {
      final lengths = _doubles(example['lengths']);
      await pumpSurface(
        tester,
        components: _row([
          for (var index = 0; index < lengths.length; index += 1) box('b$index', width: lengths[index]),
        ], justify: example['justify']! as String),
        catalog: boxCatalog,
        width: (example['length']! as num).toDouble(),
      );

      expect(
        [for (var index = 0; index < lengths.length; index += 1) boxRect(tester, 'b$index').left],
        _closeTo(_doubles(example['offsets'])),
      );
    });
  }

  testWidgets('equal huge weights share the free space equally', (tester) async {
    await _pumpRow(tester, [box('a', weight: 1e308), box('b', weight: 1e308)], width: 300);

    expect([boxRect(tester, 'a').width, boxRect(tester, 'b').width], _closeTo([(300 - 8) / 2, (300 - 8) / 2]));
  });

  testWidgets('a child that cannot be shorter keeps its length when the children do not fit', (tester) async {
    await _pumpRow(tester, [box('a', width: 24), box('b', width: 500, least: 50)], width: 300);

    expect(boxRect(tester, 'a').width, 24);
  });

  testWidgets('a child that can be shorter takes what the others leave when the children do not fit', (tester) async {
    await _pumpRow(tester, [box('a', width: 24), box('b', width: 500, least: 50)], width: 300);

    expect(boxRect(tester, 'b').width, 300 - 24 - 8);
  });

  testWidgets('children that can be shorter give in proportion to how much they can give', (tester) async {
    // 100 too long: the first can give 100 and the second 300, so they give a
    // quarter and three quarters of it.
    await _pumpRow(tester, [box('a', width: 200, least: 100), box('b', width: 400, least: 100)], width: 508);

    expect([boxRect(tester, 'a').width, boxRect(tester, 'b').width], _closeTo([200 - 25, 400 - 75]));
  });

  testWidgets('children that cannot be shorter keep their lengths though they do not fit', (tester) async {
    await _pumpRow(tester, [box('a', width: 200), box('b', width: 200)], width: 300);

    expect([boxRect(tester, 'a').width, boxRect(tester, 'b').width], _closeTo([200, 200]));
  });
}

// A root row of [children].
List<Map<String, Object?>> _row(List<Map<String, Object?>> children, {String? justify}) => [
  {
    'id': 'root',
    'component': 'Row',
    'children': [for (final child in children) child['id']],
    'justify': ?justify,
  },
  ...children,
];

Future<void> _pumpRow(WidgetTester tester, List<Map<String, Object?>> children, {required double width}) {
  return pumpSurface(tester, components: _row(children), catalog: boxCatalog, width: width);
}

List<double> _doubles(Object? list) => [for (final item in list! as List<Object?>) (item! as num).toDouble()];

Matcher _closeTo(List<double> expected) => pairwiseCompare<double, double>(
  expected,
  (expected, actual) => (expected - actual).abs() < 1e-9,
  'within 1e-9 of',
);
