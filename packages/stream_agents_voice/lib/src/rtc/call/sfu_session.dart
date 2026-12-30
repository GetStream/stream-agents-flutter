import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:meta/meta.dart';
import 'package:stream_agents_core/internal.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_voice_internal/engine.dart';
import 'package:stream_webrtc_interface/stream_webrtc_interface.dart';

import 'call_media.dart';
import 'proto/event/events.pb.dart' as sfu_events;
import 'proto/models/models.pb.dart' as sfu_models;
import 'proto/signal_rpc/signal.pb.dart' as sfu;
import 'sdp.dart';
import 'sfu_signal_client.dart';
import 'sfu_socket.dart';

/// How a call comes back, from what is lost least to most.
enum Reconnect {
  /// The same session on a new socket, with its peer connections.
  fast,

  /// A session on another SFU.
  migrate,

  /// A new session.
  rejoin,
}

/// Why a session cannot go on, and what to do about it.
sealed class SessionEnd {
  const SessionEnd();
}

/// The connection is lost. The call goes on, once joined again.
final class SessionLost extends SessionEnd {
  /// Creates a loss saying [reason], which [strategy] recovers from. [refusesJoins] when no other
  /// try on this SFU would work, and [neverConnected] when no media ever got through.
  const SessionLost(
    this.reason, {
    this.strategy = Reconnect.rejoin,
    this.refusesJoins = false,
    this.neverConnected = false,
  });

  /// Why, for the SFU's records.
  final String reason;

  /// What to come back with.
  final Reconnect strategy;

  /// Whether the SFU is full or shutting down.
  final bool refusesJoins;

  /// Whether the network let none of the session's media through.
  final bool neverConnected;

  /// Whether this one takes more than [other] to recover from.
  bool isStrongerThan(SessionLost? other) => other == null || strategy.index > other.strategy.index;
}

/// The call is over for this device: for everybody when [failure] is null, or because the SFU
/// refused it otherwise.
final class SessionOver extends SessionEnd {
  /// Creates an end with [failure].
  const SessionOver(this.failure);

  /// What the SFU said, or null when the call ended normally.
  final CallFailedException? failure;
}

/// A session that ended while it was being opened.
final class SessionEndedException implements Exception {
  /// Creates an exception holding [end].
  const SessionEndedException(this.end);

  /// How it ended.
  final SessionEnd end;
}

/// One connection to an SFU: its socket, its signal service and the two peer connections, the
/// publisher that sends the microphone and the subscriber that receives everybody else. A rejoin
/// replaces all of it.
final class SfuSession {
  /// Creates a session, which connects nothing before [start].
  SfuSession({
    required this.credentials,
    required this.media,
    required this.sessionId,
    required http.Client client,
    required this._onEvent,
    required this._onEnd,
    required this._onMicrophoneThrough,
  }) : _signal = SfuSignalClient(
         baseUrl: credentials.sfuUrl,
         sfuToken: credentials.sfuToken,
         client: client,
       );

  /// Where the SFU is.
  final CallCredentials credentials;

  /// The microphone and WebRTC, shared with the sessions before and after this one.
  final CallMedia media;

  /// This device on the call, for as long as this session lasts.
  final String sessionId;

  final SfuSignalClient _signal;
  final void Function(sfu_events.SfuEvent event) _onEvent;
  final void Function(SessionEnd end) _onEnd;

  /// Told each time the publisher connects.
  final void Function() _onMicrophoneThrough;

  SfuSocket? _socket;
  _Peer? _publisher;
  _Peer? _subscriber;
  RTCRtpSender? _sender;
  String? _trackId;
  String? _mid;
  sfu_models.PublishOption? _publishOption;

  /// Whether the SFU was last told the microphone is muted, or null before it was told.
  bool? _announcedMuted;

  final _playing = <MediaStreamTrack>[];
  Timer? _publisherCheck;
  Future<void>? _makingPeers;
  Future<void> _negotiating = Future.value();
  SessionEnd? _end;

