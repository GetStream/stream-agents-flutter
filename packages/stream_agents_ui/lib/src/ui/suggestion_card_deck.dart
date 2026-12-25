import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:stream_core_flutter/core.dart'
    show StreamButton, StreamButtonStyle, StreamButtonType, StreamThemeExtension;

import 'agent_session_view.dart';
import 'ai_translations.dart';
import 'floating_composer.dart';
import 'suggestion_card.dart';
import 'suggestion_card_deck_morph.dart';

/// Suggestions for a new conversation as a deck of cards: a folded stack under a [header], such
/// as a greeting, centred in the space it's given, which opens into a list of full cards.
///
/// The stack is one compact card with the next two peeking out below it. A tap opens it: every
/// card grows to its full height, with its body and a button, and the cards below fan out from
/// behind the first, the header moving up with them. The open list scrolls. The deck follows a
/// finger too: moving the stack up opens it as far as the finger goes, and pulling the open list
/// down past its top folds it back. Let go, it opens or closes from there, at the finger's speed.
///
/// Give it the whole area under any bars: the open list scrolls on beneath a composer floated
/// over it with a [FloatingComposer], and the stack is centred in the room between them, read
/// from [MediaQueryData.padding] and the keyboard's [MediaQueryData.viewInsets].
///
/// ```dart
/// SuggestionCardDeck(
///   cards: cards,
///   onSelect: (card) => composer.text = card.prompt,
///   header: const DefaultSessionEmptyState(),
/// )
/// ```
///
/// Tapping an open card, or its button, picks it, and hands it to [onSelect] at once, such as to
/// put its prompt in a composer. The card moves to the top of the room without its button, and
/// the header and the other cards fade, until the deck closes. While [isComposing], the picked
/// card stays.
///
/// [AgentSessionView] shows one before the first message when given
/// [AgentSessionView.suggestionCards], and puts a picked card's prompt in its composer. Its colors
/// and text styles are the design tokens of the Stream theme.
class SuggestionCardDeck extends StatefulWidget {
  /// Creates a [SuggestionCardDeck] of [cards].
  const SuggestionCardDeck({
    super.key,
    required this.cards,
    required this.onSelect,
    this.header,
    this.isComposing = false,
    this.controller,
  });

  /// The suggestions, the first in front of the folded stack.
  ///
  /// A picked card that leaves the list drops the pick, and the deck stays open.
  final List<SuggestionCard> cards;

  /// Called with a card picked from the open deck, by a tap on it or its button, such as to put
  /// its [SuggestionCard.prompt] in a composer.
  ///
  /// The card stays picked, with the header and the other cards faded, until the deck closes. To
  /// send the prompt right away instead, give the deck a [controller] and collapse it here.
  final ValueChanged<SuggestionCard> onSelect;

  /// Shown above the cards, centred with the folded stack, and at the top of the open list.
  final Widget? header;

  /// Whether the person is writing a message: the cards blur away, and [header] stays centred in
  /// the room left, such as above the keyboard.
  ///
  /// While it's true, the cards can't be tapped or dragged, and an open list scrolls back to the
  /// top. The deck stays open, though: [controller] doesn't change, so the list is still there
  /// when the person stops writing. A picked card's list can still be pulled down to fold it.
  final bool isComposing;

  /// Whether the deck is open as a list. The deck expands and collapses it as a tap or a finger
  /// opens and closes it, and opens or closes as a tap would when it is expanded or collapsed
  /// from outside, such as by a close button in the app's header.
  ///
  /// Without one, the deck keeps its own, folded at first.
  final ExpansibleController? controller;

  @override
  State<SuggestionCardDeck> createState() => _SuggestionCardDeckState();
}

// A spring for a unit mass, given by its response (the seconds one undamped swing takes) and its
// damping ratio (1 settles without a bounce, less overshoots).
SpringDescription _spring(double response, double dampingRatio) => SpringDescription(
  mass: 1,
  stiffness: math.pow(2 * math.pi / response, 2).toDouble(),
  damping: 4 * math.pi * dampingRatio / response,
);

// The deck opening, and the header moving up with it: a little quicker than the fold.
final _openSpring = _spring(0.5, 0.84);
// The stack settling back in the middle as the deck closes, with no bounce.
final _closeSpring = _spring(0.7, 1);
// The cards blurring away as the person starts writing, and back.
final _composingSpring = _spring(0.42, 0.86);

// Where the open list starts, below the top of the room.
const _listTop = 18.0;
// How far a finger's flick is taken to carry on after it lets go, in seconds of its speed.
const _projection = 0.3;

class _SuggestionCardDeckState extends State<SuggestionCardDeck> with TickerProviderStateMixin {
  ExpansibleController? _ownController;
  ExpansibleController get _controller =>
      widget.controller ?? (_ownController ??= ExpansibleController());

