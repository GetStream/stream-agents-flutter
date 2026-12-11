#!/bin/bash
# Fails when a copy that spec/SOURCE lists is not the Agents file it records, as after a hand edit.
# Refresh the copies with scripts/sync-spec.sh instead.
set -euo pipefail
cd "$(dirname "$0")/.."

status=0
while read -r blob from to; do
  if [ "$(git hash-object "$to")" != "$blob" ]; then
    echo "$to is not $from at $blob"
    status=1
  fi
done < <(grep -E '^[0-9a-f]{40} ' spec/SOURCE)
exit $status
