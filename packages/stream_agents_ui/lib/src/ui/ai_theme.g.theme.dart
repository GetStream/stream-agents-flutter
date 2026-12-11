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
    ConversationThemeData? conversationTheme,
    CodeBlockThemeData? codeBlockTheme,
    Color? reasoningRuleColor,
    Color? reasoningAccentColor,
    double? reasoningMaxExpandedHeight,
    SuggestionsThemeData? suggestionsTheme,
  }) {
    final _this = (this as AITheme);

    return AITheme(
      composerTheme: composerTheme ?? _this.composerTheme,
      conversationTheme: conversationTheme ?? _this.conversationTheme,
      codeBlockTheme: codeBlockTheme ?? _this.codeBlockTheme,
      reasoningRuleColor: reasoningRuleColor ?? _this.reasoningRuleColor,
      reasoningAccentColor: reasoningAccentColor ?? _this.reasoningAccentColor,
      reasoningMaxExpandedHeight:
          reasoningMaxExpandedHeight ?? _this.reasoningMaxExpandedHeight,
      suggestionsTheme: suggestionsTheme ?? _this.suggestionsTheme,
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
      conversationTheme: ConversationThemeData.lerp(
        _this.conversationTheme,
        other.conversationTheme,
        t,
      )!,
      codeBlockTheme: CodeBlockThemeData.lerp(
        _this.codeBlockTheme,
        other.codeBlockTheme,
        t,
      )!,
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
      suggestionsTheme: SuggestionsThemeData.lerp(
        _this.suggestionsTheme,
        other.suggestionsTheme,
        t,
      )!,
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
        _other.conversationTheme == _this.conversationTheme &&
        _other.codeBlockTheme == _this.codeBlockTheme &&
        _other.reasoningRuleColor == _this.reasoningRuleColor &&
        _other.reasoningAccentColor == _this.reasoningAccentColor &&
        _other.reasoningMaxExpandedHeight == _this.reasoningMaxExpandedHeight &&
        _other.suggestionsTheme == _this.suggestionsTheme;
  }

  @override
  int get hashCode {
    final _this = (this as AITheme);

    return Object.hash(
      runtimeType,
      _this.composerTheme,
      _this.conversationTheme,
      _this.codeBlockTheme,
      _this.reasoningRuleColor,
      _this.reasoningAccentColor,
      _this.reasoningMaxExpandedHeight,
      _this.suggestionsTheme,
    );
  }
}
