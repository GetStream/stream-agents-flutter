// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_element

part of 'a2ui_theme.dart';

// **************************************************************************
// ThemeExtensionsGenerator
// **************************************************************************

mixin _$A2UIThemeData on ThemeExtension<A2UIThemeData> {
  @override
  ThemeExtension<A2UIThemeData> copyWith({
    Color? accent,
    Color? onAccent,
    Color? text,
    Color? secondaryText,
    Color? surface,
    Color? subtleSurface,
    Color? border,
    Color? error,
    Color? warning,
    TextStyle? body,
    TextStyle? caption,
    TextStyle? label,
    List<TextStyle>? headings,
    double? cornerRadius,
    double? buttonCornerRadius,
    double? controlCornerRadius,
  }) {
    final _this = (this as A2UIThemeData);

    return A2UIThemeData(
      accent: accent ?? _this.accent,
      onAccent: onAccent ?? _this.onAccent,
      text: text ?? _this.text,
      secondaryText: secondaryText ?? _this.secondaryText,
      surface: surface ?? _this.surface,
      subtleSurface: subtleSurface ?? _this.subtleSurface,
      border: border ?? _this.border,
      error: error ?? _this.error,
      warning: warning ?? _this.warning,
      body: body ?? _this.body,
      caption: caption ?? _this.caption,
      label: label ?? _this.label,
      headings: headings ?? _this.headings,
      cornerRadius: cornerRadius ?? _this.cornerRadius,
      buttonCornerRadius: buttonCornerRadius ?? _this.buttonCornerRadius,
      controlCornerRadius: controlCornerRadius ?? _this.controlCornerRadius,
    );
  }

  @override
  ThemeExtension<A2UIThemeData> lerp(
    ThemeExtension<A2UIThemeData>? other,
    double t,
  ) {
    if (other is! A2UIThemeData) {
      return this;
    }

    final _this = (this as A2UIThemeData);

    return A2UIThemeData(
      accent: Color.lerp(_this.accent, other.accent, t),
      onAccent: Color.lerp(_this.onAccent, other.onAccent, t),
      text: Color.lerp(_this.text, other.text, t),
      secondaryText: Color.lerp(_this.secondaryText, other.secondaryText, t),
      surface: Color.lerp(_this.surface, other.surface, t),
      subtleSurface: Color.lerp(_this.subtleSurface, other.subtleSurface, t),
      border: Color.lerp(_this.border, other.border, t),
      error: Color.lerp(_this.error, other.error, t),
      warning: Color.lerp(_this.warning, other.warning, t),
      body: TextStyle.lerp(_this.body, other.body, t),
      caption: TextStyle.lerp(_this.caption, other.caption, t),
      label: TextStyle.lerp(_this.label, other.label, t),
      headings: t < 0.5 ? _this.headings : other.headings,
      cornerRadius: lerpDouble$(_this.cornerRadius, other.cornerRadius, t),
      buttonCornerRadius: lerpDouble$(
        _this.buttonCornerRadius,
        other.buttonCornerRadius,
        t,
      ),
      controlCornerRadius: lerpDouble$(
        _this.controlCornerRadius,
        other.controlCornerRadius,
        t,
      ),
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

    final _this = (this as A2UIThemeData);
    final _other = (other as A2UIThemeData);

    return _other.accent == _this.accent &&
        _other.onAccent == _this.onAccent &&
        _other.text == _this.text &&
        _other.secondaryText == _this.secondaryText &&
        _other.surface == _this.surface &&
        _other.subtleSurface == _this.subtleSurface &&
        _other.border == _this.border &&
        _other.error == _this.error &&
        _other.warning == _this.warning &&
        _other.body == _this.body &&
        _other.caption == _this.caption &&
        _other.label == _this.label &&
        _other.headings == _this.headings &&
        _other.cornerRadius == _this.cornerRadius &&
        _other.buttonCornerRadius == _this.buttonCornerRadius &&
        _other.controlCornerRadius == _this.controlCornerRadius;
  }

  @override
  int get hashCode {
    final _this = (this as A2UIThemeData);

    return Object.hash(
      runtimeType,
      _this.accent,
      _this.onAccent,
      _this.text,
      _this.secondaryText,
      _this.surface,
      _this.subtleSurface,
      _this.border,
      _this.error,
      _this.warning,
      _this.body,
      _this.caption,
      _this.label,
      _this.headings,
      _this.cornerRadius,
      _this.buttonCornerRadius,
      _this.controlCornerRadius,
    );
  }
}
