# repo lookup-source: what 1.63 proves (index facts and the server route)

`drag-lint repo lookup-source` (page [[repo-lookup-source]]) decides which dataset a lookup field may take its
values from. 1.62 proved a holder from the DFM and a code proof over the project index; wherever the index could not
tell, the holder was RANKED (a doubt) instead of PROVED. 1.63 reads five new index facts and removes those doubts,
and adds one proof across the client / server boundary.

Every new proof needs an index written by a 1.63 extractor. An older index (1.61 / 1.62) answers exactly as 1.62
did: nothing that was a doubt becomes a proof without the fact. Without an index the output is byte-identical to
1.62.

## What changed in the code proof

| Code in the project | 1.62 | 1.63 | Fact |
|---|---|---|---|
| `if dmMain.qryUnits.Filtered then ...` (a READ of Filter, Filtered, MasterFields or OnFilterRecord) | FILTERED | passes | X6-1, the access mode of a member |
| `dmMain.qryUnits.Filtered := True` | FILTERED | FILTERED (unchanged) | |
| `qryCust.SQL.Text := 'SELECT ID, NAME FROM CUSTOMER'` (the whole right side folds to text) | RANKED `SQL` | tested like a DFM SELECT: passes when it reads the table alone and unfiltered, FILTERED for WHERE / parameters, RANKED for another table | X6-3, the folded string of a member write |
| `qryCust.SQL.Text := GetSql` | RANKED | RANKED (not foldable) | |
| `qry.Open(` + line break + `S)` | passed (the line read missed the argument) | RANKED `Open with an argument` | X6-5, the argument count of the call |
| `qry.Open;` | passes | passes | |
| two data modules hold the table unfiltered, one created by the .dpr BEFORE the form | RANKED `2 equal candidates` | PROVED: the one created before the form (ranking key K5) | X6-4, the CreateForm order |
| both created before the form | RANKED | RANKED (a real tie) | |
| a code-created memory table filled by a loader that is NOT named in `fieldrepo.lookup.loaders` | not found | found automatically; PROVED when the loader's payload puts `TABLE=` / `WHERE=` right before its parameters, RANKED `loader roles are guessed` otherwise | X6-2, the operand order of a concatenation / Format |

A loader is auto-detected when its body references a value of `fieldrepo.lookup.load_commands` (default
`cmdTableLoad`) and it calls `LoadFromStream` on exactly one of its parameters. The where argument must be the empty
literal `''` at the call (X6-6) for the holder to count as unfiltered. Passing the field to its loader and the one
assignment that creates it are part of the load, not an escape.

A code-created holder that is PROVED is still offered unchecked: wiring it is a line of code (origin O6).

## The server route (`--server-unit`)

```
drag-lint repo lookup-source --form uOrders.dfm --project Client.dproj --server-unit ..\SERVER\uDLLookupCache_SERVER.PAS
```

prints one more line per lookup (and once after `--table`):

```
  server: route for CUSTOMER proved (uDLLookupCache_SERVER.PAS)
  server: route for CUSTOMER not served (uDLLookupCache_SERVER.PAS)
  server: route for CUSTOMER not known -- the server unit has no region DL-LOOKUP-TABLES
```

The proof reads the region `DL-LOOKUP-TABLES` of the ORM3 server cache unit that `repo gen-lookup-layer --impl orm3`
writes: the server answers a `SRC=LOOKUP` table load only for the tables that region registers, so the region IS the
route's whitelist. A missing file, a missing, repeated or unterminated region, or an empty one is `not known` --
never a proof. The unit is read, never written; the file on disk is what counts (not its version-control state).
`--json` adds `server: {unit, table, route: proved | not served | unknown, reason}` to each lookup (and to the root
with `--table`). `--server-unit` is refused with `--tables`.

## Limits

* The read rule covers value members only. `qry.Params[0].Value := X` reads `Params` but changes the rows: it stays
  FILTERED.
* `qry.SQL.Text` read in a log line is still a doubt (the fact covers writes).
* A constant from another unit in the SQL is not folded by the extractor: RANKED.
* A data module created after the form is not penalised; it only loses a tie.

## Tests

`tests\autotest\run_v163_LK_PROOF.ps1` (fixture `tests\fixtures\fieldrepo\lookupsrc\index-v163`): each case with its
negative twin, the same fixture indexed by a pre-1.63 engine (`-OldEngine`) and behind a closed version gate, the
route proof on fixture server units, and the no-index golden against 1.62.0-alpha.
