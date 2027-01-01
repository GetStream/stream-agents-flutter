import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:stream_agents_ui/stream_agents_ui.dart'
    show AIToolApprovalFailed, AIToolApprovalIdle, AIToolApprovalSending, AIToolApprovalSent;
import 'package:stream_agents_voice_internal/src/state/state.dart';

/// Hangs up the call of [voice] with [onHangUp], or with [VoiceController.hangUp] without one.
///
/// A tool's pending question is declined first, so that nothing runs that nobody allowed.
void hangUpCall(VoiceController voice, {VoidCallback? onHangUp}) {
  final isUnanswered = switch (voice.approvalState.value) {
    AIToolApprovalIdle() || AIToolApprovalFailed() => true,
    AIToolApprovalSending() || AIToolApprovalSent() => false,
  };
  if (voice.pendingApproval.value case final request? when isUnanswered) {
    unawaited(voice.decideTool(request.id, allowed: false));
  }
  onHangUp == null ? unawaited(voice.hangUp()) : onHangUp();
}
