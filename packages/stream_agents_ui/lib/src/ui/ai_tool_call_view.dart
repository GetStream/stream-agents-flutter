// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;
import 'ai_translations.dart';

/// Compact inline row displaying a single [AIToolCallPart] step inside an assistant message.
class AIToolCallView extends StatelessWidget {
  /// Creates an [AIToolCallView] for [call].
  const AIToolCallView({super.key, required this.call, this.onRetryAuthorization});

  /// The tool call step to display.
  final AIToolCallPart call;

  /// Optional callback invoked when the user taps "Try again" on an expired or failed connector
  /// sign-in.
  final ValueChanged<AIToolCallPart>? onRetryAuthorization;

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final durationText = !call.isDeclined && call.duration != null
        ? AITranslations.of(context).toolCallDuration(call.duration!, running: false)
        : null;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.backgroundSurfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: ToolCallRowContent(
          call: call,
          expandTitle: false,
          iconSize: 15,
          spacing: 8,
          durationWidget: durationText == null
              ? null
              : Text(
                  durationText,
                  style: TextStyle(
                    color: colors.textTertiary,
                    fontSize: 11,
                    fontFamily: 'monospace',
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
          onRetryAuthorization: onRetryAuthorization,
        ),
      ),
    );
  }
}

/// Shared row content used by both [AIToolCallView] and `ToolCallsPanel`.
@internal
class ToolCallRowContent extends StatelessWidget {
  /// Creates a [ToolCallRowContent].
  const ToolCallRowContent({
    super.key,
    required this.call,
    required this.expandTitle,
    this.iconSize = 16,
    this.spacing = 10,
    this.durationWidget,
    this.onRetryAuthorization,
  });

  /// The tool call to render.
  final AIToolCallPart call;

  /// Resolved [AITheme] tokens.

  /// Whether the title column expands to fill available horizontal space.
  final bool expandTitle;

  /// Size of the leading status indicator icon.
  final double iconSize;

  /// Horizontal spacing between elements in the row.
  final double spacing;

  /// Optional trailing duration widget.
  final Widget? durationWidget;

  /// Optional retry callback for failed or expired connector sign-ins.
  final ValueChanged<AIToolCallPart>? onRetryAuthorization;

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;

    final translations = AITranslations.of(context);
    final title = call.displayName.isEmpty ? translations.toolCall : call.displayName;
    final summary = call.isDeclined ? translations.cancelled : call.summaryText;

    final Widget indicator;
    final String status;
    if (call.isDeclined || call.status == AIToolCallStatus.cancelled) {
      status = translations.cancelled;
      indicator = Icon(Icons.block_rounded, size: iconSize, color: colors.textTertiary);
    } else if (call.status == AIToolCallStatus.completed) {
      status = translations.toolCompleted;
      indicator = Icon(Icons.check_rounded, size: iconSize, color: colors.accentSuccess);
    } else if (call.status == AIToolCallStatus.failed) {
      status = translations.toolFailed;
      indicator = Icon(Icons.close_rounded, size: iconSize, color: colors.accentError);
    } else if (call.status == AIToolCallStatus.awaitingApproval ||
        call.status == AIToolCallStatus.awaitingAuthorization) {
      status = call.status == AIToolCallStatus.awaitingApproval
          ? translations.toolAwaitingApproval
          : translations.toolAwaitingSignIn;
      indicator = Icon(Icons.pending_actions_rounded, size: iconSize, color: colors.accentWarning);
    } else {
      status = translations.toolRunning;
      indicator = SizedBox.square(
        dimension: iconSize - 2,
        child: CircularProgressIndicator(strokeWidth: 2, color: colors.accentPrimary),
      );
    }

    final textColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: expandTitle ? 2 : 1,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: colors.textPrimary, fontSize: 13, fontWeight: FontWeight.w500),
        ),
        if (summary != null)
          Text(
            summary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: !call.isDeclined && call.status == AIToolCallStatus.failed
                  ? colors.accentError
                  : colors.textSecondary,
              fontSize: 12,
            ),
          ),
      ],
    );

    final canRetry = (call.authorization?.canRetry ?? false) && onRetryAuthorization != null;

    return Row(
      mainAxisSize: expandTitle ? MainAxisSize.max : MainAxisSize.min,
      spacing: spacing,
      children: [
        SizedBox.square(
          dimension: iconSize + 2,
          child: Center(
            child: Semantics(
              label: status,
              child: ExcludeSemantics(child: indicator),
            ),
          ),
        ),
        if (expandTitle) Expanded(child: textColumn) else Flexible(child: textColumn),
        if (canRetry)
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: colors.accentPrimary,
              textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            onPressed: () => onRetryAuthorization!(call),
            child: Text(AITranslations.of(context).tryAgain),
          ),
        ?durationWidget,
      ],
    );
  }
}
