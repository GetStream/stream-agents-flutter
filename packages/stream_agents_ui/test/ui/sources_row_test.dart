// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../support/session_view.dart';

void main() {
  testWidgets('no sources show nothing', (tester) async {
    await show(tester, const SourcesRow(sources: []));

    expect(
      find.descendant(of: find.byType(SourcesRow), matching: find.byType(SingleChildScrollView)),
      findsNothing,
    );
  });

  testWidgets('tapping a source hands it to onSourceTap', (tester) async {
    const source = AISource(id: 's1', title: 'Dart Docs', url: 'https://dart.dev');
    final tapped = <AISource>[];
    await show(tester, SourcesRow(sources: const [source], onSourceTap: tapped.add));

    await tester.tap(find.text('Dart Docs'));

    expect(tapped, [source]);
  });

  testWidgets('tapping a source whose link is not a web page does nothing', (tester) async {
    const source = AISource(id: 's1', title: 'Unsafe', url: 'javascript:alert(1)');
    final tapped = <AISource>[];
    await show(tester, SourcesRow(sources: const [source], onSourceTap: tapped.add));

    await tester.tap(find.text('Unsafe'));

    expect(tapped, isEmpty);
  });
}
