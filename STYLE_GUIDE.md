# Style guide for stream-agents-flutter

This style guide is adapted from the [Flutter repository's style guide](https://github.com/flutter/flutter/blob/master/docs/contributing/Style-guide-for-Flutter-repo.md)
and shared with the other Stream Flutter SDKs. Where our conventions differ from Flutter's,
the divergence is called out inline so readers understand the choice was deliberate.

Portions Copyright 2014 The Flutter Authors, used under the BSD-3-Clause license in
[`THIRD_PARTY_NOTICES`](THIRD_PARTY_NOTICES).

Text between `<!-- agents-only -->` and `<!-- /agents-only -->` applies to this repo only.
Everything else comes from the style guides of
[stream-core-flutter](https://github.com/GetStream/stream-core-flutter/blob/main/STYLE_GUIDE.md) and
[stream-chat-flutter](https://github.com/GetStream/stream-chat-flutter/blob/master/STYLE_GUIDE.md), with
examples from this repo: propose a change to such a rule there too, rather than only here.

The primary audience is contributors (human and AI) working inside this monorepo. If you
are integrating the SDK into your own app, follow whatever style your app uses: this
guide is not meant to constrain consumers.

## Summary

<!-- agents-only -->

Optimize for readability. Keep `stream_agents_core` pure Dart and free of UI concepts. Use
relative imports inside an area and `package:` imports between areas. Every visible component
ships with a theme, a widget test, and a Widgetbook use-case. Take every UI text from the
translations. Update the affected package's `CHANGELOG.md` in the same PR.

<!-- /agents-only -->

## Introduction

This document describes high-level philosophy, policy decisions, and specific style rules
for the code in this monorepo. It applies to every package under `packages/` and to the
apps under `examples/`.

The linter here opts into **all** of Dart's lints via `all_lint_rules.yaml`, then
selectively disables those that don't fit; the analyzer is the source of truth for what
compiles cleanly. This guide covers the human conventions above and around the linter. For
anything covered by neither, follow [Effective Dart](https://dart.dev/effective-dart).

The two renderer packages, their conformance suites, and the apps under `examples/` still have lint
lists of their own, so what this guide says about a lint may not hold there yet.

<!-- agents-only -->

Where a rule depends on the tooling, such as the line width or the form of an import, this guide
says what the tooling enforces today. A PR that changes the tooling updates the guide too, the
[Summary](#summary) and the [Quick rules](#quick-rules) included.

<!-- /agents-only -->

The code predates this guide and doesn't follow all of it yet. New and changed code
follows the guide; don't reformat or restyle unrelated code in the same PR.

Sections below cover:

- [Quick rules](#quick-rules): the short checklist to skim before every change
- [Public API stability](#public-api-stability): designing APIs that can grow without
  breaking changes; shared by all Stream Flutter SDKs
- [Philosophy](#philosophy): the "why" behind the rules
- [Policies](#policies): workarounds, deprecated code, third-party code
- [Repository structure](#repository-structure): packages, areas, barrels, dependencies
- [Documentation](#documentation): dartdoc conventions
- [Coding patterns](#coding-patterns): asserts, errors, dispose, equality, reactive state
- [Testing](#testing): unit, widget, and golden tests
- [Naming](#naming): identifiers, callbacks, booleans
- [Comments](#comments): when to write them, when not to
- [Formatting](#formatting): line length, class ordering
- [Widgets, themes, and design system](#widgets-themes-and-design-system): components,
  themes, builder slots, controllers
- [Translations](#translations): adding new UI texts
- [Commits, PRs, and changelogs](#commits-prs-and-changelogs)
- [Where to look when you're stuck](#where-to-look-when-youre-stuck)

## Quick rules

The hard rules to check before opening a PR. Every rule below is expanded later in the
document; the section link is provided.

<!-- agents-only -->

**Packages and public API**

- `stream_agents_core` never depends on Flutter and never names UI concepts in its API or
  docs. → [Core docs must not reference UI](#core-docs-must-not-reference-ui)
- Packages and their areas import only what `melos run check:boundaries` allows. →
  [Package and area boundaries](#package-and-area-boundaries)
- What sibling packages share but apps must not use is exported from `internal.dart`, never
  from the package's main library. → [Public libraries](#public-libraries)
- Public API must be able to grow in a minor release: details objects for callbacks, open
  types instead of enums for sets that will grow, deliberate class modifiers. →
  [`style_guides/API_DESIGN.md`](style_guides/API_DESIGN.md)

<!-- /agents-only -->

**Code**

<!-- agents-only -->

- Line width: **100 characters**, and 120 in the two renderer packages and their conformance suites.
  Comments and docs follow the same limit. → [Formatting](#formatting)
- **Relative imports inside an area, `package:` imports between areas**, and `package:` everywhere in
  the two renderer packages. →
  [Import conventions inside the package](#import-conventions-inside-the-package)
- Single quotes, `const` wherever possible, `final` for locals that aren't reassigned.

<!-- /agents-only -->

- Prefer named parameters for booleans (`avoid_positional_boolean_parameters`).
- File names are `snake_case.dart` (`file_names`). Imports follow the standard order:
  `dart:` → `package:` → relative, with one blank line between groups
  (`directives_ordering`).
- Prefer early returns over reassigning a shared variable, and one early return per check
  over a wrapped `||`/`&&`/`??` chain. → [Prefer early returns](#prefer-early-returns)
- Misuse throws `StateError`/`ArgumentError`; runtime conditions are an `AgentsException`,
  and throwable names end in `…Exception`. → [Errors vs exceptions](#errors-vs-exceptions)
- Never look up an inherited widget in `initState`. →
  [No InheritedWidget lookup in `initState`](#no-inheritedwidget-lookup-in-initstate)

**Components**

<!-- agents-only -->

- Every new visible component ships with a widget, a generated theme, a widget test, and a
  Widgetbook use-case. → [Component structure](#component-structure)
- Every text a view draws or reads out that the agent didn't write comes from the
  translations. → [Translations](#translations)

<!-- /agents-only -->

- Defaults live in the widget implementation; every theme field is nullable. →
  [Theme system](#theme-system)
- Never hand-roll `copyWith`, `merge`, `lerp`, `==`, or `hashCode` on theme classes, but for the
  cases the generator can't do. → [Theme system](#theme-system)
- Drop shadows use Material `elevation` in dp, not hand-painted `BoxShadow` lists. →
  [Elevation and shadows](#elevation-and-shadows)
- Lay out by start and end, not left and right. → [Component structure](#component-structure)

**Docs and comments**

- Public API members require dartdoc (`public_member_api_docs`). It describes the observable
  contract, not the implementation. →
  [Public docs describe the contract, not implementation](#public-docs-describe-the-contract-not-implementation)
- `_`-prefixed members receive `//` block comments, not `///` dartdoc.
- Default to zero inline `//` comments in implementation. Prefer well-named locals and
  early returns over comments explaining what code does.
- Comments never justify code by pointing at Flutter internals or at Stream's SDKs on other
  platforms. → [No cross-framework justification in comments](#no-cross-framework-justification-in-comments)
- `// ignore: ...` directives do not require an explanatory comment. This is the repo style,
  not the Flutter convention.

**Process**

- Update the affected package's `CHANGELOG.md` under the `Upcoming` heading. →
  [Changelog policy](#changelog-policy)
- PR titles follow [Conventional Commits](https://www.conventionalcommits.org/):
  `fix(scope): …`, `feat(scope): …`, `refactor(scope)!: …` for breaking changes.

## Public API stability

An SDK API is for years, not just for the one PR you are working on. Every widget lands in
downstream apps, and each field of each theme becomes a compat constraint. A signature
committed today is one we have to keep supporting until we ship a major version bump.

How to design APIs that can grow without a breaking change (details objects for callbacks,
closed vs open enums, class modifiers, options objects) lives in
[`style_guides/API_DESIGN.md`](style_guides/API_DESIGN.md), which all Stream Flutter SDKs
share. That file is a copy of the one in stream-core-flutter: change it there, never here.

<!-- agents-only -->

Until 1.0, a breaking change may still ship in a minor release. →
[Avoid abandonware](#avoid-abandonware)

`AgentsException` is `sealed` although new cases are still added to it. This is a known
exception to the shared guide, to be revisited before the first major release.

<!-- /agents-only -->

## Philosophy

### Lazy programming

Write what you need and no more, but when you write it, do it right.

Avoid implementing features you don't need. You can't design a feature without knowing
what the constraints are. Implementing features "for completeness" results in unused
code that is expensive to maintain, learn about, document, test, etc.

Avoid workarounds. Workarounds merely kick the problem further down the road, but at
a higher cost. Take the time to fix a problem properly rather than being the one who
fixes everything quickly but leaves cleanup for later.

### Write Test, Find Bug

When you fix a bug, first write a test that fails, then fix the bug and verify the
test passes.

When you implement a new component or feature, write tests for it (widget tests and
golden tests for visible components). If something isn't tested, it is very likely to
regress or get "optimized away" during a refactor.

<!-- agents-only -->

Golden tests wait for the [golden setup](#golden-tests).

<!-- /agents-only -->

Don't submit code with the promise to "write tests later".

### Avoid duplicating state

There should be no objects that represent live state that reflect some state from
another source, since they are expensive to maintain. **Keep only one source of
truth**, and **don't replicate live state**.

<!-- agents-only -->

Concretely for this repo: `AgentSession` and its `StateEmitter`s own the state of a session, and
the controllers publish it to Flutter. Widgets listen to a controller; they do not keep
copies of what it says. Theme values flow one direction (theme data → widget `build`), and
widgets don't cache them.

<!-- /agents-only -->

### Getters should be cheap

Getters should be O(1) or return a cached value — callers may hit them repeatedly
during `build`, layout, or event handling. If an operation is slow or side-effectful,
use a method. A getter that returns a `Future` or `Stream` returns the existing one;
it doesn't kick off new work.

### No synchronous slow work

There should be no public APIs that require synchronously completing an expensive
operation (e.g. blocking on a network call). Expensive work should be asynchronous
and the type signature (`Future`, `Stream`) should show it.

### Layers

<!-- agents-only -->

The packages are layered, and higher ones build on lower ones:

```text
stream_agents_core                # Pure Dart: client, socket, conversation state
└── stream_agents_ui              # Flutter: controllers and chat UI
    ├── stream_agents_voice       # Voice and camera calls
    ├── stream_agents_a2ui        # A2UI renderer
    └── stream_agents_openui      # OpenUI Lang renderer
```

A renderer never depends on the other renderer or on `stream_agents_voice`, and
`stream_agents_ui` never depends on WebRTC, so a chat-only app doesn't pay for calls.

Convenience APIs belong at the layer above the one they are simplifying. Do not push a
"convenience" API down a layer just to have it available to lower layers: that pulls
higher-level concepts into places they don't belong.

<!-- /agents-only -->

### Core docs must not reference UI

<!-- agents-only -->

Code and dartdoc in `stream_agents_core` must not name UI concepts: no "widget", "composer",
"screen", "button", or "theme". Describe behavior in the terms of the package: a session, a
turn, a tool call, an approval. It is a pure-Dart package that can be used from CLIs, servers,
and apps with their own UI; if its docs assume the caller is a Flutter widget, we've leaked
the abstraction.

The UI an agent sends in its reply (`TurnUI`) is data this package carries, so it is named as such.

<!-- /agents-only -->

### Avoid interleaving multiple concepts together

Each API should be self-contained and should not know about other features. Interleaving
concepts leads to complexity. Widgets that take a `child` are entirely agnostic about its
runtime type; don't `is`-check the child.

### Prefer immutable data

Themes, models, and other value classes are immutable: callers get a new instance, not
mutation.

### Avoid secret (or global) state

A function should operate only on its arguments and, if it is an instance method,
data stored on its object. Global state makes code hard to test, hard to reason
about, and hard to reuse.

<!-- agents-only -->

The app creates a `StreamAgents` client and passes sessions and controllers down explicitly.
Theme values are read from the `BuildContext`. We do not have singletons for sessions, themes,
or design tokens.

<!-- /agents-only -->

### Prefer general APIs, but use dedicated APIs where there is a reason

Having dedicated APIs for performance reasons is fine. If one specific operation
is expensive using the general API but could be implemented more efficiently
using a dedicated API, that is where a dedicated API belongs.

### Avoid APIs that encourage bad practices

Don't provide APIs that walk entire trees, or that encourage O(N²) algorithms, or
that encourage sequential long-lived operations where the operations could be run
concurrently. Similarly, if an operation is expensive, that expense should be
represented in the API (e.g. by returning a `Future` or a `Stream`).

Don't manipulate strings to generate data or code that is subsequently parsed or interpreted:
it leads to injection vulnerabilities. Build the value and encode it.

### Avoid exposing API cliffs

Convenience APIs that wrap an underlying service should expose the complete API, so there's no
cognitive cliff, where the caller is fine using the wrapper up to a point but beyond that has
to learn all about the underlying service.

### Avoid heuristics and magic

Predictable APIs that give the developer control are generally preferred over
APIs that mostly do the right thing but don't give the developer any way to
adjust the results. Predictability is reassuring.

### Design against a concrete use case

Before adding a public API, be able to point to a specific integration that needs
it — a real customer request, a requirement of an app under `examples/`, a
use case in the issue tracker. APIs designed against
hypothetical needs tend to have the wrong shape for every real caller; APIs
designed against one real caller are easier to generalize later, once a second
caller shows up.

### Start designing APIs from the closest point to the developer

When we create a new feature that requires a change across the stack, it's tempting
to design the lowest-level API first, since that's the closest to the "interesting"
code. Design the top-level API first, the widget or controller member a caller will
touch, then work down to `stream_agents_core`.

### Only log actionable messages to the console

If logs contain messages callers can safely ignore, they will do so, and eventually
the logs are so chatty the critical messages get lost. Only log actual errors and
actionable warnings.

<!-- agents-only -->

In the Flutter packages, something the app developer should fix, such as a field that is
present but unusable, is reported in debug builds only, with `debugPrint`, through the package's
debug reporter where it has one, such as `reportPartIssue` in `stream_agents_ui`. An unexpected error caught inside a widget goes to
`FlutterError.reportError` with its stack trace, so the app's crash reporting sees it. Never
use `print`.

`stream_agents_core` has neither. There, what went wrong reaches the app through what the package
publishes or a callback the app gave it, and an unexpected error goes to the current `Zone`.

`stream_agents_core`, `stream_agents_ui` and `stream_agents_voice` also log through `StreamLogger`
from `stream_core`, which prints nothing until the app configures it: a failure at `warning`, a
reconnect or a call joined or left at `info`, and what only helps debugging at `debug`. Use a
top-level `const _logger` with a tag starting with `SA:`, and pass the error and its stack trace.

<!-- /agents-only -->

### Error messages should be useful

Every time you find the need to report an error, consider how you can make this the
most useful and helpful error message. Put yourself in the shoes of whoever sees it.
**Every error message is an opportunity to make someone love our product.**

## Policies

### Workarounds

Temporary workarounds (an `// ignore` that hides an upstream bug, monkey-patches of upstream APIs) should be
documented with a link to the tracking issue and a plan for removing them. Long-term
workarounds should be turned into proper fixes.

### Avoid abandonware

Code that is no longer maintained should be deleted, not commented out. Commented-out
code bitrots quickly and will confuse people maintaining the code.

If a component is being deprecated, follow the deprecation policy: annotate with
`@Deprecated('Use X instead.')`, add a `CHANGELOG.md` entry, keep the deprecated API for at least one
minor release, and remove it only in a major one.

<!-- agents-only -->

Until 1.0, a breaking change may ship in a minor release: a deliberate exception to the policy above
and to [`style_guides/API_DESIGN.md`](style_guides/API_DESIGN.md#when-a-break-is-unavoidable). Mark
the PR title with `!`, list the change under `💥 Breaking` in the `CHANGELOG.md`, and deprecate first
where that is cheap.

<!-- /agents-only -->

### Third-party code

Third-party code must live in a `third_party/` subdirectory of the package with a
`LICENSE` file that describes the license and a `README` describing its
provenance. Avoid third-party code unless strictly necessary.

<!-- agents-only -->

A package that is itself a port, such as `stream_agents_a2ui` and `stream_agents_openui`, carries
its notices in `THIRD_PARTY_NOTICES` at its root and records its source and what changed since in
its `DEVELOPMENT.md`. Upstream conformance suites live in the unpublished `*_conformance`
packages.

<!-- /agents-only -->

## Repository structure

### Monorepo layout

<!-- agents-only -->

```text
stream-agents-flutter/
├── pubspec.yaml              # Pub workspace, Melos scripts and shared constraints
├── analysis_options.yaml     # Includes all_lint_rules.yaml + selective disables
├── all_lint_rules.yaml       # Opt-in-all Dart lint set
├── STYLE_GUIDE.md            # This file
├── TESTING.md                # How to write effective tests
├── DEVELOPMENT.md            # Areas, setup, releasing, generated client
├── THIRD_PARTY_NOTICES       # License of what the guides repeat from Flutter
├── style_guides/             # Copies of the guides shared in stream-core-flutter
├── packages/
│   ├── stream_agents_core/
│   ├── stream_agents_ui/
│   ├── stream_agents_voice/
│   ├── stream_agents_a2ui/
│   ├── stream_agents_openui/
│   └── stream_agents_*_conformance/   # Unpublished upstream suites
├── examples/                 # Sample apps and the Widgetbook, outside the workspace
├── spec/                     # Files copied from GetStream/Agents
├── scripts/                  # Shell helpers
└── tool/                     # Dart helpers, such as check_boundaries.dart
```

<!-- /agents-only -->

### Public libraries

<!-- agents-only -->

Each package has a single public library at `lib/<package_name>.dart` that re-exports its public
API. Anything under `lib/src/` is private to the package: importing it from another package is an
error (`implementation_imports`). The conformance suites are the exception.

`stream_agents_core` and `stream_agents_ui` also have `lib/internal.dart`, for what the sibling
packages need and apps must not use. Everything it exports may change without notice, so never
import it from an example or a doc sample.

- A symbol under `lib/src/` that is not public API is hidden from the export (`hide`, or a
  `show` list) and annotated `@internal`.
- No file under `lib/src/` imports its own package's public library or `internal.dart`: those are
  for consumers.
- When a type from `stream_core_flutter` appears in our public API, add it to the `show` list in
  `packages/stream_agents_ui/lib/stream_agents_ui.dart`, so apps don't need a second import.

<!-- /agents-only -->

### Package and area boundaries

<!-- agents-only -->

In `stream_agents_ui` and `stream_agents_voice`, `lib/src/<area>/` separates the areas, each with its
own `<area>.dart` that exports what the other areas may use. `melos run check:boundaries` enforces, in CI, which areas and
third-party packages each area may import (`tool/check_boundaries.dart`):

- `stream_agents_ui`: `state` may use `chat` and `flutter`; `ui` may use all three.
- `stream_agents_voice`: `state` may use `rtc`; `ui` may use both.
- An area reaches another one only through its `<area>.dart`, never a file inside it.
- A third-party package listed in the check may be imported only by its area.
- Any package may use `stream_core`. Its types stay out of the public API, except those a package
  exports on purpose, such as `StateEmitter`.

In the two renderers, the check covers which area imports `a2ui_core`, `json_schema_builder`, and
`fl_chart`, keeps `chart` apart from the rest of its package, and rejects imports from the `lib/src/`
of `stream_agents_ui` and `stream_agents_core`, in tests and examples too.

The areas are described in [`DEVELOPMENT.md`](DEVELOPMENT.md#package-areas). A new area, or a
third-party package only one area should use, is added to the check in the same PR.

<!-- /agents-only -->

### Dependency management

<!-- agents-only -->

The repository is a pub workspace. Each package declares the dependencies it uses in its own
`pubspec.yaml`, with a comment saying what it is for when that isn't obvious. The Dart and Flutter
floors and the constraints on our own packages are set once, under
`melos.command.bootstrap` in the root `pubspec.yaml`, and synced by `melos bootstrap`.

`stream_agents_core` keeps its dependencies to the portable few the boundary check allows. Before
adding one anywhere, consider what it costs an app that never uses the feature.

<!-- /agents-only -->

### Cross-repo work with `stream_core_flutter`

<!-- agents-only -->

`stream_core_flutter` is a sibling repository that provides the design system: tokens, icons, and
components. A component every Stream product could use belongs there, and this repo wraps it.

When making changes that touch both repos, temporarily switch the dependency to a local `path:`
one and verify end-to-end. Before merging, switch to a version published on pub.dev, or to a pinned
git `ref` when the change isn't released yet. Replace the `ref` with a published version before a
release.

<!-- /agents-only -->

### Generated code

<!-- agents-only -->

Generated files must not be edited by hand:

- `*.g.theme.dart`, the component themes. Regenerate with `melos run generate`.
- `packages/stream_agents_core/lib/src/generated/api.dart`, the wire types. Regenerate from
  `spec/openapi.yaml` as described in
  [`DEVELOPMENT.md`](DEVELOPMENT.md#regenerating-the-openapi-client). They are never exported:
  every public type is hand-written.
- `packages/stream_agents_core/lib/src/version.dart`, written by `melos bootstrap`.

Do not commit regenerated files that your change didn't need: it means the generator ran with a
different version than CI expects.

<!-- /agents-only -->

## Documentation

All public members in the published packages must have documentation: the
`public_member_api_docs` lint is enabled.

In general, follow the Effective Dart documentation guide, vendored in this repo as
[`EFFECTIVE_DART_DOC.md`](EFFECTIVE_DART_DOC.md) so it is readable offline
(canonical version at [dart.dev](https://dart.dev/effective-dart/documentation)), except where
this page contradicts it. Read it before writing or reviewing dartdoc: the rules most often
missed are single-sentence first paragraphs, "Whether…" for booleans, noun phrases for
properties, square brackets for in-scope identifiers, and throws documented in prose.

### Answer your own questions straight away

When working on the SDK, if you find yourself asking a question about our systems,
place the answer into the documentation where you first looked. That way, the docs
consist of answers to real questions, in the places where people would look to find
them.

### Avoid useless documentation

If someone could have written the same documentation without knowing anything about
the class other than its name, then it's useless.

```dart
// BAD:
/// The hint text.
final String? hintText;

// GOOD:
/// The placeholder shown while the field is empty.
///
/// Defaults to [AITranslations.composerPlaceholder].
final String? hintText;
```

### Public docs describe the contract, not implementation

Dartdoc describes the observable behavior of an API, not how it happens to be
implemented today. Skip mentions of:

- Specific implementation types the caller doesn't see (e.g. `BehaviorSubject`,
  `UnmodifiableListView`)
- Internal caching strategies unless the caller's code needs to know
- "Stream emits X" style — describe what values are produced and when, not the
  stream mechanics

**Exception:** public base classes and mixins in the type signature (e.g.
`extends ValueNotifier<T>`, `with ChangeNotifier`) are part of the contract, not a
leak. Mentioning them helps callers reach for `ValueListenableBuilder`.

### No cross-framework justification in comments

Do not justify code by cross-referencing Flutter framework internals ("matching Flutter's
`AppBar`", "same behavior as `MaterialButton`"). Describe what the code does directly.

The same holds for Stream's SDKs on other platforms and for our other Flutter SDKs. Aligning with
one of them is a real argument for a decision, but an integrator reading the dartdoc cannot verify
it, and it goes stale the moment that SDK changes. Describe the behavior, or the design itself.

A platform requirement, such as an Android permission or an `Info.plist` key, is not a
cross-reference and belongs in the docs.

### Writing prompts for good documentation

If you're stuck coming up with useful documentation, some prompts:

- If someone is looking at this documentation, they have a question they couldn't
  answer by guessing or reading the code. What could that question be?
- What might a caller want to know that isn't obvious from the type?
- Are there edge cases outside the normal range (negative numbers, empty lists,
  `null`, offline, a closed session)?
- Are there timing considerations? Can a `Future` complete with an error, or never?
- Does this member interact with any others?
- Are there lifecycle considerations? Who owns the object? Who calls `dispose`?

### Introduce terms before using them

Avoid using terms without first defining them, unless you're linking to more fundamental
documentation that defines the term. Docs for `Turn` should not assume the reader already knows what
a `TurnStep` is; either explain briefly, or link.

### Avoid empty prose

```dart
// BAD:
/// Note: It is important to be aware of the fact that in the absence of an
/// explicit value, this property defaults to 2.

// GOOD:
/// Defaults to 2.
```

Do not start sentences with "Note:" or "Note that". It adds nothing.

### Leave breadcrumbs in the comments

If a class is typically obtained via some mechanism other than its constructor,
mention that in the class documentation.

<!-- agents-only -->

Link related APIs in the prose, where the reader needs them. This repo has no `See also:` lists:

```dart
// BAD:
/// See also:
///
///  * [AITheme.composerTheme], which sets them for the whole app.

// GOOD:
/// The colors and text styles of a [MessageComposer].
///
/// [AITheme.composerTheme] sets them for the whole app.
```

<!-- /agents-only -->

### Canonical terminology

Use consistent terminology:

- _method_: a member of a class that is a non-anonymous closure
- _function_: a callable non-anonymous closure that isn't a member of a class
- _parameter_: a variable defined in a closure signature
- _argument_: the value passed to a closure when calling it

Prefer "call" over "invoke". Typedef dartdocs usually start with "Signature for…".

### Refactor the code when the documentation would be incomprehensible

If writing the documentation proves difficult because the API is convoluted, rewrite
the API rather than trying to document it.

### Use correct grammar

Avoid starting a sentence with a lowercase letter. End all sentences with a period.

```dart
// BAD:
/// [foo] must not be null.

// GOOD:
/// The [foo] argument must not be null.
```

### Use the passive voice; recommend, do not require

Avoid "you" and "we". Rather than telling someone to do something, use "Consider",
as in "To obtain the foo, consider using [bar]."

Never use "simply", or say the reader need "just" do something.

### Private members use `//`, not `///`

`_`-prefixed members receive `//` block comments, not `///` dartdoc. Dartdoc
machinery (cross-references, IDE hover from outside the library) buys nothing for
library-private surfaces, and using `///` on private members makes the tooling
suggest they should be public.

```dart
// GOOD (private member):
// The one place that copies the fields, so a field added later reaches every slot's props.
MessageComposerComponentProps._from(MessageComposerComponentProps props);

// GOOD (public member):
/// The focus node of the composer's text field.
final FocusNode focusNode;
```

### Provide sample code

Include a short `dart` code block in the dartdoc for widgets and complex APIs.
Longer, runnable examples belong in the package's `example/` or in an app under `examples/`.
The analyzer doesn't read the samples, so check that each one compiles against the public API.

Do not use `{@tool dartpad}` — we don't have infrastructure to render it.

### Clearly mark deprecated APIs

Use `@Deprecated('Use X instead.')`. Add a `CHANGELOG.md` entry
describing the deprecation and pointing at the replacement.

### Dartdoc-specific requirements

The first paragraph of any dartdoc section must be a short, self-contained sentence
explaining the purpose of the item. Subsequent paragraphs elaborate. Avoid multi-
sentence first paragraphs — the first paragraph gets extracted for tables of
contents.

When referencing a parameter, use square brackets, as
[Effective Dart](https://dart.dev/effective-dart/documentation#do-use-square-brackets-in-doc-comments-to-refer-to-in-scope-identifiers)
does — `dart doc` resolves them and links to the declaration.

Reserve backticks for names that are *not* in scope where the comment sits: a private
constructor argument named from a class-level doc, or a type from another package.

Avoid using "above" or "below" to reference other dartdoc sections. Dartdoc pages
are often viewed in isolation.

## Coding patterns

The linter enforces most of the rules in this section — see
[`analysis_options.yaml`](analysis_options.yaml) (which delegates to
[`all_lint_rules.yaml`](all_lint_rules.yaml)) for the authoritative list. Rules
highlighted below either extend a lint (adding rationale or a repo-specific pattern)
or capture conventions the linter can't check.

### Use asserts liberally to detect contract violations

`assert()` lets us verify invariants without paying a cost in release mode, because
Dart only evaluates asserts in debug mode.

Use asserts for conditions that should be impossible unless there is a bug. Do not
use asserts to validate user input or network data (those must throw at runtime).

Assert messages are **not required** in this repo (`prefer_asserts_with_message` is
disabled). Add a message when the invariant isn't self-evident from the expression;
otherwise a bare `assert(condition)` is fine.

```dart
// Fine — the expression is self-explanatory.
assert(minLines > 0);

// Better with a message — the invariant needs context.
assert(!_disposed, 'MessageComposerController used after dispose()');
```

### Errors vs exceptions

Dart splits the two words by who is at fault and what should happen next, and this
repo follows the split strictly:

- An **`Exception`** is a runtime condition a correct program can encounter — the
  network dropped, the server said no, a token expired. Exceptions are part of the
  API contract: callers are expected to catch and handle them.
- An **`Error`** is a programmer mistake — `StateError`, `ArgumentError`,
  `TypeError`. Errors are meant to fail fast and loud, not be caught: handling one
  papers over a bug.

When raising a failure, ask one question: *can this happen to a correct program at runtime?*

<!-- agents-only -->

| Answer | Raise | Examples |
|---|---|---|
| No: the caller misused the API | `StateError` / `ArgumentError`, thrown before anything is sent | a call in an order that is always wrong, a value that is never valid |
| Yes: it is a condition to handle | the fitting `AgentsException` case | a refused request, a dropped socket, a call that can't be joined |

Every `failure` the SDK publishes is an `AgentsException`. Callers branch on the case and on a
field such as `RouterException.code`, never on the message.

Naming follows the same line: throwable types end in `…Exception`; the `Error` suffix is
reserved for Dart's bug hierarchy and for data models that are not thrown, such as `AgentError`
and `A2UIError`.

Outside a boundary that must always deliver a failure, don't catch everything: `on Object catch`
hides the app's own bug and can blame the agent for it. Where such a boundary exists, keep the
original error and its stack trace. Input that is dropped is reported, and a fallback value never
drives a side effect such as running a tool or sending a message.

<!-- /agents-only -->

### Prefer specialized functions, methods, and constructors

Use the most relevant constructor when there are multiple options.

```dart
// BAD:
const EdgeInsets.fromLTRB(0, 8, 0, 8);

// GOOD:
const EdgeInsets.symmetric(vertical: 8);
```

### Minimize the visibility scope of constants

Prefer a local `const` or a `static const` in a relevant class over a global
constant. Global constants that _do_ need to exist should be prefixed with `k`.

### Avoid `if` chains or `?:` with enum values

Use `switch` (statement or expression) with exhaustive cases when examining an enum;
the analyzer will warn if you miss a value. Avoid `default:` unless the switched
value isn't statically known — a default clause silences the exhaustiveness check.

Consumers write the same switches over our public enums, which is why adding a value
to one is a breaking change. → [Decide whether a set of values is closed](style_guides/API_DESIGN.md#decide-whether-a-set-of-values-is-closed-before-using-an-enum-or-sealed)

```dart
// GOOD:
final label = switch (facing) {
  CameraFacing.front => 'Front camera',
  CameraFacing.back => 'Back camera',
};
```

### Prefer explicit types on public APIs, avoid `dynamic`

The analyzer runs with `strict-casts`, `strict-inference`, and `strict-raw-types`.
Combined with the linter, this means:

- All public API members should have explicit type annotations — parameters, fields,
  and return types (`always_declare_return_types`, `type_annotate_public_apis`).
- Raw types (`List`, `Map`, `Future` without a type argument) are flagged; declare
  the element type.
- Avoid `dynamic`. If the type is unknown, prefer `Object?` and casting; `dynamic`
  disables all static checking.

A public constant or field that serves as a default declares the most general type its
consumers accept, not the class that implements it today. The declared type is the API; the
implementation behind it can then change. `type_annotate_public_apis` doesn't flag a top-level
`const` or `final` whose type is inferred, so reviewers check this one.

For local variables, follow the `omit_local_variable_types` lint — omit the
annotation when the type is obvious from the initializer, but keep it when it isn't.

### Import conventions inside the package

<!-- agents-only -->

Inside `packages/<pkg>/lib/src/`, use a **relative import** for a file of the same area, and a
**`package:` import** of its `<area>.dart` for another area. `tool/check_boundaries.dart` fails on
anything else in `stream_agents_ui` and `stream_agents_voice`. `stream_agents_core` has no areas, so
its imports of its own files are all relative.

```dart
// GOOD: package: for other packages, and for another area of this one.
import 'package:flutter/material.dart';
import 'package:stream_agents_core/stream_agents_core.dart';
import 'package:stream_agents_ui/src/chat/chat.dart';

// GOOD: relative for a file of the same area.
import 'ai_translations.dart';
```

The two renderer packages and their conformance suites use `package:` for their own files too, as
their `always_use_package_imports` lint asks.

<!-- /agents-only -->

Directive order: `dart:` → `package:` → relative, with one blank line between groups
(`directives_ordering`).

### Web conditional imports use `js_interop`, not `html`

Conditional imports that swap in a web implementation key on `dart.library.js_interop`:

```dart
// GOOD
import 'foo_stub.dart'
    if (dart.library.js_interop) 'foo_web.dart'
    if (dart.library.io) 'foo_io.dart';

// BAD
import 'foo_stub.dart'
    if (dart.library.html) 'foo_web.dart'
    if (dart.library.io) 'foo_io.dart';
```

`dart:html` does not exist under `dart2wasm`. On a WebAssembly build the bad form silently
resolves to the stub: it compiles cleanly and fails only at runtime. Nothing in the analyzer
catches this. The same applies to `export` directives.

### Guidelines for `extension`s

Extension methods let you add additional functionality to an existing type.
When choosing between declaring a regular instance method and an extension
method, consider the trade-offs. Extension methods are resolved statically and
cannot be overridden. Furthermore, misusing extension methods can pollute IDE
suggestions and cause naming collisions.

Don't declare an extension method when declaring a regular method will do.

Don't use extension methods if the end developer might want to override the
extension method's implementation. Extension methods cannot be overridden.

Don't create extension methods with the same name on the same type in separate
libraries. This causes collisions if both libraries are imported.

Don't add public extensions on unconstrained common types (`Object`, `Object?`, `List<T>`,
`Map<K, V>`, `Future<T>`, `String`, `int`). They show up on every value of that type in every file
that imports our package. Extensions on our own types, or on collections of them, are fine.

### Dot shorthands

Use dot shorthands where the type is obvious: for named arguments and implicit returns. Use the
full qualifier for positional arguments and public API declarations.

```dart
// GOOD (named argument with obvious type):
Row(
  mainAxisAlignment: .start,
  children: children,
),

// GOOD (implicit return):
MainAxisAlignment pickAlignment() => .start;

// BAD (positional argument, the type is unclear at the call site):
Curve2DSample(0.5, .zero);
```

### Avoid `FutureOr<T>` in public APIs

`FutureOr` is a Dart-internal type used to explain aspects of the `Future` API.
`avoid_futureor_void` is enabled here. In public APIs, avoid the temptation to
create APIs that are both synchronous and asynchronous — it results in APIs that
are less type-safe and harder to reason about.

You may use `FutureOr` for callback parameters where the caller's callback may or
may not be async.

### Avoid `@visibleForTesting`

The `@visibleForTesting` annotation marks a public API such that callers get a
warning outside `test/` directories. The API is still public.

Rather than rely on it, design APIs so they are testable through the public API
without exposing sensitive internals. If a member is _only_ used for testing,
prefix its name with `debug` or move it into the test file.

### Never add timeouts, and avoid other race conditions

If you look for an available port, then try to open it, several times a week some
other code will open that port between your check and your open. Similarly, timeouts
based on how long something "usually takes" will trigger spuriously.

Race conditions are the primary cause of flaky tests. Never use a timeout to dodge one. Wait
for a triggering event.

<!-- agents-only -->

A deadline that is part of the behavior is not such a timeout: a request that must end, a grace
period before a dropped socket counts as lost, the time a tool gets to answer. Name the duration,
document it where an app can see its effect, and test it with `fake_async`, not by waiting.

<!-- /agents-only -->

### Avoid magic numbers

Numbers should be understandable. If the derivation isn't obvious, either restructure
the expression to be self-describing or add a comment.

```dart
// BAD:
final radius = 4.24264068712;

// GOOD:
final radius = 3.0 * math.sqrt(2);
```

### Perform dirty checks in setters

When defining mutable properties that require notifying listeners on change:

```dart
bool get isGenerating => _isGenerating;
bool _isGenerating = false;
set isGenerating(bool value) {
  if (_isGenerating == value) return;
  _isGenerating = value;
  notifyListeners();
}
```

Do not perform side effects in setters other than marking the object dirty and
updating internal state.

### Common boilerplates for `operator ==` and `hashCode`

For value classes without generated equality, use:

```dart
@override
bool operator ==(Object other) {
  if (identical(other, this)) {
    return true;
  }
  return other is Foo
      && other.bar == bar
      && other.baz == baz;
}

@override
int get hashCode => Object.hash(bar, baz);
```

Themes get their `==`/`hashCode` from `theme_extensions_builder`: do not hand-roll those.

<!-- agents-only -->

Models are `final class`es with a `const` constructor and hand-written equality, as
`stream_agents_core` keeps its dependencies few: no `equatable` or `freezed`. Compare JSON-like maps
and lists with `deepEquals` and `deepHash` in that package's `lib/src/equality.dart`. A new field
goes into `==`, `hashCode`, and `copyWith` in the same change.

<!-- /agents-only -->

### Override `toString` on debuggable objects

For classes that appear in error messages or logs, override `toString`. Avoid bare
`$runtimeType` — use `objectRuntimeType(this, 'ClassName')`, which strips runtime
type at release-mode. Flutter code gets it from `package:flutter/foundation.dart`;
in `stream_agents_core`, write the class name as a constant string. Never put a token, a secret, or
what a person wrote into it.

### Be explicit about `dispose()` and the object lifecycle

If a class holds a `StreamSubscription`, a `Listenable` listener, a
`ChangeNotifier`, or a persistent connection, provide a `dispose()` method and
document who is responsible for calling it.

The `close_sinks`, `cancel_subscriptions`, and
`use_late_for_private_fields_and_variables` lints catch some cases; the rest is a
review responsibility.

### No InheritedWidget lookup in `initState`

`InheritedWidget.of(context)` and `.maybeOf(context)` use
`context.dependOnInheritedWidgetOfExactType`, which is forbidden inside `initState`.
Move the lookup to `didChangeDependencies` (for lifecycle-scoped lookups) or
`didUpdateWidget` (for reactions to prop changes). Reading the inherited widget in
`initState` throws in debug mode and misses later changes in release mode.

```dart
// BAD:
@override
void initState() {
  super.initState();
  final theme = AITheme.of(context); // Throws in debug mode.
}

// GOOD:
@override
void didChangeDependencies() {
  super.didChangeDependencies();
  final theme = AITheme.of(context);
}
```

### Prefer early returns

Return inside each branch of a conditional rather than reassigning a shared variable
that gets post-processed after the branches.

```dart
// BAD:
Widget build(BuildContext context) {
  Widget child;
  if (isLoading) {
    child = const CircularProgressIndicator();
  } else if (hasError) {
    child = const ErrorView();
  } else {
    child = _content();
  }
  return Padding(padding: const EdgeInsets.all(8), child: child);
}

// GOOD:
Widget build(BuildContext context) {
  const padding = EdgeInsets.all(8);
  if (isLoading) return const Padding(padding: padding, child: CircularProgressIndicator());
  if (hasError) return const Padding(padding: padding, child: ErrorView());
  return Padding(padding: padding, child: _content());
}
```

The same applies to a chain of `||`, `&&`, or `??` over separate checks that doesn't fit on one
line: write one early return per check, in order, so evaluation stops at the first check that
decides the result. Return the last check directly.

```dart
// BAD:
bool canEdit(Document document) {
  return document.ownerId == userId ||
      permissions.contains(Permission.editAny) ||
      editors.any((editor) => editor.id == userId);
}

// GOOD:
bool canEdit(Document document) {
  if (document.ownerId == userId) return true;
  if (permissions.contains(Permission.editAny)) return true;
  return editors.any((editor) => editor.id == userId);
}
```

A uniform run of comparisons or fallbacks, such as an `operator ==` or the `??` chain that resolves
a theme value, stays one expression.

### Reactive state

<!-- agents-only -->

In general we avoid exposing bare `Stream`s as state. They have a heavy API (synchronous or
asynchronous, broadcast or single-client, pausable), and they don't say what the value is now.

- **State with a current value, of a session**: `StateEmitter<T>` from `stream_core`, a `Stream` that
  starts with its current `value`, in `stream_agents_core` and in `VoiceSession`, which adds a call to
  one. Only its owner holds the `MutableStateEmitter`, and writes to it with `tryEmit`, which does
  nothing once it is closed.
- **Events that have no current value**, such as a session's `AgentEvent`s: a `Stream`.
- **Other state in the Flutter packages**: a `ChangeNotifier` controller, or a `ValueListenable`. Use
  them for widget-owned state too.

Cancel every `StreamSubscription` in `dispose()`.

<!-- /agents-only -->

## Testing

This section covers repo-level testing conventions. For guidance on **how to write
good tests** — naming, factoring, what belongs in one test — see
[`TESTING.md`](TESTING.md).

### Make each test entirely self-contained

Embrace code duplication in tests. It makes it easier to create new tests by copying
and tweaking existing ones.

Avoid test-global variables or state shared between tests — they make maintenance,
debugging, and refactoring significantly harder. Instead of `setUp`, use local
helper functions called inside each test block. For cleanup, prefer `addTearDown`
over the global `tearDown` callback.

The rule targets shared state, not pure construction. A deterministic fixture
builder that holds no state — a signed token, an encoded payload, a fixed
timestamp — may live under `test/support/` and be imported by several test files:
copies of one tend to drift, and a subtly wrong fixture is harder to spot than a
shared one. Anything that holds state between tests, or that arranges a scenario
rather than building a value, stays local to the test file.

### Prefer more test files, avoid long test files

Organize tests into smaller files grouped by feature, widget, or behavior. Split
one big `message_composer_test.dart` into `composer_attachments_test.dart`,
`composer_dictation_test.dart`, etc., as the test surface grows.

### Use `group` sparingly, only for tight clusters

`group(...)` is fine — and used widely across the repo — for a small cluster of
tests that share a precondition, e.g. "when the widget is in dark mode", "when
`textDirection` is RTL". Keep the group's description short and describe the
precondition, not the widget under test. Prefer splitting the file over piling
up nested groups; if a group is doing the job a separate file should be doing,
split the file instead.

### Fake only at the seam

<!-- agents-only -->

Replace the outside world, and nothing else: the router, Stream Chat, the speech recognizer, the
camera. Do not fake every collaborator.

- Tests talk to a real loopback HTTP and WebSocket server, such as `test/support/fake_router.dart`,
  so the client's own socket and parsing code runs too.
- A platform service gets a hand-written fake class that implements its interface.
- Prefer these loopback servers and fakes over a mocking library such as `mocktail`: a mock skips our
  own socket and parsing code, and has to be stubbed again when an interface changes.
- A widget test that needs a conversation uses `AgentSessionController.preview`, not a stub.
- Assert the exact request the SDK sent, not that some request was sent.

<!-- /agents-only -->

### Test through the public API

<!-- agents-only -->

Write tests from the perspective of an app: call what the package exports, and assert what an app
or a person can see. A test that reaches into `lib/src/` for a parser or a helper breaks on
refactors without protecting the behavior.

Reach for an internal member only when the behavior can't be produced from outside, such as a
shared `internal.dart` contract or an upstream conformance suite.

Every new public widget has a widget test covering its main path and at least one edge case.

<!-- /agents-only -->

### Golden tests

<!-- agents-only -->

> This repo has no golden setup yet: the `alchemist` dependency, the test config, the `golden` tag, the
> `.gitignore` entry, and the `update_goldens` workflow are missing. The rest of this section applies
> once it lands. Until then, a visible component ships with its widget test and Widgetbook use-case.

<!-- /agents-only -->

Widget tests that verify pixel-level rendering use the `alchemist` package. Golden
tests live in `_golden_test.dart` files next to the widget tests, and the generated
images go under a `goldens/` folder beside them. The alchemist config in
`test/flutter_test_config.dart` runs:

- `ciGoldensConfig`, enabled only when `GITHUB_ACTIONS` is set. Produces
  `goldens/ci/*.png`. **These are the goldens that get committed.**
- `platformGoldensConfig`, enabled only locally. Produces `goldens/<platform>/`
  (e.g. `goldens/macos/`), which is gitignored.

Golden tests are tagged with `golden` in `dart_test.yaml`. Every visible component
must ship with a golden test that exercises the primary variants (sizes, states,
theme brightness).

**Regenerate committed goldens via the `update_goldens` GitHub Action**, not
locally. The action runs on Linux, the same host CI uses. Locally-generated goldens
carry host-specific font hinting and antialiasing that will fail CI on other machines.

<!-- agents-only -->

The visuals drawn by a fragment shader (`VoiceGlow`, `VoiceWave`) need no golden: their output
depends on the GPU. Goldens of animated components pin a settled frame.

<!-- /agents-only -->

## Naming

### Begin global constant names with the prefix `k`

```dart
const double kDefaultBorderRadius = 8;
const String kDefaultLocale = 'en';
```

Prefer avoiding global constants — `MessageList.defaultPadding` would read better than
`kDefaultMessageListPadding`. Reach for a class-scoped constant first.

### Avoid abbreviations

Unless the abbreviation is more recognizable than the expansion (e.g. `XML`, `HTTP`,
`JSON`, `URL`, `SDK`), expand it. Avoid one-character names unless idiomatic
(`i` for a loop counter is fine; `x` and `y` for coordinates are fine).

### Name public types as the other Agents SDKs do

<!-- agents-only -->

This repo diverges from the `Stream` prefix of our other Flutter SDKs: public types are named as in
the Agents SDKs on the other platforms, so one name means one thing everywhere.

- A name that says what it is in an agent conversation has no prefix: `AgentSession`,
  `MessageList`, `ToolApprovalCard`.
- A name that would otherwise be too general, or collide with Flutter or an app's own type, takes
  the prefix of its feature: `AI…` (`AIMessage`, `AITheme`), `Voice…`, `A2UI…`, `OpenUI…`.
- `Stream…` is only for the client itself (`StreamAgents`, `StreamCredentials`) and for types that
  come from Stream's design system.

Before naming a new public type, check how the other Agents SDKs name it. Private implementation
classes need no prefix.

<!-- /agents-only -->

### Naming rules for callbacks and typedefs

For callbacks, use `FooCallback` for the typedef, `onFoo` for the property, and
`handleFoo` for the method that is called.

If `Foo` is a verb, prefer present tense over past tense (`onTap`, not `onTapped`).

Never call a method `onFoo`. If a property is called `onFoo` it must be a function
type. Prefer typedefs for callbacks — they can be documented and make it easier to
grep for common signatures.

### Spelling

Prefer US English spellings. `color`, not `colour`. `canceled`, not `cancelled`. `behavior`, not
`behaviour`. `labeled`, not `labelled`.

A value that comes from the backend keeps the backend's spelling on the wire, whatever the Dart
name is.

### Capitalization consistent with spelling

If a word is written as a single compound word (e.g. `toolbar`, `scrollbar`), keep
it compound: no inner capitalization. If it's two words (e.g. `app bar`), use
camelCase: `appBar`, `tabBar`.

Avoid class names containing `iOS`. Prefer `Cupertino` or `UIKit`. If you must use
`iOS` in an identifier, capitalize it as `IOS`.

### Avoid double negatives in APIs

Name boolean variables positively, even if the default is `true`.

A function or getter that returns a `bool` reads as a check, with `is`, `has`, `can`, or `should`:
`isMotionReduced(context)`, not `reduceMotionOf(context)`.

### Prefer naming the argument to a setter `value`

Unless it causes problems, use `value` for the setter's argument.

### Qualify variables and methods used only for debugging

Prefix debug-only helpers with `debug` (or `_debug` for private).

### Avoid "new" / "old" modifiers

The definition of "new" changes as code grows. Name things after the idea, not the
version.

## Comments

### Avoid checking in comments that ask questions

Find the answers to the questions, or describe the confusion, including references
where you found answers.

If commenting on a workaround for a bug, describe the constraint and (when one
exists) link the tracking issue:

```dart
// TODO(localize): move "remove" hint to localizations.
// TODO: When the minimum Flutter SDK is >= 3.40, replace this with X.
```

TODOs are either bare `// TODO:` or use a category tag `// TODO(<tag>):` where the
tag names a workstream (e.g. `localize`, `perf-migration`). This diverges from
Flutter's guide, which requires `TODO(github-handle):`. Include an issue link when
the deferred work is tracked; if the constraint is self-explanatory, a link isn't
required.

### Bare ignore directives are fine

`// ignore: rule_name` directives do not require an explanatory comment
(`document_ignores` is disabled). This intentionally diverges from Flutter's guide.

```dart
// GOOD (matches repo style):
foo(); // ignore: unnecessary_null_comparison
```

If an `// ignore` covers something genuinely subtle, a comment is welcome. Do not
add "explanatory" comments to every ignore just to match Flutter's convention.

### Minimize inline comments

Default to zero `//` comments in implementation. Prefer named locals over rationale
comments; prefer early returns over "// handle the loading case" markers.

```dart
// BAD:
Widget build(BuildContext context) {
  // If the user is offline, show the offline banner.
  if (!isOnline) return const OfflineBanner();
  // Otherwise, show the content.
  return const _Content();
}

// GOOD:
Widget build(BuildContext context) {
  if (!isOnline) return const OfflineBanner();
  return const _Content();
}
```

Comments earn their place when they explain _why_ — a hidden constraint, a subtle
invariant, a workaround for a specific bug. Pre-existing comments should not be
removed as part of unrelated changes.

### Comment all test skips

Every skipped test must carry a reason as its `skip` argument. Bare `skip: true` is
a red flag — the next person to look will not know whether the skip is temporary,
permanent, or forgotten.

```dart
// GOOD:
skip: 'Golden diverges on M1 hardware — investigating.'
skip: 'Blocked on Flutter #12345 — remove once that ships.'

// BAD:
skip: true
```

Include an issue link when the skip is tied to a tracked bug; otherwise a plain
reason is fine. File an issue if the skip becomes long-lived.

### Comment empty closures to `setState`

Usually the closure passed to `setState` includes all the state changes. Sometimes
the state changed elsewhere and `setState` is called in response — in those cases
include a comment describing what changed:

```dart
setState(() {
  // The stream subscription fired; the state is already up to date.
});
```

## Formatting

Run the formatter via Melos, not directly:

```bash
melos run format          # dart format on every tracked Dart file
melos run format:verify   # check-only; used in CI
melos run lint:all        # analyze + format check + package boundaries
```

`melos run format` formats every tracked file with the settings of its own package. Do not invoke
`dart format` on a single file with ad-hoc flags.

<!-- agents-only -->

Line length is **100 characters** for both code and comments, as the root `analysis_options.yaml`
sets it, and the formatter adds and removes trailing commas itself. The two renderer packages and
their conformance suites format at 120 and preserve trailing commas: there, a trailing comma breaks
the argument list onto multiple lines. `examples/flutter_demo` sets no width, so it formats at 80.

<!-- /agents-only -->

### Constructors come first

The default constructor comes first, followed by named constructors, followed by
everything else. Enforced by `sort_constructors_first` and
`sort_unnamed_constructors_first`.

### Order other class members in a way that makes sense

If there's a clear lifecycle, order members chronologically (e.g. `initState` before
`build` before `dispose`).

If no order is obvious, use:

1. Constructors, default first.
2. Constants of the same type as the class.
3. Static methods that return the same type as the class.
4. Final fields set from the constructor.
5. Other static methods.
6. Static properties and constants.
7. Mutable-property members (getter, private field, setter — no blank lines
   separating the three).
8. Read-only properties (other than `hashCode`).
9. Operators (other than `==`).
10. Methods (other than `toString` and `build`).
11. The `build` method (together with its `_build*` helpers — see below).
12. `operator ==`, `hashCode`, `toString`, and diagnostics methods.

### Group methods by feature, not by visibility

The list above is a fallback ordering. Within slots 10–11 (`Methods` and
`build`), group by concept, not by public/private:

- A private helper called by one public method should live directly under that
  method, not in a separate "private helpers" block at the bottom of the class.
- Related methods (e.g. all the drag handlers for a sheet, or all the setup
  helpers used by `initState`) sit as a run.
- `_build*` helpers used by `build` cluster around it. `build` heads the block,
  its helpers follow. Don't separate them with unrelated methods.

This keeps a private helper visually close to the code that uses it.

### Use braces for long function bodies

<!-- agents-only -->

Use a block (with braces) when a body needs more than one statement. A single expression can stay an
`=>` body, however `dart format` wraps it.

<!-- /agents-only -->

### Prefer `+=` over `++`

`+=` reads as an assignment. `++` hides mutation.

### Use integer literals for whole-number doubles

<!-- agents-only -->

Write a whole-number `double` without a decimal point, as the `prefer_int_literals` lint asks:

```dart
const Padding(padding: EdgeInsets.all(8));   // good
const Padding(padding: EdgeInsets.all(8.0)); // lint error
```

A local whose type is inferred still needs the decimal point to be a `double`:
`final radius = 3.0 * math.sqrt(2);`.

<!-- /agents-only -->

## Widgets, themes, and design system

### Component structure

<!-- agents-only -->

Components live under `lib/src/ui/` of their package, one file per component.

Each new visible component ships with:

- **Widget file**: `lib/src/ui/<name>.dart`.
- **Theme file**: `lib/src/ui/<name>_theme.dart`, when it has colors, text styles, or spacing an app
  may set. See [Theme system](#theme-system). A component that belongs to an existing theme, such
  as a new button in the composer, adds a field there instead.
- **Widget test**: `test/ui/<name>_test.dart`.
- **Golden test**: `test/ui/<name>_golden_test.dart`, once the repo has the
  [golden setup](#golden-tests).
- **Widgetbook use-case**: in the fitting folder of `examples/widgetbook/lib/catalog/`,
  exercising every meaningful prop combination.
- **Export**: a line in the area's `ui.dart`.

The two renderers keep their components in `lib/src/catalog/` and `lib/src/library/`, with the
gallery of each in its package's `example/`.

The widget itself should:

- Accept `Key? key` in its constructor via `super.key`
  (`use_key_in_widget_constructors`, `use_super_parameters`).
- Support accessibility on both Android (TalkBack) and iOS (VoiceOver). A `Tooltip` is usually
  sufficient as the accessible label.
- Support both LTR and RTL layouts: `EdgeInsetsDirectional`, `PositionedDirectional`,
  `AlignmentDirectional`. A public padding or alignment is typed as the `…Geometry` base, and each
  layout has a widget test under `TextDirection.rtl`.
- Support text scaling.
- Respect the platform's reduced-motion setting. The `forward`, `reverse`, and `animateTo` of an
  `AnimationController` already shorten themselves. A spring or other simulation (`animateWith`), an
  unbounded or repeating controller, a `Timer`, and a scroll don't: check
  `MediaQuery.disableAnimationsOf(context)`.
- Have documentation for every public member.

Earlier components predate parts of this checklist. When you touch such a component for a
substantive change, try to close the gap in the same PR, but don't block landing a fix on it.

<!-- /agents-only -->

### Theme system

Themes are generated via `theme_extensions_builder`. **Never hand-roll `copyWith`, `merge`,
`lerp`, `==`, or `hashCode`**, but for the cases listed at the end of this section. Annotate a
component theme with `@themeGen`, and the root with `@ThemeExtensions`, and let the generator produce
them.

<!-- agents-only -->

Colors, text styles, and spacing come from Stream's design tokens, read through
`context.streamColorScheme` and its siblings from `stream_core_flutter`. `AITheme` and
`VoiceTheme` are the roots of the chat and voice widgets: each is a `ThemeExtension` that holds only
what an app sets for a component on top of the tokens. Each renderer has one flat theme instead,
`A2UIThemeData` and `OpenUIThemeData`. Never hard-code a color a token exists for.

Adding a new component theme:

```dart
// lib/src/ui/widget_theme.dart

part 'widget_theme.g.theme.dart';

@themeGen
@immutable
class WidgetThemeData with _$WidgetThemeData {
  const WidgetThemeData({this.backgroundColor});

  // All fields are nullable: defaults do not live here.
  final Color? backgroundColor;

  // Without this, the root's generated lerp jumps from one theme to the other.
  static WidgetThemeData? lerp(WidgetThemeData? a, WidgetThemeData? b, double t) =>
      _$WidgetThemeData.lerp(a, b, t);
}

class WidgetTheme extends InheritedTheme {
  const WidgetTheme({super.key, required this.data, required super.child});
  final WidgetThemeData data;

  static WidgetThemeData of(BuildContext context) {
    final local = context.dependOnInheritedWidgetOfExactType<WidgetTheme>();
    return AITheme.of(context).widgetTheme.merge(local?.data);
  }
  // ... wrap + updateShouldNotify.
}
```

Then add `widgetTheme` as a field on the root, run `melos run generate`, and resolve it in the
widget. A constructor parameter wins over the theme, which wins over the default:

```dart
Widget build(BuildContext context) {
  final theme = WidgetTheme.of(context);
  final defaults = _WidgetDefaults(context);
  final backgroundColor = this.backgroundColor ?? theme.backgroundColor ?? defaults.backgroundColor;
  // ...
}

class _WidgetDefaults extends WidgetThemeData {
  _WidgetDefaults(this._context);

  final BuildContext _context;

  @override
  Color get backgroundColor => _context.streamColorScheme.backgroundElevation1;
}
```

Never put a defaults instance into a theme: every getter is non-null, so merging it overrides
everything below.

The generator gets two cases wrong: its `==` compares a `List` field by identity, and its `lerp` fades
a field only one side sets through transparent. It also makes no `merge` for a class annotated with
`@ThemeExtensions`. A theme that needs one of these writes it by hand (`==` together with `hashCode`),
with a comment saying why, and leaves the rest to the generator.

<!-- /agents-only -->

**Place defaults with the widget, not in the theme data class.** Theme data holds overrides with
nullable fields; the widget resolves the effective value via null-coalescing.

Anything that changes the _appearance_ belongs in the theme; anything that changes _behavior_ is a
parameter of the widget.

### Elevation and shadows

**Prefer Material `elevation` over a hand-painted `BoxShadow`.** A component that
needs a drop shadow exposes `elevation` (a `double`, in dp) on its theme data and
renders through `Material` — not `boxShadow` on a `BoxDecoration`.

The design system specifies each elevation token as both a shadow and a Material
level, so the dp value is the authoritative representation for Flutter. Take it
from `StreamElevation` (`context.streamElevation.level3`, or `StreamTheme.elevation`)
rather than writing a number — that class carries the token-to-dp table and is the
single place it lives. `StreamElevation.none` is a fixed `0` for the unelevated
case; the four levels are themeable.

Two shadow systems side by side do not match. `Canvas.drawShadow` (what Material
renders) computes an ambient and a spot shadow from a single color, which no
multi-layer `BoxShadow` list reproduces — so a component painting its own shadow
reads visibly different from the elevated component next to it.

`StreamBoxShadow` stays for the cases Material genuinely cannot reach:

- text shadows (`TextStyle.shadows`);
- custom painting, where there is no `Material` to elevate;
- a surface that must stay translucent — `Material` treats a transparent color as
  a transparent occluder and the shadow shows through.

Reaching for a `BoxShadow` outside those cases needs a comment explaining why
`Material` did not work.

### Builder slots

<!-- agents-only -->

An app replaces part of a component through a builder slot, without forking it: a nullable
builder parameter, `null` by default, called with the `BuildContext` and **one** props object that
holds everything the default widget is built from. `MessageComposerSlotBuilder` and
`MessageComposerLeadingProps` are the reference shape.

- The default widget is public and can be built from the same props, such as
  `MessageComposerAttachButton.fromProps`, so an app can wrap it instead of rewriting it.
- A new piece of information is a new field on the props, never a new argument. →
  [`style_guides/API_DESIGN.md`](style_guides/API_DESIGN.md#pass-callbacks-and-builders-a-single-details-object)
- Say in the dartdoc what the slot replaces, and what returning `null` does where that is allowed.

Component factories, as in our other Flutter SDKs, may replace this later.

<!-- /agents-only -->

### Controllers

<!-- agents-only -->

State that outlives a widget lives in a controller, a `ChangeNotifier` such as
`AgentSessionController`, `MessageComposerController`, or `VoiceController`.

- Callers own the controller: they create it, pass it in, and dispose it. A widget doesn't create
  an `AgentSessionController` or a `VoiceController` itself, and never disposes one it was given.
- What a widget creates for its own use, such as a `FocusNode` when it was given none, it disposes.
- After an `await`, check that the controller isn't disposed before notifying.
- A controller publishes what happened as a value; the view puts it into words. →
  [Translations](#translations)

<!-- /agents-only -->

### Icons

<!-- agents-only -->

Use the icons of `stream_core_flutter` (`context.streamIcons`). A missing icon is added there, not
here. Icons that point in a direction mirror by themselves under RTL: name the glyph for the
left-to-right layout and never swap it.

<!-- /agents-only -->

## Translations

<!-- agents-only -->

Every text a view draws or reads out that the agent didn't write comes from `AITranslations`,
`VoiceTranslations`, `A2UITranslations`, or `OpenUITranslations`, never a literal, tooltips and
semantic labels included. Adding one means:

1. Add an abstract member to the translations class: a getter, or a method when the text has a
   value in it, so each language orders it.
2. Implement it in the English `Default…` class.
3. Read it in the widget with `….of(context)`.
4. In `stream_agents_ui` and `stream_agents_voice`, extend the test that renders the views under marked
   translations, so a literal fails it.

A new abstract member is a compile error in an app that implements the class, as its docs recommend.
That is on purpose, and the one exception to the shared guide's rule on abstract members: the app finds
out there is something to translate. One that extends the English class shows English instead.

What the agent or the router wrote, such as a tool's title or an error message, is shown as it was
written. More is in [`DEVELOPMENT.md`](DEVELOPMENT.md#translations).

<!-- /agents-only -->

## Commits, PRs, and changelogs

### PR titles and commits

PR titles follow [Conventional Commits](https://www.conventionalcommits.org/):

- `fix(scope): description` — bug fix
- `feat(scope): description` — new feature
- `refactor(scope)!: description` — breaking change (note the `!`)
- `chore(scope): description`, and likewise `docs`, `test`, and `ci`

<!-- agents-only -->

A scope is required. It is the affected package (`core`, `ui`, `voice`, `a2ui`, `openui`), or `samples`, `ci`,
`deps`, or `repo`. List more than one separated by commas: `fix(core,voice): …`.
[`pr_title.yml`](.github/workflows/pr_title.yml) checks it.

<!-- /agents-only -->

### Changelog policy

Every PR that changes package behavior updates the affected package's `CHANGELOG.md` under the
`Upcoming` heading. **Keep entries to a line or two**: what changed and, for a value change, the
old and new values. Rationale and implementation detail belong in the PR, not here.

<!-- agents-only -->

Entries live under these labels, used verbatim:

```markdown
## Upcoming

💥 Breaking

- `ToolApproval` now takes `title` as a positional parameter (`const ToolApproval('...')`).

✅ Added

- `Conversation.isOnCall`: whether the agent is on the session's call.

🔄 Changed

- Updated the default `padding` of `MessageList` from `EdgeInsets.fromLTRB(16, 12, 16, 16)` to
  `EdgeInsets.all(16)`.

⚠️ Deprecated

- `AgentSessionController.send`. Use `createResponse` instead.

🐞 Fixed

- A tool call that starts a turn early no longer leads to a duplicate turn.
```

An entry says what differs from the last published version, once: don't list a bug that was never
released, or a step that a later PR replaced. A type that another package re-exports or returns
needs an entry in that package's changelog too.

<!-- /agents-only -->

A raised minimum Flutter or Dart version, a tightened dependency constraint, and a changed default
are `🔄 Changed`. A raised floor is **not** breaking: code keeps compiling, older SDKs simply stop
resolving the new version.

Prefer **one short bullet** per entry, describing the functional change. Longer entries are
acceptable for user-visible multi-facet features, but avoid sub-bullets, per-method enumeration,
and internal implementation notes.

### Cross-package PRs

If a PR touches several packages, update each package's `CHANGELOG.md` separately. Version bumps
between the packages are handled by the release: do not write entries for them by hand.

### Releasing

<!-- agents-only -->

All published packages release together at one version. The steps are in
[`DEVELOPMENT.md`](DEVELOPMENT.md#releasing), and the `release-pr` skill in `.claude/skills` does
them. Bump a `version:` only in a release PR.

<!-- /agents-only -->

## Where to look when you're stuck

<!-- agents-only -->

- **Repo overview for agents**: [`CLAUDE.md`](CLAUDE.md), which points here for style rules.
- **Development guide**: [`DEVELOPMENT.md`](DEVELOPMENT.md), for package areas, setup, releasing,
  and the generated client.
- **Testing guide**: [`TESTING.md`](TESTING.md), for how to write effective tests.
- **Melos commands**: the `melos` section of [`pubspec.yaml`](pubspec.yaml), or `melos run` with no
  script.
- **Design source**: the Agent SDK design in Figma, read through the Figma MCP when implementing UI.

<!-- /agents-only -->

When something isn't covered here and isn't obvious from surrounding code, prefer to ask in the PR
rather than guessing. If a convention isn't documented, propose adding it to this guide as part of
the PR.
