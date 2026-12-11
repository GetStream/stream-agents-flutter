// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart' show internal;
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart' show StreamIconData;

import 'ai_theme.dart';

/// The composer's send button, which turns into a stop button while the agent replies.
///
/// Like the iOS and Android composers, it shows only when it does something: send once there is
/// text or a photo, stop while the agent replies, and nothing otherwise.
@internal
class ComposerActionButton extends StatelessWidget {
  const ComposerActionButton({
    super.key,
    required this.isGenerating,
    required this.canSend,
    required this.sendColor,
    required this.stopColor,
    required this.foregroundColor,
    required this.onSend,
    required this.onStop,
  });

  final bool isGenerating;
  final bool canSend;
  final Color sendColor;
  final Color stopColor;
  final Color foregroundColor;
  final VoidCallback onSend;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    if (!isGenerating && !canSend) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 5, 5),
      child: Semantics(
        button: true,
        label: isGenerating ? 'Stop generating' : 'Send message',
        child: Material(
          color: isGenerating ? stopColor : sendColor,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: isGenerating ? onStop : onSend,
            child: SizedBox.square(
              dimension: 36,
              child: Center(
                child: Icon(
                  isGenerating ? StreamIconData.recordingStopFill : StreamIconData.arrowUp,
                  size: 20,
                  color: foregroundColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The chip for the selected chat option above the composer's text, with a clear button.
@internal
class SelectedOptionChip extends StatelessWidget {
  const SelectedOptionChip({super.key, required this.option, required this.onClear});

  final ChatOption option;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final aiTheme = AITheme.of(context);
    final primary = aiTheme.primaryColor ?? Theme.of(context).colorScheme.primary;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            if (option.icon case final icon?) Icon(icon, size: 14, color: primary),
            Text(
              option.text,
              style: TextStyle(color: primary, fontSize: 12, fontWeight: FontWeight.w500),
            ),
            GestureDetector(
              onTap: onClear,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(Icons.close_rounded, size: 14, color: primary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
