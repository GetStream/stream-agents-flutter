// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart'
    show StreamColorScheme, StreamTextTheme, StreamThemeExtension, StreamTypography;

import 'tool_call_theme.dart';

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
    final spacing = context.streamSpacing;
    final durationText = !call.isDeclined && call.duration != null
        ? formatToolCallDuration(call.duration!)
        : null;

    return DecoratedBox(
      decoration: ToolCallDefaults(context).containerDecoration,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: spacing.sm, vertical: spacing.xs),
        child: ToolCallRowContent(
          call: call,
          expandTitle: false,
          iconSize: 15,
          spacing: spacing.xs,
          durationWidget: durationText == null
              ? null
              : Text(durationText, style: ToolCallDefaults.durationStyleOf(context)),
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
    final theme = ToolCallTheme.of(context);
    final defaults = ToolCallDefaults(context);
    final icons = context.streamIcons;
    final accent = theme.accentColor ?? defaults.accentColor;
    final success = theme.successColor ?? defaults.successColor;
    final failure = theme.failureColor ?? defaults.failureColor;
    final titleStyle = defaults.titleStyle.merge(theme.titleStyle);
    final detailStyle = defaults.detailStyle.merge(theme.detailStyle);
    final detailColor = detailStyle.color ?? defaults.detailStyle.color!;

    final title = call.displayName.isEmpty ? 'Tool call' : call.displayName;
    final summary = call.isDeclined ? 'Declined' : call.summaryText;

    final Widget indicator;
    if (call.isDeclined || call.status == AIToolCallStatus.cancelled) {
      indicator = Icon(icons.noSign, size: iconSize, color: detailColor);
    } else if (call.status == AIToolCallStatus.completed) {
      indicator = Icon(icons.checkmark, size: iconSize, color: success);
    } else if (call.status == AIToolCallStatus.failed) {
      indicator = Icon(icons.exclamationCircle, size: iconSize, color: failure);
    } else if (call.status == AIToolCallStatus.awaitingApproval ||
        call.status == AIToolCallStatus.awaitingAuthorization) {
      indicator = Icon(icons.clock, size: iconSize, color: accent);
    } else {
      indicator = SizedBox.square(
        dimension: iconSize - 2,
        child: CircularProgressIndicator(strokeWidth: 2, color: accent),
      );
    }

    final textColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: expandTitle ? 2 : 1,
      children: [
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: titleStyle),
        if (summary != null)
          Text(
            summary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: !call.isDeclined && call.status == AIToolCallStatus.failed
                ? detailStyle.copyWith(color: failure)
                : detailStyle,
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
          child: Center(child: indicator),
        ),
        if (expandTitle) Expanded(child: textColumn) else Flexible(child: textColumn),
        if (canRetry)
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: accent,
              textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            onPressed: () => onRetryAuthorization!(call),
            child: const Text('Try again'),
          ),
        ?durationWidget,
      ],
    );
  }
}

/// Defaults of the agent's tool calls, shared by [AIToolCallView] and `ToolCallsPanel`.
@internal
class ToolCallDefaults extends ToolCallThemeData {
  ToolCallDefaults(this._context)
    : _colors = _context.streamColorScheme,
      _textTheme = _context.streamTextTheme,
      _typography = _context.streamTypography;

  final BuildContext _context;
  final StreamColorScheme _colors;
  final StreamTextTheme _textTheme;
  final StreamTypography _typography;

  /// The duration of a call, as a monospaced, tabular detail.
  static TextStyle durationStyleOf(BuildContext context) => ToolCallDefaults(context).detailStyle
      .merge(ToolCallTheme.of(context).detailStyle)
      .copyWith(fontFamily: 'monospace', fontFeatures: const [FontFeature.tabularFigures()]);

  /// The raised surface the calls sit on.
  BoxDecoration get containerDecoration => BoxDecoration(
    color: _colors.backgroundElevation1,
    borderRadius: BorderRadius.all(_context.streamRadius.lg),
    border: Border.all(color: _colors.borderSubtle),
    boxShadow: _context.streamBoxShadow.elevation1,
  );

  @override
  TextStyle get titleStyle => _textTheme.captionDefault.copyWith(color: _colors.textPrimary);

  @override
  TextStyle get detailStyle =>
      TextStyle(fontSize: _typography.fontSize.xxs, color: _colors.textSecondary);

  @override
  Color get accentColor => _colors.accentPrimary;

  @override
  Color get successColor => _colors.accentSuccess;

  @override
  Color get failureColor => _colors.accentError;
}
