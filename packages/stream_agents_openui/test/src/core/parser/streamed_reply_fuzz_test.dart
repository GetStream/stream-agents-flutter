import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'openui_stream_test_support.dart';

void main() {
  testWidgets('random replies in random pieces show and report in the end what they do in one piece', (tester) async {
    final random = Random(0x5eed);
    final outcomes = <String>{};
    for (var run = 0; run < _runs; run += 1) {
      final program = _randomProgram(random);
      final reply = await pumpNotes(tester, '');
      for (final text in _growing(program, random)) {
        await reply.update(text);
      }
      await reply.update(program, isStreaming: false);
      final streamed = outcomeOf(tester, reply);

      final whole = await pumpNotes(tester, program, isStreaming: false);
      expect(streamed, outcomeOf(tester, whole), reason: program);
      if (shownRoot(tester) != null) outcomes.add(streamed);
    }

    expect(outcomes.length, greaterThan(_runs ~/ 3), reason: 'many of the replies show something of their own');
  });

  // A long statement or a reply of many statements shows more only once it
  // grew enough, so these replies are short.
  testWidgets('random short replies show at each step what a reply that gets that text at once shows', (tester) async {
    final random = Random(0x9e3779b9);
    final outcomes = <String>{};
    for (var run = 0; run < _stepRuns; run += 1) {
      final program = _randomProgram(random, isLong: false);
      var start = 0;
      await expectStreamsAsWhole(tester, [
        for (final text in _growing(program, random)) text.substring(start, start = text.length),
      ]);
      if (shownRoot(tester) != null) outcomes.add('${shownRoot(tester)}');
    }

    expect(outcomes.length, greaterThan(_stepRuns ~/ 3), reason: 'many of the replies show something of their own');
  });
}

const _runs = 40;
const _stepRuns = 15;
const _maxParts = 24;

const _root = 'root = Page([a, b, c, s, t, u, v, w, x, y, z, long, q, \$n, \$d])\n';

// The parts random programs are built from: statements, references, state,
// ternaries, comments, fences and parts of them, strings with escapes, white
// space, and broken pieces.
final _parts = [
  _root,
  'a = Note("hello")\n',
  'b = Page([Note(c)])\n',
  'c = "x"\n',
  '\$n = 0\n',
  's = \$n > 0\n',
  '  ? "some"\n',
  '  : "none"\n',
  'a = Note("again")\n',
  'a = Note("open',
  'a = Note(\$n)\n',
  'b = Note(\$days)\n',
  '// note\n',
  '# note\n',
  '/',
  '```openui\n',
  '```\n',
  '`',
  '``',
  'Here you go:\n',
  "You're",
  't = Note("a\\"b")\n',
  't = Note("```")\n',
  "u = Note('it''s')\n",
  'v = [1, 2, {k: 3}]\n',
  'w = @Count([1, 2])\n',
  // Longer than the length past which a statement still arriving is read
  // again only in steps.
  'long = Note("${'x' * 2100}")\n',
  'q = Query("tool", {}, {rows: []})\n',
  'x = Page([',
  ']\n',
  ')\n',
  '"',
  "'",
  r'\',
  '\n',
  ' ',
  '\t',
  '\u3000',
  'é',
  '?',
  ':',
  r'$d',
  'root = Note(',
  'y = Page([y])\n',
  'z = 1 + 2 * 3\n',
  '\r\n',
];

// Most programs start with a root, so what the rest reads as shows.
String _randomProgram(Random random, {bool isLong = true}) {
  final choices = isLong ? _parts : _parts.where((part) => part.length < 1000).toList();
  return [
    if (random.nextInt(4) > 0) _root,
    for (var part = random.nextInt(_maxParts); part >= 0; part -= 1) choices[random.nextInt(choices.length)],
  ].join();
}

// [program] as it grows by random pieces, larger ones when it is long, up to
// the whole of it.
List<String> _growing(String program, Random random) {
  final texts = <String>[];
  final maxPiece = max(12, program.length ~/ 25);
  var end = 0;
  while (end < program.length) {
    end = min(program.length, end + 1 + random.nextInt(maxPiece));
    texts.add(program.substring(0, end));
  }
  return texts;
}
