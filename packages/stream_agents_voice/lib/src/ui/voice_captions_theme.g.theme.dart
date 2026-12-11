// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_element

part of 'voice_captions_theme.dart';

// **************************************************************************
// ThemeGenGenerator
// **************************************************************************

mixin _$VoiceCaptionsThemeData {
  bool get canMerge => true;

  static VoiceCaptionsThemeData? lerp(
    VoiceCaptionsThemeData? a,
    VoiceCaptionsThemeData? b,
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

    return VoiceCaptionsThemeData(
      backgroundColor: Color.lerp(a.backgroundColor, b.backgroundColor, t),
      textStyle: TextStyle.lerp(a.textStyle, b.textStyle, t),
      speakerStyle: TextStyle.lerp(a.speakerStyle, b.speakerStyle, t),
    );
  }

  VoiceCaptionsThemeData copyWith({
    Color? backgroundColor,
    TextStyle? textStyle,
    TextStyle? speakerStyle,
  }) {
    final _this = (this as VoiceCaptionsThemeData);

    return VoiceCaptionsThemeData(
      backgroundColor: backgroundColor ?? _this.backgroundColor,
      textStyle: textStyle ?? _this.textStyle,
      speakerStyle: speakerStyle ?? _this.speakerStyle,
    );
  }

  VoiceCaptionsThemeData merge(VoiceCaptionsThemeData? other) {
    final _this = (this as VoiceCaptionsThemeData);

    if (other == null || identical(_this, other)) {
      return _this;
    }

    if (!other.canMerge) {
      return other;
    }

    return copyWith(
      backgroundColor: other.backgroundColor,
      textStyle: _this.textStyle?.merge(other.textStyle) ?? other.textStyle,
      speakerStyle:
          _this.speakerStyle?.merge(other.speakerStyle) ?? other.speakerStyle,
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

    final _this = (this as VoiceCaptionsThemeData);
    final _other = (other as VoiceCaptionsThemeData);

    return _other.backgroundColor == _this.backgroundColor &&
        _other.textStyle == _this.textStyle &&
        _other.speakerStyle == _this.speakerStyle;
  }

  @override
  int get hashCode {
    final _this = (this as VoiceCaptionsThemeData);

    return Object.hash(
      runtimeType,
      _this.backgroundColor,
      _this.textStyle,
      _this.speakerStyle,
    );
  }
}
