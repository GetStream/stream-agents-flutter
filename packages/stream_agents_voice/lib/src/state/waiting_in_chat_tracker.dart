import 'package:stream_agents_core/stream_agents_core.dart';

/// What the agent put in the chat on a call that waits for the person: interactive UI, or a tool
/// call to approve there.
final class WaitingInChatTracker {
  var _waiting = const <String>{};
  var _seen = const <String>{};

  /// Whether something waits that the person has not seen.
  bool get hasWaiting => !_seen.containsAll(_waiting);

  /// Looks at the agent's [turns] after the person's latest one, but for those from [before] the
  /// call.
  ///
  /// A tool call does not wait in the chat when the call's screen asks for it, as one of the
  /// [approvals], or when the agent asks for it out loud, as it does for a tool that [asksFirst].
  void update(
    List<Turn> turns, {
    required Set<String> before,
    required Set<String> approvals,
    required bool Function(String tool) asksFirst,
  }) {
    final sinceThePerson = turns.lastIndexWhere((turn) => !turn.speaker.isAgent) + 1;
    _waiting = {
      for (final turn in turns.skip(sinceThePerson))
        if (!before.contains(turn.id)) ...{
          if (turn.ui != null) 'ui:${turn.id}',
          for (final call in turn.toolCalls)
            if (call.status == ToolCallStatus.waiting &&
                !approvals.contains(call.id) &&
                !asksFirst(call.tool))
              'call:${call.id}',
        },
    };
  }

  /// The person has seen all that waits now.
  void markSeen() => _seen = {..._seen, ..._waiting};

  /// Forgets what waits and what was seen, for the next call.
  void clear() {
    _waiting = const {};
    _seen = const {};
  }
}
