import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

// A surface that would expand to more than 5,000 components, counting a
// component once for each place it shows, or whose components nest more than
// 50 levels below the root, isn't built: a finished reply of it shows nothing.
void main() {
  testWidgets('a surface that fans out past the limit is not shown', (tester) async {
    await _pump(tester, _fanOut(width: 10, depth: 5));

    expect(_shows(tester), isFalse);
  });

  // A component of a type the catalog doesn't have is reported only when the
  // tree is built, so a report of one shows the tree was built.
  testWidgets('a surface created past the limit is not built while it is applied', (tester) async {
    final surface = await _pump(tester, _fanOut(width: 10, depth: 4, leaf: 'Nope'));

    expect(surface.errors.map((error) => error.code), [A2UIErrorCode.recursionLimitExceeded]);
  });

  testWidgets('a surface updated past the limit is not built while it is applied', (tester) async {
    final surface = await _pump(tester, _column(childCount: 1));

    await surface.apply([updateComponents(_fanOut(width: 10, depth: 4, leaf: 'Nope'))]);

    expect(surface.errors.map((error) => error.code), [A2UIErrorCode.recursionLimitExceeded]);
  });

  testWidgets('an update past the limit with the components already there is not built while it is applied', (
    tester,
  ) async {
    final surface = await _pump(tester, [
      {
        'id': 'root',
        'component': 'Column',
        'children': ['n1'],
      },
      {'id': 'n1', 'component': 'Text', 'text': 'x'},
    ]);

    // The root, already there, isn't sent again.
    await surface.apply([
      updateComponents([
        {'id': 'n1', 'component': 'Column', 'children': List.filled(20, 'n2')},
        {'id': 'n2', 'component': 'Column', 'children': List.filled(20, 'n3')},
        {'id': 'n3', 'component': 'Column', 'children': List.filled(20, 'n4')},
        {'id': 'n4', 'component': 'Nope'},
      ]),
    ]);

    expect(surface.errors.map((error) => error.code), [A2UIErrorCode.recursionLimitExceeded]);
  });

  testWidgets('a fan-out under the limit with an unknown type is built and reports the type', (tester) async {
    final surface = await _pump(tester, _fanOut(width: 10, depth: 2, leaf: 'Nope'));

    expect(surface.errors.map((error) => error.code), [A2UIErrorCode.unknownComponentType]);
  });

  testWidgets('a component whose catalog id is not a string is counted without failing', (tester) async {
    final surface = await _pump(tester, _column(childCount: 1));

    await surface.apply([
      updateComponents([
        {
          'id': 'root',
          'component': 'Column',
          'catalogId': 7,
          'children': ['t0'],
        },
      ]),
    ]);

    expect(tester.takeException(), isNull);
  });

  testWidgets('a surface that fans out past the limit is reported', (tester) async {
    final surface = await _pump(tester, _fanOut(width: 10, depth: 5));

    expect(surface.errors.map((error) => error.code), [A2UIErrorCode.recursionLimitExceeded]);
  });

  testWidgets('the report says what multiplies the components', (tester) async {
    final surface = await _pump(tester, _fanOut(width: 10, depth: 5));

    expect(
      surface.errors.single.message,
      "Surface 's' expands to more than 5000 components. "
      'A component listed as a child more than once, or a template inside a template, multiplies the components '
      'under it.',
    );
  });

  testWidgets('the report names the surface', (tester) async {
    final surface = await _pump(tester, _fanOut(width: 10, depth: 5));

    expect(surface.errors.single.surfaceId, 's');
  });

  testWidgets('a surface that expands to exactly 5000 components is shown', (tester) async {
    // The root and one text listed 4,999 times.
    await _pump(tester, _listing(4999));

    expect(_shows(tester), isTrue);
  });

  testWidgets('a surface that expands to 5001 components is not shown', (tester) async {
    // The root and one text listed 5,000 times.
    await _pump(tester, _listing(5000));

    expect(_shows(tester), isFalse);
  });

  testWidgets('distinct components count once each', (tester) async {
    await _pump(tester, _column(childCount: 3));

    expect(find.byType(Text), findsNWidgets(3));
  });

  testWidgets('a template child counts once for each item of its list', (tester) async {
    // The root and 4,999 items.
    await _pump(tester, _template(), data: {'items': _items(4999)});

    expect(_shows(tester), isTrue);
  });

  testWidgets('a template whose list takes the surface past the limit is not shown', (tester) async {
    // The root and 5,000 items.
    await _pump(tester, _template(), data: {'items': _items(5000)});

    expect(_shows(tester), isFalse);
  });

  testWidgets('a surface created with data past the limit is not built while it is applied', (tester) async {
    final surface = await _pump(tester, _template(leaf: 'Nope'), data: {'items': _items(6000)});

    expect(surface.errors.map((error) => error.code), [A2UIErrorCode.recursionLimitExceeded]);
  });

  testWidgets('a template inside a template multiplies the components', (tester) async {
    // 150 rows of 150 cells, both read from the same list.
    await _pump(
      tester,
      [
        {
          'id': 'root',
          'component': 'Column',
          'children': {'componentId': 'row', 'path': '/items'},
        },
        {
          'id': 'row',
          'component': 'Column',
          'children': {'componentId': 'cell', 'path': '/items'},
        },
        {'id': 'cell', 'component': 'Text', 'text': 'x'},
      ],
      data: {'items': _items(150)},
    );

    expect(_shows(tester), isFalse);
  });

  testWidgets("a template inside a template reads its list from the outer template's item", (tester) async {
    // The root, 100 groups and 50 cells in each: 5,101 components.
    await _pump(
      tester,
      [
        {
          'id': 'root',
          'component': 'Column',
          'children': {'componentId': 'group', 'path': '/groups'},
        },
        {
          'id': 'group',
          'component': 'Column',
          'children': {'componentId': 'cell', 'path': 'cells'},
        },
        {'id': 'cell', 'component': 'Text', 'text': 'x'},
      ],
      data: {
        'groups': List.generate(100, (_) => {'cells': _items(50)}),
      },
    );

    expect(_shows(tester), isFalse);
  });

  testWidgets('a data change that takes a template past the limit hides the surface', (tester) async {
    final surface = await _pump(tester, _template(), data: {'items': _items(3)});

    await surface.apply([updateData('/items', _items(6000))]);

    expect(_shows(tester), isFalse);
  });

  testWidgets('a data change that takes a template past the limit is not built while it is applied', (tester) async {
    final surface = await _pump(tester, _template(leaf: 'Nope'));

    await surface.apply([updateData('/items', _items(6000))]);

    expect(surface.errors.map((error) => error.code), [A2UIErrorCode.recursionLimitExceeded]);
  });

  testWidgets('a data change that brings a template under the limit shows the surface again', (tester) async {
    final surface = await _pump(tester, _template(), data: {'items': _items(6000)});

    await surface.apply([updateData('/items', _items(3))]);

    expect(find.byType(Text), findsNWidgets(3));
  });

  testWidgets("a component's write that takes a template past the limit hides the surface", (tester) async {
    final probe = ScopeProbe({'Text'});
    await _pumpWithField(tester, probe);

    probe['count'].write('text', _items(6000));
    await tester.pump();

    expect(find.byType(Text), findsNothing);
  });

  testWidgets("a component's write that takes a template past the limit is reported", (tester) async {
    final probe = ScopeProbe({'Text'});
    final surface = await _pumpWithField(tester, probe);

    probe['count'].write('text', _items(6000));
    await tester.pump();

    expect(surface.errors.map((error) => error.code), [A2UIErrorCode.recursionLimitExceeded]);
  });

  testWidgets('a data change the data model rejects leaves the surface shown', (tester) async {
    final surface = await _pump(tester, _template(), data: {'items': _items(3)});

    await surface.apply([updateData('/items/name/x', 1)]);

    expect(find.byType(Text), findsNWidgets(3));
  });

  testWidgets('a component reached first deep in the tree counts its children everywhere', (tester) async {
    // `fan` shows 9 times, 47 levels down the first time, and expands to
    // 1,111 components each time.
    await _pump(tester, [
      {
        'id': 'root',
        'component': 'Column',
        'children': ['c1', ...List.filled(8, 'fan')],
      },
      for (var level = 1; level <= 46; level += 1)
        {
          'id': 'c$level',
          'component': 'Column',
          'children': [if (level == 46) 'fan' else 'c${level + 1}'],
        },
      {'id': 'fan', 'component': 'Column', 'children': List.filled(10, 'f1')},
      {'id': 'f1', 'component': 'Column', 'children': List.filled(10, 'f2')},
      {'id': 'f2', 'component': 'Column', 'children': List.filled(10, 'f3')},
      {'id': 'f3', 'component': 'Text', 'text': 'x'},
    ]);

    expect(_shows(tester), isFalse);
  });

  testWidgets('a reference to a component that has not arrived counts once', (tester) async {
    // The root and 5,000 references to components that haven't arrived.
    await _pump(tester, [
      {
        'id': 'root',
        'component': 'Column',
        'children': [for (var index = 0; index < 5000; index += 1) 'later$index'],
      },
    ]);

    expect(_shows(tester), isFalse);
  });

  testWidgets('a component that holds one of its ancestors counts its other children each time it shows', (
    tester,
  ) async {
    // `a` and `b` hold each other; `a` shows 21 times, each time with the
    // 3,000 texts of `g`.
    await _pump(tester, [
      {
        'id': 'root',
        'component': 'Column',
        'children': ['a', ...List.filled(20, 'b')],
      },
      {
        'id': 'a',
        'component': 'Column',
        'children': ['b', 'g'],
      },
      {
        'id': 'b',
        'component': 'Column',
        'children': ['a'],
      },
      {'id': 'g', 'component': 'Column', 'children': List.filled(3000, 'z')},
      {'id': 'z', 'component': 'Text', 'text': 'x'},
    ]);

    expect(_shows(tester), isFalse);
  });

  testWidgets('a template whose path is the item itself counts the items of each list', (tester) async {
    // The root, 100 groups and 50 cells in each: 5,101 components.
    await _pump(
      tester,
      [
        {
          'id': 'root',
          'component': 'Column',
          'children': {'componentId': 'group', 'path': '/groups'},
        },
        {
          'id': 'group',
          'component': 'Column',
          'children': {'componentId': 'cell', 'path': '.'},
        },
        {'id': 'cell', 'component': 'Text', 'text': 'x'},
      ],
      data: {
        'groups': List.generate(100, (_) => List.filled(50, 'x')),
      },
    );

    expect(_shows(tester), isFalse);
  });

  testWidgets('a template whose path is not a data path is applied without failing', (tester) async {
    await _pump(
      tester,
      [
        {
          'id': 'root',
          'component': 'Column',
          'children': {'componentId': 'item', 'path': '/a~2'},
        },
        {'id': 'item', 'component': 'Text', 'text': 'x'},
      ],
      data: {
        'a': [1],
      },
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('a later template whose path is not a data path is applied without failing', (tester) async {
    final surface = await _pump(
      tester,
      _column(childCount: 1),
      data: {
        'a': [1],
      },
    );

    await surface.apply([
      updateComponents([
        {
          'id': 'root',
          'component': 'Column',
          'children': {'componentId': 't0', 'path': '/a~2'},
        },
      ]),
    ]);

    expect(tester.takeException(), isNull);
  });

  testWidgets('a template that places its own component for each item counts each placement', (tester) async {
    // Each of the 8 items places `node` for each of the 8 items again, at
    // another data path each time, down to where the paths repeat.
    await _pump(
      tester,
      [
        {
          'id': 'root',
          'component': 'Column',
          'children': {'componentId': 'node', 'path': '/items'},
        },
        {
          'id': 'node',
          'component': 'Column',
          'children': {'componentId': 'node', 'path': '/items'},
        },
      ],
      data: {'items': List.filled(8, 'x')},
    );

    expect(_shows(tester), isFalse);
  });

  testWidgets('a template that places its own component for each reply in a thread is shown', (tester) async {
    await _pump(tester, _thread(), data: {'replies': _replies(depth: 3)});

    expect(_shows(tester), isTrue);
  });

  testWidgets('a template that places its own component more than 50 levels deep is reported', (tester) async {
    final surface = await _pump(tester, _thread(), data: {'replies': _replies(depth: 60)});

    expect(surface.errors.map((error) => error.message), contains("Component nesting exceeded 50 levels at 'reply'."));
  });

  testWidgets('components nested 50 levels below the root are shown', (tester) async {
    await _pump(tester, _chain(50));

    expect(_shows(tester), isTrue);
  });

  testWidgets('components nested more than 50 levels below the root are not shown', (tester) async {
    await _pump(tester, _chain(51));

    expect(_shows(tester), isFalse);
  });

  testWidgets('components nested more than 50 levels below the root are reported', (tester) async {
    final surface = await _pump(tester, _chain(51));

    expect(surface.errors.single.code, A2UIErrorCode.recursionLimitExceeded);
    expect(surface.errors.single.message, "Component nesting exceeded 50 levels at 'c51'.");
  });

  testWidgets('a chain of 1200 components is not shown', (tester) async {
    await _pump(tester, _chain(1200));

    expect(_shows(tester), isFalse);
  });

  testWidgets("the children of each tab's child count", (tester) async {
    await _pump(tester, [
      {
        'id': 'root',
        'component': 'Tabs',
        'tabs': [
          {'title': 'One', 'child': 'many'},
        ],
      },
      {'id': 'many', 'component': 'Column', 'children': List.filled(5000, 'text')},
      {'id': 'text', 'component': 'Text', 'text': 'x'},
    ]);

    expect(_shows(tester), isFalse);
  });

  testWidgets('a component inside itself counts once without its children', (tester) async {
    await _pump(tester, [
      {
        'id': 'root',
        'component': 'Column',
        'children': ['loop'],
      },
      {
        'id': 'loop',
        'component': 'Column',
        'children': List.filled(10, 'loop'),
      },
    ]);

    expect(_shows(tester), isTrue);
  });

  testWidgets('a later message that fans the surface out past the limit hides it', (tester) async {
    final surface = await _pump(tester, _column(childCount: 1));

    await surface.apply([updateComponents(_fanOut(width: 10, depth: 5))]);

    expect(_shows(tester), isFalse);
  });

  testWidgets('a later message that brings the surface under the limit shows it again', (tester) async {
    final surface = await _pump(tester, _fanOut(width: 10, depth: 5));

    await surface.apply([
      updateComponents([
        {
          'id': 'root',
          'component': 'Column',
          'children': ['n1'],
        },
        {'id': 'n1', 'component': 'Text', 'text': 'x'},
      ]),
    ]);

    expect(find.text('x'), findsOneWidget);
  });

  testWidgets('a surface that stays past the limit is reported once', (tester) async {
    final surface = await _pump(tester, _fanOut(width: 10, depth: 5));

    await surface.apply([
      updateComponents([
        {'id': 'n5', 'component': 'Text', 'text': 'y'},
      ]),
    ]);

    expect(surface.errors, hasLength(1));
  });

  testWidgets('a data change to a surface past the limit leaves it hidden', (tester) async {
    final surface = await _pump(tester, _fanOut(width: 10, depth: 5));

    await surface.apply([updateData('/x', 1)]);

    expect(_shows(tester), isFalse);
  });
}

// Shows a finished reply whose surface `s` has [components] and [data].
Future<TestSurface> _pump(
  WidgetTester tester,
  List<Map<String, Object?>> components, {
  Map<String, Object?> data = const {},
}) async {
  final surface = await pumpSurface(tester, components: components, data: data);
  await tester.pump();
  return surface;
}

// Whether the reply shows its surface, which a finished reply does only when
// the surface is built.
bool _shows(WidgetTester tester) => tester.widget<AIUIView>(find.byType(AIUIView)).canShow;

// A template of three texts, and a text `count` bound to the template's
// list.
Future<TestSurface> _pumpWithField(WidgetTester tester, ScopeProbe probe) async {
  final surface = await pumpSurface(
    tester,
    components: [
      {
        'id': 'root',
        'component': 'Column',
        'children': ['list', 'count'],
      },
      {
        'id': 'list',
        'component': 'Column',
        'children': {'componentId': 'item', 'path': '/items'},
      },
      {
        'id': 'item',
        'component': 'Text',
        'text': {'@path': 'name'},
      },
      {
        'id': 'count',
        'component': 'Text',
        'text': {'@path': '/items'},
      },
    ],
    data: {'items': _items(3)},
    catalog: probe.catalog,
  );
  await tester.pump();
  return surface;
}

// A column whose children each list the same child [width] times, [depth]
// levels down: width^depth placements of the last level.
List<Map<String, Object?>> _fanOut({required int width, required int depth, String leaf = 'Text'}) => [
  for (var level = 0; level < depth; level += 1)
    {'id': level == 0 ? 'root' : 'n$level', 'component': 'Column', 'children': List.filled(width, 'n${level + 1}')},
  {'id': 'n$depth', 'component': leaf, 'text': 'x'},
];

// A root column whose children are the template `item`, one for each item of
// `/items`, of type [leaf].
List<Map<String, Object?>> _template({String leaf = 'Text'}) => [
  {
    'id': 'root',
    'component': 'Column',
    'children': {'componentId': 'item', 'path': '/items'},
  },
  {
    'id': 'item',
    'component': leaf,
    'text': {'@path': 'name'},
  },
];

List<Map<String, Object?>> _items(int count) => [
  for (var index = 0; index < count; index += 1) {'name': '$index'},
];

// A root column with a column inside it, and so on: the last component, a
// text, is [depth] levels below the root.
List<Map<String, Object?>> _chain(int depth) => [
  for (var level = 0; level < depth; level += 1)
    {
      'id': level == 0 ? 'root' : 'c$level',
      'component': 'Column',
      'children': ['c${level + 1}'],
    },
  {'id': 'c$depth', 'component': 'Text', 'text': 'x'},
];

// A root column of `reply` for each of `/replies`, each with its own
// `replies` below it.
List<Map<String, Object?>> _thread() => [
  {
    'id': 'root',
    'component': 'Column',
    'children': {'componentId': 'reply', 'path': '/replies'},
  },
  {
    'id': 'reply',
    'component': 'Column',
    'children': {'componentId': 'reply', 'path': 'replies'},
  },
];

// One reply with one reply below it, [depth] replies deep.
List<Object?> _replies({required int depth}) => [
  {'replies': depth > 1 ? _replies(depth: depth - 1) : <Object?>[]},
];

// A root column that lists one text [count] times.
List<Map<String, Object?>> _listing(int count) => [
  {'id': 'root', 'component': 'Column', 'children': List.filled(count, 'text')},
  {'id': 'text', 'component': 'Text', 'text': 'x'},
];

// A root column with [childCount] distinct texts.
List<Map<String, Object?>> _column({required int childCount}) => [
  {
    'id': 'root',
    'component': 'Column',
    'children': [for (var index = 0; index < childCount; index += 1) 't$index'],
  },
  for (var index = 0; index < childCount; index += 1) {'id': 't$index', 'component': 'Text', 'text': '$index'},
];
