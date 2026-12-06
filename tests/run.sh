#!/usr/bin/env bash
# Runs entrypoint.sh against sample events with a fake gh on PATH.
set -uo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
failures=0

export PATH="$root/tests/bin:$PATH"
export GITHUB_REPOSITORY="owner/repo"

# run <event> <expected exit code>; set GH_FAIL and INPUT_* before calling.
run() {
  export GITHUB_EVENT_PATH="$root/tests/events/$1.json"
  export GH_LOG="$work/gh.log"
  : >"$GH_LOG"
  bash "$root/entrypoint.sh" >"$work/stdout" 2>&1
  local code=$?
  if [[ "$code" != "$2" ]]; then
    fail "$1: exit code $code, expected $2"
    cat "$work/stdout"
  fi
  unset GH_FAIL INPUT_LABEL INPUT_REMOVE_WHEN_UNASSIGNED
}

fail() { echo "FAIL: $1"; failures=$((failures + 1)); }
expect_log() { grep -qxF -- "$2" "$GH_LOG" || fail "$1: gh log missing '$2'"; }
reject_log() { ! grep -qxF -- "$2" "$GH_LOG" || fail "$1: gh log has '$2'"; }
expect_out() { grep -qF -- "$2" "$work/stdout" || fail "$1: output missing '$2'"; }

# One assignee: the label exists, so it is only added.
run assigned 0
expect_log assigned "repos/owner/repo/labels/assigned"
reject_log assigned "repos/owner/repo/labels"
expect_log assigned "repos/owner/repo/issues/7/labels"
expect_log assigned "labels[]=assigned"

# Label missing: it is created with the color first, then added.
GH_FAIL="repos/owner/repo/labels/assigned 404" run assigned 0
expect_log create "repos/owner/repo/labels"
expect_log create "name=assigned"
expect_log create "color=1d76db"
expect_log create "labels[]=assigned"

# Label created by someone else at the same time (422) is fine.
GH_FAIL="repos/owner/repo/labels/assigned 404
repos/owner/repo/labels 422" run assigned 0
expect_log race "labels[]=assigned"

# Unassigned, but someone is still assigned: keep the label.
run unassigned-one-left 0
reject_log one-left "DELETE"
expect_log one-left "labels[]=assigned"

# Last assignee removed: remove the label.
run unassigned-none 0
expect_log none "DELETE"
expect_log none "repos/owner/repo/issues/7/labels/assigned"

# Removing a label that is not on the issue (404) is not an error.
GH_FAIL="repos/owner/repo/issues/7/labels/assigned 404" run unassigned-none 0
expect_out missing "nothing to do"

# remove-when-unassigned false: leave the label alone.
INPUT_REMOVE_WHEN_UNASSIGNED=false run unassigned-none 0
[[ ! -s "$GH_LOG" ]] || fail "no-remove: gh was called"

# Other API errors fail the job.
GH_FAIL="repos/owner/repo/issues/7/labels 403" run assigned 1
expect_out forbidden "::error::Could not add label 'assigned' to #7"
GH_FAIL="repos/owner/repo/issues/7/labels/assigned 403" run unassigned-none 1
expect_out forbidden-remove "::error::Could not remove label"
GH_FAIL="repos/owner/repo/labels/assigned 403" run assigned 1
expect_out forbidden-read "::error::Could not read label"

# Spaces and emoji: raw in the POST body, percent encoded in URLs.
INPUT_LABEL="in progress 💻" run assigned 0
expect_log emoji "repos/owner/repo/labels/in%20progress%20%F0%9F%92%BB"
expect_log emoji "labels[]=in progress 💻"
INPUT_LABEL="in progress 💻" run unassigned-none 0
expect_log emoji-remove "repos/owner/repo/issues/7/labels/in%20progress%20%F0%9F%92%BB"

# pull_request_target events use the pull request number.
run pr-assigned 0
expect_log pr "repos/owner/repo/issues/9/labels"

# Other events fail with a clear error and no API calls.
run comment 1
expect_out comment "::error::This action only runs on issues"
[[ ! -s "$GH_LOG" ]] || fail "comment: gh was called"

if ((failures > 0)); then
  echo "$failures check(s) failed"
  exit 1
fi
echo "All tests passed"
