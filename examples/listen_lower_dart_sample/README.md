# listen_lower_dart_sample

An experiment, not something to merge. It answers one question: what happens to an integrator app on an older Flutter when `stream_agents_core` moves `AgentSessionController` onto `package:listen` and raises its floor to the Dart version that ships it?

## What this branch changes

- **`packages/stream_agents_core`**: `sdk: ^3.14.0` (Flutter 3.50, the first Flutter whose `foundation.dart` re-exports `ChangeNotifier`, `Listenable`, `ValueListenable` and `ValueNotifier` from `package:listen`).
  - `AgentSessionController`, `MessageComposerController` and the chat models moved here from `stream_agents_ui`.
  - They are built on `package:listen` instead of `package:flutter/foundation.dart`.
  - The controller keeps its conversation in a Stream Chat channel, so core now depends on `stream_chat` (pure Dart) as well.
- **`packages/stream_agents_ui`**: re-exports core's controller, keeps the Flutter-only parts, and mirrors the composer's draft into its own `TextEditingController`.
- **This sample**: an app that declares `sdk: ^3.12.0` and `flutter: ">=3.44.0"` (today's floor of Stream's Flutter SDKs), is pinned to Flutter 3.44.0 in `.fvmrc`, and uses the controller the usual way: `ValueListenableBuilder(valueListenable: controller.messages, …)`.

## Run it

From this folder:

```bash
fvm flutter pub get
```

`.fvmrc` makes that Flutter 3.44.0. To try other versions without changing the pin:

```bash
fvm spawn 3.47.9 pub get
```

```bash
fvm spawn 3.50.2 pub get && fvm spawn 3.50.2 test
```

## What you should see

| Flutter | `pub get` | `analyze` | `test` |
| --- | --- | --- | --- |
| 3.44.0 (the pin) | ❌ see below | – | – |
| 3.47.9 | ❌ same, with `3.13.7` | – | – |
| 3.50.2 | ✅ | ✅ apart from two infos ¹ | ✅ |

On 3.44.0:

```
The current Dart SDK version is 3.12.0.

Because listen_lower_dart_sample depends on stream_agents_core from path which requires SDK version ^3.14.0, version solving failed.

You can try the following suggestion to make the pubspec resolve:
* Try using the Flutter SDK version: 3.50.2.
```

1. Flutter 3.50 deprecates `package:flutter/material.dart` in favour of `package:material_ui`, so `flutter analyze` reports two infos and exits with 1. That isn't related to `listen`. The sample keeps the import an app on 3.44 would have. Use `--no-fatal-infos` to ignore them.

The workspace itself also needs Flutter 3.50 now: `flutter pub get` at the repository root fails on 3.44 with `Because stream_agents_core requires SDK version ^3.14.0, version solving failed.` On 3.50.2, core's, ui's and voice's tests pass.

`LISTEN_EXPERIMENT.md` next to this README explains why the floor can't be lower, and what apps below 3.50 can and can't do with `hide`/`show` or their own `package:listen` dependency.

## Known gaps

- `tool/check_boundaries.dart` fails: it doesn't allow `package:listen` in core, or ui's new `internal.dart` export. CI only runs on pull requests and `main`, so it doesn't run on this branch.
- Core's `dart analyze` warns that `unnecessary_await_in_return` in its `analysis_options.yaml` is deprecated on Dart 3.14.
- Photo attachments in ui need `encodePhotos: Photos.trySources` passed to the controller, because photo encoding uses `dart:ui` and stays in ui.
