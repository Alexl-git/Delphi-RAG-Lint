# MCP get_community

An MCP tool that answers "which units does this unit belong with". A community is a group of own units that use
and call each other far more than they touch the rest, found by the Louvain method (the same pass as
`drag-lint communities` and the explorer areas).

## Calling it
`tools/call` with `name` = `get_community` and arguments:
- `qname` (required): a unit name, or a qualified routine or type name such as `Unit.TClass.Method`; the longest leading
  part that names an own unit is used, case-insensitive.
- `db` (optional): path to a .sqlite index when the server was started without one.

The reply is JSON: `{"schema":"community/1","level":"unit","qname":..,"found":true,"matched":"Unit","communities":[{..}]}`.
The one community has the fields of `communities --json`: `id`, `size`, `cohesion`, `inside`, `outside`, `label`,
`folder` and `members` (at most 200, `omitted` says how many were cut). The members equal those the verb gives.

An unknown name is not an error: `found` is false and `communities` is an empty list. A call without `qname` is refused
with -32602.

## What it needs
An index of the project. It reads the index and never writes. Command line twin: `drag-lint communities --json`.