  /// Whether a [start] or a [resume] is not [opened] yet, and what was lost meanwhile.
  var _isOpening = false;
  SessionLost? _lostWhileOpening;
  final _migrated = Completer<bool>();
  Future<void> _mediaWork = Future.value();
  Future<void> _sendingMuteState = Future.value();
  var _closed = false;

  static const _joinResponseTimeout = Duration(seconds: 5);
  static const _resumeResponseTimeout = Duration(seconds: 15);

  /// How long the microphone has to get through before it is looked after.
  @visibleForTesting
  static Duration publisherConnectTimeout = const Duration(seconds: 15);

  /// How long a [migrated] waits.
  @visibleForTesting
  static Duration migrationCompleteTimeout = const Duration(seconds: 7);

  /// How long the SFU keeps this session for a [resume].
  Duration resumeDeadline = Duration.zero;

  /// Whether the microphone is published, muted or not.
  bool get isPublishing => _sender != null;

  /// Whether media got through at least once.
  bool get hasConnected => [?_publisher, ?_subscriber].any((peer) => peer.hasConnected);

  /// Whether a [resume] could keep the peer connections.
  bool get isHealthy => !_closed && [?_publisher, ?_subscriber].every((peer) => !peer.hasFailed);

  /// Joins the call `cid` on the SFU, and answers who is on it.
  ///
  /// [attempt] counts this call's joins from 1, and [unifiedSessionId] is the same for all of
  /// them. [reconnect] describes the session this one replaces. Throws a [SessionEndedException]
  /// when the SFU refused, the call ended or the connection was lost before the SFU answered. One
  /// lost after that ends the session once it is [opened].
  Future<sfu_events.JoinResponse> start({
    required String cid,
    required int attempt,
    required String unifiedSessionId,
    sfu_events.ReconnectDetails? reconnect,
  }) async {
    final (joined, events) = await _join(
      cid: cid,
      attempt: attempt,
      unifiedSessionId: unifiedSessionId,
      reconnect: reconnect,
      timeout: _joinResponseTimeout,
    );
    for (final option in joined.publishOptions) {
      if (option.trackType == sfu_models.TrackType.TRACK_TYPE_AUDIO) {
        _publishOption = option;
      }
    }
    _isOpening = true;
    // Before anything else is read: the SFU's first offer can be next.
    await (_makingPeers = _makePeers());
    checkOpen();
    unawaited(_pump(events));
    return joined;
  }

  Future<void> _makePeers() async {
    _subscriber = await _makePeer(sfu_models.PeerType.PEER_TYPE_SUBSCRIBER);
    _publisher = await _makePeer(sfu_models.PeerType.PEER_TYPE_PUBLISHER_UNSPECIFIED);
  }

  /// Says that the call goes on this session now, which ends it if it was lost meanwhile.
  void opened() {
    _isOpening = false;
    final lost = _lostWhileOpening;
    _lostWhileOpening = null;
    if (lost != null) {
      _finish(lost);
    }
  }

  /// Comes back to the SFU on a new socket as the same session, so its media goes on meanwhile.
  ///
  /// Throws a [SessionEndedException] when the SFU did not keep the session, which then only a new
  /// one recovers from.
  Future<sfu_events.JoinResponse> resume({
    required String cid,
    required int attempt,
    required String unifiedSessionId,
    required sfu_events.ReconnectDetails reconnect,
    required void Function(sfu_events.JoinResponse joined) onJoined,
  }) async {
    _end = null;
    _lostWhileOpening = null;
    unawaited(_socket?.close(SfuCloseCode.disposeOldSocket));
    _socket = null;
    final (joined, events) = await _join(
      cid: cid,
      attempt: attempt,
      unifiedSessionId: unifiedSessionId,
      reconnect: reconnect,
      timeout: _resumeResponseTimeout,
    );
    if (!joined.reconnected) {
      throw const SessionEndedException(SessionLost('the SFU did not keep the session'));
    }
    _isOpening = true;
    // Before the events that change it.
    onJoined(joined);
    unawaited(_pump(events));
    if (_publisher case final publisher? when isPublishing) {
      await publisher.connection.restartIce();
      await _negotiate(publisher);
      _checkPublisherLater(publisher);
    }
    checkOpen();
    return joined;
  }

