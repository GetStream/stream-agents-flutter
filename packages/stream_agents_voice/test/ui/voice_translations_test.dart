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
    testWidgets('a delegate serves the app\'s locale, and a scope outranks it', (tester) async {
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
        presence: const VoicePresence(agentState: VoiceAgentState.idle, isOnCall: true),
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
        isJoined: true,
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
      const said = {'Your order ships today.'};
      final speaking = VoiceController.preview(
        isJoined: true,
        isCameraEnabled: true,
        presence: const VoicePresence(
          agentState: VoiceAgentState.speaking,
          isOnCall: true,
          speaker: VoiceSpeaker(isUser: false, level: 0.6),
        ),
        caption: const VoiceCaption(text: 'Your order ships today.', isUser: false),
      );
      final working = VoiceController.preview(
        isJoined: true,
        isMuted: true,
        presence: const VoicePresence(
          agentState: VoiceAgentState.thinking,
          isOnCall: true,
          activeSkills: ['web_search'],
        ),
      );
      final idle = VoiceController.preview();
      final failed = VoiceController.preview(
        isJoined: true,
        failure: ReportedException(message: 'upstream 503 from the provider', context: 'tts'),
      );
      addTearDown(speaking.dispose);
      addTearDown(working.dispose);
      addTearDown(idle.dispose);
      addTearDown(failed.dispose);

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

      // An icon is drawn as a glyph from a private use area.
      bool isIcon(String text) =>
          text.runes.every((rune) => (rune >= 0xE000 && rune <= 0xF8FF) || rune >= 0xF0000);

      final seen = <String>{};
      for (final voice in [speaking, working, idle, failed]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AITranslationsScope(
                translations: const _MarkedChat(),
                child: VoiceTranslationsScope(
                  translations: const _MarkedVoice(),
                  child: VoiceView(voice: voice, onClose: () {}),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final untranslated = texts()
            .map((text) => text.trim())
            .where((text) => text.isNotEmpty && !isIcon(text) && !text.contains('«'))
            .where((text) => !said.contains(text))
            .toSet();
        expect(untranslated, isEmpty, reason: 'for $voice');
        seen.addAll(texts().where((text) => text.contains('«')));
      }
      // So that the views above did show the call's controls, statuses and captions.
      for (final text in [
        'speaking',
        'workingOn',
        'agent',
        'voiceAgent',
        'mute',
        'unmute',
        'turnCameraOff',
        'switchCamera',
        'hangUp',
        'voiceSynthesisFailed',
      ]) {
        expect(seen.any((shown) => shown.contains('Symbol("$text")')), isTrue, reason: text);
      }
    });
  });

  group('voiceStatusLabel', () {
    const english = DefaultVoiceTranslations();

    test('says nothing while this device is not on the call', () {
      expect(voiceStatusLabel(const VoicePresence(agentState: VoiceAgentState.idle), english), '');
    });

    test('names what the agent is doing on the call', () {
      expect(
        voiceStatusLabel(const VoicePresence(agentState: VoiceAgentState.connecting), english),
        'Connecting',
      );
      expect(
        voiceStatusLabel(
          const VoicePresence(agentState: VoiceAgentState.idle, isOnCall: true),
          english,
        ),
        'Ready',
      );
      expect(
        voiceStatusLabel(
          const VoicePresence(agentState: VoiceAgentState.listening, isOnCall: true),
          english,
        ),
        'Listening',
      );
      expect(
        voiceStatusLabel(
          const VoicePresence(agentState: VoiceAgentState.thinking, isOnCall: true),
          english,
        ),
        'Thinking',
      );
      expect(
        voiceStatusLabel(
          const VoicePresence(agentState: VoiceAgentState.speaking, isOnCall: true),
          english,
        ),
        'Speaking',
      );
    });

    test('names the skills the agent is working on', () {
      expect(
        voiceStatusLabel(
          const VoicePresence(
            agentState: VoiceAgentState.thinking,
            isOnCall: true,
            activeSkills: ['order_lookup', 'refund_decision'],
          ),
          english,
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

    test('says the device is offline', () {
      expect(
        voiceFailureMessage(const TransportException('failed host lookup'), english),
        "You're offline. Check your internet connection and tap to retry.",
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
