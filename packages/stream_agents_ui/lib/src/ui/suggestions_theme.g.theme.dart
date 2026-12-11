// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_element

part of 'suggestions_theme.dart';

// **************************************************************************
// ThemeGenGenerator
// **************************************************************************

mixin _$SuggestionsThemeData {
  bool get canMerge => true;

  static SuggestionsThemeData? lerp(
    SuggestionsThemeData? a,
    SuggestionsThemeData? b,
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

    return SuggestionsThemeData(
      backgroundColor: Color.lerp(a.backgroundColor, b.backgroundColor, t),
      textStyle: TextStyle.lerp(a.textStyle, b.textStyle, t),
    );
  }

  SuggestionsThemeData copyWith({
    Color? backgroundColor,
    TextStyle? textStyle,
  }) {
    final _this = (this as SuggestionsThemeData);

    return SuggestionsThemeData(
      backgroundColor: backgroundColor ?? _this.backgroundColor,
      textStyle: textStyle ?? _this.textStyle,
    );
  }

  SuggestionsThemeData merge(SuggestionsThemeData? other) {
    final _this = (this as SuggestionsThemeData);

    if (other == null || identical(_this, other)) {
      return _this;
    }

    if (!other.canMerge) {
      return other;
    }

    return copyWith(
      backgroundColor: other.backgroundColor,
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

    final _this = (this as SuggestionsThemeData);
    final _other = (other as SuggestionsThemeData);

    return _other.backgroundColor == _this.backgroundColor &&
        _other.textStyle == _this.textStyle;
  }

  @override
  int get hashCode {
    final _this = (this as SuggestionsThemeData);

    return Object.hash(runtimeType, _this.backgroundColor, _this.textStyle);
  }
}
