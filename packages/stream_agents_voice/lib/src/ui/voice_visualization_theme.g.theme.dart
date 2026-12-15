// dart format width=80
// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_element

part of 'voice_visualization_theme.dart';

// **************************************************************************
// ThemeGenGenerator
// **************************************************************************

mixin _$VoiceVisualizationThemeData {
  bool get canMerge => true;

  static VoiceVisualizationThemeData? lerp(
    VoiceVisualizationThemeData? a,
    VoiceVisualizationThemeData? b,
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

    return VoiceVisualizationThemeData(
      colors: t < 0.5 ? a.colors : b.colors,
      listeningColors: t < 0.5 ? a.listeningColors : b.listeningColors,
    );
  }

  VoiceVisualizationThemeData copyWith({
    List<Color>? colors,
    List<Color>? listeningColors,
  }) {
    final _this = (this as VoiceVisualizationThemeData);

    return VoiceVisualizationThemeData(
      colors: colors ?? _this.colors,
      listeningColors: listeningColors ?? _this.listeningColors,
    );
  }

  VoiceVisualizationThemeData merge(VoiceVisualizationThemeData? other) {
    final _this = (this as VoiceVisualizationThemeData);

    if (other == null || identical(_this, other)) {
      return _this;
    }

    if (!other.canMerge) {
      return other;
    }

    return copyWith(
      colors: other.colors,
      listeningColors: other.listeningColors,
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

    final _this = (this as VoiceVisualizationThemeData);
    final _other = (other as VoiceVisualizationThemeData);

    return _other.colors == _this.colors &&
        _other.listeningColors == _this.listeningColors;
  }

  @override
  int get hashCode {
    final _this = (this as VoiceVisualizationThemeData);

    return Object.hash(runtimeType, _this.colors, _this.listeningColors);
  }
}
