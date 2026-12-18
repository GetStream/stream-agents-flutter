// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_element

part of 'openui_theme.dart';

// **************************************************************************
// ThemeExtensionsGenerator
// **************************************************************************

mixin _$OpenUIThemeData on ThemeExtension<OpenUIThemeData> {
  @override
  ThemeExtension<OpenUIThemeData> copyWith({
    Color? accent,
    Color? onAccent,
    Color? text,
    Color? secondaryText,
    Color? tertiaryText,
    Color? surface,
    Color? sunkenSurface,
    Color? subtleFill,
    Color? border,
    Color? success,
    Color? warning,
    Color? error,
    Color? info,
    Color? neutral,
    List<Color>? chartPalette,
    double? xsSpacing,
    double? sSpacing,
    double? mSpacing,
    double? lSpacing,
    double? xlSpacing,
    double? xxlSpacing,
    double? smallCornerRadius,
    double? mediumCornerRadius,
    double? cornerRadius,
    double? pillCornerRadius,
    TextStyle? title,
    TextStyle? heading,
    TextStyle? body,
    TextStyle? bodyLarge,
    TextStyle? bodySmall,
    TextStyle? caption,
    TextStyle? code,
    TextStyle? metric,
  }) {
    final _this = (this as OpenUIThemeData);

    return OpenUIThemeData(
      accent: accent ?? _this.accent,
      onAccent: onAccent ?? _this.onAccent,
      text: text ?? _this.text,
      secondaryText: secondaryText ?? _this.secondaryText,
      tertiaryText: tertiaryText ?? _this.tertiaryText,
      surface: surface ?? _this.surface,
      sunkenSurface: sunkenSurface ?? _this.sunkenSurface,
      subtleFill: subtleFill ?? _this.subtleFill,
      border: border ?? _this.border,
      success: success ?? _this.success,
      warning: warning ?? _this.warning,
      error: error ?? _this.error,
      info: info ?? _this.info,
      neutral: neutral ?? _this.neutral,
      chartPalette: chartPalette ?? _this.chartPalette,
      xsSpacing: xsSpacing ?? _this.xsSpacing,
      sSpacing: sSpacing ?? _this.sSpacing,
      mSpacing: mSpacing ?? _this.mSpacing,
      lSpacing: lSpacing ?? _this.lSpacing,
      xlSpacing: xlSpacing ?? _this.xlSpacing,
      xxlSpacing: xxlSpacing ?? _this.xxlSpacing,
      smallCornerRadius: smallCornerRadius ?? _this.smallCornerRadius,
      mediumCornerRadius: mediumCornerRadius ?? _this.mediumCornerRadius,
      cornerRadius: cornerRadius ?? _this.cornerRadius,
      pillCornerRadius: pillCornerRadius ?? _this.pillCornerRadius,
      title: title ?? _this.title,
      heading: heading ?? _this.heading,
      body: body ?? _this.body,
      bodyLarge: bodyLarge ?? _this.bodyLarge,
      bodySmall: bodySmall ?? _this.bodySmall,
      caption: caption ?? _this.caption,
      code: code ?? _this.code,
      metric: metric ?? _this.metric,
    );
  }

  @override
  ThemeExtension<OpenUIThemeData> lerp(
    ThemeExtension<OpenUIThemeData>? other,
    double t,
  ) {
    if (other is! OpenUIThemeData) {
      return this;
    }

    final _this = (this as OpenUIThemeData);

    return OpenUIThemeData(
      accent: Color.lerp(_this.accent, other.accent, t),
      onAccent: Color.lerp(_this.onAccent, other.onAccent, t),
      text: Color.lerp(_this.text, other.text, t),
      secondaryText: Color.lerp(_this.secondaryText, other.secondaryText, t),
      tertiaryText: Color.lerp(_this.tertiaryText, other.tertiaryText, t),
      surface: Color.lerp(_this.surface, other.surface, t),
      sunkenSurface: Color.lerp(_this.sunkenSurface, other.sunkenSurface, t),
      subtleFill: Color.lerp(_this.subtleFill, other.subtleFill, t),
      border: Color.lerp(_this.border, other.border, t),
      success: Color.lerp(_this.success, other.success, t),
      warning: Color.lerp(_this.warning, other.warning, t),
      error: Color.lerp(_this.error, other.error, t),
      info: Color.lerp(_this.info, other.info, t),
      neutral: Color.lerp(_this.neutral, other.neutral, t),
      chartPalette: t < 0.5 ? _this.chartPalette : other.chartPalette,
      xsSpacing: lerpDouble$(_this.xsSpacing, other.xsSpacing, t),
      sSpacing: lerpDouble$(_this.sSpacing, other.sSpacing, t),
      mSpacing: lerpDouble$(_this.mSpacing, other.mSpacing, t),
      lSpacing: lerpDouble$(_this.lSpacing, other.lSpacing, t),
      xlSpacing: lerpDouble$(_this.xlSpacing, other.xlSpacing, t),
      xxlSpacing: lerpDouble$(_this.xxlSpacing, other.xxlSpacing, t),
      smallCornerRadius: lerpDouble$(
        _this.smallCornerRadius,
        other.smallCornerRadius,
        t,
      ),
      mediumCornerRadius: lerpDouble$(
        _this.mediumCornerRadius,
        other.mediumCornerRadius,
        t,
      ),
      cornerRadius: lerpDouble$(_this.cornerRadius, other.cornerRadius, t),
      pillCornerRadius: lerpDouble$(
        _this.pillCornerRadius,
        other.pillCornerRadius,
        t,
      ),
      title: TextStyle.lerp(_this.title, other.title, t),
      heading: TextStyle.lerp(_this.heading, other.heading, t),
      body: TextStyle.lerp(_this.body, other.body, t),
      bodyLarge: TextStyle.lerp(_this.bodyLarge, other.bodyLarge, t),
      bodySmall: TextStyle.lerp(_this.bodySmall, other.bodySmall, t),
      caption: TextStyle.lerp(_this.caption, other.caption, t),
      code: TextStyle.lerp(_this.code, other.code, t),
      metric: TextStyle.lerp(_this.metric, other.metric, t),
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

    final _this = (this as OpenUIThemeData);
    final _other = (other as OpenUIThemeData);

    return _other.accent == _this.accent &&
        _other.onAccent == _this.onAccent &&
        _other.text == _this.text &&
        _other.secondaryText == _this.secondaryText &&
        _other.tertiaryText == _this.tertiaryText &&
        _other.surface == _this.surface &&
        _other.sunkenSurface == _this.sunkenSurface &&
        _other.subtleFill == _this.subtleFill &&
        _other.border == _this.border &&
        _other.success == _this.success &&
        _other.warning == _this.warning &&
        _other.error == _this.error &&
        _other.info == _this.info &&
        _other.neutral == _this.neutral &&
        _other.chartPalette == _this.chartPalette &&
        _other.xsSpacing == _this.xsSpacing &&
        _other.sSpacing == _this.sSpacing &&
        _other.mSpacing == _this.mSpacing &&
        _other.lSpacing == _this.lSpacing &&
        _other.xlSpacing == _this.xlSpacing &&
        _other.xxlSpacing == _this.xxlSpacing &&
        _other.smallCornerRadius == _this.smallCornerRadius &&
        _other.mediumCornerRadius == _this.mediumCornerRadius &&
        _other.cornerRadius == _this.cornerRadius &&
        _other.pillCornerRadius == _this.pillCornerRadius &&
        _other.title == _this.title &&
        _other.heading == _this.heading &&
        _other.body == _this.body &&
        _other.bodyLarge == _this.bodyLarge &&
        _other.bodySmall == _this.bodySmall &&
        _other.caption == _this.caption &&
        _other.code == _this.code &&
        _other.metric == _this.metric;
  }

  @override
  int get hashCode {
    final _this = (this as OpenUIThemeData);

    return Object.hashAll([
      runtimeType,
      _this.accent,
      _this.onAccent,
      _this.text,
      _this.secondaryText,
      _this.tertiaryText,
      _this.surface,
      _this.sunkenSurface,
      _this.subtleFill,
      _this.border,
      _this.success,
      _this.warning,
      _this.error,
      _this.info,
      _this.neutral,
      _this.chartPalette,
      _this.xsSpacing,
      _this.sSpacing,
      _this.mSpacing,
      _this.lSpacing,
      _this.xlSpacing,
      _this.xxlSpacing,
      _this.smallCornerRadius,
      _this.mediumCornerRadius,
      _this.cornerRadius,
      _this.pillCornerRadius,
      _this.title,
      _this.heading,
      _this.body,
      _this.bodyLarge,
      _this.bodySmall,
      _this.caption,
      _this.code,
      _this.metric,
    ]);
  }
}
