import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_webrtc_interface/stream_webrtc_interface.dart';

// ignore_for_file: subtype_of_sealed_class, the interface is meant to be faked in tests.

/// WebRTC without media: it answers what a call asks of it, and records what it was told.
final class FakeWebRtcEngine implements WebRtcEngine, PeerConnectionFactory, MediaDevices {
  /// An engine the app has until the test ends.
  static FakeWebRtcEngine register() {
    addTearDown(WebRtcEngine.debugUnregister);
    final engine = FakeWebRtcEngine();
    WebRtcEngine.instance = engine;
    return engine;
  }

  final connections = <FakePeerConnection>[];

  /// Each time the microphone was opened.
  final microphones = <FakeMicrophone>[];

  /// Whether the person was asked for the microphone.
  bool isMicrophoneAsked = false;

  /// Thrown when the microphone is opened next.
  Object? microphoneError;

  /// Holds the opening of the microphone back until it completes.
  Completer<void>? microphoneGate;

  /// Holds the making of the connection of this number back until it completes.
  (int, Completer<void>)? connectionGate;

  /// What is played, by the id of its audio element.
  final playing = <String, MediaStreamTrack>{};

  bool isFactoryDisposed = false;

  /// Whether a connection was still there when the factory went.
  bool leftConnections = false;

  /// What closing a call's connection waits for, as the call is left.
  Future<void>? leaving;

  /// Whether the device has an audio session to set up, as iOS does.
  bool hasAudioSession = false;
  String? output;

  /// The outputs there are, by id. One that is not the phone's own is a headset.
  List<String> outputs = ['speaker', 'earpiece'];

  @override
  void Function(dynamic event)? ondevicechange;

  FakeMicrophone get microphone => microphones.last;

  /// The newest connection that sends the microphone.
  FakePeerConnection get publisher => connections.lastWhere((it) => it.sent != null);

  @override
  WebRtcCapabilities get capabilities => const WebRtcCapabilities(
    supportsPerCallFactory: true,
    supportsAudioPlayoutPause: true,
    supportsAudioOutputSelection: true,
    supportsCameraSwitch: false,
    switchesAudioInputInPlace: true,
    selectsAudioOutputPerElement: false,
    supportsBroadcastExtension: false,
    supportsScreenShareSourceSelection: false,
    omitsEarpieceFromEnumeration: false,
    usesExactDeviceIdConstraints: false,
    reportsAudioInterruptions: false,
    supportsSystemManagedAudioFocus: false,
  );

  @override
  String? get webRtcVersion => '156';

  @override
  MediaDevices get mediaDevices => this;

  @override
  WebRtcAudio get audio => _FakeAudio(this);

  @override
  Future<PeerConnectionFactory> createPeerConnectionFactory({
    PeerConnectionFactoryOptions options = const PeerConnectionFactoryOptions(),
  }) async => this;

  @override
  Future<RTCPeerConnection> createPeerConnection(
    Map<String, dynamic> configuration, {
    Map<String, dynamic> constraints = const {},
  }) async {
    final connection = FakePeerConnection(configuration, this);
    connections.add(connection);
    if (connectionGate case (final held, final gate) when connections.length == held) {
      await gate.future;
    }
    return connection;
  }

  @override
  Future<MediaStream> getUserMedia(Map<String, dynamic> mediaConstraints) async {
    isMicrophoneAsked = true;
    await microphoneGate?.future;
    if (microphoneError case final error?) {
      microphoneError = null;
      // The plugin throws a plain string.
      // ignore: only_throw_errors
      throw error;
    }
    final microphone = FakeMicrophone('mic-${microphones.length}');
    microphones.add(microphone);
    return microphone;
  }

  @override
  Future<List<MediaDeviceInfo>> enumerateDevices() async => [
    for (final output in outputs)
      MediaDeviceInfo(deviceId: output, label: output, kind: 'audiooutput', groupId: output),
  ];

  @override
  RTCAudioRenderer createAudioRenderer(String id, {AudioRendererTraceHandler? onTrace}) =>
      _FakeRenderer(this, id);

