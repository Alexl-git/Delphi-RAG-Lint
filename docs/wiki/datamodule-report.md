# datamodule report -- what a data module holds and who uses it

Since 1.67 (data-module tooling, slice D1). Read-only; every fact is already in the index (no re-parse).

```
drag-lint datamodule report <module> (--db <project.sqlite> | --project <x.dproj>) [--json]
```

`<module>` is the root object name (`dmMain`), the class (`TdmMain`) or the unit / .dfm base name (`DmMain`) of a
data module -- or of a form: the same page works for any .dfm.

## What the page shows

| Section | Source |
|---|---|
| components by role: datasets, data sources, persistent fields, connections, transactions, update objects, other | dfm_objects (class name) |
| connections / transactions: which components name each (`Connection = conn`); a dotted value (`frmMain.IBD`) is marked `[other module]` | dfm_properties |
| per dataset: tables, persistent fields, SQL text, UpdateObject, MasterSource, .dfm events (its own and its fields') | dfm_properties |
| per dataset: the code calls on it -- Open, Close, Post, Edit, Insert, Append, Delete, Cancel, ApplyUpdates, CommitUpdates, CancelUpdates, ExecSQL, Execute, Refresh, Prepare, StartTransaction, Commit, Rollback | refs (kind call): receiver `<module>.<name>` anywhere, or the bare name / `Self.<name>` in the module's own unit |
| per dataset: the .dfm properties that bind it -- in its own .dfm (`DataSet = qryCust`) and in other .dfm files (`DataSet = dmMain.qryCust`) | dfm_properties |
| consumers: units naming the module instance (lines per unit, the module's own unit left out); .dfm files binding its components | refs, dfm_properties |
| links to other modules: its own properties that name another module's component | dfm_properties |
| unused: data components that no code reference names, no .dfm property binds and no string literal spells | refs, dfm_properties, string_literals |
| DataSet assigned in code (`dsOrders.DataSet := FViewModel.OrdersMT`): ViewModel-style units that bind in code | data_flows |

`--json` writes one document: `module`, `counts`, `connections`, `transactions`, `components` (one object per
non-field component: role, connection, transaction, tables, fields, sql, events, code_ops, dfm_local, dfm_inbound,
code_refs, unused), `consumers.code` / `consumers.dfm`, `links_out`, `unused`, `code_bindings`.

Exit codes: 0 report; 1 no form or data module of that name; 2 usage (no sub-verb, no module, no --db / --project,
no index); 3 unknown flag.

## The unused list is a candidate list

A component counts as used when ANY code reference carries its name (a homonym on another form counts too), any
.dfm property names it, or a string literal spells it (`FindComponent('qryX')`). Not seen: a name built at run time
(`FindComponent('tby' + Table)`), iteration over `Components[]`. Measured on Loader2025 (75 data modules): 217
candidates, 134 of them carrying the author's own "ZZZ" disabled marker; the god module dmFolderCheck lists 68
(56 `tby*` lookup queries and 10 `qry*COUNT` queries that no code reference or string literal names).

## usages and impact count .dfm bindings too (gap G1)

`usages --name X` lists a new group `dfm_bindings` (text: `dfm bindings: N`): every .dfm property whose value names
the component X -- bare in its own .dfm, `<module>.X` from any other .dfm -- and, for a module instance name
(`usages --name dmStyles`), every `dmStyles.<component>` value. A qualified name or a position (scope symbol) keeps
only the component that declaration declares, so a homonym on another form is not counted. String values never
match. `impact --qname U.TdmX.qryX` adds `dfm bindings: N in M .dfm file(s)` (JSON `dfm_bindings`, `dfm_files`);
a component bound only from .dfm files now answers exit 0 with `(no code callers)` instead of exit 1. The LSP
`draglint/usages` reply and the IDE Find Usages tree carry the same group.

Measured: Loader2025 `usages --name IBD` 308 bindings in 76 .dfm files (was 0); ORM3 client `usages --name
dmStyles` 311 bindings in 14 .dfm files (was 0).

Not yet: the chart `datamodule-map` (planned with slice D2).
