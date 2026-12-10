import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/session_error_state.dart' show userFacingErrorMessage;
import 'package:stream_agents_ui/src/ui/ui.dart';

// Every text as «its name», so a text shown that has no « was not translated.
class _Marked implements AITranslations {
  const _Marked();

  @override
  dynamic noSuchMethod(Invocation invocation) => '«${invocation.memberName}»';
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

    testWidgets('a delegate serves the app\'s locale, and its language for a region without one', (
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

    test('a delegate refuses a key that is not a locale key', () {
      expect(
        () => const AITranslationsDelegate({'en-GB': _British()}).resolve(const Locale('en', 'GB')),
        throwsFlutterError,
      );
    });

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
        status: AIConversationStatus.submitted,
      );
      final working = AgentSessionController.preview(
        messages: [AIMessage(id: 'u1', role: MessageRole.user, text: 'Where is my order?')],
        status: AIConversationStatus.submitted,
        activity: const AIAgentActivity(
          state: AIAgentActivityState.checkingExternalSources,
          skills: ['web_search'],
        ),
      );
      final checking = AgentSessionController.preview(
        messages: [AIMessage(id: 'u1', role: MessageRole.user, text: 'Where is my order?')],
        status: AIConversationStatus.submitted,
        activity: const AIAgentActivity(state: AIAgentActivityState.checkingExternalSources),
      );
      final offline = AgentSessionController.preview(
        isConnected: false,
        isOffline: true,
        error: const TransportException('failed host lookup'),
      );
      addTearDown(shown.dispose);
      addTearDown(answering.dispose);
      addTearDown(working.dispose);
      addTearDown(checking.dispose);
      addTearDown(offline.dispose);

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
              yield properties.hint ?? '';
          }
        }
      }

      // An icon is drawn as a glyph from a private use area.
      bool isIcon(String text) =>
          text.runes.every((rune) => (rune >= 0xE000 && rune <= 0xF8FF) || rune >= 0xF0000);

      final seen = <String>{};
      for (final controller in [shown, answering, working, checking, offline]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AITranslationsScope(
                translations: const _Marked(),
                child: AgentSessionView(
                  controller: controller,
                  onVoicePressed: () {},
                  onDictate: () {},
                  onShare: (_) {},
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
        expect(untranslated, isEmpty, reason: 'for $controller');
        seen.addAll(texts().where((text) => text.contains('«')));
      }
      // So that the views above did show the conversation, its cards and its states.
      for (final text in [
        'copy',
        'copyCode',
        'thoughtFor',
        'toolCallDuration',
        'allow',
        'signInExpired',
        'connectTo',
        'reconnecting',
        'thinking',
        'workingOn',
        'checkingSources',
        'toolFailed',
        'showReasoning',
        'attachedPhoto',
        'removeAttachment',
        'offlineTitle',
        'composerPlaceholder',
      ]) {
        expect(seen.any((shown) => shown.contains('Symbol("$text")')), isTrue, reason: text);
      }
    });
  });

  group('userFacingErrorMessage', () {
    test('says the device is offline when the failure is the network\'s', () {
      expect(
        userFacingErrorMessage(const TransportException('SocketException: Failed host lookup')),
        "You're offline. Check your internet connection and try again.",
      );
      expect(
        userFacingErrorMessage(const RouterException(500, 'internal'), isOffline: true),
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
        userFacingErrorMessage(const RouterException(404, 'no such session')),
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
        userFacingErrorMessage(StateError('raw trace details')),
        "Couldn't connect to the agent.",
      );
      expect(userFacingErrorMessage(null), "Couldn't connect to the agent.");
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

    testWidgets('titles a request by the agent\'s title, then the tool, then Approve action', (
      tester,
    ) async {
      await pumpCard(tester, title: 'Refund the order?', toolName: 'Send money');
      expect(find.text('Refund the order?'), findsOneWidget);

      await pumpCard(tester, toolName: 'Send money');
      expect(find.text('Send money'), findsOneWidget);

      await pumpCard(tester);
      expect(find.text('Approve action'), findsOneWidget);
    });
  });
}
