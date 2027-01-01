// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_piccolo/src/rtc/call/piccolo_link.dart';
import 'package:stream_agents_piccolo/src/rtc/call/piccolo_voice_call.dart';
import 'package:stream_agents_piccolo/stream_agents_piccolo.dart';
import 'package:stream_agents_voice_internal/engine.dart' show BackendCallHost, CallCredentials;
import 'package:stream_piccolo_flutter/stream_piccolo_flutter.dart'
    show AudioRoute, CloseCode, PiccoloCallConfig;

import '../../../stream_agents_voice_internal/test/support/fake_call_server.dart';
import '../../../stream_agents_voice_internal/test/support/fake_router.dart' show waitUntil;
import '../support/fake_piccolo.dart';

void main() {
  // The widget binding answers every HTTP request 400; these talk to a server on loopback.
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  late FakeCallServer server;
  late FakePiccolo piccolo;
  late StreamAgents agents;
  late PiccoloVoiceCall call;
  late List<AgentsException?> ends;

  setUp(() async {
    PiccoloVoiceCall.steadyAfter = Duration.zero;
    server = await FakeCallServer.start();
    piccolo = FakePiccolo();
    agents = StreamAgents(apiKey: 'key')
      ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
    agents.backend
      ..videoUrl = server.url
      ..videoHintUrl = server.url.replace(path: '/hint');
    ends = [];
    call = PiccoloVoiceCall(
      callType: 'agent',
      callId: 's1',
      host: BackendCallHost(agents.backend),
      connector: piccolo,
    )..onEnded = ends.add;
  });

  tearDown(() async {
    await call.leave();
    agents.close();
    await server.close();
    PiccoloVoiceCall.steadyAfter = const Duration(seconds: 10);
  });

  group('joining', () {
    test('dials the media server Stream names, with its token and the id of the call', () async {
      await call.join(muted: false);

      expect(server.joins.single.path, '/video/call/agent/s1/join');
      final config = piccolo.call.config;
      expect(config.url, '127.0.0.1:${server.url.port}');
      expect(config.callCid, 'agent:s1');
      expect(await piccolo.call.askToken('join'), 'sfu-token');
    });

    test('dials port 443 when Stream names none', () {
      late PiccoloCallConfig config;
      PiccoloLink(
        const CallCredentials(
          sfuName: 'sfu-1',
          sfuUrl: 'https://sfu.example/twirp',
          sfuWsEndpoint: 'wss://sfu.example/ws',
          sfuToken: 'sfu-token',
          iceServers: [],
          apiKey: 'key',
          userId: 'ada',
        ),
        cid: 'agent:s1',
        muted: false,
        make: (it) => FakePiccoloCall(config = it, attaches: true),
      );

      expect(config.url, 'sfu.example:443');
    });

    test('fails when the person does not allow the microphone', () async {
      piccolo.allowsMicrophone = false;

      await expectLater(
        call.join(muted: false),
        throwsA(
          isA<TransportException>().having((e) => e.message, 'message', contains('microphone')),
        ),
      );
      expect(server.joins, isEmpty);
      expect(call.isOver, isTrue);
    });

    test('asks for the microphone also when it is joined muted', () async {
      piccolo.allowsMicrophone = false;

      await expectLater(call.join(muted: true), throwsA(isA<TransportException>()));
      expect(server.joins, isEmpty);
    });

    test('fails with why when the media server refuses this device', () async {
      piccolo.attaches = false;
      final joining = call.join(muted: false);
      await waitUntil(() => piccolo.calls.isNotEmpty);

      piccolo.call.close(CloseCode.forbidden, reason: 'not on the list');

      await expectLater(
        joining,
        throwsA(
          isA<CallFailedException>().having(
            (e) => e.message,
            'message',
            'the SFU closed the call (forbidden): not on the list',
          ),
        ),
      );
      expect(piccolo.call.hasLeft, isTrue);
      expect(server.joins, hasLength(1));
    });

    test('fails with why when the microphone does not start', () async {
      piccolo.attaches = false;
      final joining = call.join(muted: false);
      await waitUntil(() => piccolo.calls.isNotEmpty);

      piccolo.call.failAudio('invalid input hardware format');

      await expectLater(
        joining,
        throwsA(
          isA<TransportException>().having(
            (e) => e.message,
            'message',
            endsWith('the audio could not be started: invalid input hardware format'),
          ),
        ),
      );
      expect(piccolo.call.hasLeft, isTrue);
      expect(server.joins, hasLength(1));
    });

    test('fails when the media server does not answer in time', () async {
      PiccoloLink.attachTimeout = const Duration(milliseconds: 50);
      addTearDown(() => PiccoloLink.attachTimeout = const Duration(seconds: 10));
      piccolo.attaches = false;

      await expectLater(
        call.join(muted: false),
        throwsA(isA<CallFailedException>().having((e) => e.message, 'message', contains('answer'))),
      );
      expect(piccolo.call.hasLeft, isTrue);
    });

    test('stops when it is left before the media server answers', () async {
      piccolo.attaches = false;
      final joining = call.join(muted: false);
      await waitUntil(() => piccolo.calls.isNotEmpty);

      final stopped = expectLater(joining, throwsA(isA<CallFailedException>()));
      await call.leave();

      await stopped;
      expect(piccolo.call.hasLeft, isTrue);
    });

    test('goes to another media server when the one it dialled is closing down', () async {
      piccolo.attaches = false;
      final joining = call.join(muted: false);
      await waitUntil(() => piccolo.calls.isNotEmpty);

      piccolo
        ..attaches = true
        ..call.close(CloseCode.drain);
      await joining;

      expect(server.joins, hasLength(2));
      expect(server.joins.last.body['migrating_from'], 'sfu-1');
      expect(piccolo.calls.first.hasLeft, isTrue);
      expect(call.isOver, isFalse);
    });
  });

  group('a call that is joined', () {
    setUp(() => call.join(muted: false));

    test('ends for everybody when the media server says the call ended', () async {
      piccolo.call.close(CloseCode.callEnded);

      await waitUntil(() => ends.isNotEmpty);
      expect(ends, [null]);
      expect(piccolo.call.hasLeft, isTrue);
    });

    test('ends with why when the media server lets this device go', () async {
      piccolo.call.close(CloseCode.kicked);

      await waitUntil(() => ends.isNotEmpty);
      expect(ends.single?.message, 'the SFU closed the call (kicked)');
      expect(server.joins, hasLength(1));
    });

    test('joins again when its connection is lost', () async {
      final lost = piccolo.call..close(CloseCode.unavailable);

      await waitUntil(() => piccolo.calls.length == 2);
      expect(lost.hasLeft, isTrue);
      expect(server.joins, hasLength(2));
      expect(ends, isEmpty);
    });

    test('joins again through Stream when the media server asks for another token', () async {
      // The first request is the join's, also when the platform does not say why it asks.
      expect(await piccolo.call.askToken(), 'sfu-token');

      expect(await piccolo.call.askToken(), isNull);

      await waitUntil(() => piccolo.calls.length == 2);
      expect(server.joins, hasLength(2));
      expect(ends, isEmpty);
    });

    test('names the media server it is handed over from when it joins again', () async {
      expect(await piccolo.call.askToken('handover_join'), isNull);

      await waitUntil(() => server.joins.length == 2);
      expect(server.joins.last.body['migrating_from'], 'sfu-1');
    });

    test('goes on joining again however often the media server lets it go', () async {
      final wait = PiccoloVoiceCall.rejoinWait;
      addTearDown(() => PiccoloVoiceCall.rejoinWait = wait);
      PiccoloVoiceCall.rejoinWait = (_) => Duration.zero;
      // No connection stays long enough to count as one that worked.
      PiccoloVoiceCall.steadyAfter = const Duration(seconds: 10);

      for (var lost = 1; lost <= 12; lost++) {
        piccolo.call.close(CloseCode.unavailable);
        await waitUntil(() => piccolo.calls.length == lost + 1);
      }

      expect(ends, isEmpty);
      expect(call.isOver, isFalse);
    });

    test('waits longer before each attempt to join again, up to 25 seconds', () {
      final wait = PiccoloVoiceCall.rejoinWait;

      expect(wait(0), Duration.zero);
      expect(wait(1).inMilliseconds, inInclusiveRange(250, 2500));
      expect(wait(3).inMilliseconds, inInclusiveRange(4000, 6500));
      expect(wait(40), const Duration(seconds: 25));
    });

    test('ends rather than joining again once the agent has gone', () async {
      call.isWanted = () => false;

      piccolo.call.close(CloseCode.unavailable);

      await waitUntil(() => ends.isNotEmpty);
      expect(ends.single?.message, contains('agent'));
      expect(server.joins, hasLength(1));
    });

    test('mutes the microphone, and ends as it was told last however slow that is', () async {
      await call.setMuted(true);
      expect((call.isMuted, piccolo.call.isMuted), (true, true));

      final gate = piccolo.call.microphoneGate = Completer();
      final unmuting = call.setMuted(false);
      piccolo.call.microphoneGate = null;
      final muting = call.setMuted(true);
      gate.complete();
      await Future.wait([unmuting, muting]);

      expect((call.isMuted, piccolo.call.isMuted), (true, true));
    });

    test('is muted once the media server mutes this device, and says so once', () async {
      var told = 0;
      call.onRemoteMute = () => told++;

      piccolo.call.muteRemotely();

      await waitUntil(() => call.isMuted);
      expect(told, 1);
      expect(call.participants.value.last.isAudioEnabled, isFalse);
    });

    test('keeps the mute and the loudspeaker choice when it joins again', () async {
      await call.setMuted(true);
      await call.setSpeakerEnabled(false);
      expect(piccolo.call.route, AudioRoute.earpiece);

      piccolo.call.close(CloseCode.unavailable);

      await waitUntil(() => piccolo.calls.length == 2 && piccolo.call.route != null);
      expect(piccolo.call.config.audio.startMuted, isTrue);
      expect(piccolo.call.route, AudioRoute.earpiece);
    });

    test('says who is speaking from how loud each side is', () {
      piccolo.call.measure(rx: 0.2, tx: 0.001);

      final [agent, person] = call.participants.value;
      expect((agent.isLocal, agent.isSpeaking), (false, true));
      expect(agent.audioLevel, greaterThan(0));
      expect((person.isLocal, person.isSpeaking, person.audioLevel), (true, false, 0));
    });

    test('has the person silent while muted, whatever the microphone hears', () async {
      await call.setMuted(true);

      piccolo.call.measure(tx: 0.3);

      final person = call.participants.value.last;
      expect((person.isSpeaking, person.isAudioEnabled), (false, false));
    });
  });
}
