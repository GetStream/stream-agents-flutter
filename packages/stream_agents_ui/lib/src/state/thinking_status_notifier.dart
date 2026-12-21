import 'package:flutter/foundation.dart';

import 'thinking_status.dart';

/// Holds `AgentSessionController.status`, and takes a new error whose cause differs even when it
/// says the same, which [ThinkingStatusError]'s equality leaves out, so the status never keeps an
/// older failure's cause.
@internal
final class ThinkingStatusNotifier extends ChangeNotifier
    implements ValueListenable<ThinkingStatus> {
  ThinkingStatus _value = const ThinkingStatusIdle();

  @override
  ThinkingStatus get value => _value;

  set value(ThinkingStatus next) => update(next);

  /// Sets [value] to [next], and returns whether it changed and listeners were told.
  bool update(ThinkingStatus next) {
    final current = _value;
    final sameCause = switch ((current, next)) {
      (ThinkingStatusError(cause: final a), ThinkingStatusError(cause: final b)) => identical(a, b),
      _ => true,
    };
    if (current == next && sameCause) return false;
    _value = next;
    notifyListeners();
    return true;
  }
}
