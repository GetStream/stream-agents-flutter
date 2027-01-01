import 'package:flutter/widgets.dart';
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

import 'ai_theme.dart';

part 'message_attachments_theme.g.theme.dart';

/// Overrides the theme of a message's photos and files for the widgets below it.
///
/// What it sets is laid over [AITheme.messageAttachmentsTheme].
///
/// A [MessageAttachmentsTheme] below another one replaces it rather than adding to it.
class MessageAttachmentsTheme extends InheritedTheme {
  /// Creates a [MessageAttachmentsTheme].
  const MessageAttachmentsTheme({super.key, required this.data, required super.child});

  /// The message attachments theme for the widgets below.
  final MessageAttachmentsThemeData data;

  /// Returns [AITheme.messageAttachmentsTheme] with the nearest [MessageAttachmentsTheme]'s fields
  /// laid over it.
  static MessageAttachmentsThemeData of(BuildContext context) {
    final local = context.dependOnInheritedWidgetOfExactType<MessageAttachmentsTheme>();
    return AITheme.of(context).messageAttachmentsTheme.merge(local?.data);
  }

  @override
  Widget wrap(BuildContext context, Widget child) =>
      MessageAttachmentsTheme(data: data, child: child);

  @override
  bool updateShouldNotify(MessageAttachmentsTheme oldWidget) => data != oldWidget.data;
}

/// Colors and text styles of the photos and files in a message, set through
/// [AITheme.messageAttachmentsTheme] or a [MessageAttachmentsTheme].
///
/// Every field is optional. One left `null` takes the Stream design token the Agent SDK design
/// uses for it, from the ambient `StreamTheme`.
@themeGen
@immutable
class MessageAttachmentsThemeData with _$MessageAttachmentsThemeData {
  /// Creates a [MessageAttachmentsThemeData].
  const MessageAttachmentsThemeData({
    this.imagePlaceholderColor,
    this.backgroundColor,
    this.borderColor,
    this.iconColor,
    this.nameStyle,
    this.imageCountStyle,
  });

  /// What shows while a photo loads or when it cannot be shown. Defaults to
  /// `backgroundSurfaceSubtle`.
  final Color? imagePlaceholderColor;

  /// Fill of a file's card. Defaults to `backgroundElevation1`.
  final Color? backgroundColor;

  /// Edge of a file's card. Defaults to `borderDefault`.
  final Color? borderColor;

  /// The icon of a file's type. Defaults to `textSecondary`.
  final Color? iconColor;

  /// A file's name. Laid over `captionEmphasis` in `textPrimary`.
  final TextStyle? nameStyle;

  /// The label under a stack of images, such as "4 images", and the color of its icon. Laid over
  /// `metadataEmphasis` in `textSecondary`.
  final TextStyle? imageCountStyle;

  /// Linearly interpolates between two message attachments themes.
  static MessageAttachmentsThemeData? lerp(
    MessageAttachmentsThemeData? a,
    MessageAttachmentsThemeData? b,
    double t,
  ) => _$MessageAttachmentsThemeData.lerp(a, b, t);
}
