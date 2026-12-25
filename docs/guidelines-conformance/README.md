# Conformance report

Where the code doesn't follow [`STYLE_GUIDE.md`](../../STYLE_GUIDE.md),
[`TESTING.md`](../../TESTING.md), and
[`style_guides/API_DESIGN.md`](../../style_guides/API_DESIGN.md) yet. It is the working list for bringing the
repo in line, not documentation of the SDK.

- **Baseline:** `main` at `d91f0b45`. Line numbers are from that commit and go stale; symbols are given
  where there is one.
- **How to use it:** a PR that fixes an item ticks its box, or deletes the section once it is done. The PR
  that fixes the last one deletes this folder.
- **Two kinds of findings.** 2,217 come from reading the code, 331 of them marked **breaking**:
  the fix changes public API, or what an app or a person sees. The mark on a group holds for every item in it. 2,104 more places were found by script,
  grouped by file.
- **S, M, L** is the size of the fix.
- Findings from reading were checked by sampling, not one by one. When one turns out to be wrong, delete it.

| Package | Report |
|---|---|
| `stream_agents_core` | [core.md](core.md) |
| `stream_agents_ui` | [ui.md](ui.md) |
| `stream_agents_voice` | [voice.md](voice.md) |
| `stream_agents_a2ui` and its conformance suite (a port) | [a2ui.md](a2ui.md) |
| `stream_agents_openui` and its conformance suite (a port) | [openui.md](openui.md) |
| Apps under `examples/` | [examples.md](examples.md) |

## Bugs found on the way

These are wrong whatever the style, and each was confirmed in the code. They are worth fixing first.

- [ ] **Conversation list stuck loading.** `AIConversationListController.delete` cancels a load in flight but leaves
  `isLoading` or `isLoadingMore` true, so `loadMore` does nothing until the next `reload`.
  (`stream_agents_ui/lib/src/state/ai_conversation_list_controller.dart:146`)
- [ ] **An app's bug looks like a lost connection.** Whatever the app's `requestBuilder` throws is published as a
  `TransportException`, without its stack trace. (`stream_agents_ui/lib/src/state/agent_session_controller.dart:836`)
- [ ] **Tools run with empty arguments.** Arguments that aren't a JSON object become `{}` and the tool runs anyway.
  (`stream_agents_core/lib/src/agent_event.dart:547`, `agent_session.dart:1318`)
- [ ] **The same in OpenUI.** A `Query` whose arguments aren't an object, and a `Mutation` whose arguments evaluate to
  null, call their tool with `{}`. (`stream_agents_openui/lib/src/core/runtime/query_manager.dart:281`,
  `openui_runtime.dart:666`)
- [ ] **Arrows point the wrong way in right-to-left apps.** The table pager, carousel, list rows, and follow-ups swap icons
  that already mirror themselves. (`stream_agents_openui/lib/src/library/components/openui_tables.dart:215`, `:232`,
  `openui_disclosures.dart:597`, `:623`, `openui_lists.dart:100`, `:166`)
- [ ] **Leaving a call can fail unnoticed.** Every error of ending, leaving, or stopping voice is dropped.
  (`stream_agents_voice/lib/src/state/voice_controller.dart:501`)
- [ ] **English in every language.** "Image: …" in replies, "This value could not be checked." in A2UI fields, and "Please try
  connecting … again.", which is sent as the person's own message.
  (`stream_agents_ui/lib/src/ui/ai_markdown_image_loading.dart:95`, `state/agent_session_controller.dart:745`,
  `stream_agents_a2ui/lib/src/core/a2ui_checks.dart:59`)
- [ ] **Retry depends on the router's wording.** Whether a failed sign-in can be retried is decided by two exact English
  sentences when it has no status. (`stream_agents_ui/lib/src/chat/ai_message_parts.dart:768`)
- [ ] **Controls without a name for screen readers.** The button that clears the chosen chat option, and sent photos.
  (`stream_agents_ui/lib/src/ui/composer_controls.dart:105`, `user_message_item.dart:157`)
