import 'package:meta/meta.dart';
import 'package:stream_agents_core/stream_agents_core.dart';

import '../voice_call_session.dart';
import 'call_host.dart';
import 'make_sfu_call.dart';

/// Somebody on a call, as its media server sees them.
@immutable
final class VoiceParticipant {
  /// Creates a participant.
  const VoiceParticipant({
    required this.isLocal,
    this.isAudioEnabled = false,
    this.isSpeaking = false,
    this.audioLevel = 0,
  });

  /// Whether it is this device.
  final bool isLocal;

  /// Whether they send audio, and it is not muted.
  final bool isAudioEnabled;

  /// Whether they are heard talking.
  final bool isSpeaking;

  /// How loud they are, 0 to 1.
  final double audioLevel;

  @override
  bool operator ==(Object other) =>
      other is VoiceParticipant &&
      other.isLocal == isLocal &&
      other.isAudioEnabled == isAudioEnabled &&
      other.isSpeaking == isSpeaking &&
      other.audioLevel == audioLevel;

  @override
  int get hashCode => Object.hash(isLocal, isAudioEnabled, isSpeaking, audioLevel);
}

/// What a voice session needs of the call it is on, whatever carries the call's audio.
abstract interface class VoiceCallJoining implements VoiceCallSession {
  /// Told once when the call ends without [leave]: with null when it ended for everybody, and with
  /// why otherwise.
  abstract void Function(AgentsException? failure)? onEnded;

  /// Whether the call is worth joining again: without the agent, there is nobody to come back to.
  abstract bool Function() isWanted;

  /// Told when the app is swiped away while the call keeps the microphone on in the background.
  /// A call that has no such signal never tells it.
  abstract void Function()? onAppClosed;

  /// Told when the media server muted this device, after which [isMuted] is true. A call that
  /// does not hear of one never tells it.
  abstract void Function()? onRemoteMute;

  /// Everybody on the call.
  StateEmitter<List<VoiceParticipant>> get participants;

  /// Whether the call was left or ended, or is about to be.
  bool get isOver;

  /// Whether this device is muted, as the last [setMuted] or the media server wanted it.
  bool get isMuted;

  /// Joins the call, creating it if the agent has not yet, and turns the microphone on unless
  /// [muted]. Throws what refused it, and when the call is left or ended meanwhile; a call that
  /// throws is left.
  Future<void> join({required bool muted});

  /// Mutes or unmutes this device. Throws an [AgentsException] when the microphone could not be
  /// changed.
  Future<void> setMuted(bool muted);

  /// Plays out of the loudspeaker, or the earpiece.
  Future<void> setSpeakerEnabled(bool enabled);

  /// Leaves the call, a join under way included. A later leave waits for the first.
  Future<void> leave();

  /// Leaves the call as one that ended under this device, which [onEnded] is told of: because of
  /// [failure], or as when it ended for everybody when it is null. The others stay on it, and a
  /// join under way fails, with [failure] when there is one.
  Future<void> end([AgentsException? failure]);
}

/// Makes a call of `type:id` that is not joined yet, for the user of [host].
typedef VoiceCallMake =
    VoiceCallJoining Function({required String type, required String id, required CallHost host});

/// What makes a voice session's call. A call engine, which is what carries a call's audio,
/// registers its [VoiceCallMake] here.
// ignore: avoid_classes_with_only_static_members, a namespace for the registry.
abstract final class VoiceCallBuilder {
  /// What the next call is made with, or null when no engine is registered. Setting it replaces
  /// the one registered.
  // The WebRTC calls of this package from the start, in place of a registration when the app
  // starts, which the package has no hook for yet.
  static VoiceCallMake? make = makeSfuCall;

  /// Registers [make] unless an engine is registered already.
  static void registerIfNeeded(VoiceCallMake make) => VoiceCallBuilder.make ??= make;
}
