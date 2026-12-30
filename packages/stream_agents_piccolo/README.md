# stream_agents_piccolo

Voice calls with Stream Agents over [PiccoloRTC](https://github.com/GetStream/PiccoloRTC), for Android and iOS apps.

The package lives in this repository for now and is not released.

It has the API of [`stream_agents_voice`](../stream_agents_voice): `VoiceSession`, `VoiceController`, `session.voice`, `VoiceView` and the widgets it is made of, the camera the agent looks through, and everything `stream_agents_ui` exports. An app's code is the same with either package.

## Requirements

- Flutter 3.44 or newer.
- Android 7 or newer (`minSdk 24`).
- iOS 15 or newer, with Swift Package Manager. A simulator needs an Apple silicon Mac, and a simulator build has to name its device (`flutter run -d <simulator>`).

Calls work in Android and iOS apps. In a browser or a desktop app, joining one sets `VoiceSession.failure` to a `ConfigurationException`: `stream_agents_voice` has calls there.

## Use

Until the package is released, an app depends on it from a checkout of this repository, by path, with an override for each package it is built on:

```yaml
dependencies:
  stream_agents_piccolo:
    path: <checkout>/packages/stream_agents_piccolo

dependency_overrides:
  stream_agents_core:
    path: <checkout>/packages/stream_agents_core
  stream_agents_ui:
    path: <checkout>/packages/stream_agents_ui
  stream_agents_voice_internal:
    path: <checkout>/packages/stream_agents_voice_internal
  stream_piccolo_flutter:
    path: <checkout>/packages/stream_piccolo_flutter
```

```dart
import 'package:stream_agents_piccolo/stream_agents_piccolo.dart';
```

The package registers its calls when the app starts, and the app needs no WebRTC plugin.

### What the app declares

- Android: `CAMERA` for the camera, and `POST_NOTIFICATIONS` for the notification of a call in the background.
- iOS: `NSMicrophoneUsageDescription`, `NSCameraUsageDescription` for the camera, and `audio` in `UIBackgroundModes` for a call to go on while the app is in the background.

Joining a call asks the person for the microphone, also when it is joined muted. When they do not allow it the join fails, and `VoiceSession.failure` is a `TransportException`.

A call that loses its connection keeps joining again, however long the device is offline. It ends when the call is over, when Stream refuses this device, or when the agent has left.

## With stream_agents_voice

An app with both packages calls over PiccoloRTC on Android and iOS, and over WebRTC everywhere else.

To pick one yourself, call the package's register function. It holds for the calls made after it:

```dart
import 'package:stream_agents_piccolo/register.dart';

void usePiccolo() => streamAgentsPiccoloRegister();
```

`streamAgentsVoiceRegister()` in `package:stream_agents_voice/register.dart` picks WebRTC. Where PiccoloRTC has no calls, a call made after `streamAgentsPiccoloRegister()` fails with a `ConfigurationException`.
