// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'package:meta/meta.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_core/stream_core.dart';

/// What to publish [error] as, as [AgentsException.reporting] does, but with Stream Chat's answer
/// said in its own message: its `toString` lists its fields, its status and code among them.
@internal
AgentsException reportingFailure(Object error) => switch (error) {
  // The app's own refusal to give a token, such as the router refusing to renew it, is reported as
  // itself rather than as the connection failing.
  StreamAuthenticationException(cause: final AgentsException refused) => refused,
  StreamApiException(:final message) when message.trim().isNotEmpty => TransportException(
    error,
    description: message,
  ),
  _ => AgentsException.reporting(error),
};

/// Whether [cause] is Stream Chat's server answering, with any status, such as refusing an API
/// key, rather than the network failing to reach it.
@internal
bool isChatServerAnswer(Object? cause) => cause is StreamApiException;
