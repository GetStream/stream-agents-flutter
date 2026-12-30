import 'dart:typed_data';

import '../piccolo_config.dart';
import '../piccolo_types.dart';
import 'method_channel_piccolo.dart';

/// What a platform does for `stream_piccolo_flutter`: it makes calls out of the platform's own
/// PiccoloRTC SDK.
abstract class PiccoloPlatform {
  /// The platform in use.
  static PiccoloPlatform instance = MethodChannelPiccolo();

  /// Makes a call that has not joined yet.
  PiccoloPlatformCall createCall(PiccoloCallConfig config);

  /// Asks the user for the microphone and returns whether they allow it.
  Future<bool> requestMicrophonePermission();
}

/// One call of the platform's SDK.
///
/// A failure is thrown as a [PiccoloException].
abstract class PiccoloPlatformCall {
  /// The call's state now.
  PiccoloCallState get state;

  /// Every new [state].
  Stream<PiccoloCallState> get states;

  /// What happens in the call.
  Stream<CallEvent> get events;

  /// The audio levels, measured only while listened to.
  Stream<AudioLevels> get levels;

  /// Joins and completes once attached.
  Future<void> join();

  /// Leaves, releases the call and closes its streams.
  Future<void> leave();

  /// Tells the call that the device's network changed.
  Future<void> networkChanged();

  /// Sends a custom event and returns whether the SDK took it.
  Future<bool> send(String name, Uint8List data, {required bool reliable});

  /// Mutes or unmutes the microphone.
  Future<void> setMuted({required bool muted});

  /// Mutes or unmutes playback.
  Future<void> setOutputMuted({required bool muted});

  /// Plays audio on [route].
  Future<void> setRoute(AudioRoute route);

  /// Captures from the device with [id], or from the default one.
  Future<void> setInputDevice(String? id);

  /// Plays on the device with [id], or on the default one.
  Future<void> setOutputDevice(String? id);

  /// Turns echo cancellation on or off.
  Future<void> setEchoCancellation({required bool enabled});

  /// Stops or resumes listening to the participant with [sessionId].
  Future<void> setParticipantMuted(String sessionId, {required bool muted});
}