  /// What this session sends, for the SFU to keep it over a reconnect.
  List<sfu_models.TrackInfo> get announcedTracks => [
    if (_mid case final mid?) _trackInfo(mid: mid, muted: _announcedMuted ?? false),
  ];

  Future<(sfu_events.JoinResponse, StreamIterator<sfu_events.SfuEvent>)> _join({
    required String cid,
    required int attempt,
    required String unifiedSessionId,
    required sfu_events.ReconnectDetails? reconnect,
    required Duration timeout,
  }) async {
    final subscriberSdp = await media.genericSdp(TransceiverDirection.RecvOnly);
    final publisherSdp = await media.genericSdp(TransceiverDirection.SendOnly);
    checkOpen();

    final endpoint = Uri.parse(credentials.sfuWsEndpoint);
    final socket = await SfuSocket.connect(
      endpoint.replace(
        queryParameters: {
          ...endpoint.queryParameters,
          'X-Stream-Client': streamClient,
          'attempt': '$attempt',
          'cid': cid,
          'user_id': credentials.userId,
          'api_key': credentials.apiKey,
          'user_session_id': sessionId,
        },
      ),
    );
    if (_closed) {
      await socket.close(SfuCloseCode.normalClosure);
      checkOpen();
    }
    _socket = socket;
    socket.send(
      sfu_events.SfuRequest(
        joinRequest: sfu_events.JoinRequest(
          token: credentials.sfuToken,
          sessionId: sessionId,
          unifiedSessionId: unifiedSessionId,
          subscriberSdp: subscriberSdp,
          publisherSdp: publisherSdp,
          clientDetails: _clientDetails(),
          reconnectDetails: reconnect,
        ),
      ),
    );

    final events = StreamIterator(socket.events);
    final joined = await _joined(events).timeout(
      timeout,
      onTimeout: () =>
          throw const SessionEndedException(SessionLost('the SFU did not answer the join in time')),
    );
    checkOpen();
    resumeDeadline = Duration(seconds: joined.fastReconnectDeadlineSeconds);
    return (joined, events);
  }

  Future<sfu_events.JoinResponse> _joined(StreamIterator<sfu_events.SfuEvent> events) async {
    try {
      while (await events.moveNext()) {
        final event = events.current;
        if (event.hasJoinResponse()) {
          return event.joinResponse;
        }
        if (_endOf(event) case final end?) {
          throw SessionEndedException(end);
        }
        if (event.hasError()) {
          throw SessionEndedException(_endOfError(event.error));
        }
      }
    } on SfuSocketLost catch (lost) {
      throw SessionEndedException(SessionLost(lost.reason));
    }
    throw const SessionEndedException(SessionLost('the session was closed'));
  }

  /// Handles what the SFU says. Offers and network paths wait for each other, and nothing else
  /// waits for them.
  Future<void> _pump(StreamIterator<sfu_events.SfuEvent> events) async {
    try {
      while (await events.moveNext()) {
        if (_closed) {
          return;
        }
        final event = events.current;
        if (_endOf(event) case final end?) {
          _finish(end);
          continue;
        }
        switch (event.whichEventPayload()) {
          case sfu_events.SfuEvent_EventPayload.subscriberOffer:
            _afterMediaWork(() => _answer(event.subscriberOffer));
          case sfu_events.SfuEvent_EventPayload.iceTrickle:
            _afterMediaWork(() => _addCandidate(event.iceTrickle));
          case sfu_events.SfuEvent_EventPayload.iceRestart:
            _afterMediaWork(
              () => _restartIce(
                event.iceRestart.peerType == sfu_models.PeerType.PEER_TYPE_SUBSCRIBER
                    ? _subscriber
                    : _publisher,
              ),
            );
          case sfu_events.SfuEvent_EventPayload.participantMigrationComplete:
            if (!_migrated.isCompleted) {
              _migrated.complete(true);
            }
          default:
            _onEvent(event);
        }
      }
    } on SfuSocketLost catch (lost) {
      _finish(
        lost.isFinal
            ? SessionOver(CallFailedException(lost.reason))
            : SessionLost(lost.reason, strategy: Reconnect.fast),
      );
    }
  }

