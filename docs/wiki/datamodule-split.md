# datamodule split -- where would this data module split, and move one part out

Since 2.2 (data-module track B, experimental). `--plan` reads the index and prints a proposal; it never writes a file.
`--part N --preview-json` shows every edit that moving one part would make, as a refactor-preview/1 document, and
writes nothing. `--part N --apply` makes those edits behind the compile gate: the project builds before, the files are
written, the project builds again, and any failure puts every file back.

```
drag-lint datamodule split (<module> | --name <module>) --plan [--threshold N] (--db <project.sqlite> | --project <x.dproj>) [--json]
```

`<module>` is the root object name (`dmMain`), the class (`TdmMain`) or the unit / .dfm base name (`DmMain`), as in
[datamodule report](datamodule-report.md). Exactly one of `--plan`, `--preview-json` and `--apply` is required; without one the verb exits 2.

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
| `plan_hash` | 16 hex digits naming this plan; pass it back as `--plan-hash` and a plan that changed since is refused (`stale-plan`) |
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

## Previewing one part (`--part N --preview-json`)

```
drag-lint datamodule split <module> --part N --preview-json --project <x.dproj> [--db <project.sqlite>] [--threshold N] [--plan-hash H]
```

`N` is the part's number in the plan (from 1). The document is `refactor-preview/1`: `files[]` lists the new unit and its
`.dfm` first (`created: true`), then every file that changes (the module's unit and `.dfm`, each consumer, the `.dpr`,
the `.dproj`), each with unified `hunks`; a binary `.dfm` is shown in its text form (`encoding: binary-dfm`) and stays
binary when written. Nothing is written. `apply_cmd` is the typed command with `--preview-json` replaced by `--apply`
and the plan's hash added, so running it applies exactly what the document shows, and a file edited since refuses
`stale-plan`. Exit 0 = a preview that can be applied; 2 = refused (`refused.code` names why; `files` is empty).

## Applying one part (`--part N --apply`)

```
drag-lint datamodule split <module> --part N --apply --project <x.dproj> [--db <project.sqlite>] [--threshold N]
  [--plan-hash H] [--no-backup] [--rsvars <path>] [--build-in-project] [--platform win32|win64] [--json]
```

The new module is `<Module>Part<N>` in `u<Module>Part<N>.pas` / `.dfm` beside the module's unit; the module's own unit and
`.dfm` lose the part; consumers name the new module; the `.dpr` creates it right after EVERY statement that creates the
original (a start-up branch that creates it again, inline, gets it too) and the `.dproj` lists it. The compile gate runs
the project's build before the write (a project that does not build is refused, nothing written), writes all files or
none, builds again, and on a failure restores every changed file byte- and mtime-exact and deletes the created ones.
Backups (`.BCK<n>` and a `recovery.txt` beside the project) are kept unless `--no-backup`. `--rsvars` names the
`rsvars.bat` of the Studio to build with (default: the one the registry names); `--platform` defaults to win64. Re-index
the project afterwards. `--json` prints `schema`, `module`, `part`, `new_module`, `new_unit`, `applied`, and `refused` or
`gate` (`refusal`, `detail`, `rolled_back`) when not applied.

| Exit | Meaning |
|---|---|
| 0 | applied; the project builds |
| 1 | the compile gate refused (`dirty-baseline`, `compile-error`, ...) and left the tree as it was |
| 2 | a named refusal (below), a usage error, or a rollback that failed (read `recovery.txt`: the tree may be partly changed) |
| 3 | unknown flag |

Refusals of a part (also the `refused.code` of the preview; nothing is written):

| Code | When |
|---|---|
| `module-not-found`, `no-such-part` | no such module, or the plan has no part N |
| `stale-plan` | a file the edits read differs from the index (re-index, plan again), or `--plan-hash` is not this plan |
| `dynamic-reference` | a `with`, a cast to the module's class, `FindComponent('<moved>')`, a variable of the module's class reaching a moved member |
| `cross-part-code` | code that stays names a moved member, or moved code calls a routine that stays and is not public |
| `name-taken` | the new module, class or unit name exists (a symbol or a file) |
| `not-auto-created` | the module is not in the `.dpr`'s auto-create list, so nothing would create the new one |
| `project-file` | the `.dpr` / `.dproj` is missing or has no place for the new unit |
| `grouped-declaration`, `nested-component`, `core-links-part`, `local-shadow`, `unit-private-reference` | a declaration, `.dfm` block or code shape the move cannot keep intact |
| `utf16-file` | a file the split would read or change is UTF-16; save it as UTF-8 first |
| the plan's own | `single-part`, `shared-handler`, `inherited-module`, `not-a-datamodule`: any refusal of the plan refuses every part |

An unsaved editor buffer is not seen by the command line: save the files first. A file that differs from what the index
read refuses `stale-plan`.

## In the IDE: drag-lint > Refactor > Split Data Module...

Open the data module (form view) or put the caret on its name, then choose **drag-lint > Refactor > Split Data Module...**.
The command reads the plan (`datamodule split <module> --plan --json`) and fills the **Part** list with one row per part
(`1: DmFatA (4 components)`); a module the plan refuses (single-part, not-a-datamodule, no such module) shows the
refusal as a message and opens no dialog. In the dialog:

* **Module** (pre-filled) and **Threshold** (0.5) as on the command line; **Part** is the row to move out. The list is
  read for the module the command opened with: to plan another module, close the dialog and start the command there.
* **Preview** runs `--part N --preview-json --project <x.dproj>` and shows the new unit, the changed files and hunks, or
  the engine's refusal (`refused.code`) as the banner.
* **Apply** runs the preview's own `apply_cmd` (compile gate, rollback) and is refused while a file it changes has
  unsaved edits in the editor; nothing is saved for you. The editor reloads the changed files afterwards.
## MCP tools

`datamodule_split_plan` (arguments `name`, `threshold` as a string such as `"0.5"`, `db`) returns the document of
`datamodule split --plan --json`. `datamodule_split_preview` (arguments `name`, `part`, `project`, `threshold`, `db`)
returns the `refactor-preview/1` document of `--part N --preview-json`. Both are plan-only: no MCP tool applies a
split; run the document's `apply_cmd` on the command line. A refused plan or preview is an answer, not an error: read
`ok` / `refusals` or `refused`.
