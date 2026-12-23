// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_core_flutter/core.dart'
    show StreamButton, StreamButtonSize, StreamButtonStyle, StreamButtonType, StreamThemeExtension;

import 'ai_translations.dart';
import 'tool_approval_card.dart';
import 'tool_approval_theme.dart';

/// Interactive card prompting the user to connect an external OAuth provider for a tool
/// call (e.g. `"Connect Gmail"` / `"Not now"`), with expiry awareness.
class ToolAuthorizationCard extends StatelessWidget {
  /// Creates an [ToolAuthorizationCard].
  const ToolAuthorizationCard({
    super.key,
    required this.authorization,
    this.state = const AIToolAuthorizationIdle(),
    this.onConnect,
    this.onDecline,
    this.clock,
  });

  /// Sign-in metadata from the tool call.
  final AIToolAuthorization authorization;

  /// Current submission state of the sign-in flow.
  final AIToolAuthorizationState state;

  /// Called when the user taps Connect.
  final VoidCallback? onConnect;

  /// Called when the user taps Not now.
  final VoidCallback? onDecline;

  /// Optional clock used to evaluate [AIToolAuthorization.expiresAt] in tests.
  final DateTime Function()? clock;

  bool get _isExpired {
    if (authorization.status == AIToolAuthorizationStatus.expired) return true;
    final expiresAt = authorization.expiresAt;
    if (expiresAt == null) return false;
    return (clock ?? DateTime.now)().toUtc().isAfter(expiresAt.toUtc());
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final theme = ToolApprovalTheme.of(context);
    final defaults = ToolApprovalDefaults(context);

    final expired = _isExpired;
    final isConnecting = state is AIToolAuthorizationConnecting;
    final isDeclining = state is AIToolAuthorizationDeclining;
    final isBusy = isConnecting || isDeclining;
    final isConnected =
        authorization.status == AIToolAuthorizationStatus.connected ||
        state is AIToolAuthorizationConnected;
    final isDeclined =
        authorization.status == AIToolAuthorizationStatus.declined ||
        state is AIToolAuthorizationDeclined;
    final hasFailed =
        authorization.status == AIToolAuthorizationStatus.failed ||
        state is AIToolAuthorizationFailed;

    final translations = AITranslations.of(context);
    final connectLabel =
        authorization.providerName != null && authorization.providerName!.trim().isNotEmpty
        ? translations.connectTo(authorization.providerName!.trim())
        : translations.connect;

    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        color: theme.backgroundColor ?? defaults.backgroundColor,
        elevation: theme.elevation ?? defaults.elevation,
        shadowColor: theme.shadowColor ?? defaults.shadowColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(context.streamRadius.lg),
          side: BorderSide(color: theme.borderColor ?? defaults.borderColor),
        ),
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
                    context.streamIcons.link,
                    size: 18,
                    color: theme.accentColor ?? defaults.accentColor,
                  ),
                  Expanded(
                    child: Text(
                      authorization.title,
                      style: defaults.titleStyle.merge(theme.titleStyle),
                    ),
                  ),
                ],
              ),
              if (authorization.message case final msg? when msg.trim().isNotEmpty)
                Text(msg.trim(), style: defaults.messageStyle.merge(theme.messageStyle)),
              if (hasFailed)
                Text(
                  translations.signInFailed,
                  style: defaults.failureStyle.merge(theme.failureStyle),
                ),
              if (isConnected)
                Row(
                  spacing: 6,
                  children: [
                    Icon(context.streamIcons.checkmark, size: 15, color: colors.accentSuccess),
                    Text(
                      translations.connected,
                      style: context.streamTextTheme.metadataEmphasis.copyWith(
                        color: colors.accentSuccess,
                      ),
                    ),
                  ],
                )
              else if (isDeclined)
                Text(
                  translations.declined,
                  style: context.streamTextTheme.metadataEmphasis.copyWith(
                    color: colors.textSecondary,
                  ),
                )
              else if (expired)
                Text(
                  translations.signInExpired,
                  style: context.streamTextTheme.metadataDefault.copyWith(
                    color: colors.textSecondary,
                  ),
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  spacing: 8,
                  children: [
                    if (onDecline != null)
                      StreamButton(
                        onPressed: isBusy ? null : onDecline,
                        style: StreamButtonStyle.secondary,
                        type: StreamButtonType.outline,
                        size: StreamButtonSize.small,
                        child: isDeclining
                            ? SizedBox.square(
                                dimension: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colors.textPrimary,
                                ),
                              )
                            : Text(translations.notNow),
                      ),
                    if (onConnect != null)
                      StreamButton(
                        onPressed: isBusy ? null : onConnect,
                        size: StreamButtonSize.small,
                        themeStyle: defaults.acceptButtonStyleFor(theme),
                        child: isConnecting
                            ? SizedBox.square(
                                dimension: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: defaults.labelColorOnAccent(theme),
                                ),
                              )
                            : Text(connectLabel),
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
