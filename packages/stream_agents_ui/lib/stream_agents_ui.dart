/// The Flutter chat and UI SDK for Stream Agents.
///
/// Start from [StreamAgents] and [AgentSessionController], render conversations with [AgentSessionView],
/// [MessageList], [MessageComposer], or [AgentSessionBuilder], with history kept in Stream Chat.
/// For real-time voice and camera calls over Stream Video, add
/// `stream_agents_voice`.
library;

export 'package:stream_agents_core/stream_agents_core.dart';
export 'package:stream_core_flutter/core.dart'
    show StreamColorScheme, StreamTheme, StreamThemeExtension;
export 'src/chat/chat.dart'
    hide
        AIChannelSync,
        debugPartIssueReporter,
        debugResetPartIssues,
        isChatServerAnswer,
        reportPartIssue,
        reportPartIssueOnce,
        reportingFailure;
export 'src/flutter/flutter.dart' hide SpeechPhase, SpeechRecognizer, VoiceActivity, voiceActivity;
export 'src/state/state.dart' hide VoiceCallAnchor;
export 'src/ui/ui.dart';
