import 'package:flutter/widgets.dart';
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

import 'ai_theme.dart';

part 'code_block_theme.g.theme.dart';

/// Overrides the [CodeBlockView] theme for the widgets below it.
///
/// What it sets is laid over [AITheme.codeBlockTheme].
///
/// A [CodeBlockTheme] below another one replaces it rather than adding to it. To keep what the
/// outer one set, build `data` from `CodeBlockTheme.of(context).merge(...)`.
class CodeBlockTheme extends InheritedTheme {
  /// Creates a [CodeBlockTheme].
  const CodeBlockTheme({super.key, required this.data, required super.child});

  /// The code block theme for the widgets below.
  final CodeBlockThemeData data;

  /// Returns [AITheme.codeBlockTheme] with the nearest [CodeBlockTheme]'s fields laid over it.
  static CodeBlockThemeData of(BuildContext context) {
    final local = context.dependOnInheritedWidgetOfExactType<CodeBlockTheme>();
    return AITheme.of(context).codeBlockTheme.merge(local?.data);
  }

  @override
  Widget wrap(BuildContext context, Widget child) => CodeBlockTheme(data: data, child: child);

  @override
  bool updateShouldNotify(CodeBlockTheme oldWidget) => data != oldWidget.data;
}

/// Colors and text styles of [CodeBlockView], set through [AITheme.codeBlockTheme] or a
/// [CodeBlockTheme].
///
/// Every field is optional. One left `null` takes the Stream design token the Agent SDK design
/// uses for it, from the ambient `StreamTheme`, so code blocks follow light and dark like the
/// rest of the conversation. Syntax colors come from the app's `CodeHighlighter`.
@themeGen
@immutable
class CodeBlockThemeData with _$CodeBlockThemeData {
  /// Creates a [CodeBlockThemeData].
  const CodeBlockThemeData({
    this.backgroundColor,
    this.headerBackgroundColor,
    this.headerTextStyle,
    this.textStyle,
  });

  /// Fill behind the code. Defaults to `backgroundSurfaceSubtle`.
  final Color? backgroundColor;

  /// Fill of the bar above the code, with its language and the copy button. Defaults to
  /// `backgroundSurface`.
  final Color? headerBackgroundColor;

  /// The language in the bar above the code, whose color the copy button takes too. Laid over a
  /// monospace `metadataDefault` in `textPrimary`.
  final TextStyle? headerTextStyle;

  /// Code that isn't highlighted. Laid over a monospace `metadataDefault` in `textPrimary`.
  final TextStyle? textStyle;

  /// Linearly interpolates between two code block themes.
  static CodeBlockThemeData? lerp(CodeBlockThemeData? a, CodeBlockThemeData? b, double t) =>
      _$CodeBlockThemeData.lerp(a, b, t);
}
