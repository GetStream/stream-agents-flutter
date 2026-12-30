import 'dart:async';
import 'dart:io' show HttpOverrides;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_assistant/agent_chat.dart';
import 'package:flutter_assistant/chat_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_voice/stream_agents_voice.dart';

import 'support/fake_sessions.dart';

void main() {
  group('ChatScreen', () {
    late FakeSessions sessions;

    setUp(() async {
      // The test binding answers every request with a 400; these talk to a router on this machine.
      final overrides = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = overrides);
      sessions = await FakeSessions.onRouter();
    });
    tearDown(() => sessions.dispose());

    Future<void> show(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: [StreamTheme.light()]),
          home: Scaffold(
            body: ChatScreen(sessionId: null, onStarted: (_) {}, agents: sessions.agents),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('a starter picked goes into the composer, to send or change', (tester) async {
      await show(tester);

      await tester.tap(find.byType(SuggestionCardDeck));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Check my calendar'));
      await tester.pump();

      expect(_written(tester), "What's on my calendar today?");
      expect(sessions.asked, 0);
      await _leave(tester);
    });

    testWidgets('Think harder asks with a high reasoning effort', (tester) async {
      await show(tester);
      await tester.tap(find.byTooltip('Add attachments'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Think harder'));
      await tester.pumpAndSettle();

      await _ask(tester, 'Plan a weekend');
      await _until(tester, () => sessions.asked == 1);

      expect(sessions.askedBodies.single['reasoning_effort'], 'high');
      await _leave(tester);
    });

    testWidgets('a new conversation keeps its welcome while it opens as a message is written', (
      tester,
    ) async {
      final opened = (await tester.runAsync(() async => Completer<void>()))!;
      sessions.holdSockets(opened.future);
      await show(tester);

      await _write(tester, 'Plan a weekend');

      expect(find.byType(DefaultSessionEmptyState), findsOneWidget);
      expect(_written(tester), 'Plan a weekend');
      await tester.runAsync(() {
        opened.complete();
        return sessions.socket();
      });
      await _leave(tester);
    });

    testWidgets('a new conversation that could not open keeps what is written, with Retry', (
      tester,
    ) async {
      sessions.answer('POST /v1/agents/sessions', 403, {'message': 'not allowed'});
      await show(tester);

      await _write(tester, 'Plan a weekend');
      await _until(tester, () => tester.any(find.text('Retry')));

      expect(_written(tester), 'Plan a weekend');
      await _leave(tester);
    });

    testWidgets('dragging the conversation puts the keyboard away', (tester) async {
      await show(tester);
      await _ask(tester, List.filled(60, 'Plan a weekend').join('\n'));
      await tester.showKeyboard(find.byType(TextField));

      await tester.drag(find.byType(MessageList), const Offset(0, 100));
      await tester.pump();

      expect(tester.testTextInput.isVisible, isFalse);
      await _leave(tester);
    });

    testWidgets('says why the tables of a card cannot be booked', (tester) async {
      sessions.answer('POST /v1/agents/sessions/s1/tools', 403, {'message': 'no more tools'});
      await show(tester);
      await _ask(tester, 'Book a table');

      final chat = tester.widget<AgentChatScope>(find.byType(AgentChatScope)).chat;
      chat.offer('m1', const [(id: 'T4', zone: 'Terrace', seats: 4, available: true)]);
      await _until(tester, () => chat.toolFailure.value != null);

      expect(find.textContaining('no more tools'), findsOneWidget);
      await _leave(tester);
    });
  });
}

String _written(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).controller!.text;

// Off the fake clock, which would hold the session's timers past the test.
Future<void> _write(WidgetTester tester, String text) async {
  final field = tester.widget<TextField>(find.byType(TextField));
  await tester.runAsync(() async => field.controller!.text = text);
  await tester.pump();
}

Future<void> _ask(WidgetTester tester, String question) async {
  await _write(tester, question);
  await tester.runAsync(() => tester.tap(find.byTooltip('Send')));
  await _until(tester, () => tester.any(find.byType(MessageList)));
  // The agent goes on thinking, so the screen never settles.
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _until(WidgetTester tester, bool Function() done) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (!done()) {
    if (DateTime.now().isAfter(deadline)) fail('Waited for 5 seconds.');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump();
  }
}

// Closes the conversation, and waits out the timers of its requests.
Future<void> _leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pump(const Duration(seconds: 31));
}
