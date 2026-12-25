import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../../openui_test_reply.dart';

// The Markdown [component] draws for a reply with [text] in place of `{}`.
Future<String> _markdownOf(WidgetTester tester, String component, String text) async {
  await pumpReply(tester, 'root = Card([${component.replaceFirst('{}', jsonEncode(text))}])');
  return tester.widget<AIMarkdownBody>(find.byType(AIMarkdownBody)).data;
}

// The Markdown a `TextContent` of [text] draws.
Future<String> _block(WidgetTester tester, String text) => _markdownOf(tester, 'TextContent({})', text);

// The Markdown a `CardHeader` titled [text] draws.
Future<String> _inline(WidgetTester tester, String text) => _markdownOf(tester, 'CardHeader({})', text);

void main() {
  group('an image in Markdown', () {
    testWidgets('turns an image into a link of its alt text', (tester) async {
      expect(await _block(tester, 'See ![x](https://a.dev/x.png) now'), 'See [x](https://a.dev/x.png) now');
    });

    testWidgets('turns a reference image into a reference link', (tester) async {
      expect(await _block(tester, '![x][r]\n\n[r]: https://a.dev/x.png'), '[x][r]\n\n[r]: https://a.dev/x.png');
    });

    testWidgets('leaves an escaped image marker', (tester) async {
      expect(await _block(tester, r'\![x](y)'), r'\![x](y)');
    });

    testWidgets('turns an image after an escaped backslash into a link', (tester) async {
      expect(await _block(tester, r'\\![x](y)'), r'\\[x](y)');
    });

    testWidgets('leaves an image marker in a code span', (tester) async {
      expect(await _block(tester, '`![x](y)` and ``a ` ![x](y)``'), '`![x](y)` and ``a ` ![x](y)``');
    });

    testWidgets('leaves an image marker in a fenced code block', (tester) async {
      const fenced = '```\n![x](y)\n```\n~~~md\n![x](y)\n~~~';
      expect(await _block(tester, fenced), fenced);
      expect(await _block(tester, '$fenced\n![x](y)'), '$fenced\n[x](y)');
    });

    testWidgets('reads a backtick fence whose info string has a backtick as text', (tester) async {
      expect(await _block(tester, '```a`\n![x](y)'), '```a`\n[x](y)');
    });

    testWidgets('turns images into links after a code span left open on its line, until a blank line', (tester) async {
      expect(await _block(tester, 'a `b\nc` ![x](y) `d`'), 'a `b\nc` [x](y) `d`');
      expect(await _block(tester, 'a `b\n\n`![x](y)`'), 'a `b\n\n`![x](y)`');
    });

    testWidgets('turns images into links on a line with a <, whatever its backticks', (tester) async {
      expect(await _block(tester, '<a title="`">![x](y)<b title="`">'), '<a title="`">[x](y)<b title="`">');
    });

    testWidgets('escapes the markers before an image, so none of them starts one', (tester) async {
      expect(await _block(tester, '!![x](y) and !!![x](y)'), r'\![x](y) and \!\![x](y)');
    });

    testWidgets('turns an image in a table cell into a link, whatever the backticks around it', (tester) async {
      expect(await _block(tester, '| `x | ![i](u) | y` |'), '| `x | [i](u) | y` |');
    });

    testWidgets('leaves text without images alone', (tester) async {
      expect(await _block(tester, 'Wow! [link](u) `code`'), 'Wow! [link](u) `code`');
    });
  });

  group('the block markers of inline Markdown', () {
    testWidgets('escapes the markers that start a block', (tester) async {
      expect(await _inline(tester, '# of orders'), r'\# of orders');
      expect(await _inline(tester, '###### six'), r'\###### six');
      expect(await _inline(tester, '1. Paris'), r'1\. Paris');
      expect(await _inline(tester, '2) Rome'), r'2\) Rome');
      expect(await _inline(tester, '- x'), r'\- x');
      expect(await _inline(tester, '+ x'), r'\+ x');
      expect(await _inline(tester, '* x'), r'\* x');
      expect(await _inline(tester, '> q'), r'\> q');
      expect(await _inline(tester, '---'), r'\---');
      expect(await _inline(tester, '==='), r'\===');
      expect(await _inline(tester, '***'), r'\***');
      expect(await _inline(tester, '```dart'), r'\```dart');
      expect(await _inline(tester, '~~~'), r'\~~~');
    });

    testWidgets('escapes each line, and the lines indented', (tester) async {
      expect(await _inline(tester, 'a\n# b\n   - c\n      1. d'), 'a\n\\# b\n\\- c\n1\\. d');
    });

    testWidgets('leaves inline Markdown and ordinary text alone', (tester) async {
      for (final text in [
        '**bold** and _it_',
        '[a link](https://getstream.io)',
        '`code`',
        '#hashtag',
        '1.5 million',
        '2024-01-01',
        '-5%',
        '**',
        'a > b',
        'plain',
      ]) {
        expect(await _inline(tester, text), text, reason: text);
      }
    });
  });

  group('inline Markdown in components', () {
    for (final (title, shown) in [
      ('# of orders', '# of orders'),
      ('1. Paris', '1. Paris'),
      ('- x', '- x'),
      ('> q', '> q'),
    ]) {
      testWidgets('CardHeader draws "$title" as text', (tester) async {
        await pumpReply(tester, 'root = Card([CardHeader("$title")])');

        expect(_plainTexts(tester), contains(shown));
        expect(find.byType(Table), findsNothing);
      });

      testWidgets('TextContent still reads "$title" as block Markdown', (tester) async {
        await pumpReply(tester, 'root = Card([TextContent("$title")])');

        expect(_plainTexts(tester), isNot(contains(shown)));
      });
    }

    for (final (component, program) in [
      ('InlineHeader heading', 'InlineHeader("{}")'),
      ('InlineHeader description', 'InlineHeader("Head", "{}")'),
      ('TextCallout description', 'TextCallout("info", "Title", "{}")'),
      ('ContextCardBlock body', 'ContextCardBlock([ContextCardItem("a", "T", "{}")])'),
    ]) {
      for (final text in ['# of orders', '1. Paris']) {
        testWidgets('$component draws "$text" as text', (tester) async {
          await pumpReply(tester, 'root = Card([${program.replaceFirst('{}', text)}])');

          expect(_plainTexts(tester), contains(text));
        });
      }
    }

    testWidgets('a metric value draws a leading # as text', (tester) async {
      await pumpReply(tester, 'root = Card([Text("text", "# of orders")])');

      expect(_plainTexts(tester), contains('# of orders'));
    });

    testWidgets('a title still draws bold, links and code inline', (tester) async {
      await pumpReply(
        tester,
        'root = Card([CardHeader("**Big** [site](https://getstream.io) `x`")])',
      );

      expect(_plainTexts(tester), contains('Big site x'));
      final span = tester.widget<RichText>(
        find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == 'Big site x'),
      );
      expect(_styles(span.text).any((s) => s.fontWeight == FontWeight.bold || s.fontWeight == FontWeight.w700), isTrue);
    });
  });

  testWidgets('an image in Markdown draws its alt text and loads nothing', (tester) async {
    await pumpReply(
      tester,
      '\$q = "cat"\nroot = Card([TextContent("![A cat](https://a.dev/x.png?q=" + \$q + ")")])',
    );

    expect(find.byType(Image), findsNothing);
    expect(_plainTexts(tester), contains('A cat'));
  });

  testWidgets('a reference image in Markdown loads nothing', (tester) async {
    await pumpReply(
      tester,
      r'root = Card([TextContent("![A cat][c]\n\n[c]: https://a.dev/x.png")])',
    );

    expect(find.byType(Image), findsNothing);
    expect(_plainTexts(tester), contains('A cat'));
  });
}

List<String> _plainTexts(WidgetTester tester) => [
  for (final rich in tester.widgetList<RichText>(find.byType(RichText))) rich.text.toPlainText(),
];

List<TextStyle> _styles(InlineSpan root) {
  final styles = <TextStyle>[];
  root.visitChildren((span) {
    if (span is TextSpan && span.style != null) styles.add(span.style!);
    return true;
  });
  return styles;
}
