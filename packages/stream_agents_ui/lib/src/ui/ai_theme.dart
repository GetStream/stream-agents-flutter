import 'dart:ui' show lerpDouble;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'composer_theme.dart';

/// The Stream Agents widgets' own styles, as a Material [ThemeExtension].
///
/// Colors, text and spacing come from the Stream design tokens: the `StreamTheme` from
/// `stream_core_flutter` that the app registers on its [ThemeData], or, when there is none, its
/// defaults for the app's brightness. [AITheme] only holds what an app sets for a component on
/// top of those tokens, and every field is optional, so one theme serves light and dark.
///
/// ```dart
/// MaterialApp(
///   theme: ThemeData(
///     extensions: [
///       StreamTheme.light(),
///       const AITheme(composerTheme: ComposerThemeData(sendButtonBackgroundColor: Colors.teal)),
///     ],
///   ),
/// )
/// ```
@immutable
class AITheme extends ThemeExtension<AITheme> {
  /// Creates an [AITheme].
  const AITheme({
    this.composerTheme = const ComposerThemeData(),
    this.userBubbleColor,
    this.userBubbleTextStyle,
    this.assistantTextStyle,
    this.codeBlockBackgroundColor,
    this.codeBlockHeaderColor,
    this.codeBlockTextColor,
    this.codeBlockLabelColor,
    this.reasoningRuleColor,
    this.reasoningAccentColor,
    this.reasoningMaxExpandedHeight,
    this.suggestionBackgroundColor,
    this.suggestionBorderColor,
    this.suggestionTextStyle,
  });

  /// Colors of [MessageComposer].
  final ComposerThemeData composerTheme;

  /// Fill of the user's message bubble. Defaults to `backgroundSurfaceSubtle`.
  final Color? userBubbleColor;

  /// Text style of the user's message. Its color defaults to `textPrimary`.
  final TextStyle? userBubbleTextStyle;

  /// Text style of the assistant's replies. Its color defaults to `textPrimary`.
  final TextStyle? assistantTextStyle;

  /// Background of fenced code blocks, which keep a dark frame in both appearances. Defaults to
  /// `Color(0xFF16181D)`.
  final Color? codeBlockBackgroundColor;

  /// Header bar of fenced code blocks. Defaults to `Color(0xFF1E2028)`.
  final Color? codeBlockHeaderColor;

  /// Code inside fenced code blocks. Defaults to `Color(0xFFE6EDF3)`.
  final Color? codeBlockTextColor;

  /// Language label and copy icon in code block headers. Defaults to `Color(0xFF9BA3B0)`.
  final Color? codeBlockLabelColor;

  /// Rail beside folded or finished reasoning. Defaults to `borderDefault`.
  final Color? reasoningRuleColor;

  /// Rail and shimmer of reasoning that is still running. Defaults to `accentPrimary`.
  final Color? reasoningAccentColor;

  /// Tallest an expanded reasoning panel grows before it scrolls. Defaults to `220`.
  final double? reasoningMaxExpandedHeight;

  /// Fill of suggestion chips. Defaults to `backgroundApp`.
  final Color? suggestionBackgroundColor;

  /// Edge of suggestion chips. Defaults to `borderDefault`.
  final Color? suggestionBorderColor;

  /// Label of suggestion chips. Its color defaults to `textSecondary`.
  final TextStyle? suggestionTextStyle;

  /// Returns the [AITheme] registered on the nearest [Theme], or an empty one, whose every
  /// component falls back to the Stream design tokens.
  static AITheme of(BuildContext context) =>
      Theme.of(context).extension<AITheme>() ?? const AITheme();

