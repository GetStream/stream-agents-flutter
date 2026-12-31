// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart' show StreamThemeExtension;

/// One of the round buttons of [VoiceControls], grayed out while it has no [onPressed].
class VoiceControlButton extends StatelessWidget {
  /// Creates a [VoiceControlButton].
  const VoiceControlButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onPressed,
    this.isSelected = false,
  });

  /// Width and height of the button.
  static const double size = 64;

  /// The button's only content.
  final IconData icon;

  /// What the button does, as its tooltip and its accessibility label.
  final String tooltip;

  /// Fill of the button.
  final Color backgroundColor;

  /// Color of [icon].
  final Color foregroundColor;

  /// Called when the button is tapped, or null while it does nothing yet.
  final VoidCallback? onPressed;

  /// Whether what the button turns on, such as the camera, is on.
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final isEnabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: isEnabled,
      selected: isSelected,
      label: tooltip,
      child: Material(
        color: isEnabled ? backgroundColor : colors.backgroundDisabled,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: IconButton(
          tooltip: tooltip,
          iconSize: 32,
          constraints: const BoxConstraints.tightFor(width: size, height: size),
          color: foregroundColor,
          disabledColor: colors.textDisabled,
          icon: Icon(icon),
          onPressed: onPressed,
        ),
      ),
    );
  }
}
