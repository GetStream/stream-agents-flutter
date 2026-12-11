import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart' show StreamThemeExtension;
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

import 'voice_theme.dart';
import 'voice_visualization_driver.dart' show kVoiceMaxColors;

part 'voice_visualization_theme.g.theme.dart';

/// Overrides the [VoiceGlow], [VoiceWave] and [VoiceIndicator] theme for the widgets below it.
///
/// What it sets is laid over [VoiceTheme.visualizationTheme].
///
/// A [VoiceVisualizationTheme] below another one replaces it rather than adding to it. To keep what
/// the outer one set, build `data` from `VoiceVisualizationTheme.of(context).merge(...)`.
class VoiceVisualizationTheme extends InheritedTheme {
  /// Creates a [VoiceVisualizationTheme].
  const VoiceVisualizationTheme({super.key, required this.data, required super.child});

  /// The voice visualization theme for the widgets below.
  final VoiceVisualizationThemeData data;

  /// Returns [VoiceTheme.visualizationTheme] with the nearest [VoiceVisualizationTheme]'s fields laid over it.
  static VoiceVisualizationThemeData of(BuildContext context) {
    final local = context.dependOnInheritedWidgetOfExactType<VoiceVisualizationTheme>();
    return VoiceTheme.of(context).visualizationTheme.merge(local?.data);
  }

  /// The palette a visualization takes: [VoiceVisualizationThemeData.listeningColors] while the
  /// agent listens ([listening]), [VoiceVisualizationThemeData.colors] otherwise, or their
  /// defaults when they are unset or empty. Colors past the fifth are left out.
  static List<Color> paletteOf(BuildContext context, {bool listening = false}) {
    final theme = of(context);
    final colors = context.streamColorScheme;
    return switch (listening ? theme.listeningColors : theme.colors) {
      final palette? when palette.isNotEmpty => palette.take(kVoiceMaxColors).toList(),
      _ when listening => [colors.accentError, colors.accentWarning],
      _ => [colors.accentPrimary],
    };
  }

  @override
  Widget wrap(BuildContext context, Widget child) =>
      VoiceVisualizationTheme(data: data, child: child);

  @override
  bool updateShouldNotify(VoiceVisualizationTheme oldWidget) => data != oldWidget.data;
}

/// Palettes of the voice visualizations, [VoiceGlow], [VoiceWave] and [VoiceIndicator], set through
/// [VoiceTheme.visualizationTheme] or a [VoiceVisualizationTheme].
///
/// Every field is optional. One left `null` takes the Stream design token it defaults to, from the
/// ambient `StreamTheme`.
@themeGen
@immutable
class VoiceVisualizationThemeData with _$VoiceVisualizationThemeData {
  /// Creates a [VoiceVisualizationThemeData].
  const VoiceVisualizationThemeData({this.colors, this.listeningColors});

  /// One to five colors the visualization takes, except that [VoiceIndicator] and [VoiceView] take
  /// [listeningColors] while the agent listens. Defaults to `[accentPrimary]`; an empty list does
  /// too. Colors past the fifth are ignored.
  final List<Color>? colors;

  /// One to five colors [VoiceIndicator] and [VoiceView] take while the agent listens
  /// ([VoiceAgentState.listening]); a bare [VoiceGlow] or [VoiceWave] always takes [colors]. Defaults to `[accentError, accentWarning]`;
  /// an empty list does too. Colors past the fifth are ignored.
  final List<Color>? listeningColors;

  /// Linearly interpolates between two voice visualization themes, color by color when both
  /// palettes are as long.
  static VoiceVisualizationThemeData? lerp(
    VoiceVisualizationThemeData? a,
    VoiceVisualizationThemeData? b,
    double t,
  ) {
    if (identical(a, b)) return a;
    return VoiceVisualizationThemeData(
      colors: _lerpPalette(a?.colors, b?.colors, t),
      listeningColors: _lerpPalette(a?.listeningColors, b?.listeningColors, t),
    );
  }

  // The generated == compares lists by identity, so two themes built with the same colors would
  // differ and rebuild their dependents.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VoiceVisualizationThemeData &&
          listEquals(other.colors, colors) &&
          listEquals(other.listeningColors, listeningColors);

  @override
  int get hashCode => Object.hash(
    colors == null ? null : Object.hashAll(colors!),
    listeningColors == null ? null : Object.hashAll(listeningColors!),
  );
}

List<Color>? _lerpPalette(List<Color>? a, List<Color>? b, double t) {
  if (a == null || b == null || a.length != b.length) return t < 0.5 ? a : b;
  return [for (var i = 0; i < a.length; i++) Color.lerp(a[i], b[i], t)!];
}
