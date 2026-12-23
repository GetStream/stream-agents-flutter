import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import '../../openui_test_reply.dart';
import '../openui_program_test_support.dart';

void main() {
  test('the fixture has 6 cases of each kind', () {
    expect([_chains(), _nestings(), _referenceChains()], everyElement(hasLength(6)));
  });

  for (final (length, kept) in _chains()) {
    testWidgets('a chain of $length operators is ${kept ? 'kept' : 'read as null'}', (tester) async {
      final (:title, stack: _, :reply) = await _show(tester, 'root = Title("a"${' + "b"' * length})');

      expect(title.received, hasLength(kept ? 1 : 0));
      expect(reply.errors.map((error) => error.code), [if (!kept) OpenUIErrorCode.nullRequired]);
    });
  }

  for (final (depth, levels, leafKept) in _nestings()) {
    testWidgets(
      '$depth levels of brackets keep $levels levels${leafKept ? ' and the value' : ', the innermost null'}',
      (
        tester,
      ) async {
        final items = await _items(tester, 'root = Stack(${'[' * depth}1${']' * depth})');

        expect(_levels(items), (levels, leafKept ? 1 : null));
      },
    );
  }

  for (final (length, levels, leafKept) in _referenceChains()) {
    testWidgets('a chain of $length references keeps $levels levels${leafKept ? ' and its component' : ''}', (
      tester,
    ) async {
      final (kept, leaf) = _levels(await _items(tester, _referenceChain(length)));

      expect((kept, leaf is Map && leaf['typeName'] == 'Title'), (levels, leafKept));
    });
  }

  testWidgets('a chain of 10,000 references does not overflow the stack', (tester) async {
    final (levels, innermost) = _levels(await _items(tester, _referenceChain(10000)));

    expect([levels, innermost], [127, isEmpty]);
  });

  testWidgets('a chain of 10,000 member reads does not overflow the stack', (tester) async {
    final (:title, stack: _, :reply) = await _show(tester, 'root = Title(a${'.b' * 10000})');

    expect(title.received, isEmpty);
    expect(reply.errors.map((error) => error.code), [OpenUIErrorCode.nullRequired]);
  });

  testWidgets('past the depth limit, the rest of the statement is dropped', (tester) async {
    final deep = '${'[' * 300}1${']' * 300}';

    expect(await _items(tester, 'root = Stack([$deep, "after"])'), hasLength(1));
  });

  testWidgets('6,000 uses of a reference, about 18,000 nodes, are resolved whole', (tester) async {
    expect(await _items(tester, _manyUses(6000)), hasLength(6000));
  });

  testWidgets('7,000 uses of a reference, about 21,000 nodes, go past the budget of 20,000', (tester) async {
    expect((await _items(tester, _manyUses(7000)))! as List, hasLength(inExclusiveRange(6000, 7000)));
  });

  testWidgets('a root that uses up the node budget leaves state values and queries intact', (tester) async {
    final tool = TestTool('tool', output: 1);
    final uses = List.filled(7000, 'item').join(', ');
    final (:stack, title: _, reply: _) = await _show(
      tester,
      '\$mode = "dark"\nq = Query("tool", {a: 1}, 0)\nroot = Stack([\$mode, $uses])\nitem = Title("x")',
      tools: [tool],
    );
    await tester.pumpAndSettle();

    expect((stack.received.last['children']! as List).first, 'dark');
    expect(tool.runs.single.arguments, {'a': 1});
  });

  testWidgets('the state values share one node budget, so many of them stop at it', (tester) async {
    // Each `$sN = big` costs about 101 nodes, so 300 of them need about 30,000.
    final big = List.generate(100, (i) => '$i').join(', ');
    final states = [for (var i = 0; i < 300; i += 1) '\$s$i = big'];
    final items = await _items(tester, [r'root = Stack([$s0, $s299])', 'big = [$big]', ...states].join('\n'));

    expect(items, [hasLength(100), null]);
  });

  testWidgets('references that double at each of 30 levels still show a root, within the node budget', (tester) async {
    final items = await _items(
      tester,
      [
        'root = Stack([a30])',
        'a0 = Title("x")',
        for (var i = 1; i <= 30; i += 1) 'a$i = Stack([a${i - 1}, a${i - 1}])',
      ].join('\n'),
    );

    expect(_components(items), inInclusiveRange(1, 20000));
  });

  // Work that doubled with every call another is nested in would never end.
  group('calls nested 40 deep are read once each', () {
    final nested = '${'@Count(' * 40}x${')' * 40}';

    testWidgets('in an argument', (tester) async {
      expect(await _items(tester, 'root = Stack($nested)'), 0);
    });

    testWidgets('in a root picked by a ternary', (tester) async {
      expect(await _items(tester, 'root = \$t ? Title("b") : Stack("" + $nested)'), '0');
    });

    testWidgets("in a query's arguments", (tester) async {
      final tool = TestTool('tool', output: 1);
      await _show(tester, 'q = Query("tool", {a: $nested}, 0)\nroot = Stack([])', tools: [tool]);
      await tester.pumpAndSettle();

      expect(tool.runs.single.arguments, {'a': 0});
    });
  });

  testWidgets('a step an app component is given grows linearly with the calls nested in it', (tester) async {
    final nested = '${'@Count(' * 16}x${')' * 16}';
    final (:stack, title: _, reply: _) = await _show(tester, 'root = Stack(@Set(\$p, $nested))');

    expect(jsonEncode(stack.received.single).length, lessThan(16 * 200));
  });

  testWidgets('a step with calls nested 40 deep is compared in linear time when the reply is read again', (
    tester,
  ) async {
    final program = 'root = Stack(@Set(\$p, ${'@Count(' * 40}x${')' * 40}))';
    final (:stack, title: _, :reply) = await _show(tester, program);
    await reply.update('$program\nother = 1');

    expect(stack.received, hasLength(1));
  });

  testWidgets('any program is read without failing', (tester) async {
    final (:title, stack: _, :reply) = await _show(tester, '');

    for (final program in _randomPrograms()) {
      await reply.update(program);
      expect(tester.takeException(), isNull, reason: program);
    }
    await reply.update('root = Title("Still here")');

    expect(title.received.last, {'text': 'Still here'});
  });
}

