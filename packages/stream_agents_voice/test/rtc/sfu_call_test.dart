// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/internal.dart';
import 'package:stream_agents_voice/src/rtc/call/call_service.dart';
import 'package:stream_agents_voice/src/rtc/call/proto/event/events.pb.dart';
import 'package:stream_agents_voice/src/rtc/call/proto/models/models.pb.dart' as models;
import 'package:stream_agents_voice/src/rtc/call/sdp.dart';
import 'package:stream_agents_voice/src/rtc/call/sfu_call.dart';
import 'package:stream_agents_voice/src/rtc/call/sfu_session.dart';
import 'package:stream_agents_voice/src/rtc/call/voice_calls.dart' show BackendCallHost;
import 'package:stream_agents_voice/stream_agents_voice.dart';

import 'package:stream_webrtc_interface/stream_webrtc_interface.dart'
    show
        MediaStreamTrack,
        RTCIceConnectionState,
        RTCPeerConnectionState,
        RTCSignalingState,
        RTCTrackEvent;

import '../support/fake_call_server.dart';
import '../support/fake_router.dart' show waitUntil;
import '../support/fake_webrtc.dart';

/// What the device says of its network, said by the test.
final class _Device implements DeviceSignals {
  void Function(DeviceSignal signal)? say;

  @override
  void listen(void Function(DeviceSignal signal) signal, {required bool Function() onCall}) =>
      say = signal;

  @override
  void cancel() => say = null;
}

final _agentSpeaks = SfuEvent(
  audioLevelChanged: AudioLevelChanged(
    audioLevels: [AudioLevel(sessionId: 'agent-session', level: 0.5, isSpeaking: true)],
  ),
);

