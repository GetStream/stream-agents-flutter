// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart' show internal;
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart' show StreamIconData, StreamThemeExtension;

import 'ai_translations.dart';

/// The composer's send button, which turns into a stop button while the agent replies.
///
/// It shows only when it does something: send once there is text or a photo, stop while the agent
/// replies, and nothing otherwise.
@internal
class ComposerActionButton extends StatelessWidget {
  const ComposerActionButton({
    super.key,
    required this.isGenerating,
    required this.canSend,
    required this.color,
    required this.foregroundColor,
    required this.onSend,
    required this.onStop,
  });

  final bool isGenerating;
  final bool canSend;
  final Color color;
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
        label: isGenerating
            ? AITranslations.of(context).stopGenerating
            : AITranslations.of(context).sendMessage,
        child: Material(
          color: color,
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
    final colors = context.streamColorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.accentPrimary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            if (option.icon case final icon?) Icon(icon, size: 14, color: colors.accentPrimary),
            Text(
              option.text,
              style: TextStyle(
                color: colors.accentPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            GestureDetector(
              onTap: onClear,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(Icons.close_rounded, size: 14, color: colors.accentPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
