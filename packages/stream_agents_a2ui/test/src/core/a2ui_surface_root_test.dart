import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../a2ui_test_app.dart';
import 'a2ui_test_surfaces.dart';

void main() {
  testWidgets('a surface shows nothing until its root component arrives', (tester) async {
    await pumpSurface(tester, messages: [createSurface(const [], data: planData)], isStreaming: true);

    expect(find.byType(Text), findsNothing);
  });

  testWidgets('a surface shows its root component once it arrives', (tester) async {
    final surface = await pumpSurface(tester, messages: [createSurface(const [], data: planData)], isStreaming: true);

    await surface.apply([updateComponents(planComponents)]);

    expect(find.text('A weekend in Ohrid'), findsOneWidget);
  });

  testWidgets('the root is the component with the id root', (tester) async {
    await pumpSurface(
      tester,
      components: [
        {'id': 'main', 'component': 'Text', 'text': 'Not the root'},
      ],
      isStreaming: true,
    );

    expect(find.text('Not the root'), findsNothing);
  });

  testWidgets("the root is built as its component's type", (tester) async {
    final probe = ScopeProbe({'Column'});

    await pumpSurface(tester, components: planComponents, data: planData, catalog: probe.catalog);

    expect(probe['root'].type, 'Column');
  });

  testWidgets('a replaced root shows the replacing component', (tester) async {
    final surface = await pumpSurface(tester, components: planComponents, data: planData, isStreaming: true);

    await surface.apply([
      updateComponents([
        {'id': 'root', 'component': 'Text', 'text': 'Replaced'},
      ]),
    ]);

    expect(find.text('Replaced'), findsOneWidget);
    expect(find.text('A weekend in Ohrid'), findsNothing);
  });

  testWidgets('a deleted surface shows nothing', (tester) async {
    final surface = await pumpSurface(tester, components: planComponents, data: planData, isStreaming: true);

    await surface.apply([deleteSurface()]);

    expect(find.text('A weekend in Ohrid'), findsNothing);
  });

  testWidgets('a surface whose messages change, rather than grow, shows nothing of before', (tester) async {
    final host = testHost();
    await showDocuments(tester, host, {
      'm': a2uiDocument([createSurface(planComponents, data: planData)], isStreaming: true),
    });

    await showDocuments(tester, host, {
      'm': a2uiDocument([createSurface(const [])], isStreaming: true),
    });

    expect(find.text('A weekend in Ohrid'), findsNothing);
  });
}
