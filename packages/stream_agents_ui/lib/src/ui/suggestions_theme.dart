import 'package:flutter/widgets.dart';
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

import 'ai_theme.dart';

part 'suggestions_theme.g.theme.dart';

/// Overrides the [SuggestionsView] theme for the widgets below it.
///
/// What it sets is laid over [AITheme.suggestionsTheme].
///
/// A [SuggestionsTheme] below another one replaces it rather than adding to it. To keep what the
/// outer one set, build `data` from `SuggestionsTheme.of(context).merge(...)`.
class SuggestionsTheme extends InheritedTheme {
  /// Creates a [SuggestionsTheme].
  const SuggestionsTheme({super.key, required this.data, required super.child});

  /// The suggestions theme for the widgets below.
  final SuggestionsThemeData data;

  /// Returns [AITheme.suggestionsTheme] with the nearest [SuggestionsTheme]'s fields laid over it.
  static SuggestionsThemeData of(BuildContext context) {
    final local = context.dependOnInheritedWidgetOfExactType<SuggestionsTheme>();
    return AITheme.of(context).suggestionsTheme.merge(local?.data);
  }

  @override
  Widget wrap(BuildContext context, Widget child) => SuggestionsTheme(data: data, child: child);

  @override
  bool updateShouldNotify(SuggestionsTheme oldWidget) => data != oldWidget.data;
}

/// Colors and text style of [SuggestionsView], set through [AITheme.suggestionsTheme] or a
/// [SuggestionsTheme].
///
/// Every field is optional. One left `null` takes the Stream design token the Agent SDK design
/// uses for it, from the ambient `StreamTheme`.
@themeGen
@immutable
class SuggestionsThemeData with _$SuggestionsThemeData {
  /// Creates a [SuggestionsThemeData].
  const SuggestionsThemeData({this.backgroundColor, this.textStyle});

  /// Fill of a suggestion. Defaults to `backgroundSurface`.
  final Color? backgroundColor;

  /// Text of a suggestion. Laid over `captionDefault` in `textPrimary`.
  final TextStyle? textStyle;

  /// Linearly interpolates between two suggestions themes.
  static SuggestionsThemeData? lerp(SuggestionsThemeData? a, SuggestionsThemeData? b, double t) =>
      _$SuggestionsThemeData.lerp(a, b, t);
}
