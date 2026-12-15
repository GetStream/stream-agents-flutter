import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:test/test.dart';

void main() {
  group('ToolParam', () {
    test(
      'builds JSON Schema with required defaults, optional params, enums, lists, objects, and raw',
      () {
        final schema = ToolParam.toSchema(const {
          'title': ToolParam.string('What to remind the user about'),
          'priority': ToolParam.string('Priority level', values: ['low', 'medium', 'high']),
          'limit': ToolParam.integer('Maximum items', required: false),
          'amount': ToolParam.number('Refund amount'),
          'urgent': ToolParam.boolean('Send immediately', required: false),
          'tags': ToolParam.list('Labels', items: ToolParam.string('')),
          'address': ToolParam.object(
            'Shipping address',
            required: false,
            properties: {
              'city': ToolParam.string('City name'),
              'zip': ToolParam.string('Postal code', required: false),
            },
          ),
          'rating': ToolParam.raw({'type': 'integer', 'minimum': 1, 'maximum': 5}),
        });

        expect(schema, {
          'type': 'object',
          'properties': {
            'title': {'type': 'string', 'description': 'What to remind the user about'},
            'priority': {
              'type': 'string',
              'description': 'Priority level',
              'enum': ['low', 'medium', 'high'],
            },
            'limit': {'type': 'integer', 'description': 'Maximum items'},
            'amount': {'type': 'number', 'description': 'Refund amount'},
            'urgent': {'type': 'boolean', 'description': 'Send immediately'},
            'tags': {
              'type': 'array',
              'description': 'Labels',
              'items': {'type': 'string'},
            },
            'address': {
              'type': 'object',
              'description': 'Shipping address',
              'properties': {
                'city': {'type': 'string', 'description': 'City name'},
                'zip': {'type': 'string', 'description': 'Postal code'},
              },
              'required': ['city'],
            },
            'rating': {'type': 'integer', 'minimum': 1, 'maximum': 5},
          },
          'required': ['title', 'priority', 'amount', 'tags', 'rating'],
        });
      },
    );

    test('supports value equality', () {
      const a = ToolParam.string('City', values: ['NYC', 'AMS']);
      const b = ToolParam.string('City', values: ['NYC', 'AMS']);
      const c = ToolParam.string('City', required: false, values: ['NYC', 'AMS']);

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
    });
  });

  group('ToolArguments', () {
    test('reads typed values and optional values', () {
      const args = ToolArguments({
        'title': 'Call dentist',
        'count': 3,
        'whole_double': 4.0,
        'amount': 12.5,
        'urgent': true,
        'tags': ['health', 'todo'],
        'meta': {'city': 'Boulder'},
      });

      expect(args.string('title'), 'Call dentist');
      expect(args.stringOrNull('missing'), isNull);
      expect(args.integer('count'), 3);
      expect(args.integer('whole_double'), 4);
      expect(args.integerOrNull('missing'), isNull);
      expect(args.number('amount'), 12.5);
      expect(args.number('count'), 3.0);
      expect(args.numberOrNull('missing'), isNull);
      expect(args.boolean('urgent'), isTrue);
      expect(args.booleanOrNull('missing'), isNull);
      expect(args.strings('tags'), ['health', 'todo']);
      expect(args.stringsOrNull('missing'), isNull);
      expect(args.object('meta').string('city'), 'Boulder');
      expect(args.objectOrNull('missing'), isNull);
      expect(args['title'], 'Call dentist');
    });

    test('throws descriptive ArgumentError on missing or mismatched types', () {
      const args = ToolArguments({
        'count': 'three',
        'fraction': 1.5,
        'tags': ['ok', 2],
      });

      expect(() => args.string('title'), throwsA(isA<ArgumentError>()));
      expect(() => args.integer('count'), throwsA(isA<ArgumentError>()));
      expect(() => args.integer('fraction'), throwsA(isA<ArgumentError>()));
      expect(() => args.number('count'), throwsA(isA<ArgumentError>()));
      expect(() => args.boolean('count'), throwsA(isA<ArgumentError>()));
      expect(() => args.strings('tags'), throwsA(isA<ArgumentError>()));
      expect(() => args.object('count'), throwsA(isA<ArgumentError>()));
    });
  });

  group('AgentTool', () {
    test('supports ToolParam parameters, sync handlers, and typed argument accessors', () async {
      final tool = AgentTool(
        name: 'save_reminder',
        description: 'Save a reminder.',
        parameters: const {
          'title': ToolParam.string('What to remind the user about'),
          'when': ToolParam.string('When it is due', required: false),
        },
        approval: const ToolApproval('Save this reminder?', reasonArgument: 'title'),
        run: (args) {
          final title = args.string('title');
          final when = args.stringOrNull('when');
          return when == null ? 'Saved "$title".' : 'Saved "$title" for $when.';
        },
      );

      expect(tool.parameters, {
        'type': 'object',
        'properties': {
          'title': {'type': 'string', 'description': 'What to remind the user about'},
          'when': {'type': 'string', 'description': 'When it is due'},
        },
        'required': ['title'],
      });
      expect(tool.approval?.title, 'Save this reminder?');

      final output = await tool.run({'title': 'Buy milk', 'when': '5pm'});
      expect(output, const ToolOutput(text: 'Saved "Buy milk" for 5pm.'));
    });

    test('supports empty parameters map for zero-argument tools', () {
      final tool = AgentTool(
        name: 'get_time',
        description: 'Current time.',
        parameters: const {},
        run: (_) => 'noon',
      );
      expect(tool.parameters, {
        'type': 'object',
        'properties': <String, Object?>{},
        'required': <String>[],
      });
    });

    test('supports parameters on withPictures, typed, and typedWithPictures', () async {
      final photoTool = AgentTool.withPictures(
        name: 'snap',
        description: 'Take a photo.',
        parameters: const {'label': ToolParam.string('Caption')},
        run: (args) => ToolOutput(
          text: args.string('label'),
          images: const [AgentImage('https://example.com/a.jpg')],
        ),
      );
      expect(photoTool.parameters?['required'], ['label']);
      expect((await photoTool.run({'label': 'desk'})).text, 'desk');

      final typedTool = AgentTool.typed<String>(
        name: 'greet',
        description: 'Greet someone.',
        parameters: const {'name': ToolParam.string('Person name')},
        fromJson: (args) => args.string('name'),
        run: (name) => 'Hello, $name!',
      );
      expect(typedTool.parameters?['required'], ['name']);
      expect((await typedTool.run({'name': 'Ada'})).text, 'Hello, Ada!');
    });
  });
}
