import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:url_launcher/url_launcher.dart';

import 'ai_ui_component.dart';
import 'ai_ui_renderer.dart';
import 'ai_ui_stage.dart';
import 'ai_ui_tool_definition.dart';
import 'json_fields.dart';
import 'openable_link.dart';

/// Sends what the person did in a reply's UI to the agent, as their next message.
typedef AIUIActionSender = Future<void> Function(AIUIAction action);

/// Opens a link from a reply's UI.
typedef AIUILinkOpener = void Function(Uri url);

/// What a renderer and an app's components can reach of the [AIUIHost] drawing a reply.
///
/// Extend it; don't implement it.
abstract class AIUIHosting {
  /// The app's views the agent can place.
  List<AIUIComponent<Object?>> get components;

  /// The app's component the agent places by [name], or `null` when there is none.
  AIUIComponent<Object?>? component(String name);

  /// Sends [action] to the agent as the person's next message. Actions are sent in order.
  Future<void> send(AIUIAction action);

  /// Runs one of the app's tools on this device and returns what it said.
  ///
  /// What it said is decoded from JSON when it is JSON. A tool that is not read-only runs only when
  /// [userInitiated] is true.
  ///
  /// Throws an [AIUIToolException] when there is no such tool, it may not run, or it fails.
  Future<Object?> runTool(
    String name, {
    Map<String, Object?> arguments = const {},
    bool userInitiated = false,
  });

  /// Whether a reply's UI may open [url].
  ///
  /// It may open a link of one of the host's link schemes, with a host of its own when it is a web
  /// link.
  bool canOpen(Uri url);

  /// Opens [url] from a reply's UI, when [canOpen] lets it.
  void open(Uri url);

  /// The state a reply's UI was left in, such as a form's values, kept while the host is.
  Object? state(String messageId);

  /// Keeps [state] for the reply [messageId]; `null` forgets it.
  void setState(String messageId, Object? state);
}

/// Draws the generated UI of an agent's replies with its [renderers].
///
/// What the person does in it goes back to the agent. Pass one to `AgentSessionView(ui:)`. It holds
/// each reply's state, so it lives as long as the conversation's screen, and [dispose] frees it.
///
/// ```dart
/// final ui = AIUIHost(
///   renderers: [A2UIRenderer(), OpenUIRenderer()],
///   components: const [PlaceCardComponent()],
///   send: (action) => controller.createResponse(action.label, uiAction: action.json),
/// );
///
/// AgentSessionView(controller: controller, ui: ui);
/// ```
final class AIUIHost extends AIUIHosting {
  /// Creates a host that draws replies with the first of [renderers] that reads their format.
  ///
  /// A reply's UI can run any of [tools], but only [readOnlyTools] without the person asking, and
  /// opens links of [linkSchemes] with [open] (another app by default). What the person does goes
  /// to the agent through [send].
  AIUIHost({
    required List<AIUIRenderer> renderers,
    List<AIUIComponent<Object?>> components = const [],
    List<AgentTool> tools = const [],
    Set<String> readOnlyTools = const {},
    Set<String> linkSchemes = defaultLinkSchemes,
    AIUILinkOpener? open,
    required AIUIActionSender send,
  }) : renderers = List.unmodifiable(renderers),
       components = List.unmodifiable(components),
       _tools = {for (final tool in tools.reversed) tool.name: tool},
       _readOnlyTools = Set.unmodifiable(readOnlyTools),
       _linkSchemes = {for (final scheme in linkSchemes) scheme.toLowerCase()},
       _openLink = open,
       _sendAction = send;

  /// The link schemes a reply's UI opens by default: web and email links.
  static const defaultLinkSchemes = {'http', 'https', 'mailto'};

  /// The renderer of each format the agent writes, the first one listed asked first.
  final List<AIUIRenderer> renderers;

  @override
  final List<AIUIComponent<Object?>> components;

  final Map<String, AgentTool> _tools;
  final Set<String> _readOnlyTools;
  final Set<String> _linkSchemes;
  final AIUILinkOpener? _openLink;
  final AIUIActionSender _sendAction;
  // The engines its renderers made, by each renderer's position among them.
  final _engines = <int, AIUIEngine>{};
  final _states = <String, Object?>{};
  final _received = <String, AIUIPart>{};
  // The widget each reply's engine built for its latest document, so every view of a reply shows
  // the same one.
  final _built = <String, (AIUIPart, Widget?)>{};
  Future<void> _lastSend = Future<void>.value();
  bool _isDisposed = false;

  @override
  AIUIComponent<Object?>? component(String name) =>
      components.where((component) => component.name == name).firstOrNull;

  /// Whether one of the [renderers] reads [document]'s format and version.
  ///
  /// The renderer can still build nothing for it; [AIUIView.canShow] tells whether a reply's UI
  /// shows.
  bool canShow(AIUIPart document) => _positionOf(document) != null;

