// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/state.dart';
import 'package:stream_core_flutter/core.dart' show StreamThemeExtension;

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
    const textStyle = TextStyle(fontSize: 13, height: 18 / 13);
    ButtonStyle buttonStyle(Color color) => TextButton.styleFrom(
      foregroundColor: color,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      minimumSize: const Size(0, 32),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
    );

    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: padding,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: isError
                ? colors.accentError.withValues(alpha: 0.08)
                : colors.backgroundSurfaceSubtle,
            borderRadius: BorderRadius.circular(12),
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
                  child: Text(message, style: textStyle.copyWith(color: colors.textPrimary)),
                ),
                if (onAction case final action?)
                  TextButton(
                    onPressed: action,
                    style: buttonStyle(colors.accentPrimary),
                    child: Text(
                      actionLabel ?? AITranslations.of(context).retry,
                      style: textStyle.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                if (onDismiss case final dismiss?)
                  TextButton(
                    onPressed: dismiss,
                    style: buttonStyle(colors.textSecondary),
                    child: Text(
                      dismissLabel ?? AITranslations.of(context).dismiss,
                      style: textStyle,
                    ),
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

  /// Called when the user taps the retry button.
  final VoidCallback onRetry;

  /// Primary heading shown in the banner. Defaults to [AITranslations.offlineTitle].
  final String? title;

  /// Secondary description shown beneath [title]. Defaults to [AITranslations.offlineMessage].
  final String? message;

  /// Label for the inline retry button. Defaults to [AITranslations.retry].
  final String? retryLabel;

  /// Leading icon shown inside the tinted badge. Defaults to [Icons.wifi_off_rounded].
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
            color: colors.accentError.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.accentError.withValues(alpha: 0.3)),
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
                    color: colors.accentError.withValues(alpha: 0.14),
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
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        effectiveMessage,
                        style: TextStyle(color: colors.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(retryLabel ?? translations.retry),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    visualDensity: VisualDensity.compact,
                  ),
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
    this.retryLabel,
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

  /// Label for the retry button. Defaults to [AITranslations.retry].
  final String? retryLabel;

  /// Optional custom icon overriding [Icons.wifi_off_rounded] / [Icons.error_outline_rounded].
  final IconData? icon;

  /// Outer padding around the centered error card.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.streamColorScheme;
    final offline = isOffline ?? isOfflineError(error);

    final effectiveIcon = icon ?? (offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded);
    final translations = AITranslations.of(context);
    final effectiveTitle =
        title ?? (offline ? translations.offlineTitle : translations.connectionFailedTitle);
    final effectiveMessage =
        message ??
        (offline
            ? translations.offlineMessage
            : userFacingErrorMessage(error, translations: translations));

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
                borderRadius: BorderRadius.circular(20),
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
                        color: colors.accentError.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(effectiveIcon, size: 28, color: colors.accentError),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      effectiveTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      effectiveMessage,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.textSecondary, fontSize: 14, height: 1.4),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(retryLabel ?? translations.retry),
                      style: FilledButton.styleFrom(
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      ),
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
