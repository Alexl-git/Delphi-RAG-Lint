# MCP shortest_path

An MCP tool that answers "how does control get from this routine to that one". It returns
the fewest-hop call path from `from` to `to` over resolved call edges, plus the step from an
interface method into each method that implements it. It is the same walk, and the same
path, as the CLI `drag-lint call-path --from A --to B --json` (both call
`DRagLint.Query.CallPath.FindShortestCallPath`).

## Calling it
`tools/call` with `name` = `shortest_path` and arguments:
- `from` (required): the source routine, a bare name (`RunA`) or a qualified one (`uSpA.RunA`).
- `to` (required): the target routine, bare or qualified.
- `max_depth` (optional): hop cap 1..20, default 20 (larger values are clamped).
- `calls_only` (optional): `true` walks call edges only, not address-of edges (`call-path --calls-only`).
- `db` (optional): path to a .sqlite index when the server was started without one.

The reply is JSON: `{"from":..,"to":..,"found":true,"hops":N,"path":["A","B",..],"conditional":[..]}`, source
first. `conditional` (2.11) lists the calls of the path that run only under a condition, each with `from`, `to`, `at` and
`only_when` (or `condition_not_read`, when the source changed after it was indexed); it is empty when every call always runs. `path`, `conditional` and, with `run_time`, `links` are those of
`call-path --json`. No path within the cap is an answer, not an error: `found` false, `hops` -1 and an
empty `path`. A name that resolves to no symbol is an error answer (`isError` true) that names
it; a missing `from` or `to` is a JSON-RPC invalid-params error. A bare name that matches
several routines (overloads, homonyms) seeds the walk from every one of them.

## What it needs
An index. It opens the index read-only like every MCP tool that answers a question; see Register-MCP-Server
for wiring a client.

## Example
Illustrative only: with `uSpA.RunA` calling `uSpB.RunB` calling `uSpC.RunC`,
`{"from":"RunA","to":"RunC"}` returns `"path":["uSpA.RunA","uSpB.RunB","uSpC.RunC"]`, `hops` 2;
`{"from":"RunC","to":"RunA"}` returns `found` false.