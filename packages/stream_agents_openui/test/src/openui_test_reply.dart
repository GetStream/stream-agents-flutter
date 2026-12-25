import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_openui/stream_agents_openui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_core_flutter/core.dart';

// One of the app's tools, which records the arguments of each run and answers
// [output] as JSON, or, when it [holds], only once the test completes the
// run's answer.
final class TestTool {
  TestTool(this.name, {this.output, this.holds = false, this.isReadOnly = true});

  final String name;
  final Object? output;
  final bool holds;
  final bool isReadOnly;
  final runs = <({Map<String, Object?> arguments, Completer<Object?> answer})>[];

  AgentTool get _tool => AgentTool(
    name: name,
    description: 'A test tool',
    run: (arguments) async {
      final answer = Completer<Object?>();
      runs.add((arguments: Map.of(arguments), answer: answer));
      if (!holds) answer.complete(output);
      return jsonEncode(await answer.future);
    },
  );
}

// A reply whose OpenUI an [AIUIHost] shows, and what its UI did: the actions
// it sent, the links it opened and the errors its renderer reported.
final class TestReply {
  TestReply._(this._tester, this.host, this._program, this._isStreaming);

  static const messageId = 'reply';

  final WidgetTester _tester;
  final AIUIHost host;
  String _program;
  bool _isStreaming;
  final actions = <AIUIAction>[];
  final links = <Uri>[];
  final errors = <OpenUIError>[];
  final _document = ValueNotifier<AIUIPart?>(null);

  // The reply's OpenUI as it stands.
  AIUIPart get document => _document.value!;

  // Shows the reply again, in the tree [wrap] builds around its view.
  Future<void> showIn(Widget Function(Widget view) wrap) {
    return _tester.pumpWidget(wrap(AIUIView(host: host, document: document, messageId: messageId)));
  }

  // Shows the reply with [program] in place of its program, and pumps once.
  Future<void> update(String program, {bool? isStreaming}) async {
    _program = program;
    _isStreaming = isStreaming ?? _isStreaming;
    _receive();
    await _tester.pump();
  }

  void _receive() {
    final document = AIUIPart(format: AIUIFormat.openUI, isStreaming: _isStreaming, content: _program);
    host.receive([
      AIMessage(id: messageId, role: MessageRole.assistant, text: '', parts: [MessagePart.ui(document)]),
    ]);
    _document.value = document;
  }
}

// Shows a reply of [program] the way a conversation shows it, through an
// [AIUIHost] with an [OpenUIRenderer] of [library] and [theme], 360 wide, in
// an app of [stream]'s brightness (light by default), with the app's
// [builders] for the design system's components when given. The host's
// [tools] run without the person asking when they are read-only, and it opens
// links of [linkSchemes] only. With [translations], the view sits
// under an [OpenUITranslationsScope] of them. The host is disposed when the
// test ends.
Future<TestReply> pumpReply(
  WidgetTester tester,
  String program, {
  bool isStreaming = false,
  OpenUILibrary? library,
  OpenUIThemeData? theme,
  List<AIUIComponent<Object?>> components = const [],
  List<TestTool> tools = const [],
  StreamTheme? stream,
  OpenUIThemeData? appTheme,
  StreamComponentBuilders? builders,
  Set<String> linkSchemes = AIUIHost.defaultLinkSchemes,
  OpenUITranslations? translations,
}) async {
  late final TestReply reply;
  final host = AIUIHost(
    renderers: [
      OpenUIRenderer(
        library: library,
        theme: theme,
        onError: (error, _) => reply.errors.add(error),
      ),
    ],
    components: components,
    tools: [for (final tool in tools) tool._tool],
    readOnlyTools: {
      for (final tool in tools)
        if (tool.isReadOnly) tool.name,
    },
    linkSchemes: linkSchemes,
    open: (url) => reply.links.add(url),
    send: (action) async => reply.actions.add(action),
  );
  addTearDown(host.dispose);
  reply = TestReply._(tester, host, program, isStreaming).._receive();
  Widget view = ValueListenableBuilder(
    valueListenable: reply._document,
    builder: (context, document, _) => AIUIView(host: host, document: document!, messageId: TestReply.messageId),
  );
  if (translations != null) view = OpenUITranslationsScope(translations: translations, child: view);
  await tester.pumpWidget(
    testApp(
      view,
      stream: stream,
      openUI: appTheme,
      builders: builders,
    ),
  );
  await tester.pump();
  return reply;
}

// [child] in an app of [stream]'s brightness (light by default), with
// [stream] as the app's own Stream theme and, when given, [openUI] registered
// on the app's theme and the app's [builders] for the design system's
// components.
Widget testApp(Widget child, {StreamTheme? stream, OpenUIThemeData? openUI, StreamComponentBuilders? builders}) {
  Widget body = Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 360, child: child),
  );
  if (builders != null) body = StreamComponentFactory(builders: builders, child: body);
  return MaterialApp(
    theme: ThemeData(
      brightness: stream?.colorScheme.brightness ?? Brightness.light,
      extensions: [stream ?? StreamTheme.light(), ?openUI],
    ),
    home: Material(child: body),
  );
}

// The value the form `f` sends for its field [name] when the person taps
// [button].
Future<Object?> sentValue(WidgetTester tester, TestReply reply, String name, {String button = 'Send'}) async {
  await tester.tap(find.text(button));
  await tester.pump();
  final values = reply.actions.last.payload['values'] as Map?;
  return ((values?['f'] as Map?)?[name] as Map?)?['value'];
}

// The style the text [text] is drawn with, inside rich text. Fails when no single span holds it.
TextStyle styleOf(WidgetTester tester, String text) {
  final paragraph = tester.widget<RichText>(
    find.byWidgetPredicate((widget) => widget is RichText && widget.text.toPlainText().contains(text)).first,
  );
  TextSpan? found;
  paragraph.text.visitChildren((span) {
    if (span is TextSpan && span.text != null && span.text!.contains(text)) {
      found = span;
      return false;
    }
    return true;
  });
  if (found == null) fail('No single span holds "$text".');
  return paragraph.text.style!.merge(found!.style);
}
