import 'package:flutter/foundation.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/state.dart';

/// What the error banner above the composer shows, and whether it offers Retry and Dismiss.
@internal
typedef ErrorBannerState = ({
  AgentsException? error,
  String? message,
  bool offline,
  bool retryable,
  bool dismissable,
});

/// Shows no banner.
@internal
const ErrorBannerState noErrorBanner = (
  error: null,
  message: null,
  offline: false,
  retryable: false,
  dismissable: false,
);

/// Picks what the banner shows for [ctrl].
///
/// In order: a socket that stopped for good, unless opening it again failed; a question, the answer
/// or older messages that failed; a failure to open; no network.
@internal
ErrorBannerState errorBannerOf(AgentSessionController ctrl) {
  final offline = ctrl.isOffline.value;
  // A stopped session comes first, as Retry opens it again before anything else.
  if (ctrl.connection.value is! SessionConnectionFailed) {
    if (ctrl.session?.failure.value case final failure?) {
      if (ctrl.connection.value is SessionConnectionConnecting) return noErrorBanner;
      return (
        error: failure,
        message: null,
        offline: offline || isOfflineError(failure),
        retryable: true,
        dismissable: false,
      );
    }
  }
  if (ctrl.status.value case ThinkingStatusError(:final cause, :final message, :final canRetry)) {
    return (
      error: cause,
      message: message,
      offline: offline || isOfflineError(cause),
      retryable: canRetry,
      dismissable: true,
    );
  }
  if (ctrl.connection.value case SessionConnectionFailed(
    :final cause,
    :final message,
    isOffline: final failedOffline,
  )) {
    return (
      error: cause,
      message: message,
      offline: offline || failedOffline || isOfflineError(cause),
      retryable: true,
      dismissable: false,
    );
  }
  return (error: null, message: null, offline: offline, retryable: true, dismissable: false);
}