// A reply of [program], whose components are `Stack(children)` of anything
// and `Title(text)`.
Future<({TestReply reply, ProbeComponent stack, ProbeComponent title})> _show(
  WidgetTester tester,
  String program, {
  List<TestTool> tools = const [],
}) async {
  final stack = ProbeComponent('stack', const {'children': <String, Object?>{}}, required: const ['children']);
  final title = ProbeComponent(
    'title',
    const {
      'text': {'type': 'string'},
    },
    required: const ['text'],
  );
  final reply = await pumpReply(tester, program, components: [stack, title], tools: tools);
  return (reply: reply, stack: stack, title: title);
}

// The children the `Stack` of a reply of [program] received.
Future<Object?> _items(WidgetTester tester, String program) async {
  return (await _show(tester, program)).stack.received.last['children'];
}

Iterable<RegExpMatch> _cases(String pattern) => RegExp(
  pattern,
  multiLine: true,
).allMatches(File('test/fixtures/ios_depth_boundaries.txt').readAsStringSync());

// The operator chains of the fixture: their length, and whether they are kept.
List<(int, bool)> _chains() => [
  for (final match in _cases(r'^chain (\d+): root (kept|null)')) (int.parse(match[1]!), match[2] == 'kept'),
];

// The nestings of the fixture: their depth, the levels kept, and whether the
// innermost value is.
List<(int, int, bool)> _nestings() => [
  for (final match in _cases(r'^nest (\d+): array levels kept (\d+) leaf (\S+)'))
    (int.parse(match[1]!), int.parse(match[2]!), match[3] == '1'),
];

// The reference chains of the fixture: their length, the levels kept, and
// whether the component at the end is.
List<(int, int, bool)> _referenceChains() => [
  for (final match in _cases(r'^refs (\d+): array levels kept (\d+) leaf (\S+)'))
    (int.parse(match[1]!), int.parse(match[2]!), match[3] == 'Title'),
];

String _referenceChain(int length) => [
  'root = Stack([r0])',
  for (var i = 0; i < length; i += 1) 'r$i = [r${i + 1}]',
  'r$length = Title("end")',
].join('\n');

String _manyUses(int count) => 'root = Stack([${List.filled(count, 'item').join(', ')}])\nitem = Title("x")';

// How many lists [value] nests, first item in first item, and what the
// innermost holds first, or the innermost itself when it is empty.
(int, Object?) _levels(Object? value) {
  var levels = 0;
  var current = value;
  while (current is List && current.isNotEmpty) {
    current = current.first;
    levels += 1;
  }
  return (levels, current);
}

int _components(Object? value) => switch (value) {
  {'typeName': _, 'props': final Map<String, Object?> props} => 1 + _components([...props.values]),
  final List<Object?> items => items.fold(0, (sum, item) => sum + _components(item)),
  _ => 0,
};

// 2,000 programs of up to 30 tokens drawn from OpenUI Lang's, seeded so a
// failure repeats.
List<String> _randomPrograms() {
  final random = Random(7);
  const vocabulary = [
    'root', 'a', 'b', r'$v', '=', 'Stack', 'Title', 'Query', 'Mutation', 'Action', '@Count', '@Each', '@Set', //
    '@Nope', 'Nope', '(', ')', '[', ']', '{', '}', ',', ':', '?', '.', '+', '-', '*', '/', '%', '!', '==', '&&', //
    '||', '<', '>=', '"x"', "'y'", '"', '1', '-2.5', '1e', 'null', 'true', '\n', '\n\n', '```', '// c', '# c',
  ];
  return [
    for (var i = 0; i < 2000; i += 1)
      [
        // Half of them start a component, so what follows is its arguments.
        if (i.isEven) 'root = Stack(',
        for (var j = random.nextInt(30); j > 0; j -= 1) vocabulary[random.nextInt(vocabulary.length)],
      ].join(random.nextBool() ? ' ' : ''),
  ];
}
