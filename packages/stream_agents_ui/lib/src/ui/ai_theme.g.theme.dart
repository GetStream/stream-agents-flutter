// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_element

part of 'ai_theme.dart';

// **************************************************************************
// ThemeExtensionsGenerator
// **************************************************************************

mixin _$AITheme on ThemeExtension<AITheme> {
  @override
  ThemeExtension<AITheme> copyWith({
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
  }) {
    final _this = (this as AITheme);

    return AITheme(
      composerTheme: composerTheme ?? _this.composerTheme,
      userBubbleColor: userBubbleColor ?? _this.userBubbleColor,
      userBubbleTextStyle: userBubbleTextStyle ?? _this.userBubbleTextStyle,
      assistantTextStyle: assistantTextStyle ?? _this.assistantTextStyle,
      codeBlockBackgroundColor:
          codeBlockBackgroundColor ?? _this.codeBlockBackgroundColor,
      codeBlockHeaderColor: codeBlockHeaderColor ?? _this.codeBlockHeaderColor,
      codeBlockTextColor: codeBlockTextColor ?? _this.codeBlockTextColor,
      codeBlockLabelColor: codeBlockLabelColor ?? _this.codeBlockLabelColor,
      reasoningRuleColor: reasoningRuleColor ?? _this.reasoningRuleColor,
      reasoningAccentColor: reasoningAccentColor ?? _this.reasoningAccentColor,
      reasoningMaxExpandedHeight:
          reasoningMaxExpandedHeight ?? _this.reasoningMaxExpandedHeight,
      suggestionBackgroundColor:
          suggestionBackgroundColor ?? _this.suggestionBackgroundColor,
      suggestionBorderColor:
          suggestionBorderColor ?? _this.suggestionBorderColor,
      suggestionTextStyle: suggestionTextStyle ?? _this.suggestionTextStyle,
    );
  }

  @override
  ThemeExtension<AITheme> lerp(ThemeExtension<AITheme>? other, double t) {
    if (other is! AITheme) {
      return this;
    }

    final _this = (this as AITheme);

    return AITheme(
      composerTheme: ComposerThemeData.lerp(
        _this.composerTheme,
        other.composerTheme,
        t,
      )!,
      userBubbleColor: Color.lerp(
        _this.userBubbleColor,
        other.userBubbleColor,
        t,
      ),
      userBubbleTextStyle: TextStyle.lerp(
        _this.userBubbleTextStyle,
        other.userBubbleTextStyle,
        t,
      ),
      assistantTextStyle: TextStyle.lerp(
        _this.assistantTextStyle,
        other.assistantTextStyle,
        t,
      ),
      codeBlockBackgroundColor: Color.lerp(
        _this.codeBlockBackgroundColor,
        other.codeBlockBackgroundColor,
        t,
      ),
      codeBlockHeaderColor: Color.lerp(
        _this.codeBlockHeaderColor,
        other.codeBlockHeaderColor,
        t,
      ),
      codeBlockTextColor: Color.lerp(
        _this.codeBlockTextColor,
        other.codeBlockTextColor,
        t,
      ),
      codeBlockLabelColor: Color.lerp(
        _this.codeBlockLabelColor,
        other.codeBlockLabelColor,
        t,
      ),
      reasoningRuleColor: Color.lerp(
        _this.reasoningRuleColor,
        other.reasoningRuleColor,
        t,
      ),
      reasoningAccentColor: Color.lerp(
        _this.reasoningAccentColor,
        other.reasoningAccentColor,
        t,
      ),
      reasoningMaxExpandedHeight: lerpDouble$(
        _this.reasoningMaxExpandedHeight,
        other.reasoningMaxExpandedHeight,
        t,
      ),
      suggestionBackgroundColor: Color.lerp(
        _this.suggestionBackgroundColor,
        other.suggestionBackgroundColor,
        t,
      ),
      suggestionBorderColor: Color.lerp(
        _this.suggestionBorderColor,
        other.suggestionBorderColor,
        t,
      ),
      suggestionTextStyle: TextStyle.lerp(
        _this.suggestionTextStyle,
        other.suggestionTextStyle,
        t,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other.runtimeType != runtimeType) {
      return false;
    }

    final _this = (this as AITheme);
    final _other = (other as AITheme);

    return _other.composerTheme == _this.composerTheme &&
        _other.userBubbleColor == _this.userBubbleColor &&
        _other.userBubbleTextStyle == _this.userBubbleTextStyle &&
        _other.assistantTextStyle == _this.assistantTextStyle &&
        _other.codeBlockBackgroundColor == _this.codeBlockBackgroundColor &&
        _other.codeBlockHeaderColor == _this.codeBlockHeaderColor &&
        _other.codeBlockTextColor == _this.codeBlockTextColor &&
        _other.codeBlockLabelColor == _this.codeBlockLabelColor &&
        _other.reasoningRuleColor == _this.reasoningRuleColor &&
        _other.reasoningAccentColor == _this.reasoningAccentColor &&
        _other.reasoningMaxExpandedHeight == _this.reasoningMaxExpandedHeight &&
        _other.suggestionBackgroundColor == _this.suggestionBackgroundColor &&
        _other.suggestionBorderColor == _this.suggestionBorderColor &&
        _other.suggestionTextStyle == _this.suggestionTextStyle;
  }

  @override
  int get hashCode {
    final _this = (this as AITheme);

    return Object.hash(
      runtimeType,
      _this.composerTheme,
      _this.userBubbleColor,
      _this.userBubbleTextStyle,
      _this.assistantTextStyle,
      _this.codeBlockBackgroundColor,
      _this.codeBlockHeaderColor,
      _this.codeBlockTextColor,
      _this.codeBlockLabelColor,
      _this.reasoningRuleColor,
      _this.reasoningAccentColor,
      _this.reasoningMaxExpandedHeight,
      _this.suggestionBackgroundColor,
      _this.suggestionBorderColor,
      _this.suggestionTextStyle,
    );
  }
}