- [ ] **Call buttons and captions are labeled twice.** A `Semantics` label wraps a widget that already has its own.
  (`stream_agents_voice/lib/src/ui/voice_view.dart:717`, `voice_captions.dart:255`)
- [ ] **The suggestion deck ignores reduced motion**, and its cards don't mirror in right-to-left layouts.
  (`stream_agents_ui/lib/src/ui/suggestion_card_deck.dart:185`, `:987`)
- [ ] **A test hook is public API.** `routerHangsUpTimeout`, a mutable global, is exported from `stream_agents_core`.
  (`stream_agents_core/lib/src/agent_session.dart:1464`)
- [ ] **The instructions of OpenUI's standard library contradict themselves.** One line tells the model `Buttons` is the third
  argument of `Form`, another says the second, which is right. The default chat library is not affected. (`stream_agents_openui/lib/src/core/library/schemas/standard_library.dart:252`, `:451`)
- [ ] **The `stream_agents_ui` example doesn't start.** It passes no `apiKey`, so building the client throws an
  `ArgumentError`. (`stream_agents_ui/example/main.dart:30`)

## Tooling

- [ ] The root `analysis_options.yaml` formats at 100 columns and doesn't preserve trailing commas. At 120 with trailing
  commas preserved everywhere, `dart format` changes about a quarter of the files.
- [ ] `examples/flutter_assistant` and `examples/widgetbook` set 100 themselves, and `examples/flutter_demo` sets nothing,
  so it gets the formatter's default of 80.
- [ ] `tool/check_boundaries.dart` requires `package:` imports between the areas of `stream_agents_ui` and
  `stream_agents_voice`. It has to accept relative ones, and still see which area they reach.
- [ ] The two renderer packages have a lint list of their own instead of including the root one. It turns on
  `always_use_package_imports` and `prefer_asserts_with_message`, which the guide contradicts, and leaves the strict
  language modes off.
- [ ] No golden setup: `alchemist`, `test/flutter_test_config.dart`, the `golden` tag, the `.gitignore` entry, and the
  `update_goldens` workflow.
- [ ] `stream_agents_core` has no way to report dropped input, as it has no `debugPrint`. It needs one that reaches the app.

## Decisions needed

- **Wrapped `=>` bodies** (101 findings, most of them one per file). The shared rule asks for a block whenever a body
  wraps. This repo uses `=>` for widget trees, `toJson`, and `switch` almost everywhere. Either convert, or propose an
  exemption to the shared rule.
- **One behavior per test** (226 findings). Splitting them all multiplies the number of tests, many with a server to set up.
  Consider splitting only where a failure would be hard to place.
- **Tests that reach into `lib/src/`** (213 findings). Some parser, chart, and call behavior can't be produced from outside.
  Decide which of these stay internal.
- **Widgets without a class modifier.** 60 public widgets are plain classes, as in our other Flutter SDKs. The shared guide
  asks for `final` by default; they are not listed one by one.
- **Private constants without `_k`** (157 places), where the same packages also use `_k`.

## Accepted for now

