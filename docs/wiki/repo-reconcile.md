# Reconcile field properties across forms

```
drag-lint repo reconcile (--dfm <file.dfm>[;...] | --project-dfms --db <project index>) (--repo <file> | --project <project file>)
                         [--table <T>[,...]] [--property <P>[,...]] [--only-status <status>[,...]] [--include-agree]
                         [--absent-votes] [--apply --select <picks file>] [--json]
```

Forms of one application often state different things about the same database field: one dataset says the caption is
`Sec/pc.`, another `Cycle Time`, a grid column `Cycle Time, pcs/hr`; one form gives a float field `Precision = 2`,
another nothing. `repo read-dfm` turns such disagreements into unchecked alternatives one at a time. `repo reconcile`
shows them side by side, **one row per field and property**, with every source, so you pick one value per row and the
field repository becomes THE source of it.

Nothing is written without `--apply --select`. The DFMs, their units and the project index are only read; the forms are
read with `repo read-dfm`'s own reader (same tables, joins, dataset homes, inherited datasets, event code).

## What a row holds

| Part | Meaning |
|---|---|
| key | `TABLE|FIELD|PROPERTY`, e.g. `OPERAT|PCSPERHR|DISPLAY_LABEL`, `OPERAT|QTY|FIELD_PROPS:Precision` |
| property | a `DL_FIELDS_INFO` column (`DISPLAY_LABEL`, `DISPLAY_FORMAT`, `EDIT_FORMAT`, `DISPLAY_WIDTH`, `ALIGNMENT`, `VISIBLE`, `STRING_SIZE`, the lookup wiring, `CALC_BODY` and the event bodies) or one line of `FIELD_PROPS` |
| alternatives | each distinct value with its **votes** (the number of sources that state it) and every source: DFM, form, dataset or grid view, component, line |
| current | what the repository holds now |
| status | `agree`, `fill` (one value, the repository is empty), `drift` (one value, the repository differs), `conflict` (several values, one preselected), `tie` (several, nothing preselected), `schemaDrift`, `formLocal` |
| preselect | the value the rule proposes, or none |
| silent | dataset fields of this field that do not state the property |

**Sources.** A persistent field of a dataset votes for every property it states. A DB grid column (table and banded
cxGrid views) votes for `DISPLAY_LABEL` with its own `Caption` (an empty caption is no vote: the grid shows the field's
label), and for `DISPLAY_FORMAT`, `EDIT_FORMAT`, `EditMask` and `ALIGNMENT` with its `Properties.*` lines. A control
votes for `DISPLAY_LABEL` with the caption the user reads for it (2.14): columns of the other grids and trees, the own
caption of a check box, its label, its layout item, a `DisplayLabel` literal in the unit; the places are those of
[read-dfm](repo-read-dfm.md), "Captions the form shows". The report has them as kind `grid` or `control`
(`datasetVotes`, `gridVotes`, `controlVotes`), and `ORIGIN_KIND` of a picked value says which it was. Width,
Visible and the other column options belong to the view and are never rows.

## The preselect rule

1. Values are compared after normalisation: event bodies by their lines, captions and formats exactly, numbers
   numerically (`100.000` = `100`), `True` = `true`.
2. A caption equal to the field name ranks **last**: it is considered only when nothing else is stated, and then only
   when the repository caption is empty. It never overwrites a caption.
3. The single value with the most votes is preselected. Two or more sharing the top: a **tie**, nothing preselected.
   Spellings of one caption (`Adj. hrs`, `Adj hrs`) vote together, and a caption that names nothing (`ZZ`, `...`,
   `Label7`) is not preselected while another one is stated (2.14).
4. `Tag` and `VISIBLE` differ per form on purpose: `formLocal`, listed, never preselected, not pickable.
   `STRING_SIZE` belongs to the database schema: a different DFM size is `schemaDrift` (a stale persistent field).
5. The repository value and an absent property are no votes. With `--absent-votes` the dataset fields that do not
   state a `FIELD_PROPS` line or `VISIBLE` vote for the class default.

## Picking

The report ends with `# plan <hash>`. Write a picks file that starts with that line and names one row per line:

