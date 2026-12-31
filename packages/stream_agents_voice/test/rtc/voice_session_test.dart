// Sibling Flutter package bridging internal hooks in stream_agents_core.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_voice/src/rtc/camera/call_camera.dart';
import 'package:stream_agents_voice/stream_agents_voice.dart';
import 'package:stream_webrtc_interface/stream_webrtc_interface.dart' show WebRtcEngine;

import '../support/fake_call.dart';
import '../support/fake_call_server.dart';
import '../support/fake_camera.dart';
import '../support/fake_router.dart';
import '../support/fake_webrtc.dart';

Map<String, Object?> _voiceSessionJson({String callId = 'call-1'}) => {
  'id': 'voice-1',
  'call_id': callId,
  'call_type': 'default',
  'user_id': 'vision-agent',
  'agent_id': 'a1',
  'created_at': '2026-09-24T09:54:56.038055-06:00',
  'state': 'live',
  'mode': 'cascade',
  'modality': 'voice',
};

Future<void> _withEnv(
  Future<void> Function(VoiceTestRouter router, StreamAgents agents) body, {
  String apiKey = '',
  bool withUser = true,
  Future<String> Function()? token,
}) async {
  final router = await VoiceTestRouter.start()
    ..sessionOverride = _voiceSessionJson();
  final agents = StreamAgents(url: router.url, customerId: 'acme', apiKey: apiKey);
  if (withUser) {
    agents.setUser(const StreamUser(id: 'ada'), token: token ?? () async => 'token');
  }
  try {
    await body(router, agents);
  } finally {
    agents.close();
    await router.close();
  }
}

/// As [_withEnv], with a call server the session's call is joined on, and an engine for it.
Future<void> _withCall(
  Future<void> Function(VoiceSession voice, FakeCallServer server, StreamAgents agents) body,
) => _withCallAndRouter((_, voice, server, agents) => body(voice, server, agents));

Future<void> _withCallAndRouter(
  Future<void> Function(
    VoiceTestRouter router,
    VoiceSession voice,
    FakeCallServer server,
    StreamAgents agents,
  )
  body,
) => _withEnv((router, agents) async {
  final server = await FakeCallServer.start();
  agents.backend
    ..videoUrl = server.url
    ..videoHintUrl = server.url.replace(path: '/hint');
  try {
    await body(router, await VoiceSession.attach(agents, 'voice-1'), server, agents);
  } finally {
    await server.close();
  }
}, apiKey: 'stream-key');

