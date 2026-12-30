#!/bin/bash
# Prints what changed in the files copied from GetStream/Agents since <base>, as far as a device can
# see it. Run it after scripts/sync-spec.sh.
# Usage: drift_report.sh <path to a GetStream/Agents clone> [base ref of this repo, default HEAD]
set -euo pipefail
agents="${1:?usage: drift_report.sh <agents clone> [base ref]}"
base="${2:-HEAD}"
agents="$(cd "$agents" && pwd)"
cd "$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"

commit() { sed -n 's/^agents_commit=//p'; }
from="$(git show "$base:spec/SOURCE" | commit)"
to="$(commit < spec/SOURCE)"
echo "Agents $from..$to"
if [ "$from" = "$to" ]; then
  echo "spec/SOURCE names the same commit as at $base: nothing to compare."
  exit 0
fi

# Lines only in the old or only in the new version of a file, after a filter has read both.
breaking=
changed() {
  local title="$1" file="$2" filter="$3" old new out
  old="$(git show "$base:$file" | "$filter" | sort -u || true)"
  new="$("$filter" < "$file" | sort -u || true)"
  # A filter that reads nothing on one side would hide what was removed, so it is an error.
  if [ -z "$new" ]; then
    echo "$title: found none in $file, whose layout must have changed. Fix '$filter' in $0." >&2
    exit 1
  fi
  if [ -z "$old" ]; then
    echo "$title: found none in $file at $base, whose layout must have been another. Make '$filter' in $0 read both." >&2
    exit 1
  fi
  out="$(diff <(echo "$old") <(echo "$new") |
    sed -n 's/^</  removed/p; s/^>/  added  /p' || true)"
  echo
  echo "$title:"
  echo "${out:-  none}"
  if grep -q '^  removed' <<< "$out"; then breaking=1; fi
}

# Without `tool_call.`, which the router completes with a phase.
frames() { grep -oE '"type":[[:space:]]*"[A-Za-z0-9_.]+"' | sed -E 's/.*"([^"]+)"$/\1/; /^tool_call\.$/d'; }
phases() { grep -oE 'ToolCallPhase = "[A-Za-z0-9_]+"' | sed -E 's/.*"([^"]+)"$/tool_call.\1/'; }
commands() {
  awk '/^func \(s \*Server\) applyCommand\(/ {on = 1} on && /^}/ {on = 0} on' |
    grep -E '^[[:space:]]*case "' | grep -oE '"[A-Za-z0-9_]+"' | tr -d '"'
}
# As `operationId METHOD path`, so one that moved shows too.
operations() {
  awk '
    function flush() { if (id != "" && open) print id, method, path; id = ""; open = 0 }
    /^  [^ ]/ { flush(); path = $1; sub(/:$/, "", path) }
    /^    (get|put|post|patch|delete|head|options):/ { flush(); method = toupper($1); sub(/:$/, "", method) }
    /^      operationId:/ { id = $2 }
    /^      x-client-accessible: true/ { open = 1 }
    END { flush() }'
}

# Every field name in the file, so one dropped from a single frame shows only in its diff.
# Go writes them as `"name": value`, `frame["name"] = value` or a `json:"name,omitempty"` tag.
keys() {
  grep -oE '"[A-Za-z0-9_]+":|\["[A-Za-z0-9_]+"\]|json:"[A-Za-z0-9_]+' | sed -E 's/^json://; s/[^A-Za-z0-9_]//g'
}
# As `Type.field Type?`, so a field that is no longer optional, or has another type, shows too.
fields() {
  awk '/^final class / { type = $3 } /^  final [^=]*;$/ { sub(/;$/, ""); name = $NF; $1 = ""; $NF = ""; print type "." name $0 }'
}

changed "Frames the router sends" spec/router/sessionws.go frames
changed "Field names on the socket" spec/router/sessionws.go keys
changed "Tool call phases" spec/router/tool_call_state.go phases
changed "Commands the router takes on the socket" spec/router/sessionws.go commands
changed "Operations a device may call" spec/openapi.yaml operations
changed "Fields the SDK sends and reads (? is optional)" \
  packages/stream_agents_core/lib/src/generated/api.dart fields

# As `Type.field<tab>description`, without YAML's quotes: a field can change its meaning and keep its name
# and type. For the types the generated client has, and those of an error's body, which wire.dart decodes by
# hand.
types="$(sed -n 's/^final class \([A-Za-z0-9_]*\).*/\1/p' packages/stream_agents_core/lib/src/generated/api.dart | tr '\n' ' ')"
types="$types ErrorDetail ErrorContext"
meanings() {
  awk -v types="$types" '
    BEGIN { count = split(types, names, " "); for (i = 1; i <= count; i++) used[names[i]] = 1 }
    /^  [^ ]/ { schemas = ($1 == "schemas:"); type = "" }
    schemas && /^    [^ ]/ { type = $1; sub(/:$/, "", type); properties = 0 }
    /^      [^ ]/ { properties = ($1 == "properties:") }
    type in used && properties && /^        [^ ]/ { field = $1; sub(/:$/, "", field) }
    type in used && properties && /^          description: / {
      sub(/^          description: /, ""); gsub(/^\047|\047$/, ""); print type "." field "\t" $0
    }'
}
old="$(git show "$base:spec/openapi.yaml" | meanings | LC_ALL=C sort)"
new="$(meanings < spec/openapi.yaml | LC_ALL=C sort)"
if [ -z "$old" ] || [ -z "$new" ]; then
  echo "Descriptions: found none in spec/openapi.yaml, whose layout must have changed. Fix 'meanings' in $0." >&2
  exit 1
fi
echo
echo "Descriptions that changed (the meaning may have too), of what the SDK sends and reads, and of an error's body:"
# With the one-sided ones: a first description can be the only sign that devices are now refused a field.
reworded="$(LC_ALL=C join -a 1 -a 2 -e '(none)' -o 0,1.2,2.2 -t "$(printf '\t')" <(echo "$old") <(echo "$new") |
  awk -F '\t' '$2 != $3 { print "  " $1; print "    was " $2; print "    now " $3 }')"
echo "${reworded:-  none}"

echo
echo "Copies and generated client:"
git diff --stat "$base" -- spec packages/stream_agents_core/lib/src/generated \
  examples/flutter_assistant/assets/UIComponents.json

if ! git -C "$agents" cat-file -e "$from^{commit}" 2>/dev/null; then
  echo
  echo "$agents is too shallow to have $from, so the Agents commits and notes are left out." >&2
  echo "Run git -C $agents fetch --unshallow, then this again." >&2
  exit 1
fi

echo
echo "Agents commits that touched the copied files:"
sources=()
while read -r _ path _; do sources+=("$path"); done < <(grep -E '^[0-9a-f]{40} ' spec/SOURCE)
git -C "$agents" log --format='  %h %s' "$from..$to" -- "${sources[@]}"

notes=.claude/skills/sdk/notes
if ! git -C "$agents" cat-file -e "$to:$notes" 2>/dev/null; then
  echo "Agents has no $notes at $to. Find where its notes for the SDKs are now, and fix the path in $0." >&2
  exit 1
fi
echo
echo "Notes for the SDKs added or changed in Agents (read with git -C <clone> show $to:<path>):"
git -C "$agents" diff --name-only --diff-filter=AMR "$from" "$to" -- "$notes" | sed 's/^/  /'

if [ -n "$breaking" ]; then
  echo
  echo "SOMETHING WAS REMOVED, RENAMED OR CHANGED ABOVE. It may break an app: raise it with the user before"
  echo "adapting to it (step 5 of the skill)."
fi
