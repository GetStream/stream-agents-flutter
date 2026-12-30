import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_core/stream_core.dart';

import 'ai_message.dart';

/// A photo or file queued in `MessageComposer` to be sent with the user's next message.
///
/// Decoupled from any native picker plugin so apps can supply attachments from `image_picker`,
/// `file_picker`, camera captures, or in-memory bytes.
@immutable
final class ComposerAttachment {
  /// Creates a [ComposerAttachment] backed by in-memory [bytes].
  const ComposerAttachment.fromBytes({
    required this.name,
    required Uint8List this.bytes,
    this.path = '',
    this.mimeType,
  }) : _readBytes = null;

  /// Creates a [ComposerAttachment] backed by a lazy [readBytes] loader (for example wrapping an
  /// `XFile.readAsBytes` call without forcing a `cross_file` dependency).
  const ComposerAttachment.fromLoader({
    required this.name,
    required Future<Uint8List> Function() this._readBytes,
    this.path = '',
    this.mimeType,
    this.bytes,
  });

  /// Display filename, e.g. `'photo.jpg'`.
  final String name;

  /// Optional platform file path.
  final String path;

  /// Optional MIME type, e.g. `'image/jpeg'`.
  final String? mimeType;

  /// Optional preloaded bytes for immediate thumbnail preview.
  final Uint8List? bytes;

  final Future<Uint8List> Function()? _readBytes;

  // What a loader has read, kept per attachment so its preview and its send read the file once.
  // An attachment is immutable, so they live beside it rather than in it.
  static final _reads = Expando<Future<Uint8List>>('ComposerAttachment reads');
  static final _loaded = Expando<Uint8List>('ComposerAttachment loaded bytes');

  /// Reads the attachment bytes, returning [bytes] immediately if already in memory.
  ///
  /// A loader runs once per attachment instance, not per equal attachment: later calls on the
  /// same instance get what it read. A read that fails or reads no bytes is forgotten, so the
  /// next call tries again.
  Future<Uint8List> readAsBytes() {
    if (bytes case final cached?) return Future.syncValue(cached);
    final loader = _readBytes;
    if (loader == null) return Future.syncValue(Uint8List(0));
    if (_reads[this] case final reading?) return reading;
    final reading = _read(loader);
    _reads[this] = reading;
    // Forgotten only once stored, so a loader that throws before its first await is retried too.
    unawaited(
      reading.then<void>(
        (_) {},
        onError: (Object _) {
          if (identical(_reads[this], reading)) _reads[this] = null;
        },
      ),
    );
    return reading;
  }

  Future<Uint8List> _read(Future<Uint8List> Function() loader) async {
    final read = await loader();
    if (read.isEmpty) throw const FormatException('The attachment read no bytes');
    _loaded[this] = read;
    return read;
  }

  /// [bytes], or what [readAsBytes] has read so far: what a preview can show without waiting.
  @internal
  Uint8List? get loadedBytes => bytes ?? _loaded[this];

  /// Converts this queued attachment into an optimistic [MessageAttachment] for display while
  /// sending.
  MessageAttachment toMessageAttachment() => MessageAttachment.image(
    bytes: loadedBytes,
    name: name.takeUnless((it) => it.isEmpty),
    mimeType: mimeType,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ComposerAttachment &&
          other.name == name &&
          other.path == path &&
          other.mimeType == mimeType &&
          listEquals(other.bytes, bytes) &&
          other._readBytes == _readBytes;

  @override
  int get hashCode => Object.hash(name, path, mimeType, bytes?.let(Object.hashAll), _readBytes);

  @override
  String toString() => 'ComposerAttachment(name: $name, path: $path, mimeType: $mimeType)';
}

/// Selectable mode or modifier chip displayed in `MessageComposer` (for example `"Think harder"`).
@immutable
final class ChatOption {
  /// Creates a [ChatOption].
  const ChatOption({
    required this.id,
    String? title,
    String? shortTitle,
    this.description,
    this.icon,
    this.reasoningEffort,
    @Deprecated('Use title instead.') String? text,
  }) : assert(title != null || text != null, 'title is required'),
       title = title ?? text ?? '',
       shortTitle = shortTitle ?? title ?? text ?? '';

  /// Stable option identifier inspected by request builders (e.g. `'think_harder'`).
  final String id;

  /// The name shown in the attach menu.
  final String title;

  /// The name shown on the chip of the selected option. Defaults to [title].
  final String shortTitle;

  /// The name shown in the attach menu.
  @Deprecated('Use title instead.')
  String get text => title;

  /// Optional subtitle explaining what the option does.
  final String? description;

  /// Optional leading icon shown on the chip and picker row.
  final IconData? icon;

  /// How long the model may think first about a question asked with this option, such as `'high'`.
  final String? reasoningEffort;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChatOption &&
          other.id == id &&
          other.title == title &&
          other.shortTitle == shortTitle &&
          other.description == description &&
          other.icon == icon &&
          other.reasoningEffort == reasoningEffort;

  @override
  int get hashCode => Object.hash(id, title, shortTitle, description, icon, reasoningEffort);