  /// Sends [action] to the agent after the actions before it.
  ///
  /// The agent gets them in the order they happened. An action without a label goes with its name
  /// as the label, since the label is the question the person sends. Completes once it is sent, or with the error,
  /// which is also reported to [FlutterError.onError]; later actions are still sent. Does nothing
  /// once the host is disposed.
  @override
  Future<void> send(AIUIAction action) {
    if (_isDisposed) return Future<void>.value();
    final labeled = action.label.trim().isNotEmpty
        ? action
        : AIUIAction(
            messageId: action.messageId,
            format: action.format,
            name: action.name,
            label: action.name,
            payload: action.payload,
          );
    final sent = _lastSend.then((_) => _sendAction(labeled));
    // The next action waits for this one, whether it was sent or not.
    _lastSend = sent.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) =>
          _report(error, stack, "while sending what the person did in a reply's UI"),
    );
    return sent;
  }

  @override
  Future<Object?> runTool(
    String name, {
    Map<String, Object?> arguments = const {},
    bool userInitiated = false,
  }) async {
    if (_isDisposed) throw AIUIToolException("Can't run $name: the host was disposed");
    final tool = _tools[name];
    if (tool == null) throw AIUIToolException('No tool named $name');
    if (!userInitiated && !_readOnlyTools.contains(name)) {
      throw AIUIToolException("$name isn't read-only, so it runs only when the person asks for it");
    }
    final String text;
    try {
      text = (await tool.run(deepUnmodifiable(arguments)! as Map<String, Object?>)).text;
    } on Object catch (error, stack) {
      final reason = _failure(error);
      // An Error that gives no reason, such as a TypeError, is a bug in the app's tool.
      if (error is Error && reason == null) _report(error, stack, 'while running the tool $name');
      // A tool that throws fails with its own reason, as the agent would be told.
      throw AIUIToolException(reason ?? '$name failed');
    }
    if (text.isEmpty) return null;
    // A tool that answers in words rather than JSON gives the UI its words.
    try {
      return deepUnmodifiable(jsonDecode(text));
    } on FormatException {
      return text;
    }
  }

  @override
  bool canOpen(Uri url) => isOpenableLink(url, schemes: _linkSchemes);

  @override
  void open(Uri url) {
    if (!canOpen(url)) {
      reportPartIssue(() => "A reply's UI asked to open $url, which it may not open.");
      return;
    }
    if (_openLink case final openLink?) {
      openLink(url);
      return;
    }
    unawaited(
      launchUrl(url, mode: LaunchMode.externalApplication).then<void>(
        (opened) {
          if (!opened) reportPartIssue(() => "No app could open $url from a reply's UI.");
        },
        onError: (Object error, StackTrace stack) =>
            _report(error, stack, "while opening a link from a reply's UI"),
      ),
    );
  }

  @override
  Object? state(String messageId) => _states[messageId];

  @override
  void setState(String messageId, Object? state) {
    if (state == null) {
      _states.remove(messageId);
    } else {
      _states[messageId] = state;
    }
  }

  /// Passes the conversation's [messages] to the renderers.
  ///
  /// Each new or changed document goes to its engine, oldest first, whether or not the reply is on
  /// screen. A reply that left the conversation, or lost its UI, is removed from its engine and
  /// its state is forgotten. `MessageList` calls it when it is given the host: call it with the
  /// conversation's messages each time they change when you show replies yourself, with a list of
  /// your own or [AIUIView]. Does nothing once the host is disposed.
  void receive(List<AIMessage> messages) {
    if (_isDisposed) return;
    final documents = [
      for (final message in messages)
        if (message.role != MessageRole.user)
          if (message.parts.reversed.map((part) => part.ui).nonNulls.firstOrNull
              case final document?)
            (message.id, document),
    ];
    final current = {for (final (id, _) in documents) id};
    for (final MapEntry(key: messageId, value: document) in _received.entries.toList()) {
      if (current.contains(messageId)) continue;
      _received.remove(messageId);
      _built.remove(messageId);
      _states.remove(messageId);
      if (_positionOf(document) case final position?) {
        _guarded(_removing, () => _engine(position).remove(messageId));
      }
    }
    for (final (messageId, document) in documents) {
      final previous = _received[messageId];
      if (previous == document) continue;
      _received[messageId] = document;
      final position = _positionOf(document);
      // A reply whose UI another renderer now reads, or none does, is gone from the engine that
      // had it.
      final had = previous == null ? null : _positionOf(previous);
      if (had != null && had != position) {
        _guarded(_removing, () => _engine(had).remove(messageId));
      }
      if (position != null) {
        _guarded(_receiving, () => _engine(position).receive(document, messageId));
      } else if (previous == null || had != null) {
        reportPartIssue(
          () =>
              'No renderer reads the ${document.format} UI'
              '${document.version == null ? '' : ' (version ${document.version})'} of reply '
              '$messageId, so it shows only its text, or nothing when it has none.',
        );
      }
    }
  }

  /// What the app draws, for the agent's instructions.
  ///
  /// It reads `{v: 1, renderers: [...], components: [...]}`. Each renderer adds what
  /// [AIUIRenderer.capabilities] says, given the app's components and tools sorted by name. The
  /// result is a new copy each time.
  Map<String, Object?> get capabilities => <String, Object?>{
    'v': 1,
    'renderers': [
      for (final renderer in renderers)
        <String, Object?>{
          ...deepCopy(renderer.capabilities(components, _toolDefinitions))! as Map<String, Object?>,
          'format': renderer.format,
        },
    ],
    'components': [for (final component in components) component.definition.toJson()],
  };

  /// Frees every engine.
  ///
  /// The host draws nothing afterwards, sends no actions, and [runTool] throws.
  void dispose() {
    _isDisposed = true;
    for (final engine in _engines.values) {
      _guarded(_disposing, engine.dispose);
    }
    _engines.clear();
    _built.clear();
    _states.clear();
    _received.clear();
  }

  List<AIUIToolDefinition> get _toolDefinitions => List.unmodifiable(
    <AIUIToolDefinition>[
      for (final tool in _tools.values)
        AIUIToolDefinition(
          name: tool.name,
          description: tool.description,
          inputSchema: tool.parameters,
          isReadOnly: _readOnlyTools.contains(tool.name),
        ),
    ]..sort((a, b) => a.name.compareTo(b.name)),
  );

  // The widget of a reply's document from the first renderer that reads its format and version.
  // The engine is asked once per document, and a document it throws on shows nothing.
  Widget? _content(AIUIPart document, String messageId) {
    if (_isDisposed) return null;
    if (_built[messageId] case (final built, final content) when built == document) return content;
    final position = _positionOf(document);
    final content = position == null
        ? null
        : _guarded(_building, () => _engine(position).view(document, messageId));
    _built[messageId] = (document, content);
    return content;
  }

  int? _positionOf(AIUIPart document) {
    final position = renderers.indexWhere(
      (renderer) => renderer.format == document.format && renderer.supports(document.version),
    );
    return position < 0 ? null : position;
  }

  AIUIEngine _engine(int position) =>
      _engines.putIfAbsent(position, () => renderers[position].makeEngine(this));

  @override
  String toString() =>
      'AIUIHost(renderers: [${renderers.map((renderer) => renderer.format).join(', ')}], '
      'components: $components)';
}

