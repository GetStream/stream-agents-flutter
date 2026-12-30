// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_core_flutter/core.dart'
    show StreamButton, StreamButtonSize, StreamButtonStyle, StreamButtonType, StreamThemeExtension;

import 'agent_session_view.dart';
import 'ai_translations.dart';

/// Shared compact inline status/error banner used by `AgentSessionView` and `VoiceView`.
@internal
class AIStatusBanner extends StatelessWidget {
  /// Creates an [AIStatusBanner].
  const AIStatusBanner({
    super.key,
    required this.icon,
    required this.message,
    this.onAction,
    this.actionLabel,
    this.onDismiss,
    this.dismissLabel,
    this.isError = true,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
  });

  /// Leading status icon.
  final IconData icon;

  /// Single-line or wrapped status message.
  final String message;

  /// Action button callback (typically retry). The banner shows no action button when null.
  final VoidCallback? onAction;

  /// Action button label. Defaults to [AITranslations.retry].
  final String? actionLabel;

  /// Called when the user dismisses the banner. The banner shows no dismiss button when null.
  final VoidCallback? onDismiss;

  /// Dismiss button label. Defaults to [AITranslations.dismiss].
  final String? dismissLabel;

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
                if (onAction case final action?)
                  StreamButton(
                    onPressed: action,
                    type: StreamButtonType.ghost,
                    size: StreamButtonSize.small,
                    child: Text(actionLabel ?? AITranslations.of(context).retry),
                  ),
                if (onDismiss case final dismiss?)
                  StreamButton(
                    onPressed: dismiss,
                    style: StreamButtonStyle.secondary,
                    type: StreamButtonType.ghost,
                    size: StreamButtonSize.small,
                    child: Text(dismissLabel ?? AITranslations.of(context).dismiss),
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
    this.retryLabel,
    this.icon = Icons.wifi_off_rounded,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  });

  /// Called when the user taps the retry button. The banner shows no button when null.
  final VoidCallback? onRetry;

  /// Primary heading shown in the banner. Defaults to [AITranslations.offlineTitle].
  final String? title;

  /// Secondary description shown beneath [title]. Defaults to [AITranslations.offlineMessage].
  final String? message;

  /// Label for the inline retry button. Defaults to [AITranslations.retry].
  final String? retryLabel;

  /// Leading icon. Defaults to [Icons.wifi_off_rounded].
  final IconData icon;

  /// Outer padding around the banner card.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final translations = AITranslations.of(context);
    final effectiveTitle = title ?? translations.offlineTitle;
    final effectiveMessage = message ?? translations.offlineMessage;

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
            border: Border.all(color: colors.accentError.withValues(alpha: 0.25)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              spacing: 8,
              children: [
                Icon(icon, size: 16, color: colors.accentError),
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
                if (onRetry != null)
                  StreamButton(
                    onPressed: onRetry,
                    type: StreamButtonType.ghost,
                    size: StreamButtonSize.small,
                    child: Text(retryLabel ?? translations.retry),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What [AgentSessionView.connectionFailedBuilder] builds from.
///
/// [SessionErrorState.fromProps] takes it as it is.
final class SessionErrorStateProps {
  /// Creates a [SessionErrorStateProps].
  const SessionErrorStateProps({required this.failed, required this.onRetry});

  /// The failed connection to show.
  final SessionConnectionFailed failed;

  /// Opens the session again.
  final VoidCallback onRetry;
}

/// Centered full-screen connection failure view for empty or failed agent sessions.
class SessionErrorState extends StatelessWidget {
  /// Creates an [SessionErrorState].
  const SessionErrorState({
    super.key,
    this.failed,
    @Deprecated('Use failed instead.') this.error,
    required this.onRetry,
    this.isOffline,
    this.title,
    this.message,
    this.retryLabel,
    this.icon,
    this.padding = const EdgeInsets.all(24),
  }) : assert(failed != null || error != null, 'SessionErrorState needs the failed state to show.');

  /// Creates a [SessionErrorState] from what [AgentSessionView.connectionFailedBuilder] is given.
  SessionErrorState.fromProps(SessionErrorStateProps props, {Key? key})
    : this(key: key, failed: props.failed, onRetry: props.onRetry);

  /// The failed connection to show.
  final SessionConnectionFailed? failed;

  /// The failure object being displayed.
  @Deprecated('Use failed instead.')
  final Object? error;

  /// Called when the user taps the retry button.
  final VoidCallback onRetry;

  /// Explicit offline override. When `null`, read from [failed].
  final bool? isOffline;

  /// Optional custom heading overriding the default offline or connection-error title.
  final String? title;

  /// Optional custom body copy overriding the default user-facing error message.
  final String? message;

  /// Label for the retry button. Defaults to [AITranslations.retry].
  final String? retryLabel;

  /// Optional custom icon overriding [Icons.wifi_off_rounded] when offline, or the Stream icon
  /// set's `exclamationCircle` otherwise.
  final IconData? icon;

  /// Outer padding around the centered error card.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    // ignore: deprecated_member_use_from_same_package, read while it is kept.
    final givenError = error;
    final failed = this.failed ?? (givenError is SessionConnectionFailed ? givenError : null);
    final shownError = switch (failed) {
      null => givenError,
      SessionConnectionFailed(:final cause?) => cause,
      SessionConnectionFailed(:final message) when message.trim().isNotEmpty => ReportedException(
        message: message,
      ),
      _ => null,
    };
    final offline = isOffline ?? ((failed?.isOffline ?? false) || isOfflineError(shownError));

    final effectiveIcon =
        icon ?? (offline ? Icons.wifi_off_rounded : context.streamIcons.exclamationCircle);
    final translations = AITranslations.of(context);
    final effectiveTitle =
        title ?? (offline ? translations.offlineTitle : translations.connectionFailedTitle);
    final effectiveMessage =
        message ??
        (offline
            ? translations.offlineMessage
            : userFacingErrorMessage(shownError, translations: translations));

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
                      child: Text(retryLabel ?? translations.retry),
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

/// Formats [error] into concise, user-facing copy without exposing raw socket errors or stack
/// traces.
///
/// When [isOffline] is `true` or [isOfflineError] matches [error], returns
/// [AITranslations.offlineError]. For an [UnreadablePhotosException], returns
/// [AITranslations.photosNotRead]. For other [AgentsException] values, returns
/// [AgentsException.message] when non-empty. Otherwise falls back to
/// [AITranslations.connectionFailed].
///
/// Pass `AITranslations.of(context)` as [translations], so the text is in the app's language.
String userFacingErrorMessage(
  Object? error, {
  bool isOffline = false,
  required AITranslations translations,
}) {
  if (isOffline || isOfflineError(error)) {
    return translations.offlineError;
  }
  if (error is UnreadablePhotosException) {
    return translations.photosNotRead([
      for (final name in error.names)
        if (name.isEmpty) translations.attachment else name,
    ]);
  }
  if (error is ReportedException && const {'llm', 'sts'}.contains(error.context)) {
    return translations.agentCouldNotAnswer;
  }
  if (error is AgentsException) {
    final trimmed = error.message.trim();
    if (trimmed.isNotEmpty) {
      return trimmed;
    }
  }
  return translations.connectionFailed;
}
