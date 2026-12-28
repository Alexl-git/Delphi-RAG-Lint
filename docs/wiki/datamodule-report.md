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
(`FindComponent('tby' + Table)`), iteration over `Components[]`. Measured on a large application (75 data modules): 217
candidates, 134 of them carrying the author's own disabled marker; the largest module, dmMain, lists 68
(56 `tby*` lookup queries and 10 `qry*COUNT` queries that no code reference or string literal names).

## usages and impact count .dfm bindings too (gap G1)

`usages --name X` lists a new group `dfm_bindings` (text: `dfm bindings: N`): every .dfm property whose value names
the component X -- bare in its own .dfm, `<module>.X` from any other .dfm -- and, for a module instance name
(`usages --name dmStyles`), every `dmStyles.<component>` value. A qualified name or a position (scope symbol) keeps
only the component that declaration declares, so a homonym on another form is not counted. String values never
match. `impact --qname U.TdmX.qryX` adds `dfm bindings: N in M .dfm file(s)` (JSON `dfm_bindings`, `dfm_files`);
a component bound only from .dfm files now answers exit 0 with `(no code callers)` instead of exit 1. The LSP
`draglint/usages` reply and the IDE Find Usages tree carry the same group.

Measured: MyApp `usages --name IBD` 308 bindings in 76 .dfm files (was 0); a client app `usages --name
dmStyles` 311 bindings in 14 .dfm files (was 0).

## datamodule list -- one line of sizes per module (1.67, DATAMOD-2)

```
drag-lint datamodule list [--all] (--db <project.sqlite> | --project <x.dproj>) [--json]
```

Every data module of the index, biggest first: components, datasets, data sources, persistent fields, connections,
transactions, update objects, consumers (units naming the module in code, .dfm files binding its components), links
to other modules, unused data components, and the .dfm path. `--all` adds the forms that hold a data component and
the code-built holders below. `--json`: `count`, `modules[]` with the same figures (`components`, `datasets`,
`datasources`, `fields`, `connections`, `transactions`, `updates`, `others`, `consumer_units`, `consumer_dfms`,
`links_out`, `unused`) plus `name`, `class`, `kind`, `dfm`, `unit`.

## Units without a .dfm (view models) -- report instead of refusal (1.67, DATAMOD-2)

`datamodule report <target>` with no .dfm of that name now looks for a class (`TOrdersViewModel`) or a unit
(`Blueprint4.ViewModel`) whose class fields are data components, at least one a dataset or data source (`FMemTable:
TFDMemTable`, `FDsOrders: TDataSource`; a class holding only a pipe connection is none):
the "data container" reading of the owner's Q1 default B. `kind` is `code`; the components are those fields (role by
type name); code calls and `DataSet :=` assignments come from its own unit; consumers are the units that list it in a
uses clause (the .dpr / .dpk left out); a field counts as used only by a reference in its own unit (a private field
cannot be named anywhere else). Still exit 1 when neither a .dfm nor such a holder matches.

## ask datamodule-map (1.67, DATAMOD-2)

`drag-lint ask datamodule-map --target <module>` draws the same model: components by role (data sources, datasets
and update objects, connections and transactions), the units and .dfm files that use the module with an edge to
each component they bind or call, the components of other modules it names (external), unused components marked
UNUSED. `datamodule_map.csv` lists every node and edge (row,kind,name,target,class,detail,path,line); `--cap N` (default 40)
bounds the consumer rows drawn per cluster. Meta: Module, Kind, Components, Datasets, DataSources, Connections,
Transactions, Updates, ConsumerUnits, ConsumerDfms, LinksOut, Unused, Hidden.

## usages --rw and find-callers count .dfm bindings too (1.67, DATAMOD-2)

`usages --rw --name X`: each declaration block gains `dfm bindings (N):` (JSON `dfm_bindings[]` and
`totals.dfm_bindings`), scoped to the declaration's own .dfm. `query find-callers --name X`: after the code rows,
`dfm bindings: N in M .dfm file(s)` and one `path:line:col  object.property = value  [dfm]` row each (JSON: rows of
`kind` `dfm_binding`); `--resolved` adds rows with `confidence` / `resolution` `dfm`, `mode` `dfm-binding`, scoped to
the declarations' .dfm files. A component bound only from .dfm files answers exit 0 instead of 1.

The rules over the same model: [datamodule-rules](datamodule-rules.md).