- `AgentsException` is `sealed` and still gains cases. To be revisited before the first major release.
- Replaceable parts are builder slots until component factories are introduced.
- The generated-UI contract is shared with the other Agents SDKs, so its shape doesn't change here alone:
  - `stream_agents_ui/lib/src/chat/ai_message.dart:188` `AIUIAction.json`: The getter copies the whole payload deeply on every read. A toJson() method would say so.
  - `stream_agents_ui/lib/src/chat/ai_message.dart:198` `AIUIAction.customData`: The getter copies the whole payload deeply on every read, through json.
  - `stream_agents_ui/lib/src/ui/generative_ui/ai_ui_component.dart:48` `AIUIComponent`: A public class with no class modifier, so anyone can extend and implement it. Choose `final`, `base` or `interface`.
  - `stream_agents_ui/lib/src/ui/generative_ui/ai_ui_component_context.dart:3` `AIUIEventEmitter`: The callback or builder takes several values, so the next one is a breaking change. Pass one details or props object.
  - `stream_agents_ui/lib/src/ui/generative_ui/ai_ui_component_definition.dart:94` `AIUIComponentDefinition.parametersSchema`: Each read builds a new schema with a deep copy of every parameter type.
  - `stream_agents_ui/lib/src/ui/generative_ui/ai_ui_host.dart:20` `AIUILinkOpener`: Returns void, so the host cannot learn whether the app opened the link, which openUrl then reports as opened.
  - `stream_agents_ui/lib/src/ui/generative_ui/ai_ui_host.dart:25` `AIUIHosting`: A public class with no class modifier, so anyone can extend and implement it. Choose `final`, `base` or `interface`.
  - `stream_agents_ui/lib/src/ui/generative_ui/ai_ui_host.dart:283` `AIUIHost.capabilities`: Each read asks every renderer, sorts the tools and deep-copies the result, as its dartdoc says. That is a method.
  - `stream_agents_ui/lib/src/ui/generative_ui/ai_ui_host.dart:392` `AIUIToolException`: A runtime failure the caller handles is its own Exception type rather than an AgentsException, so code catching AgentsException misses it.
  - `stream_agents_ui/lib/src/ui/generative_ui/ai_ui_host.dart:423` `AIUIView.canShow`: Reading the getter can create the renderer's engine and build the reply's widget, and reports what the engine throws. It is called while grouping turns in MessageList. Make it a method, or a check without side effects.
  - `stream_agents_ui/lib/src/ui/generative_ui/ai_ui_renderer.dart:12` `AIUIRenderer`: A public class with no class modifier, so anyone can extend and implement it. Choose `final`, `base` or `interface`.
  - `stream_agents_ui/lib/src/ui/generative_ui/ai_ui_renderer.dart:34` `AIUIEngine`: A public class with no class modifier, so anyone can extend and implement it. Choose `final`, `base` or `interface`.

## Suggested order

1. **Bugs**, one small PR each.
2. **Tooling**: the lint configuration of the renderers, the boundary check, the golden setup.
3. **Formatting and imports**, in one PR with nothing else in it, once the open pull requests are merged: it touches files
   of nearly all of them. List the commit in `.git-blame-ignore-revs`.
4. **Docs and comments**, a PR per package. No behavior changes, easy to review.
5. **Errors**, a PR per package: lost stack traces, swallowed failures, dropped input.
6. **Widgets**: tokens, translations, semantics, right-to-left, reduced motion, together with the goldens and the
   right-to-left tests that prove them.
7. **Tests**: self-contained setup, file splits, names.
8. **Breaking API changes**, collected for one release before the first major, with the deprecations before them.

## Counts from reading

