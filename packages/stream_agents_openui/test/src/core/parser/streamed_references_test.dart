import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';

import 'openui_stream_test_support.dart';

// What a statement reads as is kept while the rest of the reply arrives, and
// where the statement is used again.
void main() {
  for (final (label, pieces, shown) in [
    ('a statement edited while it arrives', ['root = Page([t])\n', 't = Note("a', 'b")\n'], ['ab']),
    (
      'a statement used before it is defined',
      ['root = Page([t, u])\n', 't = Note("a")\n', 'u = Note("b")\n'],
      ['a', 'b'],
    ),
    (
      'a redefinition of a statement that others read',
      ['root = Page([s])\n', 's = Page([t])\n', 't = Note("a")\n', 't = Note("b")\n'],
      [
        ['b'],
      ],
    ),
    (
      r'the declaration of a `$name` a finished statement reads',
      ['root = Page([t])\n', 't = Note(\$name)\n', '\$name = "Ana"\n'],
      ['Ana'],
    ),
    (
      'statements that read each other',
      ['root = Page([a, b])\n', 'a = Page([b])\n', 'b = Page([a])\n'],
      [
        [<Object?>[]],
        [<Object?>[]],
      ],
    ),
    (
      'a statement named like a loop variable',
      ['root = Page([@Each(items, "t", Note(t))])\n', 'items = ["x"]\n', 't = Note("statement")\n'],
      [
        ['x'],
      ],
    ),
  ]) {
    testWidgets('$label reads at each step as in one piece', (tester) async {
      await expectStreamsAsWhole(tester, pieces);

      expect(shownNotes(tester), shown);
    });
  }

  testWidgets('a statement finished long before the reply ends still reports its problem, once', (tester) async {
    final reply = await expectStreamsAsWhole(tester, ['root = Page([t, u, t])\n', 't = Note(1)\n', 'u = Note("b")\n']);

    expect(shownNotes(tester), ['b']);
    expect(reply.errors.single.code, OpenUIErrorCode.typeMismatch);
    expect(reply.errors.single.statementId, 't');
  });

  testWidgets('a program past the node limit is cut at the same place however it arrives', (tester) async {
    const levels = 13;
    final program = [
      'l0 = Note("x")',
      for (var level = 1; level <= levels; level += 1) 'l$level = Page([l${level - 1}, l${level - 1}])',
      'root = Page([l$levels, l$levels])\n',
    ].join('\n');
    final whole = await pumpNotes(tester, program, isStreaming: false);
    final shown = outcomeOf(tester, whole);

    expect('"Note"'.allMatches(shown), hasLength(_notesWithinLimit));

    final reply = await pumpNotes(tester, '');
    for (var end = 40; end < program.length; end += 40) {
      await reply.update(program.substring(0, end));
    }
    await reply.update(program);
    expect(outcomeOf(tester, reply), shown);
    await reply.update(program, isStreaming: false);
    expect(outcomeOf(tester, reply), shown);
  });

  // A statement used twice may be read once, so each of these programs is
  // compared with one that spells out a statement of its own for every use.
  group('a statement used both near the root and near the depth limit is cut only where it is too deep', () {
    testWidgets('when it is a long chain', (tester) async {
      const length = 200;
      List<String> chain(String name) => [
        for (var link = 1; link < length; link += 1) '$name$link = Page([$name${link + 1}])',
        '$name$length = Note("leaf")',
      ];
      const page = 'p = Page([Page([Page([';

      await _expectSameNotes(
        tester,
        shared: ['root = Page([d1, p])', '${page}d1])])])', ...chain('d')],
        separate: ['root = Page([d1, p])', '${page}e1])])])', ...chain('d'), ...chain('e')],
      );
    });

    const leaf = 'Page([Page([Page([Page([Note("x")])])])])';
    final deepBranch = '${'Page([' * 8}Note("deep")${'])' * 8}';
    for (final (label, root, used, definitions) in [
      ('used near the root first', 'leaf#, c1', 'leaf#', <String>[]),
      ('used near the limit first', 'c1, leaf#', 'leaf#', <String>[]),
      ('next to a deeper branch', 'mid#, c1', 'mid#', ['mid# = Page([$deepBranch, leaf#])']),
      ('inside a statement that is itself used twice', 'leaf#, mid#, c1', 'mid#', ['mid# = Page([Page([leaf#])])']),
    ]) {
      testWidgets('when it is $label', (tester) async {
        final counts = <int>{};
        for (var links = 70; links <= 90; links += 1) {
          final chain = [
            for (var link = 1; link < links; link += 1) 'c$link = Page([c${link + 1}])',
          ];
          var copies = 0;
          final all = [...definitions, 'leaf# = $leaf'];
          final separate = <String>[];
          // [line] with every use of a statement given a copy of its own.
          String copied(String line) => line.replaceAllMapped(RegExp('(leaf|mid)#'), (use) {
            copies += 1;
            final suffix = '_$copies';
            final definition = all.firstWhere((line) => line.startsWith('${use[1]}# = '));
            final body = definition.substring('${use[1]}# = '.length);
            separate.add('${use[1]}$suffix = ${copied(body)}');
            return '${use[1]}$suffix';
          });

          final lines = ['root = Page([$root])', ...chain, 'c$links = Page([$used])'];
          final separateLines = lines.map(copied).toList();
          await _expectSameNotes(
            tester,
            shared: [...lines, ...all].map((line) => line.replaceAll('#', '')).toList(),
            separate: [...separateLines, ...separate],
          );
          counts.add('"Note"'.allMatches(jsonEncode(shownRoot(tester))).length);
        }

        expect(counts.length, greaterThan(1), reason: 'some of the programs reach the limit');
      });
    }
  });
}

// How many of the 16384 notes of the program past the node limit show.
const _notesWithinLimit = 3328;

// Checks that the program of the lines [shared] shows what the one of the
// lines [separate] shows, while it streams and once it is written.
Future<void> _expectSameNotes(
  WidgetTester tester, {
  required List<String> shared,
  required List<String> separate,
}) async {
  await pumpNotes(tester, separate.join('\n'), isStreaming: false);
  final expected = jsonEncode(shownNotes(tester));

  final reply = await pumpNotes(tester, '${shared.take(shared.length ~/ 2).join('\n')}\n');
  await reply.update('${shared.join('\n')}\n');
  expect(jsonEncode(shownNotes(tester)), expected);
  await reply.update('${shared.join('\n')}\n', isStreaming: false);
  expect(jsonEncode(shownNotes(tester)), expected);
}
