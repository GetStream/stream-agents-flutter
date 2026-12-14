// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_ui/src/ui/suggestion_card_deck_morph.dart';
import 'package:stream_agents_ui/src/ui/ui.dart';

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
    });

    test('folded, the cards after the third wait right behind it', () {
      expect(frames(0, full: [200, 150, 180, 160]).map((frame) => frame.y), [0, 8, 16, 16]);
      expect(DeckMorph.stackHeight(compact: compact, count: 5), 88);
    });

    test('folded, a short deck is only as tall as its cards', () {
      expect(DeckMorph.stackHeight(compact: compact, count: 1), 72);
      expect(DeckMorph.stackHeight(compact: compact, count: 2), 80);
    });

    test('open, every card is its full height, 12 under the one above', () {
      final list = frames(1);
      expect(list.map((frame) => frame.height), [200, 150, 180]);
      expect(list.map((frame) => frame.y), [0, 212, 374]);
    });

    test('half open, every card is halfway between', () {
      final half = frames(0.5);
      expect(half.map((frame) => frame.height), [136, 111, 126]);
      expect(half.map((frame) => frame.y), [0, 110, 195]);
    });

    test('past either end, the cards stay where that end has them', () {
      expect(frames(-0.3).map((frame) => frame.y), frames(0).map((frame) => frame.y));
      expect(frames(1.4).map((frame) => frame.height), frames(1).map((frame) => frame.height));
    });

    test('a card shorter open than the folded front card never shrinks as the deck opens', () {
      expect(frames(1, full: [40, 200]).map((frame) => frame.height), [72, 200]);
    });
  });

  testWidgets('a tap opens the stack, and an open card picks itself', (tester) async {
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
    final picked = <SuggestionCard>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SuggestionCardDeck(cards: cards, onSelect: picked.add),
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('Show suggestions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Summarize inbox'));

    expect(picked, [cards[1]]);
  });
}
