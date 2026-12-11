// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_core_flutter/core.dart'
    show StreamButton, StreamButtonSize, StreamButtonStyle, StreamButtonType, StreamThemeExtension;

/// Shared compact inline status/error banner used by `AgentSessionView` and `VoiceView`.
@internal
class AIStatusBanner extends StatelessWidget {
  /// Creates an [AIStatusBanner].
  const AIStatusBanner({
    super.key,
    required this.icon,
    required this.message,
    required this.onAction,
    this.actionLabel = 'Retry',
    this.onDismiss,
    this.dismissLabel = 'Dismiss',
    this.isError = true,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
  });

  /// Leading status icon.
  final IconData icon;

  /// Single-line or wrapped status message.
  final String message;

  /// Action button callback (typically retry).
  final VoidCallback onAction;

  /// Action button label. Defaults to `'Retry'`.
  final String actionLabel;

  /// Called when the user dismisses the banner. The banner shows no dismiss button when null.
  final VoidCallback? onDismiss;

  /// Dismiss button label. Defaults to `'Dismiss'`.
  final String dismissLabel;

  /// When `true`, tints the banner and its icon with the error color.
  final bool isError;

  /// Outer padding around the banner.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final iconColor = isError ? colors.accentError : colors.textSecondary;

    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: padding,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: isError ? colors.backgroundErrorSubtle : colors.backgroundSurfaceSubtle,
            borderRadius: BorderRadius.all(context.streamRadius.lg),
            border: Border.all(
              color: isError ? colors.accentError.withValues(alpha: 0.25) : colors.borderSubtle,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              spacing: 8,
              children: [
                Icon(icon, size: 16, color: iconColor),
                Expanded(
                  child: Text(
                    message,
                    style: context.streamTextTheme.metadataDefault.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                StreamButton(
                  onPressed: onAction,
                  type: StreamButtonType.ghost,
                  size: StreamButtonSize.small,
                  child: Text(actionLabel),
                ),
                if (onDismiss case final dismiss?)
                  StreamButton(
                    onPressed: dismiss,
                    style: StreamButtonStyle.secondary,
                    type: StreamButtonType.ghost,
                    size: StreamButtonSize.small,
                    child: Text(dismissLabel),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact rounded banner communicating an offline or connection-error state with an inline retry
/// action.
class OfflineBanner extends StatelessWidget {
  /// Creates an [OfflineBanner].
  const OfflineBanner({
    super.key,
    required this.onRetry,
    this.title,
    this.message,
    this.retryLabel = 'Retry',
    this.icon = Icons.wifi_off_rounded,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  });

  /// Called when the user taps the retry button.
  final VoidCallback onRetry;

  /// Primary heading shown in the banner. Defaults to `"You're offline"`.
  final String? title;

  /// Secondary description shown beneath [title].
  final String? message;

  /// Label for the inline retry button. Defaults to `'Retry'`.
  final String retryLabel;

  /// Leading icon shown inside the tinted badge. Defaults to [Icons.wifi_off_rounded].
  final IconData icon;

  /// Outer padding around the banner card.
  final EdgeInsetsGeometry padding;

  static const _defaultTitle = "You're offline";
  static const _defaultMessage = 'Check your internet connection and try again.';

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final effectiveTitle = title ?? _defaultTitle;
    final effectiveMessage = message ?? _defaultMessage;

    return Semantics(
      liveRegion: true,
      container: true,
      label: '$effectiveTitle. $effectiveMessage',
      child: Padding(
        padding: padding,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.backgroundErrorSubtle,
            borderRadius: BorderRadius.all(context.streamRadius.lg),
            border: Border.all(color: colors.borderError),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              spacing: 12,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: colors.accentErrorSubtle,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 18, color: colors.accentError),
                ),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        effectiveTitle,
                        style: context.streamTextTheme.captionEmphasis.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        effectiveMessage,
                        style: context.streamTextTheme.metadataDefault.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                StreamButton(
                  onPressed: onRetry,
                  style: StreamButtonStyle.destructive,
                  type: StreamButtonType.outline,
                  size: StreamButtonSize.small,
                  iconLeft: Icon(context.streamIcons.refresh, size: 16),
                  child: Text(retryLabel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Centered full-screen connection failure view for empty or failed agent sessions.
class SessionErrorState extends StatelessWidget {
  /// Creates an [SessionErrorState].
  const SessionErrorState({
    super.key,
    required this.error,
    required this.onRetry,
    this.isOffline,
    this.title,
    this.message,
    this.retryLabel = 'Retry',
    this.icon,
    this.padding = const EdgeInsets.all(24),
  });

  /// The failure object being displayed.
  final Object error;

  /// Called when the user taps the retry button.
  final VoidCallback onRetry;

  /// Explicit offline override. When `null`, inferred via [isOfflineError].
  final bool? isOffline;

  /// Optional custom heading overriding the default offline or connection-error title.
  final String? title;

  /// Optional custom body copy overriding the default user-facing error message.
  final String? message;

  /// Label for the retry button. Defaults to `'Retry'`.
  final String retryLabel;

  /// Optional custom icon overriding [Icons.wifi_off_rounded] when offline, or the Stream icon set's
  /// `exclamationCircle` otherwise.
  final IconData? icon;

  /// Outer padding around the centered error card.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final offline = isOffline ?? isOfflineError(error);

    final effectiveIcon =
        icon ?? (offline ? Icons.wifi_off_rounded : context.streamIcons.exclamationCircle);
    final effectiveTitle = title ?? (offline ? "You're offline" : "Couldn't connect");
    final effectiveMessage =
        message ??
        (offline ? 'Check your internet connection and try again.' : userFacingErrorMessage(error));

    return Semantics(
      liveRegion: true,
      container: true,
      label: '$effectiveTitle. $effectiveMessage',
      child: Center(
        child: Padding(
          padding: padding,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.backgroundSurfaceSubtle,
                borderRadius: BorderRadius.all(context.streamRadius.lg),
                border: Border.all(color: colors.borderSubtle),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: colors.accentErrorSubtle,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(effectiveIcon, size: 28, color: colors.accentError),
                    ),
                    SizedBox(height: context.streamSpacing.md),
                    Text(
                      effectiveTitle,
                      textAlign: TextAlign.center,
                      style: context.streamTextTheme.headingSm.copyWith(color: colors.textPrimary),
                    ),
                    SizedBox(height: context.streamSpacing.xs),
                    Text(
                      effectiveMessage,
                      textAlign: TextAlign.center,
                      style: context.streamTextTheme.captionDefault.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    SizedBox(height: context.streamSpacing.lg),
                    StreamButton(
                      onPressed: onRetry,
                      iconLeft: Icon(context.streamIcons.refresh, size: 18),
                      child: Text(retryLabel),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
