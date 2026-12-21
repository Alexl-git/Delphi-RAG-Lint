# MCP graph_stats

An MCP tool that answers "how big is this project's graph" in one call, before asking for the details.

## Calling it
`tools/call` with `name` = `graph_stats`; the only argument is the optional `db` (path to a .sqlite index when the
server was started without one).

The reply is JSON: `{"schema":"graph-stats/1","own_files":N,"units":N,"links":N,"isolated":N,"communities":N,
"routines":N,"call_edges":N,"god_nodes":N,"god_units":N,"god_node_threshold":N}`. `units`, `links`, `isolated` and
`communities` are the counts of `drag-lint communities --json` (unit level); `own_files`, `routines`, `call_edges`,
`god_nodes` and `god_units` are those of `drag-lint report --json`. When the communities could not be computed (an
index without own units) their fields are 0 and `communities_note` says why.

## What it needs
An index of the project. It reads the index and never writes. Next steps: `god_nodes` for the hot spots,
`get_community` for the group of one unit.