  void _afterMediaWork(Future<void> Function() work) => _mediaWork = _mediaWork
      .then((_) => _closed ? null : work())
      // One the SFU wrote unreadably is skipped rather than ending the call.
      .onError<Object>((_, _) {});

  /// Whether the SFU said, within its time, that another one has taken this device over.
  Future<bool> migrated() =>
      _migrated.future.timeout(migrationCompleteTimeout, onTimeout: () => false);

  /// How [event] ends the session, or null when it does not.
  static SessionEnd? _endOf(sfu_events.SfuEvent event) {
    if (event.hasCallEnded()) {
      return const SessionOver(null);
    }
    if (event.hasGoAway()) {
      return const SessionLost('the SFU is going away', strategy: Reconnect.migrate);
    }
    // One about joining is for a join to act on.
    if (event.hasError() && !_joinErrors.contains(event.error.error.code)) {
      return switch (event.error.reconnectStrategy) {
        sfu_models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_UNSPECIFIED => null,
        _ => _endOfError(event.error),
      };
    }
    return null;
  }

  static const _joinErrors = [
    sfu_models.ErrorCode.ERROR_CODE_SFU_FULL,
    sfu_models.ErrorCode.ERROR_CODE_SFU_SHUTTING_DOWN,
    sfu_models.ErrorCode.ERROR_CODE_CALL_PARTICIPANT_LIMIT_REACHED,
  ];

  static SessionEnd _endOfError(sfu_events.Error error) {
    final message = error.error.message;
    final strategy = switch (error.reconnectStrategy) {
      sfu_models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_DISCONNECT => null,
      sfu_models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_FAST => Reconnect.fast,
      sfu_models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_MIGRATE =>
        Reconnect.migrate,
      _ => Reconnect.rejoin,
    };
    return strategy == null
        ? SessionOver(CallFailedException(message))
        : SessionLost(
            message,
            strategy: strategy,
            refusesJoins: _joinErrors.contains(error.error.code),
          );
  }

  // Publishing.

  /// Sends [track], in place of the one sent before. Throws a [JoinRefused] when this user may not
  /// send audio.
  Future<void> publish(MediaStreamTrack track) async {
    final publisher = _publisher;
    if (publisher == null || _trackId == track.id) {
      return;
    }
    if (_sender case final sender?) {
      await sender.replaceTrack(track);
      _trackId = track.id;
      return;
    }
    if (_publishOption == null) {
      throw const JoinRefused(
        CallFailedException('this user is not allowed to send audio on the call'),
      );
    }
    final transceiver = await publisher.connection.addTransceiver(
      track: track,
      kind: RTCRtpMediaType.RTCRtpMediaTypeAudio,
      init: RTCRtpTransceiverInit(
        direction: TransceiverDirection.SendOnly,
        sendEncodings: [RTCRtpEncoding(maxBitrate: _bitrate)],
      ),
    );
    _trackId = track.id;
    _sender = transceiver.sender;
    _checkPublisherLater(publisher);
    await _negotiate(publisher);
  }

  void _checkPublisherLater(_Peer publisher) {
    _publisherCheck?.cancel();
    _publisherCheck = Timer(publisherConnectTimeout, () => unawaited(_checkPublisher(publisher)));
  }