  // How far open the deck is, from 0 for the stack to 1 for the list, and past either end while
  // a finger holds it there.
  late final AnimationController _progress = AnimationController.unbounded(
    vsync: this,
    value: _controller.isExpanded ? 1 : 0,
  );
  late final AnimationController _composing = AnimationController(
    vsync: this,
    value: widget.isComposing ? 1 : 0,
  );
  final _scroll = ScrollController();
  // How far the open list is pulled down past its top.
  final _pull = ValueNotifier<double>(0);
  final _geometry = _DeckGeometry();
  final _measures = <String, _CardMeasure>{};

  // Which way the deck last set off.
  late bool _settlingOpen;
  bool _pressed = false;
  // Whether a finger holds the deck between stack and list.
  bool _held = false;
  // How far the folded stack's finger has gone up.
  double _lift = 0;
  // Where the open list's pull would put the deck with no pull at all.
  double _pullFrom = 1;
  bool _pullSyncScheduled = false;
  // How far the content was scrolled when the deck started to close, so it scrolls back up as
  // the list folds.
  double? _foldFrom;
  // How far the picked card has moved to the top, from 0 in its place in the list to 1 there.
  late final AnimationController _pick = AnimationController(vsync: this);
  // The header and the other cards fading out as a card is picked, and back as it is let go.
  late final AnimationController _othersFade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    reverseDuration: const Duration(milliseconds: 300),
  );
  late final _othersHidden = CurvedAnimation(parent: _othersFade, curve: Curves.easeOut);
  // The card picked, by a tap on it or its button, kept until the deck closes.
  String? _pickedId;
  // The picked card, or the one going back to its place in the list once the deck closes.
  String? _movingId;

  @override
  void initState() {
    super.initState();
    _settlingOpen = _controller.isExpanded;
    _controller.addListener(_onExpansionChanged);
    _progress.addListener(_followFold);
    _pick.addListener(_settleReturn);
  }

  @override
  void didUpdateWidget(SuggestionCardDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _ownController)?.removeListener(_onExpansionChanged);
      _controller.addListener(_onExpansionChanged);
      _onExpansionChanged();
    }
    if (_movingId case final id? when !widget.cards.any((card) => card.id == id)) {
      _pickedId = _movingId = null;
      _pick.value = 0;
      _othersFade.value = 0;
    }
    if (oldWidget.isComposing != widget.isComposing) {
      final target = widget.isComposing ? 1.0 : 0.0;
      unawaited(
        _composing
            .animateWith(
              SpringSimulation(_composingSpring, _composing.value, target, _composing.velocity),
            )
            .whenComplete(() => _composing.value = target),
      );
      // Writing takes the deck from under a finger, which never lets it go.
      if (widget.isComposing && _held) _animate(open: _controller.isExpanded);
      if (widget.isComposing && _scroll.hasClients && _scroll.offset > 0) {
        _scroll.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      }
    }
  }

  @override
  void dispose() {
    (widget.controller ?? _ownController)?.removeListener(_onExpansionChanged);
    _ownController?.dispose();
    _progress.dispose();
    _composing.dispose();
    _pick.dispose();
    _othersHidden.dispose();
    _othersFade.dispose();
    _scroll.dispose();
    _pull.dispose();
    super.dispose();
  }

  void _onExpansionChanged() {
    final open = _controller.isExpanded;
    // A finger let go already set it going that way, at its own speed.
    if (open != _settlingOpen) _animate(open: open);
    if (!open && _scroll.hasClients && _scroll.offset > 0) _foldFrom = _scroll.offset;
    if (!open) _unpick();
    setState(() {});
  }

  void _select(SuggestionCard card) {
    // Also while the card picked last is still going back to its place, which it would jump to.
    if (_pickedId != null || _movingId != null) return;
    setState(() => _pickedId = _movingId = card.id);
    _animatePick(1);
    _othersFade.forward();
    if (_scroll.hasClients && _scroll.offset > 0) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    }
    widget.onSelect(card);
  }

  void _unpick() {
    if (_pickedId == null) return;
    _pickedId = null;
    _animatePick(0);
    _othersFade.reverse();
  }

  void _animatePick(double target) {
    unawaited(
      _pick
          .animateWith(
            SpringSimulation(
              target == 1 ? _openSpring : _closeSpring,
              _pick.value,
              target,
              _pick.velocity,
            ),
          )
          .whenComplete(() {
            _pick.value = target;
            // Back in its place, the card is one of the list again.
            if (target == 0 && _pickedId == null && mounted) setState(() => _movingId = null);
          }),
    );
  }

  // The spring takes twice as long to settle as to look settled, and the card takes no new pick
  // until it is back, so it is let go once it is close enough that the rest can't be seen.
  void _settleReturn() {
    if (_pickedId != null || _movingId == null || _pick.value > 0.02) return;
    setState(() => _movingId = null);
    _pick.value = 0;
  }

  void _followFold() {
    final from = _foldFrom;
    if (from == null || !_scroll.hasClients) return;
    final progress = _progress.value.clamp(0.0, 1.0);
    _scroll.jumpTo(from * progress);
    if (progress == 0 || _controller.isExpanded) _foldFrom = null;
  }

  void _animate({required bool open, double velocity = 0}) {
    _settlingOpen = open;
    _held = false;
    final target = open ? 1.0 : 0.0;
    // The spring stops within its tolerance of the end, so it is put right there.
    unawaited(
      _progress
          .animateWith(
            SpringSimulation(open ? _openSpring : _closeSpring, _progress.value, target, velocity),
          )
          .whenComplete(() => _progress.value = target),
    );
  }

  // Lets the deck go open or closed from where the finger left it, at the speed it had, in
  // progress per second.
  void _settle({required bool open, required double velocity}) {
    _animate(open: open, velocity: velocity.clamp(-12.0, 12.0));
    open ? _controller.expand() : _controller.collapse();
  }

  void _hold(double progress, {required double belowLimit}) {
    if (!_held) {
      _held = true;
      _progress.stop();
    }
    _geometry.belowLimit = belowLimit;
    _progress.value = progress;
  }

  void _onLiftStart(DragStartDetails details) {
    // From where the deck is, which may be on its way closed.
    _lift = _progress.value.clamp(0.0, 1.0) * _geometry.travel;
    setState(() => _pressed = false);
  }

  void _onLiftUpdate(DragUpdateDetails details) {
    _lift -= details.delta.dy;
    _hold(_lift / _geometry.travel, belowLimit: 30);
  }

  void _onLiftEnd(DragEndDetails details) {
    if (!_held) return;
    final travel = _geometry.travel;
    final up = _lift;
    final projected = up - details.velocity.pixelsPerSecond.dy * _projection;
    final opens = up > 0 && (up > travel * 0.4 || projected > travel * 0.6);
    _settle(open: opens, velocity: -details.velocity.pixelsPerSecond.dy / travel);
  }

  // A scroll view moves its content back within range without a notification, such as once the
  // folded deck takes the open list's place, so the pull is read again after each frame.
  void _syncPullAfterFrame() {
    if (_pullSyncScheduled) return;
    _pullSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pullSyncScheduled = false;
      if (mounted && _scroll.hasClients) {
        _pull.value = math.max<double>(0, -_scroll.position.pixels);
      }
    });
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    final pull = math.max<double>(0, -notification.metrics.pixels);
    _pull.value = pull;
    if (notification is ScrollUpdateNotification &&
        notification.dragDetails != null &&
        _controller.isExpanded &&
        (_pickedId != null || !widget.isComposing)) {
      final travel = _geometry.travel;
      if (pull > 0) {
        // From where the deck is, which may be still on its way open.
        if (!_held) _pullFrom = _progress.value.clamp(0.0, 1.0) + pull / travel;
        _hold(_pullFrom - pull / travel, belowLimit: 60);
      } else if (_held) {
        // Back up past the top: the list opens again, and scrolls.
        _animate(open: true);
      }
    }
    return false;
  }

  // The open list let go: [velocity] is the scroll's, which is negative while the finger moves
  // down.
  void _onListRelease(double pixels, double velocity) {
    if (!_held) return;
    final travel = _geometry.travel;
    final past = math.max<double>(0, -pixels);
    final projected = past - velocity * _projection;
    final closes = past > travel * 0.3 || projected > travel * 0.55;
    _settle(open: !closes, velocity: velocity / travel);
  }

  _CardMeasure _measure(SuggestionCard card) => _measures.putIfAbsent(card.id, _CardMeasure.new);

  @override
  Widget build(BuildContext context) {
    final metrics = MediaQuery.of(context);
    final insetTop = metrics.padding.top;
    final insetBottom = metrics.padding.bottom + metrics.viewInsets.bottom;
    final expanded = _controller.isExpanded;
    final picked = _pickedId != null;
    // A picked card fills the composer, which makes the person composing, yet the list is still
    // theirs to pull down.
    final pullable = expanded && (picked || !widget.isComposing);
    final cards = widget.cards;
    assert(
      cards.map((card) => card.id).toSet().length == cards.length,
      'SuggestionCard ids must be unique.',
    );
    _measures.removeWhere((id, _) => !cards.any((card) => card.id == id));

    return LayoutBuilder(
      builder: (context, constraints) {
        final visible = math.max<double>(0, constraints.maxHeight - insetTop - insetBottom);
        return NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          // Closes the open list for those who can't pull it down.
          child: Semantics(
            onDismiss: pullable ? _controller.collapse : null,
            child: GestureDetector(
              onVerticalDragStart: expanded || widget.isComposing ? null : _onLiftStart,
              onVerticalDragUpdate: expanded || widget.isComposing ? null : _onLiftUpdate,
              onVerticalDragEnd: expanded || widget.isComposing ? null : _onLiftEnd,
              // Slivers rather than a SingleChildScrollView, which puts its content back in range
              // each time it is laid out: the deck relays out as a pull closes it.
              child: CustomScrollView(
                controller: _scroll,
                physics: pullable
                    ? _PullToFoldPhysics(onRelease: _onListRelease)
                    : const NeverScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: AnimatedBuilder(
                      animation: Listenable.merge([
                        _progress,
                        _composing,
                        _pull,
                        _pick,
                        _othersFade,
                      ]),
                      builder: (context, _) => _deck(
                        context,
                        cards: cards,
                        expanded: expanded,
                        visible: visible,
                        insetTop: insetTop,
                        insetBottom: insetBottom,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _deck(
    BuildContext context, {
    required List<SuggestionCard> cards,
    required bool expanded,
    required double visible,
    required double insetTop,
    required double insetBottom,
  }) {
    final progress = _progress.value.clamp(0.0, 1.0);
    final composing = _composing.value.clamp(0.0, 1.0);
    final isOpen = progress > 0.999 && expanded;
    final pick = _movingId == null ? 0.0 : _pick.value.clamp(0.0, 1.0);
    final hide = _movingId == null ? 0.0 : _othersHidden.value;
    final picked = _pickedId != null;
    final movingIndex = cards.indexWhere((card) => card.id == _movingId);
    final moving = movingIndex < 0 ? null : movingIndex;
    _syncPullAfterFrame();
    return _DeckLayout(
      progress: _progress.value,
      composing: composing,
      pull: _pull.value,
      visibleHeight: visible,
      insetTop: insetTop,
      insetBottom: insetBottom,
      hasHeader: widget.header != null,
      // The design's gap above the suggestions, and their inset above the front card.
      headerGap: context.streamSpacing.md + context.streamSpacing.sm,
      sidePadding: context.streamSpacing.md,
      measures: [for (final card in cards) _measure(card)],
      geometry: _geometry,
      moving: moving,
      pick: pick,
      children: [
        IgnorePointer(
          ignoring: picked,
          child: ExcludeSemantics(
            excluding: picked,
            child: Opacity(opacity: 1 - hide, child: widget.header ?? const SizedBox.shrink()),
          ),
        ),
        // The first card paints last, over the ones behind it.
        for (var index = cards.length - 1; index >= 0; index--)
          _pickedCard(
            isMoving: index == moving,
            picked: picked,
            pick: pick,
            hide: hide,
            composing: composing,
            child: _DeckCard(
              card: cards[index],
              index: index,
              progress: progress,
              isOpen: isOpen,
              actionHidden: index == moving ? hide : 0,
              isPressed: index == 0 && _pressed && progress == 0,
              measure: _measure(cards[index]),
              onSelect: () => _select(cards[index]),
            ),
          ),
        if (!expanded && !widget.isComposing)
          Semantics(
            button: true,
            label: AITranslations.of(context).showSuggestions,
            onTap: _controller.expand,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapDown: (_) => setState(() => _pressed = true),
              onTapCancel: () => setState(() => _pressed = false),
              onTap: () {
                setState(() => _pressed = false);
                _controller.expand();
              },
            ),
          ),
      ],
    );
  }
}

// A card as the pick leaves it: the picked one stays while the person writes, and the others
// fade.
Widget _pickedCard({
  required bool isMoving,
  required bool picked,
  required double pick,
  required double hide,
  required double composing,
  required Widget child,
}) {
  final fade = !isMoving
      ? composing
      : picked
      ? 0.0
      : composing * (1 - pick);
  final hidden = !isMoving && (picked || hide > 0);
  return IgnorePointer(
    ignoring: fade > 0 || hidden,
    child: ExcludeSemantics(
      excluding: hidden,
      child: Opacity(
        opacity: isMoving ? 1 : 1 - hide,
        child: _ComposingFade(composing: fade, child: child),
      ),
    ),
  );
}

// What the deck's layout works out and the gestures read: how far the header goes between the
// stack and the list, the finger's way.
class _DeckGeometry {
  double travel = 1;
  // How far past fully closed a finger moves the deck, against resistance.
  double belowLimit = 30;
}

// A card's heights, measured as it is laid out.
class _CardMeasure {
  double compact = 0;
  double full = 0;
}

// The open list's scrolling. Past its top a finger closes the deck instead of stretching the
// list: the list follows it one to one, and the deck moves it back.
class _PullToFoldPhysics extends ScrollPhysics {
  const _PullToFoldPhysics({required this.onRelease, super.parent});

  final void Function(double pixels, double velocity) onRelease;

  @override
  _PullToFoldPhysics applyTo(ScrollPhysics? ancestor) =>
      _PullToFoldPhysics(onRelease: onRelease, parent: buildParent(ancestor));

  // A list short enough to fit still folds under a finger.
  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => true;

  bool _pastTop(ScrollMetrics position, double offset) =>
      position.pixels < position.minScrollExtent ||
      (position.pixels <= position.minScrollExtent && offset > 0);

  // A sliver pulled down by the whole viewport is off screen, and isn't painted.
  double _lowest(ScrollMetrics position) => math.min(0, 1 - position.viewportDimension);

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    final applied = _pastTop(position, offset)
        ? offset
        : super.applyPhysicsToUserOffset(position, offset);
    return math.min(applied, math.max(0, position.pixels - _lowest(position)));
  }

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) =>
      value < position.minScrollExtent ? 0 : super.applyBoundaryConditions(position, value);

  // The list grows shorter as the deck closes under the finger, and the default physics would
  // put it back at its top each time, out from under the finger.
  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) => newPosition.pixels < newPosition.minScrollExtent
      ? math.max(newPosition.pixels, _lowest(newPosition))
      : super.adjustPositionForNewDimensions(
          oldPosition: oldPosition,
          newPosition: newPosition,
          isScrolling: isScrolling,
          velocity: velocity,
        );

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    onRelease(position.pixels, velocity);
    // Only the deck takes the finger's speed down: once it closes, the list can't go further past
    // its top, and would stop there rather than spring back.
    final pulled = position.pixels < position.minScrollExtent;
    final simulation = super.createBallisticSimulation(
      position,
      pulled ? math.max(0, velocity) : velocity,
    );
    // It counts on the boundary conditions to stop it at the top, which let a pull go past it.
    return simulation is ClampingScrollSimulation && velocity < 0
        ? _StopAtTopSimulation(simulation, position.minScrollExtent)
        : simulation;
  }
}

// A fling towards the top of the list, which ends once it gets there.
class _StopAtTopSimulation extends Simulation {
  _StopAtTopSimulation(this._fling, this._top);

  final Simulation _fling;
  final double _top;

  @override
  double x(double time) => math.max(_top, _fling.x(time));

  @override
  double dx(double time) => _fling.dx(time);

  @override
  bool isDone(double time) => _fling.x(time) <= _top || _fling.isDone(time);
}

// The cards blurring and fading away as the person starts writing.
class _ComposingFade extends StatelessWidget {
  const _ComposingFade({required this.composing, required this.child});

  final double composing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (composing == 0) return child;
    final blur = 10 * composing;
    return Opacity(
      opacity: 1 - composing,
      child: Transform.scale(
        scale: 1 - 0.03 * composing,
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: child,
        ),
      ),
    );
  }
}