void main() {
  // The widget binding answers every HTTP request 400; these talk to a server on loopback.
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  late FakeCallServer server;
  late FakeWebRtcEngine webRtc;
  late StreamAgents agents;
  late SfuCall call;
  late _Device device;
  late List<AgentsException?> ends;

  setUp(() async {
    SfuCall.rejoinStabilityWindow = Duration.zero;
    SfuSession.migrationCompleteTimeout = const Duration(milliseconds: 100);
    server = await FakeCallServer.start();
    webRtc = FakeWebRtcEngine();
    device = _Device();
    deviceSignals = () => device;
    var tokens = 0;
    agents = StreamAgents(apiKey: 'key')
      ..setUser(const StreamUser(id: 'ada'), token: () async => 'token-${++tokens}');
    agents.backend
      ..videoUrl = server.url
      ..videoHintUrl = server.url.replace(path: '/hint');
    ends = [];
    call = SfuCall(
      callType: 'agent',
      callId: 's1',
      host: BackendCallHost(agents.backend),
      engine: webRtc,
    )..onEnded = ends.add;
  });

  tearDown(() async {
    await call.leave();
    agents.close();
    await server.close();
    deviceSignals = NoopDeviceSignals.new;
    SfuCall.rejoinStabilityWindow = const Duration(seconds: 3);
    SfuSession.migrationCompleteTimeout = const Duration(seconds: 7);
  });

  group('joining', () {
    test('publishes the microphone and says who this device is', () async {
      await call.join(muted: false);

      expect(server.joins.single.path, '/video/call/agent/s1/join');
      expect(server.joins.single.token, 'token-1');
      expect(server.joins.single.body, {
        'create': true,
        'location': 'AMS',
        'migrating_from_list': isEmpty,
        'video': false,
        'unified_session_id': server.sfu.request.sessionId,
      });
      expect(server.sfu.query, containsPair('cid', 'agent:s1'));
      expect(server.sfu.query, containsPair('user_id', 'ada'));
      expect(server.sfu.request.token, 'sfu-token');
      expect(server.sfu.request.subscriberSdp, isNotEmpty);
      final track = server.publishes.single.tracks.single;
      expect(track.trackId, webRtc.microphone.id);
      expect(track.mid, '0');
      expect(track.muted, isFalse);
      expect(track.publishOptionId, 7);
      expect(webRtc.publisher.remote?.sdp, 'v=0 sfu-answer');
      expect(webRtc.publisher.configuration['iceServers'], [
        {
          'urls': ['turn:turn.example'],
          'username': 'u',
          'credential': 'p',
        },
      ]);
      await waitUntil(() => webRtc.output == 'speaker');
    });

    test('answers the offer of the agent, with the paths that came before it', () async {
      await call.join(muted: false);
      server.sfu
        ..send(
          SfuEvent(
            iceTrickle: models.ICETrickle(
              peerType: models.PeerType.PEER_TYPE_SUBSCRIBER,
              iceCandidate: '{"candidate":"path-1","sdpMid":"0","sdpMLineIndex":0}',
            ),
          ),
        )
        ..send(SfuEvent(subscriberOffer: SubscriberOffer(sdp: 'offer-1', negotiationId: 3)));

      await waitUntil(() => server.answers.isNotEmpty);

      expect(server.answers.single.sdp, 'answer to offer-1');
      expect(server.answers.single.negotiationId, 3);
      expect(webRtc.connections.singleWhere((it) => it.remote?.sdp == 'offer-1').candidates, [
        'path-1',
      ]);
    });

    test('says who is speaking, and how loud', () async {
      await call.join(muted: false);
      server.sfu.send(_agentSpeaks);

      await waitUntil(() => call.participants.value.any((it) => it.isSpeaking));

      final speaking = call.participants.value.singleWhere((it) => it.isSpeaking);
      expect(speaking.isLocal, isFalse);
      expect(speaking.audioLevel, 0.5);
    });

    test('renews a token that expired, once for each try', () async {
      server.refusals.addAll([
        (401, {'code': 40, 'message': 'expired'}),
        (401, {'code': 40, 'message': 'expired again'}),
      ]);

      await call.join(muted: false);

      expect([for (final join in server.joins) join.token], ['token-1', 'token-2', 'token-2']);
    });

    test('happens once, however often it is asked for', () async {
      await Future.wait([call.join(muted: false), call.join(muted: false)]);
      await call.join(muted: false);

      expect(server.sfuJoins, hasLength(1));
      await call.leave();
      expect(webRtc.connections.every((it) => it.isDisposed), isTrue);
    });

    test('is refused once the call was left', () async {
      await call.join(muted: false);
      await call.leave();

      await expectLater(call.join(muted: false), throwsA(isA<CallFailedException>()));
      expect(server.joins, hasLength(1));
    });

    test('tries again when it gets no answer', () async {
      server.hangUps = 2;

      await call.join(muted: false);

      expect(server.joins, hasLength(3));
      expect(server.publishes, hasLength(1));
    });

    test('is refused for good when Stream says so', () async {
      server.refusals.add((500, {'message': 'never', 'unrecoverable': true}));

      await expectLater(
        call.join(muted: false),
        throwsA(isA<CallFailedException>().having((e) => e.message, 'message', 'never')),
      );

      expect(server.joins, hasLength(1));
    });

    test('goes to another media server than one that is full', () async {
      server.sfuRefusals.add(
        FakeSfuConnection.errorOf(
          models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_UNSPECIFIED,
          code: models.ErrorCode.ERROR_CODE_SFU_FULL,
        ),
      );

      await call.join(muted: false);

      expect(server.joins.last.body, containsPair('migrating_from', 'sfu-1'));
      expect(server.joins.last.body, containsPair('migrating_from_list', ['sfu-1']));
    });

    test('goes to another media server than one that failed twice', () async {
      server
        ..sfuName = 'sfu-a'
        ..sfuRefusals.addAll([
          for (var i = 0; i < 2; i++)
            FakeSfuConnection.errorOf(
              models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_REJOIN,
            ),
        ]);

      await call.join(muted: false);

      expect([for (final join in server.joins) join.body['migrating_from']], [null, 'sfu-a']);
    });

    test('fails and leaves when the microphone is not allowed', () async {
      webRtc.microphoneError = 'Unable to getUserMedia: NotAllowedError';

      await expectLater(call.join(muted: false), throwsA(isA<TransportException>()));

      expect(server.joins, hasLength(1), reason: 'the person is asked once');
      await waitUntil(() => server.sfu.closeCode != null);
      expect(server.sfu.closeCode, 1000);
      expect(webRtc.isFactoryDisposed, isTrue);
    });

    test('is stopped by leaving, even while the person is asked for the microphone', () async {
      final asked = webRtc.microphoneGate = Completer();
      final joining = call.join(muted: false);
      final failed = expectLater(joining, throwsA(isA<AgentsException>()));
      await waitUntil(() => webRtc.isMicrophoneAsked);

      await call.leave();
      asked.complete();
      await failed;

      await waitUntil(() => webRtc.isFactoryDisposed);
      expect(webRtc.microphone.isStopped, isTrue);
      expect(server.publishes, isEmpty);
    });

    for (final (name, number) in [('its offer', 1), ('its media', 3)]) {
      test('leaves no connection behind when it is left while $name is being made', () async {
        final made = Completer<void>();
        webRtc.connectionGate = (number, made);
        final failed = expectLater(call.join(muted: false), throwsA(isA<AgentsException>()));
        await waitUntil(() => webRtc.connections.length == number);

        final leaving = call.leave();
        await Future<void>.delayed(const Duration(milliseconds: 50));
        made.complete();
        await leaving;
        await failed;

        expect(webRtc.isFactoryDisposed, isTrue);
        expect(webRtc.leftConnections, isFalse);
      });
    }

    test('works when the SFU asks for a move meanwhile, and moves then', () async {
      server.signalGate = Completer();
      final joining = call.join(muted: false);
      await waitUntil(() => server.publishes.isNotEmpty);
      server.sfu.send(SfuEvent(goAway: GoAway()));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      server.signalGate!.complete();
      server.signalGate = null;

      await joining;
      await waitUntil(() => server.sfuJoins.length == 2);

      expect(
        server.sfu.request.reconnectDetails.strategy,
        models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_MIGRATE,
      );
    });
  });

  group('the microphone', () {
    test('stays off on a call joined muted, until it is unmuted', () async {
      await call.join(muted: true);
      expect(webRtc.microphones, isEmpty);

      await call.setMuted(false);

      expect(webRtc.microphones, hasLength(1));
      await waitUntil(() => server.publishes.isNotEmpty);
      expect(server.publishes.single.tracks.single.muted, isFalse);
    });

    test('ends the call when it is unmuted and may not send audio', () async {
      server.allowsAudio = false;
      await call.join(muted: true);

      await call.setMuted(false);
      await waitUntil(() => ends.isNotEmpty);

      expect(ends.single?.message, contains('not allowed to send audio'));
      expect(server.sfuJoins, hasLength(1));
    });

    test('is silent at once when muted, then off, and the SFU is told', () async {
      await call.join(muted: false);
      final microphone = webRtc.microphone;

      final muting = call.setMuted(true);
      expect(microphone.enabled, isFalse);
      await muting;

      expect(microphone.isStopped, isTrue);
      await waitUntil(() => server.muteStates.any((it) => it.muteStates.single.muted));
    });

    test('is said again to be muted when the SFU may have missed it', () async {
      await call.join(muted: false);
      await call.setMuted(true);
      await waitUntil(() => server.muteStates.any((it) => it.muteStates.single.muted));
      final before = server.muteStates.length;

      webRtc.publisher.onIceConnectionState!(RTCIceConnectionState.RTCIceConnectionStateConnected);
      await waitUntil(() => server.muteStates.length == before + 1);
      server.sfu.send(
        SfuEvent(
          trackPublished: TrackPublished(
            sessionId: server.sfu.request.sessionId,
            type: models.TrackType.TRACK_TYPE_AUDIO,
          ),
        ),
      );
      await waitUntil(() => server.muteStates.length == before + 2);

      expect(server.muteStates.skip(before).every((it) => it.muteStates.single.muted), isTrue);
    });

    test('is off and on again without waiting for the SFU', () async {
      await call.join(muted: false);
      await waitUntil(() => server.muteStates.isNotEmpty);
      server.signalGate = Completer();

      await call.setMuted(true);
      unawaited(call.setMuted(false));
      unawaited(call.setMuted(true));
      await call.setMuted(false);
      server.signalGate!.complete();
      server.signalGate = null;
      await waitUntil(() => identical(webRtc.publisher.sent, webRtc.microphone));

      expect(webRtc.microphone.enabled, isTrue);
      expect(webRtc.microphone.isStopped, isFalse);
      expect(webRtc.microphones.where((it) => !it.isStopped), hasLength(1));
    });

    test('is heard again when unmuted before the SFU has answered the mute', () async {
      await call.join(muted: false);
      await waitUntil(() => server.muteStates.isNotEmpty);
      final unanswered = server.signalGate = Completer();
      addTearDown(unanswered.complete);
      await call.setMuted(true);
      await waitUntil(() => server.muteStates.last.muteStates.single.muted);

      await call.setMuted(false);

      await waitUntil(() => identical(webRtc.publisher.sent, webRtc.microphone));
    });

    test('is sent on a new session while the last one has not answered a mute', () async {
      await call.join(muted: false);
      await waitUntil(() => server.muteStates.isNotEmpty);
      final unanswered = server.signalGate = Completer();
      addTearDown(unanswered.complete);
      await call.setMuted(true);
      await waitUntil(() => server.muteStates.last.muteStates.single.muted);
      server
        ..signalGate = null
        ..keepsSessions = false;
      await server.sfu.drop();
      await waitUntil(() => server.sfuJoins.length > 1);
      final published = server.publishes.length;

      await call.setMuted(false);

      await waitUntil(() => server.publishes.length > published);
    });

    test('is offered once at a time', () async {
      await call.join(muted: false);
      server.signalGate = Completer();

      server.sfu.send(SfuEvent(iceRestart: ICERestart()));
      await waitUntil(() => server.publishes.length == 2);
      webRtc.publisher.onIceConnectionState!(RTCIceConnectionState.RTCIceConnectionStateConnected);
      webRtc.publisher.onIceConnectionState!(RTCIceConnectionState.RTCIceConnectionStateFailed);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(server.publishes, hasLength(2));

      server.signalGate!.complete();
      server.signalGate = null;
      await waitUntil(() => server.publishes.length == 3);
    });

    test('is offered again when the SFU never took it', () async {
      SfuSession.publisherConnectTimeout = const Duration(milliseconds: 100);
      addTearDown(() => SfuSession.publisherConnectTimeout = const Duration(seconds: 15));
      await call.join(muted: false);
      webRtc.publisher
        ..signalingState = RTCSignalingState.RTCSignalingStateHaveLocalOffer
        ..onIceConnectionState!(RTCIceConnectionState.RTCIceConnectionStateChecking);

      await waitUntil(() => server.publishes.length == 2);

      expect(server.sfuJoins, hasLength(1));
    });

    test('is opened again when unmuted, and sent in place of the last one', () async {
      await call.join(muted: false);
      await call.setMuted(true);

      await call.setMuted(false);

      expect(webRtc.microphones, hasLength(2));
      await waitUntil(() => identical(webRtc.publisher.sent, webRtc.microphone));
      await waitUntil(() => !server.muteStates.last.muteStates.single.muted);
      expect(server.publishes, hasLength(1));
    });

    test('is never opened by a join that is muted before it gets that far', () async {
      server.gate = Completer();
      final joining = call.join(muted: false);
      await waitUntil(() => server.joins.isNotEmpty);
      await call.setMuted(true);
      server.gate!.complete();

      await joining;

      expect(webRtc.microphones, isEmpty);
      expect(server.publishes, isEmpty);
    });

    test('is turned off again when it is muted while being opened', () async {
      final asked = webRtc.microphoneGate = Completer();
      final joining = call.join(muted: false);
      await waitUntil(() => webRtc.isMicrophoneAsked);
      await call.setMuted(true);
      asked.complete();

      await joining;

      expect(webRtc.microphone.isStopped, isTrue);
      expect(server.publishes, isEmpty);
    });
  });

  group('the sound', () {
    test('moves to a headset that connects, and back when it goes', () async {
      await call.join(muted: false);
      await waitUntil(() => webRtc.output == 'speaker');

      webRtc
        ..outputs = ['speaker', 'earpiece', 'headset']
        ..ondevicechange!(null);
      await waitUntil(() => webRtc.output == 'headset');

      webRtc
        ..outputs = ['speaker', 'earpiece']
        ..ondevicechange!(null);
      await waitUntil(() => webRtc.output == 'speaker');
    });

    test('stays on the earpiece a person chose when the call joins again', () async {
      await call.join(muted: false);
      await waitUntil(() => webRtc.output == 'speaker');
      await call.setSpeakerEnabled(false);
      server.keepsSessions = false;

      await server.sfu.drop();
      await waitUntil(() => server.publishes.length == 2);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(webRtc.output, 'earpiece');
    });

    test('stays on what a person chose on iOS too, when the call joins again', () async {
      webRtc.hasAudioSession = true;
      await call.join(muted: false);
      await call.setSpeakerEnabled(true);
      server.keepsSessions = false;

      await server.sfu.drop();
      await waitUntil(() => server.publishes.length == 2);

      await waitUntil(() => webRtc.output == 'speaker');
    });
  });

  group('a call in the background', () {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late List<String> asked;

    setUp(() {
      asked = [];
      messenger.setMockMethodCallHandler(CallService.channel, (it) async {
        asked.add(it.method);
        return null;
      });
    });

    tearDown(() => messenger.setMockMethodCallHandler(CallService.channel, null));

    test('is kept going from when the microphone is on until it is left', () async {
      webRtc.microphoneGate = Completer();
      final joining = call.join(muted: false);
      await waitUntil(() => webRtc.isMicrophoneAsked);
      expect(asked, isEmpty);
      webRtc.microphoneGate!.complete();
      await joining;
      expect(asked, isNotEmpty);
      expect(asked, everyElement('start'));

      await call.leave();
      expect(asked.last, 'stop');
      expect(asked.where((it) => it == 'stop'), hasLength(1));
    });

    test('is let go when it ends for everybody, and when it cannot be joined', () async {
      await call.join(muted: false);
      server.endCall();
      await waitUntil(() => ends.isNotEmpty);
      expect(asked.last, 'stop');

      asked.clear();
      webRtc.microphoneError = 'NotAllowedError';
      final refused = SfuCall(
        callType: 'agent',
        callId: 's2',
        host: BackendCallHost(agents.backend),
        engine: webRtc,
      );
      await expectLater(refused.join(muted: false), throwsA(isA<AgentsException>()));
      expect(asked, isEmpty);
    });

    test('is asked for again when the app is back on the screen', () async {
      await call.join(muted: true);
      asked.clear();
      device.say!(const Foreground());
      await pumpEventQueue();
      expect(asked, ['start']);
    });

    test('is over when the app is swiped away', () async {
      var swipedAway = 0;
      call.onAppClosed = () => swipedAway++;
      await call.join(muted: false);
      await messenger.handlePlatformMessage(
        CallService.channel.name,
        CallService.channel.codec.encodeMethodCall(const MethodCall('appClosed')),
        (_) {},
      );
      expect(swipedAway, 1);
    });
  });

  group('a call that loses its media server', () {
    test('comes back as the same session, with its microphone going on', () async {
      await call.join(muted: false);
      final before = server.sfu.request;

      await server.sfu.drop();
      await waitUntil(() => server.publishes.length == 2);

      final again = server.sfu.request;
      expect(again.sessionId, before.sessionId);
      expect(
        again.reconnectDetails.strategy,
        models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_FAST,
      );
      expect(again.reconnectDetails.announcedTracks.single.trackId, webRtc.microphone.id);
      expect(server.joins, hasLength(1));
      expect(webRtc.publisher.iceRestarts, 1);
      expect(webRtc.microphones, hasLength(1));
      expect(webRtc.microphone.isStopped, isFalse);
      expect(ends, isEmpty);
    });

    test('joins again as a new session after three tries to come back as the same one', () async {
      await call.join(muted: false);
      final before = server.sfuJoins.single;
      server.sfuRefusals.addAll([
        for (var i = 0; i < 3; i++)
          FakeSfuConnection.errorOf(
            models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_FAST,
          ),
      ]);

      await before.drop();
      await waitUntil(() => server.publishes.length == 2);

      expect(server.refusedSfuJoins.map((it) => it.reconnectDetails.strategy), [
        for (var i = 0; i < 3; i++)
          models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_FAST,
      ]);
      expect(server.sfu.request.sessionId, isNot(before.request.sessionId));
      expect(
        server.sfu.request.reconnectDetails.strategy,
        models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_REJOIN,
      );
      expect(ends, isEmpty);
    });

    test('joins again as a new session when it was not kept, on the same microphone', () async {
      await call.join(muted: false);
      final before = server.sfuJoins.single;
      server.keepsSessions = false;

      await before.drop();
      await waitUntil(() => server.publishes.length == 2);

      final again = server.sfu.request;
      expect(again.sessionId, isNot(before.request.sessionId));
      expect(again.unifiedSessionId, before.request.unifiedSessionId);
      expect(again.reconnectDetails.previousSessionId, before.request.sessionId);
      expect(server.joins, hasLength(2));
      expect(webRtc.microphones, hasLength(1));
      expect(ends, isEmpty);
    });

    test('goes on playing the agent when it joins again', () async {
      /// The agent's audio arrives on the newest connection that receives.
      MediaStreamTrack play() {
        final track = FakeMicrophone('agent-audio');
        webRtc.connections.lastWhere((it) => it.onTrack != null).onTrack!(
          RTCTrackEvent(streams: const [], track: track),
        );
        return track;
      }

      await call.join(muted: false);
      play();
      server
        ..keepsSessions = false
        ..signalGate = Completer();
      await server.sfu.drop();
      await waitUntil(() => server.publishes.length == 2);

      final again = play();
      server.signalGate!.complete();
      await waitUntil(
        () => server.sfuJoins.first.hasLeft || server.sfuJoins.first.closeCode != null,
      );
      await waitUntil(() => webRtc.connections.any((it) => it.isDisposed && it.sent != null));

      expect(webRtc.playing, {'agent-audio': again});
      await call.leave();
      expect(webRtc.playing, isEmpty);
    });

    test('is still muted when it joins again', () async {
      await call.join(muted: false);
      await call.setMuted(true);
      server.keepsSessions = false;

      await server.sfu.drop();
      await waitUntil(() => server.joins.length == 2 && !webRtc.isFactoryDisposed);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(server.publishes, hasLength(1));
      expect(webRtc.microphones, hasLength(1));
    });

    test('ends when the SFU closes it for good', () async {
      await call.join(muted: false);

      await server.sfu.drop(1000);
      await waitUntil(() => ends.isNotEmpty);

      expect(ends.single, isA<CallFailedException>());
      expect(server.sfuJoins, hasLength(1));
    });

    test('ends on a network that lets no media through, twice', () async {
      await call.join(muted: false);
      for (var i = 1; i <= 2; i++) {
        webRtc.connections.last.onIceConnectionState!(
          RTCIceConnectionState.RTCIceConnectionStateFailed,
        );
        await waitUntil(() => server.publishes.length > i || ends.isNotEmpty);
      }

      expect(ends.single?.message, contains('network'));
    });

    test('moves to another when it is told to', () async {
      await call.join(muted: false);

      server.sfu.send(SfuEvent(goAway: GoAway()));
      await waitUntil(() => server.sfuJoins.length == 2);

      expect(server.joins.last.body['migrating_from'], 'sfu-1');
    });

    test('stays where it moved, however long the other took to find', () async {
      await call.join(muted: false);
      server.gate = Completer();

      server.sfu.send(SfuEvent(goAway: GoAway()));
      await waitUntil(() => server.joins.length == 2);
      await Future<void>.delayed(SfuSession.migrationCompleteTimeout * 2);
      server.gate!.complete();
      await waitUntil(() => server.publishes.length == 2);
      await Future<void>.delayed(SfuSession.migrationCompleteTimeout * 3);

      expect(server.sfuJoins, hasLength(2));
    });

    test('joins again when the move is not confirmed', () async {
      await call.join(muted: false);
      server.confirmsMoves = false;
      final before = server.sfu;

      before.send(SfuEvent(goAway: GoAway()));
      await waitUntil(() => server.sfuJoins.length == 2);
      await before.drop();
      await waitUntil(() => server.sfuJoins.length == 3, timeout: const Duration(seconds: 10));

      expect(server.joins.last.body, isNot(contains('migrating_from')));
      expect(
        server.sfu.request.reconnectDetails.strategy,
        models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_REJOIN,
      );
    });

    test('joins again when it is lost while coming back', () async {
      await call.join(muted: false);
      server.sfuRefusals.add(
        FakeSfuConnection.errorOf(
          models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_REJOIN,
        ),
      );

      await server.sfu.drop();
      await waitUntil(() => server.publishes.length == 2);

      expect(server.joins, hasLength(2));
      expect(ends, isEmpty);
    });

    test('ends when Stream refuses it back', () async {
      await call.join(muted: false);
      server
        ..keepsSessions = false
        ..refusals.add((403, {'code': 17, 'message': 'not allowed'}));

      await server.sfu.drop();
      await waitUntil(() => ends.isNotEmpty);

      expect(ends.single?.message, 'not allowed');
      expect(webRtc.microphone.isStopped, isTrue);
    });

    test('tells the SFU it left a session it could not finish joining again', () async {
      await call.join(muted: false);
      server
        ..keepsSessions = false
        ..allowsAudio = false;

      await server.sfuJoins.first.drop();
      await waitUntil(() => ends.isNotEmpty);
      await waitUntil(() => server.sfu.closeCode != null);

      expect(server.sfu.request.sessionId, isNot(server.sfuJoins.first.request.sessionId));
      expect(server.sfu.hasLeft, isTrue);
      expect(server.sfu.closeCode, 1000);
    });

    test('comes back once the device has a network again', () async {
      await call.join(muted: false);
      device.say!(const NetworkAvailable('wifi'));
      device.say!(const NetworkLost('wifi'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(server.sfuJoins, hasLength(1), reason: 'nothing gets through while offline');

      device.say!(const NetworkAvailable('cellular'));
      await waitUntil(() => server.publishes.length == 2);

      expect(server.sfu.request.sessionId, server.sfuJoins.first.request.sessionId);
    });

    test('has nobody speaking until it is back', () async {
      await call.join(muted: false);
      server.sfu.send(_agentSpeaks);
      await waitUntil(() => call.participants.value.any((it) => it.isSpeaking));

      device.say!(const NetworkAvailable('wifi'));
      device.say!(const NetworkLost('wifi'));

      expect(call.participants.value, hasLength(2));
      expect(call.participants.value.any((it) => it.isSpeaking || it.audioLevel > 0), isFalse);
    });

    test('goes on when the device never said it had a network', () async {
      await call.join(muted: true);

      device.say!(const NetworkLost(null));
      server.sfu.send(_agentSpeaks);
      await waitUntil(() => call.participants.value.any((it) => it.isSpeaking));
      await call.setMuted(false);

      await waitUntil(() => server.publishes.isNotEmpty);
      expect(server.sfuJoins, hasLength(1));
    });

    test('joins as a new session when its connection failed while offline', () async {
      await call.join(muted: false);
      device.say!(const NetworkAvailable('wifi'));
      device.say!(const NetworkLost('wifi'));
      webRtc.publisher.onConnectionState!(RTCPeerConnectionState.RTCPeerConnectionStateFailed);

      device.say!(const NetworkAvailable('wifi'));
      await waitUntil(() => server.publishes.length == 2);

      expect(server.sfu.request.sessionId, isNot(server.sfuJoins.first.request.sessionId));
    });

    test('stays as it is while its network is still there', () async {
      await call.join(muted: false);

      device.say!(const NetworkAvailable('wifi'));
      device.say!(const NetworkAvailable('other+wifi'));
      device.say!(const NetworkAvailable('mobile+wifi'));
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(server.sfuJoins, hasLength(1));
    });

    test('comes back at once when the device goes from Wi-Fi to cellular', () async {
      await call.join(muted: false);
      device.say!(const NetworkAvailable('wifi'));

      device.say!(const NetworkAvailable('mobile', cellular: true));
      await waitUntil(() => server.publishes.length == 2);

      expect(server.sfuJoins, hasLength(2));
      expect(server.sfu.request.sessionId, server.sfuJoins.first.request.sessionId);
      expect(ends, isEmpty);
    });

    test('is not joined again once the agent has gone', () async {
      var agentIsOnCall = true;
      call.isWanted = () => agentIsOnCall;
      await call.join(muted: false);
      agentIsOnCall = false;
      server.keepsSessions = false;

      await server.sfu.drop();
      await waitUntil(() => ends.isNotEmpty);

      expect(ends.single, isA<CallFailedException>());
      expect(server.joins, hasLength(1));
    });
  });

  group('a call that ends', () {
    test('for everybody says so with no failure', () async {
      await call.join(muted: false);

      server.endCall();
      await waitUntil(() => ends.isNotEmpty);

      expect(ends, [null]);
      expect(server.joins, hasLength(1));
    });

    test('while the device is coming back says so too', () async {
      await call.join(muted: false);
      device.say!(const NetworkAvailable('wifi'));
      device.say!(const NetworkLost('wifi'));

      server.endCall();
      await waitUntil(() => ends.isNotEmpty);

      expect(ends, [null]);
    });

    test('while it joins again after its connection failed says so too', () async {
      await call.join(muted: false);
      server.gate = Completer();
      webRtc.publisher.onConnectionState!(RTCPeerConnectionState.RTCPeerConnectionStateFailed);
      await waitUntil(() => server.joins.length == 2);

      server.endCall();
      await waitUntil(() => ends.isNotEmpty);
      server.gate!.complete();

      expect(ends, [null]);
      expect(server.sfuJoins, hasLength(1));
    });

    test('because the SFU says to go while the device is coming back says why', () async {
      await call.join(muted: false);
      device.say!(const NetworkAvailable('wifi'));
      device.say!(const NetworkLost('wifi'));

      server.sfu.sendError(
        models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_DISCONNECT,
      );
      await waitUntil(() => ends.isNotEmpty);

      expect(ends.single?.message, 'the SFU says no');
    });

    test('because the SFU says to go is not joined again', () async {
      await call.join(muted: false);

      server.sfu.sendError(
        models.WebsocketReconnectStrategy.WEBSOCKET_RECONNECT_STRATEGY_DISCONNECT,
      );
      await waitUntil(() => ends.isNotEmpty);

      expect(ends.single?.message, 'the SFU says no');
      expect(server.joins, hasLength(1));
    });

    test('by leaving is left by the time leaving again is done', () async {
      await call.join(muted: false);

      final leaving = call.leave();
      await call.leave();

      expect(webRtc.microphone.isStopped, isTrue);
      expect(webRtc.isFactoryDisposed, isTrue);
      await leaving;
    });

    test('by leaving tells the SFU, and turns the microphone off', () async {
      await call.join(muted: false);

      await call.leave();
      await waitUntil(() => server.sfu.closeCode != null);

      expect(server.sfu.hasLeft, isTrue);
      expect(server.sfu.closeCode, 1000);
      expect(webRtc.microphone.isStopped, isTrue);
      expect(webRtc.connections.every((it) => it.isDisposed), isTrue);
      expect(webRtc.isFactoryDisposed, isTrue);
      expect(ends, isEmpty);
    });
  });

  test('stereo the agent sends is asked for in the answer', () {
    const section = 'm=audio 9\r\na=mid:1\r\na=rtpmap:111 opus/48000/2\r\n';
    const answer = '${section}a=fmtp:111 minptime=10\r\n';

    expect(
      mirrorSpropStereo(answer, offer: '${section}a=fmtp:111 sprop-stereo=1\r\n'),
      '${section}a=fmtp:111 minptime=10;stereo=1\r\n',
    );
    expect(mirrorSpropStereo(answer, offer: '${section}a=fmtp:111 minptime=10\r\n'), answer);
  });
}
