# What happens to apps when the SDK requires the Dart version that ships `listen`

The setup: `stream_agents_core` declares `sdk: ^3.14.0`. Dart 3.14 is Flutter 3.50, the first Flutter whose `foundation.dart` re-exports `ChangeNotifier`, `Listenable`, `ValueListenable` and `ValueNotifier` from `package:listen`. Core uses `listen` for `AgentSessionController`. ui and voice depend on core.

Everything below was run on Flutter 3.44.0, 3.47.9 and 3.50.2 with small test apps, written while making this branch.

## Apps on Flutter 3.50 or newer: everything works

- `flutter pub get`, `flutter analyze` and a widget test pass for every app constraint style:
  - `sdk: '>=3.8.0 <4.0.0'`
  - `sdk: ^3.8.0`
  - `sdk: '>=3.8.0'`
- No name clashes. The app can import `material.dart` or `foundation.dart` next to the SDK and:
  - pass the controller and its listenables to `ValueListenableBuilder`, `ListenableBuilder`, `AnimatedBuilder` and `Listenable.merge`
  - declare its own `ChangeNotifier`/`ValueNotifier` subclasses

  Flutter's classes and `listen`'s are the same classes, so this works whether or not core re-exports them.
- The Stream SDKs work alongside it: `stream_chat_flutter` 10.8.0, `stream_video_flutter` 1.8.0 and `stream_feeds` 0.6.3 resolve and test together with core and ui.

## Apps on Flutter below 3.50: blocked

How an app on 3.44 or 3.47 behaves depends on how it gets the SDK:

| How the app gets the SDK | What happens |
| --- | --- |
| Normal dependency, and its range only allows the new SDK version | `pub get` fails clearly: `The current Dart SDK version is 3.12.0. Because app depends on stream_agents_core >=0.10.0 which requires SDK version ^3.14.0, version solving failed.` |
| Range that also allows an older SDK version (`>=0.9.0 <1.0.0`, `any`) | Pub **silently keeps the older version**. The only sign is `+ stream_agents_core 0.9.0 (0.10.0 available)` |
| `^0.9.0` when the new version is 0.10.0 | Stays on 0.9.0; the range doesn't include 0.10.0 anyway |
| Flutter pinned with fvm (`.fvmrc`) | fvm keeps running Flutter 3.44, so the app gets the same failure as the first row |
| `dependency_overrides` | Resolution **skips the SDK check** and succeeds. The build then fails: `The language version 3.14 specified for the package 'stream_agents_core' is too high. The highest supported language version is 3.12.` |

The app's `environment` style (bounded, caret, no upper bound) changes none of this. Without an upper bound pub accepts the constraint as written, with no warning; only publishing a package requires the bound.

## Why the floor can't be lower

On Flutter 3.44 and 3.47, Flutter defines its own `Listenable`, `ValueListenable`, `ChangeNotifier` and `ValueNotifier`. Those are different types from `listen`'s with the same names. If core allowed those Flutter versions (`sdk: ^3.12.0`), apps would resolve and then fail to compile wherever the controller meets a Flutter widget:

```
The argument type 'ValueListenable<List<AIMessage>> (where ValueListenable is defined in …/listen-1.0.1/…)'
can't be assigned to the parameter type 'ValueListenable<List<AIMessage>> (where ValueListenable is defined in …/flutter/…)'
```

- `stream_agents_ui` itself doesn't compile there.
- If core re-exported the `listen` types, apps would also get `ambiguous_import` errors on their own `ChangeNotifier` subclasses.

The `^3.14.0` floor turns that confusing compile error into a clear resolve error.

## Can apps fix it by hiding or showing names?

No.

**With the `^3.14.0` floor**, imports never come into play:
- Below Flutter 3.50, `pub get` fails before any Dart file is compiled.
- On Flutter 3.50 or newer there is nothing to hide. If an app hides names anyway, it's harmless:
  - Hiding names the SDK doesn't export gives an `undefined_hidden_name` warning and nothing else.
  - If the SDK re-exports the `listen` types, hiding them leaves the app with Flutter's names, which are the same classes.

**If the floor were lower (`^3.12.0`)**, then on Flutter 3.44 and 3.47 hiding fixes ambiguous names but not mismatched types:

| What the app does | Result |
| --- | --- |
| `import '…stream_agents_core.dart' hide ChangeNotifier, Listenable, ValueListenable, ValueNotifier, VoidCallback;` when core re-exports them | The `ambiguous_import` errors go away, so the app's own notifier subclasses compile again. Passing the controller to Flutter widgets still fails with the error above |
| `import 'package:flutter/material.dart' hide …;` plus `import 'package:listen/listen.dart' show ValueListenable;`, then `ValueListenableBuilder(valueListenable: …)` | Still fails with the same type error. `ValueListenableBuilder` is declared inside Flutter against Flutter's own `ValueListenable`, and an import in the app's file can't change that |
| Passing a Flutter `ValueNotifier<String>` where core expects `listen`'s (the composer's `draft`) | `The argument type 'ValueNotifier<String>' can't be assigned to the parameter type 'ValueNotifier<String>?'.` |
| Plain `controller.messages.addListener(...)` with `.value` and `setState` | Compiles, with or without hiding, and a widget test passes on 3.44 and 3.47: the widget rebuilds from 1 to 3 messages after a send. It's the only kind of use that works there |

## Can apps fix it by depending on `package:listen` themselves?

No. It only moves where the error appears. `listen: ^1.0.1` resolves on Flutter 3.44, 3.47 and 3.50, since it needs only Dart 3.10.

**With the `^3.14.0` floor:**
- Below Flutter 3.50, adding `listen` doesn't lower the SDK's floor, so `pub get` still fails.
- On Flutter 3.50 or newer, everything compiles with no `hide` needed. The app can import `listen` next to `material.dart`, and its own `listen` notifiers work with Flutter widgets and with the SDK, because they're the same classes.
- On 3.50, Flutter itself depends on `listen: ^1.0.1`, so the app's `listen` constraint has to allow that version. (Inferred, not run.)

**If the floor were lower (`^3.12.0`)**, an app on Flutter 3.44 or 3.47 that builds its own state on `listen`'s classes gets these results:

| What the app does | Result |
| --- | --- |
| Imports `foundation.dart` and `listen.dart` with no `hide` | `ambiguous_import` on `ValueNotifier` |
| Passes its own `listen` `ValueNotifier<String>` to the SDK (the composer's `draft`) | Compiles |
| `Listenable.merge([controller, controller.status, appNotifier])` using `listen`'s `merge` | Compiles |
| `ListenableBuilder(listenable: appNotifier)` | `The argument type 'AppNotifier' can't be assigned to the parameter type 'Listenable'.` |
| `ValueListenableBuilder(valueListenable: appValueNotifier)` | `The argument type 'ValueNotifier<int>' can't be assigned to the parameter type 'ValueListenable<int>'.` |

So on 3.44 and 3.47, `listen` code and Flutter widgets can't share notifiers. Using `listen` makes the app's state fit the SDK but no longer fit Flutter's widgets, so the app still can't show the SDK's state in Flutter widgets.

## Takeaways

- Apps on Flutter 3.50 or newer can adopt it with no changes.
- Apps below 3.50 have to upgrade Flutter. Their `pub get` either fails with a clear SDK message or, when their version range allows it, quietly stays on the previous SDK release.
- ui and voice need `flutter: '>=3.50.0'` too, so the whole Flutter SDK moves to a 3.50 floor. That's above the 3.44 floor of today's Stream Chat and Video Flutter SDKs. Those don't block 3.50; they just still support older Flutter.
