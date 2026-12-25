import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_a2ui/stream_agents_a2ui.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_core_flutter/core.dart';

// A reply whose A2UI [host] shows: its [document] as it stands, and what its
// UI did, the actions it sent, the links it opened and the errors its
// renderer reported.
final class TestSurface {
  TestSurface._(this._tester, this.host, this._messages, this._isStreaming);

  final WidgetTester _tester;
  final AIUIHost host;
  final List<String> _messages;
  bool _isStreaming;
  final actions = <AIUIAction>[];
  final links = <Uri>[];
  final errors = <A2UIError>[];
  final _document = ValueNotifier<AIUIPart?>(null);

  static const messageId = 'reply';

  // The reply's A2UI as it stands.
  AIUIPart get document => _document.value!;

  // The reply's view, for a test that shows it in a tree of its own.
  AIUIView view() => AIUIView(host: host, document: document, messageId: messageId);

  // Whether the reply shows its surfaces, rather than its text.
  bool get canShow => _tester.widget<AIUIView>(find.byType(AIUIView)).canShow;

  // Adds [messages] to the reply's A2UI and shows it again.
  Future<void> apply(List<String> messages, {bool? isStreaming}) async {
    _messages.addAll(messages);
    _isStreaming = isStreaming ?? _isStreaming;
    _receive();
    await _tester.pump();
  }

  void _receive() {
    final document = a2uiDocument(_messages, isStreaming: _isStreaming);
    host.receive([
      AIMessage(id: messageId, role: MessageRole.assistant, text: '', parts: [MessagePart.ui(document)]),
    ]);
    _document.value = document;
  }
}

// A reply's A2UI document of [messages], one per line.
AIUIPart a2uiDocument(List<String> messages, {bool isStreaming = false}) {
  return AIUIPart(
    format: AIUIFormat.a2ui,
    version: A2UIRenderer.version,
    isStreaming: isStreaming,
    content: messages.join('\n'),
  );
}

// A host of [renderer], or of one whose problems go to [errors], disposed when
// the test ends.
AIUIHost testHost({
  A2UIRenderer? renderer,
  List<A2UIError>? errors,
  List<AIUIComponent<Object?>> components = const [],
  List<AgentTool> tools = const [],
  Set<String> readOnlyTools = const {},
  Set<String> linkSchemes = AIUIHost.defaultLinkSchemes,
  AIUILinkOpener? open,
  AIUIActionSender? send,
}) {
  final host = AIUIHost(
    renderers: [renderer ?? A2UIRenderer(onError: (error, _) => errors?.add(error))],
    components: components,
    tools: tools,
    readOnlyTools: readOnlyTools,
    linkSchemes: linkSchemes,
    open: open ?? (_) {},
    send: send ?? (_) async {},
  );
  addTearDown(host.dispose);
  return host;
}

// Shows the reply of [messages], or the surface `s` of [components] and
// [data], the way a conversation shows it, through an [AIUIHost] with an
// [A2UIRenderer] of [catalog], [theme] and [mediaUrl], in a box at most
// [width] wide. The host is disposed when the test ends. With [translations],
// the app sits under an [A2UITranslationsScope] of them.
Future<TestSurface> pumpSurface(
  WidgetTester tester, {
  List<Map<String, Object?>> components = const [],
  Map<String, Object?> data = const {},
  List<String>? messages,
  bool isStreaming = false,
  A2UICatalog catalog = A2UICatalog.basic,
  A2UIThemeData? theme,
  A2UIMediaUrl mediaUrl = A2UIRenderer.webUrl,
  List<AIUIComponent<Object?>> appComponents = const [],
  List<AgentTool> tools = const [],
  Set<String> readOnlyTools = const {},
  TextDirection direction = TextDirection.ltr,
  double width = 400,
  Brightness brightness = Brightness.light,
  StreamComponentBuilders? builders,
  StreamTheme? streamTheme,
  A2UITranslations? translations,
}) async {
  late final TestSurface surface;
  final host = testHost(
    renderer: A2UIRenderer(
      catalog: catalog,
      theme: theme,
      mediaUrl: mediaUrl,
      onError: (error, _) => surface.errors.add(error),
    ),
    components: appComponents,
    tools: tools,
    readOnlyTools: readOnlyTools,
    open: (url) => surface.links.add(url),
    send: (action) async => surface.actions.add(action),
  );
  surface = TestSurface._(tester, host, [
    ...messages ?? [createSurface(components, data: data)],
  ], isStreaming).._receive();
  final app = surfaceApp(
    ValueListenableBuilder(
      valueListenable: surface._document,
      builder: (context, document, _) => AIUIView(host: host, document: document!, messageId: TestSurface.messageId),
    ),
    direction: direction,
    width: width,
    brightness: brightness,
    builders: builders,
    streamTheme: streamTheme,
  );
  await tester.pumpWidget(translations == null ? app : A2UITranslationsScope(translations: translations, child: app));
  return surface;
}

