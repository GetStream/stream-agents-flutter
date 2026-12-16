import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'agent_session_view.dart';
import 'message_composer.dart';
import 'message_list.dart';

/// Floats [composer], with whatever goes with it such as suggestions, over the bottom of [child],
/// as [AgentSessionView] does. The conversation scrolls on beneath it, and a [MessageList] keeps
/// its last message clear of it.
///
/// [AgentSessionView] already floats its composer. Use [FloatingComposer] for a screen of your own
/// built around [MessageList], to float the composer the same way:
///
/// ```dart
/// FloatingComposer(
///   composer: Column(
///     mainAxisSize: MainAxisSize.min,
///     children: [
///       SuggestionsView(suggestions: starters, onSuggestionSelected: send),
///       MessageComposer(session: controller),
///     ],
///   ),
///   child: MessageList(controller: controller),
/// )
/// ```
///
/// Give it the area the conversation and the composer share, such as a [Scaffold]'s body: the
/// composer sits at its bottom, so with the [Scaffold]'s default `resizeToAvoidBottomInset` it
/// rides on the keyboard. The composer keeps clear of the bottom safe area itself, as
/// [MessageComposer] does by default.
///
/// A [MessageComposer] in it fades the conversation out under its field into `backgroundApp`, or
/// into the color of a [ComposerFadeColor] above it, for a page of another color. It doesn't fade
/// outside a [FloatingComposer]. Only a [MessageComposer] paints the fade: suggestions or a banner
/// above it, or a composer of your own, float with nothing behind them and paint their own
/// background if they need one.
///
/// [child] fills the whole area, under [composer], and sees the larger of [composer]'s height and
/// its own bottom padding as the bottom of [MediaQueryData.padding], as the body of a [Scaffold]
/// with `extendBody` sees its bottom bar's. [MessageList], a [ListView] with no padding of its own
/// and a [SafeArea] keep clear of it by themselves. A [CustomScrollView], or anything else that
/// doesn't, reads it with [MediaQuery.paddingOf] and adds it to its bottom padding. It follows
/// [composer] as it grows and shrinks, with more lines, photos or suggestions, in the same frame.
///
/// To keep the composer below the conversation instead, place the two in a [Column], with the
/// list in an [Expanded]. [MessageList] adds the bottom padding of the [MediaQuery] to its own,
/// so remove it there, as the composer keeps clear of the safe area itself:
///
/// ```dart
/// Column(
///   children: [
///     Expanded(
///       child: MediaQuery.removePadding(
///         context: context,
///         removeBottom: true,
///         child: MessageList(controller: controller),
///       ),
///     ),
///     MessageComposer(session: controller),
///   ],
/// )
/// ```
class FloatingComposer extends StatelessWidget {
  /// Floats [composer] over the bottom of [child].
  const FloatingComposer({super.key, required this.composer, required this.child});

  /// What floats over the bottom of [child], such as a [MessageComposer] with suggestions above
  /// it. It gets the full width and its own height.
  final Widget composer;

  /// What scrolls on beneath [composer], such as a [MessageList].
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomMultiChildLayout(
      delegate: _FloatingComposerLayout(),
      children: [
        LayoutId(
          id: _Slot.child,
          // Built during layout, once the composer's height is known, so the child keeps clear
          // of it in the same frame rather than the next.
          child: LayoutBuilder(
            builder: (context, constraints) {
              final composerHeight = (constraints as _ChildConstraints).composerHeight;
              final metrics = MediaQuery.of(context);
              return MediaQuery(
                data: metrics.copyWith(
                  padding: metrics.padding.copyWith(
                    bottom: math.max(metrics.padding.bottom, composerHeight),
                  ),
                ),
                child: child,
              );
            },
          ),
        ),
        LayoutId(
          id: _Slot.composer,
          child: ComposerFloats(child: composer),
        ),
      ],
    );
  }
}

enum _Slot { child, composer }

class _FloatingComposerLayout extends MultiChildLayoutDelegate {
  _FloatingComposerLayout();

  @override
  void performLayout(Size size) {
    final composerSize = layoutChild(
      _Slot.composer,
      BoxConstraints(minWidth: size.width, maxWidth: size.width, maxHeight: size.height),
    );
    positionChild(_Slot.composer, Offset(0, size.height - composerSize.height));
    layoutChild(_Slot.child, _ChildConstraints(size, composerSize.height));
    positionChild(_Slot.child, Offset.zero);
  }

  @override
  bool shouldRelayout(_FloatingComposerLayout oldDelegate) => false;
}

// Carries the composer's height to the child's LayoutBuilder, which builds again when it
// changes because it takes part in ==.
class _ChildConstraints extends BoxConstraints {
  _ChildConstraints(super.size, this.composerHeight) : super.tight();

  final double composerHeight;

  @override
  bool operator ==(Object other) =>
      other is _ChildConstraints && super == other && other.composerHeight == composerHeight;

  @override
  int get hashCode => Object.hash(super.hashCode, composerHeight);
}