| Rule | core | ui | voice | a2ui | openui | examples | All |
|---|---:|---:|---:|---:|---:|---:|---:|
| [One behavior per test](../../TESTING.md#one-behavior-per-test) | 91 | 56 | 29 | 16 | 27 | 7 | 226 |
| [Test through the public API](../../STYLE_GUIDE.md#test-through-the-public-api) | 10 | 30 | 4 | 72 | 97 |  | 213 |
| [Errors vs exceptions](../../STYLE_GUIDE.md#errors-vs-exceptions) | 23 | 39 | 13 | 10 | 25 | 9 | 119 |
| [`group` is for shared preconditions, not for organizing a file](../../TESTING.md#group-is-for-shared-preconditions-not-for-organizing-a-file) | 25 | 38 | 13 | 2 | 27 | 8 | 113 |
| [Use braces for long function bodies](../../STYLE_GUIDE.md#use-braces-for-long-function-bodies) | 14 | 33 | 9 | 5 | 24 | 16 | 101 |
| [Component structure](../../STYLE_GUIDE.md#component-structure) |  | 41 | 8 | 11 | 23 | 15 | 98 |
| [Theme system](../../STYLE_GUIDE.md#theme-system) |  | 24 | 8 | 27 | 5 | 18 | 82 |
| [Public docs describe the contract, not implementation](../../STYLE_GUIDE.md#public-docs-describe-the-contract-not-implementation) | 9 | 26 | 14 | 2 | 11 | 3 | 65 |
| [Dartdoc-specific requirements](../../STYLE_GUIDE.md#dartdoc-specific-requirements) | 4 | 1 |  | 7 | 39 |  | 51 |
| [Avoid abbreviations](../../STYLE_GUIDE.md#avoid-abbreviations) | 6 | 15 | 5 | 1 | 17 | 7 | 51 |
| [Avoid magic numbers](../../STYLE_GUIDE.md#avoid-magic-numbers) |  | 15 | 3 | 1 | 29 | 2 | 50 |
| [Public libraries](../../STYLE_GUIDE.md#public-libraries) | 9 | 24 | 9 | 1 | 2 |  | 45 |
| [Avoid `if` chains or `?:` with enum values](../../STYLE_GUIDE.md#avoid-if-chains-or--with-enum-values) | 4 | 20 | 4 | 7 | 9 | 1 | 45 |
| [Name tests based on the behavior being tested](../../TESTING.md#name-tests-based-on-the-behavior-being-tested) | 11 | 9 | 6 | 2 | 13 | 3 | 44 |
| [Avoid double negatives in APIs](../../STYLE_GUIDE.md#avoid-double-negatives-in-apis) | 6 | 11 | 1 | 12 | 11 | 2 | 43 |
| [Provide sample code](../../STYLE_GUIDE.md#provide-sample-code) | 7 | 28 | 6 |  | 1 |  | 42 |
| [Pass callbacks and builders a single details object](../../style_guides/API_DESIGN.md#pass-callbacks-and-builders-a-single-details-object) | 7 | 23 | 6 | 2 | 1 |  | 39 |
| [Prefer more test files, avoid long test files](../../STYLE_GUIDE.md#prefer-more-test-files-avoid-long-test-files) | 3 | 13 | 3 | 8 | 11 | 1 | 39 |
| [Naming rules for callbacks and typedefs](../../STYLE_GUIDE.md#naming-rules-for-callbacks-and-typedefs) | 3 | 22 | 2 | 5 | 1 | 4 | 37 |
| [Icons](../../STYLE_GUIDE.md#icons) |  | 5 | 1 | 9 | 9 | 13 | 37 |
| [Order other class members in a way that makes sense](../../STYLE_GUIDE.md#order-other-class-members-in-a-way-that-makes-sense) | 3 | 10 | 2 | 10 | 6 | 4 | 35 |
| [Getters should be cheap](../../STYLE_GUIDE.md#getters-should-be-cheap) | 6 | 5 | 4 | 5 | 13 | 1 | 34 |
| [Avoid useless documentation](../../STYLE_GUIDE.md#avoid-useless-documentation) | 8 | 13 | 5 | 4 | 2 |  | 32 |
| [Make each test entirely self-contained](../../STYLE_GUIDE.md#make-each-test-entirely-self-contained) | 6 | 15 | 1 | 3 | 3 | 4 | 32 |
| [Minimize inline comments](../../STYLE_GUIDE.md#minimize-inline-comments) | 2 | 3 | 4 | 8 | 13 |  | 30 |
| [Avoid secret (or global) state](../../STYLE_GUIDE.md#avoid-secret-or-global-state) | 7 | 4 | 2 | 2 | 5 | 6 | 26 |
| [Prefer early returns](../../STYLE_GUIDE.md#prefer-early-returns) | 6 | 7 | 2 | 4 | 6 | 1 | 26 |
| [Only include relevant details in a test](../../TESTING.md#only-include-relevant-details-in-a-test) | 1 | 5 | 1 | 15 | 1 | 1 | 24 |
| [Layers](../../STYLE_GUIDE.md#layers) | 14 | 1 | 1 | 3 | 4 |  | 23 |
| [Core docs must not reference UI](../../STYLE_GUIDE.md#core-docs-must-not-reference-ui) | 23 |  |  |  |  |  | 23 |
| [Override `toString` on debuggable objects](../../STYLE_GUIDE.md#override-tostring-on-debuggable-objects) | 17 | 1 |  | 2 | 2 |  | 22 |
| [No cross-framework justification in comments](../../STYLE_GUIDE.md#no-cross-framework-justification-in-comments) |  | 1 | 5 | 4 | 10 | 2 | 22 |
| [Group configuration into an options object](../../style_guides/API_DESIGN.md#group-configuration-into-an-options-object) | 8 | 12 | 1 |  |  |  | 21 |
| [Decide whether a set of values is closed before using an enum or `sealed`](../../style_guides/API_DESIGN.md#decide-whether-a-set-of-values-is-closed-before-using-an-enum-or-sealed) | 9 | 7 | 3 |  |  |  | 19 |
| [Canonical terminology](../../STYLE_GUIDE.md#canonical-terminology) | 6 | 11 | 1 |  |  |  | 18 |
| [Minimize the visibility scope of constants](../../STYLE_GUIDE.md#minimize-the-visibility-scope-of-constants) |  | 9 |  |  | 9 |  | 18 |
| [Use correct grammar](../../STYLE_GUIDE.md#use-correct-grammar) |  | 10 | 6 |  |  |  | 16 |
| [Builder slots](../../STYLE_GUIDE.md#builder-slots) |  | 13 | 3 |  |  |  | 16 |
| [Translations](../../STYLE_GUIDE.md#translations) |  | 3 |  | 4 | 6 | 3 | 16 |
| [Wrap values that might grow](../../style_guides/API_DESIGN.md#wrap-values-that-might-grow) | 5 | 4 | 1 | 1 | 2 |  | 13 |
| [Avoid duplicating state](../../STYLE_GUIDE.md#avoid-duplicating-state) | 2 | 8 | 1 |  | 2 |  | 13 |
| [Only log actionable messages to the console](../../STYLE_GUIDE.md#only-log-actionable-messages-to-the-console) |  | 6 | 1 | 3 | 1 | 2 | 13 |
| [Prefer explicit types on public APIs, avoid `dynamic`](../../STYLE_GUIDE.md#prefer-explicit-types-on-public-apis-avoid-dynamic) | 2 |  | 2 | 5 | 3 |  | 12 |
| [Be explicit about `dispose()` and the object lifecycle](../../STYLE_GUIDE.md#be-explicit-about-dispose-and-the-object-lifecycle) | 3 | 3 | 2 |  | 2 | 2 | 12 |
| [Lazy programming](../../STYLE_GUIDE.md#lazy-programming) |  | 1 | 1 |  | 9 |  | 11 |
| [Documentation](../../STYLE_GUIDE.md#documentation) | 9 |  |  |  | 1 |  | 10 |
| [Common boilerplates for `operator ==` and `hashCode`](../../STYLE_GUIDE.md#common-boilerplates-for-operator--and-hashcode) | 3 | 2 | 3 |  | 2 |  | 10 |
| [Never add timeouts, and avoid other race conditions](../../STYLE_GUIDE.md#never-add-timeouts-and-avoid-other-race-conditions) |  | 1 |  | 3 | 6 |  | 10 |
| [Leave breadcrumbs in the comments](../../STYLE_GUIDE.md#leave-breadcrumbs-in-the-comments) | 8 |  |  |  |  |  | 8 |
| [Model modes, not flags](../../style_guides/API_DESIGN.md#model-modes-not-flags) |  | 4 | 4 |  |  |  | 8 |
| [Introduce terms before using them](../../STYLE_GUIDE.md#introduce-terms-before-using-them) | 3 | 4 |  |  |  |  | 7 |
| [Dot shorthands](../../STYLE_GUIDE.md#dot-shorthands) | 1 | 6 |  |  |  |  | 7 |
| [Import conventions inside the package](../../STYLE_GUIDE.md#import-conventions-inside-the-package) |  | 1 |  | 1 | 1 | 4 | 7 |
| [Avoid interleaving multiple concepts together](../../STYLE_GUIDE.md#avoid-interleaving-multiple-concepts-together) |  | 1 |  | 4 | 1 |  | 6 |
| [DO use prose to explain parameters, return values, and exceptions](../../EFFECTIVE_DART_DOC.md#do-use-prose-to-explain-parameters-return-values-and-exceptions) |  | 6 |  |  |  |  | 6 |
| [Accept the most general type that works](../../style_guides/API_DESIGN.md#accept-the-most-general-type-that-works) | 2 |  |  | 3 |  |  | 5 |
| [Avoid APIs that encourage bad practices](../../STYLE_GUIDE.md#avoid-apis-that-encourage-bad-practices) | 1 | 1 |  | 1 | 1 |  | 4 |
| [Avoid heuristics and magic](../../STYLE_GUIDE.md#avoid-heuristics-and-magic) |  | 4 |  |  |  |  | 4 |
| [Avoid `@visibleForTesting`](../../STYLE_GUIDE.md#avoid-visiblefortesting) |  | 3 |  |  | 1 |  | 4 |
| [Comment empty closures to `setState`](../../STYLE_GUIDE.md#comment-empty-closures-to-setstate) |  | 3 | 1 |  |  |  | 4 |
| [Workarounds](../../STYLE_GUIDE.md#workarounds) |  |  |  | 1 | 3 |  | 4 |
| [Use asserts liberally to detect contract violations](../../STYLE_GUIDE.md#use-asserts-liberally-to-detect-contract-violations) | 1 |  |  | 1 | 1 |  | 3 |
| [Package and area boundaries](../../STYLE_GUIDE.md#package-and-area-boundaries) |  | 1 |  | 1 | 1 |  | 3 |
| [Fake only at the seam](../../STYLE_GUIDE.md#fake-only-at-the-seam) |  | 1 |  | 2 |  |  | 3 |
| [Avoid "new" / "old" modifiers](../../STYLE_GUIDE.md#avoid-new--old-modifiers) |  | 1 |  |  | 2 |  | 3 |
| [Group methods by feature, not by visibility](../../STYLE_GUIDE.md#group-methods-by-feature-not-by-visibility) |  | 1 | 2 |  |  |  | 3 |
| [Design against a concrete use case](../../STYLE_GUIDE.md#design-against-a-concrete-use-case) |  |  | 3 |  |  |  | 3 |
| [Error messages should be useful](../../STYLE_GUIDE.md#error-messages-should-be-useful) |  |  |  | 3 |  |  | 3 |
| [Guidelines for `extension`s](../../STYLE_GUIDE.md#guidelines-for-extensions) | 2 |  |  |  |  |  | 2 |
| [Reactive state](../../STYLE_GUIDE.md#reactive-state) | 2 |  |  |  |  |  | 2 |
| [Don't add abstract members to types consumers implement](../../style_guides/API_DESIGN.md#dont-add-abstract-members-to-types-consumers-implement) |  | 1 |  | 1 |  |  | 2 |
| [Tolerate values from a newer backend](../../style_guides/API_DESIGN.md#tolerate-values-from-a-newer-backend) |  | 2 |  |  |  |  | 2 |
| [PREFER starting a non-boolean variable or property comment with a noun phrase](../../EFFECTIVE_DART_DOC.md#prefer-starting-a-non-boolean-variable-or-property-comment-with-a-noun-phrase) |  | 2 |  |  |  |  | 2 |
| [DON'T write documentation for both the getter and setter of a property](../../EFFECTIVE_DART_DOC.md#dont-write-documentation-for-both-the-getter-and-setter-of-a-property) |  | 2 |  |  |  |  | 2 |
| [Avoid empty prose](../../STYLE_GUIDE.md#avoid-empty-prose) |  |  | 1 |  |  | 1 | 2 |
| [Introduction](../../STYLE_GUIDE.md#introduction) |  |  |  | 1 | 1 |  | 2 |
| [Cross-repo work with `stream_core_flutter`](../../STYLE_GUIDE.md#cross-repo-work-with-stream_core_flutter) |  |  |  | 1 | 1 |  | 2 |
| [Prefer immutable data](../../STYLE_GUIDE.md#prefer-immutable-data) |  | 1 |  |  |  |  | 1 |
| [Avoid abandonware](../../STYLE_GUIDE.md#avoid-abandonware) |  | 1 |  |  |  |  | 1 |
| [PREFER starting comments of a function or method with third-person verbs if its main purpose is a side effect](../../EFFECTIVE_DART_DOC.md#prefer-starting-comments-of-a-function-or-method-with-third-person-verbs-if-its-main-purpose-is-a-side-effect) |  | 1 |  |  |  |  | 1 |
| [Perform dirty checks in setters](../../STYLE_GUIDE.md#perform-dirty-checks-in-setters) |  |  | 1 |  |  |  | 1 |
| [Generated code](../../STYLE_GUIDE.md#generated-code) |  |  |  |  | 1 |  | 1 |
| [Qualify variables and methods used only for debugging](../../STYLE_GUIDE.md#qualify-variables-and-methods-used-only-for-debugging) |  |  |  |  | 1 |  | 1 |
| [Avoid checking in comments that ask questions](../../STYLE_GUIDE.md#avoid-checking-in-comments-that-ask-questions) |  |  |  |  | 1 |  | 1 |

## Counts from the script

| Found | core | ui | voice | a2ui | openui | examples | All |
|---|---:|---:|---:|---:|---:|---:|---:|
| Imports the package's own files with `package:` |  | 41 | 14 | 136 | 381 |  | 572 |
| Private members documented with `///` | 194 | 23 | 25 | 2 | 68 |  | 312 |
| The first paragraph has more than one sentence | 93 | 142 | 35 | 18 | 5 |  | 293 |
| Uses `++` or `--` | 50 | 90 | 20 | 3 | 116 |  | 279 |
| A private library-level constant without the `_k` prefix, where the same package uses `_k` elsewhere | 23 | 17 | 6 | 27 | 84 |  | 157 |
| British spelling in a comment or a Dart name | 65 | 45 | 1 | 3 | 16 |  | 130 |
| Waits with `Future.delayed` | 30 | 12 | 5 |  |  |  | 47 |
| Marked `@visibleForTesting` | 4 | 7 | 1 | 21 | 11 |  | 44 |
| A group inside a group | 12 |  |  |  | 30 |  | 42 |
| A public class with no class modifier, so anyone can extend and implement it |  | 17 | 7 | 4 | 4 |  | 32 |
| Uses `setUp` | 5 | 14 | 1 |  | 5 |  | 25 |
| The doc says "you", "your" or "we" | 13 | 7 |  | 3 | 1 |  | 24 |
| The callback or builder takes several values, so the next one is a breaking change | 3 | 14 | 3 | 1 | 1 |  | 22 |
| Puts its own timeout on a wait | 14 | 1 | 5 |  |  |  | 20 |
| Uses `tearDown` | 4 | 11 | 1 |  | 3 |  | 19 |
| The doc uses "e.g.", which Effective Dart asks to avoid |  | 17 |  |  |  |  | 17 |
| A library-level constant without the `k` prefix | 3 |  |  | 4 | 9 |  | 16 |
| A long `&&`/`||` chain over separate checks | 1 | 10 | 1 |  | 2 |  | 14 |
| The doc of a `bool` doesn't start with "Whether" | 5 | 5 |  |  |  |  | 10 |
| An optional positional parameter in the public API | 5 |  |  | 2 |  |  | 7 |
| A record type in the public API | 1 | 4 |  |  |  |  | 5 |
| Paints a `BoxShadow` where Material elevation should be used |  | 5 |  |  |  |  | 5 |
| The setter's argument isn't called `value` | 3 | 1 |  |  |  |  | 4 |
| A narrower type than needed: `EdgeInsetsGeometry` allows directional padding |  | 4 |  |  |  |  | 4 |
| The doc says "simply" | 1 | 1 |  |  |  |  | 2 |
| A positional `bool` next to other parameters |  |  | 2 |  |  |  | 2 |
