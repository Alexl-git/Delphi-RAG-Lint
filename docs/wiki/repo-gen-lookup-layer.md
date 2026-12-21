# Generate the lookup layer interface unit from the field repository

```
drag-lint repo gen-lookup-layer (--repo <file> | --project <project file>) --client-dir <folder> [--server-dir <folder>]
                                [--impl none|orm] [--table <T,...>] [--apply [--no-backup]] [--json]
```

Writes the repository-driven lookup layer into a client project: the interface unit `DLLookupLayerIntf.pas`, byte for
byte the shipped reference unit, into `--client-dir`. With `--server-dir` the server side is part of the plan as well.

**Dry run by default.** Without `--apply` the verb prints the plan (the unit it would write, the project line to add
and the owner step) and writes nothing. `--apply` writes the unit; a second run reports it `unchanged`. A file that
changes is backed up first; `--no-backup` skips the backup (it is on by default, as in `repo gen-dataservice`).

**`--impl`.** `none` (the default) writes the interface unit only. `orm` also writes the implementation units (the older value name is still accepted).
`--impl orm` is refused with exit 1, naming the folder, when `--client-dir` is inside `\COMMON\OBJECTS` (the shared
objects folder is not a place for generated units). An unknown `--impl` value is a usage error.

**`--table`** limits the layer to the named tables. **`--json`** prints one object whose `summary` carries the counts
(`written`, `unchanged`) and the owner step.

Exit 0 ok, 1 a missing `--client-dir`, a missing folder, the `COMMON\OBJECTS` refusal or a write failure, 2 usage.