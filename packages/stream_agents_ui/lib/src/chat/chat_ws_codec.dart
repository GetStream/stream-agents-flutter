import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:stream_core/stream_core.dart';

import 'chat_event.dart';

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
