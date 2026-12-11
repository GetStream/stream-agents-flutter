import 'package:flutter/widgets.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart' show StreamThemeExtension;
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

import 'voice_theme.dart';

part 'voice_visualization_theme.g.theme.dart';

/// Overrides the [VoiceGlow], [VoiceWave] and [VoiceIndicator] theme for the widgets below it.
///
/// What it sets is laid over [VoiceTheme.visualizationTheme].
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
  /// person speaks ([listening]), [VoiceVisualizationThemeData.colors] otherwise, or their
  /// defaults when they are unset or empty.
  static List<Color> paletteOf(BuildContext context, {bool listening = false}) {
    final theme = of(context);
    final colors = context.streamColorScheme;
    return switch (listening ? theme.listeningColors : theme.colors) {
      final palette? when palette.isNotEmpty => palette,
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

/// Palettes of the voice visualizations, [VoiceGlow] and [VoiceWave], set through
/// [VoiceTheme.visualizationTheme] or a [VoiceVisualizationTheme].
///
/// Every field is optional. One left `null` takes the Stream design token it defaults to, from the
/// ambient `StreamTheme`.
@themeGen
@immutable
class VoiceVisualizationThemeData with _$VoiceVisualizationThemeData {
  /// Creates a [VoiceVisualizationThemeData].
  const VoiceVisualizationThemeData({this.colors, this.listeningColors});

  /// One to five colors the visualization takes while the agent is idle, listening, thinking or
  /// speaking. Defaults to `[accentPrimary]`; an empty list does too. Colors past the fifth are
  /// ignored.
  final List<Color>? colors;

  /// One to five colors the visualization takes while the person speaks. Defaults to
  /// `[accentError, accentWarning]`; an empty list does too.
  final List<Color>? listeningColors;

  /// Linearly interpolates between two voice visualization themes.
  static VoiceVisualizationThemeData? lerp(
    VoiceVisualizationThemeData? a,
    VoiceVisualizationThemeData? b,
    double t,
  ) => _$VoiceVisualizationThemeData.lerp(a, b, t);
}
