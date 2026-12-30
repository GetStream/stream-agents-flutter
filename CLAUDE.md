# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) and other coding agents when working with code in this
repository.

> **Before writing or reviewing code, read [`STYLE_GUIDE.md`](STYLE_GUIDE.md).** It is the source of truth for coding
> conventions, package boundaries, theming, testing, and changelog policy. Before adding or changing public API, read
> [`style_guides/API_DESIGN.md`](style_guides/API_DESIGN.md), the forward-compatibility rules shared with the other Stream
> Flutter SDKs. See [`TESTING.md`](TESTING.md) for guidance on writing effective tests, and
> [`EFFECTIVE_DART_DOC.md`](EFFECTIVE_DART_DOC.md), a vendored copy of Effective Dart's documentation guide, before writing
> any dartdoc; the style guide wins where they disagree. This file is a repo overview; the style guide is the rulebook.

## Overview

The Flutter and Dart SDK for Stream Agents: a pub workspace managed with [Melos](https://melos.invertase.dev).

- `packages/stream_agents_core`: pure-Dart client, socket, and conversation state
- `packages/stream_agents_ui`: Flutter controllers and chat UI
- `packages/stream_agents_voice`: voice and camera calls
- `packages/stream_agents_a2ui`, `packages/stream_agents_openui`: renderers of generated UI
- `packages/stream_agents_*_conformance`: unpublished upstream conformance suites
- `examples/`: sample apps and the Widgetbook, outside the workspace

[`DEVELOPMENT.md`](DEVELOPMENT.md) describes the areas inside each package, the translations, the files copied from
GetStream/Agents, how the client is generated, and how to release.

## Public repository

This repository is public. Every commit, and every pull request, even a closed one, can be read by anyone, and removing
content once it was pushed needs GitHub Support. Never add details of Stream's private backend or internal tooling, in
code, docs, scripts, agent instructions or skills:

- database names, schemas, tables and columns;
- service names, ports, topology and internal hostnames;
- names, paths and layout of private repositories, and their binaries and flags;
- internal environment variables, feature flags, test profiles and credentials;
- logs, configs or command output from those systems.

The public API, as the SDK uses it, is fine, and so is what is public in GetStream/Agents. Tooling and agent skills that
need backend internals belong in a private repository. If a change needs such details, stop and ask instead of committing
them.

## Common commands

Run from the repository root.

```bash
melos bootstrap              # after any pubspec change
melos run lint:all           # analyze + format check + package boundaries
melos run format
melos run generate           # component themes, after changing a *_theme.dart
melos run test:all
melos run analyze:examples   # the apps under examples/ are outside the workspace
melos run test:examples
```
