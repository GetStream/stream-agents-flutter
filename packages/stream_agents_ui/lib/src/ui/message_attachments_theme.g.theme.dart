// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_element

part of 'message_attachments_theme.dart';

// **************************************************************************
// ThemeGenGenerator
// **************************************************************************

mixin _$MessageAttachmentsThemeData {
  bool get canMerge => true;

  static MessageAttachmentsThemeData? lerp(
    MessageAttachmentsThemeData? a,
    MessageAttachmentsThemeData? b,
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

    return MessageAttachmentsThemeData(
      imagePlaceholderColor: Color.lerp(
        a.imagePlaceholderColor,
        b.imagePlaceholderColor,
        t,
      ),
      backgroundColor: Color.lerp(a.backgroundColor, b.backgroundColor, t),
      borderColor: Color.lerp(a.borderColor, b.borderColor, t),
      iconColor: Color.lerp(a.iconColor, b.iconColor, t),
      nameStyle: TextStyle.lerp(a.nameStyle, b.nameStyle, t),
      imageCountStyle: TextStyle.lerp(a.imageCountStyle, b.imageCountStyle, t),
    );
  }

  MessageAttachmentsThemeData copyWith({
    Color? imagePlaceholderColor,
    Color? backgroundColor,
    Color? borderColor,
    Color? iconColor,
    TextStyle? nameStyle,
    TextStyle? imageCountStyle,
  }) {
    final _this = (this as MessageAttachmentsThemeData);

    return MessageAttachmentsThemeData(
      imagePlaceholderColor:
          imagePlaceholderColor ?? _this.imagePlaceholderColor,
      backgroundColor: backgroundColor ?? _this.backgroundColor,
      borderColor: borderColor ?? _this.borderColor,
      iconColor: iconColor ?? _this.iconColor,
      nameStyle: nameStyle ?? _this.nameStyle,
      imageCountStyle: imageCountStyle ?? _this.imageCountStyle,
    );
  }

  MessageAttachmentsThemeData merge(MessageAttachmentsThemeData? other) {
    final _this = (this as MessageAttachmentsThemeData);

    if (other == null || identical(_this, other)) {
      return _this;
    }

    if (!other.canMerge) {
      return other;
    }

    return copyWith(
      imagePlaceholderColor: other.imagePlaceholderColor,
      backgroundColor: other.backgroundColor,
      borderColor: other.borderColor,
      iconColor: other.iconColor,
      nameStyle: _this.nameStyle?.merge(other.nameStyle) ?? other.nameStyle,
      imageCountStyle:
          _this.imageCountStyle?.merge(other.imageCountStyle) ??
          other.imageCountStyle,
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

    final _this = (this as MessageAttachmentsThemeData);
    final _other = (other as MessageAttachmentsThemeData);

    return _other.imagePlaceholderColor == _this.imagePlaceholderColor &&
        _other.backgroundColor == _this.backgroundColor &&
        _other.borderColor == _this.borderColor &&
        _other.iconColor == _this.iconColor &&
        _other.nameStyle == _this.nameStyle &&
        _other.imageCountStyle == _this.imageCountStyle;
  }

  @override
  int get hashCode {
    final _this = (this as MessageAttachmentsThemeData);

    return Object.hash(
      runtimeType,
      _this.imagePlaceholderColor,
      _this.backgroundColor,
      _this.borderColor,
      _this.iconColor,
      _this.nameStyle,
      _this.imageCountStyle,
    );
  }
}
