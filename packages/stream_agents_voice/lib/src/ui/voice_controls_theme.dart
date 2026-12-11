import 'package:flutter/widgets.dart';
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

import 'voice_theme.dart';

part 'voice_controls_theme.g.theme.dart';

/// Overrides the [VoiceControls] theme for the widgets below it.
///
/// What it sets is laid over [VoiceTheme.controlsTheme].
///
/// A [VoiceControlsTheme] below another one replaces it rather than adding to it. To keep what the
/// outer one set, build `data` from `VoiceControlsTheme.of(context).merge(...)`.
class VoiceControlsTheme extends InheritedTheme {
  /// Creates a [VoiceControlsTheme].
  const VoiceControlsTheme({super.key, required this.data, required super.child});

  /// The voice controls theme for the widgets below.
  final VoiceControlsThemeData data;

  /// Returns [VoiceTheme.controlsTheme] with the nearest [VoiceControlsTheme]'s fields laid over it.
  static VoiceControlsThemeData of(BuildContext context) {
    final local = context.dependOnInheritedWidgetOfExactType<VoiceControlsTheme>();
    return VoiceTheme.of(context).controlsTheme.merge(local?.data);
  }

  @override
  Widget wrap(BuildContext context, Widget child) => VoiceControlsTheme(data: data, child: child);

  @override
  bool updateShouldNotify(VoiceControlsTheme oldWidget) => data != oldWidget.data;
}

/// Colors and spacing of the call's buttons, [VoiceControls], set through
/// [VoiceTheme.controlsTheme] or a [VoiceControlsTheme].
///
/// Every field is optional. One left `null` takes the Stream design token it defaults to, from the
/// ambient `StreamTheme`.
@themeGen
@immutable
class VoiceControlsThemeData with _$VoiceControlsThemeData {
  /// Creates a [VoiceControlsThemeData].
  const VoiceControlsThemeData({
    this.backgroundColor,
    this.foregroundColor,
    this.activeBackgroundColor,
    this.activeForegroundColor,
    this.endCallBackgroundColor,
    this.endCallForegroundColor,
    this.spacing,
  });

  /// Fill of a button that is off. Defaults to `backgroundSurface`.
  final Color? backgroundColor;

  /// Icon of a button that is off. Defaults to `textPrimary`.
  final Color? foregroundColor;

  /// Fill of a button that is on, such as the camera, and of the button that starts voice.
  /// Defaults to `accentPrimary`.
  final Color? activeBackgroundColor;

  /// Icon and label on [activeBackgroundColor]. Defaults to `textOnAccent`, or to black or
  /// white, whichever reads on an [activeBackgroundColor] of the app's own.
  final Color? activeForegroundColor;

  /// Fill of the button that ends the call, and of the microphone while it is muted. Defaults
  /// to `accentError`.
  final Color? endCallBackgroundColor;

  /// Icon on [endCallBackgroundColor]. Defaults to `textOnAccent`, or to black or white,
  /// whichever reads on an [endCallBackgroundColor] of the app's own.
  final Color? endCallForegroundColor;

  /// Space between the buttons. Defaults to `spacingXl`, 24.
  final double? spacing;

  /// Linearly interpolates between two voice controls themes.
  static VoiceControlsThemeData? lerp(
    VoiceControlsThemeData? a,
    VoiceControlsThemeData? b,
    double t,
  ) => _$VoiceControlsThemeData.lerp(a, b, t);
}
