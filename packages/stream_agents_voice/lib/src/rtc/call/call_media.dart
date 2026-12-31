import 'dart:async';

import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_webrtc_interface/stream_webrtc_interface.dart';

/// What one call uses of WebRTC on this device: its peer connections, the microphone and where
/// the audio plays. Kept across every rejoin of the call.
final class CallMedia {
  /// Creates the media of a call on [_engine].
  CallMedia(this._engine);

  final WebRtcEngine _engine;
  Future<PeerConnectionFactory?>? _factory;
  Future<MediaStream>? _microphone;

  /// The microphone's audio, once it is on.
  MediaStream? _open;

  /// Why the microphone last failed to open, or null.
  AgentsException? microphoneFailure;
  final _genericSdps = <TransceiverDirection, Future<String>>{};
  var _disposed = false;

  /// Voice processing on, as a phone call has it, and out of the loudspeaker: an agent is talked
  /// to hands-free. A headset takes the audio when one is connected.
  static final _factoryOptions = PeerConnectionFactoryOptions(
    androidAudioConfiguration: AndroidAudioConfiguration(
      manageAudioFocus: true,
      androidAudioMode: AndroidAudioMode.inCommunication,
      androidAudioStreamType: AndroidAudioStreamType.voiceCall,
      androidAudioAttributesUsageType: AndroidAudioAttributesUsageType.voiceCommunication,
      androidAudioAttributesContentType: AndroidAudioAttributesContentType.speech,
      androidAudioFocusMode: AndroidAudioFocusMode.gain,
      forceHandleAudioRouting: true,
    ),
    appleAudioConfiguration: _appleConfiguration(speaker: true),
  );

  static AppleAudioConfiguration _appleConfiguration({required bool speaker}) =>
      AppleAudioConfiguration(
        appleAudioMode: speaker ? AppleAudioMode.videoChat : AppleAudioMode.voiceChat,
        appleAudioCategory: AppleAudioCategory.playAndRecord,
        appleAudioCategoryOptions: {
          if (speaker) AppleAudioCategoryOption.defaultToSpeaker,
          AppleAudioCategoryOption.mixWithOthers,
          AppleAudioCategoryOption.allowBluetooth,
          AppleAudioCategoryOption.allowBluetoothA2DP,
          AppleAudioCategoryOption.allowAirPlay,
        },
      );

  /// The version of the WebRTC library, or null in a browser.
  String? get webRtcVersion => _engine.webRtcVersion;

  Future<PeerConnectionFactory?> _ensureFactory() =>
      // A browser has no factories, and one audio device for the page.
      _factory ??= _engine.capabilities.supportsPerCallFactory
      ? _engine.createPeerConnectionFactory(options: _factoryOptions)
      : Future.value();

  /// Builds a peer connection.
  Future<RTCPeerConnection> createPeerConnection([
    Map<String, dynamic> configuration = const {},
  ]) async {
    final factory = await _ensureFactory();
    _checkDisposed();
    return factory == null
        ? _engine.createPeerConnection(configuration)
        : factory.createPeerConnection(configuration);
  }

  /// The microphone, turned on the first time, when the person is asked to allow it.
  ///
  /// Throws a [TransportException] when it could not be, and is asked again next time.
  Future<MediaStreamTrack> microphone() async {
    final opening = _microphone ??= _openMicrophone();
    try {
      final stream = await opening;
      return stream.getAudioTracks().first;
    } on Object catch (error) {
      if (identical(_microphone, opening)) {
        _microphone = null;
      }
      // The plugin throws a plain string for a microphone it could not open.
      throw microphoneFailure = error is AgentsException
          ? error
          : TransportException(error, description: 'the microphone could not be opened: $error');
    }
  }

  Future<MediaStream> _openMicrophone() async {
    const constraints = {
      'audio': {
        'optional': [
          {'echoCancellation': true},
          {'googDAEchoCancellation': true},
          {'googEchoCancellation': true},
          {'googEchoCancellation2': true},
          {'noiseSuppression': true},
          {'googNoiseSuppression': true},
          {'googNoiseSuppression2': true},
          {'googAutoGainControl': true},
          {'googHighpassFilter': false},
          {'googTypingNoiseDetection': true},
          {'DtlsSrtpKeyAgreement': true},
          {'channelCount': 1},
        ],
      },
      'video': false,
    };
    final factory = await _ensureFactory();
    _checkDisposed();
    final stream = factory == null
        ? await _engine.mediaDevices.getUserMedia({'audio': true, 'video': false})
        : await factory.getUserMedia(constraints);
    if (_disposed) {
      // The call was left while the person was being asked.
      await _release(stream);
      _checkDisposed();
    }
    return _open = stream;
  }

