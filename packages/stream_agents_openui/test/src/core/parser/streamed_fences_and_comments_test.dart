import 'package:flutter_test/flutter_test.dart';

import 'openui_stream_test_support.dart';

// Fences, comments and strings that a reply gets in pieces.
void main() {
  for (final (label, pieces, shown) in [
    (
      'a fence after prose',
      ['Here you go:\n', '```openui\nroot = Page([Note("a")])\n', '```\nEnjoy.'],
      ['a'],
    ),
    (
      'a second fenced block, which goes on with the first',
      ['```openui\nroot = Page([a, b])\na = Note("1")\n```\n', '```openui\nb = Note("2")\n'],
      ['1', '2'],
    ),
    (
      'two backticks, then the third of a fence',
      ['root = Page([Note("old")])\n``', '`js\nroot = Page([Note("new")])\n```'],
      ['new'],
    ),
    ('two backticks in a string', ['root = Page([Note("``', '")])'], ['``']),
    ('one backtick in a single-quoted string', ["root = Page([Note('a `", "x')])"], ['a `x']),
    ('a `#` in a string left open across a line', ['root = Page([Note("x\n', '# y")])'], ['x\n# y']),
    ('a comment marker', ['root = Page([Note("a")]) /', '/ note\n'], ['a']),
    ('a comment on its own line', ['root = Page([Note("a")])\n/', '/'], ['a']),
    (
      'a comment that turns the end of the program into as much other text',
      ['root = Page([Note("a")]) /', '/ c\nt'],
      ['a'],
    ),
    (
      'a finished statement whose line ends in a comment',
      ['t = Note("x") /', '/ note\nroot = Page([t])\n', 't = Note("y'],
      ['x'],
    ),
    (
      'a finished statement with a comment inside its brackets',
      ['\$a = [\n1      /', '/ note\n]\nroot = Page(\$a)\n', r'$a = "y'],
      [1],
    ),
  ]) {
    testWidgets('$label, arriving in pieces, reads as in one piece', (tester) async {
      final reply = await pumpNotes(tester, '');
      var text = '';
      for (final piece in pieces) {
        await reply.update(text += piece);
      }

      expect(shownNotes(tester), shown);
      await expectStreamsAsWhole(tester, pieces);
    });
  }

  testWidgets('backticks that end the text so far show, when they are in a single-quoted string', (tester) async {
    await pumpNotes(tester, "root = Page([Note('a ``");

    expect(shownNotes(tester), ['a ``']);
  });

  testWidgets('backticks that end the text so far show in a string of a fenced block too', (tester) async {
    await pumpNotes(tester, "```\nroot = Page([Note('a ``");

    expect(shownNotes(tester), ['a ``']);
  });

  testWidgets('an apostrophe in the prose before a block leaves the comments in it out', (tester) async {
    final reply = await pumpNotes(tester, "Here's the plan:\n");
    await reply.update("Here's the plan:\n```\nroot = Page([Note(\"a\"), // one\nNote(\"b\")])\n```");

    expect(shownNotes(tester), ['a', 'b']);
  });

  testWidgets('a `/` after a finished root hides it until it turns into a comment', (tester) async {
    final reply = await pumpNotes(tester, 'root = Page([Note("a")]) /');
    expect(shownNotes(tester), isNull);

    await reply.update('root = Page([Note("a")]) //');
    expect(shownNotes(tester), ['a']);
  });

  testWidgets('statements before the first fence are dropped once its block closes', (tester) async {
    const prose = 'a = Note("prose")\nb = Note("more")\nmore prose\n';
    final reply = await pumpNotes(tester, prose);
    await reply.update('$prose```openui\nroot = Page([Note("x"), a, c])\nc = Note("c")\n```\n');

    expect(shownNotes(tester), ['x', 'c']);
  });

  testWidgets('a fenced program keeps showing while its closing fence and the prose after it arrive', (tester) async {
    const program = '```openui\nroot = Page([Note("a")])\n';
    const text = '$program```\nbye';
    final reply = await pumpNotes(tester, program);
    for (var end = program.length; end <= text.length; end += 1) {
      await reply.update(text.substring(0, end));
      expect(shownNotes(tester), ['a'], reason: text.substring(0, end));
    }

    await reply.update(text, isStreaming: false);
    expect(shownNotes(tester), ['a']);
  });

  for (final (label, fence) in [
    ('```Enjoy!', '```Enjoy!'),
    ('four backticks', '````\n'),
    ('a tab-indented', '\t```\n'),
  ]) {
    testWidgets('a fence the reply never closes ($label) keeps what was shown', (tester) async {
      const program = 'root = Page([Note("a")])\n';
      final reply = await pumpNotes(tester, program);
      await reply.update('$program$fence');
      expect(shownNotes(tester), ['a']);

      await reply.update('$program$fence', isStreaming: false);
      expect(shownNotes(tester), ['a']);
      expect(reply.errors, isEmpty);
    });
  }

  testWidgets('a fenced program with comments reads the same one character at a time', (tester) async {
    const text = 'Here:\n```openui\nroot = Page([t]) // the page\nt = Note("a ``` # b")\n```\nDone.';
    await expectStreamsAsWhole(tester, text.split(''));

    expect(shownNotes(tester), ['a ``` # b']);
  });
}
