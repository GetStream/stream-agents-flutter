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
      textStyle: TextStyle.lerp(a.textStyle, b.textStyle, t),
      placeholderStyle: TextStyle.lerp(
        a.placeholderStyle,
        b.placeholderStyle,
        t,
      ),
      iconColor: Color.lerp(a.iconColor, b.iconColor, t),
      attachmentButtonBackgroundColor: Color.lerp(
        a.attachmentButtonBackgroundColor,
        b.attachmentButtonBackgroundColor,
        t,
      ),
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
      chatOptionBackgroundColor: Color.lerp(
        a.chatOptionBackgroundColor,
        b.chatOptionBackgroundColor,
        t,
      ),
      chatOptionTextStyle: TextStyle.lerp(
        a.chatOptionTextStyle,
        b.chatOptionTextStyle,
        t,
      ),
    );
  }

  ComposerThemeData copyWith({
    Color? backgroundColor,
    Color? borderColor,
    TextStyle? textStyle,
    TextStyle? placeholderStyle,
    Color? iconColor,
    Color? attachmentButtonBackgroundColor,
    Color? sendButtonBackgroundColor,
    Color? sendButtonIconColor,
    Color? chatOptionBackgroundColor,
    TextStyle? chatOptionTextStyle,
  }) {
    final _this = (this as ComposerThemeData);

    return ComposerThemeData(
      backgroundColor: backgroundColor ?? _this.backgroundColor,
      borderColor: borderColor ?? _this.borderColor,
      textStyle: textStyle ?? _this.textStyle,
      placeholderStyle: placeholderStyle ?? _this.placeholderStyle,
      iconColor: iconColor ?? _this.iconColor,
      attachmentButtonBackgroundColor:
          attachmentButtonBackgroundColor ??
          _this.attachmentButtonBackgroundColor,
      sendButtonBackgroundColor:
          sendButtonBackgroundColor ?? _this.sendButtonBackgroundColor,
      sendButtonIconColor: sendButtonIconColor ?? _this.sendButtonIconColor,
      chatOptionBackgroundColor:
          chatOptionBackgroundColor ?? _this.chatOptionBackgroundColor,
      chatOptionTextStyle: chatOptionTextStyle ?? _this.chatOptionTextStyle,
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
      textStyle: _this.textStyle?.merge(other.textStyle) ?? other.textStyle,
      placeholderStyle:
          _this.placeholderStyle?.merge(other.placeholderStyle) ??
          other.placeholderStyle,
      iconColor: other.iconColor,
      attachmentButtonBackgroundColor: other.attachmentButtonBackgroundColor,
      sendButtonBackgroundColor: other.sendButtonBackgroundColor,
      sendButtonIconColor: other.sendButtonIconColor,
      chatOptionBackgroundColor: other.chatOptionBackgroundColor,
      chatOptionTextStyle:
          _this.chatOptionTextStyle?.merge(other.chatOptionTextStyle) ??
          other.chatOptionTextStyle,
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
        _other.textStyle == _this.textStyle &&
        _other.placeholderStyle == _this.placeholderStyle &&
        _other.iconColor == _this.iconColor &&
        _other.attachmentButtonBackgroundColor ==
            _this.attachmentButtonBackgroundColor &&
        _other.sendButtonBackgroundColor == _this.sendButtonBackgroundColor &&
        _other.sendButtonIconColor == _this.sendButtonIconColor &&
        _other.chatOptionBackgroundColor == _this.chatOptionBackgroundColor &&
        _other.chatOptionTextStyle == _this.chatOptionTextStyle;
  }

  @override
  int get hashCode {
    final _this = (this as ComposerThemeData);

    return Object.hash(
      runtimeType,
      _this.backgroundColor,
      _this.borderColor,
      _this.textStyle,
      _this.placeholderStyle,
      _this.iconColor,
      _this.attachmentButtonBackgroundColor,
      _this.sendButtonBackgroundColor,
      _this.sendButtonIconColor,
      _this.chatOptionBackgroundColor,
      _this.chatOptionTextStyle,
    );
  }
}
