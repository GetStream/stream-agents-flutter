import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../openui_program_test_support.dart';
import 'instructions_test_support.dart';

// The line the instructions teach an app component with: its name, its
// parameters with their types, and what it is for.
void main() {
  group('the name', () {
    for (final (reason, name, called) in [
      ('snake case words are joined', 'place_card', 'PlaceCard'),
      ('kebab case words are joined', 'place-card', 'PlaceCard'),
      ('words split at spaces are joined', 'place card', 'PlaceCard'),
      ('mixed separators are all separators', 'place_card-with details', 'PlaceCardWithDetails'),
      ('repeated, leading and trailing separators leave nothing', '__place--card  ', 'PlaceCard'),
      ('a name in upper camel case is unchanged', 'PlaceCard', 'PlaceCard'),
      ('only the first letter of a word changes case', 'place_cARD', 'PlaceCARD'),
      ('a letter in upper case inside a word is kept', 'placeCard', 'PlaceCard'),
      ('a one letter name is upper case', 'a', 'A'),
      ('digits are kept', 'place_card_2', 'PlaceCard2'),
    ]) {
      test('$reason: $name', () {
        expect(linesOf([DefinedComponent.named(name)]), ['$called()']);
      });
    }
  });

  group('the type', () {
    for (final (reason, schema, type) in <(String, Map<String, Object?>, String)>[
      ('a string', {'type': 'string'}, 'string'),
      ('a number', {'type': 'number'}, 'number'),
      ('an integer is a number', {'type': 'integer'}, 'number'),
      ('a boolean', {'type': 'boolean'}, 'boolean'),
      ('a schema without a type takes any value', {}, 'any'),
      ('an unknown type takes any value', {'type': 'tuple'}, 'any'),
      (
        'an enum of strings',
        {
          'enum': ['row', 'column'],
        },
        '"row" | "column"',
      ),
      (
        'an enum that is not only strings is read by its type',
        {
          'enum': ['a', 1],
          'type': 'string',
        },
        'string',
      ),
      (
        'an enum with null and no type takes any value',
        {
          'enum': ['a', null],
        },
        'any',
      ),
      ('an empty enum is read by its type', {'enum': <Object?>[], 'type': 'number'}, 'number'),
      ('an enum that is not a list is read by its type', {'enum': 'ab', 'type': 'number'}, 'number'),
      (
        'an enum comes before anyOf',
        {
          'enum': ['a'],
          'anyOf': [
            {'type': 'number'},
          ],
        },
        '"a"',
      ),
      ('a string const', {'const': 'open_url'}, '"open_url"'),
      ('a const that is not a string is read by its type', {'const': 1, 'type': 'number'}, 'number'),
      ('a const comes before the type', {'const': 'a', 'type': 'number'}, '"a"'),
      (
        'an array of its items',
        {
          'type': 'array',
          'items': {'type': 'number'},
        },
        'number[]',
      ),
      ('an array without items is an array of any', {'type': 'array'}, 'any[]'),
      (
        'an array of a union parenthesizes the union',
        {
          'type': 'array',
          'items': {
            'anyOf': [
              {'type': 'string'},
              {'type': 'number'},
            ],
          },
        },
        '(string | number)[]',
      ),
      (
        'an object with its fields',
        {
          'type': 'object',
          'properties': {
            'a': {'type': 'string'},
            'b': {'type': 'number'},
          },
          'required': ['a'],
        },
        '{a: string, b?: number}',
      ),
      (
        'an object with properties and additionalProperties has its fields only',
        {
          'type': 'object',
          'properties': {
            'a': {'type': 'string'},
          },
          'additionalProperties': {'type': 'number'},
        },
        '{a?: string}',
      ),
      (
        'an object with a schema for additionalProperties is a record',
        {
          'type': 'object',
          'additionalProperties': {'type': 'number'},
        },
        'Record<string, number>',
      ),
      (
        'an object with empty properties and a schema for additionalProperties is a record',
        {
          'type': 'object',
          'properties': <String, Object?>{},
          'additionalProperties': {'type': 'number'},
        },
        'Record<string, number>',
      ),
      (
        'an object with an empty schema for additionalProperties is a record of any',
        {'type': 'object', 'additionalProperties': <String, Object?>{}},
        'Record<string, any>',
      ),
      ('an object with nothing takes any value', {'type': 'object'}, 'any'),
      (
        'a list of a type and null is that type',
        {
          'type': ['string', 'null'],
        },
        'string',
      ),
      (
        'a list of null and a type is that type',
        {
          'type': ['null', 'number'],
        },
        'number',
      ),
      (
        'a list of one type is that type',
        {
          'type': ['boolean'],
        },
        'boolean',
      ),
      (
        'a list of two types besides null takes any value',
        {
          'type': ['string', 'number'],
        },
        'any',
      ),
      (
        'a list of null only takes any value',
        {
          'type': ['null'],
        },
        'any',
      ),
      (
        'an anyOf of one type besides null is that type',
        {
          'anyOf': [
            {'type': 'string'},
            {'type': 'null'},
          ],
        },
        'string',
      ),
      (
        'an anyOf of one option is that option',
        {
          'anyOf': [
            {'type': 'string'},
          ],
        },
        'string',
      ),
      (
        'an anyOf of several options is a union without null',
        {
          'anyOf': [
            {'type': 'string'},
            {'type': 'null'},
            {'type': 'number'},
          ],
        },
        'string | number',
      ),
      (
        'a oneOf is read like an anyOf',
        {
          'oneOf': [
            {'type': 'string'},
            {'type': 'number'},
          ],
        },
        'string | number',
      ),
      (
        'a union keeps the options that are arrays',
        {
          'anyOf': [
            {
              'type': 'array',
              'items': {'type': 'string'},
            },
            {'type': 'boolean'},
          ],
        },
        'string[] | boolean',
      ),
      (
        'an anyOf with an option that takes any value takes any value',
        {
          'anyOf': [
            {'type': 'string'},
            <String, Object?>{},
          ],
        },
        'any',
      ),
      (
        'an anyOf with an option that is not a schema takes any value',
        {
          'anyOf': [
            {'type': 'string'},
            5,
          ],
        },
        'any',
      ),
      (
        'an anyOf of null only takes any value',
        {
          'anyOf': [
            {'type': 'null'},
          ],
        },
        'any',
      ),
      ('an empty anyOf is read by its type', {'anyOf': <Object?>[], 'type': 'number'}, 'number'),
      (
        'an anyOf comes before the type',
        {
          'type': 'number',
          'anyOf': [
            {'type': 'string'},
          ],
        },
        'string',
      ),
    ]) {
      test('$reason: $type', () {
        expect(typeOf(schema), type);
      });
    }

    // What each keyword reads as when its value is none it can have.
    for (final (reason, type, schemas) in <(String, String, Iterable<Map<String, Object?>>)>[
      (
        'a type that names none',
        'any',
        [
          for (final value in _junk) {'type': value},
        ],
      ),
      (
        'an enum that is not a list of strings',
        'any',
        [
          for (final value in _junk) {'enum': value},
        ],
      ),
      (
        'a const that is not a string',
        'any',
        [
          for (final value in _junk)
            if (value is! String) {'const': value},
        ],
      ),
      (
        'an anyOf of no schemas',
        'any',
        [
          for (final value in _junk) {'anyOf': value},
        ],
      ),
      (
        'items that are no schema',
        'any[]',
        [
          for (final value in _junk) {'type': 'array', 'items': value},
        ],
      ),
      (
        'properties that are not an object',
        'any',
        [
          for (final value in _junk)
            if (value is! Map) {'type': 'object', 'properties': value},
        ],
      ),
      (
        'additionalProperties that are not a schema',
        'any',
        [
          for (final value in _junk)
            if (value is! Map) {'type': 'object', 'additionalProperties': value},
        ],
      ),
      (
        'a field that is not a schema',
        '{a?: any}',
        [
          for (final value in _junk)
            {
              'type': 'object',
              'properties': {'a': value},
            },
        ],
      ),
    ]) {
      test('$reason reads as $type', () {
        for (final schema in schemas) {
          expect(typeOf(schema), type, reason: '$schema');
        }
      });
    }

    test('arrays nested 20 levels deep are read as arrays', () {
      var schema = <String, Object?>{'type': 'string'};
      for (var i = 0; i < 20; i++) {
        schema = {'type': 'array', 'items': schema};
      }

      expect(typeOf(schema), 'string${'[]' * 20}');
    });
  });

  group('the parameters', () {
    test('are in the order of x-order', () {
      final component = DefinedComponent(
        AIUIComponentDefinition.fromJson(const {
          'name': 'place',
          'parameters': {
            'properties': {
              'a': {'type': 'string'},
              'b': {'type': 'string'},
              'c': {'type': 'string'},
            },
            'x-order': ['c', 'a', 'b'],
          },
        }),
      );

      expect(linesOf([component]), ['Place(c?: string, a?: string, b?: string)']);
    });

    test('are optional unless required or when they have a default', () {
      final component = ProbeComponent(
        'probe',
        const {
          'a': {'type': 'string'},
          'b': {'type': 'string'},
          'c': {'type': 'string', 'default': 'x'},
          'd': {'type': 'string', 'default': null},
        },
        required: ['a', 'c', 'd'],
      );

      expect(linesOf([component]), [startsWith('Probe(a: string, b?: string, c?: string, d?: string) — ')]);
    });
  });

  group('the fields of an object', () {
    for (final (reason, order, fields) in <(String, Object?, String)>[
      ('are in the order of x-order and then as written', ['c', 'a'], '{c?: any, a?: any, d?: any, b?: any}'),
      ('are as written without x-order', null, '{d?: any, a?: any, c?: any, b?: any}'),
      ('leave out an x-order name that is none of them', ['z', 'b'], '{b?: any, d?: any, a?: any, c?: any}'),
      ('are each written once when x-order names one twice', ['b', 'b', 'a'], '{b?: any, a?: any, d?: any, c?: any}'),
      ('ignore an x-order entry that is not a string', [1, null, 'b'], '{b?: any, d?: any, a?: any, c?: any}'),
    ]) {
      test(reason, () {
        expect(
          typeOf({
            'type': 'object',
            'properties': {'d': _any, 'a': _any, 'c': _any, 'b': _any},
            'x-order': ?order,
          }),
          fields,
        );
      });
    }

    test('are as written when x-order is not a list', () {
      for (final order in _junk.where((value) => value is! List)) {
        final schema = {
          'type': 'object',
          'properties': {'b': _any, 'a': _any},
          'x-order': order,
        };

        expect(typeOf(schema), '{b?: any, a?: any}', reason: '$order');
      }
    });

    test('are optional when required is not a list of their names', () {
      for (final required in [
        ..._junk.where((value) => value is! List),
        [1, null],
      ]) {
        final schema = {
          'type': 'object',
          'properties': {'a': _any},
          'required': required,
        };

        expect(typeOf(schema), '{a?: any}', reason: '$required');
      }
    });

    test('are required by the object they are in, not by the one around it', () {
      final component = ProbeComponent(
        'probe',
        const {
          'a': {
            'type': 'object',
            'properties': {
              'x': {'type': 'string'},
              'y': {'type': 'string'},
            },
            'required': ['y'],
          },
        },
        required: ['x'],
      );

      expect(linesOf([component]), [startsWith('Probe(a?: {x?: string, y: string}) — ')]);
    });

    test('are optional when they have a default', () {
      expect(
        typeOf({
          'type': 'object',
          'properties': {
            'a': {'type': 'number', 'default': 1},
          },
          'required': ['a'],
        }),
        '{a?: number}',
      );
    });
  });

  group('what it is for', () {
    for (final (reason, description, sentence) in [
      ('gets a period', 'A photo', 'A photo.'),
      ('gets no other period', 'A card.', 'A card.'),
      ('gets no period after an exclamation mark', 'A card!', 'A card!'),
      ('gets no period after a question mark', 'A card?', 'A card?'),
      ('gets no other period before whitespace', 'A card.  \n', 'A card.'),
      ('gets a period after a colon', 'A card:', 'A card:.'),
      ('is one line', '  A\n\tcard   with\r\nlines  ', 'A card with lines.'),
      ('has a no-break space collapsed like a space', 'A\u00A0\u00A0card\u00A0', 'A card.'),
      ('has an ideographic space collapsed like a space', '\u3000A\u3000\u3000card', 'A card.'),
    ]) {
      test(reason, () {
        expect(linesOf([DefinedComponent.named('place', description: description)]), ['Place() — $sentence']);
      });
    }

    test('is left out when it is blank', () {
      for (final description in ['', '   ', ' \n ']) {
        expect(linesOf([DefinedComponent.named('place', description: description)]), ['Place()']);
      }
    });

    test('is the description, then that of each parameter in order, then that of each event', () {
      const component = DefinedComponent(
        AIUIComponentDefinition(
          name: 'place',
          description: 'A card',
          parameters: [
            AIUIParameter.required('title', AIUIParameterType.string, description: 'The\n  title'),
            AIUIParameter.required('plain', AIUIParameterType.string),
            AIUIParameter.required('note', AIUIParameterType.string, description: 'A note!'),
          ],
          events: [
            AIUIComponentEvent(name: 'tap', description: 'The person taps'),
            AIUIComponentEvent(name: 'close', description: 'The person closes'),
          ],
        ),
      );

      expect(
        linesOf([component]).single,
        'Place(title: string, plain: string, note: string) — '
        'A card. title: The title. note: A note! The person taps. The person closes.',
      );
    });

    test('leaves no gap for the parts that are blank', () {
      const component = DefinedComponent(
        AIUIComponentDefinition(
          name: 'place',
          description: '  ',
          parameters: [AIUIParameter.required('title', AIUIParameterType.string, description: ' \n ')],
          events: [
            AIUIComponentEvent(name: 'open', description: ' \n '),
            AIUIComponentEvent(name: 'tap', description: 'Tap'),
          ],
        ),
      );

      expect(linesOf([component]), ['Place(title: string) — Tap.']);
    });

    test('leaves out a description in the schema of a parameter that is not a string', () {
      for (final description in _junk.where((value) => value is! String)) {
        final component = DefinedComponent(
          AIUIComponentDefinition(
            name: 'place',
            description: 'A card',
            parameters: [
              AIUIParameter.required('title', AIUIParameterType({'description': description})),
            ],
          ),
        );

        expect(linesOf([component]), ['Place(title: any) — A card.'], reason: '$description');
      }
    });
  });

  test('random schemas each give one line, with every parameter in order', () {
    final random = Random(20261106);
    final parameters = [
      for (var i = 0; i < 300; i++) [for (var j = 0; j < 4; j++) _randomSchema(random)],
    ];

    final lines = linesOf([
      for (final (i, schemas) in parameters.indexed)
        ProbeComponent(
          'random_$i',
          {for (final (j, schema) in schemas.indexed) 'p$j': schema},
          required: ['p0', 'p2'],
        ),
    ]);

    expect(lines, hasLength(300));
    for (final (i, line) in lines.indexed) {
      final schemas = parameters[i];
      expect(line, startsWith('Random$i(p0'), reason: '$schemas');
      expect(
        [for (final match in RegExp(r'p\d\??: ').allMatches(line.split(' — ').first)) match.group(0)],
        [
          for (final (j, schema) in schemas.indexed)
            if (j.isEven && !schema.containsKey('default')) 'p$j: ' else 'p$j?: ',
        ],
        reason: '$schemas',
      );
    }
  });
}

