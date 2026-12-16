# Fields of a form in the IDE

The `Field Repository` submenu of the drag-lint menu has nine commands for the form in the editor. The active project names the repository
(`fieldRepository`); it must be schema 3 or later. Nothing is written before you press Apply.

| Command | What it does | CLI |
|---|---|---|
| Read Field Info from Dataset | reads one dataset into the repository | [repo read-dfm](repo-read-dfm) `--dataset` |
| Read Field Info from All Datasets on Form | reads every dataset and grid view of the form | `repo read-dfm` |
| Write Field Info into Dataset... | writes persistent fields from the repository into a dataset, and removes them | `repo write-dfm --names` |
| Copy Grid Columns to Grid... | copies the events of one grid view, its columns and their events to another view of the same form | `repo copy-grid` |
| Read from Grid or Layout | reads the columns of one grid view (TcxGridDBTableView or TDBGrid), their captions, widths, editors, events and unbound columns into the repository | [repo read-grid](repo-read-grid.md) `--from` |
| Read from All Grids on This Form | the same for every grid of the form | [repo read-grid](repo-read-grid.md) |
| Write to Grid or Layout... | adds the columns the repository has for the table and the grid lacks to a TcxGridDBTableView or TDBGrid; the columns selected in the designer (or picked from a list) are also compared with the repository and every property that differs is offered, unticked (diff dialog, 1.62) | [repo write-grid](repo-write-grid.md) `--to` |
| Generate Calculated-Field Handlers... | writes the calculation code of the calculated and internal-calc fields of a dataset into the OnCalcFields handler the form names (one volatile region, rewritten on every run) | `repo gen-calc` |
| Generate Grid Column Events... | creates and assigns the column event handlers (OnGetDisplayText, OnCustomDrawCell and the layout events) the repository has code for, in a grid view, and rewrites the volatile regions it made before (hand edits inside them are lost; the dry run says so); a handler of your own is reported, never replaced | `repo gen-events --to` |
| Lookup Sources of This Form... | reports, for each lookup field of the saved form, the dataset that holds the lookup table unfiltered (proved, accepted or ranked), the generated fallback, or blocked with the reason; writes nothing | [repo lookup-source](repo-lookup-source.md) `--form` |

**The form.** It is read from disk: unsaved changes are saved first, after a question. The dataset is the one selected in
the designer, or the only one of the form; otherwise a list asks.

**Write Field Info into Dataset.** The list has every field the repository has for the table of the dataset. Checked at first: the
persistent fields of the form.

* Checking a calculated, internal-calc or aggregate field adds the fields its code names, a lookup adds its key.
* Unchecking a field removes nothing else. A field that a checked field needs stays, and the status line names that field.
* A graphical field is a grid column, a field of another table and a field the repository does not know are listed and
  cannot be changed: they stay as they are.
* An empty selection is refused. Delete all persistent fields in the form designer instead.
* A dataset without a table (a join, a memory table, SQL built in code) has no list; the message says why.

**The changes.** Each row is one change with its old and new value. It starts checked as the engine proposes it: a removed
field, a hidden field and contradicting values are unchecked. A blocked change shows its reason and cannot be checked.
Warnings are below the list. Enter does not write; Apply does.

**Between preview and write.** `write-dfm` takes the plan id of the preview: when the form, its unit or the repository
changed, nothing is written. For a read the dry run is repeated and compared. A form edited after the preview is neither
written nor read. After a write the form is reloaded; the old files are beside it (`*.before-write-dfm-*`). A form that was
edited while the write ran is not reloaded: the message says `written to disk, NOT reloaded: your editor buffer is older`.
After a failed run that changed a file you are asked whether to reload.

**Grids.** The grid is the one selected in the designer, the only one of the form, or the one a list asks for. Read and write are dry runs with the same list of changes and the same plan id check as above; a write reloads the form. Unbound columns (drawn or formatted by events) are stored as entries of the table and offered again by Write to Grid or Layout. **Write to Grid or Layout (1.62)** compares the existing columns you selected in the designer (columns of a TDBGrid are not designer components: a list asks) with the repository: the dry run is run with `--columns`, and the apply run passes the same list, because the selection is part of the plan id. The diff dialog shows the same changes three ways: All changes, By column, and DFM text (before / after per changed object). Added columns are ticked, property changes are not; a change that needs another (an editor class and its lines) ticks it with it, and a blocked change cannot be ticked. Cancel in the list that asks for columns stops the command.

**Applied in the open form.** Write Field Info into Dataset changes the form open in the designer in the IDE process: the fields appear at once, the form is marked modified and is NOT saved; File > Revert undoes it. When that is not possible (the form is not open in the designer, or a step has no designer form) the .dfm is written and the form reloaded as before; the message says which happened. The two generate commands write the .dfm and the unit on disk (dry run, a question, then one run) and reload the form; a form with unsaved changes is refused.

The calculation code of an added field is not written into the unit: see
[generated handlers](field-repository-handlers).

`repo read-dfm --dataset <Name> --json` has what the dialog shows: `persistent` (field, component, class, kind, table,
column) and `tableFields` (field, kind, sourceKey, body).

## Tiers

The field dialog of **Write Field Info into Dataset...** has a tier row and a source column for lookup fields. Under the hint:
`Lookup tier: 1 (a generated TFDTable)`, `2 (a generated TFDQuery)`, `3 (the generated lookup layer)`, `not set` or `unknown` (the
engine did not answer). The tier is the project setting `fieldrepo.lookup.tier` of `drag-lint-project.json` (Options > drag-lint >
General > Field Repository shows the key); see [repo lookup-source](repo-lookup-source.md) for what each tier generates.

The column **Lookup source** is filled for the lookup fields of the dataset: `PROVED` / `ACCEPTED` / `RANKED` and the dataset that
holds the lookup table unfiltered, or `BLOCKED` and the generated fallback. It is one quiet `repo lookup-source --form --json` run on
the saved form before the dialog opens; without an index, without the verb or without lookups the column stays blank and nothing else
changes. Checking a row never writes the source: it is information.
