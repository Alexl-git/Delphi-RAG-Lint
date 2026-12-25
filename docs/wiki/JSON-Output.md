# JSON output

Under `--json` (also `--preview-json` and `--format json|sarif`) the stdout of every verb is exactly one JSON document:
on success and when nothing is found. Notes and progress go to stderr. A usage error or a refusal (exit 2 and up) leaves stdout empty, the message on stderr and the exit code. `lsp` and `serve` are not
affected, their stdout is the protocol.

**With `--output <file>`** (also `--out`, `--report`) the answer is in the file: stdout stays empty and the line that names
the file goes to stderr. A verb that writes a document of its own on stdout beside the file keeps it.

`doc-drift --json` is one document `drag-lint/doc-drift/1`: `qname` and `findings`, each finding an object (`kind`,
`detail`, `fixable`, `line`); without findings the list is empty.

## Documents a verb writes when it has no answer of its own

| schema | when | members |
|---|---|---|
| `drag-lint/not-found/1` | nothing found (exit 0 or 1) | `command`, `exit_code`, `message`, `lines` |
| `drag-lint/cli-result/1` | a text answer (exit 0 or 1) | `command`, `exit_code`, `lines` |

## Schema names

- `drag-lint/cycles/1` (`cycles --json`; `--format json` keeps the bare array), `drag-lint/cycles-plan/1`
- `drag-lint/doc-drift/1`, `drag-lint/find-deadcode/1`, `drag-lint/pp-profile/1`, `drag-lint/uses-report/1`, `drag-lint/index/1`
- `drag-lint/resolve-dbs/1`: `resolve-dbs --project` that names no index (`error`, `sections`, `convention_db`,
  `convention_db_exists`; exit 2)
