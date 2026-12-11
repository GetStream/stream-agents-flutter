// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

import 'composer_theme.dart';

part 'ai_theme.g.theme.dart';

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
@ThemeExtensions(buildContextExtension: false)
class AITheme extends ThemeExtension<AITheme> with _$AITheme {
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

  /// Background of fenced code blocks, which keep a dark frame in both appearances.
  final Color? codeBlockBackgroundColor;

  /// Header bar of fenced code blocks.
  final Color? codeBlockHeaderColor;

  /// Code inside fenced code blocks.
  final Color? codeBlockTextColor;

  /// Language label and copy icon in code block headers.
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
}