// Calls a renderer's engine, reporting what it throws to [FlutterError.onError] rather than
// letting one reply's UI break the conversation. Returns `null` when it throws.
T? _guarded<T>(String doing, T Function() call) {
  try {
    return call();
  } on Object catch (error, stack) {
    _report(error, stack, doing);
    return null;
  }
}

void _report(Object error, StackTrace stack, String doing) => FlutterError.reportError(
  FlutterErrorDetails(
    exception: error,
    stack: stack,
    library: 'stream_agents_ui',
    context: ErrorDescription(doing),
  ),
);

// The reason a tool's error gives, or `null` when it gives none.
String? _failure(Object error) {
  final message = switch (error) {
    AgentsException(:final message) => message,
    StateError(:final message) => message,
    UnsupportedError(:final message) => message,
    FormatException(:final message) => message,
    ArgumentError(:final String message) => message,
    AssertionError(:final String message) => message,
    Exception() when '$error'.startsWith('Exception: ') => '$error'.substring('Exception: '.length),
    _ => null,
  };
  return message == null || message.trim().isEmpty ? null : message;
}

// What the host was doing when an engine threw, for the error report.
const _receiving = "while passing a reply's UI to its renderer";
const _removing = "while removing a reply's UI from its renderer";
const _building = "while building a reply's UI";
const _disposing = "while disposing a renderer's engine";

/// Why [AIUIHosting.runTool] did not run a tool, or the tool failed.
final class AIUIToolException implements Exception {
  /// Creates an [AIUIToolException].
  const AIUIToolException(this.message);

  /// What went wrong.
  final String message;

  @override
  String toString() => 'AIUIToolException: $message';
}

/// The generated UI of one reply, drawn by the [AIUIHost]'s renderer for its format.
///
/// When [canShow] is false, show the reply's text instead. The host asks the renderer's engine for
/// the reply's widget once per document, and every [AIUIView] of it shows the same widget.
class AIUIView extends StatelessWidget {
  /// Creates an [AIUIView].
  const AIUIView({super.key, required this.host, required this.document, required this.messageId});

  /// The host that draws it.
  final AIUIHost host;

  /// The reply's generated UI.
  final AIUIPart document;

  /// The reply's id.
  final String messageId;

  /// Whether the host draws something for the reply.
  ///
  /// When it doesn't, show the reply's text instead.
  bool get canShow => host._content(document, messageId) != null;

  @override
  Widget build(BuildContext context) {
    final content = host._content(document, messageId);
    if (content == null) return const SizedBox.shrink();
    return Align(
      alignment: AlignmentDirectional.topStart,
      heightFactor: 1,
      child: AIUIEntering(isStage: true, isStreaming: document.isStreaming, child: content),
    );
  }
}