  @override
  Future<void> dispose() async {
    isFactoryDisposed = true;
    leftConnections = connections.any((it) => !it.isDisposed);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class FakePeerConnection implements RTCPeerConnection {
  FakePeerConnection(this.configuration, this._engine);

  final Map<String, dynamic> configuration;
  final FakeWebRtcEngine _engine;
  final candidates = <String?>[];
  final _transceiver = _FakeTransceiver();
  MediaStreamTrack? get sent => _transceiver.sender.track;
  RTCSessionDescription? remote;
  bool isDisposed = false;
  int iceRestarts = 0;

  @override
  RTCSignalingState? signalingState;

  @override
  void Function(RTCIceConnectionState state)? onIceConnectionState;
  @override
  void Function(RTCPeerConnectionState state)? onConnectionState;
  @override
  void Function(RTCIceGatheringState state)? onIceGatheringState;
  @override
  void Function(RTCIceCandidate candidate)? onIceCandidate;
  @override
  void Function(RTCTrackEvent event)? onTrack;

  @override
  Future<RTCRtpTransceiver> addTransceiver({
    MediaStreamTrack? track,
    RTCRtpMediaType? kind,
    RTCRtpTransceiverInit? init,
  }) async {
    _transceiver.sender.track = track;
    return _transceiver;
  }

  @override
  Future<List<RTCRtpTransceiver>> getTransceivers() async => const [];

  @override
  Future<RTCSessionDescription> createOffer([Map<String, dynamic>? constraints]) async =>
      RTCSessionDescription(
        'm=audio 9\r\na=mid:0\r\n${sent == null ? '' : 'a=msid:- ${sent!.id}\r\n'}',
        'offer',
      );

  @override
  Future<RTCSessionDescription> createAnswer([Map<String, dynamic>? constraints]) async =>
      RTCSessionDescription('answer to ${remote?.sdp}', 'answer');

  @override
  Future<void> setLocalDescription(RTCSessionDescription description) async {}

  @override
  Future<void> setRemoteDescription(RTCSessionDescription description) async =>
      remote = description;

  @override
  Future<void> addCandidate(RTCIceCandidate candidate) async => candidates.add(candidate.candidate);

  @override
  Future<void> restartIce() async => iceRestarts++;

  @override
  Future<void> dispose() async {
    isDisposed = true;
    // One that the media server answered is the call's own.
    if (remote != null) await _engine.leaving;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A microphone, as the stream and the one track of it.
final class FakeMicrophone implements MediaStream, MediaStreamTrack {
  FakeMicrophone(this.id);

  @override
  final String id;

  @override
  bool enabled = true;

  bool isStopped = false;

  @override
  String get kind => 'audio';

  @override
  Future<FakeMicrophone> clone() async => this;

  @override
  List<MediaStreamTrack> getTracks() => [this];

  @override
  List<MediaStreamTrack> getAudioTracks() => [this];

  @override
  Future<void> stop() async => isStopped = true;

  @override
  Future<void> dispose() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _FakeAudio implements WebRtcAudio {
  _FakeAudio(this._engine);

  final FakeWebRtcEngine _engine;

  @override
  bool get hasAudioSession => _engine.hasAudioSession;

  @override
  Future<void> setStereoPlayoutPreferred(bool preferred) async {}

  @override
  Future<void> setAppleAudioConfiguration(AppleAudioConfiguration configuration) async =>
      _engine.output = null;

  @override
  bool isExternalDevice(String? groupId) => !const ['speaker', 'earpiece'].contains(groupId);

  @override
  Future<void> selectAudioOutput(String deviceId) async => _engine.output = deviceId;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _FakeTransceiver implements RTCRtpTransceiver {
  @override
  final _FakeSender sender = _FakeSender();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _FakeSender implements RTCRtpSender {
  @override
  MediaStreamTrack? track;

  @override
  Future<void> replaceTrack(MediaStreamTrack? track) async => this.track = track;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Plays through the page's audio element of its id, as in a browser: another renderer of the same
/// id takes that element over, and disposing either removes it.
final class _FakeRenderer implements RTCAudioRenderer {
  _FakeRenderer(this._engine, this.id);

  final FakeWebRtcEngine _engine;

  @override
  final String id;

  @override
  MediaStreamTrack? track;

  @override
  void attach(MediaStreamTrack track) => _engine.playing[id] = this.track = track;

  @override
  bool isAttachedTo(MediaStreamTrack track) => identical(this.track, track);

  @override
  Future<void> dispose() async => _engine.playing.remove(id);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
