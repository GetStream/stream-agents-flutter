// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_element

part of 'voice_theme.dart';

// **************************************************************************
// ThemeExtensionsGenerator
// **************************************************************************

mixin _$VoiceTheme on ThemeExtension<VoiceTheme> {
  @override
  ThemeExtension<VoiceTheme> copyWith({
    VoiceVisualizationThemeData? visualizationTheme,
    VoiceCaptionsThemeData? captionsTheme,
    VoiceControlsThemeData? controlsTheme,
  }) {
    final _this = (this as VoiceTheme);

    return VoiceTheme(
      visualizationTheme: visualizationTheme ?? _this.visualizationTheme,
      captionsTheme: captionsTheme ?? _this.captionsTheme,
      controlsTheme: controlsTheme ?? _this.controlsTheme,
    );
  }

  @override
  ThemeExtension<VoiceTheme> lerp(ThemeExtension<VoiceTheme>? other, double t) {
    if (other is! VoiceTheme) {
      return this;
    }

    final _this = (this as VoiceTheme);

    return VoiceTheme(
      visualizationTheme: VoiceVisualizationThemeData.lerp(
        _this.visualizationTheme,
        other.visualizationTheme,
        t,
      )!,
      captionsTheme: VoiceCaptionsThemeData.lerp(
        _this.captionsTheme,
        other.captionsTheme,
        t,
      )!,
      controlsTheme: VoiceControlsThemeData.lerp(
        _this.controlsTheme,
        other.controlsTheme,
        t,
      )!,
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

    final _this = (this as VoiceTheme);
    final _other = (other as VoiceTheme);

    return _other.visualizationTheme == _this.visualizationTheme &&
        _other.captionsTheme == _this.captionsTheme &&
        _other.controlsTheme == _this.controlsTheme;
  }

  @override
  int get hashCode {
    final _this = (this as VoiceTheme);

    return Object.hash(
      runtimeType,
      _this.visualizationTheme,
      _this.captionsTheme,
      _this.controlsTheme,
    );
  }
}
