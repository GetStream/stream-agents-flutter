// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_element

part of 'tool_approval_theme.dart';

// **************************************************************************
// ThemeGenGenerator
// **************************************************************************

mixin _$ToolApprovalThemeData {
  bool get canMerge => true;

  static ToolApprovalThemeData? lerp(
    ToolApprovalThemeData? a,
    ToolApprovalThemeData? b,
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

    return ToolApprovalThemeData(
      titleStyle: TextStyle.lerp(a.titleStyle, b.titleStyle, t),
      messageStyle: TextStyle.lerp(a.messageStyle, b.messageStyle, t),
      backgroundColor: Color.lerp(a.backgroundColor, b.backgroundColor, t),
      borderColor: Color.lerp(a.borderColor, b.borderColor, t),
      elevation: lerpDouble$(a.elevation, b.elevation, t),
      shadowColor: Color.lerp(a.shadowColor, b.shadowColor, t),
      accentColor: Color.lerp(a.accentColor, b.accentColor, t),
      failureStyle: TextStyle.lerp(a.failureStyle, b.failureStyle, t),
    );
  }

  ToolApprovalThemeData copyWith({
    TextStyle? titleStyle,
    TextStyle? messageStyle,
    Color? backgroundColor,
    Color? borderColor,
    double? elevation,
    Color? shadowColor,
    Color? accentColor,
    TextStyle? failureStyle,
  }) {
    final _this = (this as ToolApprovalThemeData);

    return ToolApprovalThemeData(
      titleStyle: titleStyle ?? _this.titleStyle,
      messageStyle: messageStyle ?? _this.messageStyle,
      backgroundColor: backgroundColor ?? _this.backgroundColor,
      borderColor: borderColor ?? _this.borderColor,
      elevation: elevation ?? _this.elevation,
      shadowColor: shadowColor ?? _this.shadowColor,
      accentColor: accentColor ?? _this.accentColor,
      failureStyle: failureStyle ?? _this.failureStyle,
    );
  }

  ToolApprovalThemeData merge(ToolApprovalThemeData? other) {
    final _this = (this as ToolApprovalThemeData);

    if (other == null || identical(_this, other)) {
      return _this;
    }

    if (!other.canMerge) {
      return other;
    }

    return copyWith(
      titleStyle: _this.titleStyle?.merge(other.titleStyle) ?? other.titleStyle,
      messageStyle:
          _this.messageStyle?.merge(other.messageStyle) ?? other.messageStyle,
      backgroundColor: other.backgroundColor,
      borderColor: other.borderColor,
      elevation: other.elevation,
      shadowColor: other.shadowColor,
      accentColor: other.accentColor,
      failureStyle:
          _this.failureStyle?.merge(other.failureStyle) ?? other.failureStyle,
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

    final _this = (this as ToolApprovalThemeData);
    final _other = (other as ToolApprovalThemeData);

    return _other.titleStyle == _this.titleStyle &&
        _other.messageStyle == _this.messageStyle &&
        _other.backgroundColor == _this.backgroundColor &&
        _other.borderColor == _this.borderColor &&
        _other.elevation == _this.elevation &&
        _other.shadowColor == _this.shadowColor &&
        _other.accentColor == _this.accentColor &&
        _other.failureStyle == _this.failureStyle;
  }

  @override
  int get hashCode {
    final _this = (this as ToolApprovalThemeData);

    return Object.hash(
      runtimeType,
      _this.titleStyle,
      _this.messageStyle,
      _this.backgroundColor,
      _this.borderColor,
      _this.elevation,
      _this.shadowColor,
      _this.accentColor,
      _this.failureStyle,
    );
  }
}
