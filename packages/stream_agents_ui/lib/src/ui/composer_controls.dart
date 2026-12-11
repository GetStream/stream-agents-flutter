// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart' show internal;
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;

import 'ai_translations.dart';

/// The composer's send button, which turns into a plain stop button while the agent replies.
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
    final bg = isGenerating
        ? Colors.transparent
        : canSend
        ? sendColor
        : sendColor.withValues(alpha: 0.28);
    final fg = isGenerating
        ? stopColor
        : canSend
        ? foregroundColor
        : foregroundColor.withValues(alpha: 0.65);

    return Semantics(
      button: true,
      label: isGenerating
          ? AITranslations.of(context).stopGenerating
          : AITranslations.of(context).sendMessage,
      child: Material(
        color: bg,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: isGenerating
              ? onStop
              : canSend
              ? onSend
              : null,
          child: SizedBox.square(
            dimension: 36,
            child: Center(
              child: Icon(
                isGenerating ? Icons.stop_circle_outlined : Icons.arrow_upward_rounded,
                size: 20,
                color: fg,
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
