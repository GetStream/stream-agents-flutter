// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_element

part of 'reasoning_theme.dart';

// **************************************************************************
// ThemeGenGenerator
// **************************************************************************

mixin _$ReasoningThemeData {
  bool get canMerge => true;

  static ReasoningThemeData? lerp(
    ReasoningThemeData? a,
    ReasoningThemeData? b,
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

    return ReasoningThemeData(
      titleStyle: TextStyle.lerp(a.titleStyle, b.titleStyle, t),
      textStyle: TextStyle.lerp(a.textStyle, b.textStyle, t),
      footnoteStyle: TextStyle.lerp(a.footnoteStyle, b.footnoteStyle, t),
      shimmerColor: Color.lerp(a.shimmerColor, b.shimmerColor, t),
      ruleColor: Color.lerp(a.ruleColor, b.ruleColor, t),
      maxExpandedHeight: lerpDouble$(
        a.maxExpandedHeight,
        b.maxExpandedHeight,
        t,
      ),
    );
  }

  ReasoningThemeData copyWith({
    TextStyle? titleStyle,
    TextStyle? textStyle,
    TextStyle? footnoteStyle,
    Color? shimmerColor,
    Color? ruleColor,
    double? maxExpandedHeight,
  }) {
    final _this = (this as ReasoningThemeData);

    return ReasoningThemeData(
      titleStyle: titleStyle ?? _this.titleStyle,
      textStyle: textStyle ?? _this.textStyle,
      footnoteStyle: footnoteStyle ?? _this.footnoteStyle,
      shimmerColor: shimmerColor ?? _this.shimmerColor,
      ruleColor: ruleColor ?? _this.ruleColor,
      maxExpandedHeight: maxExpandedHeight ?? _this.maxExpandedHeight,
    );
  }

  ReasoningThemeData merge(ReasoningThemeData? other) {
    final _this = (this as ReasoningThemeData);

    if (other == null || identical(_this, other)) {
      return _this;
    }

    if (!other.canMerge) {
      return other;
    }

    return copyWith(
      titleStyle: _this.titleStyle?.merge(other.titleStyle) ?? other.titleStyle,
      textStyle: _this.textStyle?.merge(other.textStyle) ?? other.textStyle,
      footnoteStyle:
          _this.footnoteStyle?.merge(other.footnoteStyle) ??
          other.footnoteStyle,
      shimmerColor: other.shimmerColor,
      ruleColor: other.ruleColor,
      maxExpandedHeight: other.maxExpandedHeight,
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

    final _this = (this as ReasoningThemeData);
    final _other = (other as ReasoningThemeData);

    return _other.titleStyle == _this.titleStyle &&
        _other.textStyle == _this.textStyle &&
        _other.footnoteStyle == _this.footnoteStyle &&
        _other.shimmerColor == _this.shimmerColor &&
        _other.ruleColor == _this.ruleColor &&
        _other.maxExpandedHeight == _this.maxExpandedHeight;
  }

  @override
  int get hashCode {
    final _this = (this as ReasoningThemeData);

    return Object.hash(
      runtimeType,
      _this.titleStyle,
      _this.textStyle,
      _this.footnoteStyle,
      _this.shimmerColor,
      _this.ruleColor,
      _this.maxExpandedHeight,
    );
  }
}
