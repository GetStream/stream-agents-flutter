import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import 'app_component_lines.dart';
import 'instructions_test_support.dart';

const _changing = 'It changes something: use it only in Mutation(), which runs when the person taps.';

// The section that teaches the agent's model [tools].
String _section(List<AIUIToolDefinition> tools) => sectionOf(instructionsOf(tools: tools), 'Available Tools');

// The signature the tool `a` is listed with when it takes [inputSchema].
String _signature(Map<String, Object?>? inputSchema) {
  final section = _section([AIUIToolDefinition(name: 'a', inputSchema: inputSchema)]);
  return section.split('\n').firstWhere((line) => line.startsWith('- a(')).substring(2);
}

void main() {
  test('tools are listed in order with their arguments, what they do and how to run them', () {
    final section = _section(const [
      AIUIToolDefinition(
        name: 'search',
        description: 'Finds trips.',
        isReadOnly: true,
        inputSchema: {
          'type': 'object',
          'properties': {
            'query': {'type': 'string'},
            'limit': {'type': 'number'},
          },
          'required': ['query'],
        },
      ),
      AIUIToolDefinition(name: 'book_trip', description: 'Books a trip.'),
      AIUIToolDefinition(name: 'reset'),
    ]);

    expect(
      section,
      '\n'
      'Use these with Query() for read operations or Mutation() for write operations. The LLM decides which is '
      "appropriate based on the tool's purpose.\n"
      '\n'
      '- search(query: string, limit?: number) → any\n'
      '  Finds trips. Read-only: use it in Query() or Mutation().\n'
      '- book_trip() → any\n'
      '  Books a trip. $_changing\n'
      '- reset() → any\n'
      '  $_changing\n'
      '\n'
      '### Default values for Query results\n'
      '\n'
      'Use these shapes as minimal Query defaults:\n'
      '- search: `null`\n'
      '- book_trip: `null`\n'
      '- reset: `null`\n'
      '\n'
      'CRITICAL: Use ONLY the tools listed above in Query() and Mutation() calls. Do NOT invent or guess tool '
      "names. If the user asks for functionality that doesn't match any available tool, use realistic mock "
      'data instead of fabricating a tool call.\n',
    );
  });

  group('the arguments of a tool', () {
    const text = {'type': 'string'};
    for (final (description, schema, signature) in <(String, Map<String, Object?>?, String)>[
      ('are none without a schema', null, 'a()'),
      ('are none when the schema has no properties', {'type': 'object'}, 'a()'),
      (
        'are optional when required does not name them',
        {
          'properties': {'x': text, 'y': text},
          'required': ['y'],
        },
        'a(x?: string, y: string)',
      ),
      (
        'are all optional when required is not a list',
        {
          'properties': {'x': text},
          'required': 'x',
        },
        'a(x?: string)',
      ),
      (
        'have the types of their schemas',
        {
          'properties': {
            's': text,
            'e': {
              'type': 'string',
              'enum': ['x', 'y'],
            },
            'n': {'type': 'number'},
            'i': {'type': 'integer'},
            'b': {'type': 'boolean'},
            'l': {'type': 'array', 'items': text},
            'u': {'type': 'array'},
            'o': {'type': 'object'},
            'z': <String, Object?>{},
          },
        },
        'a(s?: string, e?: "x" | "y", n?: number, i?: number, b?: boolean, l?: string[], u?: any[], o?: object, '
            'z?: any)',
      ),
      (
        'take anything when their schema is not one',
        {
          'properties': {'x': 5},
        },
        'a(x?: any)',
      ),
      (
        'show the fields of an object, and which are optional',
        {
          'properties': {
            'o': {
              'type': 'object',
              'properties': {
                'x': text,
                'y': {'type': 'number'},
              },
              'required': ['x'],
            },
          },
          'required': ['o'],
        },
        'a(o: {x: string, y?: number})',
      ),
    ]) {
      test(description, () => expect(_signature(schema), '$signature → any'));
    }

    test('nested deeper than JSON may be are written as any, quickly', () {
      var schema = <String, Object?>{'type': 'string'};
      for (var i = 0; i < 100000; i++) {
        schema = {'type': 'array', 'items': schema};
      }
      final stopwatch = Stopwatch()..start();

      final signature = _signature({
        'properties': {'x': schema},
      });

      expect(signature, matches(RegExp(r'^a\(x\?: any(\[\])+\) → any$')));
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 5)));
    });
  });
}
