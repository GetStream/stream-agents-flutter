# Working on the Dart SDK

How the package is built, tested and released, and what it depends on. Using it is in the [README](README.md).

## Package areas

Inside each package, internal areas are strictly separated under `lib/src/<area>/` and checked by
`tool/check_boundaries.dart`:

| Package & Area | Role |
| --- | --- |
| `stream_agents_ui` / `chat` | Reading the conversation's Stream Chat channel with a client of its own on `stream_core` (`ChatConnection`, `ChatChannel`), `AIMessage`, `MessagePart`, `AISource`, `AIUIPart`, `ComposerAttachment`, `ChatOption`, and `LiveUI` |
| `stream_agents_ui` / `flutter` | Flutter app-lifecycle + connectivity reconnection (`StreamAgentsFlutter.ensureInitialized()`) and `FileGuestStore` |
| `stream_agents_ui` / `state` | Unified Flutter state holders (`AgentSessionController`, `AIConversationListController`, `MessageComposerController`) |
| `stream_agents_ui` / `ui` | Self-contained Material 3 chat UI: `AgentSessionView`, `MessageList`, `MessageComposer`, `AgentSessionBuilder`, `AIMarkdownBody`, `CodeBlockView`, `AIMathView`, `StreamingMessageView`, `StreamingReasoningView`, `ToolApprovalCard`, `ToolAuthorizationCard`, `ToolCallsPanel`, `SuggestionsView`, `SourcesRow`, `SessionErrorState`, `OfflineBanner`, `AITheme`, and `AITranslations`; in `generative_ui/`, the host of generated UI (`AIUIHost`, `AIUIView`, `AIUIComponent`, `AIUIRenderer`) |
| `stream_agents_a2ui` | The A2UI 1.0 renderer (`A2UIRenderer`, `A2UICatalog`, `A2UITheme`): a copy of Stream Chat's Flutter A2UI package, drawn with Stream's design system (`stream_core_flutter`); `core` alone uses `a2ui_core`. See its [DEVELOPMENT.md](packages/stream_agents_a2ui/DEVELOPMENT.md) |
| `stream_agents_openui` | The OpenUI Lang 1.0 renderer (`OpenUIRenderer`, `OpenUILibrary`, `OpenUITheme`): a copy of Stream Chat's Flutter OpenUI package, drawn with Stream's design system (`stream_core_flutter`, `stream_core`); `chart` alone uses `fl_chart` and imports nothing else from the package. See its [DEVELOPMENT.md](packages/stream_agents_openui/DEVELOPMENT.md) |
| `stream_agents_a2ui_conformance`, `stream_agents_openui_conformance` | Unpublished: the upstream conformance suites, run against the renderers |
| `stream_agents_voice` / `rtc` | Stream Video call lifecycle (`VoiceSession`), camera capture, smoothed speaker detection, `VoiceAgentState`, `VoicePresence`, and paced `VoiceCaptionTracker` |
| `stream_agents_voice` / `state` | Unified voice state holder (`VoiceController`) and `session.voice` (`AgentSessionVoice`) handoff |
| `stream_agents_voice` / `ui` | Drop-in voice screen (`VoiceView`), GLSL visualizers (`VoiceGlow`, `VoiceWave`), headless builder (`VoiceBuilder`), voice theming (`VoiceTheme`), and building blocks (`VoiceIndicator`, `VoiceControls`, `VoiceCameraPreview`, `VoiceCaptions`, `VoiceToolApprovalCard`), and `VoiceTranslations` |

## Translations

Every text a view draws or reads out that the agent didn't write comes from `AITranslations`
(`stream_agents_ui`) or `VoiceTranslations` (`stream_agents_voice`), never a literal. Each is an
abstract class with an English `Default…`, a `…Scope` (an `InheritedTheme`) and a `…Delegate`
keyed by `Locale.toString()`, as the generative UI renderers' `OpenUITranslations` and
`A2UITranslations` are. A text with a value is a method (`thoughtFor(Duration)`,
`workingOn(List<String>)`) so each language orders it.

`chat`, `state` and `rtc` have no `BuildContext`, so they publish what happened as a value
(`AIAgentActivity.skills`, `VoicePresence` with `VoiceController.isJoined`) and the views say it.
`ai_translations_test.dart` and `voice_translations_test.dart` render the views under translations
that mark every text, and fail on any text they show unmarked.

The English wording follows the string tables of the Agents SDKs in `GetStream/agents`
(`sdks/`), so an app says the same thing on every platform. What the agent or router wrote (a
tool's display title, an error's message) is shown as written; a tool's name without a title is
put in words (`get_weather` reads as "Get weather").

