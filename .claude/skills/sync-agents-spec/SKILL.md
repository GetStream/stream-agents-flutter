---
name: sync-agents-spec
description: >
  Re-sync stream-agents-flutter with GetStream/Agents: work out what drifted, refresh the copies in spec/,
  regenerate the API client, adapt the SDK to what changed, and prove the drift is gone. Use it when the
  "Agents drift" workflow fails or its issue is open, when given a link to such a run, or when asked to sync,
  re-sync, refresh or regenerate the spec, the OpenAPI client or the generated API.
argument-hint: "[link or id of the failed run]"
---

# sync-agents-spec

The SDK is generated and tested against copies of GetStream/Agents files. `spec/SOURCE` names the Agents commit
and each file; "Files from GetStream/Agents" in `DEVELOPMENT.md` says what reads them. The `Agents drift` workflow
([`agents-drift.yml`](../../../.github/workflows/agents-drift.yml)) checks them against Agents' `main` every
working day.

The sync itself is one command. The work is deciding what the SDK owes its callers for what changed.

## 1. Read the failure

```bash
gh run list --workflow agents-drift.yml -L 10
gh run view <run id> --log-failed | cut -f3- | grep -vE '^\S+ \S*\[36;1m' | tail -80
```

Tell drift from a run that broke. It is drift only if one of these steps failed:

| Step | What it means |
| --- | --- |
| Generated client matches Agents' spec | an operation the SDK calls, or a type it uses, changed |
| Posture and wire tests against Agents' files | the router sends a name the SDK has no constant for, or no longer lets a device make a call the SDK makes |
| The sample's UIComponents.json matches Agents' example | the example agent's component library changed |

Any other failed step (download, setup) is not drift: re-run the job and say so. A step after the comparisons can
fail too, such as the one that opens the issue. Report it, but keep it out of the sync.

Find the first failed run after the last green one: the drift started between them.

## 2. Start from the latest `main`

The scheduled run used the `main` of that morning. `git fetch origin`, and check that no merged or open PR already
syncs the spec:

```bash
git log --oneline -5 origin/main -- spec
gh pr list --search "spec in:title,body" --json number,title,headRefName
```

If the working branch is behind `origin/main`, update it first, so the sync isn't done against an old copy.

If a PR already syncs the spec and is still open, `main` keeps failing until it merges, and Agents may have moved
past it. Ask the user whether to continue on its branch, unless they said so. There, the report against `HEAD`
shows what is new since that PR, and against `origin/main` what the whole PR brings. Update its title and description
to cover both.

## 3. Sync

It needs a clone of GetStream/Agents. The script only fetches in it and reads with `git show`, so a clone with
another branch checked out, or with uncommitted work, is safe. Without one, a partial clone outside this repo is
enough:

```bash
git clone --filter=blob:none --no-checkout https://github.com/GetStream/Agents <dir>
```

Check that `dart --version` works before running it, and put the Flutter SDK's `bin` on `PATH` if not. Without
`dart` the script refreshes `spec/` and then stops, leaving the client as it was.

```bash
scripts/sync-spec.sh <agents clone>
.claude/skills/sync-agents-spec/scripts/drift_report.sh <agents clone>
```

Never edit a copy by hand: `melos run check:spec` fails on one that isn't the blob `spec/SOURCE` records.

## 4. Analyse what drifted

`drift_report.sh` compares with `HEAD`, or with the ref given after the clone, such as `origin/main` once the sync is
committed. It lists the frames, commands, operations and fields that came or went, the Agents commits behind them, and
the notes Agents keeps for its SDKs. It also prints the old and new description of each field of the types the SDK
uses, and of an error's body: a field can change its meaning and keep its name and type. A description that was added
or removed shows with `(none)` for the missing side. Read an added one like a reworded one, since it can say that a
device is now refused the field.

It ends with a warning when something was removed, other than an enum value, which `router_names_test.dart` reports, a
field of an error's body, whose description shows as gone if it had one, or a query parameter of `watchSession`. Only
the `spec/openapi.yaml` diff below shows that parameter, and an error's field that had no description.

Then read, in this order, with `<base>` the ref the report compared with:

1. **The notes for the SDKs.** Each says which SDKs a change concerns and what they must do. Look for Flutter,
   Dart, or "device SDKs".
2. **`git diff <base> -- spec/router`**, whole. It is short, and only it shows a field dropped from one frame while
   another still has it.
3. **`git diff <base> -- spec/openapi.yaml`**. Most of it is server-side. Read what a device can see: the operations
   marked `x-client-accessible: true`, the types they use, and `watchSession`, whose description documents the socket.
   The SDK calls only those in `packages/stream_agents_core/tool/generate.dart`, so a change to another one is at most
   a feature of its own.
4. **The Agents commit** of each change that concerns a device (`git -C <clone> show <sha>`), for the reason and
   what happens with older routers.

The checks don't see everything, so look for these yourself:

