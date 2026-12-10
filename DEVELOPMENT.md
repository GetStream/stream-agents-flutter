# Working on the Dart SDK

How the package is built, tested and released, and what it depends on. Using it is in the [README](README.md).

## Package areas

Inside each package, internal areas are strictly separated under `lib/src/<area>/` and checked by
`tool/check_boundaries.dart`:

| Package & Area | Role |
| --- | --- |
| `stream_agents_ui` / `chat` | Direct Stream Chat channel sync (`session.chat()`), `AIMessage`, `MessagePart`, `AISource`, `AIUIDocument`, `ComposerAttachment`, `ChatOption`, `LiveReasoning`, and `LiveUI` |
| `stream_agents_ui` / `flutter` | Flutter app-lifecycle + connectivity reconnection (`StreamAgentsFlutter.ensureInitialized()`) and `FileGuestStore` |
| `stream_agents_ui` / `state` | Unified Flutter state holders (`AgentSessionController`, `AIConversationListController`, `MessageComposerController`) |
| `stream_agents_ui` / `ui` | Self-contained Material 3 chat UI: `AgentSessionView`, `MessageList`, `MessageComposer`, `AgentSessionBuilder`, `AIMarkdownBody`, `CodeBlockView`, `AIMathView`, `StreamingMessageView`, `StreamingReasoningView`, `ToolApprovalCard`, `ToolAuthorizationCard`, `ToolCallsPanel`, `SuggestionsView`, `SourcesRow`, `SessionErrorState`, `OfflineBanner`, and `AITheme`; in `generative_ui/`, the host of generated UI (`AIUIHost`, `AIUIView`, `AIUIComponent`, `AIUIRenderer`) |
| `stream_agents_a2ui` | The A2UI 1.0 renderer (`A2UIRenderer`, `A2UICatalog`, `A2UITheme`): a copy of Stream Chat's Flutter A2UI package, drawn with Stream's design system (`stream_core_flutter`); `core` alone uses `a2ui_core`. See its [DEVELOPMENT.md](packages/stream_agents_a2ui/DEVELOPMENT.md) |
| `stream_agents_openui` | The OpenUI Lang 1.0 renderer (`OpenUIRenderer`, `OpenUILibrary`, `OpenUITheme`): a copy of Stream Chat's Flutter OpenUI package, drawn with Stream's design system (`stream_core_flutter`, `stream_core`); `chart` alone uses `fl_chart` and imports nothing else from the package. See its [DEVELOPMENT.md](packages/stream_agents_openui/DEVELOPMENT.md) |
| `stream_agents_a2ui_conformance`, `stream_agents_openui_conformance` | Unpublished: the upstream conformance suites, run against the renderers |
| `stream_agents_voice` / `rtc` | Stream Video call lifecycle (`VoiceSession`), camera capture, smoothed speaker detection, `VoiceAgentState`, `VoicePresence`, and paced `VoiceCaptionTracker` |
| `stream_agents_voice` / `state` | Unified voice state holder (`VoiceController`) and `session.voice` (`AgentSessionVoice`) handoff |
| `stream_agents_voice` / `ui` | Drop-in voice screen (`VoiceView`), GLSL visualizers (`VoiceGlow`, `VoiceWave`), headless builder (`VoiceBuilder`), voice theming (`VoiceTheme`), and building blocks (`VoiceIndicator`, `VoiceControls`, `VoiceCameraPreview`, `VoiceCaptions`, `VoiceToolApprovalCard`) |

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

1. Open a pull request titled `chore(repo): release vX.Y.Z` that raises `version` in all five
   `pubspec.yaml` files (and the constraints in the root `pubspec.yaml`'s `melos` section), and
   moves each package's `## Upcoming` changelog entries under a `## X.Y.Z` heading.
2. Once it is merged, `release_tag` tags the merge commit `vX.Y.Z`.
3. The tag starts `release_publish`, which checks that every package is at that version, waits for
   approval in the `pub.dev` environment, publishes the packages to pub.dev in dependency order
   and creates the GitHub release.

### Regenerating the OpenAPI Client

> **Not wired up in this repository yet.** The generator and the spec tests
> (`test/posture_test.dart`, `test/router_names_test.dart`, which are skipped) read the spec and
> router sources from a [GetStream/Agents](https://github.com/GetStream/agents) checkout.

The OpenAPI spec at [`acceleration/api/openapi.yaml`](https://github.com/GetStream/agents/tree/main/acceleration/api/openapi.yaml) is the
source of truth. Generated wire types live in `stream_agents_core/lib/src/generated/api.dart` and
are never exported directly — every public type is hand-written.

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