// One card, as far open as the deck: its icon and title move from where the compact card has
// them to where the full card does, its one-line body gives way to the whole body and the
// button, and it is cut to the height the deck's progress gives it.
class _DeckCard extends StatelessWidget {
  const _DeckCard({
    required this.card,
    required this.index,
    required this.progress,
    required this.isOpen,
    required this.actionHidden,
    required this.isPressed,
    required this.measure,
    required this.onSelect,
  });

  final SuggestionCard card;
  final int index;
  final double progress;
  final bool isOpen;
  // How far the button has gone, from 0 to 1, as the card is picked.
  final double actionHidden;
  final bool isPressed;
  final _CardMeasure measure;
  final VoidCallback onSelect;

  bool get _isFront => index == 0;

  // The front card's one-line body goes as it starts to open, and the whole body and the button
  // come in after it, under the icon and title, which stay. The cards below show only a trace
  // of their compact content, where they come out from under the card above, and their full
  // content faintly at first, darkening evenly.
  double get _compactOpacity => _isFront
      ? 1 - DeckMorph.ramp(progress, 0.02, 0.25)
      : 0.12 * (1 - DeckMorph.ramp(progress, 0.18, 0.25));

  double get _fullOpacity =>
      _isFront ? DeckMorph.ramp(progress, 0.2, 0.55) : DeckMorph.ramp(progress, 0.24, 0.95);

