import 'piccolo_types.dart';
import 'platform/piccolo_platform.dart';

/// The audio controls of a [PiccoloCall], at `call.audio`.
class PiccoloAudioController {
  /// Creates the audio controls of [call].
  PiccoloAudioController(PiccoloPlatformCall call) : _call = call;

  final PiccoloPlatformCall _call;

  /// The audio state now.
  AudioState get state => _call.state.audio;

  /// The audio levels as the platform SDK measures them, about thirty times a second and only
  /// while listened to. Android measures over the last second of audio, so its values change
  /// once a second.
  Stream<AudioLevels> get levels => _call.levels;

  /// Mutes or unmutes the microphone.
  Future<void> setMuted({required bool muted}) => _call.setMuted(muted: muted);

  /// Mutes or unmutes playback.
  Future<void> setOutputMuted({required bool muted}) => _call.setOutputMuted(muted: muted);

  /// Plays audio on [route].
  Future<void> setRoute(AudioRoute route) => _call.setRoute(route);

  /// Captures from the device with [id], one of [AudioState.inputDevices], or from the default
  /// one when null.
  Future<void> setInputDevice(String? id) => _call.setInputDevice(id);

  /// Plays on the device with [id], one of [AudioState.outputDevices], or on the default one when
  /// null.
  Future<void> setOutputDevice(String? id) => _call.setOutputDevice(id);

  /// Turns echo cancellation on or off.
  Future<void> setEchoCancellation({required bool enabled}) =>
      _call.setEchoCancellation(enabled: enabled);

  /// Stops or resumes listening to the participant with [sessionId], on this device only.
  Future<void> setParticipantMuted(String sessionId, {required bool muted}) =>
      _call.setParticipantMuted(sessionId, muted: muted);

  /// Whether the participant with [sessionId] is muted on this device.
  bool isParticipantMuted(String sessionId) => state.mutedParticipants.contains(sessionId);
}