  @override
  String toString() => 'ChatOption(id: $id, title: $title)';
}

/// Context passed to `AgentSessionController`'s `requestBuilder` when sending a prompt.
@immutable
final class AIRequestContext {
  /// Creates an [AIRequestContext].
  const AIRequestContext({
    required this.text,
    this.attachments = const [],
    this.chatOption,
    this.reasoningEffort,
    this.uiAction,
    this.isRegenerate = false,
  });

  /// Message text being sent.
  final String text;

  /// Attachments included with the prompt.
  final List<ComposerAttachment> attachments;

  /// Selected [ChatOption] active when the user sent the message, if any.
  final ChatOption? chatOption;

  /// How long the model may think first, such as `'high'`.
  final String? reasoningEffort;

  /// What the person did in the UI an earlier reply showed (such as [AIUIAction.json]), which
  /// [text] says in words.
  final Map<String, Object?>? uiAction;

  /// Whether this request was triggered by regenerating an earlier reply.
  final bool isRegenerate;
}

/// Per-request options forwarded to [Responses.create] when sending a message.
@immutable
final class AgentRequestOptions {
  /// Creates options for a single request.
  const AgentRequestOptions({this.maxOutputTokens, this.reasoningEffort, this.audio});

  /// Caps the answer, reasoning included. Left null, the session's own applies.
  final int? maxOutputTokens;

  /// How long the model may think first, e.g. `'high'`.
  ///
  /// Used only when neither the question nor its [ChatOption] sets one.
  final String? reasoningEffort;

  /// Optional voice note sent alongside or instead of text.
  final AgentAudio? audio;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AgentRequestOptions &&
          other.maxOutputTokens == maxOutputTokens &&
          other.reasoningEffort == reasoningEffort &&
          other.audio == audio;

  @override
  int get hashCode => Object.hash(maxOutputTokens, reasoningEffort, audio);

  @override
  String toString() =>
      'AgentRequestOptions(maxOutputTokens: $maxOutputTokens, '
      'reasoningEffort: $reasoningEffort, audio: $audio)';
}

/// Optimistic user message displayed immediately before the server/channel echoes it back.
@immutable
final class AIPendingMessage {
  /// Creates an [AIPendingMessage].
  const AIPendingMessage({
    required this.id,
    required this.text,
    this.attachments = const [],
    required this.createdAt,
  });

  /// Client-generated correlation identifier.
  final String id;

  /// Prompt text submitted by the user.
  final String text;

  /// Attachments displayed optimistically alongside [text].
  final List<MessageAttachment> attachments;

  /// Local timestamp when the user tapped send.
  final DateTime createdAt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AIPendingMessage &&
          other.id == id &&
          other.text == text &&
          listEquals(other.attachments, attachments) &&
          other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(id, text, Object.hashAll(attachments), createdAt);
}

/// High-level turn status of a conversation with an agent.
@Deprecated('Use ThinkingStatus instead.')
enum AIConversationStatus {
  /// Idle and ready for the next message.
  ready,

  /// A user message was submitted and the agent has not started streaming a reply yet.
  submitted,

  /// The agent is actively streaming a reply.
  streaming,

  /// The latest exchange failed.
  error;

  /// Whether the agent is currently working on a reply ([submitted] or [streaming]).
  bool get isAnswering => this == submitted || this == streaming;
}

/// Coarse activity state reported by the agent while working on a reply.
@Deprecated('Use AgentSessionController.status instead.')
enum AIAgentActivityState {
  /// The model is thinking before emitting text.
  thinking,

  /// The agent is running skills or checking external sources.
  checkingExternalSources,

  /// The model failed to produce a reply.
  error,
}

/// Live activity status reported by the agent while answering a turn.
///
/// A `ThinkingStatusThinking` carries the same label and skills.
@Deprecated('Use AgentSessionController.status instead.')
@immutable
final class AIAgentActivity {
  /// Creates an [AIAgentActivity].
  @Deprecated('Use AgentSessionController.status instead.')
  const AIAgentActivity({required this.state, this.text, this.skills = const []});

  /// High-level activity category.
  final AIAgentActivityState state;

  /// Optional status message to show as it is, such as `'Checking courier updates…'`. The views
  /// show it over [skills] when both are set.
  final String? text;

  /// The skills the agent is using, as the agent names them, such as `web_search`. The views show
  /// them with `AITranslations.workingOn`.
  final List<String> skills;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AIAgentActivity &&
          other.state == state &&
          other.text == text &&
          listEquals(other.skills, skills);

  @override
  int get hashCode => Object.hash(state, text, Object.hashAll(skills));

  @override
  String toString() => 'AIAgentActivity(state: $state, text: $text, skills: $skills)';
}

/// Thrown when an in-flight session or send operation is cancelled because the user stopped it or
/// closed the controller.
final class AIConversationCancelledException implements Exception {
  /// Creates an [AIConversationCancelledException].
  const AIConversationCancelledException();

  @override
  String toString() => 'AIConversationCancelledException';
}
