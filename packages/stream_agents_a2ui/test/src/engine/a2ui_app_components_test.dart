import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import 'a2ui_reply_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("an app component's name becomes its A2UI type in PascalCase", () {
    final cases = jsonDecode(File('test/fixtures/ios_app_component_types.json').readAsStringSync()) as List<Object?>;
    expect(cases, hasLength(15));

    for (final entry in cases.cast<Map<String, Object?>>()) {
      final name = entry['name']! as String;
      final type = _differences[name] ?? entry['type']! as String;
      final (:placed, :leftOut) = _place([_component(name)]);
      if (placed.isNotEmpty) {
        expect(placed, [type], reason: name);
      } else {
        expect(leftOut.single, contains("'$type'"), reason: name);
      }
    }
  });

  test('a component whose type is an A2UI identifier is placed, with nothing reported', () {
    final (:placed, :leftOut) = _place([_component('place_card')]);

    expect(placed, ['PlaceCard']);
    expect(leftOut, isEmpty);
  });

  test("a component whose type isn't an A2UI identifier is left out and reported", () {
    final (:placed, :leftOut) = _place([_component('9 lives')]);

    expect(placed, isEmpty);
    expect(leftOut.single, contains("'9Lives' isn't an A2UI identifier"));
  });

  test('a component that would be the surface is left out and reported', () {
    final (:placed, :leftOut) = _place([_component('surface')]);

    expect(placed, isEmpty);
    expect(leftOut.single, contains("'Surface' is the surface's own"));
  });

  test("a component named like one of the basic catalog's is left out and reported", () {
    final (:placed, :leftOut) = _place([_component('card')]);

    expect(placed, isEmpty);
    expect(leftOut.single, contains("'Card' is one of the basic catalog's"));
  });

  test("a component with a parameter whose name isn't an A2UI identifier is left out and reported", () {
    final (:placed, :leftOut) = _place([
      _component('place_card', parameters: [const AIUIParameter.required('start-date', AIUIParameterType.date)]),
    ]);

    expect(placed, isEmpty);
    expect(leftOut.single, contains("'start-date' isn't an A2UI identifier"));
  });

  test('a component with a parameter named component is left out and reported', () {
    final (:placed, :leftOut) = _place([
      _component('badge', parameters: [const AIUIParameter.required('component', AIUIParameterType.string)]),
    ]);

    expect(placed, isEmpty);
    expect(leftOut.single, contains("'component' is the key that holds a component's type"));
  });

  test('a component with a parameter named id is left out and reported', () {
    final (:placed, :leftOut) = _place([
      _component('badge', parameters: [const AIUIParameter.required('id', AIUIParameterType.string)]),
    ]);

    expect(placed, isEmpty);
    expect(leftOut.single, contains("'id' is the key that holds a component's id"));
  });

  for (final name in ['weight', 'accessibility']) {
    test('a component with a parameter named $name is left out and reported', () {
      final (:placed, :leftOut) = _place([
        _component('badge', parameters: [AIUIParameter.required(name, AIUIParameterType.string)]),
      ]);

      expect(placed, isEmpty);
      expect(leftOut.single, contains("'$name' is a property every component may hold"));
    });
  }

  test('a component whose definition throws is left out and reported, and the rest are placed', () {
    final (:placed, :leftOut) = _place([const _ThrowingDefinition(), _component('place_card')]);

    expect(placed, ['PlaceCard']);
    expect(leftOut.single, contains('its definition threw'));
  });

  testWidgets('of two components placed by one type, the first is kept and the second reported', (tester) async {
    final (:placed, :leftOut) = _place([
      _component('place_card', shows: 'first'),
      _component('place-card', shows: 'second'),
    ]);
    await pumpReplies(
      tester,
      [
        TestReply(
          'm1',
          a2uiDocument([
            surfaceMessage(const [
              {'id': 'root', 'component': 'PlaceCard'},
            ]),
          ]),
        ),
      ],
      components: [
        _component('place_card', shows: 'first'),
        _component('place-card', shows: 'second'),
      ],
    );

    expect(tester.takeException(), contains("'place-card'"));
    expect(placed, ['PlaceCard']);
    expect(leftOut.single, contains("'place-card'"));
    expect(find.text('first'), findsOneWidget);
    expect(find.text('second'), findsNothing);
  });

  test("the report names the component and says it can't be placed", () {
    final (placed: _, :leftOut) = _place([_component('card')]);

    expect(leftOut.single, startsWith("The app's component 'card' can't be placed in A2UI replies: "));
  });
}

// Where the type differs from the fixture's: a word starting with `ß` keeps
// it, as Dart has no capital for it, where the fixture writes `SS`.
// A first letter whose capital is more than one letter is kept as written,
// so the type is the same on the web.
const _differences = {'ßeta_card': 'ßetaCard'};

// The types the agent is told it can place of the app's [components], and
// what was reported, in debug builds, about those left out as a reply's A2UI
// is shown.
({List<String> placed, List<String> leftOut}) _place(List<AIUIComponent<Object?>> components) {
  const renderer = A2UIRenderer();
  final basic = _catalogComponents(renderer.capabilities(const [], const []));
  final placed = [
    for (final type in _catalogComponents(renderer.capabilities(components, const [])))
      if (!basic.contains(type)) type,
  ];

  final leftOut = <String>[];
  final onError = FlutterError.onError;
  FlutterError.onError = (details) => leftOut.add(details.exceptionAsString());
  final host = AIUIHost(renderers: [renderer], components: components, send: (_) async {});
  try {
    receiveReplies(host, [
      TestReply('m1', a2uiDocument([surfaceMessage(const [])])),
    ]);
  } finally {
    FlutterError.onError = onError;
    host.dispose();
  }
  return (placed: placed, leftOut: leftOut);
}

// The types of the components in the catalog of [capabilities]' instructions.
List<String> _catalogComponents(Map<String, Object?> capabilities) {
  final text = capabilities['instructions']! as String;
  const start = '```json\n';
  final from = text.lastIndexOf(start) + start.length;
  final catalog = jsonDecode(text.substring(from, text.indexOf('\n```', from))) as Map<String, Object?>;
  return (catalog['components']! as Map<String, Object?>).keys.toList();
}

AIUIComponent<Object?> _component(String name, {List<AIUIParameter> parameters = const [], String shows = ''}) {
  return _TestComponent(
    AIUIComponentDefinition(name: name, description: 'A test component', parameters: parameters),
    shows,
  );
}

final class _TestComponent extends AIUIComponent<Object?> {
  const _TestComponent(this.definition, this.shows);

  @override
  final AIUIComponentDefinition definition;

  final String shows;

  @override
  Object? readArguments(AIUIArguments arguments) => null;

  @override
  Widget build(BuildContext context, Object? arguments, AIUIComponentContext ui) => Text(shows);
}

final class _ThrowingDefinition extends AIUIComponent<Object?> {
  const _ThrowingDefinition();

  @override
  AIUIComponentDefinition get definition => throw StateError('no definition');

  @override
  Object? readArguments(AIUIArguments arguments) => null;

  @override
  Widget build(BuildContext context, Object? arguments, AIUIComponentContext ui) => const SizedBox.shrink();
}
