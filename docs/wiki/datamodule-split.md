# datamodule split --plan -- where would this data module split

Since 2.2 (data-module track B, experimental). Plan only: the verb reads the index and prints a proposal; it never
writes a file, and nothing in it is applied. Applying a split is a later step behind the compile gate.

```
drag-lint datamodule split (<module> | --name <module>) --plan [--threshold N] (--db <project.sqlite> | --project <x.dproj>) [--json]
```

`<module>` is the root object name (`dmMain`), the class (`TdmMain`) or the unit / .dfm base name (`DmMain`), as in
[datamodule report](datamodule-report.md). `--plan` is required: without it the verb exits 2.

## How the plan is made

1. **Atoms.** Components that belong together are one atom and are never separated: a master and its detail
   (`MasterSource`), a lookup (`LookupDataSet`), a data source and its dataset, an update object and the dataset it
   serves, a persistent field and its dataset.
2. **Core.** Connections, transactions and update objects that several atoms name stay in the original module, and so
   does every atom nothing outside the module uses (moving it gains nothing). A moved dataset keeps pointing at
   `<Module>.<connection>`.
3. **Signatures.** Per atom, the units and .dfm files that use it: code naming a member through the module
   (`dmMain.qryCust`), a .dfm binding one (`DataSet = dmMain.qryCust`), and calls of a module routine
   (`dmMain.FindCustomer`), which count for every component that routine names. File stems are upper-cased
   (`FrmCust.pas` and `FrmCust.dfm` are one consumer, `UFRMCUST`).
4. **Clustering.** While two groups have Jaccard similarity of their signatures `>= --threshold`, the most similar pair
   merges. `--threshold` is a number from 0 to 1 (default 0.5): 0 merges everything (one part, so refused as
   `single-part`), 1 merges only groups with identical users; a higher value gives more, smaller parts.
5. **Code.** An event handler goes with the component it serves; any other routine of the module's unit goes with the
   one part whose components it names (none: it stays in the core). Core components may be named from anywhere.

Parts are named `<Module>Part<N>`, numbered by the smallest component name in each.

## Text output

```
datamodule split plan: DmFat (TDmFat) threshold 0.50
unit: uDmFat.pas
core: conMain, qryLog, trnMain, updShared
core code: LogIt
part 1 DmFatPart1: dsCust, qryCountry, qryCust, qryCustCOUNTRY, qryCustNAME, qryCustOrders
  consumers: UFRMCUST, UFRMREPORT
  handlers: qryCustBeforePost
  routines: OpenCustomer
part 2 DmFatPart2: dsOrder, qryOrder, qryOrderItems
  consumers: UFRMORDER, UFRMREPORT
  handlers: qryOrderAfterOpen
  routines: -
result: ok
```

`consumers` are the units and forms that would have to be rewritten to use the new module. A refused plan prints the
same parts plus one `refusal` line per cause and ends `result: refused (N)`.

## JSON output (`--json`)

One document, the same facts as the text:

| Field | Meaning |
|---|---|
| `module`, `class`, `unit` | the module as the index knows it (`unit` is the full path) |
| `threshold` | the number used |
| `ok` | true when the plan has no refusal and at least two parts |
| `core` | components that stay in the original module |
| `core_code` | routines that stay in the original module |
| `parts[]` | `index`, `name`, `components`, `consumers`, `handlers`, `routines` |
| `refusals[]` | `code`, `subject`, `line` (0 = none), `detail` |

## Refusals

| Code | Subject | When |
|---|---|---|
| `single-part` | the module | fewer than two parts: nothing to split (replaces every other refusal) |
| `shared-handler` | the handler | one event handler serves components of two parts (the core counts as a part) |
| `cross-part-code` | the routine, with its line | a routine names a component of a part that is not its own home |
| `inherited-module` | the module | its .dfm root is an inherited (or inline) object; only base modules are split |
| `has-descendants` | the module | another class in the index descends from the module's class (the detail lists them); a consumer of a descendant instance (`dmSub.tblX`) is invisible to the plan, so a split would break it |
| `not-a-datamodule` | the module | the name is a form, a frame or a code holder |

A refused plan is still printed, so the reader sees why. Exit codes: 0 a plan that can be applied; 1 a refused plan, or
no form, data module or code holder of that name; 2 usage (no `--plan`, no module, `--threshold` outside 0..1, no
`--db` / `--project`, no index); 3 unknown flag.

## What the plan does not see

Calls between routines of two parts, `with` statements, `FindComponent('qryX')` strings and `TDmOrig(...)` casts; a
consumer naming a persistent field (`dmX.qryCustNAME`) is seen only through its dataset. The apply step re-checks
these before it writes anything.

## MCP tool

`datamodule_split_plan` (arguments `name`, `threshold` as a string such as `"0.5"`, `db`) returns the document of
`datamodule split --plan --json`. It is plan-only; no MCP tool applies a split. A refused plan is an answer, not an
error: read `ok` and `refusals`.
