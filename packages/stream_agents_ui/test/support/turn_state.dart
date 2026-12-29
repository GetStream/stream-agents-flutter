import 'dart:typed_data';

import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';
import 'package:stream_agents_ui/src/state/agent_session_turn_state.dart';

/// A question of the person's.
const question = AIRequestContext(text: 'Where is my order?');

/// [question] as shown until the conversation shows it.
final pendingQuestion = AIPendingMessage(
  id: 'pending-1',
  text: question.text,
  createdAt: DateTime(2026, 12, 23),
);

/// A photo attached to a question.
final photo = ComposerAttachment.fromBytes(name: 'cat.jpg', bytes: Uint8List(0));

/// Why a question could not be sent.
const sendError = ConfigurationException('the router refused the question');

/// Why the photos of a question could not be read.
const photosError = UnreadablePhotosException(['cat.jpg']);

/// Why older messages could not be loaded.
const loadOlderError = ConfigurationException('the older messages could not be loaded');

/// Why the agent failed to answer.
final agentFailure = ReportedException(context: 'llm', message: 'provider 500');

/// [question] asked with [newest] the newest message, and still waiting for the session.
AgentSessionTurnState askedAfter(String? newest) => const AgentSessionTurnState().asked(
  question,
  pending: pendingQuestion,
  messages: [if (newest != null) reply(newest)],
);

/// [question] asked with [newest] the newest message, and on its way to the agent.
AgentSessionTurnState postedAfter(String? newest) => askedAfter(newest).posted();

/// A message of the person's.
AIMessage asking(String id) => AIMessage(id: id, role: MessageRole.user, text: 'Q');

/// A reply of the agent's, still being written if [isGenerating].
AIMessage reply(String id, {bool isGenerating = false}) =>
    AIMessage(id: id, role: MessageRole.assistant, text: 'A', isGenerating: isGenerating);
