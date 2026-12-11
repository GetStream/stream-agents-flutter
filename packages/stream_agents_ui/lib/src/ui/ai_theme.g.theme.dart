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
    AttachmentPickerThemeData? attachmentPickerTheme,
    ConversationThemeData? conversationTheme,
    CodeBlockThemeData? codeBlockTheme,
    ReasoningThemeData? reasoningTheme,
    SuggestionsThemeData? suggestionsTheme,
    ToolCallThemeData? toolCallTheme,
    ToolApprovalThemeData? toolApprovalTheme,
    MessageAttachmentsThemeData? messageAttachmentsTheme,
  }) {
    final _this = (this as AITheme);

    return AITheme(
      composerTheme: composerTheme ?? _this.composerTheme,
      attachmentPickerTheme:
          attachmentPickerTheme ?? _this.attachmentPickerTheme,
      conversationTheme: conversationTheme ?? _this.conversationTheme,
      codeBlockTheme: codeBlockTheme ?? _this.codeBlockTheme,
      reasoningTheme: reasoningTheme ?? _this.reasoningTheme,
      suggestionsTheme: suggestionsTheme ?? _this.suggestionsTheme,
      toolCallTheme: toolCallTheme ?? _this.toolCallTheme,
      toolApprovalTheme: toolApprovalTheme ?? _this.toolApprovalTheme,
      messageAttachmentsTheme:
          messageAttachmentsTheme ?? _this.messageAttachmentsTheme,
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
      attachmentPickerTheme: AttachmentPickerThemeData.lerp(
        _this.attachmentPickerTheme,
        other.attachmentPickerTheme,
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
      reasoningTheme: ReasoningThemeData.lerp(
        _this.reasoningTheme,
        other.reasoningTheme,
        t,
      )!,
      suggestionsTheme: SuggestionsThemeData.lerp(
        _this.suggestionsTheme,
        other.suggestionsTheme,
        t,
      )!,
      toolCallTheme: ToolCallThemeData.lerp(
        _this.toolCallTheme,
        other.toolCallTheme,
        t,
      )!,
      toolApprovalTheme: ToolApprovalThemeData.lerp(
        _this.toolApprovalTheme,
        other.toolApprovalTheme,
        t,
      )!,
      messageAttachmentsTheme: MessageAttachmentsThemeData.lerp(
        _this.messageAttachmentsTheme,
        other.messageAttachmentsTheme,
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
        _other.attachmentPickerTheme == _this.attachmentPickerTheme &&
        _other.conversationTheme == _this.conversationTheme &&
        _other.codeBlockTheme == _this.codeBlockTheme &&
        _other.reasoningTheme == _this.reasoningTheme &&
        _other.suggestionsTheme == _this.suggestionsTheme &&
        _other.toolCallTheme == _this.toolCallTheme &&
        _other.toolApprovalTheme == _this.toolApprovalTheme &&
        _other.messageAttachmentsTheme == _this.messageAttachmentsTheme;
  }

  @override
  int get hashCode {
    final _this = (this as AITheme);

    return Object.hash(
      runtimeType,
      _this.composerTheme,
      _this.attachmentPickerTheme,
      _this.conversationTheme,
      _this.codeBlockTheme,
      _this.reasoningTheme,
      _this.suggestionsTheme,
      _this.toolCallTheme,
      _this.toolApprovalTheme,
      _this.messageAttachmentsTheme,
    );
  }
}
