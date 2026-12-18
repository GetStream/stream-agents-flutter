import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart';
import 'package:stream_core_flutter/core.dart' show StreamTheme;
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

part 'openui_theme.g.theme.dart';

/// Gives the OpenUI components below [child] the look in [data]: their
/// colors, spacing, corner radii and text styles.
///
/// A value [data] leaves `null` takes its default, read from the app's
/// `StreamTheme` and brightness, so OpenUI looks like the rest of the conversation
/// unless an app changes it:
///
/// ```dart
/// OpenUITheme(
///   data: const OpenUIThemeData(accent: Color(0xFFE65100)),
///   child: conversation,
/// )
/// ```
///
/// It is laid over the [OpenUIThemeData] registered on the app's [Theme], and
/// the renderer's own `theme` is laid over it.
///
/// The components of Stream's design system that OpenUI components are drawn
/// with, which the package uses internally, take the theme's colors, spacing,
/// corner radii and text styles too.
///
/// Nesting one inside another replaces rather than layers, the way [IconTheme]
/// does; use [OpenUITheme.merge] to add to an enclosing scope instead.
class OpenUITheme extends InheritedTheme {
  /// Creates an [OpenUITheme].
  const OpenUITheme({super.key, required this.data, required super.child});

  /// A scope layering [data] over the enclosing [OpenUITheme] rather than
  /// replacing it.
  static Widget merge({Key? key, required OpenUIThemeData data, required Widget child}) => Builder(
    builder: (context) {
      final outer = context.dependOnInheritedWidgetOfExactType<OpenUITheme>()?.data;
      return OpenUITheme(key: key, data: outer?.merge(data) ?? data, child: child);
    },
  );

  /// The look of the OpenUI components below; `null` values take their
  /// defaults.
  final OpenUIThemeData data;

  /// The OpenUI theme at [context]: the nearest [OpenUITheme]'s data laid
  /// over the [OpenUIThemeData] registered on the nearest [Theme].
  ///
  /// Never `null`; with neither, every value is `null` and takes its default
  /// from the app's `StreamTheme` and brightness. Builders of the components
  /// draw with the theme the view resolves from it, and an app that reads a
  /// value resolves it the same way:
  ///
  /// ```dart
  /// final accent = OpenUITheme.of(context).accent ?? context.streamColorScheme.accentPrimary;
  /// ```
  static OpenUIThemeData of(BuildContext context) {
    final registered = Theme.of(context).extension<OpenUIThemeData>() ?? const OpenUIThemeData();
    return registered.merge(context.dependOnInheritedWidgetOfExactType<OpenUITheme>()?.data);
  }

  @override
  Widget wrap(BuildContext context, Widget child) => OpenUITheme(data: data, child: child);

  @override
  bool updateShouldNotify(OpenUITheme oldWidget) => oldWidget.data != data;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<OpenUIThemeData>('data', data));
  }
}

/// The look of OpenUI components, given to an [OpenUITheme]: the colors, the
/// spacing, the corner radii and the text styles they are drawn with.
///
/// Every field is nullable, and `null` means "use the default", which derives
/// from the app's `StreamTheme` and brightness at build time, so one instance
/// covers light and dark mode.
///
/// It is a [ThemeExtension], so an app can set it once for every reply:
///
/// ```dart
/// MaterialApp(
///   theme: ThemeData(
///     extensions: [
///       StreamTheme.light(),
///       const OpenUIThemeData(accent: Color(0xFFE65100), cornerRadius: 8),
///     ],
///   ),
/// )
/// ```
///
/// An [OpenUITheme] below it, and the renderer's own `theme`, are laid over it.
///
/// [copyWith] cannot unset a field: a `null` argument keeps the current value.
@immutable
@ThemeExtensions(buildContextExtension: false)
class OpenUIThemeData extends ThemeExtension<OpenUIThemeData> with _$OpenUIThemeData, Diagnosticable {
  /// Creates an [OpenUIThemeData].
  ///
  /// The [chartPalette], when given, is the colors of a chart's series.
  const OpenUIThemeData({
    this.accent,
    this.onAccent,
    this.text,
    this.secondaryText,
    this.tertiaryText,
    this.surface,
    this.sunkenSurface,
    this.subtleFill,
    this.border,
    this.success,
    this.warning,
    this.error,
    this.info,
    this.neutral,
    this.chartPalette,
    this.xsSpacing,
    this.sSpacing,
    this.mSpacing,
    this.lSpacing,
    this.xlSpacing,
    this.xxlSpacing,
    this.smallCornerRadius,
    this.mediumCornerRadius,
    this.cornerRadius,
    this.pillCornerRadius,
    this.title,
    this.heading,
    this.body,
    this.bodyLarge,
    this.bodySmall,
    this.caption,
    this.code,
    this.metric,
  });

