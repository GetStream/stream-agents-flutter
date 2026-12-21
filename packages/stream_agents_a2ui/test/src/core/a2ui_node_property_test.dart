import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

// What a component reads: its properties, bound or not, and its children.
void main() {
  testWidgets('the children of a Column are in order', (tester) async {
    final probe = await pumpPlan(tester, {'Column'});

    expect(probe['root'].children().map((child) => child.id), ['title', 'pace', 'email', 'update']);
  });

  testWidgets('a property that holds no components has no children', (tester) async {
    final probe = await pumpPlan(tester, {'Column'});

    expect(probe['root'].children('justify'), isEmpty);
  });

  testWidgets('a literal value shows as the agent wrote it', (tester) async {
    await pumpPlan(tester, const {});

    expect(find.text('A weekend in Ohrid'), findsOneWidget);
  });

  testWidgets('a bound value shows the value of the data model', (tester) async {
    await pumpPlan(tester, const {});

    expect(find.text('person@example.com'), findsOneWidget);
  });

  testWidgets("a property the component doesn't set reads null", (tester) async {
    final probe = await pumpPlan(tester, {'Text'});

    expect(probe['title'].value('variant'), isNull);
  });

  testWidgets('an action reads null', (tester) async {
    final probe = await pumpPlan(tester, {'Button'});

    expect(probe['update'].value('action'), isNull);
  });

  testWidgets('a component inside a value reads as a child', (tester) async {
    final probe = await _pumpTabs(tester);

    final tabs = probe['root'].value('tabs')! as List<Object?>;

    expect(((tabs.single! as Map<String, Object?>)['child']! as A2UIChild).id, 'saturday');
  });

  testWidgets("a value a component reads can't be changed", (tester) async {
    final probe = await _pumpTabs(tester);

    final tabs = probe['root'].value('tabs')! as List<Object?>;

    expect(() => tabs.add(null), throwsUnsupportedError);
  });

  testWidgets("an object inside a value a component reads can't be changed", (tester) async {
    final probe = await _pumpTabs(tester);

    final tabs = probe['root'].value('tabs')! as List<Object?>;

    expect(() => (tabs.single! as Map<String, Object?>)['title'] = 'Sunday', throwsUnsupportedError);
  });

  testWidgets("a bound value follows the agent's change to the data model", (tester) async {
    final surface = await pumpSurface(tester, components: planComponents, data: planData, isStreaming: true);

    await surface.apply([updateData('/pace/0', 'packed')]);

    expect(find.text('packed'), findsOneWidget);
  });

  testWidgets('a bound value follows what a person enters for it', (tester) async {
    await pumpSurface(
      tester,
      components: inColumn([
        {
          'id': 'field',
          'component': 'TextField',
          'label': 'Email',
          'value': {'@path': '/email'},
        },
        {
          'id': 'echo',
          'component': 'Text',
          'text': {
            '@call': 'formatString',
            'args': {'value': r'Sent to ${/email}'},
          },
        },
      ]),
      data: planData,
    );

    await tester.enterText(find.byType(EditableText), 'other@example.com');
    await tester.pump();

    expect(find.text('Sent to other@example.com'), findsOneWidget);
  });

  testWidgets('a child that was on its way shows once it arrives', (tester) async {
    final surface = await pumpSurface(
      tester,
      components: [
        {'id': 'root', 'component': 'Card', 'child': 'later'},
      ],
      isStreaming: true,
    );

    await surface.apply([
      updateComponents([
        {'id': 'later', 'component': 'Text', 'text': 'Arrived'},
      ]),
    ]);

    expect(find.text('Arrived'), findsOneWidget);
  });

  testWidgets('template children are one child per item, each with its own key', (tester) async {
    final probe = ScopeProbe({'List'});

    await _pumpPlaces(tester, probe.catalog);

    expect({for (final child in probe['root'].children()) child.key}, hasLength(2));
  });

  testWidgets('a template child reads its own item', (tester) async {
    await _pumpPlaces(tester, A2UICatalog.basic);

    expect(find.text('Kaneo'), findsOneWidget);
    expect(find.text('Plaošnik'), findsOneWidget);
  });

  testWidgets("a component of a type the catalog doesn't have shows nothing, and is reported", (tester) async {
    final surface = await pumpSurface(
      tester,
      components: [
        {'id': 'root', 'component': 'TripMap'},
      ],
      isStreaming: true,
    );

    expect(find.byType(Text), findsNothing);
    expect(surface.errors.single.code, A2UIErrorCode.unknownComponentType);
  });

  testWidgets("a component that would hold itself isn't its own child", (tester) async {
    final probe = ScopeProbe({'Card'});

    await pumpSurface(
      tester,
      components: [
        {'id': 'root', 'component': 'Card', 'child': 'inner'},
        {'id': 'inner', 'component': 'Card', 'child': 'inner'},
      ],
      catalog: probe.catalog,
      isStreaming: true,
    );

    expect(probe['root'].child()?.id, 'inner');
    expect(probe['inner'].child(), isNull);
  });

  testWidgets("a child that hasn't arrived yet isn't a child", (tester) async {
    final probe = ScopeProbe({'Card'});

    await pumpSurface(
      tester,
      components: [
        {'id': 'root', 'component': 'Card', 'child': 'later'},
      ],
      catalog: probe.catalog,
      isStreaming: true,
    );

    expect(probe['root'].child(), isNull);
  });
}

Future<ScopeProbe> _pumpTabs(WidgetTester tester) async {
  final probe = ScopeProbe({'Tabs'});
  await pumpSurface(
    tester,
    components: [
      {
        'id': 'root',
        'component': 'Tabs',
        'tabs': [
          {'title': 'Saturday', 'child': 'saturday'},
        ],
      },
      {'id': 'saturday', 'component': 'Text', 'text': 'Kaneo'},
    ],
    catalog: probe.catalog,
  );
  return probe;
}

Future<void> _pumpPlaces(WidgetTester tester, A2UICatalog catalog) async {
  await pumpSurface(
    tester,
    components: [
      {
        'id': 'root',
        'component': 'List',
        'children': {'componentId': 'item', 'path': '/places'},
      },
      {
        'id': 'item',
        'component': 'Text',
        'text': {'@path': 'name'},
      },
    ],
    data: {
      'places': [
        {'name': 'Kaneo'},
        {'name': 'Plaošnik'},
      ],
    },
    catalog: catalog,
  );
}
