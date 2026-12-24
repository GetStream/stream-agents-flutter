import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/animation.dart';

/// The size of a card in an `ImageStack`.
const cardSize = Size(168, 256);

/// The most cards a stack shows at rest.
const maxCards = 3;

/// How far a card sits to the side of the front one, and how it is turned, in degrees.
typedef CardSlot = ({double x, double turn});

/// Where a card is and how it shows. [turn] is in degrees.
typedef CardPlace = ({double x, double y, double turn, double opacity});

/// The size of a stack, its front card's corner, and its slots from the front card to the one
/// furthest back. The size holds the turned cards.
typedef StackLayout = ({Size size, Offset front, List<CardSlot> slots});

const StackLayout _pair = (
  size: Size(195, 272),
  front: Offset(0, 8),
  slots: [(x: 0, turn: 0), (x: 16, turn: 5)],
);

const StackLayout _several = (
  size: Size(200, 268),
  front: Offset(16, 6),
  slots: [(x: 0, turn: 0), (x: 8, turn: 3), (x: -8, turn: -3)],
);

/// How a stack of [count] images is laid out.
StackLayout layoutOf(int count) => count == 2 ? _pair : _several;

/// The index of the image a card holds.
///
/// Past the last image come the ones just swiped away, which show behind it, so the stack keeps
/// its cards to its end without going round.
int imageAt(int card, int count) => card < count ? card : card - math.min(count, maxCards);

// A card on its way out turns most of the way early on.
final _outTurn = TweenSequence([
  TweenSequenceItem(tween: Tween<double>(begin: 0, end: 8), weight: 16),
  TweenSequenceItem(tween: Tween<double>(begin: 8, end: 14), weight: 84),
]);
final _outLift = TweenSequence([
  TweenSequenceItem(tween: Tween<double>(begin: 0, end: 5), weight: 16),
  TweenSequenceItem(tween: Tween<double>(begin: 5, end: 10), weight: 84),
]);

/// Where a card is, [depth] cards behind the front of the stack; below 0, on its way out.
///
/// With [reduceMotion], cards only fade.
CardPlace placeOf(double depth, List<CardSlot> slots, {required bool reduceMotion}) {
  if (depth <= 0) {
    final out = math.min(-depth, 1).toDouble();
    if (reduceMotion) return (x: 0, y: 0, turn: 0, opacity: 1 - out);
    return (
      x: depth * cardSize.width,
      y: -_outLift.transform(out),
      turn: -_outTurn.transform(out),
      opacity: math.min(1, 2 * (1 - out)),
    );
  }

  final last = slots.length - 1;
  final ahead = depth.ceil() - 1;
  final way = depth - ahead;
  final to = slots[math.min(ahead, last)];
  final from = slots[math.min(ahead + 1, last)];
  if (reduceMotion) {
    final settled = way == 1 && ahead < last;
    final slot = settled ? from : to;
    return (x: slot.x, y: 0, turn: slot.turn, opacity: settled || ahead == 0 ? 1 : 1 - way);
  }
  return (
    x: lerpDouble(to.x, from.x, way)!,
    y: 0,
    turn: lerpDouble(to.turn, from.turn, way)!,
    opacity: ahead >= last ? 1 - way : 1,
  );
}
