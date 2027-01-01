// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_assistant/agent_chat.dart';
import 'package:flutter_assistant/voice_mode.dart';
import 'package:flutter_assistant/voice_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_voice/stream_agents_voice.dart';

import 'support/fake_sessions.dart';

void main() {
  late FakeSessions sessions;

  setUp(() async => sessions = await FakeSessions.onRouter());
  tearDown(() => sessions.dispose());

  /// Shows a chat with the bar of a call on [voice], whose screen is open.
  Future<VoiceMode> showCall(WidgetTester tester, VoiceController voice) async {
    final chat = AgentChat(null, agents: sessions.agents);
    final mode = VoiceMode(chat, voice: voice);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      mode.dispose();
      await tester.runAsync(() async => chat.dispose());
      voice.dispose();
    });
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [StreamTheme.light()]),
        home: Scaffold(
          body: ListenableBuilder(
            listenable: mode,
            builder: (chatContext, _) {
              context = chatContext;
              return VoiceCallBar(
                voice: voice,
                isVisible: !mode.isScreenOpen,
                onOpenCall: () => mode.openScreen(chatContext),
              );
            },
          ),
        ),
      ),
    );
    // Not awaited: it completes once the screen is closed.
    final _ = mode.openScreen(context);
    await _settle(tester);
    expect(find.byType(VoiceScreen), findsOneWidget);
    return mode;
  }

  testWidgets('the call goes on in the chat, whose bar opens its screen again', (tester) async {
    final voice = VoiceController.preview();
    await showCall(tester, voice);
    final startedAt = voice.callStartedAt.value;

    await tester.tap(find.byTooltip('Open chat'));
    await _settle(tester);
    expect(find.byType(VoiceScreen), findsNothing);
    expect(voice.isJoined.value, isTrue);

    await tester.tap(find.text('In voice call'));
    await _settle(tester);
    expect(find.byType(VoiceScreen), findsOneWidget);
    expect(voice.callStartedAt.value, startedAt);
  });

  testWidgets('going back from a call that is on goes to the chat', (tester) async {
    final voice = VoiceController.preview();
    await showCall(tester, voice);

    await tester.binding.handlePopRoute();
    await _settle(tester);

    expect(voice.isJoined.value, isTrue);
    expect(find.text('In voice call'), findsOneWidget);
  });

  testWidgets('what came in while the person was in the chat does not wait for them on the call', (
    tester,
  ) async {
    final voice = VoiceController.preview(isJoined: true, hasWaitingInChat: true);
    await showCall(tester, voice);

    expect(find.byTooltip('Open chat'), findsOneWidget);
    expect(find.text("I've put something in the chat"), findsNothing);
  });

  testWidgets('going back from a call that still connects hangs up', (tester) async {
    final voice = VoiceController.preview(isStarting: true);
    await showCall(tester, voice);

    await tester.binding.handlePopRoute();
    await _settle(tester);

    expect(voice.isStarting.value, isFalse);
    expect(find.text('In voice call'), findsNothing);
  });

  testWidgets("hanging up on the call's screen goes back to the chat", (tester) async {
    final voice = VoiceController.preview();
    await showCall(tester, voice);

    await tester.tap(find.byTooltip('Hang up'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('Talk'), findsNothing);
    expect(find.byTooltip('Back to chat'), findsNothing);
    await _settle(tester);

    expect(voice.isJoined.value, isFalse);
    expect(find.byType(VoiceScreen), findsNothing);
    expect(find.text('In voice call'), findsNothing);
  });
}

/// Lets the screen come or go. The glow of a call never settles.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}
