// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

import 'voice_captions_theme.dart';
import 'voice_controls_theme.dart';
import 'voice_visualization_theme.dart';

part 'voice_theme.g.theme.dart';

/// The voice widgets' own styles, as a Material [ThemeExtension].
///
/// Colors, text and spacing come from the Stream design tokens: the `StreamTheme` the app
/// registers on its [ThemeData], or its defaults for the app's brightness. [VoiceTheme] only holds
/// what an app sets for a voice component on top of those tokens, so one theme serves light and
/// dark.
///
/// ```dart
/// MaterialApp(
///   theme: ThemeData(
///     extensions: [
///       StreamTheme.light(),
///       const VoiceTheme(
///         visualizationTheme: VoiceVisualizationThemeData(colors: [Colors.teal]),
///       ),
///     ],
///   ),
/// )
/// ```
@immutable
@ThemeExtensions(buildContextExtension: false)
class VoiceTheme extends ThemeExtension<VoiceTheme> with _$VoiceTheme {
  /// Creates a [VoiceTheme].
  const VoiceTheme({
    this.visualizationTheme = const VoiceVisualizationThemeData(),
    this.captionsTheme = const VoiceCaptionsThemeData(),
    this.controlsTheme = const VoiceControlsThemeData(),
  });

  /// Palettes of [VoiceGlow] and [VoiceWave].
  final VoiceVisualizationThemeData visualizationTheme;

  /// Colors and text styles of [VoiceCaptions].
  final VoiceCaptionsThemeData captionsTheme;

  /// Colors and spacing of [VoiceControls], and colors of [VoiceCallBar]'s buttons.
  final VoiceControlsThemeData controlsTheme;

  /// Returns the [VoiceTheme] registered on the nearest [Theme], or an empty one, whose every
  /// component falls back to the Stream design tokens.
  static VoiceTheme of(BuildContext context) =>
      Theme.of(context).extension<VoiceTheme>() ?? const VoiceTheme();
}
