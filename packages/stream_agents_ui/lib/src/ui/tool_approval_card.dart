// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart' show internal;
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart'
    show
        StreamButton,
        StreamButtonSize,
        StreamButtonStyle,
        StreamButtonThemeStyle,
        StreamButtonType,
        StreamColorScheme,
        StreamTextTheme,
        StreamThemeExtension;

import 'ai_translations.dart';
import 'contrast.dart';
import 'raised_surface.dart';
import 'tool_approval_theme.dart';

/// Interactive card asking the user to allow or decline a pending tool call.
///
/// Can be driven either from an inline message part's [AIToolApproval] payload via
/// [ToolApprovalCard.new] or directly from a live session [ToolApprovalRequest] via
/// [ToolApprovalCard.fromRequest] (renders [SizedBox.shrink] when `request` is `null`).
class ToolApprovalCard extends StatelessWidget {
  /// Creates an [ToolApprovalCard] from an [AIToolApproval] payload.
  const ToolApprovalCard({
    super.key,
    required this.approval,
    this.toolName,
    this.state = const AIToolApprovalIdle(),
    this.onAnswer,
    this.onApprove,
    this.onDecline,
  }) : request = null,
       _onApproveRequest = null,
       _onDeclineRequest = null;

  /// Creates an [ToolApprovalCard] driven directly by a [ToolApprovalRequest].
  const ToolApprovalCard.fromRequest({
    super.key,
    required this.request,
    this.state = const AIToolApprovalIdle(),
    ValueChanged<ToolApprovalRequest>? onApprove,
    ValueChanged<ToolApprovalRequest>? onDecline,
  }) : approval = null,
       toolName = null,
       onAnswer = null,
       onApprove = null,
       onDecline = null,
       _onApproveRequest = onApprove,
       _onDeclineRequest = onDecline;

  /// Approval payload when constructed directly.
  final AIToolApproval? approval;

  /// The tool's name, shown as the title when [AIToolApproval.title] is omitted. Without either,
  /// the title is [AITranslations.approveAction].
  ///
  /// [ToolApprovalCard.fromRequest] names the tool by its call instead.
  final String? toolName;

  /// Live [ToolApprovalRequest] when constructed via [ToolApprovalCard.fromRequest].
  final ToolApprovalRequest? request;

  /// Current submission state of the card (idle, sending, sent, or failed).
  final AIToolApprovalState state;

  /// Optional combined decision callback.
  final ValueChanged<AIToolApprovalDecision>? onAnswer;

  /// Optional approve callback when constructed directly.
  final VoidCallback? onApprove;

  /// Optional decline callback when constructed directly.
  final VoidCallback? onDecline;

  final ValueChanged<ToolApprovalRequest>? _onApproveRequest;
  final ValueChanged<ToolApprovalRequest>? _onDeclineRequest;

