import 'package:meta/meta.dart';
import 'package:stream_core/stream_core.dart';

import 'channel_message.dart';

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
