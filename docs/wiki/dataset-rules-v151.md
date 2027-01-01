# Dataset and transaction rules (`dataset-edit-without-post`, `sql-select-star`, `transaction-without-rollback`, dataset loops)

Four lint checks for code that works on a dataset or a database transaction. All four look at the syntax tree of one unit; none needs the index (run `lint-all` for a whole project as usual).

## Running them from the CLI
```
drag-lint lint <unit.pas>                                         (every default-on rule)
drag-lint lint-all --db <project.sqlite> --rule dataset-edit-without-post
drag-lint lint-all --db <project.sqlite> --enable sql-select-star  (a rule that ships OFF)
```

## dataset-edit-without-post (warning, ON by default)

Shipped OFF in 1.51 and is ON by default since 1.52 (see [rule-defaults-152](rule-defaults-152.md)); 1.51.1 stopped reporting a change handler whose dataset is posted in another routine of the unit. Turn it off with `--disable dataset-edit-without-post`.
`Q.Edit`, `Q.Append` or `Q.Insert` (no arguments) starts a record change, the same routine then writes a field of that dataset (`Q.FieldByName('A').AsInteger := 1`, `Q.Fields[0].AsString := ..`, the same inside `with Q do`, or -- since 2.0 -- a persistent field the designer named after the dataset, `QAmount.AsFloat := ..` / `QAmount.Value := ..` after `Q.Append`), and it never calls `Post`, `Cancel`, `CheckBrowseMode` or a cursor move on `Q`. The edit is lost, or it is posted by accident when the cursor moves.
* Not reported: a routine that only calls `Edit` (the Save button's handler posts), a dataset passed on to another routine, a `Post` / `Cancel` on the same dataset anywhere after the edit, `Next` / `Prior` / `First` / `Last` / `Locate` (they post on their own).
* A `Post` / `Cancel` in ANOTHER routine of the unit excuses the edit only when the name denotes the same object there: a field or global in both routines (`Q.Edit` in `QChange`, `Q.Post` in `Save`). Since 2.0 a receiver rooted in a parameter or local (`pFrm.MemOut.Append`, or a `MemLog.Post` on another routine's own parameter `MemLog`) is another object -- it counts only when this routine hands the dataset or its owner on to a routine (`SaveKeep(pFrm)`).

## sql-select-star (info, OFF by default)
A style rule, so it ships OFF; turn it on with `--enable sql-select-star`.
`SELECT *` or `SELECT alias.*` in a string literal that is assigned to `.SQL.Text` / `.CommandText`, added with `.SQL.Add` or passed to `Open`, `ExecSQL`, `Execute`, `ExecuteDirect`. A later `ALTER TABLE` silently changes the result set. A concatenated string, `COUNT(*)` and a multiplication are not reported.

## transaction-without-rollback (warning)
`StartTransaction` and `Commit` on the same connection or transaction object in one routine that also has a `try ... except` at or after the start, and no `Rollback` on that connection anywhere in the routine. The except part swallows the error and the transaction stays open. Not reported: a routine without any `try` (the exception goes to the caller), a Rollback in the except or finally part, a routine that only starts the transaction. Since 2.18 also not: `if not Conn.InTransaction then Conn.StartTransaction` in a routine that works in the transaction of its caller, when the index shows that every caller, or a caller of it (4 steps), rolls back in an except or finally part. One caller without a rollback is enough for the finding.

## Dataset loop that never advances (reported as `loop-condition-invariant`)
`while not Q.Eof do` / `repeat ... until Q.Eof` (and `Bof`) whose body never calls `Next`, `Delete`, `MoveNext`, `Skip`, `Read`, `ReadLn`, `ReadLine` or another cursor move on `Q`, or a `Continue` that runs before the loop's own `Next`. Not reported: a loop that can `Break` / `Exit` / raise, a loop that hands `Q` to another routine, a `Next` in an enclosing `finally`, `Next; Continue;`.

Guards: `tests\lint\dataset-edit-without-post.pas`, `sql-select-star.pas`, `transaction-without-rollback.pas`, `dataset-loop-without-next.pas`.
