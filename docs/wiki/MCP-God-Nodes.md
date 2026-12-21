# MCP god_nodes

An MCP tool that answers "which routines (or units) does the rest of the project lean on". A god node is a
routine whose degree (distinct callers plus distinct callees) is far above the others in the same project:
mean plus three standard deviations, never below 10. It is the god-node section of `drag-lint report`, over MCP.

## Calling it
`tools/call` with `name` = `god_nodes` and arguments, all optional:
- `limit`: rows wanted, 1..200 (default 200; larger values are clamped).
- `level`: `routine` (default) or `unit`.
- `db`: path to a .sqlite index when the server was started without one.

The reply is JSON: `{"schema":"god-nodes/1","level":..,"threshold":N,"mean":..,"sd":..,"connected":N,"total":N,"omitted":N,"rows":[..]}`.
Each row has `name`, `unit`, `path`, `line`, `fan_in`, `fan_out`, `degree` and `role` (`hub`, `widely-used` or
`orchestrator`), most connected first. The rows equal those of `report --json`; `omitted` is what the cap dropped, so a
short answer can be told from a clipped one. An index without god nodes gives an empty `rows`.

## What it needs
An index of the project (own code only counts; library routines are left out, as in `report`). It reads the index
and never writes. See Register-MCP-Server for wiring a client; the command line twin is `drag-lint report --json`.
