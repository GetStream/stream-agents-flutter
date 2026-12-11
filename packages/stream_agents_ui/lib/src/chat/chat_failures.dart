// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'package:meta/meta.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_chat/stream_chat.dart' as stream;

/// What to publish [error] as, as [AgentsException.reporting] does, but with a Stream Chat error
/// said in its own message: its `toString` lists its fields, the server's whole response among
/// them.
@internal
AgentsException reportingFailure(Object error) => switch (error) {
  stream.StreamChatError(:final message) when message.trim().isNotEmpty => TransportException(
    error,
    description: message,
  ),
  _ => AgentsException.reporting(error),
};

/// Whether [cause] is Stream Chat's server answering, such as refusing an API key, rather than
/// the network failing to reach it.
@internal
bool isChatServerAnswer(Object? cause) => switch (cause) {
  stream.StreamChatNetworkError(:final statusCode?) => statusCode >= 400 && statusCode < 500,
  stream.StreamWebSocketError(:final data) => data != null,
  _ => false,
};
