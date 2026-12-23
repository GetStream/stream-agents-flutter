// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_element

part of 'tool_call_theme.dart';

// **************************************************************************
// ThemeGenGenerator
// **************************************************************************

mixin _$ToolCallThemeData {
  bool get canMerge => true;

  static ToolCallThemeData? lerp(
    ToolCallThemeData? a,
    ToolCallThemeData? b,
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

    return ToolCallThemeData(
      titleStyle: TextStyle.lerp(a.titleStyle, b.titleStyle, t),
      detailStyle: TextStyle.lerp(a.detailStyle, b.detailStyle, t),
      accentColor: Color.lerp(a.accentColor, b.accentColor, t),
      successColor: Color.lerp(a.successColor, b.successColor, t),
      failureColor: Color.lerp(a.failureColor, b.failureColor, t),
      elevation: lerpDouble$(a.elevation, b.elevation, t),
      shadowColor: Color.lerp(a.shadowColor, b.shadowColor, t),
    );
  }

  ToolCallThemeData copyWith({
    TextStyle? titleStyle,
    TextStyle? detailStyle,
    Color? accentColor,
    Color? successColor,
    Color? failureColor,
    double? elevation,
    Color? shadowColor,
  }) {
    final _this = (this as ToolCallThemeData);

    return ToolCallThemeData(
      titleStyle: titleStyle ?? _this.titleStyle,
      detailStyle: detailStyle ?? _this.detailStyle,
      accentColor: accentColor ?? _this.accentColor,
      successColor: successColor ?? _this.successColor,
      failureColor: failureColor ?? _this.failureColor,
      elevation: elevation ?? _this.elevation,
      shadowColor: shadowColor ?? _this.shadowColor,
    );
  }

  ToolCallThemeData merge(ToolCallThemeData? other) {
    final _this = (this as ToolCallThemeData);

    if (other == null || identical(_this, other)) {
      return _this;
    }

    if (!other.canMerge) {
      return other;
    }

    return copyWith(
      titleStyle: _this.titleStyle?.merge(other.titleStyle) ?? other.titleStyle,
      detailStyle:
          _this.detailStyle?.merge(other.detailStyle) ?? other.detailStyle,
      accentColor: other.accentColor,
      successColor: other.successColor,
      failureColor: other.failureColor,
      elevation: other.elevation,
      shadowColor: other.shadowColor,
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

    final _this = (this as ToolCallThemeData);
    final _other = (other as ToolCallThemeData);

    return _other.titleStyle == _this.titleStyle &&
        _other.detailStyle == _this.detailStyle &&
        _other.accentColor == _this.accentColor &&
        _other.successColor == _this.successColor &&
        _other.failureColor == _this.failureColor &&
        _other.elevation == _this.elevation &&
        _other.shadowColor == _this.shadowColor;
  }

  @override
  int get hashCode {
    final _this = (this as ToolCallThemeData);

    return Object.hash(
      runtimeType,
      _this.titleStyle,
      _this.detailStyle,
      _this.accentColor,
      _this.successColor,
      _this.failureColor,
      _this.elevation,
      _this.shadowColor,
    );
  }
}
