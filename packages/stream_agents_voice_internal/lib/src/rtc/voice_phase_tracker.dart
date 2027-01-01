import 'package:stream_agents_core/stream_agents_core.dart';

import 'voice_agent_state.dart';
import 'voice_presence.dart';

/// What a joined call shows the agent doing: what the call's audio and the conversation say, once
/// that has held long enough not to flicker.
///
/// A phase is a [VoicePresence] without a speaker: its state, and the skills the agent works on.
final class VoicePhaseTracker {
  /// Creates a tracker for a call joined at [now].
  VoicePhaseTracker({required Duration now})
    : _since = now,
      _targetSince = now,
      _replyWrittenAt = now;

  /// How long a phase shows at least.
  static const least = Duration(milliseconds: 400);

  /// How long a phase has to hold before it shows.
  static const settle = Duration(milliseconds: 150);

  /// How long [ready] has to hold, so that a pause between words is not the agent done.
  static const settleOnReady = Duration(milliseconds: 800);

  /// How long a reply written and not heard yet counts as the agent thinking.
  static const awaitingVoice = Duration(seconds: 10);

  /// Nobody talks, and the agent has nothing to do.
  static const ready = VoicePresence(agentState: VoiceAgentState.idle);

  static const _listening = VoicePresence(agentState: VoiceAgentState.listening);
  static const _thinking = VoicePresence(agentState: VoiceAgentState.thinking);
  static const _speaking = VoicePresence(agentState: VoiceAgentState.speaking);

  VoicePresence _phase = ready;
  VoicePresence _target = ready;
  Duration _since;
  Duration _targetSince;
  String? _spokenTurn;
  String? _writtenTurn;
  Duration _replyWrittenAt;

  /// The phase that shows now.
  VoicePresence get phase => _phase;

  /// Advances to [now] and returns the [phase] that shows then.
  ///
  /// [turn] is the latest turn said on the call, or null before there is one.
  VoicePresence update({
    required bool agentIsAudible,
    required bool userIsSpeaking,
    required ConversationState state,
    required Turn? turn,
    required Duration now,
  }) {
    final reply = turn != null && turn.speaker.isAgent ? turn : null;
    if (reply != null && reply.id != _writtenTurn) {
      _writtenTurn = reply.id;
      _replyWrittenAt = now;
    }
    if (agentIsAudible && reply != null) _spokenTurn = reply.id;

    final next = _targetFor(
      agentIsAudible: agentIsAudible,
      userIsSpeaking: userIsSpeaking,
      state: state,
      isAnswerDue:
          turn != null &&
          (reply == null || (reply.id != _spokenTurn && now - _replyWrittenAt < awaitingVoice)),
    );
    if (next != _target) {
      _target = next;
      _targetSince = now;
    }
    final settling = _target == ready ? settleOnReady : settle;
    if (_target != _phase && now - _since >= least && now - _targetSince >= settling) {
      _phase = _target;
      _since = now;
    }
    return _phase;
  }

  static VoicePresence _targetFor({
    required bool agentIsAudible,
    required bool userIsSpeaking,
    required ConversationState state,
    required bool isAnswerDue,
  }) {
    if (agentIsAudible) return _speaking;
    if (userIsSpeaking || state is Listening) return _listening;
    if (state case Working(:final skills)) {
      return VoicePresence(agentState: VoiceAgentState.thinking, activeSkills: skills);
    }
    if (state is Responding || isAnswerDue) return _thinking;
    return ready;
  }
}
