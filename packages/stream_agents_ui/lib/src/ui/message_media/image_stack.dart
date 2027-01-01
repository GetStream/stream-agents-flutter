import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;

import '../ai_translations.dart';
import '../message_attachments_theme.dart';
import '../reduce_motion.dart';
import 'image_card.dart';
import 'image_stack_layout.dart';

/// Two or more images a person sent, as a stack of cards over a label that counts them, up to
/// three showing.
///
/// The front card follows a sideways swipe away while the next one comes forward, and back in the
/// other way. The stack doesn't go round.
class ImageStack extends StatefulWidget {
  /// Creates an [ImageStack].
  const ImageStack({super.key, required this.images, this.isPending = false, this.onImageTap});

  /// The images, the first in front. At least two.
  final List<MessageAttachment> images;

  /// Whether the message is still being sent.
  final bool isPending;

  /// Called with the front image when it is tapped.
  final ValueChanged<MessageAttachment>? onImageTap;

  @override
  State<ImageStack> createState() => _ImageStackState();
}

// How much of a move past either end the front card takes.
const _resistance = 0.25;

// How far a finger's flick is taken to carry on after it lets go, in seconds of its speed.
const _flickSeconds = 0.15;

const _spring = SpringDescription(mass: 1, stiffness: 195, damping: 26.5);

// The most speed a flick gives the spring, for each card left to go. With more, the spring carries
// a card past its place.
const _maxSpeed = 13.0;

class _ImageStackState extends State<ImageStack> with SingleTickerProviderStateMixin {
  // Which card is in front, in cards: between two whole numbers while one replaces the other.
  late final _position = AnimationController.unbounded(vsync: this);

  int _index = 0;
  double _dragged = 0;
  bool _swiping = false;

  // The cards that come in from either side are only there once the stack is touched.
  bool _touched = false;

  bool _showsFocus = false;

  int get _count => widget.images.length;

  // 1 where the text reads left to right, and cards leave to the left.
  double get _direction => Directionality.of(context) == TextDirection.rtl ? -1 : 1;

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  void _onTouch() {
    if (!_touched) setState(() => _touched = true);
  }

  void _onSwipeStart(DragStartDetails details) {
    _position.stop();
    _dragged = _position.value;
    setState(() => _swiping = true);
  }

  void _onSwipeUpdate(DragUpdateDetails details) {
    _dragged -= _direction * details.primaryDelta! / cardSize.width;
    _position.value = _dragged.clamp(_index - 1.0, _index + 1.0);
  }

  void _onSwipeEnd(DragEndDetails details) {
    final speed = -_direction * details.primaryVelocity! / cardSize.width;
    final landing = (_position.value + speed * _flickSeconds).round();
    _moveTo(landing.clamp(math.max(0, _index - 1), math.min(_count - 1, _index + 1)), speed: speed);
  }

  void _moveBy(int cards) => _moveTo((_index + cards).clamp(0, _count - 1));

  void _moveTo(int index, {double speed = 0}) {
    setState(() {
      _index = index;
      _swiping = false;
      _touched = true;
    });
    final from = _position.value;
    final maxSpeed = _maxSpeed * (index - from).abs();
    _position.animateWith(
      SpringSimulation(
        _spring,
        from,
        index.toDouble(),
        speed.clamp(-maxSpeed, maxSpeed),
        snapToEnd: true,
      ),
    );
  }

  void _moveToAnnounced(int index) {
    _moveTo(index);
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        AITranslations.of(context).imageLabel(index + 1, _count),
        Directionality.of(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (:size, :front, :slots) = layoutOf(_count);
    final behind = math.min(_count, maxCards) - 1;
    // A card still on its way when the next swipe starts stays until the stack is there.
    final first = math.max(0, math.min(_index, _position.value.floor()) - 1);
    final lastFront = math.min(
      _count - 1,
      math.max(_index, _position.value.ceil()) + (_touched ? 1 : 0),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: context.streamSpacing.sm,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onHorizontalDragDown: (_) => _onTouch(),
          onHorizontalDragStart: _onSwipeStart,
          onHorizontalDragUpdate: _onSwipeUpdate,
          onHorizontalDragEnd: _onSwipeEnd,
          // As wide as the message, so a swipe can start beside the cards too.
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            heightFactor: 1,
            child: SizedBox.fromSize(
              size: size,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (isMotionReduced(context))
                    for (var index = lastFront; index >= first; index--)
                      PositionedDirectional(
                        key: ValueKey(index),
                        start: front.dx,
                        top: front.dy,
                        child: _fadingStack(index, slots),
                      )
                  else
                    for (var card = lastFront + behind; card >= first; card--)
                      PositionedDirectional(
                        key: ValueKey(card),
                        start: front.dx,
                        top: front.dy,
                        child: _movingCard(card, slots),
                      ),
                  PositionedDirectional(
                    start: front.dx,
                    top: front.dy,
                    width: cardSize.width,
                    height: cardSize.height,
                    child: _frontControl(context),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (kIsWeb) _labelWithMoves(context) else ExcludeSemantics(child: _label(context)),
      ],
    );
  }

  // The stack at rest with the card at [index] in front. It fades out over the next one, so nothing
  // moves. The next one fades in much sooner, but not at once, as two shadows are darker than one.
  Widget _fadingStack(int index, List<CardSlot> slots) {
    return AnimatedBuilder(
      animation: _position,
      builder: (context, child) {
        final past = _position.value.clamp(0.0, _count - 1.0) - index;
        final opacity = past > 0 ? 1 - past : 4 * (1 + past);
        return Opacity(opacity: opacity.clamp(0.0, 1.0), child: child);
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var depth = math.min(_count, maxCards) - 1; depth >= 0; depth--)
            _placed(placeOf(depth.toDouble(), slots), _direction, child: _card(index + depth)),
        ],
      ),
    );
  }

