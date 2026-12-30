import 'package:flutter/foundation.dart' show immutable;
import 'package:stream_agents_core/stream_agents_core.dart';

import 'voice_agent_state.dart';
import 'voice_speaker.dart';

/// Combined voice call presence: what Stream Chat's voice indicator should show, who is currently
/// speaking (with audio level), and any active skills.
///
/// The views say it in words with `voiceStatusLabel`, in the app's `VoiceTranslations`.
@immutable
final class VoicePresence {
  /// Creates a voice presence snapshot from [agentState] and optional [speaker].
  const VoicePresence({
    required this.agentState,
    this.speaker,
    this.activeSkills = const [],
    this.isOver = false,
  });

  /// The agent's state for Stream Chat's `VoiceGlow` or `VoiceWave`.
  final VoiceAgentState agentState;

  /// Who is currently speaking and at what level, or null while nobody is.
  final VoiceSpeaker? speaker;

  /// Skills the agent is currently working on, or empty when none are active.
  final List<String> activeSkills;

  /// Whether the call is over for this device: leaving, ended, or failed. The agent is then
  /// [VoiceAgentState.idle], though not ready.
  final bool isOver;

  /// The active speaker's audio level, or null when nobody is speaking.
  double? get audioLevel => speaker?.level;

  /// Whether the local user is currently speaking.
  bool get isUserSpeaking => speaker?.isUser ?? false;

  @override
  bool operator ==(Object other) =>
      other is VoicePresence &&
      other.agentState == agentState &&
      other.speaker == speaker &&
      other.isOver == isOver &&
      _sameStrings(other.activeSkills, activeSkills);

  @override
  int get hashCode => Object.hash(agentState, speaker, Object.hashAll(activeSkills), isOver);

  @override
  String toString() =>
      'VoicePresence(agentState: $agentState, '
      'speaker: $speaker, activeSkills: $activeSkills, isOver: $isOver)';
}

/// Computes the combined [VoicePresence] from call lifecycle, conversation state, and smoothed
/// speaker detection.
///
/// [over] is whether the call is over for this device (left, ended, or failed). [joined] is whether
/// this device is on the call, [state] is the session's [ConversationState], and [speaker] is the
/// smoothed speaker from [VoiceSpeakerTracker], or null while nobody is speaking.
VoicePresence computeVoicePresence({
  required bool over,
  required bool joined,
  required ConversationState state,
  VoiceSpeaker? speaker,
}) {
  if (over) {
    return const VoicePresence(agentState: VoiceAgentState.idle, isOver: true);
  }
  if (!joined) {
    return const VoicePresence(agentState: VoiceAgentState.connecting);
  }
  final activeSkills = state is Working ? state.skills : const <String>[];
  if (speaker != null) {
    return VoicePresence(
      agentState: speaker.isUser ? VoiceAgentState.listening : VoiceAgentState.speaking,
      speaker: speaker,
      activeSkills: activeSkills,
    );
  }
  return switch (state) {
    Listening() => const VoicePresence(agentState: VoiceAgentState.listening),
    Responding() => const VoicePresence(agentState: VoiceAgentState.thinking),
    Working(:final skills) => VoicePresence(
      agentState: VoiceAgentState.thinking,
      activeSkills: skills,
    ),
    _ => const VoicePresence(agentState: VoiceAgentState.idle),
  };
}

bool _sameStrings(List<String> a, List<String> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
