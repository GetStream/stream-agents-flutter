#!/bin/bash
# Copies the GetStream/Agents files this SDK is checked and generated against into spec/ (and the
# sample's UIComponents.json), records where they came from in spec/SOURCE, and regenerates the
# client. Usage: scripts/sync-spec.sh <path to a GetStream/Agents clone> [ref, default origin/main]
set -euo pipefail
agents="${1:?usage: scripts/sync-spec.sh <agents clone> [ref]}"
ref="${2:-origin/main}"
root="$(cd "$(dirname "$0")/.." && pwd)"

# Each Agents file, then where its copy goes.
files=(
  acceleration/api/openapi.yaml spec/openapi.yaml
  acceleration/internal/api/sessionws.go spec/router/sessionws.go
  acceleration/internal/session/tool_call_state.go spec/router/tool_call_state.go
  examples/voice_agents/assistant/UIComponents.json
  examples/flutter_assistant/assets/UIComponents.json
)

git -C "$agents" fetch --quiet origin
sha="$(git -C "$agents" rev-parse "$ref")"
previous="$(sed -n 's/^agents_commit=//p' "$root/spec/SOURCE")"

{
  echo "# Files copied from GetStream/Agents. Refresh with scripts/sync-spec.sh <agents clone> [ref]."
  echo "# Each line: the file's blob in Agents, its path there, and its copy here."
  echo "agents_commit=$sha"
  for ((i = 0; i < ${#files[@]}; i += 2)); do
    from="${files[i]}" to="${files[i + 1]}"
    # Through a temporary file, so a path missing at $sha leaves the copy as it was.
    git -C "$agents" show "$sha:$from" > "$root/$to.new" || { rm -f "$root/$to.new"; exit 1; }
    mv "$root/$to.new" "$root/$to"
    echo "$(git -C "$agents" rev-parse "$sha:$from") $from $to"
  done
} > "$root/spec/SOURCE.new"
mv "$root/spec/SOURCE.new" "$root/spec/SOURCE"

(cd "$root/packages/stream_agents_core" && dart run tool/generate.dart)

# The previous commit is missing when spec/SOURCE named none, or the clone is too shallow to have it.
if [ -n "$previous" ] && git -C "$agents" cat-file -e "$previous^{commit}" 2>/dev/null; then
  echo "Agents commits since $previous that touched these files:"
  sources=()
  for ((i = 0; i < ${#files[@]}; i += 2)); do sources+=("${files[i]}"); done
  git -C "$agents" log --oneline "$previous..$sha" -- "${sources[@]}"
fi