  /// Stops the microphone from being heard, at once.
  void silenceMicrophone() {
    if (_open case final stream?) {
      _silence(stream);
    }
  }

  static void _silence(MediaStream stream) {
    for (final track in stream.getAudioTracks()) {
      track.enabled = false;
    }
  }

  /// Lets go of the microphone, which is silent from then on. [microphone] opens it again.
  ///
  /// While a session sends it, Android goes on recording, and shows that it does: what is sent
  /// is silence.
  Future<void> releaseMicrophone() async {
    final stream = _open;
    if (stream == null) {
      return;
    }
    _open = null;
    _microphone = null;
    _silence(stream);
    await _release(stream).onError<Object>((_, _) {});
  }

  /// An offer for one audio track in [direction], from a connection made only for it, which tells
  /// the SFU what this device can send or receive before its own connections offer anything.
  Future<String> genericSdp(TransceiverDirection direction) =>
      _genericSdps[direction] ??= _createGenericSdp(direction).onError((error, stack) {
        unawaited(_genericSdps.remove(direction));
        return Future.error(error ?? StateError('no offer'), stack);
      });

  Future<String> _createGenericSdp(TransceiverDirection direction) async {
    final connection = await createPeerConnection();
    try {
      await connection.addTransceiver(
        kind: RTCRtpMediaType.RTCRtpMediaTypeAudio,
        init: RTCRtpTransceiverInit(direction: direction),
      );
      final sdp = (await connection.createOffer()).sdp;
      if (sdp == null || sdp.isEmpty) {
        throw StateError('WebRTC made no offer');
      }
      return sdp;
    } finally {
      await connection.dispose();
    }
  }

  /// The output the call plays out of, where the call has to say so, and whether a person chose it.
  String? _output;
  var _isChosen = false;
  var _speaker = true;

  /// The outputs there were when one was last picked, which tell a headset that connected since.
  List<MediaDeviceInfo>? _listed;
  Future<void> _following = Future.value();
  void Function(dynamic)? _deviceChangeBefore;
  void Function(dynamic)? _onDeviceChange;
  var _isFollowing = false;

  /// Sets the audio session up, on iOS, before the microphone opens in it.
  Future<void> prepareSession() async {
    if (!_engine.audio.hasAudioSession) {
      return;
    }
    // Stereo playout is app-wide and turns voice processing off: a call must not inherit it.
    await _engine.audio.setStereoPlayoutPreferred(false);
    await _engine.audio.setAppleAudioConfiguration(_appleConfiguration(speaker: _speaker));
  }

  /// Plays out of the output the call was on, or of the loudspeaker unless a headset is connected,
  /// and goes on following headsets.
  Future<void> applyOutput() async {
    // A browser is not told by an app.
    if (!_engine.capabilities.supportsPerCallFactory) {
      return;
    }
    // iOS follows headsets itself, and only loses what a person chose when it is set up again.
    if (_engine.audio.hasAudioSession) {
      if (_output case final output? when _isChosen) {
        await _engine.audio.selectAudioOutput(output);
      }
      return;
    }
    if (_output case final output? when (await _outputs()).any((it) => it.deviceId == output)) {
      await _engine.audio.selectAudioOutput(output);
    }
    if (!_isFollowing && !_disposed) {
      _isFollowing = true;
      _deviceChangeBefore = _engine.mediaDevices.ondevicechange;
      _engine.mediaDevices.ondevicechange = _onDeviceChange = (event) {
        _deviceChangeBefore?.call(event);
        unawaited(_followOutputs());
      };
    }
    await _followOutputs();
  }