  /// The color of links, selected controls and primary buttons.
  ///
  /// Defaults to the Stream theme's `accentPrimary`.
  final Color? accent;

  /// The color of text and icons drawn on [accent].
  ///
  /// Defaults to the Stream theme's `textOnAccent`.
  final Color? onAccent;

  /// The color of most text, such as titles and body text.
  ///
  /// Defaults to the Stream theme's `textPrimary`.
  final Color? text;

  /// The color of less prominent text, such as subtitles.
  ///
  /// Defaults to the Stream theme's `textSecondary`.
  final Color? secondaryText;

  /// The color of the least prominent text, such as placeholders.
  ///
  /// Defaults to the Stream theme's `textTertiary`.
  final Color? tertiaryText;

  /// The background of cards.
  ///
  /// Defaults to the Stream theme's `backgroundSurfaceCard`.
  final Color? surface;

  /// The background of parts set into a card, such as a sunken card.
  ///
  /// Defaults to the Stream theme's `backgroundSurface`.
  final Color? sunkenSurface;

  /// A light fill, such as the background of inline code.
  ///
  /// Defaults to the Stream theme's `backgroundSurfaceSubtle`.
  final Color? subtleFill;

  /// The color of borders and dividers.
  ///
  /// Defaults to the Stream theme's `borderDefault`.
  final Color? border;

  /// The color of success, such as a positive change.
  ///
  /// Defaults to the Stream theme's `accentSuccess`.
  final Color? success;

  /// The color of warnings.
  ///
  /// Defaults to the Stream theme's `accentWarning`.
  final Color? warning;

  /// The color of errors and of negative changes.
  ///
  /// Defaults to the Stream theme's `accentError`.
  final Color? error;

  /// The color of information.
  ///
  /// Defaults to the Stream theme's `accentPrimary`.
  final Color? info;

  /// The color of what has no other status color.
  ///
  /// Defaults to the Stream theme's `accentNeutral`.
  final Color? neutral;

  /// The colors of a chart's series, in order.
  ///
  /// Defaults to eight fixed colors that a brand does not change, the same in every Stream Agents SDK: `0xFF4078F5`,
  /// `0xFF1CB59E`, `0xFFFA9E29`, `0xFFE04A75`, `0xFF8C61ED`, `0xFF29ADE0`, `0xFF9EB833` and `0xFFED6945`. A chart with
  /// more series than colors cycles through them, and an empty list is the default.
  final List<Color>? chartPalette;

  /// The extra small space, in logical pixels.
  ///
  /// Defaults to the Stream theme's `spacing.xxs`.
  final double? xsSpacing;

  /// The small space.
  ///
  /// Defaults to the Stream theme's `spacing.xs`.
  final double? sSpacing;

  /// The medium space, such as between a card's children.
  ///
  /// Defaults to the Stream theme's `spacing.sm`.
  final double? mSpacing;

  /// The large space, such as inside a card.
  ///
  /// Defaults to the Stream theme's `spacing.md`.
  final double? lSpacing;

