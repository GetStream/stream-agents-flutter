import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import 'openui_test_reply.dart';

// The Ohrid weekend example of the Stream agent backend's prompt, shown with
// the chat library plus the app's three components (test/fixtures/README.md).
void main() {
  testWidgets('the Ohrid example reads with no errors', (tester) async {
    final (reply, _) = await _pumpOhrid(tester);

    expect(reply.errors, isEmpty);
  });

  testWidgets('the Ohrid example draws every part it refers to', (tester) async {
    await _pumpOhrid(tester);

    for (final text in [
      'A weekend in Ohrid',
      'Two easy days by the lake',
      'trip_map',
      'calendar_check',
      'Coffee by the harbour',
      'place_card Plaošnik',
      "place_card Samuel's Fortress, Ohrid",
      'place_card Church of St. John at Kaneo',
      'Good to know',
      'Relaxed',
      'History',
      'Update the plan',
      'Find a hotel by the lake',
    ]) {
      expect(find.textContaining(text, findRichText: true), findsWidgets, reason: text);
    }

    await tester.tap(find.text('Sunday'));
    await tester.pumpAndSettle();

    for (final text in ['The boat from the harbour', 'place_card Monastery of Saint Naum', 'place_card Bay of Bones']) {
      expect(find.textContaining(text, findRichText: true), findsWidgets, reason: text);
    }
  });

  testWidgets('the Ohrid example renders a Card', (tester) async {
    final (_, card) = await _pumpOhrid(tester);

    expect(card.type, 'Card');
  });

  testWidgets("the Ohrid example's Card holds its 8 parts", (tester) async {
    final (_, card) = await _pumpOhrid(tester);

    expect(card.children('children'), hasLength(8));
  });

  testWidgets("the Ohrid example's app components render", (tester) async {
    await _pumpOhrid(tester);

    expect(find.textContaining('place_card'), findsWidgets);
    expect(find.textContaining('trip_map'), findsOneWidget);
    expect(find.textContaining('calendar_check'), findsOneWidget);
  });
}

// Shows the Ohrid example on a screen tall enough for all of it; gives the
// reply and the scope of its root `Card`.
Future<(TestReply, OpenUIComponentScope)> _pumpOhrid(WidgetTester tester) async {
  tester.view.physicalSize = Size(400 * tester.view.devicePixelRatio, 4000 * tester.view.devicePixelRatio);
  addTearDown(tester.view.reset);
  late OpenUIComponentScope card;
  final library = OpenUILibrary.chat.replacing('Card', (context, scope) {
    card = scope;
    return scope.buildDefault();
  });
  final decoded = jsonDecode(File('test/fixtures/ohrid_app_components.json').readAsStringSync()) as List<Object?>;
  final reply = await pumpReply(
    tester,
    File('test/fixtures/ohrid_prompt_example.oui').readAsStringSync(),
    library: library,
    components: [
      for (final definition in decoded)
        _AppComponent(AIUIComponentDefinition.fromJson(definition! as Map<String, Object?>)),
    ],
  );
  return (reply, card);
}

// One of the Ohrid app's components, drawn as its name and its first
// argument.
final class _AppComponent extends AIUIComponent<Map<String, Object?>> {
  const _AppComponent(this.definition);

  @override
  final AIUIComponentDefinition definition;

  @override
  Map<String, Object?> readArguments(AIUIArguments arguments) => arguments.json;

  @override
  Widget build(BuildContext context, Map<String, Object?> arguments, AIUIComponentContext ui) {
    final first = arguments.values.firstOrNull;
    return Text('${definition.name} ${first is String ? first : ''}');
  }
}
