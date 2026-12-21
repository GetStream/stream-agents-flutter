import 'package:flutter_test/flutter_test.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

// A component that leaves its surface's tree, read through the scope it was
// last built with.
void main() {
  testWidgets('a component that leaves the tree is no longer shown', (tester) async {
    final (:surface, probe: _) = await _pumpPlan(tester);

    await surface.apply([_onlyUnderRoot('pace')]);

    expect(find.text('A weekend in Ohrid'), findsNothing);
  });

  testWidgets('a component that left the tree reads no properties', (tester) async {
    final (:surface, :probe) = await _pumpPlan(tester);
    final title = probe['title'];

    await surface.apply([_onlyUnderRoot('pace')]);

    expect(title.value('text'), isNull);
  });

  testWidgets('a component of a deleted surface reads no properties', (tester) async {
    final (:surface, :probe) = await _pumpPlan(tester);
    final title = probe['title'];

    await surface.apply([deleteSurface()]);

    expect(title.value('text'), isNull);
  });

  testWidgets('a component of a deleted surface has no children', (tester) async {
    final (:surface, :probe) = await _pumpPlan(tester);
    final root = probe['root'];

    await surface.apply([deleteSurface()]);

    expect(root.children(), isEmpty);
  });

  testWidgets('a component that left the tree writes nothing', (tester) async {
    final (:surface, :probe) = await _pumpPlan(tester);
    final email = probe['email'];
    await surface.apply([_onlyUnderRoot('title')]);

    email.write('value', 'other@example.com');
    await surface.apply([
      updateComponents([
        {
          'id': 'root',
          'component': 'Column',
          'children': ['title', 'email'],
        },
      ]),
    ]);

    expect(find.text('person@example.com'), findsOneWidget);
  });
}

Future<({TestSurface surface, ScopeProbe probe})> _pumpPlan(WidgetTester tester) async {
  final probe = ScopeProbe({'Column', 'Text', 'TextField'});
  final surface = await pumpSurface(
    tester,
    components: planComponents,
    data: planData,
    catalog: probe.catalog,
    isStreaming: true,
  );
  return (surface: surface, probe: probe);
}

// Leaves only the component [id] under the root.
String _onlyUnderRoot(String id) => updateComponents([
  {
    'id': 'root',
    'component': 'Column',
    'children': [id],
  },
]);
