// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_element

part of 'voice_controls_theme.dart';

// **************************************************************************
// ThemeGenGenerator
// **************************************************************************

mixin _$VoiceControlsThemeData {
  bool get canMerge => true;

  static VoiceControlsThemeData? lerp(
    VoiceControlsThemeData? a,
    VoiceControlsThemeData? b,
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

    return VoiceControlsThemeData(
      backgroundColor: Color.lerp(a.backgroundColor, b.backgroundColor, t),
      foregroundColor: Color.lerp(a.foregroundColor, b.foregroundColor, t),
      activeBackgroundColor: Color.lerp(
        a.activeBackgroundColor,
        b.activeBackgroundColor,
        t,
      ),
      activeForegroundColor: Color.lerp(
        a.activeForegroundColor,
        b.activeForegroundColor,
        t,
      ),
      endCallBackgroundColor: Color.lerp(
        a.endCallBackgroundColor,
        b.endCallBackgroundColor,
        t,
      ),
      endCallForegroundColor: Color.lerp(
        a.endCallForegroundColor,
        b.endCallForegroundColor,
        t,
      ),
      spacing: lerpDouble$(a.spacing, b.spacing, t),
    );
  }

  VoiceControlsThemeData copyWith({
    Color? backgroundColor,
    Color? foregroundColor,
    Color? activeBackgroundColor,
    Color? activeForegroundColor,
    Color? endCallBackgroundColor,
    Color? endCallForegroundColor,
    double? spacing,
  }) {
    final _this = (this as VoiceControlsThemeData);

    return VoiceControlsThemeData(
      backgroundColor: backgroundColor ?? _this.backgroundColor,
      foregroundColor: foregroundColor ?? _this.foregroundColor,
      activeBackgroundColor:
          activeBackgroundColor ?? _this.activeBackgroundColor,
      activeForegroundColor:
          activeForegroundColor ?? _this.activeForegroundColor,
      endCallBackgroundColor:
          endCallBackgroundColor ?? _this.endCallBackgroundColor,
      endCallForegroundColor:
          endCallForegroundColor ?? _this.endCallForegroundColor,
      spacing: spacing ?? _this.spacing,
    );
  }

  VoiceControlsThemeData merge(VoiceControlsThemeData? other) {
    final _this = (this as VoiceControlsThemeData);

    if (other == null || identical(_this, other)) {
      return _this;
    }

    if (!other.canMerge) {
      return other;
    }

    return copyWith(
      backgroundColor: other.backgroundColor,
      foregroundColor: other.foregroundColor,
      activeBackgroundColor: other.activeBackgroundColor,
      activeForegroundColor: other.activeForegroundColor,
      endCallBackgroundColor: other.endCallBackgroundColor,
      endCallForegroundColor: other.endCallForegroundColor,
      spacing: other.spacing,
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

    final _this = (this as VoiceControlsThemeData);
    final _other = (other as VoiceControlsThemeData);

    return _other.backgroundColor == _this.backgroundColor &&
        _other.foregroundColor == _this.foregroundColor &&
        _other.activeBackgroundColor == _this.activeBackgroundColor &&
        _other.activeForegroundColor == _this.activeForegroundColor &&
        _other.endCallBackgroundColor == _this.endCallBackgroundColor &&
        _other.endCallForegroundColor == _this.endCallForegroundColor &&
        _other.spacing == _this.spacing;
  }

  @override
  int get hashCode {
    final _this = (this as VoiceControlsThemeData);

    return Object.hash(
      runtimeType,
      _this.backgroundColor,
      _this.foregroundColor,
      _this.activeBackgroundColor,
      _this.activeForegroundColor,
      _this.endCallBackgroundColor,
      _this.endCallForegroundColor,
      _this.spacing,
    );
  }
}