  /// A headset that connects takes over, also from an output a person chose, which otherwise stays
  /// while it is there. Without either it is the default. WebRTC does none of it on Android once
  /// an output was set.
  Future<void> _followOutputs() => _following = _following.then((_) async {
    try {
      final outputs = await _outputs();
      if (_disposed) {
        return;
      }
      final before = _listed;
      _listed = outputs;
      final connected = before == null
          ? null
          : outputs
                .where((it) => _isExternal(it) && !before.any((b) => b.deviceId == it.deviceId))
                .firstOrNull;
      final isListed = outputs.any((it) => it.deviceId == _output);
      if (connected == null && isListed && _isChosen) {
        return;
      }
      final output =
          connected?.deviceId ??
          outputs.where(_isExternal).firstOrNull?.deviceId ??
          _outputFor(outputs, speaker: true);
      if (output == null || isListed && output == _output) {
        return;
      }
      await _engine.audio.selectAudioOutput(output);
      _output = output;
      _isChosen = false;
    } on Object {
      // It plays wherever the device plays it: a call is not lost over that.
    }
  });

  bool _isExternal(MediaDeviceInfo device) => _engine.audio.isExternalDevice(device.groupId);

  /// Plays out of the loudspeaker when [speaker], or the earpiece when not. Throws a
  /// [CallFailedException] on a device that has none.
  Future<void> setSpeakerEnabled({required bool speaker}) async {
    final output = _outputFor(await _outputs(), speaker: speaker);
    _checkDisposed();
    if (output == null) {
      throw CallFailedException(
        'no ${speaker ? 'speaker' : 'earpiece'} audio output device available',
      );
    }
    _speaker = speaker;
    if (_engine.audio.hasAudioSession) {
      await _engine.audio.setAppleAudioConfiguration(_appleConfiguration(speaker: speaker));
    }
    await _engine.audio.selectAudioOutput(output);
    _output = output;
    _isChosen = true;
  }

  Future<List<MediaDeviceInfo>> _outputs() async => [
    for (final device in await _engine.mediaDevices.enumerateDevices())
      if (device.kind == 'audiooutput') device,
  ];

  String? _outputFor(List<MediaDeviceInfo> devices, {required bool speaker}) {
    final wanted = speaker ? 'speaker' : 'earpiece';
    for (final device in devices) {
      if (device.deviceId.toLowerCase() == wanted) {
        return device.deviceId;
      }
    }
    if (speaker) {
      return null;
    }
    // iOS has one, but does not list it.
    if (_engine.capabilities.omitsEarpieceFromEnumeration) {
      return wanted;
    }
    for (final device in devices) {
      if (device.deviceId.toLowerCase() != 'speaker') {
        return device.deviceId;
      }
    }
    return null;
  }

  /// What plays each remote track, by the track's id. The session in place of another can send
  /// tracks of the same ids, so the two share them.
  final _renderers = <String, RTCAudioRenderer>{};

  static String _rendererIdOf(MediaStreamTrack track) => track.id ?? 'agent';

  /// Plays [track]. A phone plays remote audio by itself, so this matters in a browser only.
  void play(MediaStreamTrack track) {
    final id = _rendererIdOf(track);
    (_renderers[id] ??= _engine.createAudioRenderer(id)).attach(track);
  }

  /// Stops playing [track]. Does nothing once its renderer plays another: that is the new session's,
  /// whose tracks arrive before the session it replaces is closed.
  Future<void> stop(MediaStreamTrack track) async {
    final id = _rendererIdOf(track);
    final renderer = _renderers[id];
    if (renderer == null || renderer.track != null && !renderer.isAttachedTo(track)) {
      return;
    }
    _renderers.remove(id);
    await renderer.dispose();
  }

  /// Turns the microphone off and lets go of WebRTC. Every peer connection has to be disposed
  /// first.
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    // Unless something else in the app listens since: there is one listener for all.
    if (_isFollowing && identical(_engine.mediaDevices.ondevicechange, _onDeviceChange)) {
      _engine.mediaDevices.ondevicechange = _deviceChangeBefore;
    }
    if (_open case final stream?) {
      await _release(stream);
    } else if (_microphone case final opening?) {
      // Still being asked for: leaving does not wait for the person to answer.
      unawaited(opening.then<void>((_) {}, onError: (_) {}).whenComplete(_disposeFactory));
      return;
    }
    await _disposeFactory();
  }

  Future<void> _disposeFactory() async {
    for (final offer in [..._genericSdps.values]) {
      await offer.then<void>((_) {}, onError: (_) {});
    }
    try {
      await (await _factory)?.dispose();
    } on Object {
      // It was never built.
    }
  }

  static Future<void> _release(MediaStream stream) async {
    for (final track in stream.getTracks()) {
      await track.stop();
    }
    await stream.dispose();
  }

  void _checkDisposed() {
    if (_disposed) {
      throw const CallFailedException('the call was left');
    }
  }
}
