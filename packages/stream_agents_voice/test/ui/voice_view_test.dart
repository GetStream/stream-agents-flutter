import 'dart:async';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/internal.dart' show StreamBadgeNotification;
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_agents_voice/src/rtc/rtc.dart';
import 'package:stream_agents_voice/src/state/state.dart';
import 'package:stream_agents_voice/src/ui/ui.dart';
import 'package:stream_agents_voice/src/ui/voice_top_bar.dart';

import '../support/fake_router.dart';

class _CardRenderer extends AIUIRenderer {
  @override
  AIUIFormat get format => AIUIFormat.a2ui;

  @override
  AIUIEngine makeEngine(AIUIHosting host) => _CardEngine(host);
}

class _CardEngine extends AIUIEngine {
  _CardEngine(this.host);

  final AIUIHosting host;
  final _received = <String, AIUIPart>{};

  @override
  void receive(AIUIPart document, String messageId) => _received[messageId] = document;

  @override
  void remove(String messageId) => _received.remove(messageId);

  @override
  Widget? view(AIUIPart document, String messageId) {
    final received = _received[messageId];
    if (received == null) return null;
    return TextButton(
      onPressed: () => host.send(
        AIUIAction(
          messageId: messageId,
          format: received.format,
          name: 'book',
          label: 'Book ${received.content}',
        ),
      ),
      child: Text('Card: ${received.content}'),
    );
  }
}

