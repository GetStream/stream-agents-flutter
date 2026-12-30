/// The pure-Dart client and state layer for Stream Agents.
///
/// Start from [StreamAgents]. The generated wire types are not exported: everything here is
/// hand-written, so the spec can change without breaking a caller.
library;

export 'package:stream_core/stream_core.dart'
    show
        StateEmitter,
        StreamLogConfig,
        StreamLogFilter,
        StreamLogHandler,
        StreamLogPriority,
        StreamLogRecord,
        StreamLogger;

export 'src/agent_event.dart';
export 'src/agent_session.dart' hide CameraHandler, CameraPicture, Reconnection;
export 'src/audio_notes.dart';
export 'src/backend.dart' hide expireBackendToken, streamClient, userAgent;
export 'src/conversation.dart';
export 'src/errors.dart' hide described, withoutCredentials;
export 'src/guests.dart' show GuestStore, MemoryGuestStore, guestStorageKey;
export 'src/models.dart';
export 'src/router.dart';
export 'src/scheduled_tasks.dart' show ScheduledTasks;
export 'src/sessions.dart' show Responses, Sessions;
export 'src/stream_agents.dart';
export 'src/tools.dart' hide runCall, toolFailure;
export 'src/turn_message.dart';
