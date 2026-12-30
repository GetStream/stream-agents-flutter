import 'package:flutter_test/flutter_test.dart';

import 'openui_stream_test_support.dart';

void main() {
  testWidgets('a statement whose line has not ended shows, closed', (tester) async {
    await pumpNotes(tester, 'root = Page([Note("a');

    expect(shownNotes(tester), ['a']);
  });

  testWidgets('a component is marked partial only while its statement needs closing', (tester) async {
    bool? isPartial() => switch (shownRoot(tester)?['children']) {
      [{'partial': final bool partial}] => partial,
      _ => null,
    };
    final reply = await pumpNotes(tester, 'root = Page([Note("a');
    expect(isPartial(), isTrue);

    await reply.update('root = Page([Note("a")])');
    expect(isPartial(), isFalse);
  });

  for (final (label, blank) in [
    ('a space', ' '),
    ('a tab', '\t'),
    ('a carriage return', '\r'),
    ('a line break', '\n'),
  ]) {
    testWidgets('a line starting with $label and `?` continues the statement before it', (tester) async {
      const first = '\$n = 1\nroot = Page([Note(s)])\ns = \$n > 0\n';
      final reply = await pumpNotes(tester, first);
      expect(shownNotes(tester), [true]);

      await reply.update('$first$blank? "some"\n  : "none"\nz = 1\n');
      expect(shownNotes(tester), ['some']);
    });
  }

  testWidgets('a ternary still waiting for its `:` continues across line breaks', (tester) async {
    const first = '\$n = 1\nroot = Page([Note(s)])\ns = \$n > 0 ?\n';
    final reply = await pumpNotes(tester, first);
    await reply.update('$first"yes" : "no"\nx = 1\n');

    expect(shownNotes(tester), ['yes']);
  });

  testWidgets('a finished statement stays the same when more text arrives', (tester) async {
    const first = 't = Note("a")\nroot = Page([t])\n';
    final reply = await pumpNotes(tester, first);
    final before = shownRoot(tester);
    await reply.update('${first}u = No');

    expect(shownNotes(tester), ['a']);
    expect(shownRoot(tester), before);
  });

  testWidgets('a redefinition replaces a finished statement once it needs no closing', (tester) async {
    const first = 't = Note("x")\nroot = Page([t])\nt = Note("y';
    final reply = await pumpNotes(tester, first);
    expect(shownNotes(tester), ['x']);

    await reply.update('$first")');
    expect(shownNotes(tester), ['y']);
  });

  testWidgets('a redefinition that needs closing replaces the finished statement once the reply is written', (
    tester,
  ) async {
    const program = 't = Note("x")\nroot = Page([t])\nt = Note("y';
    final reply = await pumpNotes(tester, program);
    await reply.update(program, isStreaming: false);

    expect(shownNotes(tester), ['y']);
  });

  testWidgets(r'a `$name` defined twice takes the later definition', (tester) async {
    await pumpNotes(tester, '\$a = 1\n\$a = 3\nroot = Page([\$a])\n');

    expect(shownNotes(tester), [3]);
  });

  for (final (label, text) in [
    ('a `:` with no `?` waiting', 'a = : 1\n'),
    ('a `?` inside brackets', 's = (\$n ? 1 : 2)\n'),
    ('a closing bracket with nothing open', 'a = 1)\n'),
  ]) {
    testWidgets('a statement after $label finishes at its line break', (tester) async {
      await pumpNotes(tester, '${text}root = Page([t])\nt = Note("x")\nz = 1\nt = Note("y');

      expect(shownNotes(tester), ['x']);
    });
  }

  group(r'a `$name` that is never declared', () {
    for (final (label, program, shown) in [
      ('is not read while it ends the text', r'root = Page([Note($d', [noText]),
      ('is not read while it ends the text with a digit', r'root = Page([Note($d1', [noText]),
      ('is not read while it ends the text with an underscore', r'root = Page([Note($d_x', [noText]),
      ('reads as null once it is whole', r'root = Page([Note($d)])', [null]),
      ('reads as null once a space follows it', r'root = Page([Note($d ', [null]),
      ('reads as null at the end when it appears in full before', r'root = Page([Note($d), Note($d', [null, null]),
      (
        'reads as null at the end when it appears in full after a longer name',
        r'root = Page([Note($dishes), Note($d), Note($d',
        [null, null, null],
      ),
      (
        'is not read at the end when only a longer name contains it',
        r'root = Page([Note($dishes), Note($d',
        [null, noText],
      ),
      ('reads as null when it only ends a comment', r'root = Page([Note($d)]) # $d', [null]),
      (
        'reads as null at the end when a finished statement uses it',
        't = Note(\$d)\nroot = Page([t, Note(\$d',
        [null, null],
      ),
    ]) {
      testWidgets(label, (tester) async {
        await pumpNotes(tester, program);

        expect(shownNotes(tester), shown);
      });
    }

    testWidgets('reads as null when it joins a statement that read another one', (tester) async {
      final reply = await pumpNotes(tester, r'root = Page([Note($a)');
      await reply.update(r'root = Page([Note($a), Note($b)');

      expect(shownNotes(tester), [null, null]);
    });

    testWidgets('reads as null once the space after it arrives', (tester) async {
      final reply = await pumpNotes(tester, r'root = Page([Note($d');
      expect(shownNotes(tester), [noText]);

      await reply.update(r'root = Page([Note($d ');
      expect(shownNotes(tester), [null]);
    });

    testWidgets('reads as null once the reply that ends with it is written', (tester) async {
      final reply = await pumpNotes(tester, r'root = Page([Note($d');
      await reply.update(r'root = Page([Note($d', isStreaming: false);

      expect(shownNotes(tester), [null]);
    });
  });

  for (final (label, first, second, shown) in [
    ('other text', 'root = Page([Note("a")])\nx = Note("q")\n', 'root = Page([Note("b"), x])\n', ['b']),
    ('shorter text', 'root = Page([Note("a"), x])\nx = Note("q")\n', 'root = Page([Note("a"), x])\n', ['a']),
    ('other text of the same length', 'root = Page([Note("a")])', 'root = Page([Note("b")])', ['b']),
  ]) {
    testWidgets('a reply rewritten as $label keeps nothing of what it had', (tester) async {
      final reply = await pumpNotes(tester, first);
      await reply.update(second);

      expect(shownNotes(tester), shown);
    });
  }

  testWidgets('a written reply that goes on continues the same program', (tester) async {
    const first = 'root = Page([Note("a"), x])';
    final reply = await pumpNotes(tester, first, isStreaming: false);
    expect(shownNotes(tester), ['a']);

    await reply.update('$first\nx = Note("b', isStreaming: true);
    expect(shownNotes(tester), ['a', 'b']);
    await reply.update('$first\nx = Note("bc")', isStreaming: false);
    expect(shownNotes(tester), ['a', 'bc']);
  });

  for (final (label, text) in [
    ('no text', ''),
    ('an opening fence alone', '```openui'),
    ('the start of a name', 'roo'),
  ]) {
    testWidgets('a reply of $label shows nothing, then what arrives', (tester) async {
      final reply = await pumpNotes(tester, text);
      expect(shownNotes(tester), isNull);

      final separator = text.startsWith('`') ? '\n' : '';
      await reply.update('$text${separator}root = Page([Note("a")])'.replaceFirst('rooroot', 'root'));
      expect(shownNotes(tester), ['a']);
    });
  }
}
