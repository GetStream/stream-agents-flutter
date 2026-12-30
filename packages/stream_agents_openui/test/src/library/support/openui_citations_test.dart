import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../../openui_test_reply.dart';

void main() {
  const sources =
      '[{url: "https://a.dev", title: "A", sourceName: "a"}, '
      '{url: "https://b.dev/x y", title: "B", sourceName: "b"}, '
      '{url: "no-scheme", title: "C", sourceName: "c"}]';

  // The Markdown a chat `Card` of [sources] draws for a `TextContent` of
  // [text].
  Future<String> markdownOf(WidgetTester tester, String text, {String sources = sources}) async {
    await pumpReply(tester, 'root = Card([TextContent(${jsonEncode(text)})], $sources)');
    return tester.widget<AIMarkdownBody>(find.byType(AIMarkdownBody)).data;
  }

  group('citations in a TextContent', () {
    for (final (name, text, expected) in [
      ('links a [n] that names a source', 'Fact [1].', 'Fact [[1]](https://a.dev).'),
      ('links every [n] in a line', 'A [1] B [1]', 'A [[1]](https://a.dev) B [[1]](https://a.dev)'),
      ('encodes what would break the link', 'See [2]', 'See [[2]](https://b.dev/x%20y)'),
      ('leaves a number with no source', 'Fact [9]', 'Fact [9]'),
      ('leaves a source whose address has no scheme', 'Fact [3]', 'Fact [3]'),
      ('leaves a number of three digits', 'Fact [100]', 'Fact [100]'),
      ('leaves a [n] followed by a bracket pair of a link', 'A [1](https://x.dev)', 'A [1](https://x.dev)'),
      ('leaves a [n] followed by a colon', '[1]: ref', '[1]: ref'),
      ('leaves a [n] after a backslash', r'A \[1]', r'A \[1]'),
      ('leaves a [n] inside another bracket', 'A [[1]]', 'A [[1]]'),
      ('leaves a [n] in a code span', 'A `[1]` B [1]', 'A `[1]` B [[1]](https://a.dev)'),
      ('leaves a [n] in a code span of two backticks', 'A ``x`[1]`` B', 'A ``x`[1]`` B'),
      ('links after an unclosed backtick', 'A ` [1]', 'A ` [[1]](https://a.dev)'),
      ('leaves a [n] in fenced code', 'A\n```\n[1]\n```\nB [1]', 'A\n```\n[1]\n```\nB [[1]](https://a.dev)'),
      ('leaves a [n] in a tilde fence', '~~~\n[1]\n~~~', '~~~\n[1]\n~~~'),
      (
        'closes a fence only on a line of just the fence',
        '```dart\n[1]\n```js\n[1]\n```\n[1]',
        '```dart\n[1]\n```js\n[1]\n```\n[[1]](https://a.dev)',
      ),
      (
        'keeps a longer fence open past a shorter one inside it',
        '````\n```\n[1]\n```\n````\n[1]',
        '````\n```\n[1]\n```\n````\n[[1]](https://a.dev)',
      ),
      (
        'does not take a backtick span on one line for a fence',
        '```x``` t [1]\n[1]',
        '```x``` t [[1]](https://a.dev)\n[[1]](https://a.dev)',
      ),
    ]) {
      testWidgets(name, (tester) async => expect(await markdownOf(tester, text), expected));
    }

    testWidgets('leaves the text as it is without sources or brackets', (tester) async {
      expect(await markdownOf(tester, 'A [1]', sources: '[]'), 'A [1]');
      expect(await markdownOf(tester, 'A'), 'A');
    });
  });
}
