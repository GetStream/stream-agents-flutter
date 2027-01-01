import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../support/fake_speech.dart';
import '../support/voice_calls.dart';

// Every text as «its name», so a text shown that has no « was not translated.
class _Marked implements AITranslations {
  const _Marked();

  @override
  dynamic noSuchMethod(Invocation invocation) => '«${invocation.memberName}»';
}

class _CopyLabel extends StatelessWidget {
  const _CopyLabel();

  @override
  Widget build(BuildContext context) => Text(AITranslations.of(context).copy);
}

class _British extends DefaultAITranslations {
  const _British();

  @override
  String get copy => 'Copy (GB)';
}

class _Dutch extends DefaultAITranslations {
  const _Dutch();

  @override
  String get copy => 'Kopiëren';

  @override
  String get offlineError => 'Je bent offline.';

  @override
  String get connectionFailed => 'Kon de agent niet bereiken.';

  @override
  String toolName(String name) => name == 'get_weather' ? 'Weer ophalen' : super.toolName(name);
}

// Names no tool, so the views fall back to their generic labels.
class _Nameless extends DefaultAITranslations {
  const _Nameless();

  @override
  String toolName(String name) => ' ';
}

void main() {
  group('AITranslations', () {
    final reply = AIMessage(id: 'a1', role: MessageRole.assistant, text: 'It ships today.');

    Future<void> pumpReply(
      WidgetTester tester, {
      Locale locale = const Locale('en', 'US'),
      Map<String, AITranslations> delegated = const {},
      AITranslations? scoped,
    }) {
      Widget view = AssistantMessageItem(message: reply);
      if (scoped != null) view = AITranslationsScope(translations: scoped, child: view);
      return tester.pumpWidget(
        MaterialApp(
          locale: locale,
          supportedLocales: const [Locale('en', 'US'), Locale('en', 'GB')],
          localizationsDelegates: [
            AITranslationsDelegate(delegated),
            DefaultMaterialLocalizations.delegate,
            DefaultWidgetsLocalizations.delegate,
          ],
          home: Scaffold(body: view),
        ),
      );
    }

    testWidgets('shows English without a delegate entry or a scope', (tester) async {
      await pumpReply(tester, locale: const Locale('en', 'GB'));

      expect(find.byTooltip('Copy'), findsOneWidget);
    });

    testWidgets("a delegate serves the app's locale, and its language for a region without one", (
      tester,
    ) async {
      await pumpReply(
        tester,
        locale: const Locale('en', 'GB'),
        delegated: const {'en_GB': _British(), 'en': _Dutch()},
      );
      expect(find.byTooltip('Copy (GB)'), findsOneWidget);

      await pumpReply(tester, delegated: const {'en_GB': _British(), 'en': _Dutch()});
      expect(find.byTooltip('Kopiëren'), findsOneWidget);
    });

    testWidgets('a scope outranks the delegate', (tester) async {
      await pumpReply(
        tester,
        locale: const Locale('en', 'GB'),
        delegated: const {'en_GB': _British()},
        scoped: const _Dutch(),
      );

      expect(find.byTooltip('Kopiëren'), findsOneWidget);
    });

    testWidgets("names a tool call without a title in the app's language", (tester) async {
      Future<void> pumpCall(AIToolCallPart call, {AITranslations? scoped}) {
        Widget view = AIToolCallView(call: call);
        if (scoped != null) view = AITranslationsScope(translations: scoped, child: view);
        return tester.pumpWidget(MaterialApp(home: Scaffold(body: view)));
      }

      const untitled = AIToolCallPart(
        id: 't1',
        name: 'get_weather',
        status: AIToolCallStatus.completed,
      );
      await pumpCall(untitled);
      expect(find.text('Get weather'), findsOneWidget);

      await pumpCall(untitled, scoped: const _Dutch());
      expect(find.text('Weer ophalen'), findsOneWidget);

      // A tool the translation doesn't name falls back to the English words of its super.
      await pumpCall(untitled.copyWith(name: 'search_flights'), scoped: const _Dutch());
      expect(find.text('Search flights'), findsOneWidget);

      // The agent's own title is shown as it wrote it.
      await pumpCall(
        untitled.copyWith(displayTitle: 'Checking the forecast'),
        scoped: const _Dutch(),
      );
      expect(find.text('Checking the forecast'), findsOneWidget);
      expect(find.text('Weer ophalen'), findsNothing);

      // A running call without a title says what it is doing, with the tool's name under it.
      const progress =
          '{"type":"tool_call.progress","turn_id":"t1","tool_call_id":"c1","tool":"get_weather",'
          '"status":"in_progress","progress":"Fetching forecast..."}';
      var conversation = const Conversation();
      for (final json in ['{"type":"responding","turn_id":"t1"}', progress]) {
        conversation = conversation.apply(AgentEvent.tryParse(json)!);
      }
      final running = AIToolCallPart.latestAnswer(conversation, startedAt: {}).single;
      await pumpCall(running, scoped: const _Dutch());
      expect(find.text('Fetching forecast...'), findsOneWidget);
      expect(find.text('Weer ophalen'), findsOneWidget);
      expect(find.text('Get weather'), findsNothing);
    });

    testWidgets('titles a tool call by its progress while it runs, with what it is under it', (
      tester,
    ) async {
      Future<void> pumpCall(AIToolCallPart call, {AITranslations? scoped}) {
        Widget view = AIToolCallView(call: call);
        if (scoped != null) view = AITranslationsScope(translations: scoped, child: view);
        return tester.pumpWidget(MaterialApp(home: Scaffold(body: view)));
      }

      const running = AIToolCallPart(id: 't1', name: 'get_weather');

      // The agent's title goes under the progress, and the tool's name shows nowhere.
      await pumpCall(running.copyWith(displayTitle: 'Checking the forecast', progress: 'Fetching'));
      expect(find.text('Fetching'), findsOneWidget);
      expect(find.text('Checking the forecast'), findsOneWidget);
      expect(find.text('Get weather'), findsNothing);

      // Progress that says the same as the title shows once.
      await pumpCall(running.copyWith(displayTitle: 'Fetching', progress: ' Fetching '));
      expect(find.text('Fetching'), findsOneWidget);

      // A summary goes under the progress, rather than the call's name.
      await pumpCall(running.copyWith(progress: 'Fetching', summary: 'Halfway there'));
      expect(find.text('Halfway there'), findsOneWidget);
      expect(find.text('Get weather'), findsNothing);

      // Once over, the progress is no longer the title.
      await pumpCall(running.copyWith(progress: 'Fetching', status: AIToolCallStatus.completed));
      expect(find.text('Get weather'), findsOneWidget);
      expect(find.text('Fetching'), findsNothing);

      // A declined call keeps its name and says so, whatever it was doing.
      await pumpCall(
        running.copyWith(
          progress: 'Fetching',
          approval: const AIToolApproval(decision: AIToolApprovalDecision.declined),
        ),
      );
      expect(find.text('Cancelled'), findsWidgets);
      expect(find.text('Get weather'), findsOneWidget);
      expect(find.text('Fetching'), findsNothing);

      // Without a name, the row says it is a tool call.
      await pumpCall(const AIToolCallPart(id: 't2', name: '', status: AIToolCallStatus.completed));
      expect(find.text('Tool call'), findsOneWidget);
      await pumpCall(
        running.copyWith(status: AIToolCallStatus.completed),
        scoped: const _Nameless(),
      );
      expect(find.text('Tool call'), findsOneWidget);
    });

    testWidgets("the chat's approval card names an untitled tool in the app's language", (
      tester,
    ) async {
      Future<void> pumpApproval(AITranslations translations) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AITranslationsScope(
              translations: translations,
              child: AIMessagePartsView(
                parts: [
                  MessagePart(
                    id: 't1',
                    kind: MessagePartKind.toolCall,
                    payload: const {
                      'id': 't1',
                      'name': 'get_weather',
                      'status': 'awaiting_approval',
                      'approval': {'message': 'Shares your location.'},
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await pumpApproval(const _Dutch());
      expect(
        find.descendant(of: find.byType(ToolApprovalCard), matching: find.text('Weer ophalen')),
        findsOneWidget,
      );

      // A translation that names no tool shows the generic request.
      await pumpApproval(const _Nameless());
      expect(find.text('Approve action'), findsOneWidget);
    });

    testWidgets('a scope given other translations rebuilds the views, and the same ones do not', (
      tester,
    ) async {
      // The child is const, so only the scope's notification rebuilds it.
      Future<void> pumpScope(AITranslations translations) => tester.pumpWidget(
        MaterialApp(
          home: AITranslationsScope(translations: translations, child: const _CopyLabel()),
        ),
      );
      await pumpScope(const _British());
      expect(find.text('Copy (GB)'), findsOneWidget);

      await pumpScope(const _Dutch());
      expect(find.text('Kopiëren'), findsOneWidget);

      const scope = AITranslationsScope(translations: _Dutch(), child: SizedBox());
      expect(
        const AITranslationsScope(
          translations: _Dutch(),
          child: SizedBox(),
        ).updateShouldNotify(scope),
        isFalse,
      );
    });

    test(
      'a delegate takes a key in any case or BCP-47 form, and refuses one that is no locale',
      () {
        for (final key in ['en-GB', 'en_gb', 'EN-gb']) {
          expect(
            AITranslationsDelegate({key: const _British()}).resolve(const Locale('en', 'GB')),
            isA<_British>(),
            reason: key,
          );
        }
        expect(
          () =>
              const AITranslationsDelegate({'en_British': _British()}).resolve(const Locale('en')),
          throwsFlutterError,
        );
      },
    );

    testWidgets('every text the chat shows comes from the translations or the conversation', (
      tester,
    ) async {
      const said = {
        'Where is my order?',
        'It ships today.',
        'A-1042',
        'Checked the courier',
        'Looked up the order',
        'Send money',
        'Refunds the order.',
        'Sign in to Linear',
        'Linear',
        'Connect your Linear account',
        'Connect Gmail',
        'receipt.jpg',
        'Think harder',
      };
      final shown = AgentSessionController.preview(
        messages: [
          AIMessage(id: 'u1', role: MessageRole.user, text: 'Where is my order?'),
          AIMessage(
            id: 'a1',
            role: MessageRole.assistant,
            text: 'It ships today.\n\n```\nA-1042\n```',
            parts: [
              MessagePart(
                id: 'r1',
                kind: MessagePartKind.reasoning,
                payload: const {
                  'id': 'r1',
                  'status': 'completed',
                  'summary': 'Checked the courier',
                  'duration_ms': 3000,
                },
              ),
              MessagePart(
                id: 't1',
                kind: MessagePartKind.toolCall,
                payload: const {
                  'id': 't1',
                  'name': 'lookup_order',
                  'display_title': 'Looked up the order',
                  'status': 'failed',
                  'duration_ms': 250,
                },
              ),
            ],
          ),
          AIMessage(
            id: 'a2',
            role: MessageRole.assistant,
            text: '',
            parts: [
              MessagePart(
                id: 't2',
                kind: MessagePartKind.toolCall,
                payload: const {
                  'id': 't2',
                  'name': 'send_money',
                  'display_title': 'Send money',
                  'status': 'awaiting_approval',
                  'approval': {'message': 'Refunds the order.'},
                },
              ),
            ],
          ),
          AIMessage(
            id: 'a3',
            role: MessageRole.assistant,
            text: '',
            parts: [
              MessagePart(
                id: 't3',
                kind: MessagePartKind.toolCall,
                payload: const {
                  'id': 't3',
                  'name': 'linear__list_issues',
                  'display_title': 'Sign in to Linear',
                  'status': 'awaiting_authorization',
                  'authorization': {
                    'title': 'Connect your Linear account',
                    'provider_name': 'Linear',
                    'url': 'https://auth.example/linear',
                  },
                },
              ),
            ],
          ),
          AIMessage(
            id: 'a4',
            role: MessageRole.assistant,
            text: '',
            parts: [
              MessagePart(
                id: 't4',
                kind: MessagePartKind.toolCall,
                payload: const {
                  'id': 't4',
                  'name': 'gmail__search',
                  'display_title': 'Connect Gmail',
                  'status': 'awaiting_authorization',
                  'authorization': {
                    'title': 'Connect Gmail',
                    'url': 'https://auth.example/gmail',
                    'expires_at': '2020-01-01T00:00:00Z',
                  },
                },
              ),
            ],
          ),
        ],
        isReconnecting: true,
        composer: MessageComposerController()
          ..addAttachments([
            ComposerAttachment.fromLoader(name: 'receipt.jpg', readBytes: () async => Uint8List(0)),
          ]),
        onSignIn: (_) async => true,
        onRate: (_, _) async {},
      );
      final answering = AgentSessionController.preview(
        messages: [AIMessage(id: 'u1', role: MessageRole.user, text: 'Where is my order?')],
        status: const ThinkingStatusThinking(),
      );
      final working = AgentSessionController.preview(
        messages: [AIMessage(id: 'u1', role: MessageRole.user, text: 'Where is my order?')],
        status: const ThinkingStatusThinking(skills: ['web_search'], isWorking: true),
        activeToolCalls: [
          AIToolCallPart(
            id: 't5',
            name: 'get_location',
            displayTitle: 'Send money',
            status: AIToolCallStatus.awaitingApproval,
            startedAt: DateTime.now(),
            timeout: const Duration(minutes: 5),
          ),
        ],
      );
      final checking = AgentSessionController.preview(
        messages: [AIMessage(id: 'u1', role: MessageRole.user, text: 'Where is my order?')],
        status: const ThinkingStatusThinking(isWorking: true),
      );
      final offline = AgentSessionController.preview(
        isOffline: true,
        connection: const SessionConnectionFailed(
          message: 'failed host lookup',
          cause: TransportException('failed host lookup'),
          isOffline: true,
        ),
      );
      final unreadPhoto = AgentSessionController.preview(
        messages: [AIMessage(id: 'u1', role: MessageRole.user, text: 'Where is my order?')],
        status: ThinkingStatusError(
          message: const UnreadablePhotosException(['receipt.jpg']).message,
          cause: const UnreadablePhotosException(['receipt.jpg']),
          canRetry: false,
        ),
      );
      addTearDown(unreadPhoto.dispose);
      final withOptions = AgentSessionController.preview(
        messages: [AIMessage(id: 'u1', role: MessageRole.user, text: 'Where is my order?')],
        composer: MessageComposerController(
          chatOptions: const [ChatOption(id: 'think_harder', title: 'Think harder')],
        ),
      );
      addTearDown(withOptions.dispose);
      addTearDown(shown.dispose);
      addTearDown(answering.dispose);
      addTearDown(working.dispose);
      addTearDown(checking.dispose);
      addTearDown(offline.dispose);

      // A label under ExcludeSemantics is never read out.
      bool readOut(Element element) =>
          element.findAncestorWidgetOfExactType<ExcludeSemantics>()?.excluding != true;

      Iterable<String> texts() sync* {
        for (final element in tester.allElements) {
          switch (element.widget) {
            case Text(:final data?):
              yield data;
            case Text(:final textSpan?):
              yield textSpan.toPlainText();
            case RichText(:final text):
              yield text.toPlainText();
            case Tooltip(:final message?):
              yield message;
            case Semantics(:final properties) when readOut(element):
              yield properties.label ?? '';
              yield properties.value ?? '';
              yield properties.hint ?? '';
          }
        }
      }

      // What is left of a text once the translations' markers and what the agent said are out:
      // words there were not translated, as in '${t.retry} now'.
      // A modal's barrier is named by Flutter's MaterialLocalizations, which the app translates.
      const material = DefaultMaterialLocalizations();
      final flutters = {
        material.scrimLabel,
        material.dialogLabel,
        material.modalBarrierDismissLabel,
      };
      final longestFirst = [...said, ...flutters]..sort((a, b) => b.length.compareTo(a.length));
      String withoutTranslated(String text) => longestFirst.fold(
        text.replaceAll(RegExp('«[^»]*»'), ''),
        (rest, words) => rest.replaceAll(words, ''),
      );
      bool hasWords(String text) => RegExp(r'\p{L}', unicode: true).hasMatch(text);

      // An icon is drawn as a glyph from a private use area.
      bool isIcon(String text) =>
          text.runes.every((rune) => (rune >= 0xE000 && rune <= 0xF8FF) || rune >= 0xF0000);

      final seen = <String>{};
      void sweep(String what) {
        final untranslated = texts()
            .map((text) => text.trim())
            .where((text) => !isIcon(text) && hasWords(withoutTranslated(text)))
            .toSet();
        expect(untranslated, isEmpty, reason: 'for $what');
        seen.addAll(texts().where((text) => text.contains('«')));
      }

      Future<void> show(Widget child) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AITranslationsScope(translations: const _Marked(), child: child),
            ),
          ),
        );
        await tester.pump();
      }

      for (final controller in [shown, answering, working, checking, offline, unreadPhoto]) {
        await show(AgentSessionView(controller: controller, onShare: (_) {}));
        sweep('$controller');
      }

      await show(
        const UserMessageItem(
          text: '',
          attachments: [MessageAttachment.image(), MessageAttachment.image()],
        ),
      );
      sweep('sent images');
      await tester.drag(find.byType(UserMessageItem), const Offset(-200, 0));
      await tester.pump();
      sweep('sent images swiped');

      // Dictating, transcribing, then the composer's attach menu.
      installFakeSpeech();
      await show(
        AgentSessionView(controller: withOptions, onPickAttachments: (_, _) async => null),
      );
      await tester.tap(find.byTooltip('«Symbol("startDictation")»'));
      await tester.pump();
      sweep('dictating');
      await tester.tap(find.byTooltip('«Symbol("stopDictation")»'));
      await tester.pump();
      sweep('transcribing');
      await tester.tap(find.byTooltip('«Symbol("cancelDictation")»'));
      await tester.pump();
      await tester.tap(find.byTooltip('«Symbol("addAttachment")»'));
      await tester.pumpAndSettle();
      sweep('the attach menu');

      final empty = AgentSessionController.preview();
      addTearDown(empty.dispose);
      await show(AgentSessionView(controller: empty));
      sweep('no messages yet');
      for (final outcome in VoiceCallOutcome.values) {
        endVoiceCall(empty, outcome);
      }
      await tester.pump();
      sweep('voice calls');

      final connecting = AgentSessionController.preview(
        connection: const SessionConnectionConnecting(),
      );
      addTearDown(connecting.dispose);
      await show(AgentSessionView(controller: connecting));
      sweep('connecting');

      await show(
        SessionErrorState(
          failed: const SessionConnectionFailed(message: ''),
          onRetry: () {},
        ),
      );
      sweep('a failure without a message');
      // So that the views above did show the conversation, its cards and its states.
      for (final text in [
        'voiceCallEnded',
        'voiceCallCancelled',
        'voiceCallFailed',
        'copy',
        'copyCode',
        'thoughtFor',
        'toolCallDuration',
        'toolAwaitingApproval',
        'toolSecondsLeft',
        'toolAwaitingSignIn',
        'allow',
        'signInExpired',
        'connectTo',
        'reconnecting',
        'connecting',
        'thinking',
        'workingOn',
        'checkingSources',
        'toolFailed',
        'showReasoning',
        'attachedPhoto',
        'imageCount',
        'imagePosition',
        'imageLabel',
        'offlineTitle',
        'composerPlaceholder',
        'photosNotRead',
        'stopDictation',
        'cancelDictation',
        'transcribing',
        'addAttachment',
        'photos',
        'connectionFailed',
        'startDictation',
        'retry',
        'emptyTitle',
        'emptyMessage',
      ]) {
        expect(seen.any((shown) => shown.contains('Symbol("$text")')), isTrue, reason: text);
      }
    });
  });

  test('DefaultAITranslations names a tool by its raw name in English words', () {
    const english = DefaultAITranslations();
    expect(english.toolName('get_weather'), 'Get weather');
    expect(english.toolName('searchPortfolio'), 'Search portfolio');
    expect(english.toolName('fetch-user-profile'), 'Fetch user profile');
    expect(english.toolName('getHTTPResponse'), 'Get http response');
    expect(english.toolName(''), '');
  });

  group('userFacingErrorMessage', () {
    const english = DefaultAITranslations();

    test("says the device is offline when the failure is the network's", () {
      expect(
        userFacingErrorMessage(
          const TransportException('SocketException: Failed host lookup'),
          translations: english,
        ),
        "You're offline. Check your internet connection and try again.",
      );
      expect(
        userFacingErrorMessage(
          const RouterException(500, 'internal'),
          isOffline: true,
          translations: english,
        ),
        "You're offline. Check your internet connection and try again.",
      );
      expect(
        userFacingErrorMessage(
          const TransportException('failed host lookup'),
          translations: const _Dutch(),
        ),
        'Je bent offline.',
      );
    });

    test('shows what the router or the agent said as it was written', () {
      expect(
        userFacingErrorMessage(
          const RouterException(404, 'no such session'),
          translations: english,
        ),
        'the router answered 404: no such session',
      );
      expect(
        userFacingErrorMessage(
          ReportedException(message: 'Model overloaded'),
          translations: const _Dutch(),
        ),
        'Model overloaded',
      );
    });

    test('falls back to the translations when nothing can be shown', () {
      expect(
        userFacingErrorMessage(StateError('raw trace details'), translations: english),
        "Couldn't connect to the agent.",
      );
      expect(userFacingErrorMessage(null, translations: english), "Couldn't connect to the agent.");
      expect(
        userFacingErrorMessage(StateError('raw trace details'), translations: const _Dutch()),
        'Kon de agent niet bereiken.',
      );
    });
  });

  group('ToolApprovalCard', () {
    Future<void> pumpCard(WidgetTester tester, {String? title, String? toolName}) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ToolApprovalCard(
                approval: AIToolApproval(title: title),
                toolName: toolName,
              ),
            ),
          ),
        );

    testWidgets("titles a request by the agent's title, then the tool, then Approve action", (
      tester,
    ) async {
      await pumpCard(tester, title: 'Refund the order?', toolName: 'Send money');
      expect(find.text('Refund the order?'), findsOneWidget);

      await pumpCard(tester, toolName: 'Send money');
      expect(find.text('Send money'), findsOneWidget);

      await pumpCard(tester);
      expect(find.text('Approve action'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ToolApprovalCard.fromRequest(
              request: ToolApprovalRequest.preview(
                call: const ToolCall(id: 'call-1', name: 'web_search', arguments: '{}'),
                approval: const ToolApproval(''),
              ),
            ),
          ),
        ),
      );
      // The tool's name, as AITranslations.toolName gives it.
      expect(find.text('Web search'), findsOneWidget);
    });
  });
}
