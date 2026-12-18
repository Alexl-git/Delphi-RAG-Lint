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

* One region at the END of the handler, volatile: no hash, so it is regenerated on every run.
* Bodies are ordered by dependency (a field read by another is written first), whatever the DFM order; macros are expanded.
* A hashed region written by `gen-handlers` is converted (note `converted: the hashed region is volatile now`); hand-edited
  lines in it are replaced and the backup keeps them.
* `gen-handlers` skips a handler that holds a volatile region (`a volatile region holds this code: repo gen-calc writes it`).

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
