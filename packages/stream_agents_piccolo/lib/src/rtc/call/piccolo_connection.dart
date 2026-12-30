import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_voice_internal/engine.dart';

/// The person did not allow the microphone, which a call needs.
const microphoneNotAllowed = TransportException(MicrophoneNotAllowed());

/// What [microphoneNotAllowed] holds.
final class MicrophoneNotAllowed implements Exception {
  /// Creates the refusal.
  const MicrophoneNotAllowed();

  @override
  String toString() => 'the microphone is not allowed';
}

/// Why a connection to a call's media server is over.
sealed class ConnectionEnd implements Exception {
  const ConnectionEnd();
}

/// The call is over for this device: for everybody when [failure] is null, and refused with it
/// otherwise. Joining again does not change it.
final class ConnectionOver extends ConnectionEnd {
  /// Creates the end of a call, refused with [failure] if any.
  const ConnectionOver([this.failure]);

  /// Why this device may not be on the call, or null when the call ended.
  final AgentsException? failure;
}

/// The connection went while the call goes on, so the call is worth joining again.
final class ConnectionLost extends ConnectionEnd {
  /// Creates a loss for [reason].
  const ConnectionLost(this.reason);

  /// What happened.
  final String reason;
}

/// The media server sent this device elsewhere, which a join under way follows too.
final class ConnectionMoved extends ConnectionLost {
  /// Creates a move off [migratingFrom] for [reason].
  const ConnectionMoved(super.reason, {this.migratingFrom});

  /// The media server left, which the next join names, or null when any will do.
  final String? migratingFrom;
}

/// One connection of a call to a media server: this device's microphone sent, the call's audio
/// played.
abstract interface class PiccoloConnection {
  /// How loud what is played and what the microphone sends are, while listened to.
  Stream<({double agent, double user})> get levels;

  /// Whether the microphone is off on this connection.
  bool get isMuted;

  /// Joins, and completes once the media server took the join. Throws a [ConnectionEnd].
  Future<void> join();

  /// Has [onEnd] told once when the connection is over and [onRemoteMute] when the media server
  /// muted this device, starting with what happened since the join.
  void listen({
    required void Function(ConnectionEnd end) onEnd,
    required void Function() onRemoteMute,
  });

  /// Tells nobody anything from now on.
  void stopListening();

  /// Mutes or unmutes the microphone, and completes once it is as the last call to this asked.
  /// Throws an [AgentsException] when it could not.
  Future<void> setMuted(bool muted);

  /// Plays out of the loudspeaker, or the earpiece.
  Future<void> setSpeakerEnabled(bool enabled);

  /// Leaves and releases the connection, a join under way included.
  Future<void> leave();
}

/// Makes the connections of a call.
abstract interface class PiccoloConnector {
  /// Asks the person for the microphone and returns whether they allow it.
  Future<bool> requestMicrophone();

  /// A connection to the media server of [credentials], for the call [cid], not joined yet.
  PiccoloConnection connect(
    CallCredentials credentials, {
    required String cid,
    required bool muted,
  });
}
