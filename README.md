# label-assignee

A GitHub Action that adds a label to issues (and optionally pull requests) that have an assignee, and removes it when the last assignee is removed.

- Assigned with at least one assignee: the label is added. If the label does not exist yet, it is created with your color and description.
- Unassigned but someone is still assigned: the label stays.
- Unassigned with nobody left: the label is removed. If it was already gone, nothing happens.
- Any other API error (for example a 403 from missing permissions) fails the job with a clear `::error::`.

Assignees are read from the event payload, so there are no extra API calls to look them up.

Demo (recorded with an older version that used an `ASSIGNED` label):

https://github.com/stavares843/label-assignee/assets/29093946/fd7e7fdb-a0d2-4360-ac93-bdec13aa5335

## Usage

Add `.github/workflows/label-assignee.yml` to your repo:

```yaml
name: Label assignee

on:
  issues:
    types: [assigned, unassigned]

permissions: {}

jobs:
  label:
    runs-on: ubuntu-latest
    permissions:
      issues: write
    steps:
      - uses: stavares843/label-assignee@v1
        with:
          label: assigned
```

### Pull requests too

```yaml
on:
  issues:
    types: [assigned, unassigned]
  pull_request_target:
    types: [assigned, unassigned]

permissions: {}

jobs:
  label:
    runs-on: ubuntu-latest
    permissions:
      issues: write
      pull-requests: write
    steps:
      - uses: stavares843/label-assignee@v1
```

See [.github/workflows/example.yml](.github/workflows/example.yml) for the workflow this repo runs on itself.

## Inputs

| Name | Required | Default | Description |
| --- | --- | --- | --- |
| `label` | no | `assigned` | Label to add and remove. Spaces and emoji are fine, for example `in progress 💻` |
| `color` | no | `1d76db` | Hex color (no `#`) used when the label is created |
| `description` | no | | Description used when the label is created |
| `remove-when-unassigned` | no | `true` | Remove the label when the last assignee is removed |
| `github-token` | no | `${{ github.token }}` | Token used to create, add and remove the label |

`color` and `description` only apply when the action creates the label. An existing label is not changed.

## Permissions and forks

- Issues need `issues: write`. Pull requests also need `pull-requests: write`.
- Use `pull_request_target`, not `pull_request`, for pull requests. With `pull_request`, PRs from forks get a read-only token and the action fails with a 403. `pull_request_target` runs in the context of your repo with a write token.
- That is safe here because the action only reads the event payload. It never checks out or runs code from the pull request. Do not add a step that checks out the PR head in the same job.
- Only the repo name, issue number and your inputs are used, and they reach the script through environment variables, never through `${{ }}` inside a script.

## Development

```sh
shellcheck entrypoint.sh tests/run.sh tests/bin/gh
bash tests/run.sh
```

The tests run `entrypoint.sh` against sample events in `tests/events/` with a fake `gh` on `PATH`.

## License

[MIT](LICENSE)