  Future<void> _checkPublisher(_Peer publisher) async {
    if (_closed) {
      return;
    }
    if (publisher.iceState == null ||
        publisher.iceState == RTCIceConnectionState.RTCIceConnectionStateNew) {
      _finish(const SessionLost('the microphone never got through'));
    } else if (publisher.connection.signalingState ==
        RTCSignalingState.RTCSignalingStateHaveLocalOffer) {
      try {
        await _negotiate(publisher);
      } on Object catch (error) {
        _finish(SessionLost('the microphone is stuck: $error', strategy: Reconnect.fast));
      }
    }
  }

  /// The bitrate to send speech at: what the SFU asks for, when it does.
  int get _bitrate {
    for (final profile
        in _publishOption?.audioBitrateProfiles ?? const <sfu_models.AudioBitrate>[]) {
      if (profile.profile ==
              sfu_models.AudioBitrateProfile.AUDIO_BITRATE_PROFILE_VOICE_STANDARD_UNSPECIFIED &&
          profile.bitrate > 0) {
        return profile.bitrate;
      }
    }
    return 64000;
  }

  /// Offers what the publisher sends, and sets the SFU's answer. One offer at a time, since an
  /// answer fits no other offer than its own.
  Future<void> _negotiate(_Peer publisher) {
    final negotiation = _negotiating.then((_) => _offer(publisher));
    _negotiating = negotiation.onError<Object>((_, _) {});
    return negotiation;
  }

  Future<void> _offer(_Peer publisher) async {
    checkOpen();
    final trackId = _trackId;
    if (trackId == null) {
      return;
    }
    final offer = await publisher.connection.createOffer();
    await publisher.connection.setLocalDescription(offer);
    final sdp = offer.sdp ?? '';
    final mid = _mid ??= await _midOf(publisher.connection, trackId) ?? midOfTrack(sdp, trackId);
    if (mid == null) {
      throw const CallFailedException('WebRTC did not offer the microphone');
    }
    final answer = await _signal.setPublisher(
      sfu.SetPublisherRequest(
        sdp: sdp,
        sessionId: sessionId,
        tracks: [_trackInfo(mid: mid, muted: _announcedMuted ?? false)],
      ),
    );
    checkOpen();
    await publisher.setRemoteDescription(RTCSessionDescription(answer.sdp, 'answer'));
  }

  sfu_models.TrackInfo _trackInfo({required String mid, required bool muted}) =>
      sfu_models.TrackInfo(
        trackId: _trackId,
        trackType: sfu_models.TrackType.TRACK_TYPE_AUDIO,
        mid: mid,
        muted: muted,
        dtx: credentials.dtx,
        red: credentials.red,
        stereo: credentials.stereo,
        codec: _publishOption?.codec,
        publishOptionId: _publishOption?.id,
      );

  static Future<String?> _midOf(RTCPeerConnection connection, String trackId) async {
    try {
      for (final transceiver in await connection.getTransceivers()) {
        if (transceiver.sender.track?.id == trackId && transceiver.mid.isNotEmpty) {
          return transceiver.mid;
        }
      }
    } on Object {
      // Not readable on every platform before it is negotiated: the offer names it too.
    }
    return null;
  }

  /// Tells the SFU, which tells everybody else, whether the microphone is muted, once it is
  /// published. It matters both ways: an SFU that takes it for muted forwards it to nobody.
  ///
  /// One request at a time, always with what [isMuted] says by then. With [again], also when the SFU
  /// was told the same before.
  Future<void> sendMuteState(bool Function() isMuted, {bool again = false}) {
    final sending = _sendingMuteState.then((_) async {
      final muted = isMuted();
      if (_closed || !isPublishing || (!again && _announcedMuted == muted)) {
        return;
      }
      await _signal.updateMuteStates(
        sfu.UpdateMuteStatesRequest(
          sessionId: sessionId,
          muteStates: [
            sfu.TrackMuteState(trackType: sfu_models.TrackType.TRACK_TYPE_AUDIO, muted: muted),
          ],
        ),
      );
      _announcedMuted = muted;
    });
    // The next one is sent also after one that failed, which the caller hears of.
    _sendingMuteState = sending.onError<Object>((_, _) {});
    return sending;
  }

