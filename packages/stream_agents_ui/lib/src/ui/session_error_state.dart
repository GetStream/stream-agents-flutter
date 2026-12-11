// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:meta/meta.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/state/state.dart';

import 'ai_theme.dart';
import 'ai_translations.dart';

/// Shared compact inline status/error banner used by `AgentSessionView` and `VoiceView`.
@internal
class AIStatusBanner extends StatelessWidget {
  /// Creates an [AIStatusBanner].
  const AIStatusBanner({
    super.key,
    required this.icon,
    required this.message,
    required this.onAction,
    this.actionLabel,
    this.isError = true,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
  });

  /// Leading status icon.
  final IconData icon;

  /// Single-line or wrapped status message.
  final String message;

  /// Action button callback (typically retry).
  final VoidCallback onAction;

  /// Action button label. Defaults to [AITranslations.retry].
  final String? actionLabel;

  /// When `true`, styles the border, icon, and text using the error accent color.
  final bool isError;

  /// Outer padding around the banner.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final aiTheme = AITheme.of(context);
    final errorColor = aiTheme.errorColor ?? Theme.of(context).colorScheme.error;
    final accent = isError ? errorColor : aiTheme.textSecondaryColor;
    final border = isError
        ? errorColor.withValues(alpha: 0.4)
        : (aiTheme.borderSubtleColor ?? Colors.transparent);
    final textColor = isError ? errorColor : aiTheme.textPrimaryColor;

    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: padding,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: aiTheme.surfaceSubtleColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: isError ? 6 : 8),
            child: Row(
              spacing: 8,
              children: [
                Icon(icon, size: 18, color: accent),
                Expanded(
                  child: Text(message, style: TextStyle(color: textColor, fontSize: 12)),
                ),
                TextButton(
                  onPressed: onAction,
                  child: Text(actionLabel ?? AITranslations.of(context).retry),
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
    final aiTheme = AITheme.of(context);
    final errorColor = aiTheme.errorColor ?? Theme.of(context).colorScheme.error;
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
            color: errorColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: errorColor.withValues(alpha: 0.3)),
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
                    color: errorColor.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 18, color: errorColor),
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
                          color: aiTheme.textPrimaryColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        effectiveMessage,
                        style: TextStyle(color: aiTheme.textSecondaryColor, fontSize: 12),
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
    final aiTheme = AITheme.of(context);
    final errorColor = aiTheme.errorColor ?? Theme.of(context).colorScheme.error;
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
                color: aiTheme.surfaceSubtleColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: aiTheme.borderSubtleColor ?? Colors.transparent),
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
                        color: errorColor.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(effectiveIcon, size: 28, color: errorColor),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      effectiveTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: aiTheme.textPrimaryColor,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      effectiveMessage,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: aiTheme.textSecondaryColor,
                        fontSize: 14,
                        height: 1.4,
                      ),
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
  if (error is AgentsException) {
    final trimmed = error.message.trim();
    if (trimmed.isNotEmpty) {
      return trimmed;
    }
  }
  return translations.connectionFailed;
}
