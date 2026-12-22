import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

part 'a2ui_theme.g.theme.dart';

/// Overrides for the look of a reply's A2UI: the colors, fonts and corners its
/// components are drawn with.
///
/// Every field is nullable, and `null` means "use the default", which derives
/// from the app's `StreamTheme` and brightness at build time, so one instance
/// covers light and dark mode. Without any overrides, A2UI looks like the rest
/// of the conversation.
///
/// It is a [ThemeExtension], so an app can set it once for every reply:
///
/// ```dart
/// MaterialApp(
///   theme: ThemeData(
///     extensions: [
///       StreamTheme.light(),
///       const A2UIThemeData(accent: Color(0xFFE65100), cornerRadius: 8),
///     ],
///   ),
/// )
/// ```
///
/// An [A2UITheme] below it, and the renderer's own `theme`, are laid over it.
///
/// Buttons, check boxes, fields, images and sheets are Stream design system
/// components, so they follow this theme's colors, body text and corner radii.
///
/// [copyWith] cannot unset a field: a `null` argument keeps the current value.
@immutable
@ThemeExtensions(buildContextExtension: false)
class A2UIThemeData extends ThemeExtension<A2UIThemeData> with _$A2UIThemeData {
  /// Creates an [A2UIThemeData].
  ///
  /// The [headings], when given, are the styles of headings from level 1
  /// down.
  const A2UIThemeData({
    this.accent,
    this.onAccent,
    this.text,
    this.secondaryText,
    this.surface,
    this.subtleSurface,
    this.border,
    this.error,
    this.warning,
    this.body,
    this.caption,
    this.label,
    this.headings,
    this.cornerRadius,
    this.buttonCornerRadius,
    this.controlCornerRadius,
  });

  /// The color of primary buttons, selected options and the active parts of
  /// controls, such as the selected tab. Defaults to the Stream theme's
  /// `accentPrimary`.
  final Color? accent;

  /// The color of text and icons on [accent], such as a primary button's
  /// title. Defaults to `textOnAccent`.
  final Color? onAccent;

  /// The color of text and icons. Defaults to `textPrimary`.
  final Color? text;

  /// The color of captions, labels and other quieter text. Defaults to
  /// `textSecondary`.
  final Color? secondaryText;

  /// The background of cards. Defaults to `backgroundSurfaceCard`.
  final Color? surface;

  /// The background of buttons, fields and options, and of images while they
  /// load. Defaults to `backgroundSurface`.
  final Color? subtleSurface;

  /// The color of dividers and outlines. Defaults to `borderDefault`.
  final Color? border;

  /// The color of a field's errors. Defaults to `accentError`.
  final Color? error;

  /// The color of a field's warnings. Defaults to `accentWarning`.
  final Color? warning;

  /// The style of text. Defaults to `bodyDefault`, drawn in [text].
  final TextStyle? body;

  /// The style of A2UI's captions, such as text in the `caption` variant, and
  /// of a field's messages. Defaults to `metadataDefault`, drawn in
  /// [secondaryText].
  final TextStyle? caption;

  /// The style of labels, such as tab titles and a field's label. Defaults to
  /// `captionDefault`.
  final TextStyle? label;

  /// The styles of headings in text, from level 1 down. Defaults to six
  /// levels: `headingLg` at the Stream theme's largest text size, then
  /// `headingLg`, `headingMd`, `headingSm`, `headingSm` again and `headingXs`.
  ///
  /// A level deeper than it has uses the last one, and an empty list is the
  /// default.
  final List<TextStyle>? headings;

  /// The corner radius of cards, and of the top of sheets. Defaults to the
  /// Stream theme's `xl` radius for cards, and leaves sheets as the app's
  /// sheet theme draws them.
  final double? cornerRadius;

  /// The corner radius of buttons. Defaults to the Stream theme's `max`
  /// radius, which fully rounds them; unset, buttons are drawn as the app's
  /// button theme draws them.
  final double? buttonCornerRadius;

  /// The corner radius of fields, images and players. Defaults to the Stream
  /// theme's `xl` radius for images and players, and leaves fields as the
  /// app's text input theme draws them.
  final double? controlCornerRadius;

  // Written by hand: `@ThemeExtensions` generates no `merge`.

  /// Returns this theme with [other]'s set fields layered on top. Like every
  /// other field, a set text style replaces this one's rather than merging
  /// into it.
  A2UIThemeData merge(A2UIThemeData? other) {
    if (other == null || identical(this, other)) return this;
    return copyWith(
          accent: other.accent,
          onAccent: other.onAccent,
          text: other.text,
          secondaryText: other.secondaryText,
          surface: other.surface,
          subtleSurface: other.subtleSurface,
          border: other.border,
          error: other.error,
          warning: other.warning,
          body: other.body,
          caption: other.caption,
          label: other.label,
          headings: other.headings,
          cornerRadius: other.cornerRadius,
          buttonCornerRadius: other.buttonCornerRadius,
          controlCornerRadius: other.controlCornerRadius,
        )
        as A2UIThemeData;
  }

