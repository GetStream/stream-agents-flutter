import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';

import '../a2ui_test_app.dart';

// A button `root` saying [text], whose action names [event].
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
final class HarnessReply {
  HarnessReply(this.id, this.uiDocument);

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
void receiveReplies(AIUIHost host, List<HarnessReply> replies) =>
    host.receive([for (final reply in replies) reply.message]);

// What one of the app's tools answered: an output, or why it failed.
sealed class HarnessToolResult {
  const HarnessToolResult();
}

// A tool that answered [output].
final class HarnessToolCompleted extends HarnessToolResult {
  const HarnessToolCompleted(this.output);

  final Object? output;
}

// A tool that failed, saying [reason].
final class HarnessToolFailed extends HarnessToolResult {
  const HarnessToolFailed(this.reason);

  final String reason;
}

// One of the app's tools, given to an [AIUIHost], read-only when [isReadOnly].
abstract class HarnessHostTool {
  String get name;

  bool get isReadOnly;

  Future<HarnessToolResult> run(Map<String, Object?> arguments);

  AgentTool get agentTool => AgentTool(
    name: name,
    description: 'A test tool',
    run: (arguments) async => switch (await run(arguments.raw)) {
      HarnessToolCompleted(output: null) => '',
      HarnessToolCompleted(output: final String output) => output,
      HarnessToolCompleted(:final output) => jsonEncode(output),
      HarnessToolFailed(:final reason) => throw Exception(reason),
    },
  );
}

// One of the app's tools, which records the arguments of each run. One that
// [holds] answers only when the test completes [pending].
final class HarnessTool extends HarnessHostTool {
  HarnessTool(this.name, {this.isReadOnly = true, this.output, this.holds = false});

  @override
  final String name;
  @override
  final bool isReadOnly;
  final Object? output;
  final bool holds;
  final runs = <Map<String, Object?>>[];
  Completer<HarnessToolResult>? pending;

  @override
  Future<HarnessToolResult> run(Map<String, Object?> arguments) {
    runs.add(arguments);
    if (holds) return (pending = Completer()).future;
    return Future.value(HarnessToolCompleted(output));
  }
}

// What a conversation's host got from the replies' UI.
final class ReplyHarness {
  ReplyHarness(this.host);

  final AIUIHost host;
  final actions = <AIUIAction>[];
  final links = <Uri>[];
  final errors = <(A2UIError, String)>[];

  // Passes the UI of [replies] to the host.
  void receive(List<HarnessReply> replies) => receiveReplies(host, replies);
}

// Shows [replies] through a host with [renderer]'s format, the way a
// conversation shows them: each with an [AIUIView] built while the screen
// builds. Without [renderer], errors go to the harness. The host is disposed
// when the test ends.
Future<ReplyHarness> pumpReplies(
  WidgetTester tester,
  List<HarnessReply> replies, {
  A2UIRenderer Function(A2UIErrorHandler onError)? renderer,
  List<HarnessHostTool> tools = const [],
  List<AIUIComponent<Object?>> components = const [],
}) async {
  late final ReplyHarness harness;
  void onError(A2UIError error, String messageId) => harness.errors.add((error, messageId));
  final host = testHost(
    renderer: renderer?.call(onError) ?? A2UIRenderer(onError: onError),
    components: components,
    tools: [for (final tool in tools) tool.agentTool],
    readOnlyTools: {
      for (final tool in tools)
        if (tool.isReadOnly) tool.name,
    },
    send: (action) async => harness.actions.add(action),
    open: (url) => harness.links.add(url),
  );
  harness = ReplyHarness(host);
  await showReplies(tester, harness, replies);
  return harness;
}

// Shows [replies] again in [harness], as a conversation does when they
// change.
Future<void> showReplies(WidgetTester tester, ReplyHarness harness, List<HarnessReply> replies) async {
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

// Captures what reaches [FlutterError.onError] and what debug builds print,
// until the test calls [Reports.stop], which it does before it checks them, so
// a failing check isn't captured too.
Reports captureReports() {
  final reports = Reports._(FlutterError.onError, debugPrint);
  FlutterError.onError = (details) {
    reports.exceptions.add(details.exception);
    reports.messages.add(details.exceptionAsString());
  };
  debugPrint = (message, {wrapWidth}) {
    if (message != null) reports.messages.add(message);
  };
  addTearDown(reports.stop);
  return reports;
}

final class Reports {
  Reports._(this._onError, this._debugPrint);

  final FlutterExceptionHandler? _onError;
  final DebugPrintCallback _debugPrint;
  final exceptions = <Object>[];
  final messages = <String>[];

  // Stops capturing and returns the messages that contain [text], or all of
  // them.
  List<String> stop({String text = ''}) {
    FlutterError.onError = _onError;
    debugPrint = _debugPrint;
    return [
      for (final message in messages)
        if (message.contains(text)) message,
    ];
  }
}
