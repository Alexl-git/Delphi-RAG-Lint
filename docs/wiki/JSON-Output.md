# JSON output

Under `--json` (also `--preview-json` and `--format json|sarif`) the stdout of every verb is exactly one JSON document:
on success, when nothing is found and on a usage error. Notes and progress go to stderr. `lsp` and `serve` are not
affected, their stdout is the protocol.

## Documents a verb writes when it has no answer of its own

| schema | when | members |
|---|---|---|
| `drag-lint/not-found/1` | nothing found (exit 0 or 1) | `command`, `exit_code`, `message`, `lines` |
| `drag-lint/cli-error/1` | usage error, refusal (exit 2 and up) | `command`, `exit_code`, `error`, `message`, `lines` |
| `drag-lint/cli-result/1` | a text answer (exit 0 or 1) | `command`, `exit_code`, `lines` |

## Schema names

- `drag-lint/cycles/1` (`cycles --json`; `--format json` keeps the bare array), `drag-lint/cycles-plan/1`
- `drag-lint/find-deadcode/1`, `drag-lint/pp-profile/1`, `drag-lint/uses-report/1`, `drag-lint/index/1`
- `drag-lint/resolve-dbs/1`: `resolve-dbs --project` that names no index (`error`, `sections`, `convention_db`,
  `convention_db_exists`; exit 2)