// An app that shows [child] at the top of a box at most [width] wide, under a
// Stream theme of [brightness], or [streamTheme], with the component
// [builders] of the app, if any.
Widget surfaceApp(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  double width = 400,
  Brightness brightness = Brightness.light,
  StreamComponentBuilders? builders,
  StreamTheme? streamTheme,
}) {
  return MaterialApp(
    theme: ThemeData(
      brightness: streamTheme?.colorScheme.brightness ?? brightness,
      extensions: [streamTheme ?? StreamTheme(brightness: brightness)],
    ),
    builder: (context, child) => StreamComponentFactory(builders: builders ?? StreamComponentBuilders(), child: child!),
    home: Directionality(
      textDirection: direction,
      child: Material(
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: width),
            child: SingleChildScrollView(child: child),
          ),
        ),
      ),
    ),
  );
}

// The message that creates surface `s` with [components], if any, and [data].
String createSurface(
  List<Map<String, Object?>> components, {
  String surfaceId = 's',
  Map<String, Object?> data = const {},
  String catalogId = A2UIRenderer.defaultCatalogId,
  bool sendDataModel = false,
}) {
  return jsonEncode({
    'version': '1.0',
    'createSurface': {
      'surfaceId': surfaceId,
      'catalogId': catalogId,
      'dataModel': data,
      if (sendDataModel) 'sendDataModel': true,
      if (components.isNotEmpty) 'components': components,
    },
  });
}

// The message that adds [components] to surface `s`.
String updateComponents(List<Map<String, Object?>> components, {String surfaceId = 's'}) {
  return jsonEncode({
    'version': '1.0',
    'updateComponents': {'surfaceId': surfaceId, 'components': components},
  });
}

// The message that sets [path] of surface `s`'s data model to [value].
String updateData(String path, Object? value, {String surfaceId = 's'}) {
  return jsonEncode({
    'version': '1.0',
    'updateDataModel': {'surfaceId': surfaceId, 'path': path, 'value': value},
  });
}

// The message that deletes surface `s`.
String deleteSurface({String surfaceId = 's'}) {
  return jsonEncode({
    'version': '1.0',
    'deleteSurface': {'surfaceId': surfaceId},
  });
}

// The colors of a light Stream theme, which a surface draws with unless its
// theme sets others.
final StreamColorScheme lightColors = StreamTheme.light().colorScheme;

// A root column of [children], each given as a component.
List<Map<String, Object?>> inColumn(List<Map<String, Object?>> children) => [
  {
    'id': 'root',
    'component': 'Column',
    'children': [for (final child in children) child['id']],
  },
  ...children,
];

// A button saying Send, `send`, whose action sends the surface's data model
// when the surface was created with `sendDataModel`.
const List<Map<String, Object?>> sendButton = [
  {
    'id': 'send',
    'component': 'Button',
    'child': 'send_label',
    'action': {
      'event': {'name': 'send'},
    },
  },
  {'id': 'send_label', 'component': 'Text', 'text': 'Send'},
];

// Shows the first of [components] above [sendButton], with the rest of
// [components], on a surface of [data] that sends its data model with an
// action.
Future<TestSurface> pumpWithSend(
  WidgetTester tester,
  List<Map<String, Object?>> components, {
  Map<String, Object?> data = const {},
  StreamComponentBuilders? builders,
}) {
  return pumpSurface(
    tester,
    messages: [
      createSurface(
        [
          {
            'id': 'root',
            'component': 'Column',
            'children': [components.first['id'], 'send'],
          },
          ...components,
          ...sendButton,
        ],
        data: data,
        sendDataModel: true,
      ),
    ],
    builders: builders,
  );
}

// The data model [surface] sends when Send is tapped.
Future<Map<String, Object?>> sentDataModel(WidgetTester tester, TestSurface surface) async {
  await tester.tap(find.text('Send'));
  await tester.pump();
  return surface.actions.last.payload['dataModel']! as Map<String, Object?>;
}