void main() {
  // The widget binding answers every HTTP request 400; these talk to a router on loopback.
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  group('VoiceSession', () {
    test('start, attach, and of create or wrap sessions and validate voice capability', () async {
      // Text-only session rejects VoiceSession.of.
      await _withEnv((router, agents) async {
        router.sessionOverride = _voiceSessionJson(callId: '');
        final chat = await agents.sessions.attach('voice-1');

        expect(
          () => VoiceSession.of(chat),
          throwsA(
            isA<ConfigurationException>().having(
              (e) => e.message,
              'message',
              contains('startVoice'),
            ),
          ),
        );
        await chat.detach();
      });

      // VoiceSession.of shares the existing session and socket.
      await _withEnv((router, agents) async {
        final chat = await agents.sessions.attach('voice-1');
        final voice = VoiceSession.of(chat);

        expect(voice.session, same(chat));
        expect(router.sockets, hasLength(1));
        await voice.end();
      });

      // VoiceSession.start creates a voice-only session and follows it.
      await _withEnv((router, agents) async {
        final voice = await VoiceSession.start(agents, agent: 'support');

        final created = router.createdBodies.single;
        expect(created['agent'], 'support');
        expect(created['start_voice'], isTrue);
        expect(created.containsKey('call_id'), isFalse);
        expect(created.containsKey('text'), isFalse);
        expect(voice.session.isConnected.value, isTrue);
        expect(voice.call.value, isNull);
        await voice.end();
      });

      // VoiceSession.attach reads an existing session rather than creating one.
      await _withEnv((router, agents) async {
        final voice = await VoiceSession.attach(agents, 'voice-1');

        expect(voice.session.id, 'voice-1');
        expect(router.arrived.first, 'GET /v1/agents/sessions/voice-1');
        expect(router.createdBodies, isEmpty);
        await voice.end();
      });

      await _withEnv((router, agents) async {
        final voice = await VoiceSession.resume(agents, 'voice-1');

        expect(voice.session.id, 'voice-1');
        expect(router.arrived.first, 'GET /v1/agents/sessions/voice-1');
        expect(router.createdBodies, isEmpty);
        await voice.end();
      });
    });

    test('leave and end respect session ownership across start, attach, and of', () async {
      // Handed-over session: leave keeps it followed; end closes it.
      await _withEnv((router, agents) async {
        final chat = await agents.sessions.attach('voice-1');
        final voice = VoiceSession.of(chat);

        await voice.leave();
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(chat.isConnected.value, isTrue);
        expect(router.commands, isEmpty);
        await chat.detach();
      });

      await _withEnv((router, agents) async {
        final chat = await agents.sessions.attach('voice-1');
        final voice = VoiceSession.of(chat);

        await voice.end();
        await waitUntil(() => router.commands.isNotEmpty);
        expect(router.commands.single['type'], 'close');
      });

      // Owned session (start): leave ends it.
      await _withEnv((router, agents) async {
        final voice = await VoiceSession.start(agents);

        await voice.leave();
        await waitUntil(() => router.commands.isNotEmpty);
        expect(router.commands.single['type'], 'close');
      });

      // Attached session: end closes it directly.
      await _withEnv((router, agents) async {
        final voice = await VoiceSession.attach(agents, 'voice-1');

        await voice.end();
        await waitUntil(() => router.commands.isNotEmpty);
        expect(router.commands.single['type'], 'close');
      });

      // Attached session: leave detaches local socket without stopping session; a later end stops it.
      await _withEnv((router, agents) async {
        final voice = await VoiceSession.attach(agents, 'voice-1');

        await voice.leave();
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await waitUntil(() => router.sockets.single.closeCode != null);

        expect(router.commands, isEmpty);
        expect(router.arrived, isNot(contains('POST /v1/agents/sessions/voice-1/stop')));
        expect((voice.session.hasStopped, voice.session.failure.value), (true, null));

        await voice.end();
        final askedToClose = router.commands.any((command) => command['type'] == 'close');
        final stopped = router.arrived.contains('POST /v1/agents/sessions/voice-1/stop');
        expect(askedToClose || stopped, isTrue);
      });
    });

    test('muting after dispose leaves the microphone state as it was', () async {
      await _withEnv((router, agents) async {
        final chat = await agents.sessions.attach('voice-1');
        final voice = VoiceSession.of(chat)..dispose();

        await voice.setMuted(true);

        expect(voice.isMuted.value, isFalse);
        await chat.detach();
      });
    });

    test('a leave waits for one that is still leaving the call', () async {
      await _withEnv((router, agents) async {
        final left = Completer<void>();
        await joinFakeCalls(agents, leaving: left.future);
        final voice = await VoiceSession.start(agents);
        await voice.join();

        final first = voice.leave();
        var isLeftAgain = false;
        final second = voice.leave().whenComplete(() => isLeftAgain = true);
        await pumpEventQueue();
        expect(isLeftAgain, isFalse);

        left.complete();
        await Future.wait([first, second]);
        await voice.end();
      }, apiKey: 'stream-key');
    });

    test('leave and dispose end every listener, and dispose can be repeated', () async {
      // Leaving ends all 8 states after emitting the final ended state.
      await _withEnv((router, agents) async {
        final voice = await VoiceSession.attach(agents, 'voice-1');
        final done = <Completer<void>>[for (var i = 0; i < 8; i++) Completer<void>()];
        final agentStates = <VoiceAgentState>[];
        final presences = <VoicePresence>[];

        voice.call.listen((_) {}, onDone: done[0].complete);
        voice.isMuted.listen((_) {}, onDone: done[1].complete);
        voice.isCameraEnabled.listen((_) {}, onDone: done[2].complete);
        voice.cameraFacing.listen((_) {}, onDone: done[3].complete);
        voice.failure.listen((_) {}, onDone: done[4].complete);
        voice.agentState.listen(agentStates.add, onDone: done[5].complete);
        voice.presence.listen(presences.add, onDone: done[6].complete);
        voice.caption.listen((_) {}, onDone: done[7].complete);

        await voice.leave();
        await Future.wait(done.map((c) => c.future)).timeout(const Duration(seconds: 2));

        expect(agentStates.last, VoiceAgentState.idle);
        expect(presences.last, const VoicePresence(agentState: VoiceAgentState.idle, isOver: true));
        expect(voice.caption.value, isNull);
      });

      // dispose() is idempotent and closes all streams after a failed join while preserving failure.
      await _withEnv((router, agents) async {
        final voice = await VoiceSession.attach(agents, 'voice-1');
        final done = <Completer<void>>[for (var i = 0; i < 8; i++) Completer<void>()];

        voice.call.listen((_) {}, onDone: done[0].complete);
        voice.isMuted.listen((_) {}, onDone: done[1].complete);
        voice.isCameraEnabled.listen((_) {}, onDone: done[2].complete);
        voice.cameraFacing.listen((_) {}, onDone: done[3].complete);
        voice.failure.listen((_) {}, onDone: done[4].complete);
        voice.agentState.listen((_) {}, onDone: done[5].complete);
        voice.presence.listen((_) {}, onDone: done[6].complete);
        voice.caption.listen((_) {}, onDone: done[7].complete);

        await voice.join();
        expect(voice.failure.value, isA<ConfigurationException>());

        voice
          ..dispose()
          ..dispose();

        await Future.wait(done.map((c) => c.future)).timeout(const Duration(seconds: 2));
        expect(voice.agentState.value, VoiceAgentState.idle);
        expect(
          voice.presence.value,
          const VoicePresence(agentState: VoiceAgentState.idle, isOver: true),
        );
        expect(voice.failure.value, isA<ConfigurationException>());
        await voice.session.detach();
      });

      // dispose() on handed-over session keeps underlying session open and closes lazy streams.
      await _withEnv((router, agents) async {
        final chat = await agents.sessions.attach('voice-1');
        final voice = VoiceSession.of(chat);
        final presenceDone = Completer<void>();

        voice.presence.listen((_) {}, onDone: presenceDone.complete);

        voice.dispose();
        await presenceDone.future.timeout(const Duration(seconds: 2));
        expect(chat.isConnected.value, isTrue);

        final captionDone = Completer<void>();
        voice.caption.listen((_) {}, onDone: captionDone.complete);
        await captionDone.future.timeout(const Duration(seconds: 2));

        await chat.detach();
      });
    });

    test(
      'pre-join mute persistence, camera/speaker no-ops, and lazy presence/caption states',
      () async {
        await _withEnv((router, agents) async {
          final voice = await VoiceSession.attach(agents, 'voice-1');

          // Lazy agentState, presence, and caption reflect pre-join state.
          final shown = voice.agentState;
          expect(shown.value, VoiceAgentState.connecting);
          expect(voice.presence.value, const VoicePresence(agentState: VoiceAgentState.connecting));
          expect(voice.caption.value, isNull);

          // Camera controls and speaker routing are safe no-ops before join.
          expect(voice.cameraFacing.value, CameraFacing.back);
          await voice.setCameraEnabled(true);
          expect(voice.isCameraEnabled.value, isFalse);
          expect(voice.session.camera, isNull);
          await voice.switchCamera();
          await voice.setSpeakerEnabled(false);
          expect(voice.cameraFacing.value, CameraFacing.back);
          expect(voice.failure.value, isNull);

          // Mute state persists before join and across leave; ended state updates agentState.
          await voice.setMuted(true);
          expect(voice.isMuted.value, isTrue, reason: 'a mute before joining was dropped');
          await voice.leave();
          expect(voice.isMuted.value, isTrue);
          expect(shown.value, VoiceAgentState.idle);
        });

        final asked = Completer<void>();
        final token = Completer<String>();
        await _withEnv(
          (router, agents) async {
            final voice = await VoiceSession.attach(agents, 'voice-1');
            final joining = voice.join();
            await asked.future;

            await voice.setMuted(true);
            token.completeError(const HttpException('backend unavailable'));
            await joining;

            expect(voice.isMuted.value, isTrue);
            await voice.end();
          },
          apiKey: 'stream-key',
          token: () {
            asked.complete();
            return token.future;
          },
        );
      },
    );

    test('join rejects a missing apiKey and a missing user', () async {
      // Missing API key (customerId alone is insufficient).
      await _withEnv((router, agents) async {
        final voice = await VoiceSession.attach(agents, 'voice-1');
        await voice.join();

        expect(voice.failure.value, isA<ConfigurationException>());
        expect(voice.call.value, isNull);
        await voice.end();
      });

      // Missing user.
      await _withEnv(
        (router, agents) async {
          final voice = await VoiceSession.attach(agents, 'voice-1');
          await voice.join();

          expect(
            voice.failure.value,
            isA<ConfigurationException>().having((e) => e.message, 'message', contains('setUser')),
          );
          expect(voice.call.value, isNull);
          await voice.end();
        },
        apiKey: 'stream-key',
        withUser: false,
      );
    });

    test('join reports token fetch failures and allows retrying after failure', () async {
      var attempt = 0;
      await _withEnv(
        (router, agents) async {
          final voice = await VoiceSession.attach(agents, 'voice-1');

          await voice.join();
          expect(
            voice.failure.value,
            isA<TransportException>().having(
              (e) => e.cause,
              'cause',
              isA<HttpException>().having((e) => e.message, 'message', 'backend unavailable (1)'),
            ),
          );
          expect(voice.call.value, isNull);

          await voice.join();
          expect(
            voice.failure.value,
            isA<TransportException>().having(
              (e) => e.cause,
              'cause',
              isA<HttpException>().having((e) => e.message, 'message', 'backend unavailable (2)'),
            ),
          );
          await voice.end();
        },
        apiKey: 'stream-key',
        token: () async => throw HttpException('backend unavailable (${++attempt})'),
      );
    });

    test(
      'join handles concurrency, leave-during-join races, and join after leave or end',
      () async {
        // Leaving while a join is under way wins: nothing is joined or failed.
        {
          final asked = Completer<void>();
          final token = Completer<String>();
          await _withEnv(
            (router, agents) async {
              final voice = await VoiceSession.attach(agents, 'voice-1');
              final joining = voice.join();
              await asked.future;
              await voice.leave();
              token.completeError(const HttpException('backend unavailable'));
              await joining;

              expect(voice.call.value, isNull);
              expect(voice.failure.value, isNull);
            },
            apiKey: 'stream-key',
            token: () {
              asked.complete();
              return token.future;
            },
          );
        }

        // Join after leave or end fails with ConfigurationException.
        for (final (how, over) in [
          ('leaving', (VoiceSession voice) => voice.leave()),
          ('hanging up', (VoiceSession voice) => voice.end()),
        ]) {
          await _withEnv(
            (router, agents) async {
              final voice = await VoiceSession.attach(agents, 'voice-1');
              await over(voice);

              await voice.join();

              expect(
                voice.failure.value,
                isA<ConfigurationException>(),
                reason: 'a join after $how said nothing',
              );
            },
            apiKey: 'stream-key',
            token: () async => throw const HttpException('backend unavailable'),
          );
        }

        // Join after leaving says why even while an earlier join is still under way.
        {
          final asked = Completer<void>();
          final token = Completer<String>();
          await _withEnv(
            (router, agents) async {
              final voice = await VoiceSession.attach(agents, 'voice-1');
              final joining = voice.join();
              await asked.future;
              await voice.leave();

              await voice.join();
              expect(voice.failure.value, isA<ConfigurationException>());

              token.completeError(const HttpException('backend unavailable'));
              await joining;
              expect(
                voice.failure.value,
                isA<ConfigurationException>(),
                reason: 'the earlier join cleared it',
              );
            },
            apiKey: 'stream-key',
            token: () {
              asked.complete();
              return token.future;
            },
          );
        }

        // A second join while one is under way returns immediately without failing.
        {
          final asked = Completer<void>();
          final token = Completer<String>();
          await _withEnv(
            (router, agents) async {
              final voice = await VoiceSession.attach(agents, 'voice-1');
              final joining = voice.join();
              await asked.future;

              await voice.join().timeout(
                const Duration(seconds: 1),
                onTimeout: () => fail('a second join waited on the first'),
              );

              expect(voice.failure.value, isNull);
              await voice.end();
              token.completeError(const HttpException('backend unavailable'));
              await joining;
            },
            apiKey: 'stream-key',
            token: () {
              asked.complete();
              return token.future;
            },
          );
        }
      },
    );

    test(
      'join rejects ended sessions but still attempts join after permanent socket error',
      () async {
        // Closed session reports ConfigurationException.
        await _withEnv(
          (router, agents) async {
            final voice = await VoiceSession.attach(agents, 'voice-1');
            await voice.session.close();

            await voice.join();

            expect(
              voice.failure.value,
              isA<ConfigurationException>().having(
                (e) => e.message,
                'message',
                contains('session has ended'),
              ),
            );
          },
          apiKey: 'stream-key',
          token: () async => throw const HttpException('backend unavailable'),
        );

        // Permanent socket error (oversized frame) still allows attempting join.
        await _withEnv(
          (router, agents) async {
            final voice = await VoiceSession.attach(agents, 'voice-1');
            router.sockets.single.sendRaw('x' * (17 * 1024 * 1024));
            await waitUntil(() => voice.session.failure.value != null);

            await voice.join();

            expect(
              voice.failure.value,
              isA<TransportException>().having((e) => e.cause, 'cause', isA<HttpException>()),
            );
            await voice.end();
          },
          apiKey: 'stream-key',
          token: () async => throw const HttpException('backend unavailable'),
        );
      },
    );
  });

  group('VoiceSession on a call', () {
    late FakeWebRtcEngine webRtc;

    setUp(() => webRtc = FakeWebRtcEngine.register());

    test('is on the call of its session once joined, and off it once left', () async {
      await _withCall((voice, server, agents) async {
        await voice.join();

        expect(voice.failure.value, isNull);
        expect(voice.call.value?.cid, 'default:call-1');
        expect(server.joins.single.path, '/video/call/default/call-1/join');

        await voice.leave();

        expect(voice.call.value, isNull);
        expect(webRtc.microphone.isStopped, isTrue);
      });
    });

    test('mutes the microphone', () async {
      await _withCall((voice, server, agents) async {
        await voice.join();

        await voice.setMuted(true);

        expect(voice.isMuted.value, isTrue);
        expect(webRtc.microphone.enabled, isFalse);
        await voice.leave();
      });
    });

    test('is muted or not as it was told last, however long the microphone takes', () async {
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

    test('is left when the clients of the user are disconnected', () async {
      await _withCall((voice, server, agents) async {
        await voice.join();

        await agents.disconnect();

        expect(voice.call.value, isNull);
        expect(voice.failure.value, isNull);
        expect(webRtc.microphone.isStopped, isTrue);
      });
    });

    test('leaves the call and turns the microphone off when the user signs out', () async {
      await _withCall((voice, server, agents) async {
        await voice.join();

        agents.clearUser();

        await waitUntil(() => webRtc.isFactoryDisposed);
        expect(webRtc.microphone.isStopped, isTrue);
        await waitUntil(() => server.sfu.hasLeft);
        await voice.leave();
      });
    });

    test('leaves when the call ends for everybody', () async {
      await _withCall((voice, server, agents) async {
        await voice.join();

        server.endCall();

        await waitUntil(() => voice.call.value == null);
        expect(voice.failure.value, isNull);
        expect(voice.agentState.value, VoiceAgentState.idle);
      });
    });

    test('leaves its session open when the call is lost for good, until it is left', () async {
      await _withCallAndRouter((router, attached, server, agents) async {
        final voice = await VoiceSession.start(agents);
        await voice.join();

        await server.sfu.drop(1000);
        await waitUntil(() => voice.agentState.value == VoiceAgentState.idle);
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(voice.call.value, isNull);
        expect(voice.failure.value, isA<CallFailedException>());
        expect(voice.session.isConnected.value, isTrue);
        expect(router.commands, isEmpty);

        await voice.leave();
        expect(router.commands.single['type'], 'close');
        await attached.leave();
      });
    });

    test('is left for a call with another agent, and says so', () async {
      await _withCallAndRouter((router, voice, server, agents) async {
        await voice.join();
        router.sessionOverride = _voiceSessionJson(callId: 'call-2');
        final other = await VoiceSession.attach(agents, 'voice-2');

        await other.join();

        expect(server.sfuJoins, hasLength(2));
        await waitUntil(() => server.sfuJoins.first.hasLeft);
        expect(voice.call.value, isNull);
        expect(voice.failure.value, isA<CallFailedException>());
        expect(other.call.value?.callId, 'call-2');
        expect(other.failure.value, isNull);
        await other.leave();
      });
    });

    test('goes on when this device joins the same call again', () async {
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

  group('The camera of a call', () {
    late FakeCamera camera;
    final asked = DateTime(2026, 12, 23, 12);

    setUp(() {
      FakeWebRtcEngine.register();
      camera = FakeCamera(CallCamera.channel);
    });

    /// The pictures the agent gets for a question at [asked], by id.
    Future<List<int>?> look(VoiceSession voice, int limit) async {
      final pictures = await voice.session.camera?.call(asked, limit);
      return pictures?.map((it) => it.jpeg.single).toList();
    }

    test('is on once the call is joined with it, and off once the call is left', () async {
      await _withCall((voice, server, agents) async {
        await voice.join(camera: true);
        await waitUntil(() => voice.isCameraEnabled.value);
        expect(camera.starts, ['back']);
        expect(voice.failure.value, isNull);

        await voice.leave();

        expect(camera.isOn, isFalse);
        expect(voice.session.camera, isNull);
      });
    });

    test('goes off when the call ends for everybody', () async {
      await _withCall((voice, server, agents) async {
        await voice.join();
        await voice.setCameraEnabled(true);
        expect(camera.isOn, isTrue);

        server.endCall();
        await waitUntil(() => voice.call.value == null);

        expect(camera.isOn, isFalse);
        expect(voice.isCameraEnabled.value, isFalse);
      });
    });

    test('shows the agent what it saw when the question was asked', () async {
      await _withCall((voice, server, agents) async {
        await voice.join();
        expect(await look(voice, 2), isNull);
        await voice.setCameraEnabled(true);
        expect(await look(voice, 2), isEmpty);
        for (var i = 0; i < 10; i++) {
          // From 3 s before the question to 6 s after it, a second apart.
          await camera.show(i, asked.add(Duration(seconds: i - 3)));
        }

        // The clocks may be 2 s apart, so 5 is the last from then. The first two are forgotten.
        expect(await look(voice, 2), [4, 5]);
        expect(await look(voice, 8), [2, 3, 4, 5]);

        await voice.setCameraEnabled(false);
        await voice.setCameraEnabled(true);
        expect(await look(voice, 8), isEmpty, reason: 'what a camera turned off showed is gone');
        await camera.show(20, asked.subtract(const Duration(seconds: 6)));
        expect(await look(voice, 8), isEmpty, reason: 'it is too old');
        await voice.leave();
      });
    });

    test('changes lens, also while it is off', () async {
      await _withCall((voice, server, agents) async {
        await voice.join();
        await voice.switchCamera();
        expect(voice.cameraFacing.value, CameraFacing.front);
        expect(camera.starts, isEmpty);

        await voice.setCameraEnabled(true);
        await voice.switchCamera();

        expect(camera.starts, ['front', 'back']);
        expect(voice.cameraFacing.value, CameraFacing.back);
        expect(voice.isCameraEnabled.value, isTrue);
        await voice.leave();
      });
    });

    test('stays off when it is turned off while it is coming on', () async {
      await _withCall((voice, server, agents) async {
        await voice.join();
        camera.gate = Completer();
        final starting = voice.setCameraEnabled(true);
        final again = voice.setCameraEnabled(true);
        await voice.setCameraEnabled(false);
        camera.gate!.complete();
        await Future.wait([starting, again]);

        expect(camera.starts, hasLength(1));
        expect(camera.isOn, isFalse);
        expect(voice.isCameraEnabled.value, isFalse);
        await voice.leave();
      });
    });

    test('that cannot be had says why, and the call goes on', () async {
      await _withCall((voice, server, agents) async {
        await voice.join();
        camera.refusal = 'no-permission';
        await voice.setCameraEnabled(true);
        expect(voice.isCameraEnabled.value, isFalse);
        expect(voice.cameraFailure.value, isA<CallFailedException>());

        camera.refusal = 'undeclared';
        await voice.setCameraEnabled(true);
        expect(voice.cameraFailure.value, isA<ConfigurationException>());

        camera.refusal = null;
        await voice.setCameraEnabled(true);
        expect(voice.isCameraEnabled.value, isTrue);
        expect(voice.cameraFailure.value, isNull);
        await camera.end('in-use');
        expect(voice.isCameraEnabled.value, isFalse);
        expect(voice.session.camera, isNull);
        expect(voice.cameraFailure.value, isA<CallFailedException>());
        expect(voice.call.value, isNotNull);
        expect(voice.failure.value, isNull, reason: 'nothing is wrong with the call');

        await voice.leave();
        expect(voice.cameraFailure.value, isNull);
      });
    });

    test('goes off with the app, which is no failure', () async {
      await _withCall((voice, server, agents) async {
        Future<void> move(List<AppLifecycleState> states) {
          states.forEach(TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged);
          return pumpEventQueue();
        }

        await voice.join();
        await voice.setCameraEnabled(true);

        await move(const [.inactive, .hidden, .paused]);
        expect(camera.isOn, isFalse);
        expect(voice.isCameraEnabled.value, isFalse);
        expect(voice.failure.value, isNull);

        await voice.setCameraEnabled(true);
        expect(camera.starts, hasLength(1), reason: 'the app is in the background');

        await move(const [.hidden, .inactive, .resumed]);
        expect(voice.isCameraEnabled.value, isFalse);
        await voice.leave();
      });
    });

    testWidgets('is drawn by a preview made from its session, while it is on', (tester) async {
      await tester.runAsync(
        () => _withCall((voice, server, agents) async {
          await voice.join();
          await tester.pumpWidget(
            MaterialApp(
              home: VoiceCameraPreview.fromSession(voice, placeholder: const Text('Camera off')),
            ),
          );
          expect(find.text('Camera off'), findsOneWidget);

          await voice.setCameraEnabled(true);
          await tester.pump(Duration.zero);
          await tester.pump();
          expect(find.byType(Texture), findsOneWidget);
          expect(find.text('Camera off'), findsNothing);

          await voice.setCameraEnabled(false);
          await tester.pump(Duration.zero);
          await tester.pump();
          expect(find.byType(Texture), findsNothing);
          expect(find.text('Camera off'), findsOneWidget);
        }),
      );
    });

    testWidgets('changes lens from the button of a preview made from its session', (tester) async {
      await tester.runAsync(
        () => _withCall((voice, server, agents) async {
          await voice.join();
          await voice.setCameraEnabled(true);
          await tester.pumpWidget(MaterialApp(home: VoiceCameraPreview.fromSession(voice)));

          await tester.tap(find.byTooltip('Switch camera'));
          await waitUntil(() => camera.starts.length == 2);

          expect(camera.starts, ['back', 'front']);
        }),
      );
    });

    test('is not there on other platforms, which it says', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await _withCall((voice, server, agents) async {
        await voice.join();
        await voice.setCameraEnabled(true);

        expect(voice.cameraFailure.value, isA<ConfigurationException>());
        expect(camera.starts, isEmpty);
        await voice.leave();
      });
    });
  });
}
