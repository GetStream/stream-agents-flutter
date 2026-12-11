// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_element

part of 'composer_theme.dart';

// **************************************************************************
// ThemeGenGenerator
// **************************************************************************

mixin _$ComposerThemeData {
  bool get canMerge => true;

  static ComposerThemeData? lerp(
    ComposerThemeData? a,
    ComposerThemeData? b,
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

    return ComposerThemeData(
      backgroundColor: Color.lerp(a.backgroundColor, b.backgroundColor, t),
      borderColor: Color.lerp(a.borderColor, b.borderColor, t),
      iconColor: Color.lerp(a.iconColor, b.iconColor, t),
      sendButtonBackgroundColor: Color.lerp(
        a.sendButtonBackgroundColor,
        b.sendButtonBackgroundColor,
        t,
      ),
      sendButtonIconColor: Color.lerp(
        a.sendButtonIconColor,
        b.sendButtonIconColor,
        t,
      ),
    );
  }

  ComposerThemeData copyWith({
    Color? backgroundColor,
    Color? borderColor,
    Color? iconColor,
    Color? sendButtonBackgroundColor,
    Color? sendButtonIconColor,
  }) {
    final _this = (this as ComposerThemeData);

    return ComposerThemeData(
      backgroundColor: backgroundColor ?? _this.backgroundColor,
      borderColor: borderColor ?? _this.borderColor,
      iconColor: iconColor ?? _this.iconColor,
      sendButtonBackgroundColor:
          sendButtonBackgroundColor ?? _this.sendButtonBackgroundColor,
      sendButtonIconColor: sendButtonIconColor ?? _this.sendButtonIconColor,
    );
  }

  ComposerThemeData merge(ComposerThemeData? other) {
    final _this = (this as ComposerThemeData);

    if (other == null || identical(_this, other)) {
      return _this;
    }

    if (!other.canMerge) {
      return other;
    }

    return copyWith(
      backgroundColor: other.backgroundColor,
      borderColor: other.borderColor,
      iconColor: other.iconColor,
      sendButtonBackgroundColor: other.sendButtonBackgroundColor,
      sendButtonIconColor: other.sendButtonIconColor,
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

    final _this = (this as ComposerThemeData);
    final _other = (other as ComposerThemeData);

    return _other.backgroundColor == _this.backgroundColor &&
        _other.borderColor == _this.borderColor &&
        _other.iconColor == _this.iconColor &&
        _other.sendButtonBackgroundColor == _this.sendButtonBackgroundColor &&
        _other.sendButtonIconColor == _this.sendButtonIconColor;
  }

  @override
  int get hashCode {
    final _this = (this as ComposerThemeData);

    return Object.hash(
      runtimeType,
      _this.backgroundColor,
      _this.borderColor,
      _this.iconColor,
      _this.sendButtonBackgroundColor,
      _this.sendButtonIconColor,
    );
  }
}
