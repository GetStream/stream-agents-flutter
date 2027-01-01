import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_agents_voice/src/state/state.dart';
import 'package:stream_agents_voice/src/ui/ui.dart';

void main() {
  VoiceController call({
    bool isStarting = false,
    Duration? lasted,
    bool isMuted = false,
    ToolApprovalRequest? pendingApproval,
  }) {
    final voice = VoiceController.preview(
      isStarting: isStarting,
      isJoined: lasted != null,
      callStartedAt: lasted == null ? null : DateTime.now().subtract(lasted),
      isMuted: isMuted,
      pendingApproval: pendingApproval,
    );
    addTearDown(voice.dispose);
    return voice;
  }

  Future<void> show(
    WidgetTester tester,
    VoiceController voice, {
    bool isVisible = true,
    VoidCallback? onOpenCall,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            VoiceCallBar(voice: voice, isVisible: isVisible, onOpenCall: onOpenCall ?? () {}),
            const Text('The chat'),
          ],
        ),
      ),
    ),
  );

  double chatTop(WidgetTester tester) => tester.getTopLeft(find.text('The chat')).dy;

  testWidgets('the bar shows only while a call connects or is on', (tester) async {
    await show(tester, call());
    expect(find.text('In voice call'), findsNothing);
    expect(chatTop(tester), 0);

    await show(tester, call(isStarting: true));
    expect(find.text('In voice call'), findsOneWidget);
    expect(find.text('Connecting...'), findsOneWidget);
    expect(chatTop(tester), 56);

    await show(tester, call(lasted: const Duration(seconds: 42, milliseconds: 300)));
    expect(find.text('00:42'), findsOneWidget);
  });

  testWidgets('muting from the bar mutes the call, and the bar says so', (tester) async {
    final voice = call(lasted: const Duration(seconds: 42, milliseconds: 300));
    await show(tester, voice);

    await tester.tap(find.byTooltip('Mute'));
    await tester.pump();

    expect(voice.isMuted.value, isTrue);
    expect(find.text('Muted · 00:42'), findsOneWidget);
    expect(find.byTooltip('Unmute'), findsOneWidget);
  });

  testWidgets("a tap on the bar opens the call's screen, a tap on its buttons does not", (
    tester,
  ) async {
    var opened = 0;
    final voice = call(lasted: Duration.zero);
    await show(tester, voice, onOpenCall: () => opened++);

    await tester.tap(find.byTooltip('Mute'));
    expect(opened, 0);

    await tester.tap(find.text('In voice call'));
    expect(opened, 1);
  });

  testWidgets('hanging up from the bar ends the call, and the chat moves up as the bar closes', (
    tester,
  ) async {
    final voice = call(lasted: const Duration(seconds: 42, milliseconds: 300), isMuted: true);
    await show(tester, voice);

    await tester.tap(find.byTooltip('Hang up'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    expect(voice.isJoined.value, isFalse);
    // It goes on showing the call it closes on.
    expect(find.text('Muted · 00:42'), findsOneWidget);
    expect(chatTop(tester), inExclusiveRange(0, 56));

    await tester.pump(const Duration(milliseconds: 280));
    expect(find.text('In voice call'), findsNothing);
    expect(chatTop(tester), 0);
  });

  for (final (name, setting) in [
    ('animations removed', const FakeAccessibilityFeatures(disableAnimations: true)),
    ('Reduce Motion on', const FakeAccessibilityFeatures(reduceMotion: true)),
  ]) {
    testWidgets('the bar closes at once with $name', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = setting;
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final voice = call(lasted: Duration.zero);
      await show(tester, voice);

      await tester.tap(find.byTooltip('Hang up'));
      await tester.pump();

      expect(find.text('In voice call'), findsNothing);
    });
  }

  testWidgets("hanging up from the bar declines a tool's pending question first", (tester) async {
    final voice = call(
      lasted: Duration.zero,
      pendingApproval: ToolApprovalRequest.preview(
        call: const ToolCall(id: 'c1', name: 'send_email', arguments: '{}'),
        approval: const ToolApproval('Send the email?'),
      ),
    );
    final answeredOnTheCall = <bool>[];
    voice.pendingApproval.addListener(() => answeredOnTheCall.add(voice.isJoined.value));
    await show(tester, voice);

    await tester.tap(find.byTooltip('Hang up'));
    await tester.pumpAndSettle();

    expect(answeredOnTheCall, [true]);
  });

  testWidgets('a screen that hangs up as it goes away closes the bar', (tester) async {
    final voice = call(lasted: Duration.zero);
    Widget app({required bool isScreenOpen}) => MaterialApp(
      home: Column(
        children: [
          Material(
            child: VoiceCallBar(voice: voice, onOpenCall: () {}),
          ),
          if (isScreenOpen) _HangsUpOnDispose(voice),
        ],
      ),
    );
    await tester.pumpWidget(app(isScreenOpen: true));

    await tester.pumpWidget(app(isScreenOpen: false));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('In voice call'), findsNothing);
  });

  testWidgets("the bar hides while the call's screen is open", (tester) async {
    final voice = call(lasted: Duration.zero);
    await show(tester, voice, isVisible: false);
    expect(find.text('In voice call'), findsNothing);

    await show(tester, voice);
    expect(find.text('In voice call'), findsOneWidget);
  });
}

class _HangsUpOnDispose extends StatefulWidget {
  const _HangsUpOnDispose(this.voice);

  final VoiceController voice;

  @override
  State<_HangsUpOnDispose> createState() => _HangsUpOnDisposeState();
}

class _HangsUpOnDisposeState extends State<_HangsUpOnDispose> {
  @override
  void dispose() {
    unawaited(widget.voice.hangUp());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
