---
name: release-pr
description: >
  Open a release PR for stream-agents-flutter: bump the version in the root pubspec's melos block and every
  publishable package's pubspec, finalise their CHANGELOGs, and open a PR against main with auto-generated release
  notes.
disable-model-invocation: true
argument-hint: "[version]"
arguments: [version]
allowed-tools:
  - Bash(git *)
  - Bash(gh *)
  - Bash(melos *)
  - Bash(which *)
  - Bash(grep *)
  - Bash(sed *)
  - Bash(curl *)
  - Bash(flutter *)
  - Read
  - Edit
  - Write
---

# release-pr

Opens a release PR for stream-agents-flutter. Branch `release/v<X.Y.Z>` → base `main` → title
`chore(repo): release v<X.Y.Z>`.

**This skill only opens the PR.** After merge, tagging and pub.dev publishing are automatic:
[`release_tag.yml`](../../../.github/workflows/release_tag.yml) extracts `vX.Y.Z` from the commit message and
pushes the tag; [`release_publish.yml`](../../../.github/workflows/release_publish.yml) publishes to pub.dev
over OIDC and creates the GitHub Release. See the "Releasing" section of `DEVELOPMENT.md`.

If `$version` is provided (e.g. `/release-pr 0.10.0`), use it. Strip any leading `v`. Otherwise derive and
confirm per [Choosing the version](#choosing-the-version).

## Key facts for this repo

- **Derive the publishable set; don't assume it.** `melos list --no-private -p` prints one absolute path per
  publishable package, and the steps below are written to loop over it. Everything else — the two
  `*_conformance` packages and the galleries in `packages/stream_agents_a2ui/example` and
  `packages/stream_agents_openui/example` — is private through `publish_to: none`,
  and `--no-private` is what keeps it out of both `lint:pub` and `release:pub`; the apps under `examples/` are
  outside the workspace and depend on the packages by `path:`. Today the set is `stream_agents_core`,
  `stream_agents_ui`, `stream_agents_voice`, `stream_agents_a2ui` and `stream_agents_openui`; run the command
  anyway rather than trusting that.
- **The whole set releases together, at one version.** `release_tag.yml` pushes a single plain `vX.Y.Z` —
  never per-package tags — and `release_publish.yml` titles the GitHub Release from it, so independent
  per-package versions have nowhere to live. `release:pub` passes `--no-published`, so a re-run skips every
  package already live at that version.
- **CHANGELOGs are hand-curated.** Never run `melos version` — it regenerates entries from commit messages and
  clobbers the curated `## Upcoming` bullets. Releasing means *promoting* `## Upcoming` to `## X.Y.Z`.
- **The `release/` branch is required.** `pr_title.yml`'s `Check Changelog Placement` fails a PR that adds a
  `## X.Y.Z` heading unless its head branch starts with `release/`.
- **The melos config is the `melos:` section of the root `pubspec.yaml`** (Melos 7+), not a `melos.yaml`, and
  the packages resolve together as a pub workspace. That changes step 2: see there.
- **0.9.0 was released from GetStream/Agents**, before the packages moved here, so this repo has no tag before
  its first release. Never tag `v0.9.0` here: no commit here is 0.9.0, and a pushed `v*` tag starts
  `release_publish.yml`.

## Inputs

1. **Version** (`X.Y.Z` or `X.Y.Z-suffix`). Use `$version` if supplied; otherwise derive it below and confirm
   with the user. Don't silently infer.
2. **Previous tag** for the release-notes diff: `git fetch --tags && git tag -l 'v*' --sort=-v:refname | head` —
   the most recent tag of the same train (stable = no hyphen in the tag; pre-release = matches the same suffix
   prefix). Read tags, not `gh release list`: a release run that stopped before creating its GitHub release
   still leaves its tag. Before this repo's first release there is none: leave `previous_tag_name` out in
   step 6, so the notes start at the move.

A release is warranted when at least one publishable package has a non-empty `## Upcoming` section in its
`CHANGELOG.md`. If none does, say so and stop — there is nothing to release.

## Choosing the version

Two steps: classify the release from the CHANGELOGs, then map that onto the current version.

**1. Classify.** Read every publishable package's curated `## Upcoming` section — the same bullets that become
the release notes, so they are the authority on what the release contains:

```bash
melos list --no-private -p | while read -r dir; do
  echo "── $dir"
  sed -n '/^## Upcoming/,/^## [0-9]/p' "$dir/CHANGELOG.md"
done
```

One version covers the whole set, so the **strongest** classification across those sections is the release's
classification: one breaking bullet in one package makes the whole release breaking.

This repo's sections are `💥 Breaking`, `✅ Added`, `🔄 Changed` and `🐞 Fixed`, but a bullet can sit in the
wrong one, so a keyword grep is a **signal, not a verdict**:

```bash
melos list --no-private -p | while read -r dir; do
  sed -n '/^## Upcoming/,/^## [0-9]/p' "$dir/CHANGELOG.md" | grep -in 'breaking\|removed\|renamed'
done
```

**Actually read the section** and classify it yourself:

- **breaking** — an existing API is removed, renamed without a compatible alias, changes signature, or changes
  behaviour in a way that breaks callers.
- **compatible, adds API** — new fields, new methods, new events, new optional parameters.
- **no public API change** — internal fixes, docs, dependency bumps.

**Deprecations are not breaking** — a deprecated API still works, so a release that only deprecates (e.g.
renamed types shipped with backwards-compatible `typedef` aliases) is compatible. A rename **without** an
alias is breaking.

**2. Map onto the current version.** The same release is a different bump depending on where the package sits,
per the Dart community convention in
[Package versioning](https://dart.dev/tools/pub/versioning#semantic-versions):

> Although semantic versioning doesn't promise any compatibility between versions prior to `1.0.0`, the Dart
> community convention is to treat those versions semantically as well. The interpretation of each number is
> just shifted down one slot: going from `0.1.2` to `0.2.0` indicates a breaking change, going to `0.1.3`
> indicates a new feature, and going to `0.1.2+1` indicates a change that doesn't affect the public API.

Read the current version first and pick the column from it, rather than assuming either regime:

```bash
melos list --no-private -p | while read -r dir; do grep -H '^version:' "$dir/pubspec.yaml"; done
```

| Release | at/above `1.0.0` | below `1.0.0` |
| --- | --- | --- |
| breaking | major | minor |
| compatible, adds API | minor | patch |
| no public API change | patch | patch |

As of 0.9.0 the whole set is below `1.0.0`, so the right-hand column applies: a breaking release is a
**minor** bump and a feature release is a **patch** bump. A release with no public API change is a **patch**
bump too, not a build (`+1`): `release_tag.yml` and `release_publish.yml` don't take a `+` in the tag, so
`v0.9.0+1` would tag `v0.9.0`. Lockstep means one column for the whole
set, so if packages ever straddle `1.0.0`, pick the column from the lowest-versioned one — that is the package
whose consumers a wrong slot would strand.

The shift matters because a caret constraint stops at the leading significant digit: `^1.4.1` means
`>=1.4.1 <2.0.0`, while `^0.5.1` means `>=0.5.1 <0.6.0`. Bumping that slot strands every consumer on the old
caret until they hand-edit their pubspec — so bump it only for a genuinely breaking release.

State the proposed version, what in `## Upcoming` drove the classification, and which column you used; then
ask the user to confirm — **they still decide**. If they supply a version that disagrees with the derivation,
say so once, then use theirs.

> There is no undo: pub.dev cannot delete a published version. Get the bump right before merge.

## Pre-flight

Run these checks. **If any fail, stop, surface the failing check to the user, and do not try to auto-fix** (no
stashing uncommitted work, no force-pulling, no killing processes).

- `git status --short -uno` clean after `git checkout main` + `git pull --ff-only`.
- `which melos` and `gh auth status` succeed.
- `gh pr list --head release/v<version> --state all --json number` returns `[]`.
- Latest CI on `main` is green: `gh run list --commit "$(git rev-parse HEAD)"` — no failures among the runs for
  the tip. `--branch main --limit 5` isn't enough here: scheduled runs push the tip's own runs off the list.
- **No `git:` or `path:` entry under any publishable package's `dependencies`.** pub.dev rejects both, and
  `release:pub` publishes in dependency order, so the packages ahead of the offender go live and only it
  fails — leaving the version half-published, after the tag is already pushed:

  ```bash
  melos list --no-private -p | while read -r dir; do
    grep -n -B2 -A4 -E '^\s+(git|path):(\s*$|\s+[^[:space:]^<>="0-9])' "$dir/pubspec.yaml"
  done
  sed -n '/^melos:/,$p' pubspec.yaml | grep -n -B2 -A4 -E '^\s+(git|path):(\s*$|\s+[^[:space:]^<>="0-9])'
  ```

  A `path:`/`git:` entry under **`dev_dependencies`** is fine — pub ignores those when publishing. Only a real
  `dependencies` entry blocks.
  The pattern skips a version constraint on the `path` package itself (`path: ^1.9.0`). Match on the
  dependency key and its source rather than a URL spelling: `git:` takes a scalar URL as well as
  a map, and the URL need not end in `.git`. In particular check `stream_core` and `stream_core_flutter`: if
  one is pinned to a git ref
  for development, it must be back on a published version constraint before release. Surface it and stop —
  don't pick the constraint yourself.

  Once the user gives you the constraint, set it in the manifest that has it, as part of step 2: neither
  `stream_core` nor `stream_core_flutter` is in the root `pubspec.yaml`'s melos block.
- **Every publishable package is on pub.dev**: `curl -s -o /dev/null -w '%{http_code}\n'
  https://pub.dev/api/packages/<package>`. A `404` doesn't stop the release, but tell the user now: pub.dev
  publishes over OIDC only a package that already exists, so `release_publish.yml` fails on it. They then
  publish it by hand from the tag, move it to the `getstream.io` publisher, turn on automated publishing, with
  publishing from `workflow_dispatch` events too, and re-run the job (`DEVELOPMENT.md`, "Releasing").

## Steps

### 1. Branch off main

Pre-flight already left you on `main` with latest. Just create the release branch:

```bash
git checkout -b release/v<version>
```

### 2. Bump the version

**Edit every version and every constraint between the packages by hand, then check with bootstrap.**
Bootstrap can't propagate them here: the packages are a pub workspace, so the root resolves every member
before melos runs, and a single stale `^<prev>` fails that resolution.

- **Each publishable package's `pubspec.yaml`** — set `version: <version>`, the same version in all of them.
- **The root `pubspec.yaml`** — in the `melos:` section's `command.bootstrap.dependencies` block, set
  `<pkg>: ^<version>` for every publishable package it lists.
- **Every constraint on a publishable package** in the workspace's manifests — the packages and
  `packages/stream_agents_a2ui/example` and `packages/stream_agents_openui/example` — set `^<version>`.
  Find them with `grep -rn --include=pubspec.yaml -E '^\s+stream_agents_[a-z0-9_]+: \^' pubspec.yaml packages`.
  The conformance packages depend on theirs at `any`; leave them.

Leave the `version:` field in `packages/*/example/pubspec.yaml` alone — an example carries its own app
version and does not track the SDK.

**Then run:**

```bash
melos bootstrap
```

If resolution fails, a `^<prev>` constraint was missed. If it rewrites a constraint in a `pubspec.yaml`, line
that constraint up with the melos block and commit it, since `release_publish.yml`'s dry run fails on a
changed tree. It then runs the
`version:update` hook, which writes the version into `packages/stream_agents_core/lib/src/version.dart`. Do
**not** run `melos version`.

That hook is the one piece not yet generalised: `tool/generate_version.dart` hardcodes `stream_agents_core` as
the package it reads the version from. Adding a second publishable package that ships its own `version.dart`
means teaching the script about it — the skill will not do it for you.

The apps under `examples/` commit their `pubspec.lock`, which records the packages' versions. Bring them up to
date as well:

```bash
for app in examples/*/; do (cd "$app" && flutter pub get); done
```

Only the `version:` lines of the `stream_agents_*` packages should change in them. If other packages move too,
your Flutter isn't the one the locks were written with: restore the locks and run it again with the newest
stable Flutter, which `.github/actions/setup-flutter` installs in CI.

Verify the diff shape against the previous release PR:

```bash
gh pr list --search '"chore(repo): release v" in:title' --state merged --limit 5 --json number,title
git diff --stat
gh pr diff <prev-release-pr-number> --name-only   # for comparison
```

Nothing but pubspecs, the examples' `pubspec.lock`, the CHANGELOGs and `version.dart` should appear. Before
this repo's first release there is no previous release PR to compare against.

### 3. Finalise the CHANGELOGs

Every publishable package needs a `## <version>` section, and it must be non-empty — pana fails on an empty
or a missing one. A package released in lockstep with no changes of its own still needs one, which is why
this is a decision tree rather than a single rule. For each package, **apply the first matching rule**:

1. **Top section is `## Upcoming`** → rename it to `## <version>`. Keep the curated bullets exactly as they
   are, sub-headings included — do not add, rewrite, or regenerate them.
2. **No `## Upcoming`, but the package depends on another publishable package** → add just the dep-bump line:

   ```
   ## <version>

   - Updated `<dep>` dependency to [`<version>`](https://pub.dev/packages/<dep>/changelog).
   ```

3. **No `## Upcoming` and nothing else to say** (internal-only changes, test fixes, refactors, or genuinely
   nothing) → add `## <version>` followed by `- Minor bug fixes and improvements`.

Note what is *not* here: writing fresh bullets from `git log`. The CHANGELOGs are hand-curated, so an
unreleased user-facing change that never got an `## Upcoming` bullet is a gap to raise with the user, not one
for this step to fill in.

### 4. Analyze, then commit

```bash
melos run analyze
```

If it fails, surface to the user and stop.

```bash
git status --short          # nothing untracked should be release material
git add -u                  # tracked modifications only
git commit -m "chore(repo): release v<version>"
```

`git add -u`, not `-A`: pre-flight's `git status --short -uno` ignores untracked files, so `-A` would sweep
local artifacts into the release commit. If a release ever needs a genuinely new tracked file, add it by path.

Single commit. **The message format is load-bearing** — `release_tag.yml` parses `vX.Y.Z` out of it, and gates
on the tip commit of `main`, so the PR must be **squash-merged**. Rebase-merging a PR of more than one commit
would leave another commit at the tip, and the tag job would silently never fire.

`melos run lint:pub` is deliberately **not** in this step: it shells out to `pub publish --dry-run`, which
fails any dirty tree with "N checked-in files are modified in git". It can only pass once the release commit
exists — hence step 5.

### 5. Verify publishability, then push

```bash
melos run lint:pub
```

This is the real publish gate, and anything it reports blocks: `release_publish.yml` runs this same dry run
before `release:pub`, after the tag is pushed.

- **"Package validation found the following error"** — blocks. `release:pub`'s `pub publish -f` does **not**
  bypass errors either. Must be fixed before merge.
- **"potential issue" / "Package has N warnings"** — blocks too: the dry run exits non-zero on a warning, so
  the publish run would stop before publishing. Fix it before merge. A hint (such as "previous version is
  …") doesn't fail the dry run.

A common error is a `lib/` or `test/` file importing a package absent from its own package's `dependencies` /
`dev_dependencies`; it resolves locally through a transitive dep and only `pub publish` catches it. Fix at the
import or by declaring the dep, and tell the user the release PR now carries a source change.

If it fails, surface to the user and stop — don't push.

```bash
git push -u origin release/v<version>
```

### 6. Generate the PR body

`release_publish.yml` creates the GitHub Release with `generate_release_notes: true`, so the PR body should be
**exactly** what GitHub's release UI produces — no template wrapper, no extra description, no CLA checkboxes.
The "New Contributors" block GitHub auto-appends stays in.

```bash
gh api repos/GetStream/stream-agents-flutter/releases/generate-notes \
  -f tag_name=v<version> \
  -f previous_tag_name=v<previous> \
  -f target_commitish=main \
  --jq .body > /tmp/release-notes.md
```

- `tag_name`: the tag we'll create (need not exist yet).
- `previous_tag_name`: the most recent tag of the same train. Leave it out when there is none (see Inputs).
- `target_commitish`: `main`, not the release branch — the notes should cover every commit between
  `previous_tag_name` and where the tag will land after merge.

Read the file once to skim. If a PR title looks wrong, fix it on the originating PR upstream and re-run the
API call; don't hand-edit `/tmp/release-notes.md`.

### 7. Open the PR

```bash
gh pr create \
  --base main \
  --head release/v<version> \
  --title "chore(repo): release v<version>" \
  --body-file /tmp/release-notes.md
```

Return the PR URL.

**Tell the user to squash-merge it** (see step 4 for why), and repeat any package pre-flight found missing
from pub.dev.

## After merge (FYI)

`release_tag.yml` extracts `vX.Y.Z` from the tip commit and pushes the tag with the CI bot's app token.
`release_publish.yml` fires on that tag push, waits for approval in the `pub.dev` environment, checks that
every package is at the tag's version, runs `melos run lint:pub` then `melos run release:pub` (OIDC), and
creates the GitHub Release with generated notes. A package that fails to publish doesn't stop its dependents:
if `stream_agents_core` or `stream_agents_ui` fails, fix it and re-run at once, since its dependents are
already live. `--no-published` makes a re-run against a version already live on pub.dev a clean no-op. Past
GitHub's re-run window, start `release_publish.yml` by hand **on the tag** (`gh workflow run
release_publish.yml --ref v<version>`); pub.dev accepts that run's uploads only for a package with publishing
from `workflow_dispatch` events turned on. On a branch the `pub.dev` environment refuses it, since it deploys
only `v*` tags.

## Don't

- **Never bump the breaking slot without a breaking change** in `## Upcoming` — below `1.0.0` that slot is the
  **minor**, and bumping it strands every consumer on the old caret. See
  [Choosing the version](#choosing-the-version).
- **Never run `melos version`** — it clobbers the hand-curated CHANGELOG.
- **Never create a GitHub release** (`gh release create`, `POST /repos/.../releases`). Step 6 uses
  `generate-notes`, which is read-only; the release itself is created by `release_publish.yml`.
- **Never push a tag** — `release_tag.yml` does it on merge.
- **Never run `melos run release:pub`** — that's the publish step, triggered by the workflow on tag push. Even
  if the user asks, refuse: running it locally publishes from an unreviewed working tree.
- **Never merge the PR.** Return the URL and stop.
