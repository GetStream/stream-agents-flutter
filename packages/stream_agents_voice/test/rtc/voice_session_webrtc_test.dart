// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_voice/register.dart';
import 'package:stream_agents_voice/src/rtc/call/stream_agents_voice_webrtc.dart';
import 'package:stream_agents_voice/stream_agents_voice.dart';
import 'package:stream_agents_voice_internal/engine.dart' show VoiceCallBuilder;
import 'package:stream_webrtc_interface/stream_webrtc_interface.dart' show WebRtcEngine;

import '../../../stream_agents_voice_internal/test/support/fake_router.dart';
import '../../../stream_agents_voice_internal/test/support/fake_voice_call.dart';
import '../support/fake_sfu_server.dart';
import '../support/fake_webrtc.dart';

/// Runs [body] with a voice session whose call is joined over WebRTC, on a call server of its own.
Future<void> _withCall(
  Future<void> Function(VoiceSession voice, FakeSfuServer server, StreamAgents agents) body,
) async {
  final router = await VoiceTestRouter.start()
    ..sessionOverride = voiceSessionJson();
  final server = await FakeSfuServer.start();
  final agents = StreamAgents(url: router.url, customerId: 'acme', apiKey: 'stream-key')
    ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
  agents.backend
    ..videoUrl = server.url
    ..videoHintUrl = server.url.replace(path: '/hint');
  try {
    await body(await VoiceSession.attach(agents, 'voice-1'), server, agents);
  } finally {
    agents.close();
    await server.close();
    await router.close();
  }
}

void main() {
  // The widget binding answers every HTTP request 400; these talk to servers on loopback.
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  group('A voice session over WebRTC', () {
    // What Flutter does when an app with this package starts, which a test run does not.
    setUp(() {
      StreamAgentsVoiceWebRtc.registerWith();
      addTearDown(() => VoiceCallBuilder.make = null);
    });

    test('joins the call of its session with the microphone on, and leaves it', () async {
      final webRtc = FakeWebRtcEngine.register();
      await _withCall((voice, server, agents) async {
        await voice.join();

        expect(voice.failure.value, isNull);
        expect(voice.call.value?.cid, 'default:call-1');
        expect(server.joins.single.path, '/video/call/default/call-1/join');
        expect(webRtc.microphone.isStopped, isFalse);

        await voice.leave();

        expect(voice.call.value, isNull);
        expect(webRtc.microphone.isStopped, isTrue);
      });
    });

    test('is muted or not as it was told last, however long the microphone takes', () async {
      final webRtc = FakeWebRtcEngine.register();
      await _withCall((voice, server, agents) async {
        await voice.setMuted(true);
        await voice.join();

        webRtc.microphoneGate = Completer();
        final unmuting = voice.setMuted(false);
        await waitUntil(() => webRtc.isMicrophoneAsked);
        final muting = voice.setMuted(true);
        webRtc.microphoneGate!.complete();
        await Future.wait([unmuting, muting]);

        expect(voice.isMuted.value, isTrue);
        await voice.leave();
      });
    });

    test('goes on when this device joins the same call again', () async {
      FakeWebRtcEngine.register();
      await _withCall((voice, server, agents) async {
        await voice.join();
        final same = await VoiceSession.attach(agents, 'voice-1');

        await same.join();

        expect(same.call.value, isNull);
        expect(same.failure.value, isA<CallFailedException>());
        expect(voice.call.value, isNotNull);
        expect(server.sfuJoins, hasLength(1));
        await same.leave();
        await voice.leave();
      });
    });

    test('leaves the call and turns the microphone off when the user signs out', () async {
      final webRtc = FakeWebRtcEngine.register();
      await _withCall((voice, server, agents) async {
        await voice.join();

        agents.clearUser();

        await waitUntil(() => webRtc.isFactoryDisposed);
        expect(webRtc.microphone.isStopped, isTrue);
        await waitUntil(() => server.sfu.hasLeft);
        await voice.leave();
      });
    });

    test('needs a WebRTC plugin in the app', () async {
      WebRtcEngine.debugUnregister();
      await _withCall((voice, server, agents) async {
        await voice.join();

        expect(
          voice.failure.value,
          isA<ConfigurationException>().having(
            (e) => e.message,
            'message',
            contains('stream_webrtc_flutter_audio_only'),
          ),
        );
        await voice.end();
      });
    });

    test('needs Stream Video 2 in a desktop app', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      WebRtcEngine.debugUnregister();
      await _withCall((voice, server, agents) async {
        await voice.join();

        expect(voice.failure.value?.message, contains('Stream Video 2'));
        expect(voice.failure.value?.message, isNot(contains('audio_only')));
        await voice.end();
      });
    });
  });

  group('An app with another call engine', () {
    test('keeps it when WebRTC registers after it, as the app starts', () async {
      final other = FakeVoiceEngine.register();
      await _withCall((voice, server, agents) async {
        StreamAgentsVoiceWebRtc.registerWith();

        await voice.join();

        expect(other.call.wasJoined, isTrue);
        await voice.leave();
      });
    });

    test('calls over WebRTC once streamAgentsVoiceRegister is called', () async {
      final other = FakeVoiceEngine.register();
      FakeWebRtcEngine.register();
      await _withCall((voice, server, agents) async {
        streamAgentsVoiceRegister();

        await voice.join();

        expect(server.joins, hasLength(1));
        expect(other.calls, isEmpty);
        await voice.leave();
      });
    });
  });
}
