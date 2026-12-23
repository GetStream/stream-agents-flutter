import 'package:flutter/widgets.dart';
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

import 'ai_theme.dart';

part 'conversation_theme.g.theme.dart';

/// Overrides the conversation theme for the widgets below it.
///
/// What it sets is laid over [AITheme.conversationTheme].
///
/// A [ConversationTheme] below another one replaces it rather than adding to it.
class ConversationTheme extends InheritedTheme {
  /// Creates a [ConversationTheme].
  const ConversationTheme({super.key, required this.data, required super.child});

  /// The conversation theme for the widgets below.
  final ConversationThemeData data;

  /// Returns [AITheme.conversationTheme] with the nearest [ConversationTheme]'s fields laid over
  /// it.
  static ConversationThemeData of(BuildContext context) {
    final local = context.dependOnInheritedWidgetOfExactType<ConversationTheme>();
    return AITheme.of(context).conversationTheme.merge(local?.data);
  }

  @override
  Widget wrap(BuildContext context, Widget child) => ConversationTheme(data: data, child: child);

  @override
  bool updateShouldNotify(ConversationTheme oldWidget) => data != oldWidget.data;
}

/// Colors and text styles of a conversation: its messages, the buttons under the agent's replies,
/// its spinners and the button that scrolls to its end, set through
/// [AITheme.conversationTheme] or a [ConversationTheme].
///
/// Every field is optional. One left `null` takes the Stream design token the Agent SDK design
/// uses for it, from the ambient `StreamTheme`.
@themeGen
@immutable
class ConversationThemeData with _$ConversationThemeData {
  /// Creates a [ConversationThemeData].
  const ConversationThemeData({
    this.userMessageBackgroundColor,
    this.userMessageTextStyle,
    this.assistantMessageTextStyle,
    this.assistantMessageLinkColor,
    this.assistantMessageTableBorderColor,
    this.messageActionColor,
    this.loadingIndicatorColor,
    this.scrollButtonBackgroundColor,
    this.scrollButtonIconColor,
    this.scrollButtonBorderColor,
  });

  /// Fill of a message the person sent. Defaults to the brand's `shade100`.
  final Color? userMessageBackgroundColor;

  /// Text of a message the person sent. Laid over `bodyDefault` in the brand's `shade900`.
  final TextStyle? userMessageTextStyle;

  /// Text of the agent's replies. Laid over `bodyDefault` in `textPrimary`.
  final TextStyle? assistantMessageTextStyle;

  /// Links in the agent's replies. Defaults to `textLink`.
  final Color? assistantMessageLinkColor;

  /// Borders of the tables in the agent's replies. Defaults to `borderDefault`.
  final Color? assistantMessageTableBorderColor;

  /// The buttons under a reply, such as copy and regenerate. Defaults to the foreground of a
  /// secondary ghost `StreamButton`, which is `textPrimary` unless the app's `StreamButtonTheme`
  /// sets it.
  final Color? messageActionColor;

  /// The spinners shown while the conversation or older messages load. Defaults to
  /// `textSecondary`.
  final Color? loadingIndicatorColor;

  /// Fill of the button that scrolls to the end of the conversation. Defaults to
  /// `backgroundElevation1` unless the app's `StreamButtonTheme` sets it.
  final Color? scrollButtonBackgroundColor;

  /// Arrow of the button that scrolls to the end of the conversation. Defaults to `textPrimary`
  /// unless the app's `StreamButtonTheme` sets it.
  final Color? scrollButtonIconColor;

  /// Edge of the button that scrolls to the end of the conversation. Defaults to `borderDefault`
  /// unless the app's `StreamButtonTheme` sets it.
  final Color? scrollButtonBorderColor;

  /// Linearly interpolates between two conversation themes.
  static ConversationThemeData? lerp(
    ConversationThemeData? a,
    ConversationThemeData? b,
    double t,
  ) => _$ConversationThemeData.lerp(a, b, t);
}