  // Subscribing.

  Future<void> _answer(sfu_events.SubscriberOffer offer) async {
    final subscriber = _subscriber;
    if (subscriber == null) {
      return;
    }
    try {
      await subscriber.setRemoteDescription(RTCSessionDescription(offer.sdp, 'offer'));
      final created = await subscriber.connection.createAnswer();
      final answer = RTCSessionDescription(
        mirrorSpropStereo(created.sdp ?? '', offer: offer.sdp),
        'answer',
      );
      await subscriber.connection.setLocalDescription(answer);
      if (_closed) {
        return;
      }
      await _signal.sendAnswer(
        sfu.SendAnswerRequest(
          peerType: sfu_models.PeerType.PEER_TYPE_SUBSCRIBER,
          sdp: answer.sdp,
          sessionId: sessionId,
          negotiationId: offer.negotiationId,
        ),
      );
    } on Object catch (error) {
      // Left unanswered, the agent would be silent with the call still up.
      _finish(SessionLost("the SFU's offer could not be answered: $error"));
    }
  }

  void _play(RTCTrackEvent event) {
    if (event.track.kind == 'audio' && !_closed) {
      media.play(event.track);
      _playing.add(event.track);
    }
  }

  // Peer connections.

  Future<_Peer> _makePeer(sfu_models.PeerType type) async {
    final peer = _Peer(
      type,
      await media.createPeerConnection({
        'sdpSemantics': 'unified-plan',
        'bundlePolicy': 'max-bundle',
        'iceServers': credentials.iceServers,
      }),
    );
    peer.connection
      ..onIceCandidate = ((candidate) => _trickle(peer, candidate))
      ..onIceConnectionState = ((state) => _onIceState(peer, state))
      ..onConnectionState = (state) {
        peer.connectionState = state;
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          _finish(SessionLost('the ${peer.name} connection failed', neverConnected: !hasConnected));
        }
      }
      ..onIceGatheringState = (state) => _onGatheringState(peer, state);
    if (type == sfu_models.PeerType.PEER_TYPE_SUBSCRIBER) {
      peer.connection.onTrack = _play;
    }
    return peer;
  }

  void _trickle(_Peer peer, RTCIceCandidate candidate) {
    if (_closed) {
      return;
    }
    peer.hasCandidates |= candidate.candidate?.isNotEmpty ?? false;
    _signal
        .iceTrickle(
          sfu_models.ICETrickle(
            peerType: peer.type,
            sessionId: sessionId,
            iceCandidate: jsonEncode(candidate.toMap()),
          ),
        )
        // One path fewer: the others may still connect.
        .ignore();
  }

  Future<void> _addCandidate(sfu_models.ICETrickle trickle) async {
    final peer = trickle.peerType == sfu_models.PeerType.PEER_TYPE_SUBSCRIBER
        ? _subscriber
        : _publisher;
    if (jsonDecode(trickle.iceCandidate) case final Map<String, dynamic> it) {
      await peer?.addCandidate(
        RTCIceCandidate(
          it['candidate'] as String?,
          it['sdpMid'] as String?,
          (it['sdpMLineIndex'] as num?)?.toInt(),
        ),
      );
    }
  }

  /// A network that offers no path at all lets nothing through, however long it is waited for.
  void _onGatheringState(_Peer peer, RTCIceGatheringState state) {
    peer.noCandidates?.cancel();
    if (state == RTCIceGatheringState.RTCIceGatheringStateGathering) {
      peer.hasCandidates = false;
    }
    if (state == RTCIceGatheringState.RTCIceGatheringStateComplete && !peer.hasCandidates) {
      peer.noCandidates = Timer(_noCandidatesGrace, () {
        if (!peer.hasCandidates && !hasConnected) {
          _finish(SessionLost('the ${peer.name} found no network path', neverConnected: true));
        }
      });
    }
  }

  static const _noCandidatesGrace = Duration(seconds: 2);

  void _onIceState(_Peer peer, RTCIceConnectionState state) {
    peer
      ..iceState = state
      ..restart?.cancel();
    switch (state) {
      case RTCIceConnectionState.RTCIceConnectionStateConnected:
        peer.hasConnected = true;
        if (peer.type != sfu_models.PeerType.PEER_TYPE_SUBSCRIBER) {
          _onMicrophoneThrough();
        }
      case RTCIceConnectionState.RTCIceConnectionStateCompleted:
        peer.hasConnected = true;
      case RTCIceConnectionState.RTCIceConnectionStateFailed:
        if (peer.hasConnected) {
          unawaited(_restartIce(peer));
        } else {
          _finish(SessionLost('the ${peer.name} never connected', neverConnected: !hasConnected));
        }
      case RTCIceConnectionState.RTCIceConnectionStateDisconnected:
        // Often back by itself.
        peer.restart = peer.hasConnected
            ? Timer(_iceRestartDelay, () => unawaited(_restartIce(peer)))
            // Restarting does not help a connection that was never made.
            : Timer(
                _iceRestartDelay * 2,
                () => _finish(
                  SessionLost('the ${peer.name} never connected', neverConnected: !hasConnected),
                ),
              );
      default:
        break;
    }
  }

  static const _iceRestartDelay = Duration(milliseconds: 2500);

  Future<void> _restartIce(_Peer? peer) async {
    // One whose session is lost is restarted by what comes after it.
    if (peer == null || _closed || _end != null) {
      return;
    }
    if (peer.type != sfu_models.PeerType.PEER_TYPE_SUBSCRIBER) {
      try {
        await peer.connection.restartIce();
      } on Object catch (error) {
        _finish(SessionLost('the ${peer.name} could not be restarted: $error'));
        return;
      }
    }
    try {
      if (peer.type == sfu_models.PeerType.PEER_TYPE_SUBSCRIBER) {
        await _signal.restartIce(sfu.ICERestartRequest(sessionId: sessionId, peerType: peer.type));
      } else {
        await _negotiate(peer);
      }
    } on SfuRefused catch (refused) {
      if (peer.type != sfu_models.PeerType.PEER_TYPE_SUBSCRIBER) {
        _checkPublisherLater(peer);
      } else {
        final isSignalLost =
            refused.error.code == sfu_models.ErrorCode.ERROR_CODE_PARTICIPANT_SIGNAL_LOST;
        _finish(
          SessionLost(
            'the ${peer.name} could not be reconnected: $refused',
            strategy: isSignalLost ? Reconnect.fast : Reconnect.rejoin,
          ),
        );
      }
    } on Object {
      // With no answer from the SFU, its socket is about to say so.
    }
  }

  // Ending.

  void _finish(SessionEnd end) {
    // A loss leaves the socket open while the call joins again, and the call can end meanwhile.
    final isOverAfterLoss = _end is SessionLost && end is SessionOver;
    if (_closed || (_end != null && !isOverAfterLoss)) {
      return;
    }
    if (_isOpening && end is SessionLost) {
      if (end.isStrongerThan(_lostWhileOpening)) {
        _lostWhileOpening = end;
      }
      return;
    }
    _end = end;
    _onEnd(end);
  }

  /// Throws a [SessionEndedException] once the session ended or was closed.
  void checkOpen() {
    if (_end case final end?) {
      throw SessionEndedException(end);
    }
    if (_closed) {
      throw const SessionEndedException(SessionLost('the session was closed'));
    }
  }

  /// Tells the SFU this device left for [reason], and closes the session.
  Future<void> leave(String reason) {
    if (_closed) {
      return Future.value();
    }
    _socket?.send(
      sfu_events.SfuRequest(
        leaveCallRequest: sfu_events.LeaveCallRequest(sessionId: sessionId, reason: reason),
      ),
    );
    return close(SfuCloseCode.normalClosure);
  }

  /// Closes the session with [code], which says whether the device is coming back.
  Future<void> close(int code) async {
    if (_closed) {
      return;
    }
    _closed = true;
    if (!_migrated.isCompleted) {
      _migrated.complete(false);
    }
    _publisherCheck?.cancel();
    // Not waited for: a close frame waits on a network that may have gone.
    unawaited(_socket?.close(code));
    // One still being made would outlive the factory it is made by.
    await _makingPeers?.onError<Object>((_, _) {});
    await _disposePeers();
  }

  Future<void> _disposePeers() async {
    for (final track in _playing) {
      await media.stop(track);
    }
    _playing.clear();
    for (final peer in [?_publisher, ?_subscriber]) {
      await peer.dispose();
    }
    _publisher = null;
    _subscriber = null;
  }

  /// Who is joining. No SDK type: the SFU picks features by the type and version of a Stream Video
  /// SDK, and this is none. Which SDK it is goes in `X-Stream-Client`.
  sfu_models.ClientDetails _clientDetails() {
    final version = packageVersion.split('.');
    return sfu_models.ClientDetails(
      sdk: sfu_models.Sdk(
        type: sfu_models.SdkType.SDK_TYPE_UNSPECIFIED,
        major: version.elementAtOrNull(0),
        minor: version.elementAtOrNull(1),
        patch: version.elementAtOrNull(2),
      ),
      webrtcVersion: media.webRtcVersion,
    );
  }
}

