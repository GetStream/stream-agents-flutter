import 'package:stream_agents_ui/src/state/agent_session_controller.dart';
import 'package:stream_agents_ui/src/state/state.dart';

/// Ends a voice call made from this device in the conversation of [controller].
void endVoiceCall(
  AgentSessionController controller, [
  VoiceCallOutcome outcome = VoiceCallOutcome.ended,
  Duration? duration,
]) => controller.voiceCallOver(outcome, duration);

/// Starts another voice call in the conversation of [controller], as far as a preview goes.
void startVoiceCall(AgentSessionController controller) => controller.openAndMarkUsed().ignore();
