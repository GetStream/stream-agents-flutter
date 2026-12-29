import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

/// How far an `AgentSessionController` has got in opening its session.
///
/// See also:
///
///  * `AgentSessionController.connection`, which publishes it.
///  * `AgentSessionSnapshot.connection`, which carries it to builders.
@immutable
sealed class SessionConnectionState {
  /// Creates a [SessionConnectionState].
  const SessionConnectionState();
}

/// Nothing is open yet.
///
/// `open()` opens the session, as do, depending on how the controller was made, the first
/// question, the person writing or a call.
final class SessionConnectionIdle extends SessionConnectionState {
  /// Creates a [SessionConnectionIdle] state.
  const SessionConnectionIdle();

  @override
  bool operator ==(Object other) => other is SessionConnectionIdle;

  @override
  int get hashCode => 0x301;

  @override
  String toString() => 'SessionConnectionIdle()';
}

/// The session is being opened.
final class SessionConnectionConnecting extends SessionConnectionState {
  /// Creates a [SessionConnectionConnecting] state.
  const SessionConnectionConnecting();

  @override
  bool operator ==(Object other) => other is SessionConnectionConnecting;

  @override
  int get hashCode => 0x302;

  @override
  String toString() => 'SessionConnectionConnecting()';
}

/// The session is open and its conversation shows.
final class SessionConnectionReady extends SessionConnectionState {
  /// Creates a [SessionConnectionReady] state.
  const SessionConnectionReady();

  @override
  bool operator ==(Object other) => other is SessionConnectionReady;

  @override
  int get hashCode => 0x303;

  @override
  String toString() => 'SessionConnectionReady()';
}

/// The session could not be opened. `retry()` tries again.
///
/// Two failures are equal when [message] and [isOffline] are; [cause] is not compared.
final class SessionConnectionFailed extends SessionConnectionState {
  /// Creates a [SessionConnectionFailed] state.
  const SessionConnectionFailed({required this.message, this.cause, this.isOffline = false});

  /// Why opening failed, in the words of [cause]. Not translated.
  final String message;

  /// The failure opening ran into, when there is one.
  final AgentsException? cause;

  /// Whether the device could not reach the network.
  final bool isOffline;

  @override
  bool operator ==(Object other) =>
      other is SessionConnectionFailed && other.message == message && other.isOffline == isOffline;

  @override
  int get hashCode => Object.hash(message, isOffline);

  @override
  String toString() => 'SessionConnectionFailed(message: $message, isOffline: $isOffline)';
}
