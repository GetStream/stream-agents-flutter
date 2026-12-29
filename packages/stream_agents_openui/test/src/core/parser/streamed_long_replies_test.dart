import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'openui_stream_test_support.dart';

// A long statement, or a reply of many statements, is read again only after
// it grew by a part of its length, so a reply doesn't slow down as it grows.
void main() {
  group('a statement still arriving', () {
    testWidgets('is read again on every update while it is short', (tester) async {
      final text = _longRoot(_longStatement ~/ 2);
      final reply = await pumpNotes(tester, text);
      final count = shownNotes(tester)!.length;
      await reply.update('$text, Note("b")');

      expect(shownNotes(tester), hasLength(count + 1));
      expect(shownNotes(tester)!.last, 'b');
    });

    testWidgets('of 2048 characters shows more only once it grew by an eighth', (tester) async {
      final text = _longRoot(_longStatement);
      final reply = await pumpNotes(tester, text);
      final count = shownNotes(tester)!.length;
      const added = ', Note("b")';
      final eighth = text.length ~/ 8;

      await reply.update('$text${added * (eighth ~/ added.length - 1)}');
      expect(shownNotes(tester), hasLength(count));

      await reply.update('$text${added * (eighth ~/ added.length + 1)}');
      expect(shownNotes(tester), hasLength(count + eighth ~/ added.length + 1));
    });

    for (final (label, end, complete) in [
      ('when its line ends', ', Note("b")])\nx = 1', false),
      ('when the reply is written', ', Note("b")', true),
    ]) {
      testWidgets('of 2048 characters is read at once $label', (tester) async {
        final text = _longRoot(_longStatement);
        final reply = await pumpNotes(tester, text);
        final count = shownNotes(tester)!.length;
        await reply.update('$text$end', isStreaming: !complete);

        expect(shownNotes(tester), hasLength(count + 1));
        expect(shownNotes(tester)!.last, 'b');
      });
    }

    testWidgets('of 2048 characters is read at once when its end turns into a comment', (tester) async {
      final text = '${_longRoot(_longStatement)}, Note("b" /';
      final reply = await pumpNotes(tester, text);
      expect(shownNotes(tester)!.last, isNot('b'));

      await reply.update('$text/ note');
      expect(shownNotes(tester)!.last, 'b');
    });

    testWidgets('of 2048 characters is read at once when it follows another one', (tester) async {
      final text = _longRoot(_longStatement).replaceFirst('[', '[u, ');
      final reply = await pumpNotes(tester, text);
      final next = 'u = Page([${_longRoot(text.length + 40).substring('root = Page(['.length)}';
      await reply.update('$text, Note("b")])\n$next');

      expect(shownNotes(tester)!.last, 'b');
      expect(shownNotes(tester)!.first, isA<List<Object?>>());
    });

    testWidgets('of 2048 characters is read at once when the reply is rewritten', (tester) async {
      final text = _longRoot(_longStatement);
      final reply = await pumpNotes(tester, text);
      await reply.update(text.replaceFirst('item 0', 'first item 0'));

      expect(shownNotes(tester)!.first, 'first item 0');
    });
  });

  group('a reply of statements', () {
    testWidgets('is read again on every update up to 256 of them', (tester) async {
      final text = _statements(_manyStatements);
      final reply = await pumpNotes(tester, text);
      await reply.update('${text}x = Note("b")');

      expect(shownNotes(tester), ['b']);
    });

    testWidgets('past 256 of them shows more only once it grew by a sixty-fourth', (tester) async {
      final text = _statements(_manyStatements + 1);
      final reply = await pumpNotes(tester, text);
      final added = 'y' * (text.length ~/ 128);
      await reply.update('${text}x = Note("$added")');
      expect(shownNotes(tester), isEmpty);

      await reply.update('${text}x = Note("$added")\nz = Note("$added")');
      expect(shownNotes(tester), [added]);
    });

    testWidgets('past 256 of them is read at once when its end turns into a comment', (tester) async {
      final text = '${_statements(_manyStatements + 1)}x = Note("b") /';
      final reply = await pumpNotes(tester, text);
      expect(shownNotes(tester), isNot(['b']));

      await reply.update('$text/ note');
      expect(shownNotes(tester), ['b']);
    });
  });

  testWidgets('a long reply in many pieces ends as it reads in one piece', (tester) async {
    const rows = 300;
    final names = [for (var index = 0; index < rows; index += 1) 't$index'];
    final program = [
      'root = Page([header, ${names.join(', ')}])',
      'header = Note("All the rows")',
      for (final (index, name) in names.indexed) '$name = Note("Row $index of the long report")',
    ].join('\n');
    final reply = await pumpNotes(tester, '');
    for (var end = 0; end < program.length; end = min(program.length, end + 25)) {
      await reply.update(program.substring(0, end));
    }
    await reply.update(program, isStreaming: false);

    expect(shownNotes(tester), [
      'All the rows',
      for (var index = 0; index < rows; index += 1) 'Row $index of the long report',
    ]);
    expect(reply.errors, isEmpty);
  });
}

// How many characters a statement still arriving has, and how many finished
// statements a reply has, before it is no longer read again on every update.
const _longStatement = 2048;
const _manyStatements = 256;

// A root statement still arriving, at least [length] characters long.
String _longRoot(int length) {
  var text = 'root = Page([Note("item 0")';
  for (var index = 1; text.length < length; index += 1) {
    text += ', Note("item $index")';
  }
  return text;
}

// A program of [count] finished statements, whose root shows `x`.
String _statements(int count) => [
  'root = Page([x])',
  for (var index = 1; index < count; index += 1) 't$index = Note("item $index")',
  '',
].join('\n');
