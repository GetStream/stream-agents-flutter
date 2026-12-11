// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_element

part of 'attachment_picker_theme.dart';

// **************************************************************************
// ThemeGenGenerator
// **************************************************************************

mixin _$AttachmentPickerThemeData {
  bool get canMerge => true;

  static AttachmentPickerThemeData? lerp(
    AttachmentPickerThemeData? a,
    AttachmentPickerThemeData? b,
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

    return AttachmentPickerThemeData(
      backgroundColor: Color.lerp(a.backgroundColor, b.backgroundColor, t),
      borderColor: Color.lerp(a.borderColor, b.borderColor, t),
      iconColor: Color.lerp(a.iconColor, b.iconColor, t),
      optionTitleStyle: TextStyle.lerp(
        a.optionTitleStyle,
        b.optionTitleStyle,
        t,
      ),
      optionDescriptionStyle: TextStyle.lerp(
        a.optionDescriptionStyle,
        b.optionDescriptionStyle,
        t,
      ),
    );
  }

  AttachmentPickerThemeData copyWith({
    Color? backgroundColor,
    Color? borderColor,
    Color? iconColor,
    TextStyle? optionTitleStyle,
    TextStyle? optionDescriptionStyle,
  }) {
    final _this = (this as AttachmentPickerThemeData);

    return AttachmentPickerThemeData(
      backgroundColor: backgroundColor ?? _this.backgroundColor,
      borderColor: borderColor ?? _this.borderColor,
      iconColor: iconColor ?? _this.iconColor,
      optionTitleStyle: optionTitleStyle ?? _this.optionTitleStyle,
      optionDescriptionStyle:
          optionDescriptionStyle ?? _this.optionDescriptionStyle,
    );
  }

  AttachmentPickerThemeData merge(AttachmentPickerThemeData? other) {
    final _this = (this as AttachmentPickerThemeData);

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
      optionTitleStyle:
          _this.optionTitleStyle?.merge(other.optionTitleStyle) ??
          other.optionTitleStyle,
      optionDescriptionStyle:
          _this.optionDescriptionStyle?.merge(other.optionDescriptionStyle) ??
          other.optionDescriptionStyle,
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

    final _this = (this as AttachmentPickerThemeData);
    final _other = (other as AttachmentPickerThemeData);

    return _other.backgroundColor == _this.backgroundColor &&
        _other.borderColor == _this.borderColor &&
        _other.iconColor == _this.iconColor &&
        _other.optionTitleStyle == _this.optionTitleStyle &&
        _other.optionDescriptionStyle == _this.optionDescriptionStyle;
  }

  @override
  int get hashCode {
    final _this = (this as AttachmentPickerThemeData);

    return Object.hash(
      runtimeType,
      _this.backgroundColor,
      _this.borderColor,
      _this.iconColor,
      _this.optionTitleStyle,
      _this.optionDescriptionStyle,
    );
  }
}
