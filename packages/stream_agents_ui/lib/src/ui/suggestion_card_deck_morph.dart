import 'dart:math' as math;

/// Where the cards of a `SuggestionCardDeck` are at a given progress, from 0 for the stack to 1
/// for the list.
///
/// Each card goes evenly from where it is in the stack to where it is in the list, top and height
/// alike. In the stack every card is compact, the first in front and the next two behind it, each
/// [peek] lower than the one in front, and the rest right behind the third. In the list each is
/// its full height, [spacing] under the one above. So on the way the cards below the first hang
/// tucked under the card above, less and less until they come apart near the end.
// ignore: avoid_classes_with_only_static_members, the deck's geometry as one namespace.
abstract final class DeckMorph {
  /// How far each card behind shows below the one in front of it in the stack.
  static const double peek = 8;

  /// How much narrower each card behind is than the one in front of it, on either side.
  static const double narrowing = 6;

  /// How many cards show behind the first in the stack.
  static const int behind = 2;

  /// Between two cards of the open list.
  static const double spacing = 12;

  /// How many cards in front of the card at [index] show in the stack, 0 for the first.
  static int stackDepth(int index) => index.clamp(0, behind);

  /// The stack's height: the compact first card and the cards peeking out below it.
  static double stackHeight({required double compact, required int count}) =>
      compact + stackDepth(count - 1) * peek;

  /// The share of the way from [start] to [end] that [value] is, held between 0 and 1.
  static double ramp(double value, double start, double end) =>
      ((value - start) / (end - start)).clamp(0, 1);

  /// Each card's top and height at [progress], given each one's [full] height and the compact
  /// height of the stack's front card.
  static List<({double y, double height})> frames({
    required double progress,
    required double compact,
    required List<double> full,
  }) {
    final p = progress.clamp(0.0, 1.0);
    var listBottom = 0.0;
    return [
      for (final (index, natural) in full.indexed)
        () {
          final height = math.max(natural, compact);
          final stackY = stackDepth(index) * peek;
          final listY = index == 0 ? 0.0 : listBottom + spacing;
          listBottom = listY + height;
          return (y: stackY + (listY - stackY) * p, height: compact + (height - compact) * p);
        }(),
    ];
  }
}
