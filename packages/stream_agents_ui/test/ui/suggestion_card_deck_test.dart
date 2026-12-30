import 'dart:async';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_agents_ui/src/ui/suggestion_card_deck_morph.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

import '../support/fake_router.dart';

const cards = [
  SuggestionCard(
    id: 'calendar',
    icon: Icons.calendar_today,
    title: "What's on my calendar today?",
    body: "List today's meetings with their times.",
    actionTitle: 'Check my calendar',
    prompt: "What's on my calendar today?",
  ),
  SuggestionCard(
    id: 'inbox',
    icon: Icons.inbox,
    title: 'Catch me up on my inbox',
    body: 'Sum up the unread emails that need a reply.',
    actionTitle: 'Summarize inbox',
    prompt: 'Catch me up on my inbox',
  ),
];

// The folded stack, which reads its front card.
final stack = find.bySemanticsLabel('${cards.first.title}\n${cards.first.body}');

void main() {
  // A front card 72 tall folded, and three cards 200, 150 and 180 tall open.
  const compact = 72.0;
  const full = [200.0, 150.0, 180.0];

  List<({double y, double height})> frames(double progress, {List<double> full = full}) =>
      DeckMorph.frames(progress: progress, compact: compact, full: full);

  group('DeckMorph', () {
    test('folded, every card is compact and the next two peek out below the first', () {
      final stack = frames(0);
      expect(stack.map((frame) => frame.height), [72, 72, 72]);
      expect(stack.map((frame) => frame.y), [0, 8, 16]);
      expect(DeckMorph.stackHeight(compact: compact, count: 3), 88);
      expect(DeckMorph.stackHeight(compact: compact, count: 2), 80);
      expect(DeckMorph.stackHeight(compact: compact, count: 1), 72);
    });

    test('folded, the cards after the third wait right behind it', () {
      expect(frames(0, full: [200, 150, 180, 160]).map((frame) => frame.y), [0, 8, 16, 16]);
      expect(DeckMorph.stackHeight(compact: compact, count: 5), 88);
    });

    test('open, every card is its full height, 12 under the one above', () {
      final list = frames(1);
      expect(list.map((frame) => frame.height), [200, 150, 180]);
      expect(list.map((frame) => frame.y), [0, 212, 374]);
    });

    test('past either end, the cards stay where that end has them', () {
      expect(frames(-0.3).map((frame) => frame.y), frames(0).map((frame) => frame.y));
      expect(frames(1.4).map((frame) => frame.height), frames(1).map((frame) => frame.height));
    });

    test('a card shorter open than the folded front card never shrinks as the deck opens', () {
      expect(frames(1, full: [40, 200]).map((frame) => frame.height), [72, 200]);
    });
  });

  testWidgets('a tap opens the stack, and picking an open card folds it', (tester) async {
    final picked = <SuggestionCard>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SuggestionCardDeck(cards: cards, onSelect: picked.add),
        ),
      ),
    );

    await tester.tap(stack);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Summarize inbox'));
    await tester.pumpAndSettle();

    expect(picked, [cards[1]]);
    expect(stack, findsOneWidget);
  });

  testWidgets('a single card opens too, and two quick taps pick it once', (tester) async {
    final picked = <SuggestionCard>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SuggestionCardDeck(cards: cards.sublist(0, 1), onSelect: picked.add),
        ),
      ),
    );

    await tester.tap(stack);
    await tester.pumpAndSettle();
    expect(picked, isEmpty);

    await tester.tap(find.text('Check my calendar'));
    await tester.tap(find.text('Check my calendar'));
    await tester.pumpAndSettle();
    expect(picked, [cards.first]);
    expect(stack, findsOneWidget);
  });

  testWidgets('pulling the open list down past its top folds it', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SuggestionCardDeck(cards: cards, onSelect: (_) {}),
        ),
      ),
    );

    await tester.tap(stack);
    await tester.pumpAndSettle();
    expect(stack, findsNothing);

    await tester.fling(find.byType(SuggestionCardDeck), const Offset(0, 500), 2000);
    await tester.pumpAndSettle();
    expect(stack, findsOneWidget);
  });

  testWidgets('a pull longer than the deck is tall keeps the cards in view', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height: 300,
              child: SuggestionCardDeck(cards: cards, onSelect: (_) {}),
            ),
          ),
        ),
      ),
    );
    await tester.tap(stack);
    await tester.pumpAndSettle();

    final finger = await tester.startGesture(const Offset(400, 50));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, 50));
      await tester.pump();
    }
    expect(find.text(cards.first.title), findsWidgets);

    await finger.up();
    await tester.pumpAndSettle();
    expect(stack, findsOneWidget);
  });

  testWidgets('a flick back to the top of the list keeps the cards in view', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height: 200,
              child: SuggestionCardDeck(cards: cards, onSelect: (_) {}),
            ),
          ),
        ),
      ),
    );
    await tester.tap(stack);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(SuggestionCardDeck), const Offset(0, -500));
    await tester.pumpAndSettle();

    await tester.flingFrom(const Offset(400, 50), const Offset(0, 50), 4000);
    do {
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.text(cards.first.title), findsWidgets);
    } while (tester.binding.hasScheduledFrame);
  }, variant: TargetPlatformVariant.mobile());

  testWidgets('a tap opens the stack again after a quick pull folds the list', (tester) async {
    final controller = ExpansibleController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SuggestionCardDeck(cards: cards, onSelect: (_) {}, controller: controller),
        ),
      ),
    );
    controller.expand();
    await tester.pumpAndSettle();

    await tester.flingFrom(const Offset(400, 50), const Offset(0, 500), 2000);
    // At a phone's frame rate: longer steps skip the start of the spring back.
    await tester.pumpAndSettle(const Duration(milliseconds: 16));
    expect(controller.isExpanded, isFalse);

    await tester.tapAt(tester.getCenter(find.text(cards.first.title).first));
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isTrue);
  }, variant: TargetPlatformVariant.mobile());

  testWidgets('a screen reader opens the stack, and its controller closes it', (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = ExpansibleController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SuggestionCardDeck(cards: cards, onSelect: (_) {}, controller: controller),
        ),
      ),
    );

    tester.semantics.tap(find.semantics.byHint('Show suggestions'));
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isTrue);
    expect(stack, findsNothing);

    controller.collapse();
    await tester.pumpAndSettle();
    expect(stack, findsOneWidget);
    semantics.dispose();
  });

  testWidgets('while composing, the stack takes no taps', (tester) async {
    final controller = ExpansibleController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SuggestionCardDeck(
            cards: cards,
            onSelect: (_) {},
            controller: controller,
            isComposing: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(stack, findsNothing);
    await tester.tap(find.byType(SuggestionCardDeck), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isFalse);
  });

  testWidgets('the stack takes taps once its cards are back after writing', (tester) async {
    Future<void> pump({required bool isComposing}) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SuggestionCardDeck(cards: cards, onSelect: (_) {}, isComposing: isComposing),
        ),
      ),
    );
    await pump(isComposing: true);
    await pump(isComposing: false);
    await tester.pump(const Duration(milliseconds: 50));
    expect(stack, findsNothing);

    await tester.pumpAndSettle();
    expect(stack, findsOneWidget);
  });

  testWidgets('writing folds an open deck', (tester) async {
    final controller = ExpansibleController()..expand();
    addTearDown(controller.dispose);
    Widget deck({required bool isComposing}) => MaterialApp(
      home: Scaffold(
        body: SuggestionCardDeck(
          cards: cards,
          onSelect: (_) {},
          controller: controller,
          isComposing: isComposing,
        ),
      ),
    );
    await tester.pumpWidget(deck(isComposing: false));

    await tester.pumpWidget(deck(isComposing: true));
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isFalse);
  });

  testWidgets('in AgentSessionView, a picked card fills the composer and the cards hide until it '
      'is empty', (tester) async {
    final sent = <String>[];
    final preview = AgentSessionController.preview(
      onSend: (text) async {
        sent.add(text);
        return 'On it.';
      },
    );
    addTearDown(preview.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AgentSessionView(
            controller: preview,
            suggestions: const ['A chip'],
            suggestionCards: cards,
          ),
        ),
      ),
    );
    expect(find.text('A chip'), findsNothing);

    await tester.tap(stack);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Summarize inbox'));
    await tester.pumpAndSettle();
    expect(preview.composer.text, 'Catch me up on my inbox');
    expect(
      FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<MessageComposer>(),
      isNotNull,
    );
    expect(sent, isEmpty);
    expect(find.text('How can I help?').hitTestable(), findsOneWidget);
    expect(find.text('Summarize inbox').hitTestable(), findsNothing);
    expect(stack, findsNothing);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(stack, findsOneWidget);

    await preview.createResponse('Catch me up on my inbox');
    await tester.pumpAndSettle();
    expect(find.byType(SuggestionCardDeck), findsNothing);
  });

  testWidgets(
    'in AgentSessionView, a focused composer hides the cards under a keyboard until a tap beside it',
    (tester) async {
      final preview = AgentSessionController.preview(onSend: (_) async => 'On it.');
      addTearDown(preview.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AgentSessionView(controller: preview, suggestionCards: cards),
          ),
        ),
      );

      await tester.showKeyboard(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(stack, findsOneWidget);

      addTearDown(tester.view.resetViewInsets);
      tester.view.viewInsets = const FakeViewPadding(bottom: 180);
      await tester.pumpAndSettle();
      expect(stack, findsOneWidget);

      tester.view.viewInsets = const FakeViewPadding(bottom: 900);
      await tester.pumpAndSettle();
      expect(stack, findsNothing);

      await tester.tap(find.text('How can I help?'));
      await tester.pumpAndSettle();
      expect(stack, findsOneWidget);
    },
  );

  testWidgets(
    'in AgentSessionView, a picked prompt stays in the composer when the conversation fails to open',
    (tester) async {
      final overrides = HttpOverrides.current;
      addTearDown(() => HttpOverrides.global = overrides);
      HttpOverrides.global = null;
      late FakeTestRouter router;
      late StreamAgents agents;
      late AgentSessionController preview;
      await tester.runAsync(() async {
        router = await FakeTestRouter.start();
        agents = StreamAgents(url: router.url, customerId: 'acme')
          ..setUser(const StreamUser(id: 'ada'), token: () async => 'token');
        preview = AgentSessionController.create(
          createSession: agents.chat,
          startsImmediately: false,
        );
      });
      addTearDown(agents.close);
      addTearDown(() => tester.runAsync(router.close));
      addTearDown(preview.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AgentSessionView(controller: preview, suggestionCards: cards),
          ),
        ),
      );

      await tester.tap(stack);
      await tester.pumpAndSettle();
      await tester.runAsync(router.close);
      await tester.tap(find.text('Summarize inbox'));
      unawaited(preview.open().then<void>((_) {}, onError: (Object _) {}));
      await pumpUntil(tester, () => preview.connection.value is SessionConnectionFailed);
      await tester.pumpAndSettle();

      expect(preview.composer.text, 'Catch me up on my inbox');
    },
  );
}