  Widget _movingCard(int card, List<CardSlot> slots) {
    return AnimatedBuilder(
      animation: _position,
      builder: (context, child) {
        final within = _position.value.clamp(0.0, _count - 1.0);
        final position = within + (_position.value - within) * _resistance;
        // Only the first card follows a move back past the start.
        final from = card == 0 ? position : math.max<double>(0, position);
        final depth = card - from;
        final before = card == 0 && depth > 0;
        final place = placeOf(before ? -depth : depth, slots);
        final side = before ? -_direction : _direction;
        return Opacity(
          // A card past the last image holds the one just swiped away, so it only shows as that
          // one fades out.
          opacity: card < _count ? place.opacity : math.max(0, 2 * place.opacity - 1),
          child: _placed(place, side, child: child!),
        );
      },
      child: _card(card),
    );
  }

  Widget _placed(CardPlace place, double side, {required Widget child}) {
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.translationValues(side * place.x, place.y, 0)
        ..rotateZ(side * place.turn * math.pi / 180),
      child: child,
    );
  }

  Widget _card(int card) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: ImageCard(
          image: widget.images[imageAt(card, _count)],
          size: cardSize,
          isPending: widget.isPending,
        ),
      ),
    );
  }

  Widget _frontControl(BuildContext context) {
    final translations = AITranslations.of(context);
    String labelOf(int index) => translations.imageLabel(index + 1, _count);
    final label = _touched ? labelOf(_index) : translations.imageCount(_count);
    final next = _index < _count - 1 ? _index + 1 : null;
    final previous = _index > 0 ? _index - 1 : null;
    final onTap = switch (widget.onImageTap) {
      final onImageTap? => () => onImageTap(widget.images[_index]),
      null => null,
    };
    final toRight = _direction.toInt();
    final control = CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _moveBy(-toRight),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _moveBy(toRight),
      },
      child: FocusableActionDetector(
        actions: {
          if (onTap != null) ...{
            ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => onTap()),
            // What Enter sends on the web.
            ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: (_) => onTap()),
          },
        },
        onShowFocusHighlight: (shows) => setState(() => _showsFocus = shows),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: onTap,
          child: _showsFocus ? _focusRing(context) : null,
        ),
      ),
    );

    // VoiceOver moves through an adjustable element, and reads its value after each move. TalkBack
    // is given actions by name, and is told what they moved to. On the web Flutter has no such
    // actions, and an adjustable element takes no click there, so the moves are buttons of their
    // own, over the label.
    switch (defaultTargetPlatform) {
      case _ when kIsWeb:
        return Semantics(
          container: true,
          image: true,
          button: onTap != null,
          onTap: onTap,
          label: labelOf(_index),
          child: control,
        );
      case TargetPlatform.iOS || TargetPlatform.macOS:
        return Semantics(
          container: true,
          image: true,
          onTap: onTap,
          value: label,
          increasedValue: next == null ? null : labelOf(next),
          decreasedValue: previous == null ? null : labelOf(previous),
          onIncrease: next == null ? null : () => _moveTo(next),
          onDecrease: previous == null ? null : () => _moveTo(previous),
          child: control,
        );
      case _:
        return Semantics(
          container: true,
          image: true,
          onTap: onTap,
          label: label,
          customSemanticsActions: {
            if (next != null)
              CustomSemanticsAction(label: translations.nextImage): () => _moveToAnnounced(next),
            if (previous != null)
              CustomSemanticsAction(label: translations.previousImage): () =>
                  _moveToAnnounced(previous),
          },
          child: control,
        );
    }
  }

  Widget _focusRing(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.all(context.streamRadius.xxl),
        border: Border.all(color: context.streamColorScheme.borderFocus, width: 2),
      ),
    );
  }

  // The label under two buttons for a screen reader, each over half of it.
  Widget _labelWithMoves(BuildContext context) {
    final translations = AITranslations.of(context);
    Widget move(String label, int by) {
      final index = _index + by;
      final isThere = index >= 0 && index < _count;
      return Expanded(
        child: Semantics(
          container: true,
          button: true,
          enabled: isThere,
          label: label,
          // Previous is read first whichever way the text reads: by their places alone, the two
          // can come in either order.
          sortKey: OrdinalSortKey(by.toDouble()),
          onTap: isThere ? () => _moveToAnnounced(index) : null,
          child: const SizedBox.expand(),
        ),
      );
    }

    return Stack(
      children: [
        ExcludeSemantics(child: _label(context)),
        Positioned.fill(
          child: Row(
            children: [move(translations.previousImage, -1), move(translations.nextImage, 1)],
          ),
        ),
      ],
    );
  }

  Widget _label(BuildContext context) {
    final translations = AITranslations.of(context);
    final style = context.streamTextTheme.metadataEmphasis
        .copyWith(color: context.streamColorScheme.textSecondary)
        .merge(MessageAttachmentsTheme.of(context).imageCountStyle);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: context.streamSpacing.xxs,
      children: [
        Icon(context.streamIcons.image, size: 16, color: style.color),
        Flexible(
          child: Text(
            _swiping || _index > 0
                ? translations.imagePosition(_index + 1, _count)
                : translations.imageCount(_count),
            style: style,
          ),
        ),
      ],
    );
  }
}
