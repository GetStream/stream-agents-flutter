import 'package:flutter/widgets.dart';
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

import 'ai_theme.dart';

part 'tool_call_theme.g.theme.dart';

/// Overrides the [AIToolCallView] and `ToolCallsPanel` theme for the widgets below it.
///
/// What it sets is laid over [AITheme.toolCallTheme].
///
/// A [ToolCallTheme] below another one replaces it rather than adding to it.
class ToolCallTheme extends InheritedTheme {
  /// Creates a [ToolCallTheme].
  const ToolCallTheme({super.key, required this.data, required super.child});

  /// The tool call theme for the widgets below.
  final ToolCallThemeData data;

  /// Returns [AITheme.toolCallTheme] with the nearest [ToolCallTheme]'s fields laid over it.
  static ToolCallThemeData of(BuildContext context) {
    final local = context.dependOnInheritedWidgetOfExactType<ToolCallTheme>();
    return AITheme.of(context).toolCallTheme.merge(local?.data);
  }

  @override
  Widget wrap(BuildContext context, Widget child) => ToolCallTheme(data: data, child: child);

  @override
  bool updateShouldNotify(ToolCallTheme oldWidget) => data != oldWidget.data;
}

/// Colors and text styles of the agent's tool calls, in [AIToolCallView] and `ToolCallsPanel`,
/// set through [AITheme.toolCallTheme] or a [ToolCallTheme].
///
/// Every field is optional. One left `null` takes the Stream design token the Agent SDK design
/// uses for it, from the ambient `StreamTheme`.
@themeGen
@immutable
class ToolCallThemeData with _$ToolCallThemeData {
  /// Creates a [ToolCallThemeData].
  const ToolCallThemeData({
    this.titleStyle,
    this.detailStyle,
    this.accentColor,
    this.successColor,
    this.failureColor,
    this.elevation,
    this.shadowColor,
  });

  /// What a call is doing, such as "Checking your location". Laid over `captionDefault` in
  /// `textPrimary`.
  final TextStyle? titleStyle;

  /// A call's outcome and duration. Laid over `metadataDefault` in `textSecondary`.
  final TextStyle? detailStyle;

  /// A call in progress or waiting, and its "Try again" button. Defaults to `accentPrimary`.
  final Color? accentColor;

  /// The mark of a call that finished. Defaults to `accentSuccess`.
  final Color? successColor;

  /// The mark and outcome of a call that failed. Defaults to `accentError`.
  final Color? failureColor;

  /// How far the calls' surface is raised over the conversation. Defaults to
  /// `StreamElevation.level1`.
  final double? elevation;

  /// The color of the shadow the calls' surface casts at [elevation]. Defaults to
  /// `StreamColorScheme.shadowColor`.
  final Color? shadowColor;

  /// Linearly interpolates between two tool call themes.
  static ToolCallThemeData? lerp(ToolCallThemeData? a, ToolCallThemeData? b, double t) =>
      _$ToolCallThemeData.lerp(a, b, t);
}
