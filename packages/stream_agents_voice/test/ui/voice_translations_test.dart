// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_agents_voice/src/rtc/rtc.dart';
import 'package:stream_agents_voice/src/state/state.dart';
import 'package:stream_agents_voice/src/ui/ui.dart';

// Every text as «its name», so a text shown that has no « was not translated.
class _MarkedVoice implements VoiceTranslations {
  const _MarkedVoice();

  @override
  dynamic noSuchMethod(Invocation invocation) => '«${invocation.memberName}»';
}

class _MarkedChat implements AITranslations {
  const _MarkedChat();

  @override
  dynamic noSuchMethod(Invocation invocation) => '«${invocation.memberName}»';
}

class _Dutch extends DefaultVoiceTranslations {
  const _Dutch();

  @override
  String get mute => 'Dempen';

  @override
  String get ready => 'Klaar';

  @override
  String get retry => 'Opnieuw';
}

void main() {
  group('VoiceTranslations', () {
    testWidgets("a delegate serves the app's locale, and a scope outranks it", (tester) async {
      final voice = VoiceController.preview(isJoined: true);
      addTearDown(voice.dispose);

      Future<void> pump({VoiceTranslations? scoped}) {
        Widget view = VoiceView(voice: voice);
        if (scoped != null) view = VoiceTranslationsScope(translations: scoped, child: view);
        return tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: const [
              VoiceTranslationsDelegate({'en': _Dutch()}),
              DefaultMaterialLocalizations.delegate,
              DefaultWidgetsLocalizations.delegate,
            ],
            home: Scaffold(body: view),
          ),
        );
      }

      await pump();
      expect(find.byTooltip('Dempen'), findsOneWidget);

      await pump(scoped: const DefaultVoiceTranslations());
      expect(find.byTooltip('Mute'), findsOneWidget);
    });

    testWidgets('an indicator made from a snapshot says its status in the translations', (
      tester,
    ) async {
      final voice = VoiceController.preview(
        isJoined: true,
        presence: const VoicePresence(agentState: VoiceAgentState.idle),
      );
      addTearDown(voice.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceTranslationsScope(
              translations: const _Dutch(),
              child: VoiceBuilder(
                controller: voice,
                builder: (_, snapshot, _) => VoiceIndicator.fromSnapshot(snapshot, size: 120),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Klaar'), findsOneWidget);
    });

    testWidgets('a failed call offers to retry in the voice translations', (tester) async {
      final voice = VoiceController.preview(
        failure: ReportedException(message: 'upstream 503 from the provider', context: 'tts'),
      );
      addTearDown(voice.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceTranslationsScope(
              translations: const _Dutch(),
              child: VoiceView(voice: voice),
            ),
          ),
        ),
      );

      expect(find.text('Opnieuw'), findsOneWidget);
    });

    testWidgets('every text a call shows comes from the translations or the conversation', (
      tester,
    ) async {
      const said = {'Your order ships today.', 'Where is it?'};
      final speaking = VoiceController.preview(
        isJoined: true,
        isCameraEnabled: true,
        presence: const VoicePresence(
          agentState: VoiceAgentState.speaking,
          speaker: VoiceSpeaker(isUser: false, level: 0.6),
        ),
        caption: const VoiceCaption(text: 'Your order ships today.', isUser: false),
      );
      final working = VoiceController.preview(
        isJoined: true,
        presence: const VoicePresence(
          agentState: VoiceAgentState.thinking,
          activeSkills: ['web_search'],
        ),
      );
      final muted = VoiceController.preview(isJoined: true, isMuted: true);
      final asking = VoiceController.preview(
        isJoined: true,
        pendingApproval: ToolApprovalRequest.preview(
          call: const ToolCall(id: 'c1', name: 'get_location', arguments: '{}'),
          approval: const ToolApproval('Where is it?'),
        ),
      );
      final askingAloud = VoiceController.preview(
        isJoined: true,
        toolCalls: const [
          AIToolCallPart(
            id: 'c1',
            name: 'get_location',
            displayTitle: 'Where is it?',
            status: AIToolCallStatus.awaitingApproval,
            isAskedAloud: true,
          ),
        ],
      );
      final ready = VoiceController.preview(
        isJoined: true,
        callStartedAt: DateTime.now(),
        presence: const VoicePresence(agentState: VoiceAgentState.idle),
      );
      final thinking = VoiceController.preview(
        isJoined: true,
        presence: const VoicePresence(agentState: VoiceAgentState.thinking),
      );
      final quiet = VoiceController.preview(
        isJoined: true,
        presence: const VoicePresence(agentState: VoiceAgentState.listening),
      );
      final listening = VoiceController.preview(
        isJoined: true,
        presence: const VoicePresence(
          agentState: VoiceAgentState.listening,
          speaker: VoiceSpeaker(isUser: true, level: 0.4),
        ),
        caption: const VoiceCaption(text: 'Where is it?', isUser: true),
      );
      final connecting = VoiceController.preview(
        isStarting: true,
        presence: const VoicePresence(agentState: VoiceAgentState.connecting),
      );
      final waiting = VoiceController.preview(isJoined: true, hasWaitingInChat: true);
      final idle = VoiceController.preview();
      final failed = VoiceController.preview(
        failure: ReportedException(message: 'upstream 503 from the provider', context: 'tts'),
      );
      final voices = [
        speaking,
        working,
        muted,
        asking,
        askingAloud,
        ready,
        thinking,
        quiet,
        listening,
        connecting,
        waiting,
        idle,
        failed,
      ];
      for (final voice in voices) {
        addTearDown(voice.dispose);
      }

      Iterable<String> texts() sync* {
        for (final widget in tester.allWidgets) {
          switch (widget) {
            case Text(:final data?):
              yield data;
            case Text(:final textSpan?):
              yield textSpan.toPlainText();
            case RichText(:final text):
              yield text.toPlainText();
            case Tooltip(:final message?):
              yield message;
            case Semantics(:final properties):
              yield properties.label ?? '';
              yield properties.value ?? '';
          }
        }
      }

      // What is left of a text once the translations' markers and what the agent said are out:
      // words there were not translated, as in '${t.retry} now'.
      final longestFirst = [...said]..sort((a, b) => b.length.compareTo(a.length));
      String withoutTranslated(String text) => longestFirst.fold(
        text.replaceAll(RegExp('«[^»]*»'), ''),
        (rest, words) => rest.replaceAll(words, ''),
      );
      bool hasWords(String text) => RegExp(r'\p{L}', unicode: true).hasMatch(text);

      // An icon is drawn as a glyph from a private use area.
      bool isIcon(String text) =>
          text.runes.every((rune) => (rune >= 0xE000 && rune <= 0xF8FF) || rune >= 0xF0000);

      final seen = <String>{};
      for (final voice in voices) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AITranslationsScope(
                translations: const _MarkedChat(),
                child: VoiceTranslationsScope(
                  translations: const _MarkedVoice(),
                  child: VoiceView(
                    voice: voice,
                    showStatusLabel: true,
                    showCamera: true,
                    onOpenChat: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final untranslated = texts()
            .map((text) => text.trim())
            .where((text) => !isIcon(text) && hasWords(withoutTranslated(text)))
            .toSet();
        expect(untranslated, isEmpty, reason: 'for $voice');
        seen.addAll(texts().where((text) => text.contains('«')));
      }
      await tester.pumpWidget(
        const MaterialApp(
          home: VoiceTranslationsScope(
            translations: _MarkedVoice(),
            child: Column(
              children: [
                VoiceCaptions(caption: VoiceCaption(text: 'Hi', isUser: true), showSpeaker: true),
                VoiceCaptions(caption: VoiceCaption(text: 'Hi', isUser: false), showSpeaker: true),
              ],
            ),
          ),
        ),
      );
      seen.addAll(texts().where((text) => text.contains('«')));
      for (final voice in [ready, muted]) {
        await voice.start();
        await tester.pumpWidget(
          MaterialApp(
            home: VoiceTranslationsScope(
              translations: const _MarkedVoice(),
              child: Scaffold(
                body: VoiceCallBar(voice: voice, onOpenCall: () {}),
              ),
            ),
          ),
        );
        seen.addAll([
          ...texts().where((text) => text.contains('«')),
          for (final semantics in tester.widgetList<Semantics>(find.byType(Semantics)))
            semantics.properties.hintOverrides?.onTapHint ?? '',
        ]);
      }
      // So that the views above did show the call's controls, statuses and captions.
      for (final text in [
        'assistant',
        'voiceChat',
        'voiceChatLasting',
        'speaking',
        'workingOn',
        'voiceAgent',
        'agent',
        'you',
        'mute',
        'unmute',
        'turnCameraOff',
        'openChat',
        'waitingInChat',
        'dontAllow',
        'sayYesOrNo',
        'hangUp',
        'voiceSynthesisFailed',
        'connecting',
        'listening',
        'callConnecting',
        'callListening',
        'callThinking',
        'callWorkingOn',
        'youAreMuted',
        'inVoiceCall',
        'mutedLasting',
        'returnToCall',
        'ready',
        'talk',
        'retry',
      ]) {
        expect(seen.any((shown) => shown.contains('Symbol("$text")')), isTrue, reason: text);
      }
    });
  });

  group('voiceStatusLabel', () {
    const english = DefaultVoiceTranslations();

    test('says nothing before this device joins a call, or once the call is over', () {
      expect(
        voiceStatusLabel(
          const VoicePresence(agentState: VoiceAgentState.idle),
          english,
          isJoined: false,
        ),
        '',
      );
      expect(
        voiceStatusLabel(
          const VoicePresence(agentState: VoiceAgentState.idle, isOver: true),
          english,
          isJoined: true,
        ),
        '',
      );
    });

    test('names what the agent is doing on the call', () {
      String label(VoiceAgentState state) =>
          voiceStatusLabel(VoicePresence(agentState: state), english, isJoined: true);
      expect(label(VoiceAgentState.idle), 'Ready');
      expect(label(VoiceAgentState.listening), 'Listening');
      expect(label(VoiceAgentState.thinking), 'Thinking');
      expect(label(VoiceAgentState.speaking), 'Speaking');
      expect(
        voiceStatusLabel(
          const VoicePresence(agentState: VoiceAgentState.connecting),
          english,
          isJoined: false,
        ),
        'Connecting',
      );
    });

    test('names the skills the agent is working on', () {
      expect(
        voiceStatusLabel(
          const VoicePresence(
            agentState: VoiceAgentState.thinking,
            activeSkills: ['order_lookup', 'refund_decision'],
          ),
          english,
          isJoined: true,
        ),
        'Working on order lookup and refund decision',
      );
    });
  });

  group('voiceFailureMessage', () {
    const english = DefaultVoiceTranslations();

    test('names the part of the agent that failed, not what the agent said', () {
      String reported(String context) => voiceFailureMessage(
        ReportedException(message: 'upstream 503 from the provider', context: context),
        english,
      );
      expect(reported('stt'), "Couldn't hear you right now: speech recognition isn't working.");
      expect(reported('llm'), "Couldn't answer right now: the AI model isn't working.");
      expect(reported('sts'), "Couldn't answer right now: the AI model isn't working.");
      expect(reported('tts'), "Couldn't speak right now: voice synthesis isn't working.");
      expect(reported('edge'), "Something went wrong on the agent's side.");
      expect(reported(''), "Something went wrong on the agent's side.");
    });

    test('says what to do when the code tells', () {
      String reported(String code) =>
          voiceFailureMessage(ReportedException(code: code, context: 'llm'), english);
      expect(reported('prompt_injection'), 'Your message was refused. Try saying it differently.');
      expect(reported('rate_limited'), 'Too many requests. Try again in a moment.');
      expect(reported('user_limit_reached'), 'Too many requests. Try again in a moment.');
      expect(reported('concurrency_limited'), 'Too many requests. Try again in a moment.');
    });

    test('says to wait when the router refuses with a 429', () {
      expect(
        voiceFailureMessage(
          const RouterException(429, 'concurrency limited', code: 'concurrency_limited'),
          english,
        ),
        'Too many requests. Try again in a moment.',
      );
      const forbidden = RouterException(403, 'forbidden');
      expect(voiceFailureMessage(forbidden, english), forbidden.message);
    });

    test('says the device is offline', () {
      expect(
        voiceFailureMessage(const TransportException('failed host lookup'), english),
        "You're offline. Check your internet connection and try again.",
      );
    });

    test('shows any other failure as it was written', () {
      expect(
        voiceFailureMessage(const ConfigurationException('the session ended'), english),
        'the session ended',
      );
    });
  });
}
