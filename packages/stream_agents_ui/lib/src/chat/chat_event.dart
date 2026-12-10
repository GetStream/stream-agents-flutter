import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_core/stream_core.dart';

import 'ai_message_parts.dart';

/// Encodes what the chat socket sends and decodes what Stream Chat's v2 connect writes.
///
/// `connection.ok` and `health.check` are [HealthCheckFrame]s, which keep the socket alive and,
/// the first time, open it; `connection.error` is a [ConnectionErrorFrame]; anything else with a
/// type is a [ChatEvent]. A frame that is not a JSON object with a type throws, and the socket
/// drops it.
@internal
final class ChatWsCodec implements WebSocketMessageCodec<WsEvent, WsRequest> {
  /// Creates a [ChatWsCodec].
  const ChatWsCodec();

  @override
  Object encode(WsRequest message) => jsonEncode(message.toJson());

  @override
  WsEvent decode(Object message) {
    final json = jsonDecode(message.toString());
    if (json case {'type': final String type}) {
      final fields = json as Map<String, Object?>;
      return switch (type) {
        'connection.ok' || 'health.check' => HealthCheckFrame.fromJson(fields),
        'connection.error' => ConnectionErrorFrame.fromJson(fields),
        _ => ChatEvent(type, fields),
      };
    }
    throw FormatException('not a Stream Chat frame', message);
  }
}

/// A frame that keeps the chat socket alive, and the one that opens it.
@internal
final class HealthCheckFrame extends WsEvent {
  /// Creates a [HealthCheckFrame] for the connection [connectionId].
  const HealthCheckFrame({required this.connectionId});

  /// Reads the frame Stream sent.
  factory HealthCheckFrame.fromJson(Map<String, Object?> json) =>
      HealthCheckFrame(connectionId: json['connection_id']! as String);

  /// The id the connection is known by while it stays open, which a channel is watched with.
  final String connectionId;

  @override
  HealthCheckInfo get healthCheckInfo => HealthCheckInfo(connectionId: connectionId);
}

/// A frame refusing or closing the chat socket with an error.
@internal
final class ConnectionErrorFrame extends WsEvent {
  /// Creates a [ConnectionErrorFrame] reporting [error].
  const ConnectionErrorFrame({required this.error});

  /// Reads the frame Stream sent.
  factory ConnectionErrorFrame.fromJson(Map<String, Object?> json) =>
      ConnectionErrorFrame(error: StreamApiError.fromJson(json['error']! as Map<String, Object?>));

  /// Why the connection was refused or closed.
  @override
  final StreamApiError error;
}

/// One of a channel's events, as Stream Chat's v2 connect writes it: custom data nested under
/// `custom`, as the message's and each attachment's.
///
/// The frame is kept whole, so a type this SDK does not read still decodes, and is skipped where
/// it is handed on.
@internal
final class ChatEvent extends WsEvent {
  /// Creates a [ChatEvent] of [type] from the frame's [_fields].
  const ChatEvent(this.type, this._fields);

  /// What happened, such as `message.new`.
  final String type;

  final Map<String, Object?> _fields;

  /// The channel it is about, `type:id`, or empty.
  String get cid => switch (_fields['cid']) {
    final String cid => cid,
    _ => '',
  };

  /// The message a `message.*` event carries, as it is now.
  ChannelMessage? get message => switch (_fields['message']) {
    final Map<String, Object?> message => ChannelMessage.fromJson(message),
    _ => null,
  };

  /// Whether a `message.deleted` removed the message for good rather than marking it deleted.
  bool get isHardDelete => _fields['hard_delete'] == true;
}

/// A message of a Stream Chat channel, as much of it as a conversation with an agent shows.
@internal
@immutable
final class ChannelMessage {
  /// Creates a [ChannelMessage].
  ChannelMessage({
    required this.id,
    this.text = '',
    this.authorId = '',
    this.isDeleted = false,
    this.isThreadReply = false,
    this.isShadowed = false,
    this.changedAt,
    Map<String, Object?> custom = const {},
    List<ChannelAttachment> attachments = const [],
  }) : custom = deepUnmodifiableJson(custom)! as Map<String, Object?>,
       attachments = List.unmodifiable(attachments);

  /// Reads one message of a frame or an answer, or null for one with no id.
  static ChannelMessage? fromJson(Map<String, Object?> json) {
    final id = json['id'];
    if (id is! String || id.isEmpty) return null;
    final parent = json['parent_id'];
    return ChannelMessage(
      id: id,
      text: switch (json['text']) {
        final String text => text,
        _ => '',
      },
      authorId: switch (json['user']) {
        {'id': final String author} => author,
        _ => '',
      },
      isDeleted: json['deleted_at'] != null || json['type'] == 'deleted',
      isThreadReply: parent is String && parent.isNotEmpty && json['show_in_channel'] != true,
      isShadowed: json['shadowed'] == true,
      changedAt: [
        for (final field in const ['updated_at', 'deleted_at'])
          if (json[field] case final num at when at.isFinite) at,
      ].fold<num?>(null, (latest, at) => latest == null || at > latest ? at : latest),
      custom: switch (json['custom']) {
        final Map<String, Object?> custom => custom,
        _ => const {},
      },
      attachments: [
        if (json['attachments'] case final List<Object?> attachments)
          for (final attachment in attachments)
            if (attachment case final Map<String, Object?> fields)
              ChannelAttachment.fromJson(fields),
      ],
    );
  }

