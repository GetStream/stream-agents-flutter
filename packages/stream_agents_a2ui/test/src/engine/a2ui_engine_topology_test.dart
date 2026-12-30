import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';

import '../a2ui_test_app.dart';
import 'a2ui_reply_test_support.dart';

void main() {
  testWidgets('a finished reply whose component names a missing child is reported', (tester) async {
    final problems = await _problemsOf(tester, [
      _column(['missing']),
    ]);

    expect(problems.single.message, contains("references non-existent component 'missing' in field 'children[0]'"));
  });

  testWidgets('a finished reply without a root component is reported', (tester) async {
    final problems = await _problemsOf(tester, [_textComponent('intro')]);

    expect(problems.single.message, contains("has no component with id 'root'"));
  });

  testWidgets('a finished reply whose component holds itself is reported', (tester) async {
    final problems = await _problemsOf(tester, [
      _column(['root']),
    ]);

    expect(problems.map((problem) => problem.message), anyElement(contains("component 'root' refers to itself")));
  });

  testWidgets('a finished reply whose components hold each other is reported', (tester) async {
    final problems = await _problemsOf(tester, [
      _column(['a']),
      {
        'id': 'a',
        'component': 'Card',
        'child': 'b',
      },
      {
        'id': 'b',
        'component': 'Card',
        'child': 'a',
      },
    ]);

    expect(problems.map((problem) => problem.message), contains('Circular reference detected: a -> b -> a.'));
  });

  testWidgets("a component the root doesn't reach isn't reported", (tester) async {
    final problems = await _problemsOf(tester, [
      _column(['intro']),
      _textComponent('intro'),
      _textComponent('left'),
    ]);

    expect(problems, isEmpty);
  });

  testWidgets("a deep tree that shows isn't reported when its reply finishes", (tester) async {
    // The root and 50 levels below it, the deepest a surface builds.
    final problems = await _problemsOf(tester, [
      for (var level = 0; level <= 50; level += 1)
        if (level < 50)
          {'id': level == 0 ? 'root' : 'c$level', 'component': 'Card', 'child': 'c${level + 1}'}
        else
          _textComponent('c$level'),
    ]);

    expect(problems, isEmpty);
  });

  testWidgets('a finished reply shown again is not checked again', (tester) async {
    final reply = HarnessReply(
      'm1',
      a2uiDocument([
        createSurface([
          _column(['missing']),
        ]),
      ]),
    );
    final harness = await pumpReplies(tester, [reply]);

    await showReplies(tester, harness, [reply]);

    expect(harness.errors, hasLength(1));
  });

  testWidgets('a finished reply is checked again when it grows', (tester) async {
    final first = createSurface([_textComponent('root')]);
    final harness = await pumpReplies(tester, [
      HarnessReply('m1', a2uiDocument([first])),
    ]);

    await showReplies(tester, harness, [
      HarnessReply(
        'm1',
        a2uiDocument([
          first,
          updateComponents([
            _column(['missing']),
          ]),
        ]),
      ),
    ]);

    expect(harness.errors, hasLength(1));
  });

  testWidgets("a streaming reply's components aren't checked", (tester) async {
    final problems = await _problemsOf(tester, [
      _column(['missing']),
    ], isStreaming: true);

    expect(problems, isEmpty);
  });

  testWidgets('a reply is checked once it finishes', (tester) async {
    final message = createSurface([
      _column(['missing']),
    ]);
    final harness = await pumpReplies(tester, [
      HarnessReply('m1', a2uiDocument([message], isStreaming: true)),
    ]);

    await showReplies(tester, harness, [
      HarnessReply('m1', a2uiDocument([message])),
    ]);

    expect(harness.errors, hasLength(1));
  });

  testWidgets('a finished reply that ends in the middle of a message is reported', (tester) async {
    final message = createSurface([_textComponent('root')]);
    final harness = await pumpReplies(tester, [
      HarnessReply('m1', a2uiDocument([message, message.substring(0, 20)])),
    ]);

    expect(harness.errors.single.$1.message, 'The reply ends in the middle of a message, which is left out.');
  });

  testWidgets('a finished reply without a root component shows its text', (tester) async {
    await pumpReplies(tester, [
      HarnessReply(
        'm1',
        a2uiDocument([
          createSurface([_textComponent('intro')]),
        ]),
      ),
    ]);

    expect(find.text('text of m1'), findsOneWidget);
  });
}

Map<String, Object?> _column(List<String> children) => {'id': 'root', 'component': 'Column', 'children': children};

Map<String, Object?> _textComponent(String id) => {'id': id, 'component': 'Text', 'text': id};

// The problems reported through onError while a reply of [components]
// shows.
Future<List<A2UIError>> _problemsOf(
  WidgetTester tester,
  List<Map<String, Object?>> components, {
  bool isStreaming = false,
}) async {
  final harness = await pumpReplies(tester, [
    HarnessReply('m1', a2uiDocument([createSurface(components)], isStreaming: isStreaming)),
  ]);
  return [for (final (error, _) in harness.errors) error];
}
