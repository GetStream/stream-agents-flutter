import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

// A surface's data model, as its components read and write it and as an
// action of a surface that asks for it carries it.
void main() {
  testWidgets('an action of a surface that asks for its data model carries all of it', (tester) async {
    final surface = await _pumpSending(tester, data: {'title': 'Ohrid'});

    await _book(tester);

    expect(surface.actions.single.payload['dataModel'], {'title': 'Ohrid'});
  });

  testWidgets("an action of a surface that doesn't ask for its data model carries none", (tester) async {
    final surface = await pumpSurface(tester, components: _bookButton, data: {'title': 'Ohrid'});

    await _book(tester);

    expect(surface.actions.single.payload, isNot(contains('dataModel')));
  });

  testWidgets('a component bound to a path shows the value there', (tester) async {
    await pumpSurface(
      tester,
      components: [_bound('Text', 'text', '/trip/title')],
      data: {
        'trip': {'title': 'Ohrid'},
      },
    );

    expect(find.text('Ohrid'), findsOneWidget);
  });

  testWidgets('a component bound to a missing path reads null', (tester) async {
    final probe = ScopeProbe({'Text'});

    await pumpSurface(
      tester,
      components: [_bound('Text', 'text', '/other')],
      data: {'title': 'Ohrid'},
      catalog: probe.catalog,
    );

    expect(probe['root'].value('text'), isNull);
  });

  testWidgets("the data model an action carries can't be changed", (tester) async {
    final surface = await _pumpSending(
      tester,
      data: {
        'pace': ['relaxed'],
      },
    );

    await _book(tester);

    final pace = (surface.actions.single.payload['dataModel']! as Map<String, Object?>)['pace']! as List<Object?>;
    expect(() => pace.add('packed'), throwsUnsupportedError);
  });

  testWidgets('what a person enters is in the data model an action carries', (tester) async {
    final surface = await _pumpSending(tester, data: {'title': 'Ohrid'}, field: '/title');

    await tester.enterText(find.byType(EditableText), 'Struga');
    await _book(tester);

    expect(surface.actions.single.payload['dataModel'], {'title': 'Struga'});
  });

  testWidgets('writing null removes the value', (tester) async {
    final probe = ScopeProbe({'TextField'});
    final surface = await _pumpSending(tester, data: {'title': 'Ohrid'}, field: '/title', catalog: probe.catalog);

    probe['field'].write('value', null);
    await _book(tester);

    expect(surface.actions.single.payload['dataModel'], isEmpty);
  });

  testWidgets('writing null to an item of a list makes it null', (tester) async {
    final probe = ScopeProbe({'TextField'});
    final surface = await _pumpSending(
      tester,
      data: {
        'pace': ['relaxed', 'packed'],
      },
      field: '/pace/0',
      catalog: probe.catalog,
    );

    probe['field'].write('value', null);
    await _book(tester);

    expect((surface.actions.single.payload['dataModel']! as Map<String, Object?>)['pace'], [null, 'packed']);
  });

  testWidgets("a write to a path that can't be written is reported with its surface", (tester) async {
    final surface = await _pumpSending(tester, data: {'title': 'Ohrid'}, field: '/title/first');

    await tester.enterText(find.byType(EditableText), 'Struga');
    await tester.pump();

    expect(surface.errors.single.code, A2UIErrorCode.dataError);
    expect(surface.errors.single.surfaceId, 's');
  });

  testWidgets("a write to a path that can't be written changes nothing", (tester) async {
    final surface = await _pumpSending(tester, data: {'title': 'Ohrid'}, field: '/title/first');

    await tester.enterText(find.byType(EditableText), 'Struga');
    await _book(tester);

    expect(surface.actions.single.payload['dataModel'], {'title': 'Ohrid'});
  });

  testWidgets("a path that can't be read is reported", (tester) async {
    final surface = await pumpSurface(tester, components: [_unreadable], data: {'title': 'Ohrid'});

    expect(surface.errors.single.code, A2UIErrorCode.expressionError);
  });

  testWidgets("a component reading a path that can't be read reads null", (tester) async {
    final probe = ScopeProbe({'Text'});

    await pumpSurface(tester, components: [_unreadable], data: {'title': 'Ohrid'}, catalog: probe.catalog);

    expect(probe['root'].value('text'), isNull);
  });
}

// A text that reads `/title/~2`, which isn't a path.
const _unreadable = {
  'id': 'root',
  'component': 'Text',
  'text': {
    '@call': 'formatString',
    'args': {'value': r'${/title/~2}'},
  },
};

Map<String, Object?> _bound(String type, String property, String path, {String id = 'root'}) => {
  'id': id,
  'component': type,
  property: {'@path': path},
};

const _bookButton = [
  {
    'id': 'root',
    'component': 'Button',
    'child': 'label',
    'action': {
      'event': {'name': 'book'},
    },
  },
  {'id': 'label', 'component': 'Text', 'text': 'Book'},
];

// A surface that sends its data model with its `Book` button's action, with a
// field bound to [field], if any.
Future<TestSurface> _pumpSending(
  WidgetTester tester, {
  required Map<String, Object?> data,
  String? field,
  A2UICatalog catalog = A2UICatalog.basic,
}) {
  return pumpSurface(
    tester,
    messages: [
      createSurface(
        [
          {
            'id': 'root',
            'component': 'Column',
            'children': [if (field != null) 'field', 'book'],
          },
          if (field != null) {..._bound('TextField', 'value', field, id: 'field'), 'label': 'Field'},
          {..._bookButton.first, 'id': 'book'},
          _bookButton.last,
        ],
        data: data,
        sendDataModel: true,
      ),
    ],
    catalog: catalog,
  );
}

Future<void> _book(WidgetTester tester) async {
  await tester.tap(find.text('Book'));
  await tester.pump();
}
