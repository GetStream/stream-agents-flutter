import 'package:flutter/foundation.dart';

/// Where [reportPartIssue] sends its messages in debug builds. `null` means
/// [debugPrint]. Tests set it to capture the messages.
///
/// Not exported.
@visibleForTesting
void Function(String message)? debugPartIssueReporter;

/// Reports something odd the agent or the app sent — a field that is present
/// but unusable, UI no renderer draws, a call that can never be answered — so
/// its author notices it during development.
///
/// Debug builds only: the whole call sits inside an `assert`, so release
/// builds stay silent and never build the message.
void reportPartIssue(String Function() message) {
  assert(() {
    (debugPartIssueReporter ?? debugPrint)('stream_agents_ui: ${message()}');
    return true;
  }(), 'unreachable');
}

final _reportedOnce = <String>{};

/// Reports [issue] as [reportPartIssue] does, but only the first time, for
/// something read again on every update, such as a message's UI.
void reportPartIssueOnce(String issue) {
  assert(() {
    if (_reportedOnce.add(issue)) reportPartIssue(() => issue);
    return true;
  }(), 'unreachable');
}

/// Forgets what [reportPartIssueOnce] has reported, so a test sees it again.
///
/// Not exported.
@visibleForTesting
void debugResetPartIssues() => _reportedOnce.clear();
