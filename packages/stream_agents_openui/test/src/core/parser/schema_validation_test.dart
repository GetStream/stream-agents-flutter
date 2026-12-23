import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';

const _string = {'type': 'string'};
const _number = {'type': 'number'};
const _strings = {'type': 'array', 'items': _string};

// The app components of the tests, each named after what it takes.
List<ProbeComponent> _boxes() => [
  ProbeComponent('obj_box', const {
    'info': {
      'type': 'object',
      'properties': {'author': _string, 'views': _number},
      'required': ['author'],
      'x-order': ['author', 'views'],
    },
  }),
  ProbeComponent('arr_box', const {
    'rows': {
      'type': 'array',
      'items': {
        'type': 'object',
        'properties': {'label': _string, 'value': _number},
        'required': ['label'],
        'x-order': ['label', 'value'],
      },
    },
  }),
  ProbeComponent('tag_box', const {'tags': _strings}),
  ProbeComponent('enum_box', const {
    'status': {
      'enum': ['active', 'inactive'],
    },
  }),
  ProbeComponent('const_box', const {
    'status': {'const': 'fixed'},
  }),
  ProbeComponent('any_box', const {
    'combo': {
      'anyOf': [_string, _number],
    },
  }),
  ProbeComponent('scalar_box', const {
    'title': _string,
    'count': {'type': 'integer'},
    'flag': {'type': 'boolean'},
  }),
  ProbeComponent('list_box', const {
    'children': {'type': 'array'},
  }),
  ProbeComponent('req_scalar', const {'title': _string}, required: const ['title']),
  ProbeComponent('def_box', const {
    'theme': {'type': 'string', 'default': 'dark'},
  }),
  ProbeComponent(
    'chart_box',
    const {
      'labels': _strings,
      'variant': {
        'enum': ['grouped', 'stacked'],
      },
    },
    required: const ['labels'],
  ),
  ProbeComponent('nest_def_box', const {
    'cfg': {
      'type': 'object',
      'properties': {
        'mode': {
          'enum': ['fast', 'slow'],
          'default': 'fast',
        },
        'retries': {'type': 'number', 'default': 3},
      },
      'x-order': ['mode', 'retries'],
    },
  }),
  ProbeComponent(
    'typed_box',
    const {
      'a': _string,
      'b': {'type': 'integer'},
      'c': {'type': 'boolean'},
      'd': {'type': 'array'},
      'e': {
        'type': 'object',
        'properties': {'x': _string},
      },
      'f': {
        'enum': ['p', 'q'],
      },
      'g': {'const': 'r'},
      'h': <String, Object?>{},
    },
    required: const ['a'],
  ),
];

typedef _Read = ({Map<String, Object?>? arguments, List<OpenUIError> errors});

// What the component [call] calls received as the root of a reply with the
// lines of [statements], null when it was dropped, and the reply's errors.
Future<_Read> _read(WidgetTester tester, String call, {String statements = ''}) async {
  final boxes = _boxes();
  final reply = await pumpReply(tester, 'root = $call\n$statements'.trimRight(), components: boxes);
  final received = [for (final box in boxes) ...box.received];
  return (arguments: received.lastOrNull, errors: reply.errors);
}

typedef _Problem = (OpenUIErrorCode code, String component, String path, String message);

List<_Problem> _problems(_Read read) => [
  for (final error in read.errors) (error.code, error.component!, error.path!, error.message),
];

_Problem _mismatch(String component, String path, String expected, String actual) {
  return (OpenUIErrorCode.typeMismatch, component, path, 'field "$path" expects $expected but got $actual');
}

