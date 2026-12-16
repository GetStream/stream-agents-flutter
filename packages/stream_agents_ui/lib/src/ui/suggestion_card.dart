// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'suggestion_card_deck.dart';

/// A suggestion of a [SuggestionCardDeck]: something the agent can do, and the prompt that asks
/// it.
///
/// The folded deck's front card shows its [icon], its [title] and the start of its [body]. Open,
/// every card shows its icon and title, its whole body with [highlight] underlined with dots, and
/// a button titled [actionTitle].
@immutable
class SuggestionCard {
  /// Creates a [SuggestionCard].
  const SuggestionCard({
    required this.id,
    required this.icon,
    required this.title,
    required this.body,
    this.highlight,
    required this.actionTitle,
    required this.prompt,
  });

  /// Unique among the deck's cards.
  final String id;

  /// Shown beside [title] in the accent color, such as `Icons.calendar_today`.
  final IconData icon;

  /// What the agent can do, such as "What's on my calendar today?".
  final String title;

  /// What the agent does for it, in a sentence or two.
  final String body;

  /// Words of [body] to underline with dots on the open card, such as what the agent reads to
  /// answer. Nothing is underlined when they aren't in it.
  final String? highlight;

  /// The label of the open card's button, such as "Check my calendar".
  final String actionTitle;

  /// What to ask the agent. [SuggestionCardDeck.onSelect] hands the card back when its button is
  /// tapped, so send it or put it in a composer from there.
  final String prompt;

  @override
  bool operator ==(Object other) =>
      other is SuggestionCard &&
      other.id == id &&
      other.icon == icon &&
      other.title == title &&
      other.body == body &&
      other.highlight == highlight &&
      other.actionTitle == actionTitle &&
      other.prompt == prompt;

  @override
  int get hashCode => Object.hash(id, icon, title, body, highlight, actionTitle, prompt);

  @override
  String toString() => 'SuggestionCard($id, $title)';
}
