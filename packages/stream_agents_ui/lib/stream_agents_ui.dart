/// The Flutter chat and UI SDK for Stream Agents.
///
/// Start from [StreamAgents] and [AgentSessionController], render conversations with [AgentSessionView],
/// [MessageList], [MessageComposer], or [AgentSessionBuilder], and persist history in Stream
/// Chat via `session.chat()`. For real-time voice and camera calls over Stream Video, add
/// `stream_agents_voice`.
library;

export 'package:stream_agents_core/stream_agents_core.dart';
// The Stream design tokens the widgets are drawn with, for an app to theme them.
export 'package:stream_core_flutter/core.dart'
    show StreamColorScheme, StreamTheme, StreamThemeExtension;
export 'src/chat/chat.dart' hide AIChannelSync;
export 'src/flutter/flutter.dart';
export 'src/state/state.dart';
export 'src/ui/ui.dart';
