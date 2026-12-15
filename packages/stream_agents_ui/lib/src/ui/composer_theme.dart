import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Colors of the text field and buttons of [MessageComposer], set through [AITheme.composerTheme].
///
/// Every field is optional. One left `null` takes the Stream design token the Agent SDK design
/// uses for it, from the ambient `StreamTheme`, so it follows the app's brightness and brand. The
/// `+` button's fill and the dictation icon while listening always take their tokens: set those
/// through the `StreamTheme`.
///
/// [MessageComposer.fillColor] and [MessageComposer.borderColor] win over [backgroundColor] and
/// [borderColor].
@immutable
class ComposerThemeData with Diagnosticable {
  /// Creates a [ComposerThemeData].
  const ComposerThemeData({
    this.backgroundColor,
    this.borderColor,
    this.iconColor,
    this.sendButtonBackgroundColor,
    this.sendButtonIconColor,
  });

  /// Fill of the text field. Defaults to `backgroundElevation1`.
  final Color? backgroundColor;

  /// Edge of the text field and of the `+` button. Defaults to `borderDefault`.
  final Color? borderColor;

  /// The `+` and dictation buttons. Defaults to `textPrimary`.
  final Color? iconColor;

  /// Fill of the send button, and of the stop button it turns into while the agent replies.
  /// Defaults to `accentPrimary`.
  final Color? sendButtonBackgroundColor;

  /// Icon of the send and stop buttons. Defaults to `textOnAccent`, or to black or white,
  /// whichever reads on [sendButtonBackgroundColor] when that is set.
  final Color? sendButtonIconColor;

  /// Returns a copy with the given fields replaced.
  ComposerThemeData copyWith({
    Color? backgroundColor,
    Color? borderColor,
    Color? iconColor,
    Color? sendButtonBackgroundColor,
    Color? sendButtonIconColor,
  }) => ComposerThemeData(
    backgroundColor: backgroundColor ?? this.backgroundColor,
    borderColor: borderColor ?? this.borderColor,
    iconColor: iconColor ?? this.iconColor,
    sendButtonBackgroundColor: sendButtonBackgroundColor ?? this.sendButtonBackgroundColor,
    sendButtonIconColor: sendButtonIconColor ?? this.sendButtonIconColor,
  );

  /// Returns this theme with the fields [other] sets laid over it.
  ComposerThemeData merge(ComposerThemeData? other) {
    if (other == null) return this;
    return copyWith(
      backgroundColor: other.backgroundColor,
      borderColor: other.borderColor,
      iconColor: other.iconColor,
      sendButtonBackgroundColor: other.sendButtonBackgroundColor,
      sendButtonIconColor: other.sendButtonIconColor,
    );
  }

  /// Linearly interpolates between two composer themes.
  static ComposerThemeData lerp(ComposerThemeData? a, ComposerThemeData? b, double t) {
    if (identical(a, b) && a != null) return a;
    return ComposerThemeData(
      backgroundColor: Color.lerp(a?.backgroundColor, b?.backgroundColor, t),
      borderColor: Color.lerp(a?.borderColor, b?.borderColor, t),
      iconColor: Color.lerp(a?.iconColor, b?.iconColor, t),
      sendButtonBackgroundColor: Color.lerp(
        a?.sendButtonBackgroundColor,
        b?.sendButtonBackgroundColor,
        t,
      ),
      sendButtonIconColor: Color.lerp(a?.sendButtonIconColor, b?.sendButtonIconColor, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ComposerThemeData &&
          other.backgroundColor == backgroundColor &&
          other.borderColor == borderColor &&
          other.iconColor == iconColor &&
          other.sendButtonBackgroundColor == sendButtonBackgroundColor &&
          other.sendButtonIconColor == sendButtonIconColor;

  @override
  int get hashCode => Object.hash(
    backgroundColor,
    borderColor,
    iconColor,
    sendButtonBackgroundColor,
    sendButtonIconColor,
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ColorProperty('backgroundColor', backgroundColor, defaultValue: null))
      ..add(ColorProperty('borderColor', borderColor, defaultValue: null))
      ..add(ColorProperty('iconColor', iconColor, defaultValue: null))
      ..add(
        ColorProperty('sendButtonBackgroundColor', sendButtonBackgroundColor, defaultValue: null),
      )
      ..add(ColorProperty('sendButtonIconColor', sendButtonIconColor, defaultValue: null));
  }
}