  double get _headerOpacity => _isFront ? 1 : math.max(_compactOpacity, _fullOpacity);

  // The two cards behind the first show faintly in the stack and come up to full as soon as the
  // deck starts to open. The rest are right behind the third, and come in once it is half open.
  double get _stackedOpacity {
    final opening = DeckMorph.ramp(progress, 0.03, 0.15);
    return switch (index) {
      0 => 1,
      1 => 0.75 + 0.25 * opening,
      2 => 0.5 + 0.5 * opening,
      _ => DeckMorph.ramp(progress, 0.5, 0.9),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final text = context.streamTextTheme;
    final spacing = context.streamSpacing;
    final radius = BorderRadius.all(
      Radius.lerp(context.streamRadius.xxxl, context.streamRadius.xxxxl, progress)!,
    );
    final inset = DeckMorph.stackDepth(index) * DeckMorph.narrowing * (1 - progress);
    final title = text.bodyEmphasis.copyWith(color: colors.textPrimary);

    Widget full(Widget child) => ExcludeSemantics(
      excluding: !isOpen,
      child: Opacity(opacity: _fullOpacity, child: child),
    );

    final face = DecoratedBox(
      decoration: BoxDecoration(
        color: colors.backgroundElevation1,
        borderRadius: radius,
        boxShadow: context.streamBoxShadow.elevation2,
      ),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: colors.borderDefault),
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: _CardBody(
            progress: progress,
            measure: measure,
            compactPadding: spacing.md,
            fullPadding: spacing.lg,
            compactGap: spacing.md,
            fullGap: spacing.sm,
            fullSpacing: spacing.md,
            actionHidden: actionHidden,
            children: [
              Opacity(
                opacity: _headerOpacity,
                child: _IconTile(icon: card.icon),
              ),
              ExcludeSemantics(
                child: Opacity(
                  opacity: _headerOpacity,
                  child: Text(
                    card.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: title,
                  ),
                ),
              ),
              ExcludeSemantics(
                excluding: !isOpen,
                child: Opacity(
                  opacity: _headerOpacity,
                  child: Text(
                    card.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: title,
                  ),
                ),
              ),
              ExcludeSemantics(
                child: Opacity(
                  opacity: _compactOpacity,
                  child: Text(
                    card.body,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.metadataDefault.copyWith(color: colors.textSecondary),
                  ),
                ),
              ),
              full(
                Text.rich(
                  _highlighted(card.body, card.highlight, colors.textSecondary),
                  style: text.bodyDefault.copyWith(color: colors.textSecondary),
                ),
              ),
              full(
                IgnorePointer(
                  ignoring: !isOpen || actionHidden > 0,
                  child: ExcludeSemantics(
                    excluding: actionHidden > 0,
                    child: Opacity(
                      opacity: 1 - actionHidden,
                      child: StreamButton(
                        style: StreamButtonStyle.secondary,
                        type: StreamButtonType.outline,
                        onPressed: onSelect,
                        child: Text(card.actionTitle),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // The button reads the card to screen readers, and picks it.
      excludeFromSemantics: true,
      onTap: isOpen ? onSelect : null,
      child: AnimatedScale(
        scale: isPressed ? 0.97 : 1,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        child: Opacity(
          opacity: _stackedOpacity,
          // Narrowed from the bottom edge, the part that shows below the card in front.
          child: LayoutBuilder(
            builder: (context, constraints) => Transform.scale(
              scale: inset > 0 && constraints.maxWidth > 0
                  ? 1 - 2 * inset / constraints.maxWidth
                  : 1,
              alignment: Alignment.bottomCenter,
              child: face,
            ),
          ),
        ),
      ),
    );
  }
}

// [body], with the first [highlight] in it underlined with dots.
TextSpan _highlighted(String body, String? highlight, Color underline) {
  final start = highlight == null || highlight.isEmpty ? -1 : body.indexOf(highlight);
  if (start < 0) return TextSpan(text: body);
  final end = start + highlight!.length;
  return TextSpan(
    children: [
      TextSpan(text: body.substring(0, start)),
      TextSpan(
        text: body.substring(start, end),
        style: TextStyle(
          decoration: TextDecoration.underline,
          decorationStyle: TextDecorationStyle.dotted,
          decorationColor: underline,
        ),
      ),
      TextSpan(text: body.substring(end)),
    ],
  );
}

// A card's icon, in the accent color on a tile of its subtle shade.
class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    return ExcludeSemantics(
      child: Container(
        width: _tileSize,
        height: _tileSize,
        decoration: BoxDecoration(
          color: colors.accentPrimarySubtle,
          borderRadius: BorderRadius.all(context.streamRadius.xl),
        ),
        child: Icon(icon, size: 20, color: colors.accentPrimary),
      ),
    );
  }
}

const _tileSize = 40.0;

// The inside of a card, laid out as the compact card and as the full one, and placed between the
// two at the deck's progress. Its children are the icon tile, the title on one line and on two,
// the one-line body, the whole body and the button. The title shows on one line for the first
// half of the way and on two after, in the same place, so a title that fits on one line never
// changes.
class _CardBody extends MultiChildRenderObjectWidget {
  const _CardBody({
    required this.progress,
    required this.measure,
    required this.compactPadding,
    required this.fullPadding,
    required this.compactGap,
    required this.fullGap,
    required this.fullSpacing,
    required this.actionHidden,
    required super.children,
  });

  final double progress;
  final _CardMeasure measure;
  final double compactPadding;
  final double fullPadding;
  // Between the icon and the title.
  final double compactGap;
  final double fullGap;
  // Between the full card's header, body and button.
  final double fullSpacing;
  // How far the button has gone, its room in the full card with it.
  final double actionHidden;

  @override
  _RenderCardBody createRenderObject(BuildContext context) => _RenderCardBody()..update(this);

  @override
  void updateRenderObject(BuildContext context, _RenderCardBody renderObject) =>
      renderObject.update(this);
}

class _CardBodyParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderCardBody extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _CardBodyParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _CardBodyParentData> {
  late _CardBody _config;

  void update(_CardBody config) {
    _config = config;
    markNeedsLayout();
  }

  double get _progress => _config.progress.clamp(0.0, 1.0);

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _CardBodyParentData) child.parentData = _CardBodyParentData();
  }

  @override
  void performLayout() {
    final c = _config;
    final p = _progress;
    final width = constraints.maxWidth;
    final tile = firstChild!;
    final compactTitle = childAfter(tile)!;
    final fullTitle = childAfter(compactTitle)!;
    final compactBody = childAfter(fullTitle)!;
    final fullBody = childAfter(compactBody)!;
    final button = childAfter(fullBody)!;

    double layout(RenderBox child, double maxWidth) {
      child.layout(BoxConstraints(maxWidth: math.max(0, maxWidth)), parentUsesSize: true);
      return child.size.height;
    }

    layout(tile, _tileSize);
    final compactTitleX = c.compactPadding + _tileSize + c.compactGap;
    final fullTitleX = c.fullPadding + _tileSize + c.fullGap;
    // Both titles get the narrower room, so one that fits on one line fits on both.
    final titleWidth = math.min(
      width - compactTitleX - c.compactPadding,
      width - fullTitleX - c.fullPadding,
    );
    final compactTitleHeight = layout(compactTitle, titleWidth);
    final fullTitleHeight = layout(fullTitle, titleWidth);
    final compactBodyHeight = layout(compactBody, width - compactTitleX - c.compactPadding);
    final fullBodyHeight = layout(fullBody, width - 2 * c.fullPadding);
    button.layout(
      BoxConstraints.tightFor(width: math.max(0, width - 2 * c.fullPadding)),
      parentUsesSize: true,
    );

    // The compact card: the icon beside the title over the one-line body, centred together.
    final column = compactTitleHeight + compactBodyHeight;
    final compactHeader = math.max(_tileSize, column);
    final compactTileY = c.compactPadding + (compactHeader - _tileSize) / 2;
    final compactTitleY = c.compactPadding + (compactHeader - column) / 2;
    final compactHeight = 2 * c.compactPadding + compactHeader;

    // The full card: the icon beside the title, then the body and the button.
    final fullHeader = math.max(_tileSize, fullTitleHeight);
    final fullTileY = c.fullPadding + (fullHeader - _tileSize) / 2;
    final fullTitleY = c.fullPadding + (fullHeader - fullTitleHeight) / 2;
    final fullBodyY = c.fullPadding + fullHeader + c.fullSpacing;
    final buttonY = fullBodyY + fullBodyHeight + c.fullSpacing;
    final fullHeight =
        buttonY +
        (button.size.height + c.fullSpacing) * (1 - c.actionHidden) -
        c.fullSpacing +
        c.fullPadding;

    double at(double compact, double full) => compact + (full - compact) * p;
    void place(RenderBox child, double x, double y) =>
        (child.parentData! as _CardBodyParentData).offset = Offset(x, y);

    final tileY = at(compactTileY, fullTileY);
    final titleX = at(compactTitleX, fullTitleX);
    final titleY = at(compactTitleY, fullTitleY);
    // The body and the button keep their place under the header as it moves.
    final follow = tileY - fullTileY;
    place(tile, at(c.compactPadding, c.fullPadding), tileY);
    place(compactTitle, titleX, titleY);
    place(fullTitle, titleX, titleY);
    place(compactBody, titleX, titleY + compactTitleHeight);
    place(fullBody, c.fullPadding, fullBodyY + follow);
    place(button, c.fullPadding, buttonY + follow);

    c.measure
      ..compact = compactHeight
      ..full = math.max(fullHeight, compactHeight);
    size = constraints.constrain(Size(width, at(compactHeight, c.measure.full)));
  }

  bool _shows(RenderBox child) {
    final tile = firstChild!;
    final compactTitle = childAfter(tile)!;
    final fullTitle = childAfter(compactTitle)!;
    if (identical(child, compactTitle)) return _progress < 0.5;
    if (identical(child, fullTitle)) return _progress >= 0.5;
    return true;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    var child = firstChild;
    while (child != null) {
      final parentData = child.parentData! as _CardBodyParentData;
      if (_shows(child)) context.paintChild(child, offset + parentData.offset);
      child = parentData.nextSibling;
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

// The deck's layout: the header and the cards where the deck's progress places them.
//
// Its children are the header, the cards from the last to the first, so the first paints on top,
// and while the deck is folded a tap area over the stack.
class _DeckLayout extends MultiChildRenderObjectWidget {
  const _DeckLayout({
    required this.progress,
    required this.composing,
    required this.pull,
    required this.visibleHeight,
    required this.insetTop,
    required this.insetBottom,
    required this.hasHeader,
    required this.headerGap,
    required this.sidePadding,
    required this.measures,
    required this.geometry,
    required this.moving,
    required this.pick,
    required super.children,
  });

  final double progress;
  final double composing;
  final double pull;
  final double visibleHeight;
  final double insetTop;
  final double insetBottom;
  final bool hasHeader;
  final double headerGap;
  final double sidePadding;
  final List<_CardMeasure> measures;
  final _DeckGeometry geometry;
  // The index of the card moving to the top or back, and how far it has gone.
  final int? moving;
  final double pick;

  @override
  _RenderDeck createRenderObject(BuildContext context) => _RenderDeck()..update(this);

  @override
  void updateRenderObject(BuildContext context, _RenderDeck renderObject) =>
      renderObject.update(this);
}

class _DeckParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderDeck extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _DeckParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _DeckParentData> {
  late _DeckLayout _config;

  void update(_DeckLayout config) {
    _config = config;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _DeckParentData) child.parentData = _DeckParentData();
  }

  // How far `distance` goes, followed one to one at first and less and less on the way to
  // `limit`.
  static double _resisted(double distance, double limit) =>
      limit * (1 - 1 / (distance / limit + 1));

  @override
  void performLayout() {
    final config = _config;
    final width = constraints.maxWidth;
    final cardWidth = math.max<double>(0, width - 2 * config.sidePadding);
    final count = config.measures.length;

    final header = firstChild!;
    header.layout(BoxConstraints(maxWidth: cardWidth), parentUsesSize: true);
    final headerHeight = config.hasHeader ? header.size.height : 0.0;
    final gap = config.hasHeader ? config.headerGap : 0.0;

    final cards = <RenderBox>[];
    var child = childAfter(header);
    for (var i = 0; i < count && child != null; i++) {
      child.layout(BoxConstraints.tightFor(width: cardWidth), parentUsesSize: true);
      cards.add(child);
      child = childAfter(child);
    }
    final tapArea = child;

    final measures = config.measures;
    final compact = count == 0 ? 0.0 : measures.first.compact;
    final p = config.progress.clamp(0.0, 1.0);
    final frames = DeckMorph.frames(
      progress: p,
      compact: compact,
      full: [for (final measure in measures) measure.full],
    );
    final stackHeight = count == 0 ? 0.0 : DeckMorph.stackHeight(compact: compact, count: count);

    final visible = config.visibleHeight;
    final stackTop = math.max(_listTop, (visible - (headerHeight + gap + stackHeight)) / 2);
    final travel = math.max<double>(1, stackTop - _listTop);
    config.geometry.travel = travel;

    final v = config.progress;
    final overshoot = v > 1
        ? -_resisted((v - 1) * travel, 60)
        : v < 0
        ? _resisted(-v * travel, config.geometry.belowLimit)
        : 0.0;
    final deckTop = stackTop + (_listTop - stackTop) * p + overshoot;
    final composingTop = math.max<double>(0, (visible - headerHeight) / 2);
    // The open list pulled past its top moves back, as the deck closes under the finger instead.
    final headerTop =
        config.insetTop + lerpDouble(deckTop, composingTop, config.composing)! - config.pull;
    final cardsTop = headerTop + headerHeight + gap;

    (header.parentData! as _DeckParentData).offset = Offset(
      config.sidePadding + (cardWidth - header.size.width) / 2,
      headerTop,
    );
    var cardsBottom = cardsTop;
    double? pinnedBottom;
    for (var i = 0; i < cards.length; i++) {
      // Laid out last first.
      final index = count - 1 - i;
      var y = cardsTop + frames[index].y;
      if (index == config.moving) {
        y = lerpDouble(y, config.insetTop + _listTop - config.pull, config.pick)!;
        pinnedBottom = y + cards[i].size.height;
      }
      (cards[i].parentData! as _DeckParentData).offset = Offset(config.sidePadding, y);
      cardsBottom = math.max(cardsBottom, y + cards[i].size.height);
    }
    if (tapArea != null) {
      tapArea.layout(BoxConstraints.tight(Size(cardWidth, stackHeight)));
      (tapArea.parentData! as _DeckParentData).offset = Offset(config.sidePadding, cardsTop);
    }

    // A picked card at the top is all there is: the faded cards below it don't scroll.
    if (pinnedBottom != null) cardsBottom = lerpDouble(cardsBottom, pinnedBottom, config.pick)!;
    final contentBottom = lerpDouble(cardsBottom + config.pull + 24 * p, 0, config.composing)!;
    final height = math.max(config.insetTop + visible, contentBottom) + config.insetBottom;
    size = constraints.constrain(Size(width, height));
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