void main() {
  group('is kept as written, with nothing reported:', () {
    for (final (what, call, expected) in <(String, String, Map<String, Object?>)>[
      (
        'a valid object',
        'ObjBox({author: "ann", views: 3})',
        {
          'info': {'author': 'ann', 'views': 3},
        },
      ),
      (
        'keys the schema does not name',
        'ObjBox({author: "a", bonus: 99})',
        {
          'info': {'author': 'a', 'bonus': 99},
        },
      ),
      (
        'a call in a number slot',
        'ObjBox({author: "a", views: @Sum([1, 2])})',
        {
          'info': {'author': 'a', 'views': 3},
        },
      ),
      (
        'an expression in a list of strings',
        'TagBox(["a", 1 + 1])',
        {
          'tags': ['a', 2],
        },
      ),
      (
        'anything in a slot for several types',
        'AnyBox({anything: true})',
        {
          'combo': {'anything': true},
        },
      ),
      ('a value of another type in a slot for several types', 'AnyBox(true)', {'combo': true}),
      (
        'any items of a list without an item schema',
        'ListBox([1, "a", true])',
        {
          'children': [1, 'a', true],
        },
      ),
      ('a fraction in an integer slot', 'ScalarBox("a", 1.5)', {'title': 'a', 'count': 1.5}),
      (
        'an object in an enum slot',
        'EnumBox({a: 1})',
        {
          'status': {'a': 1},
        },
      ),
      ('an enum value', 'EnumBox("inactive")', {'status': 'inactive'}),
      ('null in an optional slot', 'ObjBox(null)', {}),
      ('a missing optional argument', 'ObjBox()', {}),
    ]) {
      testWidgets(what, (tester) async {
        final read = await _read(tester, call);

        expect(read.arguments, expected);
        expect(read.errors, isEmpty);
      });
    }
  });

  group('is reported and left out:', () {
    for (final (what, call, expected, problems) in <(String, String, Map<String, Object?>, List<_Problem>)>[
      (
        'an invalid optional key',
        'ObjBox({author: "ann", views: "lots"})',
        {
          'info': {'author': 'ann'},
        },
        [_mismatch('ObjBox', '/info/views', 'number', 'string')],
      ),
      (
        'an object missing a required key',
        'ObjBox({views: 3})',
        {},
        [
          (OpenUIErrorCode.missingRequired, 'ObjBox', '/info/author', 'missing required field "/info/author"'),
        ],
      ),
      (
        'an object with a null required key',
        'ObjBox({author: null, views: 3})',
        {},
        [
          (OpenUIErrorCode.nullRequired, 'ObjBox', '/info/author', 'required field "/info/author" cannot be null'),
        ],
      ),
      (
        'an object with an invalid required key',
        'ObjBox({author: {first: "a"}, views: 3})',
        {},
        [
          _mismatch('ObjBox', '/info/author', 'string', 'object'),
        ],
      ),
      ('a string where an object goes', 'ObjBox("hello")', {}, [_mismatch('ObjBox', '/info', 'object', 'string')]),
      ('a number where a list goes', 'TagBox(42)', {}, [_mismatch('TagBox', '/tags', 'array', 'number')]),
      (
        'an object where a string goes',
        r'ScalarBox({a: $x})',
        {},
        [
          _mismatch('ScalarBox', '/title', 'string', 'object'),
        ],
      ),
      (
        'a string in an integer slot',
        'ScalarBox("a", "3")',
        {'title': 'a'},
        [
          _mismatch('ScalarBox', '/count', 'number', 'string'),
        ],
      ),
      (
        'a number in a boolean slot',
        'ScalarBox("a", 3, 1)',
        {'title': 'a', 'count': 3},
        [
          _mismatch('ScalarBox', '/flag', 'boolean', 'number'),
        ],
      ),
      (
        'a value an enum does not list',
        'EnumBox("loose")',
        {},
        [
          _mismatch('EnumBox', '/status', 'one of ["active", "inactive"]', '"loose"'),
        ],
      ),
      (
        'a value other than the constant',
        'ConstBox("loose")',
        {},
        [
          _mismatch('ConstBox', '/status', 'one of ["fixed"]', '"loose"'),
        ],
      ),
      (
        'a list item of the wrong type',
        'TagBox(["a", 2, "c"])',
        {
          'tags': ['a', 'c'],
        },
        [_mismatch('TagBox', '/tags/1', 'string', 'number')],
      ),
      (
        'a list item missing a required key',
        'ArrBox([{label: "a", value: 1}, {value: 2}])',
        {
          'rows': [
            {'label': 'a', 'value': 1},
          ],
        },
        [(OpenUIErrorCode.missingRequired, 'ArrBox', '/rows/1/label', 'missing required field "/rows/1/label"')],
      ),
      (
        'every wrong part of a list',
        'ArrBox([{label: 1}, {value: "x"}, {label: "a", value: "x"}])',
        {
          'rows': [
            {'label': 'a'},
          ],
        },
        [
          _mismatch('ArrBox', '/rows/0/label', 'string', 'number'),
          (OpenUIErrorCode.missingRequired, 'ArrBox', '/rows/1/label', 'missing required field "/rows/1/label"'),
          _mismatch('ArrBox', '/rows/1/value', 'number', 'string'),
          _mismatch('ArrBox', '/rows/2/value', 'number', 'string'),
        ],
      ),
      (
        'a component in an enum slot',
        'ChartBox(["a"], CardHeader("x"))',
        {
          'labels': ['a'],
        },
        [_mismatch('ChartBox', '/variant', 'string', 'component "CardHeader"')],
      ),
      (
        'a component in a list of strings',
        'TagBox(["a", CardHeader("x"), "b"])',
        {
          'tags': ['a', 'b'],
        },
        [_mismatch('TagBox', '/tags/1', 'string', 'component "CardHeader"')],
      ),
      (
        'a misplaced component, after its own error',
        'ObjBox({author: CardHeader(9)})',
        {},
        [
          _mismatch('CardHeader', '/title', 'string', 'number'),
          _mismatch('ObjBox', '/info/author', 'string', 'component "CardHeader"'),
        ],
      ),
    ]) {
      testWidgets(what, (tester) async {
        final read = await _read(tester, call);

        expect(read.arguments, expected);
        expect(_problems(read), problems);
      });
    }
  });

  group('drops the component when it is required:', () {
    for (final (what, call, problem) in [
      ('a value of the wrong type', 'ReqScalar(5)', _mismatch('ReqScalar', '/title', 'string', 'number')),
      (
        'a component where data goes',
        'ChartBox(CardHeader("x"), "grouped")',
        _mismatch('ChartBox', '/labels', 'array', 'component "CardHeader"'),
      ),
    ]) {
      testWidgets(what, (tester) async {
        final read = await _read(tester, call);

        expect(read.arguments, isNull);
        expect(_problems(read).first, problem);
      });
    }
  });

  group('takes its default:', () {
    for (final (what, call, expected, paths) in <(String, String, Map<String, Object?>, List<String>)>[
      ('an invalid argument, reported', 'DefBox(5)', {'theme': 'dark'}, ['/theme']),
      ('a missing argument', 'DefBox()', {'theme': 'dark'}, []),
      (
        'an invalid enum value in an object, reported',
        'NestDefBox({mode: "warp", retries: 1})',
        {
          'cfg': {'mode': 'fast', 'retries': 1},
        },
        ['/cfg/mode'],
      ),
      (
        'an invalid number in an object, reported',
        'NestDefBox({mode: "slow", retries: "many"})',
        {
          'cfg': {'mode': 'slow', 'retries': 3},
        },
        ['/cfg/retries'],
      ),
      (
        'a missing key of an object',
        'NestDefBox({retries: 2})',
        {
          'cfg': {'mode': 'fast', 'retries': 2},
        },
        [],
      ),
      (
        'a null key of an object',
        'NestDefBox({mode: null, retries: 2})',
        {
          'cfg': {'mode': 'fast', 'retries': 2},
        },
        [],
      ),
    ]) {
      testWidgets(what, (tester) async {
        final read = await _read(tester, call);

        expect(read.arguments, expected);
        expect(read.errors.map((error) => (error.code, error.path)), [
          for (final path in paths) (OpenUIErrorCode.typeMismatch, path),
        ]);
      });
    }
  });

  testWidgets('a type mismatch comes before the extra arguments', (tester) async {
    final read = await _read(tester, 'ScalarBox(1, 1, true, "extra")');

    expect(read.errors.map((error) => error.code), [OpenUIErrorCode.typeMismatch, OpenUIErrorCode.excessArgs]);
  });

  testWidgets('an error is attributed to the statement that holds the component', (tester) async {
    final read = await _read(tester, 'ListBox([inner])', statements: 'inner = ObjBox({author: "ann", views: "lots"})');
    final error = read.errors.single;

    expect((error.component, error.statementId), ('ObjBox', 'inner'));
  });

  group('the signature in a message', () {
    for (final (call, signature) in [
      (
        'TypedBox()',
        'TypedBox(a*: string, b: number, c: boolean, d: array, e: object, f: "p"|"q", g: "r", h)',
      ),
      ('Form("f")', 'Form(name*: string, buttons*: Buttons, fields*: array)'),
    ]) {
      testWidgets('describes each argument by its type ($call)', (tester) async {
        final read = await _read(tester, call);

        expect(read.errors.single.message, endsWith(' — signature: $signature'));
      });
    }
  });

  group('a slot for components', () {
    testWidgets('takes components, with nothing reported', (tester) async {
      final read = await _read(tester, 'Card([Buttons([Button("one"), Button("two")])])');

      expect(find.text('one'), findsOneWidget);
      expect(find.text('two'), findsOneWidget);
      expect(read.errors, isEmpty);
    });

    testWidgets('drops data, and reports it by its kind', (tester) async {
      final read = await _read(tester, 'Card([Buttons([Button("one"), {text: "a"}, "b", 3, [Button("two")]])])');

      expect(find.text('one'), findsOneWidget);
      expect(find.text('two'), findsNothing);
      expect(_problems(read), [
        _mismatch('Buttons', '/buttons/1', 'Button', 'plain object'),
        _mismatch('Buttons', '/buttons/2', 'Button', 'string'),
        _mismatch('Buttons', '/buttons/3', 'Button', 'number'),
        _mismatch('Buttons', '/buttons/4', 'Button', 'array'),
      ]);
    });

    testWidgets('drops data reached through a reference, reported at its index', (tester) async {
      final read = await _read(tester, 'Card([Buttons(items)])', statements: 'items = [Button("one"), {text: "a"}]');

      expect(find.text('one'), findsOneWidget);
      expect(_problems(read), [_mismatch('Buttons', '/buttons/1', 'Button', 'plain object')]);
    });

    testWidgets('names every component it takes', (tester) async {
      final read = await _read(tester, 'Card([Form("f", Buttons([]), [FormControl("Name", "text")])])');

      expect(_problems(read), [
        _mismatch(
          'FormControl',
          '/input',
          'Input | TextArea | Select | DatePicker | Slider | CheckBoxGroup | RadioGroup | Chips | OptionCards',
          'string',
        ),
      ]);
    });
  });

  group('in a reply cut off', () {
    for (final (what, call, expected, paths) in <(String, String, Map<String, Object?>, List<String>)>[
      (
        'a missing required key is not reported',
        'ObjBox({views: 3 ',
        {
          'info': {'views': 3},
        },
        [],
      ),
      ('an enum value is not checked', 'EnumBox("bogus" ', {'status': 'bogus'}, []),
      (
        'a scalar of the wrong type is still reported',
        'ObjBox({author: "a", views: "lots" ',
        {
          'info': {'author': 'a'},
        },
        ['/info/views'],
      ),
    ]) {
      testWidgets(what, (tester) async {
        final read = await _read(tester, call);

        expect(read.arguments, expected);
        expect(read.errors.map((error) => error.path), paths);
      });
    }
  });
}
