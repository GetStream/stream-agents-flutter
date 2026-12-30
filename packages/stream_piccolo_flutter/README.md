# stream_piccolo_flutter

PiccoloRTC voice calls for Flutter, on iOS and Android.

The plugin is a thin binding over the `PiccoloCall` of the [iOS](https://github.com/GetStream/PiccoloRTC/tree/main/ios) and [Android](https://github.com/GetStream/PiccoloRTC/tree/main/android/piccolo) SDKs of [PiccoloRTC](https://github.com/GetStream/PiccoloRTC). Dart configures a call, joins and leaves it, follows its state and events, and controls its audio. The audio itself never passes through Dart.

The package lives in this repository for now and is not released. It was copied from the `flutter/` folder of GetStream/PiccoloRTC, at commit `cf0fc46` of its unpublished branch `feat/flutter-plugin`.

## Requirements

- Flutter 3.44 or newer.
- iOS 15 or newer. The plugin is a Swift package, and the PiccoloRTC binary it depends on has `arm64` slices only, so simulators need an Apple silicon Mac.
  A simulator build has to name its device (`flutter run -d <simulator>`): `flutter build ios --simulator` also links for Intel and fails.
- Android 7 or newer (`minSdk 24`).

## Install

The package is not on pub.dev yet. Depend on it from this repository:

```yaml
dependencies:
  stream_piccolo_flutter:
    git:
      url: https://github.com/GetStream/stream-agents-flutter.git
      path: packages/stream_piccolo_flutter
```

### iOS

- Set the app's deployment target to iOS 15 or newer.
- Add `NSMicrophoneUsageDescription` to `Info.plist`. Joining asks for the microphone by itself.
- Add `audio` to `UIBackgroundModes` for calls that go on in the background.

### Android

- The plugin adds the Maven repository of the PiccoloRTC library to the app's build. A build that allows repositories in `settings.gradle.kts` only has to add `https://raw.githubusercontent.com/GetStream/PiccoloRTC/maven` there.
- The library's manifest brings `RECORD_AUDIO`. Ask for it with `PiccoloCall.requestMicrophonePermission()` before joining. Without it the call only listens.
- A call that goes on in the background needs a foreground service of type `microphone`, which is the app's to run.

## Use

```dart
import 'dart:convert';

import 'package:stream_piccolo_flutter/stream_piccolo_flutter.dart';

final call = PiccoloCall(
  PiccoloCallConfig(
    url: 'sfu.example.com:443',
    callCid: 'default:call-1',
    auth: PiccoloAuth.token(jwt),
  ),
);

call.states.listen((state) {
  print('${state.connection.name}: ${state.participants.length} participants');
});
call.events.listen((event) {
  if (event is ClosedEvent) print('closed: ${event.code.name}');
});

await PiccoloCall.requestMicrophonePermission();
await call.join();

await call.audio.setMuted(muted: true);
await call.sendJson('chat.message', {'text': 'hello'});
call.onEvent('chat.message').listen((data) => print(utf8.decode(data)));

await call.leave();
```

- `join()` completes once the call is attached. A call is joined once: make a new one to join again.
- `leave()` releases the native call and closes the call's streams. Call it also after a `ClosedEvent`.
- `PiccoloAuth.provider` takes a callback that the SDK asks for a token when it joins and whenever it needs a fresh one.
- `call.audio.levels` is sent to Dart only while it has a listener.
- A failure of the platform SDK is thrown as a `PiccoloException`, with the platform's own code.
- With Flutter's `ConnectionState` in the same file, import one of the two with `hide ConnectionState` or a prefix.

## Options of one platform

The two SDKs do not take the same options. Each option exists once in Dart and is ignored where it does not apply.

| Option | Applies to |
| --- | --- |
| `transportMode`, `reconnectBackoff`, `maxBackoff`, `attachTimeout`, `tokenTimeout`, `requireMediaCapable`, `statsInterval` | iOS |
| `audio.managesAudioSession`, `audio.autoPublishWhenGranted` | iOS |
| `unifiedSessionId` | Android |
| `audio.publish`, `audio.bitrate`, `audio.defaultRoute`, `audio.voiceProcessing`, `audio.manageAudioFocus` | Android |

`caPem` is a bundle of trusted roots on Android. iOS pins the first certificate in it. `CallStats.playedMs` and `underruns` come from iOS only.

## Not covered

- Custom audio adapters and drivers, and the PCM processor hook.
- A filter for automatic subscription. `AutoSubscribePolicy.all` and `none` are there.
- The low-level client: raw RTP, and publishing and subscribing by hand.
- Web and desktop.

## Example

[example/](example) joins the call of the [showcase SFU](https://github.com/GetStream/PiccoloRTC/tree/main/examples/showcase), which runs from a checkout of GetStream/PiccoloRTC:

```sh
# In a checkout of GetStream/PiccoloRTC
(cd examples/showcase/sfu && go run . -tls-hosts 10.0.2.2)

# In this repository
(cd packages/stream_piccolo_flutter/example && flutter run)
```

The iOS simulator reaches the SFU at `127.0.0.1`. An Android emulator reaches it at `10.0.2.2`, which the `-tls-hosts` flag adds to the SFU's certificate. A phone needs the SFU on the computer's LAN address, as the showcase's README describes.

## Test

The package is a member of the repository's pub workspace, so `melos run lint:all` and `melos run test:all` from the repository root cover it. On its own:

```sh
cd packages/stream_piccolo_flutter
flutter analyze
flutter test
```

The Dart tests run against a fake of the native side. The example also has a live test that joins the showcase SFU with the real plugin. It needs that SFU running from a checkout of GetStream/PiccoloRTC, and is skipped unless it is told where the SFU's control API is:

```sh
cd packages/stream_piccolo_flutter/example
flutter test integration_test -d <device> \
  --dart-define=PICCOLO_SHOWCASE_CONTROL_URL=http://127.0.0.1:14545
```

Use `http://10.0.2.2:14545` on an Android emulator. Allow the microphone first, with `xcrun simctl privacy <device> grant microphone io.getstream.piccolo.flutter.streamPiccoloFlutterExample` or `adb shell pm grant io.getstream.piccolo.flutter.stream_piccolo_flutter_example android.permission.RECORD_AUDIO`.