  /// The messages of a channel query's answer, oldest first, as Stream lists them.
  ///
  /// Throws an [UnreadableException] for an answer that is not a JSON object.
  static List<ChannelMessage> page(Object? answer) {
    if (answer is! Map<String, Object?>) {
      throw const UnreadableException("Stream Chat's channel is not JSON");
    }
    return [
      if (answer['messages'] case final List<Object?> messages)
        for (final message in messages)
          if (message case final Map<String, Object?> fields) ?ChannelMessage.fromJson(fields),
    ];
  }

  /// The message's id.
  final String id;

  /// The message's text.
  final String text;

  /// Who wrote it, the author's user id.
  final String authorId;

  /// Marked deleted: a message deleted for good is gone instead.
  final bool isDeleted;

  /// A reply in a thread the channel does not show.
  final bool isThreadReply;

  /// Written by somebody shadow banned: Stream sends it, and Stream Chat's own clients hide it.
  final bool isShadowed;

  /// When Stream last changed it, in nanoseconds since 1970: its `updated_at`, or its `deleted_at`
  /// once deleted, since deleting it leaves `updated_at` as it was. Null when it carries neither.
  final num? changedAt;

  /// The message's custom data, such as the router's `ai_generated` and `generating`.
  final Map<String, Object?> custom;

  /// The message's attachments, in order.
  final List<ChannelAttachment> attachments;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChannelMessage &&
          other.id == id &&
          other.text == text &&
          other.authorId == authorId &&
          other.isDeleted == isDeleted &&
          other.isThreadReply == isThreadReply &&
          other.isShadowed == isShadowed &&
          other.changedAt == changedAt &&
          deepJsonEquals(other.custom, custom) &&
          _sameAttachments(other.attachments, attachments);

  @override
  int get hashCode => Object.hash(
    id,
    text,
    authorId,
    isDeleted,
    isThreadReply,
    isShadowed,
    changedAt,
    deepJsonHash(custom),
    Object.hashAll(attachments),
  );

  static bool _sameAttachments(List<ChannelAttachment> a, List<ChannelAttachment> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// One of a message's attachments: its type, and every other field, its custom data's beside
/// the rest, as Stream Chat's own clients keep it.
@internal
@immutable
final class ChannelAttachment {
  /// Creates a [ChannelAttachment].
  ChannelAttachment({required this.type, Map<String, Object?> payload = const {}})
    : payload = deepUnmodifiableJson(payload)! as Map<String, Object?>;

  /// Reads one attachment of a message: its `custom` merged in, its own fields winning.
  factory ChannelAttachment.fromJson(Map<String, Object?> json) {
    final fields = {...json};
    final type = fields.remove('type');
    final custom = fields.remove('custom');
    return ChannelAttachment(
      type: type is String ? type : '',
      payload: {if (custom case final Map<String, Object?> custom) ...custom, ...fields},
    );
  }

  /// What it is, such as `image` or the router's `ai_tool_call`.
  final String type;

  /// Every other field.
  final Map<String, Object?> payload;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChannelAttachment && other.type == type && deepJsonEquals(other.payload, payload);

  @override
  int get hashCode => Object.hash(type, deepJsonHash(payload));
}

/// A channel's id as Stream Chat names it, `type:id`.
@internal
@immutable
final class ChannelId {
  /// Reads [cid], throwing a [ConfigurationException] for one that is not `type:id`.
  factory ChannelId.parse(String cid) {
    final colon = cid.indexOf(':');
    final type = colon < 0 ? '' : cid.substring(0, colon);
    final id = colon < 0 ? '' : cid.substring(colon + 1);
    if (type.isEmpty ||
        id.isEmpty ||
        const {'.', '..'}.contains(type) ||
        const {'.', '..'}.contains(id)) {
      throw ConfigurationException(
        '"$cid" is not a Stream Chat channel, such as agent:conversation-1',
      );
    }
    return ChannelId._(type, id);
  }

  const ChannelId._(this.type, this.id);

  /// The channel's type, such as `agent`.
  final String type;

  /// The channel's id within its type.
  final String id;

  @override
  bool operator ==(Object other) => other is ChannelId && other.type == type && other.id == id;

  @override
  int get hashCode => Object.hash(type, id);

  @override
  String toString() => '$type:$id';
}