  // `lerp`, `==` and `hashCode` are written by hand: the generated `lerp`
  // blends a field one side leaves null through transparent, and the
  // generated `==` compares headings by identity.
  @override
  A2UIThemeData lerp(ThemeExtension<A2UIThemeData>? other, double t) {
    if (other is! A2UIThemeData || identical(this, other)) return this;
    return A2UIThemeData(
      accent: _lerpColor(accent, other.accent, t),
      onAccent: _lerpColor(onAccent, other.onAccent, t),
      text: _lerpColor(text, other.text, t),
      secondaryText: _lerpColor(secondaryText, other.secondaryText, t),
      surface: _lerpColor(surface, other.surface, t),
      subtleSurface: _lerpColor(subtleSurface, other.subtleSurface, t),
      border: _lerpColor(border, other.border, t),
      error: _lerpColor(error, other.error, t),
      warning: _lerpColor(warning, other.warning, t),
      body: _lerpStyle(body, other.body, t),
      caption: _lerpStyle(caption, other.caption, t),
      label: _lerpStyle(label, other.label, t),
      headings: _lerpHeadings(headings, other.headings, t),
      cornerRadius: _lerpDouble(cornerRadius, other.cornerRadius, t),
      buttonCornerRadius: _lerpDouble(buttonCornerRadius, other.buttonCornerRadius, t),
      controlCornerRadius: _lerpDouble(controlCornerRadius, other.controlCornerRadius, t),
    );
  }

  // A null field means "use the default", which a blend can't reach, so a
  // field only one side sets switches at the midpoint.
  static T? _swap<T>(T? a, T? b, double t) => t < 0.5 ? a : b;

  static Color? _lerpColor(Color? a, Color? b, double t) =>
      a != null && b != null ? Color.lerp(a, b, t) : _swap(a, b, t);

  static TextStyle? _lerpStyle(TextStyle? a, TextStyle? b, double t) =>
      a != null && b != null ? TextStyle.lerp(a, b, t) : _swap(a, b, t);

  static double? _lerpDouble(double? a, double? b, double t) =>
      a != null && b != null ? lerpDouble(a, b, t) : _swap(a, b, t);

  static List<TextStyle>? _lerpHeadings(List<TextStyle>? a, List<TextStyle>? b, double t) {
    if (a == null || b == null || a.length != b.length) return _swap(a, b, t);
    return [for (var i = 0; i < a.length; i++) TextStyle.lerp(a[i], b[i], t)!];
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is A2UIThemeData &&
        other.accent == accent &&
        other.onAccent == onAccent &&
        other.text == text &&
        other.secondaryText == secondaryText &&
        other.surface == surface &&
        other.subtleSurface == subtleSurface &&
        other.border == border &&
        other.error == error &&
        other.warning == warning &&
        other.body == body &&
        other.caption == caption &&
        other.label == label &&
        listEquals(other.headings, headings) &&
        other.cornerRadius == cornerRadius &&
        other.buttonCornerRadius == buttonCornerRadius &&
        other.controlCornerRadius == controlCornerRadius;
  }

  @override
  int get hashCode => Object.hash(
    accent,
    onAccent,
    text,
    secondaryText,
    surface,
    subtleSurface,
    border,
    error,
    warning,
    body,
    caption,
    label,
    headings == null ? null : Object.hashAll(headings!),
    cornerRadius,
    buttonCornerRadius,
    controlCornerRadius,
  );
}

/// Overrides the A2UI theme for the widgets below it.
///
/// A reply's A2UI reads its look from the nearest [A2UITheme], and takes each
/// value it doesn't set from the app's `StreamTheme`:
///
/// ```dart
/// A2UITheme(
///   data: A2UIThemeData(cornerRadius: 8),
///   child: child,
/// )
/// ```
///
/// Nesting one inside another replaces rather than layers, the way [IconTheme]
/// does; use [A2UITheme.merge] to add to an enclosing scope instead.
class A2UITheme extends InheritedTheme {
  /// Creates an [A2UITheme].
  const A2UITheme({super.key, required this.data, required super.child});

  /// A scope layering [data] over the enclosing [A2UITheme] rather than
  /// replacing it.
  static Widget merge({Key? key, required A2UIThemeData data, required Widget child}) => Builder(
    builder: (context) {
      final outer = context.dependOnInheritedWidgetOfExactType<A2UITheme>()?.data;
      return A2UITheme(key: key, data: outer?.merge(data) ?? data, child: child);
    },
  );

  /// The overrides applied to the subtree.
  final A2UIThemeData data;

  /// The A2UI theme at [context]: the nearest [A2UITheme]'s overrides laid
  /// over the [A2UIThemeData] registered on the nearest [Theme].
  ///
  /// Never `null`; with neither, every field is `null` and takes its
  /// default. A builder of a surface's catalog reads the theme the surface
  /// is drawn with, and resolves the fields it leaves unset from the Stream
  /// theme, as the basic components do:
  ///
  /// ```dart
  /// final border = A2UITheme.of(context).border ?? context.streamColorScheme.borderDefault;
  /// ```
  static A2UIThemeData of(BuildContext context) {
    final registered = Theme.of(context).extension<A2UIThemeData>() ?? const A2UIThemeData();
    return registered.merge(context.dependOnInheritedWidgetOfExactType<A2UITheme>()?.data);
  }

  @override
  Widget wrap(BuildContext context, Widget child) => A2UITheme(data: data, child: child);

  @override
  bool updateShouldNotify(A2UITheme oldWidget) => oldWidget.data != data;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<A2UIThemeData>('data', data));
  }
}
