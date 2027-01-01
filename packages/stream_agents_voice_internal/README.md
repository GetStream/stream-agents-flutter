# stream_agents_voice_internal

What the voice packages of Stream Agents share. Apps do not depend on it: they add [`stream_agents_voice`](../stream_agents_voice) for calls over WebRTC or [`stream_agents_piccolo`](../stream_agents_piccolo) for calls over PiccoloRTC, and each exports everything an app uses from here.

The package lives in this repository for now and is not released.

## What it holds

- The voice session, controller and views (`VoiceSession`, `VoiceController`, `VoiceView` and the widgets it is made of), their themes and translations, and the shaders of the visualizers.
- The camera the agent looks through, and on Android the service that keeps a call's microphone on in the background. This is the package's native code, on Android and iOS.
- What a call engine is written against. A call engine is a package that carries a call's audio.

## Libraries

| Library | What it is for |
| --- | --- |
| `stream_agents_voice_internal.dart` | What an app sees. An engine package exports it from its own library. |
| `engine.dart` | What an engine uses: `VoiceCallJoining`, which its call implements, `VoiceCallBuilder`, where it registers what makes one, helpers it may use (`CallCoordinator`, `CallHost`, `CallService`, `retryBackoff`, `randomUuid`), and `BackendCallHost` for its tests. |

Only engine packages import this package, which `tool/check_boundaries.dart` checks.

## A call engine

An engine package:

- Has a call that implements `VoiceCallJoining`, and a `VoiceCallMake` that makes one from a `CallHost`.
- Registers it when the app starts, from a class its `pubspec.yaml` names as `dartPluginClass` (and as the `web` plugin class for a browser): `VoiceCallBuilder.registerIfNeeded(make)` to be the engine unless the app has another, or `VoiceCallBuilder.make = make` to replace it.
- Exports `stream_agents_voice_internal.dart` from its own library, so an app imports one package.
- Has a `register.dart` library with one function that sets `VoiceCallBuilder.make`, for an app with more than one engine to pick it.

`stream_agents_voice` registers with `registerIfNeeded` on every platform, and `stream_agents_piccolo` sets `make` on Android and iOS. So an app with both joins over PiccoloRTC there and over WebRTC everywhere else, whichever registers first.

`flutter test` does not run that registration, so a test registers its engine itself. `test/support` has fakes an engine's tests can import by relative path: `fake_router.dart`, `fake_call_server.dart` (the coordinator's answers) and `fake_voice_call.dart`.

Without an engine in the app, joining a call sets `VoiceSession.failure` to a `ConfigurationException` that names the two packages.