  @override
  Widget build(BuildContext context) {
    final AIToolApproval data;
    final String? name;
    final VoidCallback handleApprove;
    final VoidCallback handleDecline;

    if (approval case final direct?) {
      data = direct;
      name = toolName?.trim();
      handleApprove = () {
        onApprove?.call();
        onAnswer?.call(AIToolApprovalDecision.allowed);
      };
      handleDecline = () {
        onDecline?.call();
        onAnswer?.call(AIToolApprovalDecision.declined);
      };
    } else if (request case final activeRequest?) {
      data = AIToolApproval(
        title: activeRequest.approval.title,
        message: activeRequest.approval.message,
        reason: activeRequest.reason.isEmpty ? null : activeRequest.reason,
        allowTitle: activeRequest.approval.allowTitle,
        declineTitle: activeRequest.approval.declineTitle,
      );
      name = AITranslations.of(context).toolName(activeRequest.call.name).trim();
      handleApprove = () => _onApproveRequest?.call(activeRequest);
      handleDecline = () => _onDeclineRequest?.call(activeRequest);
    } else {
      return const SizedBox.shrink();
    }

    final colors = context.streamColorScheme;
    final theme = ToolApprovalTheme.of(context);
    final defaults = ToolApprovalDefaults(context);

    final translations = AITranslations.of(context);
    final title = (data.title != null && data.title!.trim().isNotEmpty)
        ? data.title!.trim()
        : (name != null && name.isNotEmpty)
        ? name
        : translations.approveAction;
    final allowLabel = (data.allowTitle != null && data.allowTitle!.trim().isNotEmpty)
        ? data.allowTitle!.trim()
        : translations.allow;
    final declineLabel = (data.declineTitle != null && data.declineTitle!.trim().isNotEmpty)
        ? data.declineTitle!.trim()
        : translations.decline;

    final isSending = state is AIToolApprovalSending;
    final isSent = state is AIToolApprovalSent || data.isAnswered;
    final sendingDecision = state is AIToolApprovalSending
        ? (state as AIToolApprovalSending).decision
        : null;
    final failed = state is AIToolApprovalFailed ? state as AIToolApprovalFailed : null;

    return Semantics(
      container: true,
      liveRegion: true,
      child: ToolApprovalSurface(
        child: Padding(
          padding: EdgeInsets.all(context.streamSpacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: context.streamSpacing.xs,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Icon(
                    context.streamIcons.shield,
                    size: 18,
                    color: theme.accentColor ?? defaults.accentColor,
                  ),
                  Expanded(child: Text(title, style: defaults.titleStyle.merge(theme.titleStyle))),
                ],
              ),
              if (data.message case final msg? when msg.trim().isNotEmpty)
                Text(msg.trim(), style: defaults.messageStyle.merge(theme.messageStyle)),
              if (data.reason case final reason? when reason.trim().isNotEmpty)
                Text(
                  reason.trim(),
                  style: context.streamTextTheme.metadataDefault.copyWith(
                    color: colors.textTertiary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              if (failed != null)
                Text(
                  translations.approvalNotSent,
                  style: defaults.failureStyle.merge(theme.failureStyle),
                ),
              if (isSent)
                Text(
                  (data.isDeclined ||
                          (state is AIToolApprovalSent &&
                              (state as AIToolApprovalSent).decision ==
                                  AIToolApprovalDecision.declined))
                      ? translations.declined
                      : translations.allowed,
                  style: context.streamTextTheme.metadataEmphasis.copyWith(
                    color: colors.textSecondary,
                  ),
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  spacing: 8,
                  children: [
                    StreamButton(
                      onPressed: isSending ? null : handleDecline,
                      style: StreamButtonStyle.secondary,
                      type: StreamButtonType.outline,
                      size: StreamButtonSize.small,
                      child: sendingDecision == AIToolApprovalDecision.declined
                          ? SizedBox.square(
                              dimension: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.textPrimary,
                              ),
                            )
                          : Text(declineLabel),
                    ),
                    StreamButton(
                      onPressed: isSending ? null : handleApprove,
                      size: StreamButtonSize.small,
                      themeStyle: defaults.acceptButtonStyleFor(theme),
                      child: sendingDecision == AIToolApprovalDecision.allowed
                          ? SizedBox.square(
                              dimension: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: defaults.labelColorOnAccent(theme),
                              ),
                            )
                          : Text(allowLabel),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The raised card of [ToolApprovalCard] and `ToolAuthorizationCard`.
@internal
class ToolApprovalSurface extends StatelessWidget {
  const ToolApprovalSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = ToolApprovalTheme.of(context);
    final defaults = ToolApprovalDefaults(context);

    return RaisedSurface(
      color: theme.backgroundColor ?? defaults.backgroundColor,
      borderColor: theme.borderColor ?? defaults.borderColor,
      borderRadius: BorderRadius.all(context.streamRadius.lg),
      elevation: theme.elevation ?? defaults.elevation,
      shadowColor: theme.shadowColor ?? defaults.shadowColor,
      child: child,
    );
  }
}

/// Defaults of the cards that ask to allow a tool call or to sign in, shared by
/// [ToolApprovalCard] and `ToolAuthorizationCard`.
@internal
class ToolApprovalDefaults extends ToolApprovalThemeData {
  ToolApprovalDefaults(this._context)
    : _colors = _context.streamColorScheme,
      _textTheme = _context.streamTextTheme;

  final BuildContext _context;
  final StreamColorScheme _colors;
  final StreamTextTheme _textTheme;

  @override
  double get elevation => _context.streamElevation.level1;

  @override
  Color get shadowColor => _colors.shadowColor;

  /// The label on the accent: `textOnAccent` on the default one, black or white on an app's own.
  Color labelColorOnAccent(ToolApprovalThemeData theme) => switch (theme.accentColor) {
    final accent? => contrastingForeground(accent),
    null => _colors.textOnAccent,
  };

  /// The accept button's style for an app's own accent, or `null` to keep the primary button's.
  StreamButtonThemeStyle? acceptButtonStyleFor(ToolApprovalThemeData theme) =>
      switch (theme.accentColor) {
        final accent? => StreamButtonThemeStyle(
          backgroundColor: WidgetStatePropertyAll(accent),
          foregroundColor: WidgetStatePropertyAll(contrastingForeground(accent)),
        ),
        null => null,
      };

  @override
  TextStyle get titleStyle => _textTheme.captionEmphasis.copyWith(color: _colors.textPrimary);

  @override
  TextStyle get messageStyle => _textTheme.metadataDefault.copyWith(color: _colors.textSecondary);

  @override
  Color get backgroundColor => _colors.backgroundElevation1;

  @override
  Color get borderColor => _colors.borderDefault;

  @override
  Color get accentColor => _colors.accentPrimary;

  @override
  TextStyle get failureStyle => _textTheme.metadataDefault.copyWith(color: _colors.accentError);
}
