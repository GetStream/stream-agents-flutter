import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/internal.dart' show MutableStateEmitter;
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_voice_internal/src/rtc/call/voice_call_joining.dart';

/// What makes an app's calls until the test ends, in place of an engine with audio.
final class FakeVoiceEngine {
  /// Registers an engine whose calls are [calls].
  static FakeVoiceEngine register() {
    final engine = FakeVoiceEngine();
    final registered = VoiceCallBuilder.make;
    addTearDown(() => VoiceCallBuilder.make = registered);
    VoiceCallBuilder.make = ({required type, required id, required host}) {
      final call = FakeVoiceCall(callType: type, callId: id, leaving: () => engine.leaving);
      engine.calls.add(call);
      return call;
    };
    return engine;
  }

  /// Each call that was made, in order.
  final calls = <FakeVoiceCall>[];

  /// What leaving a call waits for.
  Future<void>? leaving;

  FakeVoiceCall get call => calls.last;
}

/// A call without audio: it does what it is told, and ends when the test says so.
final class FakeVoiceCall implements VoiceCallJoining {
  FakeVoiceCall({required this.callType, required this.callId, Future<void>? Function()? leaving})
    : _waitsFor = leaving;

  final Future<void>? Function()? _waitsFor;

  @override
  final String callType;

  @override
  final String callId;

  @override
  String get cid => '$callType:$callId';

  @override
  void Function(AgentsException? failure)? onEnded;

  @override
  bool Function() isWanted = () => true;

  @override
  void Function()? onAppClosed;

  @override
  void Function()? onRemoteMute;

  @override
  StateEmitter<List<VoiceParticipant>> get participants => _participants;
  final _participants = MutableStateEmitter<List<VoiceParticipant>>(const []);

  bool wasJoined = false;
  bool hasLeft = false;

  @override
  bool isMuted = false;

  /// Whether the microphone was asked for, by an unmute.
  bool isMicrophoneAsked = false;

  /// Holds the opening of the microphone back until it completes.
  Completer<void>? microphoneGate;

  @override
  bool get isOver => hasLeft;

  @override
  Future<void> join({required bool muted}) async {
    if (isOver) {
      throw const CallFailedException('this call is over: join it again with a new one');
    }
    isMuted = muted;
    wasJoined = true;
  }

  @override
  Future<void> setMuted(bool muted) async {
    isMuted = muted;
    if (!muted) {
      isMicrophoneAsked = true;
      await microphoneGate?.future;
    }
  }

  @override
  Future<void> setSpeakerEnabled(bool enabled) async {}

  // A later leave waits for the first, as a call's does.
  @override
  Future<void> leave() => _leaving ??= _leave();
  Future<void>? _leaving;

  Future<void> _leave() async {
    hasLeft = true;
    await _waitsFor?.call();
    unawaited(_participants.close());
  }

  @override
  Future<void> end([AgentsException? failure]) async {
    if (isOver) {
      return;
    }
    await leave();
    onEnded?.call(failure);
  }

  /// The media server mutes this device.
  void muteByServer() {
    isMuted = true;
    onRemoteMute?.call();
  }

  /// The call ends for everybody, as when the agent ends it.
  Future<void> endForEverybody() => end();

  /// The call is lost, and cannot be joined again.
  Future<void> lose() => end(const CallFailedException('the call could not be joined again'));
}