const _any = <String, Object?>{};

// JSON values of every type, none of which is a type, an enum, a list of
// schemas or a schema that says something.
const _junk = <Object?>[
  null,
  0,
  1.5,
  'text',
  '',
  true,
  false,
  <Object?>[],
  <Object?>[1, 'a', null],
  <Object?>[<String, Object?>{}],
  <String, Object?>{},
  <String, Object?>{'a': 1},
  <String, Object?>{'a': <String, Object?>{}},
];

const _keywords = [
  'type',
  'enum',
  'const',
  'anyOf',
  'oneOf',
  'items',
  'properties',
  'additionalProperties',
  'required',
  'default',
  'description',
  'x-order',
];

Map<String, Object?> _randomSchema(Random random) => {
  for (var i = 0; i < random.nextInt(5); i++) _keywords[random.nextInt(_keywords.length)]: _randomJson(random, 4),
};

Object? _randomJson(Random random, int depth) {
  return switch (random.nextInt(depth <= 0 ? 5 : 8)) {
    0 => null,
    1 => random.nextInt(10),
    2 => random.nextBool(),
    3 => ['string', 'number', 'integer', 'boolean', 'array', 'object', 'null', 'a', 'b', ''][random.nextInt(10)],
    4 => random.nextDouble(),
    5 => [for (var i = 0; i < random.nextInt(4); i++) _randomJson(random, depth - 1)],
    _ => {
      for (var i = 0; i < random.nextInt(5); i++)
        _keywords[random.nextInt(_keywords.length)]: _randomJson(random, depth - 1),
    },
  };
}
