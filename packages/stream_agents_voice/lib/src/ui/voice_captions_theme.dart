import 'package:flutter/widgets.dart';
import 'package:theme_extensions_builder_annotation/theme_extensions_builder_annotation.dart';

import 'voice_theme.dart';

part 'voice_captions_theme.g.theme.dart';

/// Overrides the [VoiceCaptions] theme for the widgets below it.
///
/// What it sets is laid over [VoiceTheme.captionsTheme].
///
/// A [VoiceCaptionsTheme] below another one replaces it rather than adding to it. To keep what the
/// outer one set, build `data` from `VoiceCaptionsTheme.of(context).merge(...)`.
class VoiceCaptionsTheme extends InheritedTheme {
  /// Creates a [VoiceCaptionsTheme].
  const VoiceCaptionsTheme({super.key, required this.data, required super.child});

  /// The voice captions theme for the widgets below.
  final VoiceCaptionsThemeData data;

  /// Returns [VoiceTheme.captionsTheme] with the nearest [VoiceCaptionsTheme]'s fields laid over it.
  static VoiceCaptionsThemeData of(BuildContext context) {
    final local = context.dependOnInheritedWidgetOfExactType<VoiceCaptionsTheme>();
    return VoiceTheme.of(context).captionsTheme.merge(local?.data);
  }

  @override
  Widget wrap(BuildContext context, Widget child) => VoiceCaptionsTheme(data: data, child: child);

  @override
  bool updateShouldNotify(VoiceCaptionsTheme oldWidget) => data != oldWidget.data;
}

/// Colors and text styles of [VoiceCaptions], set through [VoiceTheme.captionsTheme] or a
/// [VoiceCaptionsTheme].
///
/// Every field is optional. One left `null` takes the Stream design token it defaults to, from the
/// ambient `StreamTheme`.
@themeGen
@immutable
class VoiceCaptionsThemeData with _$VoiceCaptionsThemeData {
  /// Creates a [VoiceCaptionsThemeData].
  const VoiceCaptionsThemeData({this.backgroundColor, this.textStyle, this.speakerStyle});

  /// Fill behind the captions. Defaults to `backgroundOverlayDarkStrong`, which is dark in both
  /// light and dark mode.
  final Color? backgroundColor;

  /// The words being said. Laid over `captionDefault` in white.
  final TextStyle? textStyle;

  /// Who is speaking, above the words. Laid over `metadataEmphasis` in white at 70%.
  final TextStyle? speakerStyle;

  /// Linearly interpolates between two voice captions themes.
  static VoiceCaptionsThemeData? lerp(
    VoiceCaptionsThemeData? a,
    VoiceCaptionsThemeData? b,
    double t,
  ) => _$VoiceCaptionsThemeData.lerp(a, b, t);
}
