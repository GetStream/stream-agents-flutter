import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';

// What an app component gets for its one parameter, `value`, of each type it
// can describe, and the problem the agent is told of when it doesn't fit.
void main() {
  const text = {'type': 'string'};
  const number = {'type': 'number'};

  for (final (type, schema, argument, received) in <(String, Map<String, Object?>, String, Object?)>[
    ('a string', text, '"a"', 'a'),
    ('a number', number, '2.5', 2.5),
    ('a boolean', {'type': 'boolean'}, 'true', true),
    ('a const', {'const': 'a'}, '"a"', 'a'),
    ('a list', {'type': 'array', 'items': number}, '[1, 2]', [1, 2]),
    (
      'a record, whatever its values',
      {'type': 'object', 'additionalProperties': number},
      '{a: 1, b: "x"}',
      {'a': 1, 'b': 'x'},
    ),
    (
      'any value',
      {},
      '[{a: 1}, "b"]',
      [
        {'a': 1},
        'b',
      ],
    ),
  ]) {
    testWidgets('$type is received', (tester) async {
      final probe = ProbeComponent('probe', {'value': schema});
      final reply = await pumpReply(tester, 'root = Card([Probe($argument)])', components: [probe]);

      expect(probe.received.single, {'value': received});
      expect(reply.errors, isEmpty);
    });
  }

  for (final (type, schema, argument, path, problem, received)
      in <(String, Map<String, Object?>, String, String, String, Map<String, Object?>)>[
        ('a string', text, '5', '/value', 'string but got number', {}),
        ('a number', number, '"5"', '/value', 'number but got string', {}),
        ('a boolean', {'type': 'boolean'}, '"true"', '/value', 'boolean but got string', {}),
        (
          'a type that may be null',
          {
            'type': ['string', 'null'],
          },
          '5',
          '/value',
          'string but got number',
          {},
        ),
        (
          'an anyOf of one type and null',
          {
            'anyOf': [
              number,
              {'type': 'null'},
            ],
          },
          '"5"',
          '/value',
          'number but got string',
          {},
        ),
        ('a list', {'type': 'array', 'items': text}, '"a"', '/value', 'array but got string', {}),
        (
          'a record',
          {'type': 'object', 'additionalProperties': number},
          '5',
          '/value',
          'object but got number',
          {},
        ),
      ]) {
    testWidgets('$type that the argument $argument does not fit is reported and left out', (tester) async {
      final probe = ProbeComponent('probe', {'value': schema});
      final reply = await pumpReply(tester, 'root = Card([Probe($argument)])', components: [probe]);

      expect(probe.received.single, received);
      final error = reply.errors.single;
      expect((error.code, error.component, error.path), (OpenUIErrorCode.typeMismatch, 'Probe', path));
      expect(error.message, 'field "$path" expects $problem');
    });
  }

  for (final (reason, schema, arguments, received, problems)
      in <(String, Map<String, Object?>, String, Object?, List<String>)>[
        ('is received when the argument is left out', {'type': 'string', 'default': 'm'}, '', 'm', []),
        ('is received for null', {'type': 'string', 'default': 'm'}, 'null', 'm', []),
        ('gives way to an argument', {'type': 'string', 'default': 'm'}, '"s"', 's', []),
        (
          'is received for an argument that does not fit',
          {
            'enum': ['s', 'm'],
            'default': 'm',
          },
          '"x"',
          'm',
          ['/value'],
        ),
        (
          'can be a list',
          {
            'type': 'array',
            'default': ['x'],
          },
          '',
          ['x'],
          [],
        ),
        ('can be null', {'type': 'string', 'default': null}, '', null, []),
      ]) {
    testWidgets('the default of a parameter $reason', (tester) async {
      final probe = ProbeComponent('probe', {'value': schema}, required: ['value']);
      final reply = await pumpReply(tester, 'root = Card([Probe($arguments)])', components: [probe]);

      expect(probe.received.single['value'], received);
      expect(reply.errors.map((error) => error.path), problems);
    });
  }

  testWidgets('the fields an object leaves out get their defaults, also null ones', (tester) async {
    final probe = ProbeComponent('probe', const {
      'value': {
        'type': 'object',
        'properties': {
          'a': {'type': 'string', 'default': 'x'},
          'b': {'type': 'string', 'default': null},
          'c': text,
        },
      },
    });
    final reply = await pumpReply(tester, 'root = Card([Probe({})])', components: [probe]);

    expect(probe.received.single['value'], {'a': 'x', 'b': null});
    expect(reply.errors, isEmpty);
  });
}
