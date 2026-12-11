import 'package:flutter/widgets.dart';
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

import 'ai_theme.dart';

part 'composer_theme.g.theme.dart';

/// Overrides the [MessageComposer] theme for the widgets below it.
///
/// What it sets is laid over [AITheme.composerTheme], so a subtree can change one color and keep
/// the app's others.
///
/// A [ComposerTheme] below another one replaces it rather than adding to it. To keep what the outer
/// one set, build `data` from `ComposerTheme.of(context).merge(...)`.
///
/// ```dart
/// ComposerTheme(
///   data: const ComposerThemeData(sendButtonBackgroundColor: Colors.teal),
///   child: MessageComposer(session: session),
/// )
/// ```
class ComposerTheme extends InheritedTheme {
  /// Creates a [ComposerTheme].
  const ComposerTheme({super.key, required this.data, required super.child});

  /// The composer theme for the widgets below.
  final ComposerThemeData data;

  /// Returns [AITheme.composerTheme] with the nearest [ComposerTheme]'s fields laid over it.
  static ComposerThemeData of(BuildContext context) {
    final local = context.dependOnInheritedWidgetOfExactType<ComposerTheme>();
    return AITheme.of(context).composerTheme.merge(local?.data);
  }

  @override
  Widget wrap(BuildContext context, Widget child) => ComposerTheme(data: data, child: child);

  @override
  bool updateShouldNotify(ComposerTheme oldWidget) => data != oldWidget.data;
}

/// Colors and text styles of [MessageComposer], set through [AITheme.composerTheme] or a
/// [ComposerTheme].
///
/// Every field is optional. One left `null` takes the Stream design token the Agent SDK design
/// uses for it, from the ambient `StreamTheme`, so it follows the app's brightness and brand. The
/// dictation icon while listening always takes `accentError`.
///
/// [MessageComposer.fillColor] and [MessageComposer.borderColor] win over [backgroundColor] and
/// [borderColor].
@themeGen
@immutable
class ComposerThemeData with _$ComposerThemeData {
  /// Creates a [ComposerThemeData].
  const ComposerThemeData({
    this.backgroundColor,
    this.borderColor,
    this.textStyle,
    this.placeholderStyle,
    this.iconColor,
    this.attachmentButtonBackgroundColor,
    this.sendButtonBackgroundColor,
    this.sendButtonIconColor,
    this.chatOptionBackgroundColor,
    this.chatOptionTextStyle,
  });

  /// Fill of the text field. Defaults to `backgroundElevation1`.
  final Color? backgroundColor;

  /// Edge of the text field and of the `+` button. Defaults to `borderDefault`.
  final Color? borderColor;

  /// What is typed in the text field. Laid over `bodyDefault` in `textPrimary`.
  final TextStyle? textStyle;

  /// The hint in the empty text field. Laid over `bodyDefault` in `textTertiary`.
  final TextStyle? placeholderStyle;

  /// The `+` and dictation buttons. Defaults to `textPrimary`.
  final Color? iconColor;

  /// Fill of the `+` button. Defaults to `backgroundElevation1`.
  final Color? attachmentButtonBackgroundColor;

  /// Fill of the send button, and of the stop button it turns into while the agent replies.
  /// Defaults to `accentPrimary`.
  final Color? sendButtonBackgroundColor;

  /// Icon of the send and stop buttons. Defaults to `textOnAccent`, or to black or white,
  /// whichever reads on [sendButtonBackgroundColor] when that is set.
  final Color? sendButtonIconColor;

  /// Fill of the chip of the selected chat option. Defaults to `backgroundInverse`.
  final Color? chatOptionBackgroundColor;

  /// Label of the chip of the selected chat option. Laid over `metadataEmphasis` in
  /// `textOnInverse`.
  final TextStyle? chatOptionTextStyle;

  /// Linearly interpolates between two composer themes.
  static ComposerThemeData? lerp(ComposerThemeData? a, ComposerThemeData? b, double t) =>
      _$ComposerThemeData.lerp(a, b, t);
}
