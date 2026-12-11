// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

import 'attachment_picker_theme.dart';
import 'code_block_theme.dart';
import 'composer_theme.dart';
import 'conversation_theme.dart';
import 'message_attachments_theme.dart';
import 'reasoning_theme.dart';
import 'suggestions_theme.dart';
import 'tool_approval_theme.dart';
import 'tool_call_theme.dart';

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
    this.attachmentPickerTheme = const AttachmentPickerThemeData(),
    this.conversationTheme = const ConversationThemeData(),
    this.codeBlockTheme = const CodeBlockThemeData(),
    this.reasoningTheme = const ReasoningThemeData(),
    this.suggestionsTheme = const SuggestionsThemeData(),
    this.toolCallTheme = const ToolCallThemeData(),
    this.toolApprovalTheme = const ToolApprovalThemeData(),
    this.messageAttachmentsTheme = const MessageAttachmentsThemeData(),
  });

  /// Colors and text styles of [MessageComposer].
  final ComposerThemeData composerTheme;

  /// Colors and text styles of the menu [MessageComposer]'s `+` button opens.
  final AttachmentPickerThemeData attachmentPickerTheme;

  /// Colors and text styles of the messages in a conversation.
  final ConversationThemeData conversationTheme;

  /// Colors and text styles of [CodeBlockView].
  final CodeBlockThemeData codeBlockTheme;

  /// Colors, text styles and height of [StreamingReasoningView].
  final ReasoningThemeData reasoningTheme;

  /// Colors and text style of [SuggestionsView].
  final SuggestionsThemeData suggestionsTheme;

  /// Colors and text styles of the agent's tool calls.
  final ToolCallThemeData toolCallTheme;

  /// Colors and text styles of the cards that ask to allow a tool call or to sign in.
  final ToolApprovalThemeData toolApprovalTheme;

  /// Colors and text style of the photos and files in a sent message.
  final MessageAttachmentsThemeData messageAttachmentsTheme;

  /// Returns the [AITheme] registered on the nearest [Theme], or an empty one, whose every
  /// component falls back to the Stream design tokens.
  static AITheme of(BuildContext context) =>
      Theme.of(context).extension<AITheme>() ?? const AITheme();
}
