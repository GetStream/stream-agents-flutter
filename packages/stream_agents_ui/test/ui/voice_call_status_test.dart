import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../support/fake_chat.dart';
import '../support/fake_router.dart';
import '../support/fake_stream_chat.dart';
import '../support/live_engine.dart';
import '../support/session_view.dart';
import '../support/voice_calls.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  const minute = Duration(minutes: 1);
  const ended = VoiceCallOutcome.ended;

  /// What the conversation shows, from top to bottom.
  List<String> shown(WidgetTester tester) {
    final tops = <String, double>{};
    for (final element in find.byType(RichText).evaluate()) {
      final text = (element.widget as RichText).text.toPlainText();
      if (RegExp('^(Voice chat|Question|Answer)').hasMatch(text)) {
        tops[text] = (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dy;
      }
    }
    for (final element in find.byType(EditableText).evaluate()) {
      final text = (element.widget as EditableText).controller.text;
      if (text.startsWith('Question')) {
        tops[text] = (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dy;
      }
    }
    return tops.keys.toList()..sort((a, b) => tops[a]!.compareTo(tops[b]!));
  }

  testWidgets('a call that is over leaves a line that says how it ended', (tester) async {
    final controller = previewOf(messages: [_question(1), _answer(1)]);
    await show(tester, AgentSessionView(controller: controller));

    endVoiceCall(controller, VoiceCallOutcome.failed);
    endVoiceCall(controller, VoiceCallOutcome.cancelled);
    endVoiceCall(controller, ended, const Duration(minutes: 4, seconds: 32));
    endVoiceCall(controller, ended, const Duration(hours: 1, seconds: 5));
    await tester.pump();

    expect(shown(tester), [
      'Question 1',
      'Answer 1',
      'Voice chat failed',
      'Voice chat cancelled',
      'Voice chat · 04:32',
      'Voice chat · 01:00:05',
    ]);
  });

  testWidgets('what is asked after a call goes below its line', (tester) async {
    final controller = previewOf(
      messages: [_question(1), _answer(1)],
      onSend: (_) async => 'Answer 2',
    );
    await show(tester, AgentSessionView(controller: controller));

    endVoiceCall(controller, ended, minute);
    await controller.createResponse('Question 2');
    await tester.pumpAndSettle();

    expect(shown(tester), [
      'Question 1',
      'Answer 1',
      'Voice chat · 01:00',
      'Question 2',
      'Answer 2',
    ]);
  });

  testWidgets('a call before the first question shows above it', (tester) async {
    final controller = previewOf(onSend: (_) async => 'Answer 1');
    await show(tester, AgentSessionView(controller: controller));

    endVoiceCall(controller, ended, minute);
    await tester.pump();
    expect(shown(tester), ['Voice chat · 01:00']);
    expect(find.byType(DefaultSessionEmptyState), findsOneWidget);

    await controller.createResponse('Question 1');
    await tester.pumpAndSettle();
    expect(shown(tester), ['Voice chat · 01:00', 'Question 1', 'Answer 1']);
  });

  testWidgets('a call shows over the suggestion cards of an empty conversation', (tester) async {
    final controller = previewOf();
    await show(tester, AgentSessionView(controller: controller, suggestionCards: const [_card]));

    endVoiceCall(controller, ended, minute);
    await tester.pump();

    expect(find.text('Voice chat · 01:00'), findsOneWidget);
    expect(find.byType(SuggestionCardDeck), findsOneWidget);
  });

  test('a call stays last until something is asked, or another call starts', () async {
    final controller = previewOf(messages: [_question(1), _answer(1)]);
    List<VoiceCallAnchor?> places() => [for (final call in controller.voiceCalls.value) call.after];

    endVoiceCall(controller, ended, minute);
    expect(places(), [null]);

    startVoiceCall(controller);
    const followed = VoiceCallAnchor(questionId: 'q1', messageId: 'a1');
    expect(places(), [followed]);

    endVoiceCall(controller, ended, minute);
    await controller.createResponse('Question 2');
    expect(places(), [followed, const VoiceCallAnchor(questionId: 'q1')]);
  });

  group('what arrives after a call', () {
    late DateTime now;
    late AgentSessionController controller;
    late FakeTestRouter router;
    late FakeChat chat;

    // Sent again until the chat follows the conversation.
    Future<void> receive(String id) => waitUntil(() {
      if (controller.messages.value.any((message) => message.id == id)) return true;
      final message = chatMessage(id, custom: {if (id.startsWith('a')) 'ai_generated': true});
      chat.server.send(chatEvent('message.new', message, cid: cid));
      return false;
    });

    /// A call that is over in an open conversation of [ids], whose time then moves on with [now].
    Future<void> afterCall(List<String> ids, Future<void> Function() body) {
      now = DateTime(2026);
      return withClock(Clock(() => now), () async {
        final started = await startRouter();
        router = started.router;
        chat = await keepConversation(router, started.agents);
        controller = AgentSessionController.create(createSession: started.agents.chat);
        addTearDown(controller.dispose);
        await waitUntil(() => controller.connection.value is SessionConnectionReady);
        for (final id in ids) {
          await receive(id);
        }
        endVoiceCall(controller, ended, minute);
        await body();
      });
    }

    /// Clears the conversation, which then holds [left] when it is read again.
    Future<void> clear({required List<String> left}) async {
      final read = Completer<void>();
      router
        ..page = left
        ..queryGate = read;
      chat.server.send('{"type":"channel.truncated","cid":"$cid"}');
      await waitUntil(() => controller.messages.value.isEmpty);
      read.complete();
      await waitUntil(() => controller.messages.value.length == left.length);
    }

    VoiceCallAnchor? place() => controller.voiceCalls.value.single.after;

    test('goes above its line for half a minute, and below it from then on', () async {
      await afterCall(['a1'], () async {
        now = now.add(const Duration(milliseconds: 29999));
        await receive('a2');
        expect(place(), isNull);

        now = now.add(const Duration(milliseconds: 1));
        await receive('q3');
        expect(place(), const VoiceCallAnchor(messageId: 'a2'));
      });
    });

    test('goes below the lines of two calls in a row', () async {
      await afterCall(['q1', 'a1'], () async {
        endVoiceCall(controller, VoiceCallOutcome.cancelled);

        now = now.add(minute);
        await receive('a2');
        const place = VoiceCallAnchor(questionId: 'q1', messageId: 'a1');
        expect([for (final call in controller.voiceCalls.value) call.after], [place, place]);
      });
    });

    test('leaves its line last when the latest message goes away', () async {
      await afterCall(['a1', 'q2'], () async {
        now = now.add(minute);
        chat.server.send(chatEvent('message.deleted', chatMessage('q2'), cid: cid, hard: true));
        await waitUntil(() => controller.messages.value.length == 1);
        expect(place(), isNull);
      });
    });

    test('goes below its line once the conversation was cleared', () async {
      await afterCall(['q1', 'a1'], () async {
        now = now.add(minute);
        await clear(left: ['new']);
        expect(place(), const VoiceCallAnchor());
      });
    });

    test('leaves its line last when the messages are only read again', () async {
      await afterCall(['q1', 'a1'], () async {
        now = now.add(minute);
        await clear(left: ['q1', 'a1']);
        expect(place(), isNull);
      });
    });

    test('keeps its line with messages that are not loaded any more', () async {
      await afterCall(['q1', 'a1'], () async {
        now = now.add(minute);
        // A full page, so there can be older ones.
        await clear(left: [for (var n = 0; n < 25; n++) 'new$n']);
        expect(place(), const VoiceCallAnchor(questionId: 'q1', messageId: 'a1'));
      });
    });
  });

  testWidgets('the line of a call shows at the end of a conversation longer than the screen', (
    tester,
  ) async {
    final long = AIMessage(id: 'a1', role: MessageRole.assistant, text: 'Answer 1\n\n' * 60);
    final controller = previewOf(messages: [_question(1), long]);
    await show(tester, AgentSessionView(controller: controller));
    await tester.pumpAndSettle();

    endVoiceCall(controller, ended, minute);
    await tester.pumpAndSettle();

    expect(find.text('Voice chat · 01:00').hitTestable(), findsOneWidget);
  });

  testWidgets('a line sits 16 from what is above and below it', (tester) async {
    final controller = previewOf(
      messages: [_question(1), _question(2)],
      onSend: (_) async => 'Answer 3',
    );
    await show(tester, AgentSessionView(controller: controller, showReplyActions: false));

    endVoiceCall(controller, ended, minute);
    await controller.createResponse('Question 3');
    await tester.pumpAndSettle();
    await tester.drag(find.byType(MessageList), const Offset(0, 400));
    await tester.pumpAndSettle();

    final line = tester.getRect(find.byType(VoiceCallStatusView));
    Rect question(int n) => tester.getRect(
      find.ancestor(of: find.text('Question $n'), matching: find.byType(UserMessageItem)),
    );
    expect(line.height, 36);
    expect(line.top - question(2).bottom, 16);
    expect(question(3).top - line.bottom, 16);
  });

  testWidgets('the first call keeps the empty state as it is', (tester) async {
    final controller = previewOf();
    await show(
      tester,
      AgentSessionView(controller: controller, emptyBuilder: (_) => const TextField()),
    );
    await tester.enterText(find.byType(TextField).first, 'kept');
    final before = tester.state(find.byType(TextField).first);

    endVoiceCall(controller, ended, minute);
    await tester.pump();

    expect(tester.state(find.byType(TextField).first), same(before));
  });

  testWidgets('a call hung up as its screen goes away leaves its line', (tester) async {
    final controller = previewOf(messages: [_question(1)]);
    Widget app({required bool isCallOpen}) => MaterialApp(
      home: Scaffold(
        body: Stack(
          children: [
            AgentSessionView(controller: controller),
            if (isCallOpen) _OnDispose(() => endVoiceCall(controller, ended, minute)),
          ],
        ),
      ),
    );
    await tester.pumpWidget(app(isCallOpen: true));

    await tester.pumpWidget(app(isCallOpen: false));
    await tester.pumpAndSettle();

    expect(shown(tester), ['Question 1', 'Voice chat · 01:00']);
  });

  for (final (name, cards) in [
    ('greeting', <SuggestionCard>[]),
    ('suggestion cards', [_card]),
  ]) {
    testWidgets('many calls leave the $name of an empty conversation its room', (tester) async {
      tester.view
        ..physicalSize = const Size(844, 390)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = previewOf();
      await show(tester, AgentSessionView(controller: controller, suggestionCards: cards));

      for (var n = 0; n < 12; n++) {
        endVoiceCall(controller, VoiceCallOutcome.failed);
      }
      endVoiceCall(controller, ended, minute);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Voice chat · 01:00').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('an app draws the line of a call its own way', (tester) async {
    final controller = previewOf(messages: [_question(1)]);
    await show(
      tester,
      AgentSessionView(
        controller: controller,
        voiceCallStatusBuilder: (_, call) => Text('Voice chat of ${call.duration!.inSeconds} s'),
      ),
    );

    endVoiceCall(controller, ended, minute);
    await tester.pump();

    expect(shown(tester), ['Question 1', 'Voice chat of 60 s']);
  });
}

AIMessage _question(int n) => AIMessage(id: 'q$n', role: MessageRole.user, text: 'Question $n');

AIMessage _answer(int n) => AIMessage(id: 'a$n', role: MessageRole.assistant, text: 'Answer $n');

const _card = SuggestionCard(
  id: 'a',
  icon: Icons.map,
  title: 'Plan a trip',
  body: 'Two days by the lake',
  actionTitle: 'Plan it',
  prompt: 'Plan a trip',
);

class _OnDispose extends StatefulWidget {
  const _OnDispose(this.onDispose);

  final VoidCallback onDispose;

  @override
  State<_OnDispose> createState() => _OnDisposeState();
}

class _OnDisposeState extends State<_OnDispose> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
