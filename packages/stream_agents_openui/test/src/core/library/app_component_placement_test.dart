import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';
import 'instructions_test_support.dart';

// Which of an app's components the agent can place, and where the
// instructions tell it of them.
void main() {
  for (final name in [
    'place_card',
    'A',
    'Card1',
    'A1b2C3',
    'counter',
    'queries',
    'runner',
    'open_urls',
    'action_expressions',
  ]) {
    test('a component named $name is placed', () {
      expect(linesOf([DefinedComponent.named(name)]), hasLength(1));
    });
  }

  for (final (reason, names) in [
    ('without a name', ['', '_', ' ', '_-_']),
    ('whose name starts in a digit', ['1st', '1Card']),
    ('whose name has a letter outside ASCII', ['ünder', 'Ünder', 'Placé', '😀_card']),
    ('whose name has another character', ['place.card', 'Place\n']),
    (
      'named like a built-in function',
      'Count First Last Sum Avg Min Max Sort Filter Round Abs Floor Ceil Each count'.split(' '),
    ),
    ('named like a step of an action', ['Run', 'ToAssistant', 'OpenUrl', 'Set', 'Reset', 'to_assistant', 'open_url']),
    ('named like an action', ['Action', 'ActionExpression', 'action_expression']),
    ('named like a query or a mutation', ['Query', 'Mutation', 'query']),
    ('named like one of the library', ['Card', 'card', 'select_item']),
  ]) {
    test('a component $reason is left out', () {
      final instructions = instructionsOf();

      for (final name in names) {
        expect(instructionsOf(components: [DefinedComponent.named(name)]), instructions, reason: '"$name"');
      }
    });
  }

  test('a component whose definition holds something that is not JSON is left out', () {
    final component = ProbeComponent('probe', {
      'value': {'default': DateTime(2026)},
    });

    expect(instructionsOf(components: [component]), instructionsOf());
  });

  test('a component named like an earlier one is left out', () {
    final lines = linesOf([
      DefinedComponent.named('place_card', description: 'First'),
      DefinedComponent.named('place-card', description: 'Second'),
      DefinedComponent.named('PlaceCard', description: 'Third'),
      DefinedComponent.named('place_card_2', description: 'Fourth'),
    ]);

    expect(lines, ['PlaceCard() — First.', 'PlaceCard2() — Fourth.']);
  });

  testWidgets('a component between ones that are left out is drawn with its own arguments', (tester) async {
    final reported = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (details) => reported.add('${details.exception}');
    ProbeComponent probe(String name) => ProbeComponent(name, const {
      'value': {'type': 'string'},
    });
    final (first, second, third) = (probe('place_card'), probe('place-card'), probe('trip_map'));

    await pumpReply(
      tester,
      'root = Card([PlaceCard("a"), TripMap("b")])',
      components: [probe('count'), first, second, probe('card'), third],
    );
    FlutterError.onError = previous;

    expect(first.received, [
      {'value': 'a'},
    ]);
    expect(second.received, isEmpty);
    expect(third.received, [
      {'value': 'b'},
    ]);
    expect(reported, [contains("'count'"), contains("'place-card'"), contains("'card'")]);
  });

  group('a component whose parameter is nested', () {
    // A component with a list of lists, [levels] deep.
    ProbeComponent nested(int levels) {
      var schema = <String, Object?>{'type': 'string'};
      for (var i = 0; i < levels; i++) {
        schema = {'type': 'array', 'items': schema};
      }
      return ProbeComponent('deep', {'value': schema});
    }

    testWidgets('as deep as can be read is placed', (tester) async {
      final component = nested(507);
      await pumpReply(tester, 'root = Card([Deep([])])', components: [component]);

      expect(linesOf([component]), hasLength(1));
      expect(component.received, [
        {'value': <Object?>[]},
      ]);
    });

    test('deeper is left out', () {
      for (final levels in [508, 600]) {
        expect(instructionsOf(components: [nested(levels)]), instructionsOf(), reason: '$levels');
      }
    });
  });

  test('the components change only what content the library takes, and are listed after it', () {
    final instructions = instructionsOf(components: [DefinedComponent.named('place_card', description: 'A place')]);
    const content = ' | PlaceCard';
    const group = '\n### App components\nPlaceCard() — A place.\n';

    expect(content.allMatches(instructions), isNotEmpty);
    expect(instructions, matches(RegExp(r'\n### Cards\n[^]*\n### App components\n[^]*\n### Other\n')));
    expect(instructions.replaceAll(content, '').replaceFirst(group, ''), instructionsOf());
  });

  test('the components of the Ohrid example are listed in order', () {
    final decoded = jsonDecode(File('test/fixtures/ohrid_app_components.json').readAsStringSync()) as List<Object?>;

    expect(
      linesOf([
        for (final definition in decoded)
          DefinedComponent(AIUIComponentDefinition.fromJson(definition! as Map<String, Object?>)),
      ]),
      [
        startsWith('PlaceCard(title: string, note?: string) — One place of a plan, '),
        startsWith('TripMap(places: {name: string, latitude: number, longitude: number}[]) — A map of a plan '),
        startsWith("CalendarCheck(start: string, end: string) — The person's own calendar "),
      ],
    );
  });

  group('the app instructions', () {
    test('that are blank add nothing', () {
      for (final appInstructions in ['', ' \n\t ']) {
        expect(instructionsOf(appInstructions: appInstructions), instructionsOf());
      }
    });

    test('come first as they are, then a blank line', () {
      for (final appInstructions in ['Be kind.', '  Be kind.\n', '\nX']) {
        expect(instructionsOf(appInstructions: appInstructions), '$appInstructions\n\n${instructionsOf()}');
      }
    });
  });
}
