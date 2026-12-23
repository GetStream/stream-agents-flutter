/// The call a voice session is on.
abstract interface class VoiceCall {
  /// The call's type, `agent` for an agent session's own call.
  String get callType;

  /// The call's id.
  String get callId;

  /// `type:id`, which is how Stream names a call.
  String get cid;
}
