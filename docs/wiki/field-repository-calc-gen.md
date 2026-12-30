# Field repository: generated calc fields

`repo gen-calc` writes the stored calculated-field bodies (`CALC_BODY`) of a form's dataset into the handler the DFM
assigns to `OnCalcFields`. It is a dry run until `--apply`; `--dry-run` wins over `--apply`.

`drag-lint repo gen-calc --dfm <file.dfm> [--unit <file.pas>] [--dataset <Name>] [--apply | --select <file>] [--dry-run] [--json]`
(repository via `--repo` or `--project`).

## The region

```pascal
procedure TdmCalc.memLinesCalcFields(DataSet: TDataSet);
begin
  {$REGION 'DLFR memLines.OnCalcFields volatile'}
  ...bodies in dependency order...
  {$ENDREGION 'DLFR memLines.OnCalcFields'}
end;
```

* One region per handler, volatile: no hash, so it is regenerated on every run. Where it stands: see "The place of the region".
* Bodies are ordered by dependency (a field read by another is written first), whatever the DFM order; macros are expanded.
* A hashed region written by `gen-handlers` is converted (note `converted: the hashed region is volatile now`); hand-edited
  lines in it are replaced and the backup keeps them.
* `gen-handlers` skips a handler that holds a volatile region (`a volatile region holds this code: repo gen-calc writes it`).

## The place of the region (2.13.1)

A handler can have code of your own beside the region. The region goes before the first statement of yours that reads a field it
calculates, and behind every statement of yours that sets a field it reads. When none of your code reads its fields it stands at
the end of the handler. Your statements stay byte for byte as they are.

* A region that already stands in the wrong place, as 2.13.0 and older wrote it, is moved by the next run.
* Routines of the unit that the handler calls are read too. Where code cannot be seen (`inherited`, an event, a routine of another
  unit that gets the dataset) the plan has a `note:` with the line to check.
* When no one place is right, the region is REFUSED with both lines and nothing is written: for example when one statement sets a
  field the region reads, and a statement above it reads a field the region sets. Move one of the statements, or let the
  repository calculate that field too (`repo read-dfm`).
* A loop is REFUSED with the fields in it, `calc cycle A -> B -> A`, also when half of it is a statement of yours in the handler.
  `repo gen-handlers`, `repo write-dfm` and `repo sync-events` place and refuse in the same way.

## Plan, selection, output

Text: `# plan <16 hex>`, then per region `[id] insert|update <Dataset>.OnCalcFields`, `unchanged`, `skipped` or
`REFUSED`, with `note:` lines. `--select <file>` writes only the ids listed under the file's `# plan <id>` line; a
plan of another run is refused. `--json`: `verb`, `plan`, `regions[]` (`id`, `region`, `target`, `state`,
`reason`, `notes`), `mode`, `applied`, `written`, `backups`.

Exit code: 0 ok; 1 a refused region (calc cycle `A -> B -> A`, shared or missing handler), a missing repository, DFM or
unit, a `--select` of another plan, a write failure; 2 usage (no `--dfm`, `--select` file missing, without a plan line
or with an unknown id). A written unit keeps a `backup`.

## Hand-written handlers: calc-field-read-before-calculated (1.70)

`gen-calc` orders the bodies it writes. Code OUTSIDE its region is yours, and the lint rule
`calc-field-read-before-calculated` (category firedac, warning, OFF by default) checks its order: in the
OnCalcFields handler named in the `.dfm` beside the unit, a field with `FieldKind = fkCalculated` that is read
(`F.AsX`, `F.Value`, `F.IsNull`, `F.Text`, `F.DisplayText`, or `DS.FieldByName('NAME').` the same) before the
handler's first assignment to it is reported on the read. The dataset clears every calculated field before the
handler runs, so that read sees Null.

```
drag-lint lint <form.pas> --rule calc-field-read-before-calculated
drag-lint lint-all --db <db> --enable calc-field-read-before-calculated
```

Not reported: a calculated field the handler never assigns, a read at or after the first assignment (its own
right-hand side included), lookup / internal-calc / data fields, a `FieldByName` with a non-literal name, reads
in comments and other handlers. The order is textual: an assignment inside an `if` counts as the first one.
Test: DLTester area `v170tabletools` (fixture `tests\fixtures\v170\calcorder`).

## Against the repository: repo check calc-order (1.70)

The lint rule sees a read the handler spells out. `repo check` also compares a hand-written handler with the
dependencies the REPOSITORY stores: the `{{FIELD}}` macros of each calc field's `CALC_BODY`. A calc field whose LAST
assignment in the handler comes before the FIRST assignment of a field of the same table its stored body reads is one
`calc-order` WARN, with both unit lines (a field first set to a default and computed again after its input is in order):

```
drag-lint repo check --repo <file> --dfm <form.dfm>[;<other.dfm>...]
WARN  calc-order  handler uOrders.dfm memOrders.OnCalcFields ORDERS.TOTAL  memOrdersCalcFields (uOrders.pas line 41)
      last assigns TOTAL before it first assigns NET (line 42), which its CALC_BODY reads ({{NET}}): ...
```

* The forms: every `--dfm` file plus the DFM of every dataset home (schema 9); the unit is the `.pas` beside the DFM.
* The table of a dataset: the first of `UpdateOptions.UpdateTableName`, `UpdateTableName`, `TableName` (each also
  without a file extension: a BDE `Insprslt.DB`) and the dataset home `@Form.Dataset` that the repository has rows of.
* An assignment is a `Comp.AsX / .Value / .Text :=` or `DataSet.FieldByName('F').AsX :=` (or the dataset's
  name) in the handler. Code in a DLFR region (what `gen-calc` wrote, already in order) and comments do not count. A
  field the handler never assigns is not compared; a missing DFM or unit is skipped.
* Since 2.0 the same run also reads the handler's own text with the scan of `calc-field-read-before-calculated`: a calc
  field read before the handler's first assignment to it is a `calc-order` WARN (`... reads NET before it assigns it`),
  also when the repository has no `CALC_BODY` (`read-dfm` does not store a body that reads too early) or no row of the
  table. One line per field; a pair the stored dependencies already report is not listed twice. Text-format DFM only.
* Fix: move the assignment, or let `repo gen-calc` write the bodies into its region.

Test: DLTester area `v170tabletools`, `TDLV170CalcOrderRepoTest` (fixture `tests\fixtures\fieldrepo\calcorder170`:
two findings; in order, in a region, without `--dfm`, a default then recomputed: none).
