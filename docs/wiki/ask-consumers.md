# ask: consumers

**Which code reads or writes this table or column -- and what does the database itself do with it?** One of the diagram questions of the `ask` verb -- see [Diagrams and Charts](Diagrams-and-Charts) for the model, the bundle and click-to-source.

## Asking it

Answered in-process by the engine (`drag-lint ask`) (see [Charts and the IDE](Charts-and-the-IDE)).

From RAD Studio: *drag-lint > Reports > Who uses this table or column...* -- type the name in the prompt (see [IDE Menu Reference](IDE-Menu-Reference#reports)).

```
drag-lint ask --question consumers --target <TABLE | TABLE.COLUMN> --db <project.sqlite> --sql-db <sql-index.sqlite>
```

From a terminal:

```
drag-lint ask consumers --target TABLE|TABLE.COLUMN --db <Delphi project index> --sql-db <SQL-script index>
```

## You select

A database table (`CUSTOMERS`) or a column (`CUSTOMERS.NAME`).

## The chart shows

* **Code side:** the routines that WRITE it and the routines that READ it.
* **Database side:** the triggers declared FOR the table (their bodies are scanned, including `NEW.` / `OLD.` column use), the stored procedures that name it (a `SET TERM`-aware body scan), and the indexes ON it.
* **Column form only:** the form bindings whose data-source chain resolves to that table.

## Read it carefully

* **The schema comes from SCRIPTS, not the live database.** It is built from the `MS*.SQL` migration scripts, collapsed by name with the newest script winning. A table created outside those scripts is absent (measured: 5 live `PDF_*` tables), and a column may survive only in an older script.
* **Writers are certain, readers are mostly inferred.** Writers come from the engine's `sql_writes` fact and are `[certain]`. Readers are `[inferred]` when only an upper-case SQL-verb literal names the table; SQL built line by line (consecutive `SQL.Add` calls, `with Q.SQL do Add`, `#13#10` / `sLineBreak` joins, a run ending in a dynamic operand) is read into `sql_reads` since 1.17 (D18) and 1.38 (B-35), so those readers need a re-indexed (current-extractor) database. Both counts are printed.
* **Positional reads are invisible.** `Fields[i]` access names no column, so it cannot appear.
* **On an index without SQL facts** (written before 1.17 and not refreshed since), only `[by name]` literal matches appear. Index the project again.
* A live-database snapshot ([`fb-snapshot`](fb-snapshot)) makes the database side richer; it is optional.

## It stands on

The SQL-script index (tables, columns, triggers, procedures, indexes), the per-routine `sql_reads` / `sql_writes` facts that [`touches-tables`](ask-touches-tables) uses in the other direction, SQL-verb string literals, and DFM data bindings for the column form.