  /// The extra large space.
  ///
  /// Defaults to the Stream theme's `spacing.xl`.
  final double? xlSpacing;

  /// The largest space.
  ///
  /// Defaults to the Stream theme's `spacing.xxl`.
  final double? xxlSpacing;

  /// The small corner radius, such as of a chip.
  ///
  /// Defaults to the Stream theme's `radius.md`.
  final double? smallCornerRadius;

  /// The medium corner radius, such as of a sunken card.
  ///
  /// Defaults to the Stream theme's `radius.lg`.
  final double? mediumCornerRadius;

  /// The corner radius of cards.
  ///
  /// Defaults to the Stream theme's `radius.xl`.
  final double? cornerRadius;

  /// The corner radius that rounds the ends of a control fully, such as of a tag.
  ///
  /// Defaults to the Stream theme's `radius.max`.
  final double? pillCornerRadius;

  /// The style of titles, such as a card header's title. It sets no color:
  /// components color their text with [text] and the other colors.
  ///
  /// Defaults to the Stream theme's `headingMd`.
  final TextStyle? title;

  /// The style of headings, such as a section's.
  ///
  /// Defaults to the Stream theme's `headingSm`.
  final TextStyle? heading;

  /// The style of body text.
  ///
  /// Defaults to the Stream theme's `bodyDefault`.
  final TextStyle? body;

  /// The style of large body text.
  ///
  /// Defaults to the size of the Stream theme's `headingMd` at the weight of its `bodyDefault`.
  final TextStyle? bodyLarge;

  /// The style of small body text, such as a card header's subtitle.
  ///
  /// Defaults to the Stream theme's `captionDefault`.
  final TextStyle? bodySmall;

  /// The style of captions, the smallest text.
  ///
  /// Defaults to the Stream theme's `metadataDefault`.
  final TextStyle? caption;

  /// The style of code, such as of a code block.
  ///
  /// It doesn't style inline code in Markdown text yet.
  ///
  /// Defaults to a 13-point monospace font.
  // TODO(FLU-1238): pass it to `AIMarkdownBody` once that has a hook for it.
  final TextStyle? code;

  /// The style of metrics, the large numbers of a data card.
  ///
  /// Defaults to 22 points at weight 600.
  final TextStyle? metric;

  static const _defaultCode = TextStyle(
    fontFamily: 'monospace',
    // `monospace` is a font only on some platforms; elsewhere the first of these
    // that is installed is used.
    fontFamilyFallback: ['Menlo', 'Consolas', 'Roboto Mono', 'DejaVu Sans Mono', 'Courier New'],
    fontSize: 13,
  );

  static const _defaultMetric = TextStyle(fontSize: 22, fontWeight: FontWeight.w600);

  // [style] without its colors.
  static TextStyle _colorless(TextStyle style) {
    return TextStyle(
      inherit: style.inherit,
      fontSize: style.fontSize,
      fontWeight: style.fontWeight,
      fontStyle: style.fontStyle,
      letterSpacing: style.letterSpacing,
      wordSpacing: style.wordSpacing,
      textBaseline: style.textBaseline,
      height: style.height,
      leadingDistribution: style.leadingDistribution,
      locale: style.locale,
      fontFamily: style.fontFamily,
      fontFamilyFallback: style.fontFamilyFallback,
      fontFeatures: style.fontFeatures,
      fontVariations: style.fontVariations,
      decoration: style.decoration,
      decorationStyle: style.decorationStyle,
      decorationThickness: style.decorationThickness,
      overflow: style.overflow,
    );
  }

