/// Internal APIs shared between `stream_agents_core` and the sibling `stream_agents_ui`,
/// `stream_agents_voice_internal`, `stream_agents_voice` and `stream_agents_piccolo` Flutter
/// packages.
///
/// Not part of the public API; may change without notice between releases.
library;

export 'src/agent_session.dart' show CameraHandler, CameraPicture;
export 'src/backend.dart' show streamClient;
export 'src/device_timezone.dart' show deviceTimezone, ianaZone, noDeviceTimezone;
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
export 'src/version.dart' show packageVersion;
