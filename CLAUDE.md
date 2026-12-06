# label-assignee

Composite GitHub Action that adds a label to issues and pull requests that have an assignee, and removes it when the last assignee is removed.

## Layout

- `action.yml`: composite action, one bash step that runs `entrypoint.sh`.
- `entrypoint.sh`: the logic. Reads the event file with `jq` and calls the GitHub API with `gh api`.
- `tests/run.sh`: runs `entrypoint.sh` against `tests/events/*.json` with the fake `gh` in `tests/bin/`.
- `.github/workflows/example.yml`: the workflow this repo runs on itself.

## Test

CI (`.github/workflows/ci.yml`) runs:

```sh
shellcheck entrypoint.sh tests/run.sh tests/bin/gh
bash tests/run.sh
```

plus actionlint through `raven-actions/actionlint@v2.3.0`.

## Release

Tags `v1.0.0` and `v1` point to the same commit, with a GitHub release for `v1.0.0`. Users pin `@v1`. For a new v1.x.y release, tag it and move `v1` to it.

## Rules

- Inputs reach the script through `env:` only. Never put `${{ }}` inside a `run:` script.
- Call the GitHub API with `gh api`.
- Pull requests are handled through `pull_request_target`. The action only reads the event payload. Never check out or run code from the PR head.
- Workflows use `actions/checkout@v7` with `persist-credentials: false`.
