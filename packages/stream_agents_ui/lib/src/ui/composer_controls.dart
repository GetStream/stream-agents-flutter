// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart' show internal;
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;

import 'ai_translations.dart';

/// The composer's send button, which turns into a stop button while the agent replies.
///
/// Stop while [isGenerating], send when [canSend], a disabled send while [isWaiting], and nothing
/// otherwise.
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
    this.isWaiting = false,
  });

  final bool isGenerating;
  final bool canSend;
  final Color color;
  final Color foregroundColor;
  final VoidCallback onSend;
  final VoidCallback onStop;
  final bool isWaiting;

  @override
  Widget build(BuildContext context) {
    final waiting = isWaiting && !isGenerating;
    if (!isGenerating && !canSend && !waiting) return const SizedBox.shrink();
    final colors = context.streamColorScheme;
    final label = isGenerating
        ? AITranslations.of(context).stopGenerating
        : AITranslations.of(context).sendMessage;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(0, 6, 6, 6),
      child: Semantics(
        button: true,
        label: label,
        child: Tooltip(
          message: label,
          excludeFromSemantics: true,
          child: Material(
            color: waiting ? colors.backgroundDisabled : color,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: waiting ? null : (isGenerating ? onStop : onSend),
              child: SizedBox.square(
                dimension: 36,
                child: Center(
                  child: Icon(
                    isGenerating
                        ? context.streamIcons.recordingStopFill
                        : context.streamIcons.arrowUp,
                    size: 20,
                    color: waiting ? colors.textDisabled : foregroundColor,
                  ),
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
  const SelectedOptionChip({
    super.key,
    required this.option,
    required this.backgroundColor,
    required this.textStyle,
    required this.onClear,
  });

  final ChatOption option;
  final Color backgroundColor;
  final TextStyle textStyle;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final foreground = textStyle.color;
    return DecoratedBox(
      decoration: ShapeDecoration(color: backgroundColor, shape: const StadiumBorder()),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            if (option.icon case final icon?) Icon(icon, size: 14, color: foreground),
            Text(option.shortTitle, style: textStyle),
            GestureDetector(
              onTap: onClear,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(context.streamIcons.xmarkSmall, size: 14, color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
