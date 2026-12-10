/// Internal APIs shared between `stream_agents_core` and the sibling `stream_agents_ui` and
/// `stream_agents_voice` Flutter packages.
///
/// Not part of the public API; may change without notice between releases.
// ignore_for_file: invalid_export_of_internal_element
library;

export 'src/state/agent_session_controller.dart' show AgentSessionControllerInternal;

export 'src/agent_session.dart' show CameraHandler, CameraPicture;
export 'src/device_watch.dart' show DeviceSignals, NoopDeviceSignals, deviceSignals;
export 'src/live_value.dart' show LiveValueController;
export 'src/recovery.dart'
    show
        Background,
        DeviceSignal,
        Foreground,
        GraceOver,
        NetworkAvailable,
        NetworkLost,
        Settled,
        Watching;
export 'src/chat/channel_sync.dart' show AIChannelSync;