  @override
  AITheme copyWith({
    ComposerThemeData? composerTheme,
    Color? userBubbleColor,
    TextStyle? userBubbleTextStyle,
    TextStyle? assistantTextStyle,
    Color? codeBlockBackgroundColor,
    Color? codeBlockHeaderColor,
    Color? codeBlockTextColor,
    Color? codeBlockLabelColor,
    Color? reasoningRuleColor,
    Color? reasoningAccentColor,
    double? reasoningMaxExpandedHeight,
    Color? suggestionBackgroundColor,
    Color? suggestionBorderColor,
    TextStyle? suggestionTextStyle,
  }) => AITheme(
    composerTheme: composerTheme ?? this.composerTheme,
    userBubbleColor: userBubbleColor ?? this.userBubbleColor,
    userBubbleTextStyle: userBubbleTextStyle ?? this.userBubbleTextStyle,
    assistantTextStyle: assistantTextStyle ?? this.assistantTextStyle,
    codeBlockBackgroundColor: codeBlockBackgroundColor ?? this.codeBlockBackgroundColor,
    codeBlockHeaderColor: codeBlockHeaderColor ?? this.codeBlockHeaderColor,
    codeBlockTextColor: codeBlockTextColor ?? this.codeBlockTextColor,
    codeBlockLabelColor: codeBlockLabelColor ?? this.codeBlockLabelColor,
    reasoningRuleColor: reasoningRuleColor ?? this.reasoningRuleColor,
    reasoningAccentColor: reasoningAccentColor ?? this.reasoningAccentColor,
    reasoningMaxExpandedHeight: reasoningMaxExpandedHeight ?? this.reasoningMaxExpandedHeight,
    suggestionBackgroundColor: suggestionBackgroundColor ?? this.suggestionBackgroundColor,
    suggestionBorderColor: suggestionBorderColor ?? this.suggestionBorderColor,
    suggestionTextStyle: suggestionTextStyle ?? this.suggestionTextStyle,
  );

  @override
  AITheme lerp(covariant AITheme? other, double t) {
    if (other == null || identical(this, other)) return this;
    return AITheme(
      composerTheme: ComposerThemeData.lerp(composerTheme, other.composerTheme, t),
      userBubbleColor: Color.lerp(userBubbleColor, other.userBubbleColor, t),
      userBubbleTextStyle: TextStyle.lerp(userBubbleTextStyle, other.userBubbleTextStyle, t),
      assistantTextStyle: TextStyle.lerp(assistantTextStyle, other.assistantTextStyle, t),
      codeBlockBackgroundColor: Color.lerp(
        codeBlockBackgroundColor,
        other.codeBlockBackgroundColor,
        t,
      ),
      codeBlockHeaderColor: Color.lerp(codeBlockHeaderColor, other.codeBlockHeaderColor, t),
      codeBlockTextColor: Color.lerp(codeBlockTextColor, other.codeBlockTextColor, t),
      codeBlockLabelColor: Color.lerp(codeBlockLabelColor, other.codeBlockLabelColor, t),
      reasoningRuleColor: Color.lerp(reasoningRuleColor, other.reasoningRuleColor, t),
      reasoningAccentColor: Color.lerp(reasoningAccentColor, other.reasoningAccentColor, t),
      reasoningMaxExpandedHeight: lerpDouble(
        reasoningMaxExpandedHeight,
        other.reasoningMaxExpandedHeight,
        t,
      ),
      suggestionBackgroundColor: Color.lerp(
        suggestionBackgroundColor,
        other.suggestionBackgroundColor,
        t,
      ),
      suggestionBorderColor: Color.lerp(suggestionBorderColor, other.suggestionBorderColor, t),
      suggestionTextStyle: TextStyle.lerp(suggestionTextStyle, other.suggestionTextStyle, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AITheme &&
          other.composerTheme == composerTheme &&
          other.userBubbleColor == userBubbleColor &&
          other.userBubbleTextStyle == userBubbleTextStyle &&
          other.assistantTextStyle == assistantTextStyle &&
          other.codeBlockBackgroundColor == codeBlockBackgroundColor &&
          other.codeBlockHeaderColor == codeBlockHeaderColor &&
          other.codeBlockTextColor == codeBlockTextColor &&
          other.codeBlockLabelColor == codeBlockLabelColor &&
          other.reasoningRuleColor == reasoningRuleColor &&
          other.reasoningAccentColor == reasoningAccentColor &&
          other.reasoningMaxExpandedHeight == reasoningMaxExpandedHeight &&
          other.suggestionBackgroundColor == suggestionBackgroundColor &&
          other.suggestionBorderColor == suggestionBorderColor &&
          other.suggestionTextStyle == suggestionTextStyle;

  @override
  int get hashCode => Object.hash(
    composerTheme,
    userBubbleColor,
    userBubbleTextStyle,
    assistantTextStyle,
    codeBlockBackgroundColor,
    codeBlockHeaderColor,
    codeBlockTextColor,
    codeBlockLabelColor,
    reasoningRuleColor,
    reasoningAccentColor,
    reasoningMaxExpandedHeight,
    suggestionBackgroundColor,
    suggestionBorderColor,
    suggestionTextStyle,
  );
}
