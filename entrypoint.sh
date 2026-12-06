#!/usr/bin/env bash
# Adds a label when an issue or pull request has an assignee, removes it when it has none.
# All inputs arrive through env vars and the event file, never through ${{ }}.
set -euo pipefail

event="${GITHUB_EVENT_PATH:?GITHUB_EVENT_PATH is not set}"
repo="${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is not set}"
label="${INPUT_LABEL:-assigned}"
color="${INPUT_COLOR:-1d76db}"
description="${INPUT_DESCRIPTION:-}"
remove="${INPUT_REMOVE_WHEN_UNASSIGNED:-true}"

# Works for both issues and pull_request_target events.
number=$(jq -r '(.issue // .pull_request).number // empty' "$event")
assignees=$(jq -r '(.issue // .pull_request).assignees // [] | length' "$event")

if [[ -z "$number" ]]; then
  echo "::error::This action only runs on issues and pull_request_target events"
  exit 1
fi

# Label names go in the URL path, so encode them (spaces, emoji, slashes).
encoded=$(jq -rn --arg s "$label" '$s | @uri')

# api <args>: runs gh api. On failure sets status to the HTTP code and error to the message.
status=""
error=""
api() {
  if error=$(gh api --silent "$@" 2>&1 >/dev/null); then
    status=200
    return 0
  fi
  status=$(sed -n 's/.*(HTTP \([0-9]*\)).*/\1/p' <<<"$error" | tail -n 1)
  return 1
}

fail() {
  echo "::error::$1: ${error:-unknown error}"
  exit 1
}

if ((assignees > 0)); then
  # Create the label first so it gets the configured color and description.
  if ! api "repos/$repo/labels/$encoded"; then
    [[ "$status" == 404 ]] || fail "Could not read label '$label'"
    if ! api -X POST "repos/$repo/labels" -f name="$label" -f color="$color" -f description="$description"; then
      # 422 means someone else created it in the meantime.
      [[ "$status" == 422 ]] || fail "Could not create label '$label'"
    fi
    echo "Created label '$label'"
  fi
  api -X POST "repos/$repo/issues/$number/labels" -f "labels[]=$label" ||
    fail "Could not add label '$label' to #$number"
  echo "#$number has $assignees assignee(s), added '$label'"
elif [[ "$remove" == true ]]; then
  if ! api -X DELETE "repos/$repo/issues/$number/labels/$encoded"; then
    [[ "$status" == 404 ]] || fail "Could not remove label '$label' from #$number"
    echo "#$number has no assignees and no '$label' label, nothing to do"
    exit 0
  fi
  echo "#$number has no assignees, removed '$label'"
else
  echo "#$number has no assignees, keeping '$label' (remove-when-unassigned is false)"
fi
