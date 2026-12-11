import 'package:flutter/widgets.dart';
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

import 'ai_theme.dart';

part 'reasoning_theme.g.theme.dart';

/// Overrides the [StreamingReasoningView] theme for the widgets below it.
///
/// What it sets is laid over [AITheme.reasoningTheme].
///
/// A [ReasoningTheme] below another one replaces it rather than adding to it. To keep what the
/// outer one set, build `data` from `ReasoningTheme.of(context).merge(...)`.
class ReasoningTheme extends InheritedTheme {
  /// Creates a [ReasoningTheme].
  const ReasoningTheme({super.key, required this.data, required super.child});

  /// The reasoning theme for the widgets below.
  final ReasoningThemeData data;

  /// Returns [AITheme.reasoningTheme] with the nearest [ReasoningTheme]'s fields laid over it.
  static ReasoningThemeData of(BuildContext context) {
    final local = context.dependOnInheritedWidgetOfExactType<ReasoningTheme>();
    return AITheme.of(context).reasoningTheme.merge(local?.data);
  }

  @override
  Widget wrap(BuildContext context, Widget child) => ReasoningTheme(data: data, child: child);

  @override
  bool updateShouldNotify(ReasoningTheme oldWidget) => data != oldWidget.data;
}

/// Colors, text styles and height of [StreamingReasoningView], set through
/// [AITheme.reasoningTheme] or a [ReasoningTheme].
///
/// Every field is optional. One left `null` takes the Stream design token the Agent SDK design
/// uses for it, from the ambient `StreamTheme`.
@themeGen
@immutable
class ReasoningThemeData with _$ReasoningThemeData {
  /// Creates a [ReasoningThemeData].
  const ReasoningThemeData({
    this.titleStyle,
    this.textStyle,
    this.footnoteStyle,
    this.shimmerColor,
    this.ruleColor,
    this.maxExpandedHeight,
  });

  /// The header, such as "Thinking…" and "Thought for 12s", whose color its icons take too. Laid
  /// over `captionDefault` in `textSecondary`.
  final TextStyle? titleStyle;

  /// The reasoning itself. Laid over `captionDefault` in `textSecondary`.
  final TextStyle? textStyle;

  /// The note under the open reasoning. Laid over `metadataDefault` in `textTertiary`.
  final TextStyle? footnoteStyle;

  /// The highlight that sweeps across the header, and the rule beside the reasoning, while the
  /// model thinks. Defaults to `textPrimary`.
  final Color? shimmerColor;

  /// The rule beside the reasoning once the model is done. Defaults to `borderDefault`.
  final Color? ruleColor;

  /// Tallest an expanded reasoning panel grows before it scrolls. Defaults to 220.
  final double? maxExpandedHeight;

  /// Linearly interpolates between two reasoning themes.
  static ReasoningThemeData? lerp(ReasoningThemeData? a, ReasoningThemeData? b, double t) =>
      _$ReasoningThemeData.lerp(a, b, t);
}
