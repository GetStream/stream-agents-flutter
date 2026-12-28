// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// One of the round buttons of [VoiceControls].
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

  /// The button's only content.
  final IconData icon;

  /// What the button does, as its tooltip and its accessibility label.
  final String tooltip;

  /// Fill of the button.
  final Color backgroundColor;

  /// Color of [icon].
  final Color foregroundColor;

  /// Called when the button is tapped.
  final VoidCallback onPressed;

  /// Whether what the button turns on, such as the camera, is on.
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: tooltip,
      child: Material(
        color: backgroundColor,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: IconButton(
          tooltip: tooltip,
          iconSize: 26,
          padding: const EdgeInsets.all(14),
          color: foregroundColor,
          icon: Icon(icon),
          onPressed: onPressed,
        ),
      ),
    );
  }
}
