import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

// A style property takes any value, so a component with one its catalog
// doesn't list still shows.
void main() {
  testWidgets('a Text with a variant the catalog does not list shows', (tester) async {
    await _pumpRoot(tester, {'id': 'root', 'component': 'Text', 'text': 'Ohrid', 'variant': 'h1'});

    expect(find.text('Ohrid'), findsOneWidget);
  });

  testWidgets('a variant the catalog does not list reads as the agent wrote it', (tester) async {
    final probe = ScopeProbe({'Text'});

    await _pumpRoot(tester, {'id': 'root', 'component': 'Text', 'text': 'Ohrid', 'variant': 'h1'}, probe: probe);

    expect(probe['root'].value('variant'), 'h1');
  });

  testWidgets('a Text with a variant bound to the data model shows', (tester) async {
    await _pumpRoot(tester, _boundVariant);

    expect(find.text('Ohrid'), findsOneWidget);
  });

  testWidgets('a variant bound to the data model reads the value at its path', (tester) async {
    final probe = ScopeProbe({'Text'});

    await _pumpRoot(tester, _boundVariant, probe: probe);

    expect(probe['root'].value('variant'), 'caption');
  });

  testWidgets('a variant bound to the data model is bound', (tester) async {
    final probe = ScopeProbe({'Text'});

    await _pumpRoot(tester, _boundVariant, probe: probe);

    expect(probe['root'].isBound('variant'), isTrue);
  });

  testWidgets('a variant that is not a string reads as the agent wrote it', (tester) async {
    final probe = ScopeProbe({'Text'});

    await _pumpRoot(tester, {'id': 'root', 'component': 'Text', 'text': 'Ohrid', 'variant': 3}, probe: probe);

    expect(probe['root'].value('variant'), 3);
  });

  testWidgets('a component with an unlisted style value reports nothing', (tester) async {
    final surface = await _pumpRoot(tester, {
      'id': 'root',
      'component': 'Row',
      'children': <String>[],
      'justify': 'middle',
    });

    expect(surface.errors, isEmpty);
  });

  for (final (type, property) in [
    ('Image', 'fit'),
    ('Image', 'variant'),
    ('Row', 'justify'),
    ('Row', 'align'),
    ('Column', 'justify'),
    ('Column', 'align'),
    ('List', 'direction'),
    ('List', 'align'),
    ('Divider', 'axis'),
  ]) {
    testWidgets('a $type with an unlisted $property shows', (tester) async {
      await _pumpRoot(tester, {
        'id': 'root',
        'component': type,
        if (type == 'Image') 'url': 'https://example.com/a.png',
        if (type == 'Row' || type == 'Column' || type == 'List') 'children': <String>[],
        property: 'unlisted',
      });

      expect(_canShow(tester), isTrue);
    });
  }

  for (final (type, property, extra) in [
    (
      'Button',
      'variant',
      <String, Object?>{
        'child': 'label',
        'action': {
          'event': {'name': 'go'},
        },
      },
    ),
    ('TextField', 'variant', <String, Object?>{'label': 'Email', 'value': 'a'}),
    ('ChoicePicker', 'displayStyle', <String, Object?>{'options': <Object?>[], 'value': <Object?>[]}),
  ]) {
    testWidgets('a $type with a $property that is not a string shows', (tester) async {
      await _pumpRoot(tester, {'id': 'root', 'component': type, ...extra, property: 3});

      expect(_canShow(tester), isTrue);
    });
  }

  testWidgets('an Icon with a name the catalog does not list reads its name', (tester) async {
    final probe = ScopeProbe({'Icon'});

    await _pumpRoot(tester, {'id': 'root', 'component': 'Icon', 'name': 'restaurant'}, probe: probe);

    expect(probe['root'].value('name'), 'restaurant');
  });

  testWidgets('an Icon with a name that is not a string is still checked', (tester) async {
    final surface = await _pumpRoot(tester, {'id': 'root', 'component': 'Icon', 'name': 3});

    expect(_canShow(tester), isFalse);
    expect(surface.errors.map((error) => error.code), [A2UIErrorCode.validationFailed]);
  });

  testWidgets('a property other than a style property is still checked', (tester) async {
    final surface = await _pumpRoot(tester, {'id': 'root', 'component': 'Text', 'text': 'Ohrid', 'weight': 'heavy'});

    expect(surface.errors.map((error) => error.code), [A2UIErrorCode.validationFailed]);
  });

  testWidgets('a DateTimeInput with a minimum and a maximum shows', (tester) async {
    await _pumpRoot(tester, {
      'id': 'root',
      'component': 'DateTimeInput',
      'value': '',
      'min': '2026-10-05',
      'max': '2026-10-20',
    });

    expect(_canShow(tester), isTrue);
  });

  testWidgets('a DateTimeInput with a minimum time shows', (tester) async {
    await _pumpRoot(tester, {
      'id': 'root',
      'component': 'DateTimeInput',
      'value': '',
      'enableTime': true,
      'min': '09:00:00',
    });

    expect(_canShow(tester), isTrue);
  });
}

const _boundVariant = {
  'id': 'root',
  'component': 'Text',
  'text': 'Ohrid',
  'variant': {'@path': '/style'},
};

// A finished reply whose surface's root is [component].
Future<TestSurface> _pumpRoot(WidgetTester tester, Map<String, Object?> component, {ScopeProbe? probe}) {
  return pumpSurface(
    tester,
    components: [
      component,
      if (component['child'] == 'label') {'id': 'label', 'component': 'Text', 'text': 'Go'},
    ],
    data: {'style': 'caption'},
    catalog: probe?.catalog ?? A2UICatalog.basic,
    mediaUrl: (_) => null,
  );
}

// Whether the reply shows its surface, which a finished reply does only when
// the surface has a root.
bool _canShow(WidgetTester tester) => tester.widget<AIUIView>(find.byType(AIUIView)).canShow;
