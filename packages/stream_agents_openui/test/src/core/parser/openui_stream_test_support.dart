import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../../openui_test_reply.dart';

// Shows a reply that is still being written, in which a program can call
// `Page([…])`, which takes any content, and `Note("…")`, which takes a text.
Future<TestReply> pumpNotes(WidgetTester tester, String program, {bool isStreaming = true}) {
  return pumpReply(tester, program, isStreaming: isStreaming, components: const [_page, _note]);
}

// The root the reply shows now, as the JSON an app component gets; `null`
// while the reply shows no root.
Map<String, Object?>? shownRoot(WidgetTester tester) {
  return tester.widgetList<_Shown>(find.byType(_Shown)).firstOrNull?.arguments;
}

// What the reply's root `Page` shows now: a list for each `Page`, the text of
// each `Note` ([noText] when it has none), and any other value as it is;
// `null` while there is no root.
List<Object?>? shownNotes(WidgetTester tester) => switch (shownRoot(tester)?['children']) {
  final List<Object?> children => children.map(_outline).toList(),
  _ => null,
};

// What a `Note` whose text reads a `$name` that isn't declared shows.
const noText = '(no text)';

Object? _outline(Object? json) => switch (json) {
  final List<Object?> items => items.map(_outline).toList(),
  {'typeName': 'Page', 'props': {'children': final List<Object?> children}} => children.map(_outline).toList(),
  {'typeName': 'Note', 'props': {'text': final text}} => text,
  {'typeName': 'Note'} => noText,
  _ => json,
};

// What the reply shows and the problems with its program it reported, in a
// form to compare. A query runs only once its reply has shown something, so
// what its tool answers isn't the program's.
String outcomeOf(WidgetTester tester, TestReply reply) => jsonEncode({
  'root': shownRoot(tester),
  'errors': [
    for (final error in reply.errors)
      if (error.source != OpenUIErrorSource.query) '$error ${error.statementId} ${error.component} ${error.path}',
  ],
});

// Streams [pieces] into one reply, and checks that after each of them it
// shows what a reply that gets that text at once shows, and that once written
// it shows and reports the same as the whole reply. Leaves the written reply
// on screen.
Future<TestReply> expectStreamsAsWhole(WidgetTester tester, List<String> pieces) async {
  final streamed = <String>[];
  final reply = await pumpNotes(tester, '');
  var text = '';
  for (final piece in pieces) {
    text += piece;
    await reply.update(text);
    streamed.add(outcomeOf(tester, reply));
  }
  await reply.update(text, isStreaming: false);
  streamed.add(outcomeOf(tester, reply));

  text = '';
  for (final (index, piece) in pieces.indexed) {
    text += piece;
    final fresh = await pumpNotes(tester, text);
    expect(streamed[index], outcomeOf(tester, fresh), reason: 'after "$text"');
  }
  final whole = await pumpNotes(tester, text, isStreaming: false);
  expect(streamed.last, outcomeOf(tester, whole), reason: 'once written: "$text"');
  return whole;
}

const _page = _JsonComponent('page', {
  'children': {'type': 'array'},
});

const _note = _JsonComponent('note', {
  'text': {'type': 'string'},
});

// An app component that requires all its [parameters] and draws nothing but
// keeps its arguments in the tree.
final class _JsonComponent extends AIUIComponent<Map<String, Object?>> {
  const _JsonComponent(this._name, this.parameters);

  final String _name;
  final Map<String, Object?> parameters;

  @override
  AIUIComponentDefinition get definition => AIUIComponentDefinition.fromJson({
    'name': _name,
    'description': 'A test component',
    'parameters': {
      'type': 'object',
      'properties': parameters,
      'required': [...parameters.keys],
      'x-order': [...parameters.keys],
    },
  });

  @override
  Map<String, Object?> readArguments(AIUIArguments arguments) => arguments.json;

  @override
  Widget build(BuildContext context, Map<String, Object?> arguments, AIUIComponentContext ui) => _Shown(arguments);
}

class _Shown extends StatelessWidget {
  const _Shown(this.arguments);

  final Map<String, Object?> arguments;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
