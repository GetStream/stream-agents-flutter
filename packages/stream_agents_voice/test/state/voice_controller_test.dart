// The package's own hooks in stream_agents_core and stream_agents_ui.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/internal.dart' show voiceActivity;
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_agents_voice/src/rtc/rtc.dart';
import 'package:stream_agents_voice/src/state/state.dart';

import '../support/fake_call.dart';
import '../support/fake_call_server.dart';
import '../support/fake_router.dart';
import '../support/fake_webrtc.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  group('VoiceController', () {
    late VoiceTestRouter router;
    late StreamAgents agents;

    setUp(() async {
      router = await VoiceTestRouter.start();
      agents = StreamAgents(url: router.url, customerId: 'acme')
        ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
    });

    tearDown(() async {
      agents.close();
      await router.close();
    });

    /// A client whose calls this device joins, with nobody else heard on them.
    Future<StreamAgents> onCalls({Future<void>? leaving}) async {
      final keyed = StreamAgents(url: router.url, customerId: 'acme', apiKey: 'key')
        ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
      addTearDown(keyed.close);
      await joinFakeCalls(keyed, leaving: leaving);
      return keyed;
    }

    test('a voice session of its own starts, hangs up and captures open/start errors into '
        'failure', () async {
      // Open/start router errors are captured into unified failure without throwing.
      router.failCreate = true;
      final failing = VoiceController.create(() => VoiceSession.start(agents));
      addTearDown(failing.dispose);

      await failing.start();

      expect(failing.isStarting.value, isFalse);
      expect(failing.failure.value, isA<RouterException>());
      expect(failing.presence.value, const VoicePresence(agentState: VoiceAgentState.idle));

      router.failCreate = false;

      // A start preserves pre-start mute, captures join config failure, and a hang-up closes.
      final mutes = <bool>[];
      final controller = VoiceController.create(() async {
        final voice = await VoiceSession.start(agents, agent: 'voice-agent');
        voice.isMuted.listen(mutes.add);
        return voice;
      });
      addTearDown(controller.dispose);

      expect(controller.presence.value, const VoicePresence(agentState: VoiceAgentState.idle));
      expect(controller.isStarting.value, isFalse);
      expect(controller.isJoined.value, isFalse);

      await controller.setMuted(true);
      expect(controller.isMuted.value, isTrue);

      await controller.start();

      expect(router.createdBodies.single['agent'], 'voice-agent');
      expect(router.createdBodies.single['start_voice'], isTrue);
      expect(controller.isStarting.value, isFalse);
      expect(controller.voiceSession, isNotNull);
      expect(mutes, contains(isTrue));
      expect(controller.failure.value, isA<ConfigurationException>());

      // Hanging up closes the session the voice session started, and resets state.
      await controller.hangUp();
      await waitUntil(() => router.commands.any((c) => c['type'] == 'close'));

      expect(controller.isMuted.value, isFalse);
      expect(controller.voiceSession, isNull);
      expect(controller.failure.value, isNull);
      expect(controller.presence.value, const VoicePresence(agentState: VoiceAgentState.idle));

      // Disposing an active controller tears down its session automatically.
      final active = VoiceController.create(() => VoiceSession.start(agents));
      await active.start();
      active.dispose();
      await waitUntil(() => router.commands.where((c) => c['type'] == 'close').length >= 2);
    });

    test(
      'attached session serializes hang-up before subsequent start and end() closes chat',
      () async {
        final chat = await agents.chat();
        final controller = VoiceController.attached(openSession: () async => chat);
        addTearDown(controller.dispose);

        await controller.start();
        expect(router.voiceStartedIds, ['s1']);

        // Hold stopVoice behind a gate, hang up, and immediately call start again.
        final gate = router.stopVoiceGate = Completer<void>();
        final leaving = controller.hangUp();
        final restarting = controller.start();
        await pumpEventQueue();

        // Second startVoice must NOT fire until the in-flight hang-up completes.
        expect(router.voiceStartedIds, hasLength(1));

        gate.complete();
        await Future.wait([leaving, restarting]);
        router.stopVoiceGate = null;

        expect(router.voiceStoppedIds, ['s1']);
        expect(router.voiceStartedIds, ['s1', 's1']);
        // Leaving kept the underlying chat session connected.
        expect(chat.isConnected.value, isTrue);

        // Calling end() on an attached controller closes the underlying chat session.
        await controller.end();
        await waitUntil(() => router.commands.any((c) => c['type'] == 'close'));
        expect(chat.isConnected.value, isFalse);
      },
    );

    test("ending a chat's call while its session opens puts no agent on the call, and keeps the "
        'session', () async {
      final chat = await agents.chat();
      addTearDown(chat.close);
      final opening = Completer<void>();
      final controller = VoiceController.attached(
        openSession: () async {
          await opening.future;
          return chat;
        },
      );
      addTearDown(controller.dispose);

      final starting = controller.start();
      final ending = controller.end();
      opening.complete();
      await Future.wait([starting, ending]);

      expect(router.voiceStartedIds, isEmpty);
      expect(chat.isConnected.value, isTrue);
      expect(controller.failure.value, isNull);
    });

    test('hanging up a start that waits for an earlier hang-up starts no call', () async {
      final chat = await agents.chat();
      addTearDown(chat.close);
      final controller = VoiceController.attached(openSession: () async => chat);
      addTearDown(controller.dispose);
      await controller.start();

      final hangingUp = controller.hangUp();
      final restarting = controller.start();
      final hangingUpAgain = controller.hangUp();
      await Future.wait([hangingUp, restarting, hangingUpAgain]);

      expect(controller.voiceSession, isNull);
      expect(router.voiceStartedIds, ['s1']);
      expect(chat.isOnCall, isFalse);
    });

    test(
      'starting on a chat whose agent is already on the call does not start voice again',
      () async {
        final chat = await agents.chat();
        await chat.startVoice();
        final controller = VoiceController.attached(openSession: () async => chat);
        addTearDown(controller.dispose);

        await controller.start();

        expect(router.voiceStartedIds, ['s1']);
      },
    );

    test('a chat can go on its call again after the call ended', () async {
      FakeWebRtcEngine.register();
      final server = await FakeCallServer.start();
      addTearDown(server.close);
      final keyed = StreamAgents(url: router.url, customerId: 'acme', apiKey: 'key')
        ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
      addTearDown(keyed.close);
      keyed.backend
        ..videoUrl = server.url
        ..videoHintUrl = server.url.replace(path: '/hint');
      final chat = await keyed.chat();
      final controller = VoiceController.attached(openSession: () async => chat);
      addTearDown(controller.dispose);
      await controller.start();
      await waitUntil(() => controller.isJoined.value);

      server.endCall();
      await waitUntil(() => !controller.isJoined.value);
      await controller.start();

      await waitUntil(() => controller.isJoined.value);
      expect(controller.failure.value, isNull);
      await controller.hangUp();
      await chat.detach();
    });

    test('a start after a call lost for good ends its session and starts another', () async {
      FakeWebRtcEngine.register();
      final server = await FakeCallServer.start();
      addTearDown(server.close);
      final keyed = StreamAgents(url: router.url, customerId: 'acme', apiKey: 'key')
        ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
      addTearDown(keyed.close);
      keyed.backend
        ..videoUrl = server.url
        ..videoHintUrl = server.url.replace(path: '/hint');
      final controller = VoiceController.create(() => VoiceSession.start(keyed));
      addTearDown(controller.dispose);
      await controller.start();
      await waitUntil(() => controller.isJoined.value);
      final lost = controller.voiceSession!.session;

      await server.sfu.drop(1000);
      await waitUntil(() => !controller.isJoined.value);
      expect(controller.failure.value, isA<CallFailedException>());
      await controller.start();

      await waitUntil(() => controller.isJoined.value);
      expect(lost.hasStopped, isTrue);
      expect(controller.voiceSession!.session.id, isNot(lost.id));
      expect(router.commands.single['type'], 'close');
      await controller.hangUp();
    });

    test('create makes a voice session each time a call starts', () async {
      var made = 0;
      final controller = VoiceController.create(() {
        made += 1;
        return VoiceSession.start(agents);
      });
      addTearDown(controller.dispose);

      await Future.wait([controller.start(), controller.start()]);
      expect(made, 1);
      expect(controller.voiceSession, isNotNull);

      await controller.hangUp();
      await controller.start();
      expect(made, 2);
    });

    test('hanging up while the voice session is made leaves it once it is', () async {
      final gate = Completer<void>();
      final controller = VoiceController.create(() async {
        await gate.future;
        return VoiceSession.start(agents);
      });
      addTearDown(controller.dispose);

      final starting = controller.start();
      final hangingUp = controller.hangUp();
      gate.complete();
      await Future.wait([starting, hangingUp]);

      expect(controller.voiceSession, isNull);
      expect(controller.isStarting.value, isFalse);
      await waitUntil(() => router.commands.any((c) => c['type'] == 'close'));
    });

    test('a start after hanging up one still under way starts a call', () async {
      final sessions = <Completer<VoiceSession>>[];
      final controller = VoiceController.create(() {
        sessions.add(Completer<VoiceSession>());
        return sessions.last.future;
      });
      addTearDown(controller.dispose);

      final overtaken = controller.start();
      final hangingUp = controller.hangUp();
      final starting = controller.start();
      sessions.single.complete(await VoiceSession.start(agents));
      await waitUntil(() => sessions.length == 2);
      final second = await VoiceSession.start(agents);
      sessions.last.complete(second);
      await Future.wait([overtaken, hangingUp, starting]);

      expect(controller.voiceSession, same(second));
    });

    test('hanging up lets go of a voice session made with VoiceSession.attach, and end closes its '
        'session', () async {
      final controller = VoiceController.create(() => VoiceSession.attach(agents, 'voice-1'));
      addTearDown(controller.dispose);

      await controller.start();
      await controller.hangUp();
      await waitUntil(() => router.sockets.single.closeCode != null);
      expect(router.commands, isEmpty);

      await controller.start();
      await controller.end();
      await waitUntil(() => router.commands.any((c) => c['type'] == 'close'));
    });

    test('a start after a call that failed leaves its voice session, then makes another', () async {
      final closedWhenMade = <int>[];
      final controller = VoiceController.create(() {
        closedWhenMade.add(router.commands.where((c) => c['type'] == 'close').length);
        return VoiceSession.start(agents);
      });
      addTearDown(controller.dispose);

      // With no Stream key the call cannot be joined.
      await controller.start();
      expect(controller.failure.value, isA<ConfigurationException>());
      final failed = controller.voiceSession;

      await controller.start();

      expect(closedWhenMade, [0, 1]);
      expect(controller.voiceSession, isNot(same(failed)));
    });

    test('a start after a call that failed on a chat does not start voice again', () async {
      final chat = await agents.chat();
      addTearDown(chat.close);
      final controller = VoiceController.attached(openSession: () async => chat);
      addTearDown(controller.dispose);

      await controller.start();
      expect(controller.failure.value, isA<ConfigurationException>());
      final failed = controller.voiceSession;

      await controller.start();

      expect(controller.voiceSession, isNot(same(failed)));
      expect(router.voiceStartedIds, ['s1']);
      expect(router.voiceStoppedIds, isEmpty);
      expect(chat.isConnected.value, isTrue);
    });

    test(
      'a start after a call that failed does not wait long for a router that does not answer',
      () async {
        final controller = VoiceController.create(() => VoiceSession.start(agents));
        addTearDown(controller.dispose);
        await controller.start();
        final failed = controller.voiceSession;

        router.ignoreClose = true;
        final watch = Stopwatch()..start();
        await controller.start();
        router.ignoreClose = false;

        expect(controller.voiceSession, isNot(same(failed)));
        expect(watch.elapsed, lessThan(const Duration(seconds: 3)));
      },
    );

    test('a call that fails turns the microphone back on', () async {
      final controller = VoiceController.create(() => VoiceSession.start(agents));
      addTearDown(controller.dispose);

      for (final failCreate in [true, false]) {
        router.failCreate = failCreate;
        await controller.setMuted(true);
        await controller.start();
        expect(controller.failure.value, isNotNull);
        expect(controller.isMuted.value, isFalse);
      }
    });

    test('a bug in createVoiceSession fails to start and is reported', () async {
      final reported = <Object>[];
      final onError = FlutterError.onError;
      FlutterError.onError = (details) => reported.add(details.exception);
      addTearDown(() => FlutterError.onError = onError);
      final controller = VoiceController.create(() async => throw StateError('no agent chosen'));
      addTearDown(controller.dispose);

      await controller.start();

      expect(controller.failure.value, isNotNull);
      expect(reported, [isA<StateError>()]);
    });

    test('a mute set after a call failed holds for the next one', () async {
      var mutes = <bool>[];
      final controller = VoiceController.create(() async {
        final voice = await VoiceSession.start(agents);
        voice.isMuted.listen((mutes = []).add);
        return voice;
      });
      addTearDown(controller.dispose);

      for (final failCreate in [true, false]) {
        router.failCreate = failCreate;
        await controller.start();
        expect(controller.failure.value, isNotNull);
        await controller.setMuted(true);
        expect(controller.isMuted.value, isTrue);

        router.failCreate = false;
        await controller.start();
        expect(mutes, contains(isTrue));
      }
    });

    test('close hangs up, and completes once the call is left', () async {
      final chat = await agents.chat();
      addTearDown(chat.close);
      final controller = VoiceController.attached(openSession: () async => chat);
      addTearDown(controller.dispose);
      await controller.start();

      await controller.close();

      expect(controller.voiceSession, isNull);
      expect(router.voiceStoppedIds, ['s1']);
    });

    test(
      'a call has the microphone while it connects, until it is left or fails to join',
      () async {
        final voice = VoiceController.create(() => VoiceSession.start(agents));
        addTearDown(voice.dispose);
        expect(voiceActivity.value, isFalse);

        final starting = voice.start();
        expect(voiceActivity.value, isTrue);
        await Future.wait([voice.hangUp(), starting]);
        expect(voiceActivity.value, isFalse);

        final failing = voice.start();
        expect(voiceActivity.value, isTrue);
        await failing;
        expect(voice.failure.value, isNotNull);
        expect(voiceActivity.value, isFalse);

        final leaving = voice.hangUp();
        expect(voiceActivity.value, isFalse);
        await leaving;
      },
    );

    test('a call that is on keeps the microphone until it is hung up', () async {
      final agents = await onCalls();
      final voice = VoiceController.create(() => VoiceSession.start(agents));
      addTearDown(voice.dispose);

      await voice.start();
      expect(voice.isJoined.value, isTrue);
      expect(voiceActivity.value, isTrue);
      await pumpEventQueue();
      expect(voiceActivity.value, isTrue);

      final leaving = voice.hangUp();
      expect(voiceActivity.value, isTrue);
      await leaving;
      expect(voiceActivity.value, isFalse);
    });

    test('a call that ends by itself keeps the microphone until it is left', () async {
      final left = Completer<void>();
      final agents = await onCalls(leaving: left.future);
      final voice = VoiceController.create(() => VoiceSession.start(agents));
      addTearDown(voice.dispose);
      await voice.start();

      unawaited(voice.voiceSession!.session.close());
      await waitUntil(() => !voice.isJoined.value);
      expect(voiceActivity.value, isTrue);

      unawaited(voice.hangUp());
      await pumpEventQueue();
      expect(voiceActivity.value, isTrue);

      left.complete();
      await waitUntil(() => !voiceActivity.value);
    });

    test('a call that was left frees the microphone while voice is still being stopped', () async {
      final agents = await onCalls();
      final chat = await agents.chat();
      addTearDown(chat.close);
      final voice = VoiceController.attached(openSession: () async => chat);
      addTearDown(voice.dispose);
      await voice.start();

      final stopping = router.stopVoiceGate = Completer<void>();
      final hangingUp = voice.hangUp();
      await waitUntil(() => !voiceActivity.value);
      expect(router.voiceStoppedIds, isEmpty);

      stopping.complete();
      await hangingUp;
    });

    test('a call hung up by whoever is told that it joined is over', () async {
      final agents = await onCalls();
      final voice = VoiceController.create(() => VoiceSession.start(agents));
      addTearDown(voice.dispose);
      voice.isJoined.addListener(() {
        if (voice.isJoined.value) unawaited(voice.hangUp());
      });

      await voice.start();
      await pumpEventQueue();

      expect(voice.isJoined.value, isFalse);
      expect(voice.callStartedAt.value, isNull);
      expect(voice.presence.value.agentState, VoiceAgentState.idle);
    });

    test('a call cancelled before it had the microphone leaves it to dictation at once', () async {
      final socket = router.socketGate = Completer<void>();
      final voice = VoiceController.create(() => VoiceSession.start(agents));
      addTearDown(voice.dispose);

      final starting = voice.start();
      expect(voiceActivity.value, isTrue);
      final leaving = voice.hangUp();
      expect(voiceActivity.value, isFalse);

      socket.complete();
      await Future.wait([starting, leaving]);
    });

    test('a chat records each of its calls once, by how it ended', () async {
      final session = AgentSessionController.create(createSession: agents.chat);
      addTearDown(() async {
        await session.close();
        session.dispose();
      });
      List<VoiceCallOutcome> outcomes() => [
        for (final call in session.voiceCalls.value) call.outcome,
      ];

      // The conversation's session can't open.
      router.failCreate = true;
      await session.voice.start();
      expect(outcomes(), [VoiceCallOutcome.failed]);
      router.failCreate = false;

      // Hung up while it connects.
      final starting = session.voice.start();
      await Future.wait([session.voice.hangUp(), starting]);
      expect(outcomes(), [VoiceCallOutcome.failed, VoiceCallOutcome.cancelled]);

      // Each try is a call of its own, and leaving one that failed adds none.
      await session.voice.start();
      await session.voice.start();
      await session.voice.hangUp();
      expect(outcomes(), [
        VoiceCallOutcome.failed,
        VoiceCallOutcome.cancelled,
        VoiceCallOutcome.failed,
        VoiceCallOutcome.failed,
      ]);
      expect(session.voiceCalls.value.map((call) => call.duration), everyElement(isNull));
    });

    test('a chat records how long a call that was joined lasted, however it ends', () async {
      joinFakeCalls(agents, userId: 'ada');
      final session = AgentSessionController.create(createSession: agents.chat);
      addTearDown(() async {
        await session.close();
        session.dispose();
      });

      await session.voice.start();
      await session.voice.hangUp();
      expect(session.voiceCalls.value.single.outcome, VoiceCallOutcome.ended);
      expect(session.voiceCalls.value.single.duration, isNotNull);

      // The session ends, which takes the call with it.
      await session.voice.start();
      await session.session!.close();
      await waitUntil(() => !session.voice.isJoined.value);
      await session.voice.hangUp();
      expect(session.voiceCalls.value.map((call) => call.outcome), [
        VoiceCallOutcome.ended,
        VoiceCallOutcome.ended,
      ]);
    });

    test('muting a call that is left while it starts does not mute the next one', () async {
      final chat = await agents.chat();
      final controller = VoiceController.attached(openSession: () async => chat);
      addTearDown(controller.dispose);

      final gate = router.startVoiceGate = Completer<void>();
      final starting = controller.start();
      await waitUntil(() => router.arrived.contains('POST /v1/agents/sessions/s1/voice'));
      await controller.setMuted(true);
      final leaving = controller.hangUp();
      gate.complete();
      router.startVoiceGate = null;
      await Future.wait([starting, leaving]);

      await controller.start();
      expect(controller.voiceSession, isNotNull);
      expect(controller.isMuted.value, isFalse);
    });

    test('leaving a call that did not open forgets its failure and its mute', () async {
      router.failCreate = true;
      final controller = VoiceController.create(() => VoiceSession.start(agents));
      addTearDown(controller.dispose);
      await controller.start();
      await controller.setMuted(true);
      await controller.hangUp();
      expect(controller.failure.value, isNull);

      router.failCreate = false;
      await controller.start();
      expect(controller.voiceSession, isNotNull);
      expect(controller.isMuted.value, isFalse);
    });

    test('leaving after voice stopped on another device does not stop voice again', () async {
      final chat = await agents.chat();
      final controller = VoiceController.attached(openSession: () async => chat);
      addTearDown(controller.dispose);
      await controller.start();
      await waitUntil(() => router.sockets.isNotEmpty);

      // Stopping it again would end a call started since on that device.
      router.latestSocket.send({'type': 'joined', 'at': '2026-12-04T10:00:00Z', 'on_call': false});
      await waitUntil(() => !chat.isOnCall);
      await controller.hangUp();

      expect(router.voiceStoppedIds, isEmpty);
      expect(chat.isConnected.value, isTrue);
    });

    test(
      'maps AgentEventKind.error to ReportedException and auto-clears on heard/responding/spoke',
      () async {
        // With `customerId`, router HTTP/WS calls do not invoke `token`, so `token` is first
        // invoked by `VoiceSession.join()` — holding it keeps `voice.failure` null while bound.
        final videoTokenGate = Completer<String>();
        final keyed = StreamAgents(url: router.url, customerId: 'acme', apiKey: 'stream-key')
          ..setUser(const StreamUser(id: 'ada'), token: () => videoTokenGate.future);
        addTearDown(keyed.close);

        final chat = await keyed.chat();
        addTearDown(chat.close);

        final controller = VoiceController.attached(openSession: () async => chat);
        addTearDown(controller.dispose);

        final starting = controller.start();
        await waitUntil(() => controller.voiceSession != null);
        expect(controller.failure.value, isNull);

        // Agent error event maps to ReportedException.
        router.latestSocket.send({
          'type': 'error',
          'code': 'rate_limited',
          'error_type': 'rate_limited',
          'doc_url': 'https://getstream.io/agents/docs/api/errors/#rate_limited',
          'context': 'llm',
          'error': 'model overloaded',
        });
        await waitUntil(() => controller.failure.value is ReportedException);
        final reported = controller.failure.value! as ReportedException;
        expect(reported.code, 'rate_limited');
        expect(reported.type, 'rate_limited');
        expect(reported.docUrl, 'https://getstream.io/agents/docs/api/errors/#rate_limited');
        expect(reported.context, 'llm');
        expect(reported.message, 'model overloaded');

        // `heard` clears the agent error.
        router.latestSocket.send({'type': 'heard', 'text': 'hello'});
        await waitUntil(() => controller.failure.value == null);

        // Another error cleared by `responding`.
        router.latestSocket.send({'type': 'error', 'context': 'stt', 'error': 'stt failed'});
        await waitUntil(() => controller.failure.value is ReportedException);
        router.latestSocket.send({'type': 'responding', 'turn_id': 't-clear'});
        await waitUntil(() => controller.failure.value == null);

        // Another error cleared by `spoke`.
        router.latestSocket.send({'type': 'error', 'context': 'tts', 'error': 'tts failed'});
        await waitUntil(() => controller.failure.value is ReportedException);
        router.latestSocket.send({'type': 'spoke', 'turn_id': 't-clear'});
        await waitUntil(() => controller.failure.value == null);

        await controller.hangUp();
        videoTokenGate.completeError(const HttpException('cancelled'));
        await starting;
      },
    );

    test(
      'tracks post-voice liveUITurn and handles tool approvals (allowed, declined, failed)',
      () async {
        final tool = AgentTool(
          name: 'book_flight',
          description: 'Book a flight',
          approval: const ToolApproval('Book flight?'),
          run: (_) => 'booked',
        );
        final chat = await agents.chat(tools: [tool]);
        addTearDown(chat.close);

        // Emit a UI turn and a tool call BEFORE voice starts.
        router.latestSocket
          ..send({'type': 'responding', 'turn_id': 'pre-voice-turn'})
          ..send({
            'type': 'tool_call.started',
            'turn_id': 'pre-voice-turn',
            'tool_call_id': 'pre-voice-call',
            'tool': 'lookup_order',
            'status': 'in_progress',
          })
          ..send({
            'type': 'ui_completed',
            'turn_id': 'pre-voice-turn',
            'format': 'openui',
            'content': 'root = Card("Before")',
          });
        await waitUntil(() => chat.turns.any((t) => t.id == 'pre-voice-turn' && t.ui != null));

        final controller = VoiceController.attached(openSession: () async => chat);
        addTearDown(controller.dispose);

        await controller.start();
        expect(controller.liveUITurn.value, isNull);
        // The chat's call before the call is not the call's.
        expect(controller.toolCalls.value, isEmpty);

        // Emit a new UI turn AFTER voice started.
        router.latestSocket
          ..send({'type': 'responding', 'turn_id': 'voice-turn-1'})
          ..send({
            'type': 'ui_completed',
            'turn_id': 'voice-turn-1',
            'format': 'openui',
            'content': 'root = Card("During voice")',
          });
        await waitUntil(() => controller.liveUITurn.value?.id == 'voice-turn-1');
        router.latestSocket.send({
          'type': 'tool_call.started',
          'turn_id': 'voice-turn-1',
          'tool_call_id': 'voice-call',
          'tool': 'get_weather',
          'status': 'in_progress',
        });
        await waitUntil(() => controller.toolCalls.value.isNotEmpty);
        expect(controller.toolCalls.value.map((call) => call.id), ['voice-call']);
        expect(controller.liveUITurn.value?.ui?.content, 'root = Card("During voice")');

        // First approval request -> approve.
        router.latestSocket.send({
          'type': 'tool_call',
          'id': 'call-approve',
          'name': 'book_flight',
          'arguments': '{}',
          'run': true,
        });
        await waitUntil(() => controller.pendingApproval.value?.id == 'call-approve');
        expect(controller.approvalState.value, const AIToolApprovalIdle());

        await controller.decideTool('call-approve', allowed: true);
        await waitUntil(
          () => router.commands.any(
            (c) =>
                c['type'] == 'tool_approval' &&
                c['tool_call_id'] == 'call-approve' &&
                c['allowed'] == true,
          ),
        );
        expect(controller.pendingApproval.value, isNull);
        expect(controller.approvalState.value, const AIToolApprovalIdle());

        // Second approval request -> decline with summary.
        router.latestSocket.send({
          'type': 'tool_call',
          'id': 'call-decline',
          'name': 'book_flight',
          'arguments': '{}',
          'run': true,
        });
        await waitUntil(() => controller.pendingApproval.value?.id == 'call-decline');

        await controller.decideTool('call-decline', allowed: false, summary: 'Too expensive');
        await waitUntil(
          () => router.commands.any(
            (c) =>
                c['type'] == 'tool_approval' &&
                c['tool_call_id'] == 'call-decline' &&
                c['allowed'] == false &&
                c['summary'] == 'Too expensive',
          ),
        );
        expect(controller.pendingApproval.value, isNull);

        // Third approval request while socket is dropped -> AIToolApprovalFailed.
        router.latestSocket.send({
          'type': 'tool_call',
          'id': 'call-fail',
          'name': 'book_flight',
          'arguments': '{}',
          'run': true,
        });
        await waitUntil(() => controller.pendingApproval.value?.id == 'call-fail');

        router.socketGate = Completer<void>();
        await router.latestSocket.drop();
        await waitUntil(() => !chat.isConnected.value);

        await controller.decideTool('call-fail', allowed: true);
        final failed = isA<AIToolApprovalFailed>().having(
          (s) => s.decision,
          'decision',
          AIToolApprovalDecision.allowed,
        );
        expect(controller.approvalStateOf('call-fail'), failed);
        expect(controller.approvalState.value, failed);

        router.socketGate!.complete();
        expect(controller.toolCalls.value, isNotEmpty);
        await controller.hangUp();
        expect(controller.liveUITurn.value, isNull);
        expect(controller.toolCalls.value, isEmpty);
      },
    );

    test("a tool's question the agent asks on the call is asked aloud until it is answered, and a "
        "connector's is not", () async {
      final chat = await agents.chat(
        tools: [
          AgentTool(
            name: 'add_reminder',
            description: 'Add a reminder',
            approval: const ToolApproval('Add this reminder?'),
            run: (_) => 'added',
          ),
        ],
      );
      addTearDown(chat.close);
      final controller = VoiceController.attached(openSession: () async => chat);
      addTearDown(controller.dispose);
      await controller.start();

      Map<String, Object?> call(String id, String tool, String type, String status) => {
        'type': 'tool_call.$type',
        'turn_id': 't1',
        'tool_call_id': id,
        'tool': tool,
        'status': status,
        'progress': status == 'waiting' ? 'Add this reminder?' : '',
      };
      router.latestSocket
        ..send({'type': 'responding', 'turn_id': 't1'})
        ..send(call('c1', 'add_reminder', 'started', 'waiting'))
        ..send(call('c2', 'create_issue', 'started', 'waiting'));
      await waitUntil(() => controller.toolCalls.value.length == 2);
      expect(controller.toolCalls.value.map((call) => call.isAskedAloud), [true, false]);

      router.latestSocket.send(call('c1', 'add_reminder', 'progress', 'in_progress'));
      await waitUntil(() => controller.toolCalls.value.first.status == AIToolCallStatus.running);
      expect(controller.toolCalls.value.first.isAskedAloud, isFalse);
    });

    group('hasWaitingInChat', () {
      late AgentSession chat;
      late VoiceController voice;

      /// Has the chat receive [events] from the router.
      Future<void> receive(List<Map<String, Object?>> events) async {
        const last = AgentEventKind('the_last');
        final received = chat.events().firstWhere((event) => event.kind == last);
        [
          ...events,
          {'type': last},
        ].forEach(router.latestSocket.send);
        await received;
        await pumpEventQueue();
      }

      Map<String, Object?> responding(String turn) => {'type': 'responding', 'turn_id': turn};

      Map<String, Object?> ui(String turn) => {
        'type': 'ui_completed',
        'turn_id': turn,
        'format': 'openui',
        'content': 'root = Card("Trips")',
      };

      Map<String, Object?> toolCall(String id, {String tool = 'create_issue', String? status}) => {
        'type': status == null ? 'tool_call.started' : 'tool_call.progress',
        'turn_id': 'reply',
        'tool_call_id': id,
        'tool': tool,
        'status': status ?? 'waiting',
      };

      /// Puts the person on a call of a chat that has UI from before it.
      setUp(() async {
        joinFakeCalls(agents, userId: 'ada');
        chat = await agents.chat(
          tools: [
            AgentTool(
              name: 'add_reminder',
              description: 'Add a reminder',
              approval: const ToolApproval('Add this reminder?'),
              run: (_) => 'added',
            ),
          ],
        );
        await receive([responding('before'), ui('before')]);
        voice = VoiceController.attached(openSession: () async => chat);
        await voice.start();
      });

      tearDown(() async {
        voice.dispose();
        await chat.close();
      });

      test('UI waits from its first piece until the person says something', () async {
        expect(voice.hasWaitingInChat.value, isFalse, reason: 'the UI from before the call');

        await receive([
          responding('reply'),
          {
            'type': 'ui_delta',
            'turn_id': 'reply',
            'format': 'openui',
            'delta': 'root = Card("Trips")\n',
          },
        ]);
        expect(voice.hasWaitingInChat.value, isTrue);

        await receive([
          {'type': 'interrupted', 'turn_id': 'reply'},
        ]);
        expect(voice.hasWaitingInChat.value, isTrue);

        await receive([
          {'type': 'heard', 'text': 'The first one'},
        ]);
        expect(voice.hasWaitingInChat.value, isFalse);
      });

      test('what the person types in the chat answers what waits there', () async {
        await receive([responding('reply'), ui('reply')]);
        expect(voice.hasWaitingInChat.value, isTrue);

        await chat.responses.create('The first one');
        expect(voice.hasWaitingInChat.value, isFalse);
      });

      test('a tool waits for approval in the chat, unless the call asks for it', () async {
        await receive([
          responding('reply'),
          toolCall('asked', tool: 'add_reminder'),
          {
            'type': 'tool_call',
            'id': 'asked',
            'name': 'add_reminder',
            'arguments': '{}',
            'run': true,
          },
        ]);
        expect(voice.pendingApproval.value?.id, 'asked');
        expect(voice.hasWaitingInChat.value, isFalse);
        await voice.decideTool('asked', allowed: true);
        await pumpEventQueue();
        expect(voice.hasWaitingInChat.value, isFalse);

        await receive([toolCall('waits')]);
        expect(voice.hasWaitingInChat.value, isTrue);
        await receive([toolCall('waits', status: 'in_progress')]);
        expect(voice.hasWaitingInChat.value, isFalse);
      });

      test('once the chat was opened, only something new waits there', () async {
        await receive([responding('reply'), ui('reply'), toolCall('first')]);
        voice.chatOpened();
        expect(voice.hasWaitingInChat.value, isFalse);

        await receive([
          {'type': 'response_delta', 'turn_id': 'reply', 'text': 'Have a look.'},
        ]);
        expect(chat.turns.last.text, 'Have a look.');
        expect(voice.hasWaitingInChat.value, isFalse);

        await receive([toolCall('second')]);
        expect(voice.hasWaitingInChat.value, isTrue);
      });

      test('something waits on after the call ends by itself, until the person leaves it or starts '
          'another', () async {
        await receive([responding('first'), ui('first')]);
        await voice.hangUp();
        expect(voice.hasWaitingInChat.value, isFalse);

        await voice.start();
        await receive([responding('second'), ui('second')]);
        await chat.close();
        await waitUntil(() => !voice.isJoined.value);
        expect(voice.hasWaitingInChat.value, isTrue);

        final starting = voice.start();
        expect(voice.hasWaitingInChat.value, isFalse);
        await starting;
      });
    });

    test(
      'VoiceController.preview updates state and approvals interactively with zero network I/O',
      () async {
        final initial = VoiceController.preview(
          isJoined: true,
          caption: const VoiceCaption(text: 'Hello from preview', isUser: false),
          isMuted: true,
          failure: const TransportException('offline'),
        );
        addTearDown(initial.dispose);

        expect(initial.isJoined.value, isTrue);
        expect(initial.presence.value.agentState, VoiceAgentState.speaking);
        expect(initial.caption.value?.text, 'Hello from preview');
        expect(initial.isMuted.value, isTrue);
        expect(initial.failure.value, isA<TransportException>());

        // start() transitions to joined + listening and clears failure.
        await initial.start(camera: true, facing: CameraFacing.front);
        expect(initial.isStarting.value, isFalse);
        expect(initial.isJoined.value, isTrue);
        expect(initial.presence.value.agentState, VoiceAgentState.listening);
        expect(initial.failure.value, isNull);
        expect(initial.isCameraEnabled.value, isTrue);
        expect(initial.cameraFacing.value, CameraFacing.front);

        // Local media controls update directly in memory.
        await initial.toggleMute();
        expect(initial.isMuted.value, isFalse);
        await initial.setMuted(true);
        expect(initial.isMuted.value, isTrue);

        await initial.switchCamera();
        expect(initial.cameraFacing.value, CameraFacing.back);
        await initial.setCameraFacing(CameraFacing.front);
        expect(initial.cameraFacing.value, CameraFacing.front);

        await initial.toggleCamera();
        expect(initial.isCameraEnabled.value, isFalse);
        await initial.setCameraEnabled(true, facing: CameraFacing.back);
        expect(initial.isCameraEnabled.value, isTrue);
        expect(initial.cameraFacing.value, CameraFacing.back);

        await initial.setSpeakerEnabled(false);

        expect(initial.isMuted.value, isTrue);
        expect(initial.callStartedAt.value, isNotNull);

        // hangUp() resets to idle and clears joined/muted/camera/caption state.
        await initial.hangUp();
        expect(initial.isJoined.value, isFalse);
        expect(initial.callStartedAt.value, isNull);
        expect(initial.isMuted.value, isFalse);
        expect(initial.isCameraEnabled.value, isFalse);
        expect(initial.caption.value, isNull);
        expect(initial.presence.value.agentState, VoiceAgentState.idle);

        // end() also resets cleanly after re-starting.
        await initial.start();
        expect(initial.isJoined.value, isTrue);
        await initial.end();
        expect(initial.isJoined.value, isFalse);
        expect(initial.presence.value.agentState, VoiceAgentState.idle);

        // A preview's decideTool clears pendingApproval with zero router commands.
        final approvalTool = AgentTool(
          name: 'send_email',
          description: 'Send email',
          approval: const ToolApproval('Send email?'),
          run: (_) => 'ok',
        );
        final live = AgentSessionController.create(
          createSession: () => agents.chat(options: SessionOptions(tools: [approvalTool])),
        );
        await live.open();
        router.latestSocket.send({
          'type': 'tool_call',
          'id': 'call-approval-preview',
          'name': 'send_email',
          'arguments': '{}',
          'run': true,
        });
        await waitUntil(() => live.pendingApprovals.value.isNotEmpty);
        final request = live.pendingApprovals.value.single;
        final commandsBefore = router.commands.length;

        final voicePreviewApprove = VoiceController.preview(pendingApproval: request);
        addTearDown(voicePreviewApprove.dispose);
        expect(voicePreviewApprove.pendingApproval.value, same(request));
        await voicePreviewApprove.decideTool(request.id, allowed: true);
        expect(voicePreviewApprove.pendingApproval.value, isNull);
        expect(voicePreviewApprove.approvalState.value, const AIToolApprovalIdle());

        final voicePreviewDecline = VoiceController.preview(pendingApproval: request);
        addTearDown(voicePreviewDecline.dispose);
        await voicePreviewDecline.decideTool(request.id, allowed: false, summary: 'Not now');
        expect(voicePreviewDecline.pendingApproval.value, isNull);
        expect(router.commands.length, commandsBefore);

        await live.close();
        live.dispose();
      },
    );

    test(
      'starting voice opens a session made with createSession that had not opened yet',
      () async {
        var made = 0;
        final session = AgentSessionController.create(
          startsImmediately: false,
          createSession: () {
            made += 1;
            return agents.chat();
          },
        );
        addTearDown(session.dispose);
        await pumpEventQueue();
        expect(made, 0);

        await session.voice.start();
        // ignore: deprecated_member_use, the deprecated member is what this covers.
        expect(session.activeSessionId.value, 's1');
        expect(router.voiceStartedIds, ['s1']);

        await session.close();
      },
    );

    test(
      'AgentSessionVoice lazily attaches session.voice, awaits voice.hangUp before close, and disposes '
      'safely during active or starting calls',
      () async {
        // 1. Opening on voice, identity caching, and chat-to-voice handoff.
        final handoff = AgentSessionController.create(
          createSession: agents.chat,
          startsImmediately: false,
        );
        final voice = handoff.voice;
        expect(handoff.voice, same(voice));

        await voice.start();
        expect(handoff.session, isNotNull);
        // ignore: deprecated_member_use, the deprecated member is what this covers.
        expect(handoff.activeSessionId.value, 's1');
        expect(router.voiceStartedIds, ['s1']);
        // ignore: deprecated_member_use, the deprecated member is what this covers.
        expect(handoff.isConnected.value, isTrue);

        // Hanging up calls stopVoice while keeping the chat session open and connected.
        await voice.hangUp();
        expect(router.voiceStoppedIds, ['s1']);
        // ignore: deprecated_member_use, the deprecated member is what this covers.
        expect(handoff.isConnected.value, isTrue);

        // 2. Calling session.close() while voice is active awaits voice.hangUp() BEFORE closing
        //    the AgentSession.
        await voice.start();
        expect(router.voiceStartedIds, ['s1', 's1']);

        final closeOrderGate = router.stopVoiceGate = Completer<void>();
        final closing = handoff.close();
        await waitUntil(
          () => router.arrived.where((r) => r == 'DELETE /v1/agents/sessions/s1/voice').length == 2,
        );
        // AgentSession close command must NOT be sent until stopVoice finishes.
        expect(router.commands.where((c) => c['type'] == 'close'), isEmpty);

        closeOrderGate.complete();
        await closing;
        router.stopVoiceGate = null;

        await waitUntil(() => router.commands.where((c) => c['type'] == 'close').length == 1);
        expect(router.voiceStoppedIds, ['s1', 's1']);
        handoff.dispose();
        // Accessing session.voice after dispose returns the already-created cached instance.
        expect(handoff.voice, same(voice));

        // 3. Accessing session.voice for the first time AFTER session.dispose() throws StateError.
        final untouched = AgentSessionController.create(
          createSession: agents.chat,
          startsImmediately: false,
        );
        untouched.dispose();
        expect(() => untouched.voice, throwsStateError);

        // 4. Direct session.dispose() (without prior session.close()) while voice is active
        //    tears down cleanly without "used after dispose" errors and leaves voice before closing.
        final directDisposeActive = AgentSessionController.create(
          createSession: agents.chat,
          startsImmediately: false,
        );
        await directDisposeActive.voice.start();
        expect(router.voiceStartedIds, contains('s2'));

        final disposeGate = router.stopVoiceGate = Completer<void>();
        directDisposeActive.dispose();
        await waitUntil(() => router.arrived.contains('DELETE /v1/agents/sessions/s2/voice'));
        expect(router.commands.where((c) => c['type'] == 'close').length, 1);

        disposeGate.complete();
        router.stopVoiceGate = null;
        await waitUntil(() => router.voiceStoppedIds.contains('s2'));
        await waitUntil(() => router.commands.where((c) => c['type'] == 'close').length == 2);

        // 5. Direct session.dispose() while voice is still starting (in-flight startVoice)
        //    aborts cleanly without crashing or leaking.
        final directDisposeStarting = AgentSessionController.create(
          createSession: agents.chat,
          startsImmediately: false,
        );
        final startGate = router.startVoiceGate = Completer<void>();
        final starting = directDisposeStarting.voice.start();
        await waitUntil(() => router.arrived.contains('POST /v1/agents/sessions/s3/voice'));

        directDisposeStarting.dispose();
        startGate.complete();
        router.startVoiceGate = null;
        await starting;
        await waitUntil(() => router.voiceStoppedIds.contains('s3'));
        await waitUntil(() => router.commands.where((c) => c['type'] == 'close').length == 3);
        // Cancelling during in-flight startVoice must issue exactly one DELETE /voice.
        expect(router.voiceStoppedIds.where((id) => id == 's3'), hasLength(1));

        // 6. Manual voice.dispose() while active still delays a subsequent session.close() until
        //    voice stop finishes.
        final manualVoiceDispose = AgentSessionController.create(
          createSession: agents.chat,
          startsImmediately: false,
        );
        await manualVoiceDispose.voice.start();
        expect(router.voiceStartedIds, contains('s4'));

        final manualGate = router.stopVoiceGate = Completer<void>();
        manualVoiceDispose.voice.dispose();
        await waitUntil(() => router.arrived.contains('DELETE /v1/agents/sessions/s4/voice'));
        final closingAfterVoiceDispose = manualVoiceDispose.close();
        await pumpEventQueue();
        expect(router.commands.where((c) => c['type'] == 'close').length, 3);

        manualGate.complete();
        router.stopVoiceGate = null;
        await closingAfterVoiceDispose;
        manualVoiceDispose.dispose();
        await waitUntil(() => router.commands.where((c) => c['type'] == 'close').length == 4);

        // 7. Preview session returns a cached preview voice controller and handles close + direct
        //    dispose cleanly without crashing.
        final previewSession = AgentSessionController.preview();
        final previewVoice = previewSession.voice;
        expect(previewSession.voice, same(previewVoice));
        await previewVoice.start();
        expect(previewVoice.isJoined.value, isTrue);
        await previewSession.close();
        expect(previewVoice.isJoined.value, isFalse);
        previewSession.dispose();

        final previewDirectDispose = AgentSessionController.preview();
        await previewDirectDispose.voice.start();
        expect(previewDirectDispose.voice.isJoined.value, isTrue);
        previewDirectDispose.dispose();

        // 8. Closing an idle session whose .voice getter was accessed (never started) succeeds.
        final idleSession = AgentSessionController.create(
          createSession: agents.chat,
          startsImmediately: false,
        );
        expect(idleSession.voice.isJoined.value, isFalse);
        await idleSession.close();
        idleSession.dispose();
      },
    );

    test(
      'standalone direct tools parameter registers tools and merges with SessionOptions',
      () async {
        final saveReminder = AgentTool(
          name: 'save_reminder',
          description: 'Save a reminder.',
          parameters: const {'title': ToolParam.string('Reminder title')},
          run: (args) => 'Saved ${args.string('title')}',
        );
        final fromOptions = AgentTool(name: 'ping', description: 'Ping.', run: (_) => 'pong');

        // ignore: deprecated_member_use_from_same_package
        final controller = VoiceController.standalone(
          agents: agents,
          agent: 'voice-agent',
          tools: [saveReminder],
          options: SessionOptions(incognito: true, tools: [fromOptions]),
        );
        addTearDown(controller.dispose);

        await controller.start();

        final created = router.createdBodies.single;
        expect(created['incognito'], isTrue);
        final declaredTools = created['tools']! as List<Object?>;
        expect(declaredTools.map((tool) => (tool! as Map<String, Object?>)['name']), [
          'ping',
          'save_reminder',
        ]);
      },
    );
  });
}
