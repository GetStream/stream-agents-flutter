// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_element

part of 'code_block_theme.dart';

// **************************************************************************
// ThemeGenGenerator
// **************************************************************************

mixin _$CodeBlockThemeData {
  bool get canMerge => true;

  static CodeBlockThemeData? lerp(
    CodeBlockThemeData? a,
    CodeBlockThemeData? b,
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

    return CodeBlockThemeData(
      backgroundColor: Color.lerp(a.backgroundColor, b.backgroundColor, t),
      headerBackgroundColor: Color.lerp(
        a.headerBackgroundColor,
        b.headerBackgroundColor,
        t,
      ),
      headerTextStyle: TextStyle.lerp(a.headerTextStyle, b.headerTextStyle, t),
      textStyle: TextStyle.lerp(a.textStyle, b.textStyle, t),
    );
  }

  CodeBlockThemeData copyWith({
    Color? backgroundColor,
    Color? headerBackgroundColor,
    TextStyle? headerTextStyle,
    TextStyle? textStyle,
  }) {
    final _this = (this as CodeBlockThemeData);

    return CodeBlockThemeData(
      backgroundColor: backgroundColor ?? _this.backgroundColor,
      headerBackgroundColor:
          headerBackgroundColor ?? _this.headerBackgroundColor,
      headerTextStyle: headerTextStyle ?? _this.headerTextStyle,
      textStyle: textStyle ?? _this.textStyle,
    );
  }

  CodeBlockThemeData merge(CodeBlockThemeData? other) {
    final _this = (this as CodeBlockThemeData);

    if (other == null || identical(_this, other)) {
      return _this;
    }

    if (!other.canMerge) {
      return other;
    }

    return copyWith(
      backgroundColor: other.backgroundColor,
      headerBackgroundColor: other.headerBackgroundColor,
      headerTextStyle:
          _this.headerTextStyle?.merge(other.headerTextStyle) ??
          other.headerTextStyle,
      textStyle: _this.textStyle?.merge(other.textStyle) ?? other.textStyle,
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

    final _this = (this as CodeBlockThemeData);
    final _other = (other as CodeBlockThemeData);

    return _other.backgroundColor == _this.backgroundColor &&
        _other.headerBackgroundColor == _this.headerBackgroundColor &&
        _other.headerTextStyle == _this.headerTextStyle &&
        _other.textStyle == _this.textStyle;
  }

  @override
  int get hashCode {
    final _this = (this as CodeBlockThemeData);

    return Object.hash(
      runtimeType,
      _this.backgroundColor,
      _this.headerBackgroundColor,
      _this.headerTextStyle,
      _this.textStyle,
    );
  }
}
