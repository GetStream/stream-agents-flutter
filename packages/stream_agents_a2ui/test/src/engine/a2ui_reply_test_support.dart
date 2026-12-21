import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

// The message that creates surface [surfaceId] with [components] and [data].
String surfaceMessage(
  List<Map<String, Object?>> components, {
  String surfaceId = 's',
  Map<String, Object?> data = const {},
  bool sendDataModel = false,
}) {
  return jsonEncode({
    'version': '1.0',
    'createSurface': {
      'surfaceId': surfaceId,
      'catalogId': A2UIRenderer.defaultCatalogId,
      'dataModel': data,
      if (sendDataModel) 'sendDataModel': true,
      if (components.isNotEmpty) 'components': components,
    },
  });
}

// The message that adds [components] to surface [surfaceId].
String componentsMessage(List<Map<String, Object?>> components, {String surfaceId = 's'}) {
  return jsonEncode({
    'version': '1.0',
    'updateComponents': {'surfaceId': surfaceId, 'components': components},
  });
}

// The message that deletes surface [surfaceId].
String deleteMessage({String surfaceId = 's'}) {
  return jsonEncode({
    'version': '1.0',
    'deleteSurface': {'surfaceId': surfaceId},
  });
}

// A reply's A2UI document of [messages], one per line.
AIUIPart a2uiDocument(List<String> messages, {bool isStreaming = false}) {
  return AIUIPart(format: AIUIFormat.a2ui, version: '1.0', isStreaming: isStreaming, content: messages.join('\n'));
}

// A button `go` saying [text], whose action names [event].
List<Map<String, Object?>> buttonSaying(
  String text, {
  String event = 'book',
  Map<String, Object?> context = const {},
  String? userMessage,
}) {
  return [
    {
      'id': 'root',
      'component': 'Button',
      'child': 'label',
      'action': {
        'event': {'name': event, 'context': context, 'userMessage': ?userMessage},
      },
    },
    {'id': 'label', 'component': 'Text', 'text': text},
  ];
}

// An agent's reply whose UI is [uiDocument].
final class TestReply {
  TestReply(this.id, this.uiDocument);

  final String id;

  final AIUIPart? uiDocument;

  AIMessage get message => AIMessage(
    id: id,
    role: MessageRole.assistant,
    text: '',
    parts: [if (uiDocument case final document?) MessagePart.ui(document)],
  );
}

// Passes the UI of [replies] to [host], as a conversation does when they
// change.
void receiveReplies(AIUIHost host, List<TestReply> replies) =>
    host.receive([for (final reply in replies) reply.message]);

// What one of the app's tools answered: an output, or why it failed.
sealed class TestToolResult {
  const TestToolResult();
}

// A tool that answered [output].
final class TestToolCompleted extends TestToolResult {
  const TestToolCompleted(this.output);

  final Object? output;
}

// A tool that failed, saying [reason].
final class TestToolFailed extends TestToolResult {
  const TestToolFailed(this.reason);

  final String reason;
}

// One of the app's tools, given to an [AIUIHost], read-only when [isReadOnly].
abstract class TestHostTool {
  String get name;

  bool get isReadOnly;

  Future<TestToolResult> run(Map<String, Object?> arguments);

  AgentTool get agentTool => AgentTool(
    name: name,
    description: 'A test tool',
    run: (arguments) async => switch (await run(arguments.raw)) {
      TestToolCompleted(output: null) => '',
      TestToolCompleted(output: final String output) => output,
      TestToolCompleted(:final output) => jsonEncode(output),
      TestToolFailed(:final reason) => throw Exception(reason),
    },
  );
}

// One of the app's tools, which records the arguments of each run. One that
// [holds] answers only when the test completes [pending].
final class TestTool extends TestHostTool {
  TestTool(this.name, {this.isReadOnly = true, this.output, this.holds = false});

  @override
  final String name;
  @override
  final bool isReadOnly;
  final Object? output;
  final bool holds;
  final runs = <Map<String, Object?>>[];
  Completer<TestToolResult>? pending;

  @override
  Future<TestToolResult> run(Map<String, Object?> arguments) {
    runs.add(arguments);
    if (holds) return (pending = Completer()).future;
    return Future.value(TestToolCompleted(output));
  }
}

// A conversation's host with one A2UI [renderer], the app's [components] and
// [tools], which sends actions with [send] and opens links with [open].
AIUIHost testHost({
  required A2UIRenderer renderer,
  List<AIUIComponent<Object?>> components = const [],
  List<TestHostTool> tools = const [],
  required AIUIActionSender send,
  AIUILinkOpener? open,
}) {
  return AIUIHost(
    renderers: [renderer],
    components: components,
    tools: [for (final tool in tools) tool.agentTool],
    readOnlyTools: {
      for (final tool in tools)
        if (tool.isReadOnly) tool.name,
    },
    open: open ?? (_) {},
    send: send,
  );
}

// What a conversation's host got from the replies' UI.
final class ReplyHarness {
  ReplyHarness(this.host);

  final AIUIHost host;
  final actions = <AIUIAction>[];
  final links = <Uri>[];
  final errors = <(A2UIError, String)>[];

  // Passes the UI of [replies] to the host.
  void receive(List<TestReply> replies) => receiveReplies(host, replies);
}

// Shows [replies] through a host with [renderer]'s format, the way a
// conversation shows them: each with an [AIUIView] built while the screen
// builds. Without [renderer], errors go to the harness. The host is disposed
// when the test ends.
Future<ReplyHarness> pumpReplies(
  WidgetTester tester,
  List<TestReply> replies, {
  A2UIRenderer Function(A2UIErrorHandler onError)? renderer,
  List<TestHostTool> tools = const [],
  List<AIUIComponent<Object?>> components = const [],
}) async {
  late final ReplyHarness harness;
  void onError(A2UIError error, String messageId) => harness.errors.add((error, messageId));
  final host = testHost(
    renderer: renderer?.call(onError) ?? A2UIRenderer(onError: onError),
    tools: tools,
    components: components,
    send: (action) async => harness.actions.add(action),
    open: (url) => harness.links.add(url),
  );
  harness = ReplyHarness(host);
  addTearDown(host.dispose);
  await showReplies(tester, harness, replies);
  return harness;
}

// Shows [replies] again in [harness], as a conversation does when they
// change.
Future<void> showReplies(WidgetTester tester, ReplyHarness harness, List<TestReply> replies) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Material(
        child: SingleChildScrollView(
          child: Builder(
            builder: (context) {
              harness.receive(replies);
              return Column(
                children: [
                  for (final reply in replies)
                    if (reply.uiDocument case final document?)
                      Builder(
                        builder: (context) {
                          final view = AIUIView(host: harness.host, document: document, messageId: reply.id);
                          if (!view.canShow) return Text('text of ${reply.id}');
                          return view;
                        },
                      ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}
