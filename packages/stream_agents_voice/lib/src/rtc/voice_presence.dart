import 'package:flutter/foundation.dart' show immutable;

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

  /// Who is currently speaking and at what level, or null while nobody is. In a pause of the
  /// agent's voice it is still the agent, at level 0.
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

/// Computes the combined [VoicePresence] from the call's lifecycle, what it shows the agent doing
/// and the smoothed speaker.
///
/// [over] is whether the call is over for this device (left, ended, or failed). [joined] is whether
/// this device is on the call, [phase] is what `VoicePhaseTracker` shows on it, and [speaker] is the
/// smoothed speaker from [VoiceSpeakerTracker], or null while nobody is speaking.
VoicePresence computeVoicePresence({
  required bool over,
  required bool joined,
  required VoicePresence phase,
  VoiceSpeaker? speaker,
}) {
  if (over) {
    return const VoicePresence(agentState: VoiceAgentState.idle, isOver: true);
  }
  if (!joined) {
    return const VoicePresence(agentState: VoiceAgentState.connecting);
  }
  return VoicePresence(
    agentState: phase.agentState,
    activeSkills: phase.activeSkills,
    // The phase settles a moment after the voices change, so a speaker shows only in their own.
    speaker: switch (phase.agentState) {
      VoiceAgentState.speaking =>
        speaker != null && !speaker.isUser ? speaker : const VoiceSpeaker(isUser: false, level: 0),
      VoiceAgentState.listening => speaker != null && speaker.isUser ? speaker : null,
      _ => null,
    },
  );
}

bool _sameStrings(List<String> a, List<String> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