## Local Development

The repository is a pub workspace managed with [Melos](https://melos.invertase.dev). Run commands
from the repository root:

```shell
# Install Melos, then resolve dependencies across the pub workspace
dart pub global activate melos
melos bootstrap

# Static analysis, package boundaries and formatting, as CI runs them
melos run lint:all

# Unit and widget tests of all packages, with coverage
melos run test:all

# Only the A2UI and OpenUI Lang conformance suites (unpublished packages), which also run in
# test:all
(cd packages/stream_agents_a2ui_conformance && flutter test --tags conformance)
(cd packages/stream_agents_openui_conformance && flutter test --tags conformance)

# The apps under examples/ are outside the workspace: resolve, analyze and test them
melos run analyze:examples
melos run test:examples
```

`melos run` with no script lists them all.

## Releasing

The five published packages (`stream_agents_core`, `stream_agents_ui`, `stream_agents_a2ui`,
`stream_agents_openui` and `stream_agents_voice`) release together, at one version. The two
conformance packages are tests only and never published.

A package that isn't on pub.dev yet is published by hand first, at the release's version, and gets
automated publishing turned on, before the release is tagged: `release_publish` publishes through
OIDC, which pub.dev allows only for a package set up for it, and skips a version already published.

1. Open a pull request titled `chore(repo): release vX.Y.Z` that raises `version` in all five
   `pubspec.yaml` files (and the constraints in the root `pubspec.yaml`'s `melos` section), and
   moves each package's `## Upcoming` changelog entries under a `## X.Y.Z` heading.
2. Once it is merged, `release_tag` tags the merge commit `vX.Y.Z`.
3. The tag starts `release_publish`, which checks that every package is at that version, waits for
   approval in the `pub.dev` environment, publishes the packages to pub.dev in dependency order
   and creates the GitHub release.

### Files from GetStream/Agents

The router lives in [GetStream/Agents](https://github.com/GetStream/Agents). What this SDK is
generated and checked against is copied from there into `spec/`, and `spec/SOURCE` names the
Agents commit and the blob of each file:

| Here | In GetStream/Agents | Read by |
| --- | --- | --- |
| `spec/openapi.yaml` | `acceleration/api/openapi.yaml` | `tool/generate.dart`, `test/posture_test.dart` |
| `spec/router/sessionws.go` | `acceleration/internal/api/sessionws.go` | `test/router_names_test.dart` |
| `spec/router/tool_call_state.go` | `acceleration/internal/session/tool_call_state.go` | `test/router_names_test.dart` |
| `examples/flutter_assistant/assets/UIComponents.json` | `examples/voice_agents/assistant/UIComponents.json` | the sample |

`scripts/sync-spec.sh <agents clone> [ref]` copies them again, rewrites `spec/SOURCE` and
regenerates the client. Edit the copies only that way: `melos run check:spec` fails on a copy that
is not the blob `spec/SOURCE` records. The `Agents drift` workflow reads the same files from
Agents' `main` every working day, all from one commit, and fails when the SDK or the sample no
longer agrees with them. A failed run opens an `Agents drift` issue, or comments on the open one.

### Regenerating the OpenAPI Client

The spec in `spec/openapi.yaml` is the source of truth. Generated wire types live in
`stream_agents_core/lib/src/generated/api.dart` and are never exported directly — every public
type is hand-written.

```shell
cd packages/stream_agents_core
dart run tool/generate.dart          # regenerate
dart run tool/generate.dart --check  # verify generated output is up to date
```

### Live & Posture Integration Tests

Unit tests run offline against real loopback HTTP and WebSocket servers (no mocks). Optional live
tests in `stream_agents_core` exercise a running router and are skipped when their environment
variables are unset:

```shell
# Live session & tool-call tests against a local router
cd packages/stream_agents_core
VISION_AGENTS_URL=http://localhost:8080 \
VISION_AGENTS_CUSTOMER_ID=examples \
VISION_AGENTS_AGENT=simple_voice_ai \
  dart test -t live

# Keyed-router client posture verification (see https://github.com/GetStream/agents/tree/main/sdks/js/README.md for router setup)
INTEGRATION_ROUTER_URL=http://localhost:8099 \
INTEGRATION_ROUTER_KEY=vak_... \
INTEGRATION_ROUTER_SECRET=vas_... \
  dart test -t live test/keyed_router_posture_test.dart
```
