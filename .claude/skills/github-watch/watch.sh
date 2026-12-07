#!/usr/bin/env bash
# Print issue and pull request events, one JSON object per line. Run it as a Monitor command.
# Usage: bash watch.sh OWNER/REPO
set -euo pipefail
# Check the requirements first, so a missing one is reported with how to fix it.
if ! command -v jq >/dev/null 2>&1; then
  echo "watch.sh: jq is required. Install it and run again." >&2
  exit 1
fi
extensions=$(gh extension list 2>/dev/null || true)
if ! grep -qwF 'cli/gh-webhook' <<<"$extensions"; then
  echo "watch.sh: the gh-webhook extension is required. Run: gh extension install cli/gh-webhook" >&2
  exit 1
fi
# Pass gh's stderr (the startup message and errors) to the Monitor too, minus the per-event log lines.
exec 3>&1
gh webhook forward --repo="$1" --events=issues,pull_request 2> >(grep --line-buffered -v '^\[LOG\]' >&3) |
  jq --unbuffered -c '
    select(.action | IN("opened", "reopened", "ready_for_review", "synchronize", "closed"))
    | (.pull_request // .issue) as $x
    | {type: (if .pull_request then "pr" else "issue" end), action, number: $x.number,
       title: $x.title, url: $x.html_url, draft: $x.draft, merged: $x.merged}
    | del(.[] | nulls)'