  /// Returns this theme with [other]'s set fields layered on top. Like every
  /// other field, a set text style replaces this one's rather than merging
  /// into it.
  OpenUIThemeData merge(OpenUIThemeData? other) {
    if (other == null || identical(this, other)) return this;
    return copyWith(
          accent: other.accent,
          onAccent: other.onAccent,
          text: other.text,
          secondaryText: other.secondaryText,
          tertiaryText: other.tertiaryText,
          surface: other.surface,
          sunkenSurface: other.sunkenSurface,
          subtleFill: other.subtleFill,
          border: other.border,
          success: other.success,
          warning: other.warning,
          error: other.error,
          info: other.info,
          neutral: other.neutral,
          chartPalette: other.chartPalette,
          xsSpacing: other.xsSpacing,
          sSpacing: other.sSpacing,
          mSpacing: other.mSpacing,
          lSpacing: other.lSpacing,
          xlSpacing: other.xlSpacing,
          xxlSpacing: other.xxlSpacing,
          smallCornerRadius: other.smallCornerRadius,
          mediumCornerRadius: other.mediumCornerRadius,
          cornerRadius: other.cornerRadius,
          pillCornerRadius: other.pillCornerRadius,
          title: other.title,
          heading: other.heading,
          body: other.body,
          bodyLarge: other.bodyLarge,
          bodySmall: other.bodySmall,
          caption: other.caption,
          code: other.code,
          metric: other.metric,
        )
        as OpenUIThemeData;
  }

  // Written by hand, since the generated one blends a field one side leaves
  // null through transparent, and switches palettes whole.

  /// Linearly interpolates between this theme and [other].
  ///
  /// A field only one side sets switches at the midpoint, since `null` means
  /// "use the default" rather than zero or transparent. Chart palettes of the
  /// same length are interpolated color by color; others switch too.
  @override
  OpenUIThemeData lerp(ThemeExtension<OpenUIThemeData>? other, double t) {
    if (other is! OpenUIThemeData || identical(this, other)) return this;
    return OpenUIThemeData(
      accent: _lerpColor(accent, other.accent, t),
      onAccent: _lerpColor(onAccent, other.onAccent, t),
      text: _lerpColor(text, other.text, t),
      secondaryText: _lerpColor(secondaryText, other.secondaryText, t),
      tertiaryText: _lerpColor(tertiaryText, other.tertiaryText, t),
      surface: _lerpColor(surface, other.surface, t),
      sunkenSurface: _lerpColor(sunkenSurface, other.sunkenSurface, t),
      subtleFill: _lerpColor(subtleFill, other.subtleFill, t),
      border: _lerpColor(border, other.border, t),
      success: _lerpColor(success, other.success, t),
      warning: _lerpColor(warning, other.warning, t),
      error: _lerpColor(error, other.error, t),
      info: _lerpColor(info, other.info, t),
      neutral: _lerpColor(neutral, other.neutral, t),
      chartPalette: _lerpPalette(chartPalette, other.chartPalette, t),
      xsSpacing: _lerpDouble(xsSpacing, other.xsSpacing, t),
      sSpacing: _lerpDouble(sSpacing, other.sSpacing, t),
      mSpacing: _lerpDouble(mSpacing, other.mSpacing, t),
      lSpacing: _lerpDouble(lSpacing, other.lSpacing, t),
      xlSpacing: _lerpDouble(xlSpacing, other.xlSpacing, t),
      xxlSpacing: _lerpDouble(xxlSpacing, other.xxlSpacing, t),
      smallCornerRadius: _lerpDouble(smallCornerRadius, other.smallCornerRadius, t),
      mediumCornerRadius: _lerpDouble(mediumCornerRadius, other.mediumCornerRadius, t),
      cornerRadius: _lerpDouble(cornerRadius, other.cornerRadius, t),
      pillCornerRadius: _lerpDouble(pillCornerRadius, other.pillCornerRadius, t),
      title: _lerpStyle(title, other.title, t),
      heading: _lerpStyle(heading, other.heading, t),
      body: _lerpStyle(body, other.body, t),
      bodyLarge: _lerpStyle(bodyLarge, other.bodyLarge, t),
      bodySmall: _lerpStyle(bodySmall, other.bodySmall, t),
      caption: _lerpStyle(caption, other.caption, t),
      code: _lerpStyle(code, other.code, t),
      metric: _lerpStyle(metric, other.metric, t),
    );
  }