```
# plan 19ae4a2e02c521bcff430d3d63d43a8af916eeb8
OPERAT|PCSPERHR|DISPLAY_LABEL	1
OPERAT|QTY|FIELD_PROPS:Precision	preselect
OPERAT|NAME|DISPLAY_LABEL	=Operation
OPERAT|CODE|DISPLAY_LABEL	keep
```

`<TAB>` separates the key from the choice: an alternative id, `=` and a value you type, `keep` (the current value is
the decision), or `preselect`. Then:

```
drag-lint repo reconcile --project-dfms --db <index> --project <App.dproj> --apply --select picks.txt
```

The repository gets a text backup first (`<repo>.before-reconcile-<stamp>.txt`), then in one transaction each winner
goes into `DL_FIELDS_INFO` (a `FIELD_PROPS` line is merged into the field's set) and one row into
`DL_FIELD_PROVENANCE`: the value, where it came from (`dataset`, `grid`, `owner`, `keep`), the votes, how many
alternatives there were, who decided (`owner`, `preselect`, `single`), when, and the value before. The report is then
printed again: the picked rows are `agree`. A picks file whose plan is not the current report's (the forms or the
repository changed) is refused with exit 2 and nothing is written.

After that, `repo read-dfm` keeps a DFM value that differs from a reconciled property as an **unchecked** change with
the warning `T.F PROP: reconciled <date>: <winner>; the DFM value stays unchecked`.

`repo check` warns `provenance-orphan` for a provenance row whose field row is gone (the row is kept).

`--apply` needs repository schema 10 (`repo migrate --apply`: it only creates `DL_FIELD_PROVENANCE`). The report works
on schema 4 and later.

## Filters and JSON

`--table`, `--property` (`Precision` also finds `FIELD_PROPS:Precision`), `--only-status` and `--include-agree` choose
which rows are printed; the plan hash always covers every row, so a picks file answers the report whatever was
filtered. `--json` prints one object (schema `reconcile/1`): `rule`, `totals` (by status, by property, sources),
`fields[].rows[].alternatives[].sources[]`, `warnings`; event rows also have `identical` and a line `diff` per
alternative. The field repository editor's Reconcile tab reads it (next section).

Exit codes: 0 ok; 1 a repository, DFM or index failure, or `--apply` on a repository older than schema 10; 2 usage, a
bad or stale picks file, or a pick the report cannot take.

## The Reconcile tab (dl-field-repo.exe)

The field repository editor (`dl-field-repo.exe`, DevExpress grid; `dl-field-repo-std.exe`, plain grid) has a last tab
**Reconcile** over the same verb; it runs no SQL of its own.

```
dl-field-repo.exe --repo <file.dlrepo> --dfm <a.dfm>[;<b.dfm>...] --reconcile
dl-field-repo.exe --repo <file.dlrepo> --db <project index.sqlite> --reconcile [--engine <drag-lint.exe>]
```

`--reconcile` opens on the tab and runs the report; without it, use **DFMs...** or **Index...** on the tab. The engine
is `drag-lint.exe` beside the editor unless `--engine` names another (else the tab asks for it once).

* Upper grid: one row per field and property (Table, Field, Property, Class, Status, Current, **Winner**, Choice,
  #Alt, #Sources, Silent, Provenance, Why). Winner is the engine's preselect until you pick.
* Lower grid: the alternatives of the focused row, the preselect focused (Value, Votes, dataset / grid votes,
  Preselected, Is current, Is field name, Sources `D <dfm> <form> <dataset>.<field>:<line>` / `G ... <view>.<column>:<line>`).
* Pick: double-click an alternative, or **Use value**, or Space; **Type a value...** (choice `=value`), **Keep current**,
  **Clear pick**; in bulk **Accept all preselected** / **Accept all fill**. Keyboard: Up/Down rows, Left/Right
  alternatives, Space pick, Ctrl+S save.
* The banner counts rows, rows still to decide and picks, and shows the focused row's winner and how it was chosen.
* **Save picks** writes the picks file and runs `--apply --select` (backup first, one transaction), then shows the new
  report: picked rows are agree and leave the default listing. Unsaved edits on the table tabs refuse the save.
* **Show agree** lists the agree rows too (`--include-agree`). The tab has no filters, grouping or status colours, no
  event-body diff, and does not open a DFM at a source line.
