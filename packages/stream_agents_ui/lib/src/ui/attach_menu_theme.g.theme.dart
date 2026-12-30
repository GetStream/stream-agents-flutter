// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_element

part of 'attach_menu_theme.dart';

// **************************************************************************
// ThemeGenGenerator
// **************************************************************************

mixin _$AttachMenuThemeData {
  bool get canMerge => true;

  static AttachMenuThemeData? lerp(
    AttachMenuThemeData? a,
    AttachMenuThemeData? b,
    double t,
  ) {
    if (identical(a, b)) {
      return a;
    }

    if (a == null) {
      return t == 1.0 ? b : null;
    }

    if (b == null) {
      return t == 0.0 ? a : null;
    }

    return AttachMenuThemeData(
      backgroundColor: Color.lerp(a.backgroundColor, b.backgroundColor, t),
      borderColor: Color.lerp(a.borderColor, b.borderColor, t),
      elevation: lerpDouble$(a.elevation, b.elevation, t),
      shadowColor: Color.lerp(a.shadowColor, b.shadowColor, t),
      iconColor: WidgetStateProperty.lerp<Color?>(
        a.iconColor,
        b.iconColor,
        t,
        Color.lerp,
      ),
      checkmarkColor: Color.lerp(a.checkmarkColor, b.checkmarkColor, t),
      optionTitleStyle: WidgetStateProperty.lerp<TextStyle?>(
        a.optionTitleStyle,
        b.optionTitleStyle,
        t,
        TextStyle.lerp,
      ),
      optionDescriptionStyle: WidgetStateProperty.lerp<TextStyle?>(
        a.optionDescriptionStyle,
        b.optionDescriptionStyle,
        t,
        TextStyle.lerp,
      ),
      optionOverlayColor: WidgetStateProperty.lerp<Color?>(
        a.optionOverlayColor,
        b.optionOverlayColor,
        t,
        Color.lerp,
      ),
    );
  }

  AttachMenuThemeData copyWith({
    Color? backgroundColor,
    Color? borderColor,
    double? elevation,
    Color? shadowColor,
    WidgetStateProperty<Color?>? iconColor,
    Color? checkmarkColor,
    WidgetStateProperty<TextStyle?>? optionTitleStyle,
    WidgetStateProperty<TextStyle?>? optionDescriptionStyle,
    WidgetStateProperty<Color?>? optionOverlayColor,
  }) {
    final _this = (this as AttachMenuThemeData);

    return AttachMenuThemeData(
      backgroundColor: backgroundColor ?? _this.backgroundColor,
      borderColor: borderColor ?? _this.borderColor,
      elevation: elevation ?? _this.elevation,
      shadowColor: shadowColor ?? _this.shadowColor,
      iconColor: iconColor ?? _this.iconColor,
      checkmarkColor: checkmarkColor ?? _this.checkmarkColor,
      optionTitleStyle: optionTitleStyle ?? _this.optionTitleStyle,
      optionDescriptionStyle:
          optionDescriptionStyle ?? _this.optionDescriptionStyle,
      optionOverlayColor: optionOverlayColor ?? _this.optionOverlayColor,
    );
  }

  AttachMenuThemeData merge(AttachMenuThemeData? other) {
    final _this = (this as AttachMenuThemeData);

    if (other == null || identical(_this, other)) {
      return _this;
    }

    if (!other.canMerge) {
      return other;
    }

    return copyWith(
      backgroundColor: other.backgroundColor,
      borderColor: other.borderColor,
      elevation: other.elevation,
      shadowColor: other.shadowColor,
      iconColor: other.iconColor,
      checkmarkColor: other.checkmarkColor,
      optionTitleStyle: other.optionTitleStyle,
      optionDescriptionStyle: other.optionDescriptionStyle,
      optionOverlayColor: other.optionOverlayColor,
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

    final _this = (this as AttachMenuThemeData);
    final _other = (other as AttachMenuThemeData);

    return _other.backgroundColor == _this.backgroundColor &&
        _other.borderColor == _this.borderColor &&
        _other.elevation == _this.elevation &&
        _other.shadowColor == _this.shadowColor &&
        _other.iconColor == _this.iconColor &&
        _other.checkmarkColor == _this.checkmarkColor &&
        _other.optionTitleStyle == _this.optionTitleStyle &&
        _other.optionDescriptionStyle == _this.optionDescriptionStyle &&
        _other.optionOverlayColor == _this.optionOverlayColor;
  }

  @override
  int get hashCode {
    final _this = (this as AttachMenuThemeData);

    return Object.hash(
      runtimeType,
      _this.backgroundColor,
      _this.borderColor,
      _this.elevation,
      _this.shadowColor,
      _this.iconColor,
      _this.checkmarkColor,
      _this.optionTitleStyle,
      _this.optionDescriptionStyle,
      _this.optionOverlayColor,
    );
  }
}