  static T? _swap<T>(T? a, T? b, double t) => t < 0.5 ? a : b;

  static Color? _lerpColor(Color? a, Color? b, double t) =>
      a != null && b != null ? Color.lerp(a, b, t) : _swap(a, b, t);

  static TextStyle? _lerpStyle(TextStyle? a, TextStyle? b, double t) =>
      a != null && b != null ? TextStyle.lerp(a, b, t) : _swap(a, b, t);

  static double? _lerpDouble(double? a, double? b, double t) =>
      a != null && b != null ? lerpDouble(a, b, t) : _swap(a, b, t);

  static List<Color>? _lerpPalette(List<Color>? a, List<Color>? b, double t) {
    if (a == null || b == null || a.length != b.length) return _swap(a, b, t);
    return [for (var i = 0; i < a.length; i++) Color.lerp(a[i], b[i], t)!];
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ColorProperty('accent', accent, defaultValue: null))
      ..add(ColorProperty('onAccent', onAccent, defaultValue: null))
      ..add(ColorProperty('text', text, defaultValue: null))
      ..add(ColorProperty('secondaryText', secondaryText, defaultValue: null))
      ..add(ColorProperty('tertiaryText', tertiaryText, defaultValue: null))
      ..add(ColorProperty('surface', surface, defaultValue: null))
      ..add(ColorProperty('sunkenSurface', sunkenSurface, defaultValue: null))
      ..add(ColorProperty('subtleFill', subtleFill, defaultValue: null))
      ..add(ColorProperty('border', border, defaultValue: null))
      ..add(ColorProperty('success', success, defaultValue: null))
      ..add(ColorProperty('warning', warning, defaultValue: null))
      ..add(ColorProperty('error', error, defaultValue: null))
      ..add(ColorProperty('info', info, defaultValue: null))
      ..add(ColorProperty('neutral', neutral, defaultValue: null))
      ..add(IterableProperty<Color>('chartPalette', chartPalette, defaultValue: null))
      ..add(DoubleProperty('xsSpacing', xsSpacing, defaultValue: null))
      ..add(DoubleProperty('sSpacing', sSpacing, defaultValue: null))
      ..add(DoubleProperty('mSpacing', mSpacing, defaultValue: null))
      ..add(DoubleProperty('lSpacing', lSpacing, defaultValue: null))
      ..add(DoubleProperty('xlSpacing', xlSpacing, defaultValue: null))
      ..add(DoubleProperty('xxlSpacing', xxlSpacing, defaultValue: null))
      ..add(DoubleProperty('smallCornerRadius', smallCornerRadius, defaultValue: null))
      ..add(DoubleProperty('mediumCornerRadius', mediumCornerRadius, defaultValue: null))
      ..add(DoubleProperty('cornerRadius', cornerRadius, defaultValue: null))
      ..add(DoubleProperty('pillCornerRadius', pillCornerRadius, defaultValue: null))
      ..add(DiagnosticsProperty<TextStyle>('title', title, defaultValue: null))
      ..add(DiagnosticsProperty<TextStyle>('heading', heading, defaultValue: null))
      ..add(DiagnosticsProperty<TextStyle>('body', body, defaultValue: null))
      ..add(DiagnosticsProperty<TextStyle>('bodyLarge', bodyLarge, defaultValue: null))
      ..add(DiagnosticsProperty<TextStyle>('bodySmall', bodySmall, defaultValue: null))
      ..add(DiagnosticsProperty<TextStyle>('caption', caption, defaultValue: null))
      ..add(DiagnosticsProperty<TextStyle>('code', code, defaultValue: null))
      ..add(DiagnosticsProperty<TextStyle>('metric', metric, defaultValue: null));
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is OpenUIThemeData &&
        other.accent == accent &&
        other.onAccent == onAccent &&
        other.text == text &&
        other.secondaryText == secondaryText &&
        other.tertiaryText == tertiaryText &&
        other.surface == surface &&
        other.sunkenSurface == sunkenSurface &&
        other.subtleFill == subtleFill &&
        other.border == border &&
        other.success == success &&
        other.warning == warning &&
        other.error == error &&
        other.info == info &&
        other.neutral == neutral &&
        listEquals(other.chartPalette, chartPalette) &&
        other.xsSpacing == xsSpacing &&
        other.sSpacing == sSpacing &&
        other.mSpacing == mSpacing &&
        other.lSpacing == lSpacing &&
        other.xlSpacing == xlSpacing &&
        other.xxlSpacing == xxlSpacing &&
        other.smallCornerRadius == smallCornerRadius &&
        other.mediumCornerRadius == mediumCornerRadius &&
        other.cornerRadius == cornerRadius &&
        other.pillCornerRadius == pillCornerRadius &&
        other.title == title &&
        other.heading == heading &&
        other.body == body &&
        other.bodyLarge == bodyLarge &&
        other.bodySmall == bodySmall &&
        other.caption == caption &&
        other.code == code &&
        other.metric == metric;
  }

  @override
  int get hashCode => Object.hashAll([
    accent,
    onAccent,
    text,
    secondaryText,
    tertiaryText,
    surface,
    sunkenSurface,
    subtleFill,
    border,
    success,
    warning,
    error,
    info,
    neutral,
    Object.hashAll(chartPalette ?? const <Color>[]),
    xsSpacing,
    sSpacing,
    mSpacing,
    lSpacing,
    xlSpacing,
    xxlSpacing,
    smallCornerRadius,
    mediumCornerRadius,
    cornerRadius,
    pillCornerRadius,
    title,
    heading,
    body,
    bodyLarge,
    bodySmall,
    caption,
    code,
    metric,
  ]);
}