- **A new command or operation** a device may use. Nothing fails when the SDK lacks it.
- **A changed meaning** under the same name: a field that is now always empty, a new `context` or `code` of an
  `error`, a new status in a plain string, a new policy that refuses a request. The report shows it only where a
  description says so, for the fields of a type and of an error's body, not for those of a frame. Grep the SDK's docs
  and code for the field and check that what they say is still true. Correct a doc comment that no longer is, and
  raise the change itself (step 5).

Sort each change into one of: nothing to do (server-side or reworded), needed for the sync, a feature of its own,
or one that may break an app. Tell the user which is which, with the Agents PR for each.

## 5. Stop for what may break an app

A sync only adds. **When something the SDK exposes is removed, renamed or made stricter, raise it with the user and
wait for their decision** before adapting to it, however small it looks and even when every check passes. A rename is
a removal and an addition.

| Drift | What it does to an app | Do the checks see it? |
| --- | --- | --- |
| A frame, or a field of one, is no longer sent | what the app shows or does for it stops | **no** |
| A command is no longer taken | the SDK's method for it does nothing | **no** |
| A field of an answer was optional and is now required | the regenerated client throws on the answer of an older router that leaves it out | only as a lint, whose fix hides it |
| A meaning, a default, an error `code` or a policy changed | the app reads it wrongly, or is refused | **no** |
| An enum value is gone | what the app does for that value stops | `router_names_test.dart` |
| A field is gone, is now optional or has another type | a public type or method can't keep its promise | the SDK doesn't compile |
| A request needs a new field | a public method can't be called as before | the SDK doesn't compile |
| An operation is gone, moved to another path or closed to devices | the SDK's method for it fails, a moved one against older routers | `generate.dart` or `posture_test.dart` |

For each, find what is public: the constant, type, method, stream or callback that carries it, in every package that
exposes it (`grep -rn <name> packages/*/lib examples/*/lib`). `lib/src/generated/` isn't public. Then ask, with:

- what changed, with the Agents PR, and whether older routers still have the old behaviour
- which public API it reaches, and what an app that uses it would see
- the options, such as keeping it as it is, supporting both, deprecating it, or removing it in a breaking release, and
  the one you would pick

Until the user decides, leave the public API as it is, and go on with what doesn't depend on it. If the SDK doesn't
compile without a decision, stop there and ask.

## 6. Adapt the SDK

Do what the sync needs, and nothing more.

| Drift | Change |
| --- | --- |
| New frame | a constant on `AgentEventKind`, with its fields in the doc, and its entry in the list in `router_names_test.dart` |
| New enum value | a constant on its open type, or a value of its enum, and its entry in `router_names_test.dart` |
| Frame no longer sent | raise it (step 5). Keep the constant and its entry in the list: older routers still send it |
| Enum value no longer in the spec | raise it (step 5). Keep the constant, as older routers still send it, and take its entry out of `cases` in `router_names_test.dart`, which lists what the spec has now |
| Field added to a type the SDK reads, or to a frame | nothing: `AgentEvent.fields` has a frame's. Propose it separately if a public type should carry it |
| Field that is now always empty | raise it (step 5), and keep decoding what older routers send |
| Any other row of step 5 | raise it, and wait for the decision |
| `generate.dart`: "no Dart type for" | teach the generator the new schema shape |
| `UIComponents.json` | run the sample's tests, and check that the renderers draw the new components. Raise a component or property that is gone |

- **`lib/src/generated/api.dart` is only ever regenerated.** It isn't exported, so a change in it alone needs no
  CHANGELOG entry.
- **Never make a test pass by loosening it**, such as by filtering a name out of what the router sends.
- **Never remove or rename public API, or change its type, as part of a sync** without the user's decision.
- **A new capability is not part of the sync.** A name for a frame is. Sending a new command, or a new public
  method, is a feature: propose it separately, with the note and the Agents PR.
- **Changed behaviour gets a test**, and a public change an entry under `## Upcoming` in the CHANGELOG of each
  package whose own API or behaviour changed.

## 7. Check

First what the workflow checks, after making sure Agents' `main` hasn't moved past the `agents_commit` just synced:

```bash
git ls-remote https://github.com/GetStream/Agents refs/heads/main
scripts/check-spec.sh
cd packages/stream_agents_core
dart run tool/generate.dart --check
flutter test test/posture_test.dart test/router_names_test.dart
```

If `main` moved, sync again only when the copied files changed. Then the repo's own checks, `melos run lint:all`
and `melos run test:all`, and the sample's tests if `UIComponents.json` changed.

## 8. Hand over

Start with what may break an app (step 5): what the user decided, and what still waits for them. If there is nothing,
say so. Then report what drifted and since when, what changed in the SDK, what was left out and why, and the results
of the checks. Commit, push or open a PR only when the user says so.

- With only copies and the generated client changed: `chore(repo): sync the spec with GetStream/Agents main`.
- With public changes: `feat` or `fix` with the packages as scope, such as `fix(core,voice): …`. CI requires a
  CHANGELOG change in each package the scope names.
- With a breaking change the user decided on: the same with `!`, such as `fix(core)!: …`, and an entry that says what
  an app has to change.

If an `Agents drift` issue is open, the PR closes it. After the merge, `gh workflow run agents-drift.yml` proves
the fix without waiting for the next morning.
