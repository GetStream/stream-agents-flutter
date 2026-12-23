import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

void main() {
  test("the app's catalog id is getstream.io:app-catalog by default", () {
    expect(const A2UIRenderer().capabilities(const [], const [])['catalog_id'], 'getstream.io:app-catalog');
  });

  testWidgets("a surface in the app's catalog gets the basic components", (tester) async {
    await _pumpText(tester, catalogId: A2UIRenderer.defaultCatalogId);

    expect(find.text('Ohrid'), findsOneWidget);
  });

  testWidgets('a surface in the basic catalog gets the basic components', (tester) async {
    await _pumpText(tester, catalogId: A2UIRenderer.basicCatalogId);

    expect(find.text('Ohrid'), findsOneWidget);
  });

  testWidgets("a surface in an app's catalog named otherwise gets the basic components", (tester) async {
    await _pumpText(tester, catalogId: 'acme', rendererCatalogId: 'acme');

    expect(find.text('Ohrid'), findsOneWidget);
  });

  testWidgets("an app's catalog named like the basic catalog is the basic catalog", (tester) async {
    final errors = await _pumpText(
      tester,
      catalogId: A2UIRenderer.basicCatalogId,
      rendererCatalogId: A2UIRenderer.basicCatalogId,
    );

    expect(find.text('Ohrid'), findsOneWidget);
    expect(errors, isEmpty);
  });

  testWidgets("a surface in the app's catalog gets the basic functions", (tester) async {
    await pumpSurface(
      tester,
      data: {'place': 'Ohrid'},
      components: [
        {
          'id': 'root',
          'component': 'Text',
          'text': {
            '@call': 'formatString',
            'args': {'value': r'A weekend in ${/place}'},
          },
        },
      ],
    );

    expect(find.text('A weekend in Ohrid'), findsOneWidget);
  });

  testWidgets("one renderer serves several replies' surfaces", (tester) async {
    await showDocuments(tester, testHost(), {
      'first': a2uiDocument([_text('Ohrid', catalogId: A2UIRenderer.defaultCatalogId)]),
      'second': a2uiDocument([_text('Struga', catalogId: A2UIRenderer.defaultCatalogId)]),
    });

    expect(find.text('Ohrid'), findsOneWidget);
    expect(find.text('Struga'), findsOneWidget);
  });
}

String _text(String text, {required String catalogId}) => createSurface([
  {'id': 'root', 'component': 'Text', 'text': text},
], catalogId: catalogId);

// Shows a surface of [catalogId] through a renderer of [rendererCatalogId],
// and gives the problems reported.
Future<List<A2UIError>> _pumpText(
  WidgetTester tester, {
  required String catalogId,
  String rendererCatalogId = A2UIRenderer.defaultCatalogId,
}) async {
  final errors = <A2UIError>[];
  final host = testHost(
    renderer: A2UIRenderer(catalogId: rendererCatalogId, onError: (error, _) => errors.add(error)),
  );
  await showDocuments(tester, host, {
    'm': a2uiDocument([_text('Ohrid', catalogId: catalogId)]),
  });
  return errors;
}