/// One of a session's two peer connections, with the candidates the SFU sent before its
/// description held until it is set.
final class _Peer {
  _Peer(this.type, this.connection);

  final sfu_models.PeerType type;
  final RTCPeerConnection connection;

  /// Restarts a connection that dropped, unless it comes back first.
  Timer? restart;

  /// Ends a session that found no network path.
  Timer? noCandidates;

  RTCIceConnectionState? iceState;
  RTCPeerConnectionState? connectionState;

  /// Whether media could flow at least once.
  bool hasConnected = false;

  /// Whether the connection is beyond an ICE restart.
  bool get hasFailed =>
      iceState == RTCIceConnectionState.RTCIceConnectionStateFailed ||
      connectionState == RTCPeerConnectionState.RTCPeerConnectionStateFailed;

  /// Whether the device found a network path to offer.
  bool hasCandidates = false;

  final _pending = <RTCIceCandidate>[];
  var _hasRemoteDescription = false;

  String get name => type == sfu_models.PeerType.PEER_TYPE_SUBSCRIBER ? 'subscriber' : 'publisher';

  Future<void> setRemoteDescription(RTCSessionDescription description) async {
    await connection.setRemoteDescription(description);
    _hasRemoteDescription = true;
    final pending = [..._pending];
    _pending.clear();
    for (final candidate in pending) {
      await addCandidate(candidate);
    }
  }

  Future<void> addCandidate(RTCIceCandidate candidate) async {
    if (!_hasRemoteDescription) {
      _pending.add(candidate);
      return;
    }
    try {
      await connection.addCandidate(candidate);
    } on Object {
      // One path fewer: the others may still connect.
    }
  }

  Future<void> dispose() async {
    restart?.cancel();
    noCandidates?.cancel();
    connection
      ..onIceCandidate = null
      ..onIceGatheringState = null
      ..onIceConnectionState = null
      ..onConnectionState = null
      ..onTrack = null;
    try {
      await connection.dispose();
    } on Object {
      // Closed already, which is what was asked for.
    }
  }
}
