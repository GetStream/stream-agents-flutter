import 'package:flutter/widgets.dart';

/// Styles of the voice widgets' texts.
extension VoiceTextStyle on TextStyle {
  /// This style in [color], without the letter spacing a text otherwise takes from the Material
  /// theme around it. One the style sets itself stays.
  TextStyle inColor(Color color) => copyWith(color: color, letterSpacing: letterSpacing ?? 0);
}
