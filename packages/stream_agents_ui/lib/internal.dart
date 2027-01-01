/// Internal APIs shared between `stream_agents_ui` and sibling packages such as
/// `stream_agents_voice`, `stream_agents_a2ui` and `stream_agents_openui`.
///
/// Not part of the public API; may change without notice between releases.
// ignore_for_file: invalid_export_of_internal_element
library;

export 'package:stream_core_flutter/core.dart'
    show
        StreamBadgeNotification,
        StreamButton,
        StreamButtonSize,
        StreamButtonStyle,
        StreamButtonThemeStyle,
        StreamButtonType;

export 'src/chat/ai_message_parts.dart' show uiPartFromTurnUI;
export 'src/flutter/voice_activity.dart' show VoiceActivity, voiceActivity;
export 'src/state/agent_session_controller.dart' show AgentSessionControllerInternal;
export 'src/ui/ai_tool_call_view.dart' show ToolCallDefaults;
export 'src/ui/call_time.dart' show formatCallTime;
export 'src/ui/contrast.dart' show contrastingForeground;
export 'src/ui/generative_ui/openable_link.dart' show isOpenableLink;
export 'src/ui/reduce_motion.dart' show isMotionReduced;
export 'src/ui/tool_approval_card.dart' show ToolApprovalDefaults;
export 'src/ui/translations_for_locale.dart' show translationsForLocale;
