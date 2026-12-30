import 'dart:async';

import 'package:stream_agents_piccolo/src/rtc/call/piccolo_connection.dart';
import 'package:stream_agents_piccolo/src/rtc/call/piccolo_link.dart';
import 'package:stream_agents_voice_internal/engine.dart' show CallCredentials;
import 'package:stream_piccolo_flutter/stream_piccolo_flutter.dart';

/// PiccoloRTC without a media server: a call's connections run on plugin calls the test drives.
final class FakePiccolo implements PiccoloConnector {
  /// Each call the plugin was asked for, in order.
  final calls = <FakePiccoloCall>[];

  /// What the person answers when asked for the microphone.
  bool allowsMicrophone = true;

  /// Whether the media server takes a join as soon as it is sent.
  bool attaches = true;

  /// The call the plugin was asked for last.
  FakePiccoloCall get call => calls.last;

  @override
  Future<bool> requestMicrophone() async => allowsMicrophone;

  @override
  PiccoloConnection connect(
    CallCredentials credentials, {
    required String cid,
    required bool muted,
  }) => PiccoloLink(
    credentials,
    cid: cid,
    muted: muted,
    make: (config) {
      final call = FakePiccoloCall(config, attaches: attaches);
      calls.add(call);
      return call;
    },
  );
}

/// The plugin's call, which records what it was told and says what the test has it say.
final class FakePiccoloCall implements PiccoloCall {
  FakePiccoloCall(this.config, {required this._attaches}) : isMuted = config.audio.startMuted;

  @override
  final PiccoloCallConfig config;
  final bool _attaches;
  final _events = StreamController<CallEvent>.broadcast(sync: true);
  final _states = StreamController<PiccoloCallState>.broadcast(sync: true);
  final _levels = StreamController<AudioLevels>.broadcast(sync: true);

  final _joining = Completer<void>();

  bool isMuted;

  /// Holds a change of the microphone back until it completes.
  Completer<void>? microphoneGate;

  /// Where the audio was last told to play.
  AudioRoute? route;
  bool hasLeft = false;

  @override
  late final PiccoloAudioController audio = _FakeAudio(this);

  @override
  Stream<CallEvent> get events => _events.stream;

  @override
  Stream<PiccoloCallState> get states => _states.stream;

  @override
  PiccoloCallState get state => PiccoloCallState(
    connection: ConnectionState.attached,
    sessionId: 'session',
    selfParticipantId: 1,
    generation: 1,
    stats: const CallStats(
      state: ConnectionState.attached,
      generation: 1,
      quality: ConnectionQuality.good,
    ),
    audio: AudioState(
      canPublish: true,
      isMuted: isMuted,
      isOutputMuted: false,
      route: route ?? AudioRoute.speaker,
    ),
  );

  @override
  Future<void> join() => _attaches ? Future.value() : _joining.future;

  @override
  Future<void> leave() async {
    hasLeft = true;
    await Future.wait([_events.close(), _states.close(), _levels.close()]);
  }

  /// Has the call say [event], as the media server or the device would.
  void say(CallEvent event) => _events.add(event);

  /// Closes the call as the media server does with [code]. A join it has not taken fails first,
  /// and the close that says why comes after it, as it can from the platform.
  void close(CloseCode code, {String reason = ''}) {
    final event = ClosedEvent(code: code, reason: reason);
    if (_attaches || _joining.isCompleted) {
      say(event);
      return;
    }
    _joining.completeError(const PiccoloException('join_failed', 'call closed before attach'));
    Timer.run(() => say(event));
  }

  /// Fails a join because the microphone did not start, with the platform's [message]: the error
  /// that says why comes first and the join fails after it, as on both platforms.
  void failAudio(String message) {
    say(ErrorEvent(code: 'audio_start_failed', message: message));
    _joining.completeError(PiccoloException('join_failed', 'audio_start_failed: $message'));
  }

  /// Asks for a token as the platform does, for [reason] on iOS and for none on Android.
  Future<String?> askToken([String? reason]) async =>
      (config.auth as PiccoloProviderAuth).fetch(reason);

  /// Mutes this device as the media server does. The event comes before the state that shows it,
  /// as it can from the platform.
  void muteRemotely() {
    say(const RemoteMutedEvent(RemoteMute(trackId: 1, reason: 0)));
    isMuted = true;
    _states.add(state);
  }

  /// Measures the audio: [rx] is what comes in and [tx] what the microphone sends.
  void measure({double rx = 0, double tx = 0}) => _levels.add(AudioLevels(rx: rx, tx: tx));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _FakeAudio implements PiccoloAudioController {
  _FakeAudio(this._call);

  final FakePiccoloCall _call;

  @override
  AudioState get state => _call.state.audio;

  @override
  Stream<AudioLevels> get levels => _call._levels.stream;

  @override
  Future<void> setMuted({required bool muted}) async {
    await _call.microphoneGate?.future;
    _call.isMuted = muted;
  }

  @override
  Future<void> setRoute(AudioRoute route) async => _call.route = route;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