const _waitingInChat = "I've put something in the chat";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  group('VoiceView', () {
    testWidgets("draws the live reply's UI through its host, and a tap reaches the host's send", (
      tester,
    ) async {
      Turn turn(String format) => Turn(
        id: 'voice-ui-turn',
        speaker: Speaker.agent,
        text: 'Here is your trip.',
        at: DateTime(2026),
        ui: TurnUI(format: format, content: 'Ohrid', isStreaming: false),
        isDone: true,
      );
      final sent = <AIUIAction>[];
      final host = AIUIHost(renderers: [_CardRenderer()], send: (action) async => sent.add(action));
      addTearDown(host.dispose);
      final voice = VoiceController.preview(liveUITurn: turn('a2ui'));
      addTearDown(voice.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceView(voice: voice, ui: host),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Card: Ohrid'), findsOneWidget);
      await tester.tap(find.text('Card: Ohrid'));
      await tester.pump();
      expect(sent, hasLength(1));
      expect(sent.single.messageId, 'voice-ui-turn');
      expect(sent.single.name, 'book');
      expect(sent.single.label, 'Book Ohrid');

      // A format no renderer of the host reads shows no card.
      final openUIVoice = VoiceController.preview(liveUITurn: turn('openui'));
      addTearDown(openUIVoice.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceView(voice: openUIVoice, ui: host),
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('Card:'), findsNothing);
    });

    testWidgets(
      'renders orb/wave styles, default controls, camera placeholder, and isolates caption '
      'rebuilds',
      (tester) async {
        final voice = VoiceController.preview(
          isJoined: true,
          liveUITurn: Turn(
            id: 'voice-ui-turn',
            speaker: Speaker.agent,
            text: 'Here is your flight.',
            at: DateTime(2026),
            ui: const TurnUI(
              format: 'openui',
              content: 'root = Card("Flight")',
              isStreaming: false,
            ),
            isDone: true,
          ),
        );
        addTearDown(voice.dispose);

        // Orb style renders VoiceGlow.
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: VoiceView(voice: voice)),
          ),
        );
        await tester.pump();

        expect(find.byType(VoiceGlow), findsOneWidget);
        expect(find.byType(VoiceWave), findsNothing);
        expect(find.byTooltip('Mute'), findsOneWidget);
        expect(find.byTooltip('Hang up'), findsOneWidget);

        await tester.tap(find.byTooltip('Mute'));
        await tester.pump();
        expect(voice.isMuted.value, isTrue);
        expect(find.byTooltip('Unmute'), findsOneWidget);

        await tester.tap(find.byTooltip('Hang up'));
        await tester.pump();
        expect(voice.isJoined.value, isFalse);

        // Wave style renders VoiceWave; muting isolates caption slot from rebuilding.
        var captionBuilds = 0;
        final joinedVoice = VoiceController.preview(isJoined: true);
        addTearDown(joinedVoice.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VoiceView(
                voice: joinedVoice,
                visual: VoiceVisual.wave,
                captionBuilder: (_, caption) {
                  captionBuilds++;
                  return Text('Cap:${caption?.text ?? ''}');
                },
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(VoiceWave), findsOneWidget);
        expect(find.byType(VoiceGlow), findsNothing);
        expect(captionBuilds, 1);

        await joinedVoice.toggleMute();
        await tester.pump();
        expect(captionBuilds, 1);
        expect(find.byTooltip('Unmute'), findsOneWidget);

        // VoiceCameraPreview renders placeholder (or SizedBox.shrink) when camera is off/unjoined.
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VoiceCameraPreview(
                voice: voice,
                placeholder: const Text('Camera Off Placeholder'),
              ),
            ),
          ),
        );
        expect(find.text('Camera Off Placeholder'), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: VoiceCameraPreview(voice: voice)),
          ),
        );
        expect(find.text('Camera Off Placeholder'), findsNothing);
        expect(find.byType(ClipRRect), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'supports slot overrides for visualizer, caption, controls, camera, and error retry',
      (tester) async {
        late VoiceTestRouter router;
        late StreamAgents agents;
        late VoiceController voice;

        await tester.runAsync(() async {
          router = await VoiceTestRouter.start()
            ..failCreate = true;
          agents = StreamAgents(url: router.url, customerId: 'acme')
            ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
          voice = VoiceController.create(() => VoiceSession.start(agents));
          await voice.start();
        });

        var retryCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VoiceView(
                voice: voice,
                visualizerBuilder: (_, snapshot) => Text('Viz:${snapshot.agentState.name}'),
                captionBuilder: (_, caption) => Text('Cap:${caption?.text ?? 'empty'}'),
                controlsBuilder: (_, snapshot) => Text('Controls:muted=${snapshot.isMuted}'),
                cameraPreviewBuilder: (_, snapshot) =>
                    Text('Cam:enabled=${snapshot.isCameraEnabled}'),
                errorBuilder: (_, error, retry) => TextButton(
                  onPressed: () {
                    retryCount++;
                    retry();
                  },
                  child: Text('Err:${error.message}'),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Viz:idle'), findsOneWidget);
        expect(find.text('Cap:empty'), findsOneWidget);
        expect(find.text('Controls:muted=false'), findsOneWidget);
        expect(find.text('Cam:enabled=false'), findsOneWidget);
        expect(find.textContaining('Err:'), findsOneWidget);
        expect(find.byType(VoiceGlow), findsNothing);

        await tester.tap(find.textContaining('Err:'));
        await tester.pump();
        expect(retryCount, 1);
        await pumpUntil(tester, () => !voice.isStarting.value);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await voice.hangUp();
          voice.dispose();
          agents.close();
          await router.close();
        });
      },
    );

    testWidgets('says why the camera is off, and gives the app a retry that turns it on', (
      tester,
    ) async {
      final voice = VoiceController.preview(
        isJoined: true,
        cameraFailure: const CallFailedException('the camera is not allowed'),
      );
      addTearDown(voice.dispose);
      VoidCallback? turnOn;
      Widget view({required bool ownError}) => MaterialApp(
        home: Scaffold(
          body: VoiceView(
            voice: voice,
            errorBuilder: !ownError
                ? null
                : (context, error, retry) {
                    turnOn = retry;
                    return Text('Camera: ${error.message}');
                  },
          ),
        ),
      );

      await tester.pumpWidget(view(ownError: false));
      await tester.pump();
      expect(find.text('the camera is not allowed'), findsOneWidget);

      await tester.pumpWidget(view(ownError: true));
      expect(find.text('Camera: the camera is not allowed'), findsOneWidget);
      turnOn!();
      await tester.pump();
      expect(voice.isCameraEnabled.value, isTrue);
      expect(find.textContaining('the camera is not allowed'), findsNothing);
    });

    testWidgets('a call that waits says to answer it when asked aloud, or what it waits for, with '
        'no time', (tester) async {
      final voice = VoiceController.preview(
        isJoined: true,
        toolCalls: [
          AIToolCallPart(
            id: 'c1',
            name: 'add_reminder',
            displayTitle: 'Adding a reminder',
            progress: 'Add this reminder?',
            status: AIToolCallStatus.awaitingApproval,
            startedAt: DateTime.now(),
            isAskedAloud: true,
          ),
          AIToolCallPart(
            id: 'c2',
            name: 'create_issue',
            progress: 'Allow Linear to create an issue?',
            status: AIToolCallStatus.awaitingApproval,
            startedAt: DateTime.now(),
            timeout: const Duration(seconds: 30),
          ),
          AIToolCallPart(
            id: 'c3',
            name: 'send_money',
            status: AIToolCallStatus.awaitingApproval,
            approval: const AIToolApproval(decision: AIToolApprovalDecision.declined),
            startedAt: DateTime.now(),
          ),
        ],
      );
      addTearDown(voice.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: VoiceView(voice: voice)),
        ),
      );

      final texts = tester.widgetList<Text>(
        find.descendant(of: find.byType(VoiceToolCalls), matching: find.byType(Text)),
      );
      expect(texts.map((text) => text.data), [
        'Add this reminder?',
        'Say yes or no',
        'Allow Linear to create an issue?',
        'Waiting for approval',
        'Send money',
        'Cancelled',
      ]);
    });

    testWidgets("the call's tools say how they are going, and how long they took", (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: VoiceToolCalls(
              toolCalls: [
                AIToolCallPart(
                  id: 'c1',
                  name: 'web_search',
                  progress: 'Searching the web',
                  durationMs: 2500,
                ),
                AIToolCallPart(
                  id: 'c2',
                  name: 'get_weather',
                  status: AIToolCallStatus.completed,
                  durationMs: 1200,
                ),
                AIToolCallPart(
                  id: 'c3',
                  name: 'get_location',
                  status: AIToolCallStatus.failed,
                  summary: 'No signal',
                  durationMs: 300,
                ),
                AIToolCallPart(
                  id: 'c4',
                  name: 'create_issue',
                  status: AIToolCallStatus.awaitingAuthorization,
                ),
              ],
            ),
          ),
        ),
      );

      final texts = tester.widgetList<Text>(find.byType(Text)).map((text) => text.data);
      expect(texts, [
        'Searching the web',
        'Web search',
        '2.5s',
        'Get weather',
        '1.2s',
        'Get location',
        'No signal',
        '0.3s',
        'Create issue',
        'Waiting for you to sign in',
      ]);
      for (final status in ['Running', 'Completed', "Didn't complete"]) {
        expect(find.bySemanticsLabel(status), findsOneWidget, reason: status);
      }
    });

    testWidgets("shows the answer's tool calls, through toolCallsBuilder when given, even with "
        "the chat's tool calls hidden", (tester) async {
      final voice = VoiceController.preview(
        isJoined: true,
        toolCalls: [AIToolCallPart(id: 'c1', name: 'get_weather', startedAt: DateTime.now())],
      );
      addTearDown(voice.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: ShowToolCalls(
            showToolCalls: false,
            child: Scaffold(body: VoiceView(voice: voice)),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(VoiceToolCalls), findsOneWidget);
      expect(find.text('Get weather'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceView(
              voice: voice,
              topBarBuilder: (_, snapshot) => Text('Top:${snapshot.toolCalls.length}'),
              toolCallsBuilder: (_, toolCalls) => Text('Calls:${toolCalls.single.id}'),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Calls:c1'), findsOneWidget);
      expect(find.text('Top:1'), findsOneWidget);
      expect(find.text('Get weather'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('asks for the microphone once however often Talk is tapped meanwhile', (
      tester,
    ) async {
      final voice = VoiceController.preview();
      addTearDown(voice.dispose);
      final answers = <Completer<bool>>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceView(
              voice: voice,
              onRequestPermission: () {
                answers.add(Completer());
                return answers.last.future;
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Talk'));
      await tester.tap(find.text('Talk'));
      expect(answers, hasLength(1));

      answers.last.complete(false);
      await tester.pump();
      await tester.tap(find.text('Talk'));
      expect(answers, hasLength(2));
      answers.last.complete(true);
      await tester.pump();
      expect(voice.isJoined.value, isTrue);
    });

    testWidgets(
      'starts nothing once another call took its place while it asked for the microphone',
      (tester) async {
        final first = VoiceController.preview();
        final second = VoiceController.preview();
        addTearDown(first.dispose);
        addTearDown(second.dispose);
        final answer = Completer<bool>();
        Future<void> pump(VoiceController voice) => tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VoiceView(voice: voice, onRequestPermission: () => answer.future),
            ),
          ),
        );
        await pump(first);
        await tester.tap(find.text('Talk'));

        await pump(second);
        answer.complete(true);
        await tester.pump();

        expect(first.isJoined.value, isFalse);
        expect(second.isJoined.value, isFalse);
      },
    );

    testWidgets('supports preview autoStart, onRequestPermission, topBarBuilder, and standalone '
        'VoiceIndicator & VoiceControls', (tester) async {
      final voice = VoiceController.preview();
      final autoVoice = VoiceController.preview();
      final idleVoice = VoiceController.preview();
      addTearDown(() {
        voice.dispose();
        autoVoice.dispose();
        idleVoice.dispose();
      });
      var allowPermission = false;
      var permissionChecks = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceView(
              voice: voice,
              autoStart: true,
              backgroundColor: Colors.transparent,
              topBarBuilder: (_, snapshot) => Text('VoiceTop:${snapshot.isJoined}'),
              onRequestPermission: () async {
                permissionChecks++;
                return allowPermission;
              },
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(permissionChecks, 1);
      expect(voice.isJoined.value, isFalse);
      expect(find.text('VoiceTop:false'), findsOneWidget);
      expect(find.text('Microphone permission is required to talk to the agent.'), findsOneWidget);

      allowPermission = true;
      await tester.tap(find.text('Talk'));
      await tester.pump();
      await tester.pump();

      expect(permissionChecks, 2);
      expect(voice.isJoined.value, isTrue);
      expect(find.text('VoiceTop:true'), findsOneWidget);
      expect(find.text('Microphone permission is required to talk to the agent.'), findsNothing);

      // autoStart without onRequestPermission joins immediately on mount.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: VoiceView(voice: autoVoice, autoStart: true)),
        ),
      );
      await tester.pump();
      expect(autoVoice.isJoined.value, isTrue);

      // Standalone VoiceIndicator and VoiceControls (with showStartWhenIdle).
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const VoiceIndicator(
                  state: VoiceAgentState.speaking,
                  audioLevel: 0.7,
                  statusLabel: 'Speaking',
                  size: 160,
                ),
                VoiceControls(voice: idleVoice, showStartWhenIdle: true),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(VoiceGlow), findsOneWidget);
      expect(find.text('Speaking'), findsOneWidget);
      expect(find.text('Talk'), findsOneWidget);

      await tester.tap(find.text('Talk'));
      await tester.pump();
      expect(idleVoice.isJoined.value, isTrue);
      expect(find.text('Talk'), findsNothing);
      expect(find.byTooltip('Mute'), findsOneWidget);
      expect(find.byTooltip('Hang up'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
      'VoiceToolApprovalCard observes VoiceController approvals and submits approve/decline',
      (tester) async {
        late VoiceTestRouter router;
        late StreamAgents agents;
        late AgentSession session;
        late VoiceController voice;

        await tester.runAsync(() async {
          router = await VoiceTestRouter.start();
          agents = StreamAgents(url: router.url, customerId: 'acme')
            ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
          final tool = AgentTool(
            name: 'book_flight',
            description: 'Book a flight',
            approval: const ToolApproval(
              'Book flight to Ohrid?',
              allowTitle: 'Book now',
              declineTitle: 'Cancel',
            ),
            run: (_) => 'booked',
          );
          session = await agents.chat(tools: [tool]);
          voice = VoiceController.attached(openSession: () async => session);
          await voice.start();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: VoiceToolApprovalCard(voice: voice)),
          ),
        );
        expect(find.text('Book flight to Ohrid?'), findsNothing);

        await tester.runAsync(() async {
          router.latestSocket.send({
            'type': 'tool_call',
            'id': 'call-voice-1',
            'name': 'book_flight',
            'arguments': '{}',
            'run': true,
          });
          await waitUntil(() => voice.pendingApproval.value?.id == 'call-voice-1');
        });
        await tester.pump();

        expect(find.text('Book flight to Ohrid?'), findsOneWidget);
        expect(find.text('Book now'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);

        await tester.tap(find.text('Book now'));
        await tester.pump();
        await pumpUntil(
          tester,
          () => router.commands.any(
            (c) =>
                c['type'] == 'tool_approval' &&
                c['tool_call_id'] == 'call-voice-1' &&
                c['allowed'] == true,
          ),
        );
        await tester.pump();
        expect(find.text('Book flight to Ohrid?'), findsNothing);

        await tester.runAsync(() async {
          router.latestSocket.send({
            'type': 'tool_call',
            'id': 'call-voice-2',
            'name': 'book_flight',
            'arguments': '{}',
            'run': true,
          });
          await waitUntil(() => voice.pendingApproval.value?.id == 'call-voice-2');
        });
        await tester.pump();

        await tester.tap(find.text('Cancel'));
        await tester.pump();
        await pumpUntil(
          tester,
          () => router.commands.any(
            (c) =>
                c['type'] == 'tool_approval' &&
                c['tool_call_id'] == 'call-voice-2' &&
                c['allowed'] == false,
          ),
        );
        await tester.pump();
        expect(find.text('Book flight to Ohrid?'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await voice.hangUp();
          voice.dispose();
          await session.close();
          agents.close();
          await router.close();
        });
      },
    );

    testWidgets("a screen reader announces the person's words, not the agent's, which are heard", (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      Future<bool> announces(VoiceCaption caption) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: VoiceCaptions(caption: caption)),
          ),
        );
        return tester
            .getSemantics(find.bySemanticsLabel(caption.text))
            .flagsCollection
            .isLiveRegion;
      }

      expect(await announces(const VoiceCaption(text: 'Plan a weekend', isUser: true)), isTrue);
      expect(await announces(const VoiceCaption(text: 'Here is a plan', isUser: false)), isFalse);
      semantics.dispose();
    });

    testWidgets('VoiceCaptions shows a caption, and who says it when asked to', (tester) async {
      Future<void> pump(VoiceCaptions captions) =>
          tester.pumpWidget(MaterialApp(home: Scaffold(body: captions)));

      await pump(const VoiceCaptions(caption: null));
      expect(find.byType(Text), findsNothing);
      await pump(const VoiceCaptions(caption: VoiceCaption(text: '   ', isUser: false)));
      expect(find.byType(Text), findsNothing);

      const said = VoiceCaption(text: 'Order A-1042 arrives today.', isUser: false);
      await pump(const VoiceCaptions(caption: said));
      expect(find.text('Order A-1042 arrives today.'), findsOneWidget);
      expect(find.text('Agent'), findsNothing);
      expect(tester.widget<Text>(find.byType(Text)).style?.fontStyle, isNot(FontStyle.italic));
      expect(tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity, 1);

      await pump(const VoiceCaptions(caption: said, showSpeaker: true));
      expect(find.text('Agent'), findsOneWidget);

      await pump(
        const VoiceCaptions(
          caption: VoiceCaption(text: 'Thanks a lot!', isUser: true, isVisible: false),
          showSpeaker: true,
          userLabel: 'Ada',
        ),
      );
      expect(find.text('Ada'), findsOneWidget);
      expect(tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity, 0);
    });

    testWidgets(
      'a caption grows to maxLines, four by default, and then scrolls to its newest words',
      (tester) async {
        double heightOf(Finder finder) => tester.getSize(finder).height;
        Future<void> pump(int lines, {int? maxLines}) => tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: switch ([for (var i = 1; i <= lines; i++) 'line $i'].join('\n')) {
                  final text when maxLines == null => VoiceCaptions(
                    caption: VoiceCaption(text: text, isUser: false),
                  ),
                  final text => VoiceCaptions(
                    caption: VoiceCaption(text: text, isUser: false),
                    maxLines: maxLines,
                  ),
                },
              ),
            ),
          ),
        );

        await pump(1);
        final one = heightOf(find.byType(VoiceCaptions));
        final line = heightOf(find.byType(Text));
        await pump(4);
        expect(heightOf(find.byType(VoiceCaptions)), one + 3 * line);

        await pump(9);
        await tester.pump();
        expect(heightOf(find.byType(VoiceCaptions)), one + 3 * line);
        final band = tester.getRect(find.byType(VoiceCaptions));
        final text = tester.getRect(find.byType(Text));
        expect(text.bottom, lessThan(band.bottom));
        expect(text.top, lessThan(band.top));

        await pump(9, maxLines: 2);
        expect(heightOf(find.byType(VoiceCaptions)), one + line);
      },
    );

    testWidgets('the captions of a call say its words, or else what it is doing', (tester) async {
      Future<void> expectSaid(String? text, VoiceController voice) async {
        addTearDown(voice.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: VoiceCaptions.controller(key: UniqueKey(), voice)),
          ),
        );
        expect(find.byType(Text), text == null ? findsNothing : findsOneWidget);
        if (text != null) expect(find.text(text), findsOneWidget);
      }

      VoicePresence doing(VoiceAgentState state, [List<String> skills = const []]) =>
          VoicePresence(agentState: state, activeSkills: skills);
      const said = VoiceCaption(text: 'Your order ships today.', isUser: false);
      const silent = VoiceCaption(text: 'Your order ships today.', isUser: false, isVisible: false);

      await expectSaid(null, VoiceController.preview());
      await expectSaid('Connecting...', VoiceController.preview(isStarting: true, isMuted: true));
      await expectSaid(
        'Your order ships today.',
        VoiceController.preview(isJoined: true, isMuted: true, caption: said),
      );
      await expectSaid(
        "You're muted",
        VoiceController.preview(isJoined: true, isMuted: true, caption: silent),
      );
      for (final (presence, text) in [
        (doing(VoiceAgentState.idle), 'Ready'),
        (doing(VoiceAgentState.listening), 'Listening...'),
        (doing(VoiceAgentState.thinking), 'Thinking...'),
        (doing(VoiceAgentState.thinking, ['web_search']), 'Working on web search...'),
        (doing(VoiceAgentState.speaking), null),
      ]) {
        await expectSaid(
          text,
          VoiceController.preview(isJoined: true, presence: presence, caption: silent),
        );
      }
    });

    testWidgets('a long caption leaves the visualizer where it is', (tester) async {
      Future<Offset> centerWith(VoiceCaption? caption) async {
        final voice = VoiceController.preview(isJoined: true, caption: caption);
        addTearDown(voice.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: VoiceView(voice: voice)),
          ),
        );
        return tester.getCenter(find.byType(VoiceGlow));
      }

      final center = await centerWith(null);
      expect(
        await centerWith(VoiceCaption(text: 'Your order ships today. ' * 30, isUser: false)),
        center,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('the header says who the call is with and how long it has lasted', (tester) async {
      Future<VoiceController> pump({
        String? title,
        bool isStarting = false,
        Duration? lasted,
        Widget Function(BuildContext, VoiceSnapshot)? topBarBuilder,
      }) async {
        final voice = VoiceController.preview(
          isStarting: isStarting,
          isJoined: lasted != null,
          callStartedAt: lasted == null ? null : DateTime.now().subtract(lasted),
        );
        addTearDown(voice.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VoiceView(
                key: UniqueKey(),
                voice: voice,
                title: title,
                topBarBuilder: topBarBuilder,
              ),
            ),
          ),
        );
        return voice;
      }

      await pump();
      expect(find.text('Assistant'), findsOneWidget);
      expect(find.text('Voice chat'), findsOneWidget);

      await pump(title: 'Juno', isStarting: true);
      expect(find.text('Juno'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(VoiceTopBar), matching: find.text('Connecting...')),
        findsOneWidget,
      );

      await pump(lasted: const Duration(hours: 1, seconds: 42, milliseconds: 300));
      expect(find.text('Voice chat · 01:00:42'), findsOneWidget);

      await pump(lasted: const Duration(seconds: 41, milliseconds: 900));
      expect(find.text('Voice chat · 00:41'), findsOneWidget);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Voice chat · 00:42'), findsOneWidget);

      await pump(
        title: 'Juno',
        lasted: const Duration(seconds: 5),
        topBarBuilder: (_, snapshot) =>
            Text('Lasted ${DateTime.now().difference(snapshot.callStartedAt!).inSeconds}'),
      );
      expect(find.text('Lasted 5'), findsOneWidget);
      expect(find.text('Juno'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a call starts with Talk, or with Retry once it failed, which says why', (
      tester,
    ) async {
      final voice = VoiceController.preview();
      final failed = VoiceController.preview(
        failure: ReportedException(message: 'upstream 503', context: 'tts'),
      );
      addTearDown(voice.dispose);
      addTearDown(failed.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: VoiceView(voice: voice)),
        ),
      );
      expect(find.byTooltip('Mute'), findsNothing);
      await tester.tap(find.text('Talk'));
      await tester.pump();
      expect(voice.isJoined.value, isTrue);
      expect(find.byTooltip('Mute'), findsOneWidget);
      expect(find.text('Talk'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: VoiceView(voice: failed)),
        ),
      );
      expect(find.text("Couldn't speak right now: voice synthesis isn't working."), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(failed.isJoined.value, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('onHangUp takes the place of leaving the call, and so does onClose without it', (
      tester,
    ) async {
      final voice = VoiceController.preview(isJoined: true);
      addTearDown(voice.dispose);
      final calls = <String>[];

      Future<void> hangUp({VoidCallback? onHangUp}) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VoiceView(
                voice: voice,
                onHangUp: onHangUp,
                // ignore: deprecated_member_use_from_same_package
                onClose: () => calls.add('close'),
              ),
            ),
          ),
        );
        await tester.tap(find.byTooltip('Hang up'));
      }

      await hangUp(onHangUp: () => calls.add('hang up'));
      await hangUp();
      expect(calls, ['hang up', 'close']);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceControls(
              voice: voice,
              onHangUp: () => calls.add('controls hang up'),
              // ignore: deprecated_member_use_from_same_package
              onClose: () => calls.add('controls close'),
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Hang up'));
      expect(calls.last, 'controls hang up');
      expect(voice.isJoined.value, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('onClose shows a close button while there is no call to hang up', (tester) async {
      for (final failure in [null, const ConfigurationException('no answer')]) {
        final voice = VoiceController.preview(failure: failure);
        addTearDown(voice.dispose);
        var closed = 0;
        Future<void> pump(VoidCallback? onClose) => tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              // ignore: deprecated_member_use_from_same_package
              body: VoiceView(voice: voice, onClose: onClose),
            ),
          ),
        );

        await pump(null);
        expect(find.byTooltip('Close'), findsNothing);
        await pump(() => closed++);
        await tester.tap(find.byTooltip('Close'));
        expect(closed, 1);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('the microphone can be muted while the call connects', (tester) async {
      final voice = VoiceController.preview(isStarting: true);
      addTearDown(voice.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: VoiceView(voice: voice)),
        ),
      );
      await tester.tap(find.byTooltip('Mute'));
      await tester.pump();
      expect(voice.isMuted.value, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('the chat button shows with onOpenChat, and opens it once the call is joined', (
      tester,
    ) async {
      final voice = VoiceController.preview(isStarting: true);
      addTearDown(voice.dispose);
      var opened = 0;
      Future<void> pump(VoidCallback? onOpenChat) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceView(voice: voice, onOpenChat: onOpenChat),
          ),
        ),
      );

      await pump(null);
      expect(find.byTooltip('Open chat'), findsNothing);
      expect(find.text('Connecting'), findsNothing, reason: 'the captions say it');

      await pump(() => opened++);
      await tester.tap(find.byTooltip('Open chat'));
      expect(opened, 0);

      await voice.start();
      await tester.pump();
      await tester.tap(find.byTooltip('Open chat'));
      expect(opened, 1);
      expect(voice.isJoined.value, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('says that something waits in the chat, on a line and on the chat button, and '
        'each opens it', (tester) async {
      for (final way in [find.text(_waitingInChat), find.byTooltip('Open chat')]) {
        final voice = VoiceController.preview(isJoined: true, hasWaitingInChat: true);
        addTearDown(voice.dispose);
        final seenWhenOpened = <bool>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VoiceView(
                voice: voice,
                onOpenChat: () => seenWhenOpened.add(!voice.hasWaitingInChat.value),
              ),
            ),
          ),
        );
        expect(find.text(_waitingInChat), findsOneWidget);
        expect(find.byType(StreamBadgeNotification), findsOneWidget);
        expect(
          tester.getSemantics(find.text(_waitingInChat)),
          isSemantics(
            label: _waitingInChat,
            isButton: true,
            isLiveRegion: true,
            hasTapAction: true,
          ),
        );
        expect(
          tester.getSemantics(find.byTooltip('Open chat')),
          isSemantics(
            label: 'Open chat',
            value: _waitingInChat,
            isButton: true,
            isFocusable: true,
            hasTapAction: true,
          ),
        );

        await tester.tap(way);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(seenWhenOpened, [true]);
        expect(find.text(_waitingInChat), findsNothing);
        expect(find.byType(StreamBadgeNotification), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('something waiting shows as what the app passes: the UI itself, or a way to the '
        'chat', (tester) async {
      final host = AIUIHost(renderers: [_CardRenderer()], send: (_) async {});
      addTearDown(host.dispose);
      final voice = VoiceController.preview(
        isJoined: true,
        hasWaitingInChat: true,
        liveUITurn: Turn(
          id: 'reply',
          speaker: Speaker.agent,
          text: '',
          at: DateTime(2026),
          ui: const TurnUI(format: 'a2ui', content: 'Ohrid', isStreaming: false),
        ),
      );
      addTearDown(voice.dispose);

      Future<({bool ui, bool line, bool dot})> shown({AIUIHost? ui, VoidCallback? openChat}) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VoiceView(key: UniqueKey(), voice: voice, ui: ui, onOpenChat: openChat),
            ),
          ),
        );
        await tester.pump();
        return (
          ui: tester.any(find.text('Card: Ohrid')),
          line: tester.any(find.text(_waitingInChat)),
          dot: tester.any(find.byType(StreamBadgeNotification)),
        );
      }

      expect(await shown(), (ui: false, line: false, dot: false));
      expect(await shown(ui: host), (ui: true, line: false, dot: false));
      expect(await shown(openChat: () {}), (ui: false, line: true, dot: true));
      expect(await shown(ui: host, openChat: () {}), (ui: true, line: false, dot: true));
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
      'with what waits in the chat, a tool can be answered and the call hung up on a small '
      'phone with large text',
      (tester) async {
        tester.view
          ..physicalSize = const Size(320, 568)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final voice = VoiceController.preview(
          isJoined: true,
          hasWaitingInChat: true,
          pendingApproval: ToolApprovalRequest.preview(
            call: const ToolCall(id: 'c1', name: 'get_location', arguments: '{}'),
            approval: const ToolApproval('Share your location?'),
          ),
        );
        addTearDown(voice.dispose);
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery.withClampedTextScaling(
              minScaleFactor: 3,
              maxScaleFactor: 3,
              child: child!,
            ),
            home: Scaffold(
              body: VoiceView(voice: voice, onOpenChat: () {}),
            ),
          ),
        );

        expect(find.byType(StreamBadgeNotification), findsOneWidget);
        await tester.tap(find.text('Allow'));
        expect(voice.pendingApproval.value, isNull);
        await tester.tap(find.byTooltip('Hang up'));
        expect(voice.isJoined.value, isFalse);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets("an app's own line and buttons can say what waits, and open the chat", (
      tester,
    ) async {
      final voice = VoiceController.preview(isJoined: true, hasWaitingInChat: true);
      addTearDown(voice.dispose);
      var opened = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceView(
              voice: voice,
              onOpenChat: () => opened++,
              waitingCaptionBuilder: (_, props) =>
                  TextButton(onPressed: props.onTap, child: const Text('See the chat')),
              controlsBuilder: (_, snapshot) => Text('Waiting: ${snapshot.hasWaitingInChat}'),
            ),
          ),
        ),
      );
      expect(find.text(_waitingInChat), findsNothing);
      expect(find.text('Waiting: true'), findsOneWidget);

      await tester.tap(find.text('See the chat'));
      await tester.pump();
      expect(opened, 1);
      expect(find.text('Waiting: false'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('the camera button shows with showCamera, after mute, and works once joined', (
      tester,
    ) async {
      final voice = VoiceController.preview(isStarting: true);
      addTearDown(voice.dispose);
      Future<void> pump({bool? showCamera}) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: showCamera == null
                ? VoiceView(voice: voice)
                : VoiceView(voice: voice, showCamera: showCamera),
          ),
        ),
      );

      await pump();
      expect(find.byTooltip('Turn camera on'), findsNothing);

      await pump(showCamera: true);
      expect(
        tester.getCenter(find.byTooltip('Turn camera on')).dx,
        greaterThan(tester.getCenter(find.byTooltip('Mute')).dx),
      );
      await tester.tap(find.byTooltip('Turn camera on'));
      expect(voice.isCameraEnabled.value, isFalse);

      await voice.start();
      await tester.pump();
      await tester.tap(find.byTooltip('Turn camera on'));
      await tester.pump();
      expect(voice.isCameraEnabled.value, isTrue);
      expect(find.byTooltip('Turn camera off'), findsOneWidget);
      expect(find.byTooltip('Switch camera'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets("hanging up declines a tool's pending question", (tester) async {
      final voice = VoiceController.preview(
        isJoined: true,
        pendingApproval: ToolApprovalRequest.preview(
          call: const ToolCall(id: 'c1', name: 'send_email', arguments: '{}'),
          approval: const ToolApproval('Send the email?'),
        ),
      );
      addTearDown(voice.dispose);
      var pendingOnHangUp = voice.pendingApproval.value;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceView(
              voice: voice,
              onHangUp: () => pendingOnHangUp = voice.pendingApproval.value,
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Hang up'));
      expect(pendingOnHangUp, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets("a tool's question gives the agent's reason, and is answered once", (tester) async {
      Future<void> pump(AIToolApprovalState state, {String reason = 'to check the forecast'}) {
        final voice = VoiceController.preview(
          isJoined: true,
          approvalState: state,
          pendingApproval: ToolApprovalRequest.preview(
            call: ToolCall(id: 'c1', name: 'get_location', arguments: '{"why":"$reason"}'),
            approval: const ToolApproval('Allow Weather?', reasonArgument: 'why'),
          ),
        );
        addTearDown(voice.dispose);
        return tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: VoiceToolApprovalCard(voice: voice)),
          ),
        );
      }

      bool canAnswer() => tester
          .widgetList<ElevatedButton>(find.byType(ElevatedButton))
          .every((button) => button.enabled);

      await pump(const AIToolApprovalIdle());
      expect(find.text('To check the forecast.'), findsOneWidget);
      expect(canAnswer(), isTrue);

      await pump(const AIToolApprovalIdle(), reason: '天気を調べるため。');
      expect(find.text('天気を調べるため。'), findsOneWidget);

      await pump(const AIToolApprovalSending(AIToolApprovalDecision.allowed));
      expect(canAnswer(), isFalse);

      await pump(AIToolApprovalFailed(AIToolApprovalDecision.allowed, StateError('offline')));
      expect(find.text(const DefaultAITranslations().approvalNotSent), findsOneWidget);
      expect(canAnswer(), isTrue);
    });

    testWidgets("a tool's question can be answered on a small phone", (tester) async {
      tester.view
        ..physicalSize = const Size(320, 568)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final voice = VoiceController.preview(
        isJoined: true,
        pendingApproval: ToolApprovalRequest.preview(
          call: const ToolCall(id: 'c1', name: 'get_location', arguments: '{}'),
          approval: const ToolApproval(
            'Allow Weather to use your location?',
            message: 'The agent needs your location to check the forecast.',
          ),
        ),
        caption: VoiceCaption(text: 'Can I use your location? ' * 20, isUser: false),
      );
      addTearDown(voice.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceView(voice: voice, showCamera: true, onOpenChat: () {}),
          ),
        ),
      );
      final decline = tester.getSize(find.widgetWithText(ElevatedButton, "Don't Allow"));
      expect(tester.getSize(find.widgetWithText(ElevatedButton, 'Allow')), decline);
      await tester.tap(find.text('Allow'));
      expect(voice.pendingApproval.value, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    test('fitTail keeps the end of a text that is too long', () {
      // ignore: deprecated_member_use_from_same_package
      const fitTail = VoiceCaptions.fitTail;
      const style = TextStyle(fontSize: 16);
      const words = 'one two three four five six seven eight nine ten eleven twelve thirteen';
      expect(fitTail('short text', style: style, maxWidth: 400), 'short text');
      final fitted = fitTail(words, style: style, maxWidth: 160);
      expect(fitted, startsWith('…'));
      expect(fitted, endsWith('thirteen'));
    });

    testWidgets('VoiceBuilder swaps controllers cleanly', (tester) async {
      VoiceSnapshot snapshotWithLevel(double level) => VoiceSnapshot(
        presence: VoicePresence(
          agentState: VoiceAgentState.speaking,
          speaker: VoiceSpeaker(isUser: false, level: level),
        ),
        caption: null,
        isStarting: false,
        isJoined: true,
        isMuted: false,
        isCameraEnabled: false,
        cameraFacing: CameraFacing.back,
        call: null,
        liveUITurn: null,
        pendingApproval: null,
        approvalState: const AIToolApprovalIdle(),
        failure: null,
      );
      expect(snapshotWithLevel(1.5).audioLevel, 1.0);
      expect(snapshotWithLevel(double.nan).audioLevel, 0.0);

      final voiceA = VoiceController.preview();
      final voiceB = VoiceController.preview();
      addTearDown(() {
        voiceA.dispose();
        voiceB.dispose();
      });

      final builds = <VoiceSnapshot>[];
      await tester.pumpWidget(
        MaterialApp(
          home: VoiceBuilder(
            controller: voiceA,
            builder: (_, snapshot, _) {
              builds.add(snapshot);
              return Text('muted:${snapshot.isMuted}');
            },
          ),
        ),
      );
      expect(find.text('muted:false'), findsOneWidget);
      await voiceA.setMuted(true);
      await tester.pump();
      expect(find.text('muted:true'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: VoiceBuilder(
            controller: voiceB,
            builder: (_, snapshot, _) {
              builds.add(snapshot);
              return Text('muted:${snapshot.isMuted}');
            },
          ),
        ),
      );
      expect(find.text('muted:false'), findsOneWidget);

      final countBeforeOldChange = builds.length;
      await voiceA.setMuted(false);
      await tester.pump();
      expect(builds.length, countBeforeOldChange);

      await voiceB.setMuted(true);
      await tester.pump();
      expect(find.text('muted:true'), findsOneWidget);

      final countAfterUnmount = builds.length;
      await tester.pumpWidget(const SizedBox.shrink());
      await voiceB.setMuted(false);
      expect(builds.length, countAfterUnmount);
    });
  });
}
