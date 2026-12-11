import 'dart:async';

import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';

/// Substrings (lowercased) in exception messages that indicate an offline or unreachable network.
const _offlineHints = <String>[
  'unable to resolve host',
  'failed host lookup',
  'network is unreachable',
  'network is down',
  'connection refused',
  'connection reset',
  'connection aborted',
  'software caused connection abort',
  'socketexception',
  'no internet',
  'offline',
  'timed out',
  'could not get through',
  'failed to fetch',
  'no address associated with hostname',
  'broken pipe',
];

/// Returns whether [error] indicates that the device is offline or the network is unreachable.
///
/// Treats [TransportException], [SocketClosedException], and [TimeoutException] as offline
/// failures, inspects [TransportException.cause], and checks lowercased messages of non-router
/// errors for common network and socket failure phrases. A [RouterException], a
/// [ReportedException], a [CallFailedException] and Stream Chat's server answering with a
/// status are answers that arrived, from the router, the agent, Stream Video and Stream Chat, so
/// they are never offline, whatever their message says.
bool isOfflineError(Object? error) {
  if (error == null) return false;
  if (error is RouterException || error is ReportedException || error is CallFailedException) {
    return false;
  }
  if (error is TransportException) {
    return !isChatServerAnswer(error.cause);
  }
  if (error is SocketClosedException || error is TimeoutException) {
    return true;
  }
  final text = switch (error) {
    AgentsException(:final message) => '$message $error'.toLowerCase(),
    _ => '$error'.toLowerCase(),
  };
  for (final hint in _offlineHints) {
    if (text.contains(hint)) return true;
  }
  return false;
}
