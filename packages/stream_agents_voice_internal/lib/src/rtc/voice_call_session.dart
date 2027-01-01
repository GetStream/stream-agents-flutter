/// The call a voice session is on.
abstract interface class VoiceCallSession {
  /// The call's type, `agent` for an agent session's own call.
  String get callType;

  /// The call's id, which names it among the calls of its [callType].
  String get callId;

  /// `type:id`, which is how Stream names a call.
  String get cid;
}
