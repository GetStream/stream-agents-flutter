import 'package:flutter_test/flutter_test.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/agent_session_state.dart';
import 'package:stream_agents_ui/src/state/session_connection_state.dart';
import 'package:stream_agents_ui/src/state/thinking_status.dart';

/// The state of a preview, disposed at the end of the test.
AgentSessionState previewState({
  List<AIMessage> messages = const [],
  SessionConnectionState connection = const SessionConnectionReady(),
  ThinkingStatus status = const ThinkingStatusIdle(),
  List<AIToolCallPart> activeToolCalls = const [],
  List<ToolApprovalRequest> pendingApprovals = const [],
  bool isReconnecting = false,
  bool isOffline = false,
}) {
  final state = AgentSessionState.seeded(
    messages: messages,
    connection: connection,
    status: status,
    activeToolCalls: activeToolCalls,
    pendingApprovals: pendingApprovals,
    isReconnecting: isReconnecting,
    isOffline: isOffline,
  );
  addTearDown(state.dispose);
  return state;
}

/// An `onSend` that fails with [error] the first time, and answers after that.
Future<String> Function(String) failingOnce([
  Exception error = const RouterException(500, 'something went wrong'),
]) {
  var calls = 0;
  return (_) async {
    if (++calls == 1) throw error;
    return 'Hello!';
  };
}

/// The texts of the messages [state] shows.
List<String> textsOf(AgentSessionState state) => [
  for (final message in state.messages.value) message.text,
];
