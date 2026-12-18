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
    if (json is Map<String, Object?>) {
      if (json['type'] case final String type) {
        return switch (type) {
          'connection.ok' || 'health.check' => HealthCheckFrame.fromJson(json),
          'connection.error' => ConnectionErrorFrame.fromJson(json),
          _ => ChatEvent(type, json),
        };
      }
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
  factory HealthCheckFrame.fromJson(Map<String, Object?> json) => switch (json) {
    {'connection_id': final String id} => HealthCheckFrame(connectionId: id),
    _ => throw FormatException('a health check without a connection id', json),
  };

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
  factory ConnectionErrorFrame.fromJson(Map<String, Object?> json) => switch (json) {
    {'error': final Map<String, Object?> error} => ConnectionErrorFrame(
      error: StreamApiError.fromJson(error),
    ),
    _ => throw FormatException('a connection error without an error', json),
  };

  /// Why the connection was refused or closed.
  @override
  final StreamApiError error;
}
