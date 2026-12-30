import 'package:flutter/widgets.dart';
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

import 'ai_theme.dart';

part 'tool_approval_theme.g.theme.dart';

/// Overrides the [ToolApprovalCard] and [ToolAuthorizationCard] theme for the widgets below it.
///
/// What it sets is laid over [AITheme.toolApprovalTheme].
///
/// A [ToolApprovalTheme] below another one replaces it rather than adding to it.
class ToolApprovalTheme extends InheritedTheme {
  /// Creates a [ToolApprovalTheme].
  const ToolApprovalTheme({super.key, required this.data, required super.child});

  /// The tool approval theme for the widgets below.
  final ToolApprovalThemeData data;

  /// Returns [AITheme.toolApprovalTheme] with the nearest [ToolApprovalTheme]'s fields laid over
  /// it.
  static ToolApprovalThemeData of(BuildContext context) {
    final local = context.dependOnInheritedWidgetOfExactType<ToolApprovalTheme>();
    return AITheme.of(context).toolApprovalTheme.merge(local?.data);
  }

  @override
  Widget wrap(BuildContext context, Widget child) => ToolApprovalTheme(data: data, child: child);

  @override
  bool updateShouldNotify(ToolApprovalTheme oldWidget) => data != oldWidget.data;
}

/// Colors and text styles of the cards that ask the person to allow a tool call or to sign in,
/// [ToolApprovalCard] and [ToolAuthorizationCard], set through [AITheme.toolApprovalTheme] or a
/// [ToolApprovalTheme].
///
/// Every field is optional. One left `null` takes the Stream design token the Agent SDK design
/// uses for it, from the ambient `StreamTheme`. The question on a voice call takes this theme too,
/// over `bodyEmphasis`, `bodyDefault` and `borderSubtle`.
@themeGen
@immutable
class ToolApprovalThemeData with _$ToolApprovalThemeData {
  /// Creates a [ToolApprovalThemeData].
  const ToolApprovalThemeData({
    this.titleStyle,
    this.messageStyle,
    this.backgroundColor,
    this.borderColor,
    this.elevation,
    this.shadowColor,
    this.accentColor,
    this.failureStyle,
  });

  /// The question, such as "Allow search?". Laid over `captionEmphasis` in `textPrimary`.
  final TextStyle? titleStyle;

  /// The agent's reason and what allowing the call shares. Laid over `metadataDefault` in
  /// `textSecondary`.
  final TextStyle? messageStyle;

  /// Fill of the card, which is raised over the conversation. Defaults to
  /// `backgroundElevation1`.
  final Color? backgroundColor;

  /// Edge of the card. Defaults to `borderDefault`.
  final Color? borderColor;

  /// How far the card is raised over the conversation. Defaults to `StreamElevation.level1`.
  final double? elevation;

  /// The color of the shadow the card casts at [elevation]. Defaults to
  /// `StreamColorScheme.shadowColor`.
  final Color? shadowColor;

  /// The card's icon and the fill of the button that allows the call or signs in. Defaults to
  /// `accentPrimary`. A color set here gets a black or white label, whichever reads on it.
  final Color? accentColor;

  /// The note when an answer could not be sent. Laid over `metadataDefault` in `accentError`.
  final TextStyle? failureStyle;

  /// Linearly interpolates between two tool approval themes.
  static ToolApprovalThemeData? lerp(
    ToolApprovalThemeData? a,
    ToolApprovalThemeData? b,
    double t,
  ) => _$ToolApprovalThemeData.lerp(a, b, t);
}