/// The look the [stream] theme gives: every value set from its tokens, but
/// [OpenUIThemeData.chartPalette], which a chart then takes from its own theme.
///
/// Internal to the package.
@internal
OpenUIThemeData openUIStreamDefaults(StreamTheme stream) {
  final colors = stream.colorScheme;
  final text = stream.textTheme;
  final spacing = stream.spacing;
  final radius = stream.radius;
  return OpenUIThemeData(
    accent: colors.accentPrimary,
    onAccent: colors.textOnAccent,
    text: colors.textPrimary,
    secondaryText: colors.textSecondary,
    tertiaryText: colors.textTertiary,
    surface: colors.backgroundSurfaceCard,
    sunkenSurface: colors.backgroundSurface,
    subtleFill: colors.backgroundSurfaceSubtle,
    border: colors.borderDefault,
    success: colors.accentSuccess,
    warning: colors.accentWarning,
    error: colors.accentError,
    info: colors.accentPrimary,
    neutral: colors.accentNeutral,
    xsSpacing: spacing.xxs,
    sSpacing: spacing.xs,
    mSpacing: spacing.sm,
    lSpacing: spacing.md,
    xlSpacing: spacing.xl,
    xxlSpacing: spacing.xxl,
    smallCornerRadius: radius.md.x,
    mediumCornerRadius: radius.lg.x,
    cornerRadius: radius.xl.x,
    pillCornerRadius: radius.max.x,
    title: OpenUIThemeData._colorless(text.headingMd),
    heading: OpenUIThemeData._colorless(text.headingSm),
    body: OpenUIThemeData._colorless(text.bodyDefault),
    bodyLarge: OpenUIThemeData._colorless(text.headingMd.copyWith(fontWeight: text.bodyDefault.fontWeight)),
    bodySmall: OpenUIThemeData._colorless(text.captionDefault),
    caption: OpenUIThemeData._colorless(text.metadataDefault),
    code: OpenUIThemeData._defaultCode,
    metric: OpenUIThemeData._defaultMetric,
  );
}
