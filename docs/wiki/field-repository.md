# field-repository

The field repository is the TableTools field registry (`FIB$FIELDS_INFO`,
`FIB$DATASETS_INFO`, `FIB$ENUMVALUES`, `FIB$ERROR_MESSAGES`) kept in ONE SQLite file
(`.dlrepo`) instead of tables in the Firebird database. The five tables are `DL_META`,
`DL_FIELDS_INFO`, `DL_DATASETS_INFO`, `DL_ENUMVALUES` and `DL_ERROR_MESSAGES`.
**Firebird is not modified**: every verb that reads it only runs SELECTs. The one exception is
`repo alter-table --apply` ([[repo-alter-table]], 1.54).

## Where the repository lives

One repository per DATABASE: Firebird table names are unique within one database, so
several projects that use the same database share one repository file.

Path resolution, first match wins:

1. `--repo <file>`.
2. The `fieldRepository` key of `<project folder>\_D-RAG\drag-lint-project.json`
   (relative to the project folder), when `--project <project file>` is given:
   `{ "fieldRepository": "..\\SERVER\\_DL-REPO\\MyApp.dlrepo" }`.
3. `"fieldRepository"` on the project's section of the manifest `drag-lint.json` (next to its database path).
4. The default for `--project`: `<project folder>\_DL-REPO\<project base name>.dlrepo`.

`drag-lint resolve-dbs --project <x.dproj>` names the result: `repo: <path>` (or `repo: none`) on stderr, and
a `"repo"` key in its `--json` object; stdout stays the bare database path. The resolver is one unit,
`DRagLint.FieldRepo.Locate`.

Neither `--repo` nor `--project`: usage error, exit 1.

The tables of the file, column by column: [[field-repository-schema]].

## The verbs

```
drag-lint repo init           (--repo <file> | --project <project file>)
drag-lint repo info           (--repo <file> | --project <project file>) [--json]
drag-lint repo import-fb      --connection "<Firebird connection string>" (--repo | --project) [--replace]
drag-lint repo seed-fb        (--connection "<Firebird connection string>" | --ddl <file.sql>[;...] [--ddl ...]) (--repo | --project) [--apply | --select <id file>] [--json]
drag-lint repo refresh-schema (--connection "<Firebird connection string>" | --ddl <file.sql>[;...] [--ddl ...]) (--repo | --project) [--apply | --select <id file>] [--json]
drag-lint repo backup         (--repo | --project) [--format text|sql|zip] [--output <file>]
drag-lint repo restore        --in <backup file> (--repo | --project) [--format text|sql|zip] [--replace]
drag-lint repo gen-memtable   --in <csv file> [--name <Name>] [--output <file>]
```

| Verb | What it does | Exit |
|---|---|---|
| `init` | Creates an empty repository (every table of the current schema) and prints its path. | 0; 1 when the file exists |
| `info` | Path, schema version, rows per table and the `DL_META` keys; `--json` prints one object (`path`, `schema_version`, `tables`, `meta`). | 0; 1 when the file is missing or not a repository |
| `import-fb` | For a database that already holds the registry: copies the four `FIB$` tables as they are (the `FIB$VERSION` column is not carried; `ALIGNMENT` -2, "not set", becomes NULL). Creates the repository when missing. A non-empty repository needs `--replace`, which first writes `<repo>.before-import-<yyyymmdd-hhnnss>.txt` (a text backup) and prints its path. Prints `<table>: <n> rows (source <m>)` per table; exit 0 only when every n equals m. | 0; 1 failure; 2 when a source table does not match the repository columns (nothing written) |
| `seed-fb` | The start for any other database: fills an EMPTY repository from the Firebird schema (`--connection`) or a DDL script (`--ddl`). It prints the change set (all inserts, checked) and writes NOTHING unless `--apply` or `--select <id file>` is given. 2.6: with `--ddl`, an INSERT of the row with key 0 or 'N/A' is kept as the [none record](repo-regen-db#none-records-26) of its table. 2.8: a domain that several scripts declare alike counts once; the same name with another declaration is refused with file and line. | 0; 1 (not empty, no or two sources, read error) |
| `refresh-schema` | The old "Update Fields Info", as a change set (db-to-repo): new tables, fields, domains, constraints and generators are checked inserts, changed schema-derived values are checked updates, rows whose source vanished are UNCHECKED deletes. Hand-kept columns never appear. No flag = dry run; `--apply` writes the checked changes and keeps the vanished rows; `--select <id file>` writes exactly the listed ids (one per line or `all`), which is how a vanished row is deleted. Since 2.12 it also says per column what changed, see [Columns that changed](#columns-that-changed-in-the-database-212). | 0; 1 |
| `backup` | Writes a backup of the repository. `--format text` (the default) is the diffable text file (`<repo>.txt`), deterministic: the same rows give the same bytes; `sql` is an SQL script of the DDL and one INSERT per row (`<repo>.sql`); `zip` is a zip of a consistent copy of the repository file (`<repo>.zip`). A backup of the DATABASE is `repo backup --connection`. See [[repo-backup-formats]]. | 0; 1 |
| `restore` | Reads a backup into the repository, creating it when missing; give the `--format` the file was written in (`text` is the default). A malformed or damaged backup prints a message, exits 2 and changes nothing. See [[repo-backup-formats]]. A non-empty repository needs `--replace`. The whole file is validated first; a malformed file prints `line <n>: ...` and changes nothing (a missing repository is not left behind). | 0; 1; 2 malformed backup |
| `gen-memtable` | Prints (or writes with `--output`) the Pascal source of `Create<Name>Fields`, a procedure that builds the fields of a `TFDMemTable` from a CSV (`FieldName,FieldType,Size,FieldKind,...`). `--name` defaults to `FDMemTable`. | 0; 1; 2 bad CSV |

## Directions

The repository stands between the database, the forms and the units. Each verb goes one way, shows its changes first and
writes only when you say so.

| From | To | Verbs |
|---|---|---|
| database or DDL script | repository | `import-fb`, `seed-fb`, `refresh-schema` |
| data module, CSV, Excel, Paradox | repository | `import-fields` (experimental) |
| repository | a new database | `ddl` |
| repository | one table of a database | `alter-table` |
| forms | repository | [`read-dfm`](repo-read-dfm), [`read-grid`](repo-read-grid), `reconcile` |
| repository | forms and data modules | `write-dfm`, `write-grid`, `copy-grid`, `gen-handlers`, `gen-calc`, `gen-events` |
| repository | Delphi units | `gen-orm`, `update-orm`, `gen-dataservice`, `gen-const`, `gen-lookup-layer`, `gen-orm-tests` |
| ORM units edited by hand | repository | [`read-orm`](repo-read-orm) (2.9) |
| a new field in a form or an ORM unit | database | `read-dfm` or `read-orm` offers an unchecked `add-column`; select it, then `alter-table` or `ddl` (2.9) |

Which side runs the stored code of an event is a setting of its own: [`event-side`](repo-event-side).
A field can have a long caption and a mark for sensitive data: [`long-label` and `sensitive`](repo-field-marks).
## gen-orm, update-orm, upgrade-orm-headers, gen-dataservice

Ports of the TableTools ORM / DataService generators, fed by `DL_FIELDS_INFO` (rows with `FIELD_KIND = 1`).
Every verb prints a dry-run diff (`new` / `changed` / `unchanged` per file, then the hunks) and writes only with
`--apply` (7-bit ASCII; an existing file is first copied to `<file>.BCKn` unless `--no-backup`). The full path of a unit can have 259 characters
(2.14; it was 218); a longer one is refused with its length before any unit is written.

| Sub-verb | Folders | What it writes |
|---|---|---|
| `gen-orm` | `--code-dir` | new `i<T>.PAS` + `u<T>.PAS` per table (`--table T,...`; empty = every table), plus (1.70) the design-time pair `uMicOrmRegister.PAS` + `dclMicOrm.dpk` (below) |
| `update-orm` | `--code-dir` [`--server-dir`] [`--client-dir`] | ONLY the lines inside the `{$REGION 'DB-RAD <id>'}` regions of the existing units; every other byte, line ends included, is kept. A missing file or a table without `FIELD_KIND = 1` rows is skipped and named. A helper unit the run creates (`uMicStreamFields.PAS`) is named as `add to project: <file>` (2.0): list it in every project that compiles the units |
| `upgrade-orm-headers` | `--code-dir` [`--fix-callers --db <index>`] | one time (1.54): in the existing `u<T>.PAS`, the generated text AROUND regions 4 / 6 (`if not (Source is T) then inherited else with Source as T do`) becomes `if Source is not T then inherited else`, and the `StreamSize` / `ByteTemp` locals of `Reader` go when nothing uses them; in each `i<T>.PAS` + `u<T>.PAS` pair the generated `AssignI` becomes the overloaded `Assign` (below), both units or neither. Only the exact generated shape is recognised, in any layout; a hand-edited header or pair is listed as `skipped` and left alone, and every remaining call of `AssignI` in the units under `--code-dir` is listed as `file(line)` and, without `--fix-callers` (below), never edited |
| `gen-dataservice` | `--server-dir` [`--client-dir`] | (2.14: without `--client-dir` the server units only) new `u<T>_SERVER.PAS` + `u<T>_CLIENT.PAS` and the two DI container units; prints `add to project:` per new file |

`gen-orm` writes FRESH units. When an existing `i<T>.PAS` / `u<T>.PAS` declares a type outside the DB-RAD regions (interface section, `<name> =` at the start of a line) and the generated code names it (a VAR_TYPE), the fresh unit drops that text. Since 1.69 (owner design OQ14: warn, never refuse) the table is still processed and the run prints `warning <file>: WARNING, <names> declared outside the DB-RAD regions ...; run repo update-orm instead`; an `--apply` run exits 0 (a WARNING is not a REFUSED line), the unit is first copied to `<file>.BCKn` unless `--no-backup`, and the summary line counts the warning apart (`N skipped, M warned`). `update-orm` keeps the text outside the regions and is the path for such a unit.

**Design-time registration (2.0).** The ORM units are linked statically into the client and the server (no runtime BPL), so a generated `u<T>.PAS` is a runtime unit and declares no `Register`. With the units `gen-orm` plans one design-time pair into `--code-dir`, rewritten on every run:

* `uMicOrmRegister.PAS` -- the only `Register`: `RegisterComponents('Micronite', [TmcA, TmcB, ...])` over every `Tmc<T>` of the folder once the run is applied (the units already there and this run's, so `--table X` keeps the others registered). The classes share as few lines as `line-too-long` (1020) allows, usually one, and each line carries ONE generator `dl:ok component-palette-icon` review (the palette bitmap is the package's asset), instead of one per table. A unit generated before 2.0 that still declares its own `Register` is contained but not registered a second time.
* `dclMicOrm.dpk` -- `{$DESIGNONLY}`, `requires rtl, vcl, dbrtl, FireDACCommon, FireDACCommonDriver, FireDAC` (the IDE loads those itself: an implicitly imported FireDAC unit would collide at load), `contains uMicOrmRegister` and every `i<T>` / `u<T>` pair. There is no runtime ORM package to require; the hand-written common units the generated code uses (`MStreams`, `uMicObjectBase`, ...) are imported implicitly (W1033). Add the package to the ORM project group for the palette and a compile check; the client and the server never list `uMicOrmRegister`.
`gen-dataservice` writes the SERVER DI unit `uDIContainerConfig.PAS` (`RegisterDependenciesServer`: three fixed registrations, then per table one flat generic `GlobalContainer.RegisterType<T>.Implements<I>` line for the data service and one for the data object -- since 1.69, so the DI lint rules (`di-resolve-unregistered`, `di-duplicate-registration`, `di-impl-not-implementing`) check them; 1.66-1.68 used a `RegisterOnce(PTypeInfo, ...)` helper they could not read) and the CLIENT DI unit `uDIContainerConfig_Client.PAS` (`unit uDIContainerConfig_Client;` since 2.11, before it had a name the compiler refuses), whose registrations are a comment for the ViewModel to copy; since 1.69 the CLIENT unit has no uses clause, because its body names no unit (owner ruling 4: a correct uses list). Lint the DI units in a project that CALLS `RegisterDependenciesServer` at start-up, as a typical server does: a project that never calls it gets `di-registration-unreachable` on the entry routine.

`update-orm` pairs region markers by id with a Pascal scan (1.53.1; 1.54 reads `DLFR n` as `DB-RAD n`). A region whose id it does not
generate (`DB-RAD 99`, `DB-RAD notes`, `DLFR 99`) is hand code (1.55): it is kept byte for byte, whatever its markers look
like, and the known regions of the unit are still updated. It refuses a whole unit --
`<file>: REFUSED, the unit is left unchanged: <why>` among the skipped files, the other units go on, and an `--apply` run exits 5
(1.55; 1 before 2.6, see "Exit codes of update-orm" below; a dry run lists the same lines and exits 0, so the IDE command can still offer Apply) -- when:

* the regions do not nest: an end marker without a start, or a start marker without an end, whatever the id;
* a start and its end name different ids and either id is one it generates (`DB-RAD 4` closed by `DB-RAD 99`, an
  unnamed end, or the reverse);
* a marker of a known region shares its line with code;
* a known region holds another DB-RAD / DLFR region (an unknown one included: rewriting the outer region would drop it)
  or a part of a conditional;
* the text has an unclosed comment or string.

Up to 1.53.0 it read on to the next DB-RAD end whatever its id and emptied a region with an unknown id; 1.53.1-1.54
refused such a unit. A marker inside a comment or a multi-line string is text.

### Hand-edited regions (1.55)

Every numbered region `update-orm` (and `gen-orm` / `gen-dataservice`) writes carries the hash of its generated body in
its start marker: `{$REGION 'DB-RAD 4 hash=0123456789abcdef'}` (the unit's spelling -- `DB-RAD`, `DB-RADa`, `DLFR` -- is
kept; the end marker does not change). A marker without a hash (every unit TableTools or drag-lint 1.54 wrote) is treated
as unchanged: the region is regenerated and gets its hash on that write, so **the first 1.55 run changes every existing
ORM unit once** (the start marker lines only, when the bodies are current).

The hash and the comparison of a body with the generated one ignore ALL whitespace (spaces, tabs, line breaks), so any
YADF or hand formatting keeps the hash valid: a region whose body differs from the generated body only in whitespace is
unchanged -- kept byte for byte, not listed in the dry run, never `REFUSED` (a legacy marker without a hash gets the
whitespace-blind hash on the first run).

A region whose body no longer matches the hash of its marker was edited by hand. `update-orm` keeps it byte for byte,
still updates the other regions of the unit, lists it as
`<file>: REFUSED region <id>, hand-edited (...); kept -- --overwrite-edited <id> overwrites it` and (with `--apply`) exits 4. To overwrite:

* `--overwrite-edited 4,9` overwrites the hand-edited regions 4 and 9 of every unit of the run; `--overwrite-edited all`
  every one;
* with `--apply` and BOTH stdin and stderr a console (a person at a terminal), `update-orm` asks per region:
  `WARNING: <file>: region <id> is hand-edited ...  Overwrite it with the generated code? YES overwrite / NO keep it for now [y/N]`.
  A pipe, a file, no console or a redirected stderr (a script, an agent, a CI step, the IDE menu command) never waits: the
  region is kept and refused, the refusals are listed and the exit code is 4 after the other units were written.

### One table, one unit set (2.6)

The units of a table (`i<T>`, `u<T>`, `u<T>_SERVER`, `u<T>_CLIENT`) share its columns. When a region is kept as hand code, or a unit is
refused, and the other regions of the set need the same change, writing only those would leave units that do not compile, or a `Save`
that binds the wrong parameter. `update-orm` then writes nothing of that table and lists

`<u unit>: REFUSED, the unit set of table <T> is left unchanged (<units>): region <id> of <unit> is kept and needs the change of <column>, ...`

with the kept regions, a region that would have been written, the first generated lines the kept ones lack, and two ways out: write
those lines into the kept region by hand and run again, or give up its hand code with `--table <T> --overwrite-edited <id>`. The other
tables of the run are written.

The regions decide this, not a list of names: a column, member, SQL parameter or selected column whose declaration or place changes
in this run, and whose lines differ from the generated ones both in a kept region and in a region to be written. A kept region about
something else holds nothing back: a hand-written `Params[4].AsMemo` line stays as it is while the other regions are written, and so
does a kept region that already has the generated lines of the changed column. A new column that the kept `Load` / `Save` regions do
not have holds the set back too: its property would never be loaded or saved.

### Columns that changed in the database (2.12)

1. `repo refresh-schema` prints one line per column whose type, length, NOT NULL or place in the primary key changed, with the types as SQL
   writes them, and one line per new or vanished column or table (with `--json` on stderr):

```
columns that changed since the last refresh:
  PARTS.N_DOWN: BIGINT -> SMALLINT (smaller range)
  PARTS.T_SHORT: VARCHAR(50) -> VARCHAR(5) (shorter)
  PARTS.NEWNAME: new, VARCHAR(10)
  PARTS.GONE_X: INTEGER, gone from the database; its row stays until --select names change 78
```

   A vanished column stays in the repository until you choose its change: run `refresh-schema` once more (each run numbers its changes anew), write
   the numbers into a file, one per line, and run `repo refresh-schema ... --select <file>`. Before that the units still read and write the column, so every Load and Save of its table fails.
2. `repo update-orm` lists the properties that are new, gone or of another type (`column PARTS.N_DOWN: Int64 -> integer`; `--json`: `columns`).
   A longer or shorter text is the same property and is not listed. A value the column cannot hold is refused when the program saves it.
3. Hand code that uses a property of another type is listed with `check the use`: Delphi puts an `Int64` into an `Integer`
   without a message, so the compiler does not find it.
4. Build the client and the server from the same units and install them together: the row they send each other has no version of its own.

A `VAR_TYPE` you set by hand (a type of your project, or `Boolean` for a number column) stays while the column keeps its type. When the
column gets another type, the refresh writes the standard one and a warning names the column. Until 2.11 every refresh wrote the standard type.

### Hand code that needs a change (2.6)

`update-orm` also reads the `.pas` files below `--code-dir`, `--server-dir` and `--client-dir` and lists hand code, outside the
generated regions, that uses a member the units of a table no longer declare:

`hand code <file>(<line>): calls AssignI of TmcORDERS, which is no longer generated: change it to Assign`

It finds the member behind a variable, field, parameter or cast declared in the same file as `Tmc<T>` / `Imc<T>`, and in the methods of
the class. Line numbers are those of the file after the run (in a dry run: as it would be). A receiver declared in another file is
listed for `AssignI` only, and only when no scanned file declares an `AssignI`; the compiler names the rest. The lines are not
refusals: they do not change the exit code, and nothing edits these files. `--json` has them in `hand_code`, and the number of sets left
unchanged in `summary.unit_sets_not_written`.

**Fields Initialize does not set (2.7).** Units of the old template set only the columns with a default in `Initialize`; an object that is
used again then keeps the old value of the others. `update-orm` writes a line for every column when it generates region 3. When it leaves
the method as it is (region 3 holds hand code, or the unit set of the table is left unchanged), it names each field that has no value there:

`hand code <u unit>(<line>): Initialize of TmcORDERS does not set fNOTE, fMEMO: an object that is used again keeps the old value there; ...`

Hand code before or behind region 3 counts, so a field set there is not listed. A `u<T>.PAS` whose table is not in the repository is not read.

**Routines outside the regions (2.12).** The key routines of a `_CLIENT` unit, and `NextID` and the constructor of a `_SERVER` unit, stand
outside the regions. When one of them is not what the generator writes now, the unit is named with the routine and the first new line:
run `gen-dataservice --table <T>` again (it writes the whole unit), or take the line over by hand. `NextID` of a server unit or base unit
written up to 2.11 reads the number before it is fetched and ends in an access violation; one line names the first such unit and counts the others.

### Exit codes of update-orm (2.6)

| code | meaning |
|---|---|
| 0 | everything is written, or a dry run |
| 1 | the run failed: a wrong option value, folder, table or repository |
| 3 | unknown flag |
| 4 | done; one or more regions of hand code were kept |
| 5 | done, but a unit or the unit set of a table was not written (also when regions were kept elsewhere) |

Up to 2.5 the codes 4 and 5 were 1. `--legacy-exit-codes` keeps that for a script that tests for 1; a script that tests for "not 0"
needs no change.

### The uses clauses (2.6)
With `--db` (the project index) and `--library-db`, `update-orm` adds the units the text needs and removes the ones nothing
needs. A removal needs every identifier of the unit to be known; one that is not is named:
`uses ?-<unit> (kept: no unit is known for <name>)`. Local types of every form, local enumeration values and `Slice` count as known since 2.6.
A name several units declare keeps every LISTED unit that declares it, and never adds another one: the unit last in the
clause wins the name. A unit linked for its initialization, a unit no index knows and one named as a qualifier always stay.

**`--clean-uses` (2.18)** does this without your naming an index. Without an index `update-orm` leaves the old, long uses lists as they are,
and only one line of the output says so (`uses clauses not cleaned`). With the option it finds the index of `--project` and the library index
of its platform, and stops with exit code 1 when there is none:

```
drag-lint index --project App.dproj
drag-lint repo update-orm --project App.dproj --code-dir Objects --clean-uses            (the preview: writes nothing)
drag-lint repo update-orm --project App.dproj --code-dir Objects --clean-uses --apply
drag-lint repo restore --run <run id> --project App.dproj --apply                        (takes the run back)
```

The preview names every unit it takes out (`uses -X`), adds (`uses +X`) or keeps in doubt (`uses ?-X (kept: why)`) and ends with a line such as
`uses clauses: 3000 unit(s) taken out, 128 added, 17 kept with a reason`. Generated and hand-written code count alike. Since 2.18 a unit of your
own that runs code when the program starts (an initialization or finalization part, a class constructor) is kept, also with `--db`, and named as
`uses ?-X (kept: it runs code when the program starts)`: take it out by hand if nobody needs that code.

**Doc blocks after an update.** The blocks that `document` wrote (`Reads:`, `Calls:`, `Used by:`) describe the code before the update, so
`doc-engine-refresh` reports more of them afterwards. `update-orm` does not write such blocks and does not change them. Index the project again,
then run `document --unit <unit> --apply`. `document --project` takes a folder beside the project for
third-party code and skips it (`doc: skipped third-party root ...`): add `--document-third-party` when it is your own.

### Hand code in a region without a hash (1.66)

A marker without a hash cannot tell a hand edit by its hash, so `update-orm` reads the body line by line. A line is
generator output when (1) it appears in the generated body under the OrmLegacyForm equivalences (identifier case, `pX`
parameters, `end; // procedure` tails, autodoc lines, `QRYLoad` / `FQryLoad` field names, `[Inject]` spellings; the
statement may be wrapped differently), or (2) it is one of the named TableTools line forms of that region
(`ORM_LEGACY_LINE_FORMS`: `/// Summary here` placeholders, `fX:= X;` in 4, `X:= fX;` in 6, `fX:= Value.X;` in 5,
`GetZNAME` / `SetZNAME`, the `if STmp <> '' then ...` key check of 8 / 9, `Result:= QRYLoad.RecordCount > 0;`, the
client key guards and `CL-NEXTID` line), or (3) in region 3 the date default as written up to 2.5 (`StrToDateTime` and
its siblings over the column's own default text, 2.6). Any other line -- a hand statement, a changed string, a hand comment -- is hand
code: the region is kept byte for byte (still without a hash) and listed as
`<file>: REFUSED region <id>, hand code in a region without a hash (<n> line(s) no generator form writes, the first: <line>); kept -- --overwrite-edited <id> overwrites it`.
When region 9 of a `_SERVER` unit binds its timestamps through your own routine (`MyBind(QRYSave.Params[0], Obj.CREATEDON);`) and
the run names none, the line ends with the option that keeps those calls instead:
`pass --timestamp-bind <Unit>.<Routine> (add --save to keep it)`. The unit is not written until you pass it.
`--overwrite-edited` and the console question decide it like a hand-edited region. Before 1.66 such a region was
overwritten without a word. A column whose type changed or that left the repository also shows up here: review it, then
`--overwrite-edited`.

A kept region counts as REFUSED for the exit code on purpose: the run left generated code stale, and a script must see
that. An intact region of an older generation (its hash matches its body) is overwritten as before.

**Assign / AssignTo (1.54).** TableTools wrote `fX:= X` inside `with Source as T do` and `X:= fX` inside
`with Dest as T do`: both copy the other object onto itself, so nothing was ever copied. Regions 4 / 6 now name
both objects (`var LSource:= TmcT(Source); Self.fX:= LSource.X;`), which is right inside the old `with` header and
without it. A list or stream the generator creates and frees itself (regions 14 / 15: `TStringList`, the stream type) is
copied by content into the receiver's own object (nil source empties it, nil destination or `Source = Self` is skipped); a
class column it does not own (`TPicture`) is copied by reference. `Assign(const Value: Imc<T>)` (formerly `AssignI`) follows the same rule (an aliased list is
skipped, a nil `Value` raises as before); a stream source keeps its Position and the copy ends at Position 0. Only the
property setters still share an object. Order for existing
units: `update-orm`, build, then `upgrade-orm-headers`; commit both. `update-orm` on a unit that has not been upgraded yet
still compiles: it only rewrites the regions, and the regions are valid under the old headers and under `AssignI`. Since 2.11 a unit whose
old Assign or AssignTo stays (hand code in the region, a refused table) is named in the output: `TmcX.Assign copies the object onto itself, ...`;
and a column with a dollar sign in its name no longer makes `update-orm` take the old form for hand code. An old unit in the folders that `update-orm` does not change (a
file like `uORDERS - Copy.PAS`, a class without a table in the repository) is named too, one line with the reason. A table with a column named `SOURCE` / `DEST`
needs `upgrade-orm-headers` first (`update-orm` skips such a unit and says so).

**AssignI is now an overload of Assign (1.54).** `i<T>.PAS` declares `procedure Assign(const IValue: Imc<T>);` and
`u<T>.PAS` declares `procedure Assign(Source: TPersistent); overload; override;` and (in a `public` section: only one
overload of a set can be published, E2266) `procedure Assign(const Value: Imc<T>); reintroduce; overload;`. The body
of the second one is region 5, unchanged. `A.Assign(B)` picks the version by the static type of `B`: an object copies
with the class overload (region 4), an interface with region 5; `P.Assign(B)` through a `TPersistent` reference
reaches the class overload by virtual dispatch. An unrelated class raises `EConvertError`. `nil`: the literal
`Assign(nil)` and a nil `TPersistent` variable go to the class overload and raise `EConvertError` (as
`TPersistent.Assign(nil)`); a nil interface variable reaches region 5 and raises `EAccessViolation` (as `AssignI(nil)`).

> **The class overload must not use `Supports(Source, Imc<T>, I)`.** `TMicObjectBase` (`COMMON\uMicObjectBase.pas`)
> counts references from 0 and frees the object when `_Release` brings the count back to 0. A temporary interface
> obtained from an object held only by an object reference would go 0 -> 1 -> 0 and destroy it. The generated class
> overload therefore keeps `Source is Tmc<T>` and the class copy. The same hazard remains for an object passed to an
> `Imc<T>` parameter of an INTERFACE receiver (`I.Assign(Obj)`, the only overload an interface has): hold the object by
> an interface too, or give it a component owner.

`upgrade-orm-headers` converts the exact generated shape: the `i` declaration, the `u` declaration (it adds
`overload` to the `Assign(Source)` declaration and puts the new declaration into a `public` section) and the
implementation header. The `i` and `u` unit of a table are converted as a pair or not at all (half of it does not
compile); a pair with a hand-edited side stays and is listed. Comment lines (`//`, `///`) are not code, so the
autodoc blocks that name `AssignI` do not matter, but their `cref` / `seealso` text keeps the old name until the next
autodoc run. Calls of `AssignI` in hand code are listed as `file(line)` and are yours to change to `Assign`.

### --fix-callers (1.66)

`repo upgrade-orm-headers --code-dir <folder> --fix-callers --db <index>` also rewrites the CALLS: every call of
`AssignI` that the index resolves onto the `Tmc<T>` / `Imc<T>` of a pair that ends converted (receiver type, or the
`AssignI` it calls: `query find-callers --name AssignI --receiver-type`) becomes `Assign`, in any file of the indexed
project (SERVER, CLIENT), not only under `--code-dir`. Only the letter `I` goes; every other byte stays. Left alone:
a call on another class that happens to have an `AssignI`, a call on a table that is not converted (not in
`--table`, or its pair is hand-edited), and a call whose receiver type the index does not know (counted in one
`skipped --fix-callers: ...` line). The dry run lists each rewrite under its file as `caller L:C AssignI -> Assign (TmcT)`
(`--json`: `caller_fixes`); calls still left are listed as before.

Index the calling project BEFORE the upgrade (after it the calls no longer resolve). Each site is checked against the file:
when a file no longer reads `AssignI(` where the index has the call, no call in that file is rewritten and each site is
listed as stale (reindex and run again). A site that already reads `Assign(` counts as done, so a second run writes
nothing. `--fix-callers` without `--db` (or on another sub-verb) exits 1. On the test fixture the rewritten units compile and run; the same upgrade without `--fix-callers` does
not compile.
Measured on a copy of a production `COMMON\OBJECTS` folder (132 repository tables): 264 units (132 pairs) converted; the three calls of `AssignI` in one hand-written unit are listed;
8 notes are the unrelated `Reader` ones; a second run writes nothing.

Other 1.54 changes of the generated text: a placeholder summary (`Summary here`) becomes `DOCUMENTATION`, or a text
built from the row (`Column CAUSLIST.NAME ("Cause").`), and `Remarks here` is dropped; a column `NAME` gets
`GetNAME` / `SetNAME` (`reintroduce`) instead of `GetZNAME` / `SetZNAME`, so regenerate the `i` and `u` units
together; region 11 declares its own local; a new unit's `uses` lists exactly what its text needs (a column type
added later may need its unit added by hand: the compiler names it). The text needs Delphi 13 (`is not`; inline
`var` alone needs 10.3).

### Binary stream: BinWrite / BinRead (regions 18 / 19, 1.66)

Every `u<T>.PAS` gets the two overrides the binary object format calls (`TMicObjectBase.WriteTo` / `ReadFrom` with
`msfBinary`): region 18 declares `BinWrite(AWriter: TMicBinaryWriter)` and `BinRead(AReader: TMicBinaryReader)` in the
protected section, region 19 implements them. `BinWrite` makes one `TMicBinaryWriter` call per column in the order of
region 1 (by name); `BinRead` is its mirror: strings, byte arrays, lists, streams and pictures pass the column name
(the reader names it in its error), lists / streams / pictures are filled in place, `TDate` / `TTime` / `TDateTime`
travel as a `Double`. An enumeration is ONE byte (`AWriter.Write(fX.ToByte)` / `TX.FromByte(AReader.ReadByte)`),
whatever its `FIELD_AS_TYPE`. No locals, no RTTI, no MStreams, no logging. The unit names
`uMicBinaryStream` (`COMMON`).

`update-orm` inserts the pair into a unit that predates it: region 18 behind region 16 (else behind the `AssignTo`
declaration), region 19 behind region 17 (else behind the end of `Initialize`), and `, uMicBinaryStream` behind the last
unit of the interface uses clause. A class that declares `BinWrite` / `BinRead` itself (a hand-written
prototype), a missing anchor or a uses clause with a compiler directive or a path gets nothing (a comment there,
such as `, //OldTypes,`, does not count); the run
lists `skipped <file>: regions 18 / 19 not inserted: <why>` (not a REFUSED, the exit code is unchanged).
Field order is wire format: a column added, removed or renamed changes it -- deploy SERVER and CLIENT together.

### One stream form, no MStreams: `--stream-form` (2.7; `binary` is the default since 2.10)

A generated class can write itself in two ways: with the MStreams methods `Writer` / `Reader` (regions 10 / 11) and in
the binary form with `BinWrite` / `BinRead` (regions 18 / 19). `--stream-form` says which of them the units have. It is
an option of `gen-orm`, `update-orm`, `gen-dataservice` and `gen-orm-tests`:

| value | row classes `u<T>` | `u<T>_CLIENT`, `uMicClientDataService` | `u<T>_SERVER` |
|---|---|---|---|
| `both` (default until 2.9) | `Writer` / `Reader` and the binary form | `Writer` / `Reader` | helper routines of `MStreams` |
| `services` | unchanged | `WriteTo` / `ReadFrom` with `msfBinary` | helper routines of `uMicFieldHelpers` |
| `binary` (default since 2.10) | the binary form only | as `services` | as `services` |

With `binary` no unit names `MStreams`, `TABZMemoryStream` or `uMicStreamFields`; a stream column has the type
`TMemoryStream`. `uMicFieldHelpers` (`NewName`, `Get1Byte`, `Set1Byte`, `GetBytes`, `SetBytes`, `LoadImageField`,
`SaveImageField`) is written once when a unit needs it and it is absent. The bytes of the binary form are the same as
before. `--save --apply` stores the value as the repository setting `stream_form` for every later run (2.10: `both` too;
until 2.9 `both` cleared the setting, so save it once more in a repository that is to stay with both forms).

**Without the option and without a setting (2.10):**

- A unit written anew has the binary form only: `gen-orm`, `gen-dataservice`, `gen-orm-tests`, also when the file exists
  and is generated again. In a folder with units of the older form the output says how many of them this run replaces
  and how many stay beside it. `gen-dataservice` warns when `uMicClientDataService` still sends through `Writer` / `Reader`.
- `update-orm` leaves each existing unit in the form it has, table by table: new columns get both forms where the unit has
  both. The output says how many units hold the older form, a dry run says it at each unit, and `--json` has
  `"stream_form_kept": true` there. No method disappears without `--stream-form binary` or the setting.
- A server and a client of one table must have the same form: update or generate them together.

**What `update-orm --stream-form binary` does with an existing unit.** It removes the declaration of both methods with the documentation
drag-lint wrote, and their bodies with regions 10 / 11. It changes the stream lines of a client unit when they are the
generated ones. Hand code is never removed. In each of these cases the unit keeps both methods, one line of the output
says why, and an `--apply` run ends with exit code 4:

| found | in the output |
|---|---|
| a hand-edited region 10 or 11, or lines in it no generator writes | the `REFUSED region 10` line, then `hand code in region 10 of Writer` |
| a statement before or behind the region, a variable of its own | the line number and the line |
| a comment above the method or behind its declaration | the line number and the comment |
| documentation of the method written by hand | its line number |
| a class without `BinWrite` / `BinRead` | `the class has no BinWrite / BinRead` |
| other stream lines in a client unit | `REFUSED stream code`, with the line numbers |

Move the code to `BinWrite` / `BinRead` of a descendant or delete it, and run again. `--overwrite-edited 10,11` drops
the text of an edited region together with the method; the other cases are not covered by it. A call of `Writer` or
`Reader` in another unit of the given folders is listed as `hand code <file>(<line>): calls ...`. When something else in
a unit still needs `MStreams`, the unit stays in the `uses` clause.

`update-orm` keeps the line ends of a unit (2.10): in a unit with LF or mixed ends every old line ends as before, and a new
line ends as most lines of the unit do.

A run that writes the binary form stops before it writes anything when `uMicObjectBase` still declares `Writer` / `Reader`
as `abstract` (a class without them could not be created), or when `IMicObject` has no `WriteTo` / `ReadFrom`. Change the
base unit, or keep the older form with `--stream-form both`. The two units are looked for in the folders of the run and the
folder above each, and since 2.11 through the index (`--db <project index>`) in any other folder. When one is found nowhere,
the output says `not checked:` and names it (`unchecked_base_units` in `--json`).

### What a generated unit does with a value (2.11)

- **A value the column cannot hold is refused** before the statement runs, with a message that names the column: a number
  above its precision (NUMERIC, DECFLOAT(16), DECFLOAT(34), FLOAT) and a letter outside the ANSI code page in a text column of character set OCTETS. Until 2.10
  Firebird or the driver refused some of them and rounded or replaced others. The connection stays usable.
- **A computed column** (`COMPUTED BY`) is read, not saved.
- **A table without a key** is saved with `INSERT INTO`; there is no row to update.
- **A time stamp with time zone without a value** is stored as NULL in the legacy save form too.
- **A new row gets its number when it is saved (2.12).** `Save` of a server unit draws a number when the column holds 0 or less: from the
  sequence the repository names (`SEQUENCE_NAME`) or, for an identity column, from the sequence Firebird made for it. The number is in the
  object after `Save`; a number the object has stays. An identity column beside another key gets one too. `NextID` gives the number before
  the row is saved, for the rows of a detail table. The routines are in `uMicNextNumber`, written once beside the units. Up to 2.11 a server
  unit from `--base-units on` ended in an access violation here, and an identity column was refused or stored as 0.
  A drawn number is not given back when the save fails.
- **`update-orm` repairs the old `NextID` (2.12).** Up to 2.11 the generated `NextID` of a server unit opened `CmdNextID` and read
  `Define.Rows[0]` without a `Fetch`: an access violation at every call. It stands outside the regions, so this is a step of its own: in every
  unit below `--code-dir` and `--server-dir` (with `--table` in the units of these tables) the two statements become
  `Result:= NextSequence(FThreadStorage, fGenName);`, and `uMicNextNumber` goes into the `uses` clause. Everything else stays: transaction,
  log, your own comments. A dry run shows `NextID, line <n>: ...` and the difference, `--apply` writes, `repo restore` undoes it, `--json` has
  `number_fixes` per unit. Another form of these statements is not touched but listed as `hand code`, and so is a copy whose file name is no unit
  name or a unit with a character above 127.
- **A client that asks for a number (2.12)** sends `GEN=<sequence>`, for an identity column `GEN=<table>.<column>`. Your server answers it:
  let its handler call `RequestedNumber` of `uMicNextNumber` with the text behind `GEN=`. Without a dot it is a sequence. With exactly one dot it is
  a table and its identity column, spelled as in the database; a column that is no identity column raises `EDatabaseError`, and so does any
  character but letters, digits, `_` and `$`. **Known limit:** a table whose name has a blank or another character is refused here; its number
  comes from `NextID` of its service.
- **The client asks before it saves:** `Obj.ID := Obj.NextID`, then `Save`. `Save` is `UPDATE OR INSERT`, so a repeat after a lost reply
  writes the same row and makes no second one.
- **The key comes with the reply (2.12, only with `--new-key-reply`).** `gen-dataservice --new-key-reply` writes client units, and
  `update-orm --new-key-reply` changes existing ones, whose `Save` accepts the key 0 of a new row and sends it. The server draws the key,
  inserts the row and sends the key back; the client puts it into the object. It is done for a table with one number key the server draws
  (a sequence or an identity column); text keys and all other tables stay. Any other key is saved as before, the reply included.
  - **The reply:** `rspOK`, for a request with the key 0 with a payload of 8 bytes: the key as `Int64`, the same bytes `cmdNextID` answers
    with. For any other key `rspOK` without a payload, as before. Your handler writes it:
    `KeyBefore:= Obj.ID; if Service.Save(Obj) then begin ARspCmd:= rspOK; ARspPayload:= NewKeyReply(KeyBefore, Obj.ID); end;`
    (`NewKeyReply` is in `uMicNextNumber`; an older copy of that unit does not have it: delete the file and run `update-orm`).
  - **Update the server first.** An old client with a new server works as before: it never sends the key 0. A new client with an old server
    saves every row that has a key; for a new row `Save` returns False and logs that the row is stored but its key did not come. The row is
    then in the table, so do not save the object again.
  - **A lost reply:** `Save` returns False, the key of the object stays 0, and the client sends nothing again by itself. The row can be in the
    table: a second `Save` would make a second row. Where that matters, keep `Obj.ID := Obj.NextID` before `Save`; it still works.
  - **update-orm** adds region `CL-NEWKEY` (and to units on the shared base class the methods `SaveKeyError` and `TakeNewKey`, also to
    `uMicClientDataService`). A dry run shows it, `repo restore` undoes it. A unit that has the region keeps it in later runs without the option.
    A `Save` or a key check changed by hand, a server unit whose `Save` draws no number, and a missing base unit are named as `REFUSED
    --new-key-reply`; that client goes on asking for a key.
- **The key text of a number (2.11, 2.12).** Up to 2.10 the client unit of a table whose key is a `Byte` or an enumeration had
  `Format('...|ID=%s', [AID])` in region `CL-KEY`: an `EConvertError` at run time. New units are right since 2.11; `update-orm` renews such a
  region since 2.12 (before, it took the line for hand code and kept it).
- **An identity column `GENERATED ALWAYS`** is saved with `OVERRIDING SYSTEM VALUE`, so the number the object has is stored. Until 2.10
  Firebird refused every save of such a table. **Known limit:** a number you assign yourself does not move the
  sequence of the column on, so Firebird can hand out the same number later; move it with `ALTER TABLE ... ALTER ... RESTART WITH`.
- **List and Delete (2.14):** see [below](#list-and-delete---list-delete-214).
- **A lock on one record (2.17):** see [below](#a-lock-on-one-record---row-lock-217).
- **A table without a key** (known limit): `Load` has nothing to look for and reads some row of the table.
- **Known limit:** the key text of an existing `_CLIENT` unit stands outside the regions, so run `gen-dataservice` again for it; `update-orm` leaves it as it was and names the unit (2.12).
- **A key only the repository knows** (the table has no primary key, or one of other columns) is named with `MATCHING`. Until 2.10
  Firebird refused the save of a table without a primary key, and with another primary key it looked for the row by that one. The
  repository must hold the constraints of the database (`seed-fb`, `refresh-schema`).
- **`TIME WITH TIME ZONE` is refused** by `gen-orm`, `gen-dataservice`, `update-orm` and `gen-orm-tests`: FireDAC reads and stores
  such a value without its zone. Make the column a `TIMESTAMP WITH TIME ZONE` or a `TIME`, or leave it out of the units: set
  `FIELD_KIND` of its row in `DL_FIELDS_INFO` to NULL. `refresh-schema` and `import-fields` keep that NULL and name the column. The other tables of the run are written; units that exist are left unchanged.
- **The key a client sends** can be of any type; numbers, dates and texts travel in one notation, whatever the settings of Windows are.
  A time stamp has its milliseconds and its offset, a floating-point number all its digits. A text key with `|`, the separator of the key
  text, is refused with a message, because the server would read a shorter key and find another row. `KeyPayload` of a `_CLIENT`
  unit stands outside the regions, so `update-orm` does not change it: run `gen-dataservice` again for these units.
- **Letters of every alphabet are kept**, as values and in keys, when the connection has `CharacterSet=UTF8`; the generated units need
  that setting. With another character set the driver refuses to save a text BLOB (FireDAC -338).

A region edited by hand is kept and named; the next `update-orm` rewrites the others where their text changed.

### List and Delete: `--list-delete` (2.14)

`gen-dataservice --list-delete` writes server units that also read many rows and delete one:

```pascal
Service: IListDataService<ImcCUSTOMER>;               // unit uMicServerListService
Rows: TArray<ImcCUSTOMER>;

Service:= TDataService_CUSTOMER_SERVER.Create(Storage, Log);
if Service.List('WHERE CITY = :CITY ORDER BY NAME', ['Bristol'], Rows) then
  for var Row in Rows do
    Writeln(Row.NAME);
if Service.Delete(Rows[0]) then ...
```

- **List** takes what stands behind `FROM`: `WHERE`, `ORDER BY`, `ROWS 1 TO 200`; an empty text reads every row. The text becomes a part of the
  statement, so write a parameter for each value and pass the values in their order. It returns True when the table was read, also without a
  row; False means a failure, and the reason is in the log. All rows are in memory at once: limit a large table in the filter.
- **Delete** looks at the key columns of the object only. It returns True when the row was deleted, False without a log entry of an error when there
  is no such row, and False with one when the key is not set, when another row refers to this one, or when the table has no key.
- Each call is one transaction, as `Load` and `Save` are.
- Both take their statement from the `SELECT` of the unit (region 8A), so `update-orm` brings a new column or key into them too.
- The option writes one more unit, `uMicServerListService`, when it is absent. `uMicServerDataService` and `IuMicObject` stay as they are, and a class
  of yours that implements `IDataService<I>` goes on compiling.
- A unit that has List and Delete keeps them when `gen-dataservice` runs again without the option. To take them out, delete the unit first.
  A unit you have gets them from `update-orm --server-dir <folder> --list-delete` (2.15), which keeps the rest of it; `gen-dataservice --list-delete` writes the whole unit.
- **Known limits:** the client units have no List and no Delete (they have `DeleteByKey`); the registration unit registers `IDataService` only, so
  resolve the class, or register `IListDataService` yourself.

### A lock on one record: `--row-lock` (2.17)

Two users open the same customer and both save: the second save writes over the first. With `gen-dataservice --row-lock` the first user gets the
record with a lock, and the second reads who has it. The server units get List and Delete too.

```pascal
Service: ILockDataService<ImcCUSTOMER>;               // unit uMicServerLockService
Lock: TRowLock;

Service:= TDataService_CUSTOMER_SERVER.Create(Storage, Log);
Customer.CUSTOMER_ID:= 1;
case Service.LoadForEdit(Customer, 'Ann', 'PC-7', Lock) of
  rlsDone: ShowForm(Customer, Lock.Token);
  rlsHeldByOther: ShowMessage(Lock.LockedBy + ' edits this customer');
end;
...
Service.SaveAndRelease(Customer, Lock.Token);         // Save and Exit
```

**First run the script.** The option writes `dl_row_lock.sql` beside the server units. It creates one table, `DL_ROW_LOCK`; run it once in your
database. drag-lint never does, and no other table changes. Without the table every save fails, and the log names the script.

| Call | What it does |
|---|---|
| `LoadForEdit(obj, user, station, lock)` | locks the record with the key of `obj`, then loads it; `rlsHeldByOther` with the name when another has it |
| `SaveLocked(obj, token)` | saves, keeps the lock and starts its time again |
| `SaveAndRelease(obj, token)` | saves and ends the lock, both or neither |
| `Renew(obj, token, daysLeft)` | starts the time again; call it from a timer while the user works |
| `Release(obj, token)` | ends the lock without saving: Cancel, or the form closes |
| `ForceRelease(obj, user, rules)` | an admin removes the lock of a station that is gone |
| `Locks`, `KeyText(obj)` | who has which record, for marks in a list |

- **One lock is for one record.** Everybody can still read it, and can read, change and delete the records that belong to it, such as the items of a
  locked order.
- **It ends by itself** 15 minutes after the last `LoadForEdit`, `SaveLocked` or `Renew` (`LockDays` of the class changes that). Then anybody may take
  the record; nobody has to clean up. Only the clock of the database counts.
- **A user who comes back late loses nothing silently.** If another took the record, or an admin removed the lock, `SaveLocked` and `SaveAndRelease`
  return `rlsLost` and write nothing. If a program that does not know the lock changed the record, they return `rlsChanged`. Load the
  record again then; do not call `Save`, which would write the old values. If the time ran out but nobody touched the record, the save is done.
- **`Save` and `Delete` without a lock** work when nobody has the record, and return False when somebody has.
- **The admin.** `ForceRelease` asks your program two questions, through an object you pass (`IRowLockRules`): is this user an admin, and is that station
  still connected? Answer `ssDisconnected` only when you know it. For `ssUnknown`, for an empty station name and without the object the lock stays
  until its time ends.
- **When every station has its own database connection**, pass `STATION_OWN_CONNECTION` as the station. The database then answers itself: the
  station counts as connected while its connection exists, or any other connection of the same Windows user on the same computer. The admin's
  database user needs the right to see all connections (`MONITOR_ANY_ATTACHMENT`, which SYSDBA has); without it the answer is "unknown" and the lock stays.
  Do not pass it in a server that opens one connection for many stations.
- **A table without a key** gets List and Delete, no lock; the command names it.
- A unit that has the lock keeps it when `gen-dataservice` runs again without the option, and `update-orm` brings a new column or key into it. Both leave
  an existing `uMicServerLockService` and `dl_row_lock.sql` alone.
- **Known limits:** Firebird 4 or later. A trigger that changes the master record when a detail is saved looks like a change of another program
  (`rlsChanged`). With a key column whose collation ignores case, `abc` and `ABC` are two locks. To delete a record you have open, call `Release`, then
  `Delete`. After you restore a backup, empty `DL_ROW_LOCK`. The client units have no lock: send the token through your own protocol, as the demo
  `demos\OrderDesk\tiers` does.

### Labels in the row classes: `--field-labels on` (2.16)

`gen-orm` and `update-orm` can write the short and the long label of a column as an attribute of its property. `update-orm` and
`check-all` then name every label that is no longer the one of the repository. See [[repo-field-marks]].

### `begin` and `end` around one statement: `--begin-end on` (2.11)

Two lint rules ask for opposite things: `redundant-begin-end` (in the profile `style`) for `if A then B;`, `missing-begin-end` (off by
default) for `begin` and `end` around `B`. `gen-orm`, `update-orm`, `gen-dataservice` and `gen-orm-tests` write the first form;
with `--begin-end on` they write the second. Take the one your lint profile asks for: then the generated units have no finding,
except those the schema itself causes (a class with as many members as its table has columns, the same SQL text for two tables).

```
drag-lint repo update-orm --repo sample.dlrepo --code-dir orm --server-dir orm --begin-end on --save --apply
```

`--save --apply` stores it as the repository setting `begin_end`; `off` clears it. `update-orm` changes the regions nobody edited.
Lines beside the regions are yours and stay as they are.
### Stored field events in the units: `--field-events on` (2.9)

The repository stores event code: `OnValidate`, `OnChange`, calculations, dataset events. Without a form nothing runs it, so a
row that comes from another program is saved unchecked. `--field-events on` writes that code into the generated units, for the
events [[repo-event-side]] gives the side `server` or `both`. An event of the client never gets there.

```
drag-lint repo gen-orm --repo App.dlrepo --code-dir orm --field-events on --db App.sqlite --apply
drag-lint repo gen-dataservice --repo App.dlrepo --code-dir orm --server-dir server --client-dir client --field-events on --db App.sqlite --apply
drag-lint repo update-orm --repo App.dlrepo --code-dir orm --server-dir server --field-events on --db App.sqlite --apply
```

Take `update-orm` for units you already have: it touches the regions only. The option is off by default.

**The row object.** For a calculated field `TOTAL` of `DEMO_ORDER`, `uDEMO_ORDER.PAS` gets the stored code as a method, and
`TmcDEMO_ORDER.CalcFields`, which runs all calculations in the order they depend on each other. Client and server share it:

```pascal
procedure TdmOrders.tblOrdersCalcFields(DataSet: TDataSet);
begin
  TmcDEMO_ORDER.CalcFields(DataSet);   // the client form
end;

Total:= Order.CalcTOTAL;               // any row object, on either side
```

You write that handler yourself: `gen-handlers` and `gen-calc` still put a copy of the code into the form.

**The server unit.** `uDEMO_ORDER_SERVER.PAS` gets one method per event, with the parameters the component gives it, and one that
takes a row object: `ValidateQTY(Order)`, `ChangeTITLE(Order)`, `GetTextTITLE(Order, True)`, `BeforePostTITLE(Order)`.

* `ValidateRow(Order)` runs every `OnValidate`. The first that fails raises its own message. `Save` calls it before anything is
  written; it then rolls back, logs that message and returns False.
* The other events have no moment of their own on a server. Your code calls them. The columns they change go back into the object.
* The code of a grid or editor event gets the row as a first parameter, `pRow`. No method calls it with a row object.

The code works on a dataset with one row, made for the call (`EventRow`, class `TMicEventRow` in `uMicFieldEvents.PAS`, written
once). So `AsFloat` or `DisplayText` do on the server what they do in the form. Three things differ:

* A row object has no NULL. An empty text, a date 0 and an empty list are NULL in the row; a number and a Boolean never are. Code
  that asks `IsNull` of such a column gets a warning.
* Setting a field starts no other event.
* The row has the columns and the generated calculations. A lookup field, a picture and a calculation of the client are missing.

**Not generated**, with a `REFUSED region` line that says why: code that reads a field of another table (`{{C.LIMIT}}`) or one
the row does not have, a calculation that reads a calculation that is not generated, a cycle, an event with unknown parameters. The
other events of the unit are written. With `--apply` the exit code is then 1, of `update-orm` 4. To accept it, set the event to `client`.

**Threads.** Several threads can run the events at once. The generated methods keep their data in parameters and locals. Your code
must do the same. With `--db <project index>` each name the code takes from outside is looked up: a variable of a unit, or a
constant with a type under `{$J+}`, gives a warning with unit and line. A `threadvar`, a local and a name behind a dot do not. A
variable inside a routine your code calls is not seen. Without an index the run says that the check did not run.

**User interface names** such as `ShowMessage` do not stop an event. The method has a comment, and the run prints a warning.

**Hand edits.** Every method is a region with a hash (`DLFR DEMO_ORDER.Event.QTY.Field.OnValidate`).

* A method you changed is kept, named and still declared, also when its event is gone. `update-orm --overwrite-edited <id>` replaces it.
* When the shared part (the declarations, or the methods on the row) was changed by hand and would have to change, the event
  code of that unit stays as it is and the run says so.
* `--field-events off` takes the code out of all units of a table, or out of none when a method was changed. Units in the `uses`
  clauses stay.
* Without the option `update-orm` leaves event code alone. `gen-orm` and `gen-dataservice` write whole units, so they refuse a table
  whose units have event code until you say `on` or `off`.

### A new project: `--base-units on` (2.7)

The generated units derive from a few base units. `--base-units on` writes those that are absent, so the units compile
with what Delphi comes with:

| unit | what it has | written by |
|---|---|---|
| `uMicStreamTypes` | `TMicStreamResult`: `Ok`, `Msg` | `gen-orm` |
| `uMicBinaryStream` | the writer and reader of the binary form | `gen-orm` |
| `IuMicObject` | `IMicObject`, `IDataService<I>`; until 2.13 also `IThreadStorage` | `gen-orm` |
| `uMicObjectBase` | `TMicObjectBase<I>`: reference counting, `Modified`, `WriteTo` / `ReadFrom` | `gen-orm` |
| `CommonExceptions`, `uMicFieldHelpers` | the exception for a missing key, the field helpers | `gen-dataservice` |
| `iLoggingServiceP` | the log interface and `TLastErrorLog`, which keeps the last failure | `gen-dataservice` |
| `uMicThreadStorage` | `IThreadStorage` (2.14) and `TMicThreadStorage`: one connection with its transactions | `gen-dataservice` |
| `uMicServerListService` | List and Delete of a server unit, with `--list-delete` (2.14) | `gen-dataservice` |
| `uMicServerLockService` | the lock on one record, with `--row-lock` (2.17); needs `uMicServerListService` | `gen-dataservice` |

They are yours: a unit that exists is never changed. With `--db <project index>` a unit in any other folder counts as
existing too (2.11), and the output says where it is. The option means `--stream-form binary` and `--save-form current`
(a time stamp without a value is stored as NULL). Since 2.11 an explicit `--save-form legacy` is kept, with a warning: that form ends in
an error for a time stamp without a value unless `--timestamp-bind` names a routine. It writes no `_CLIENT` unit, no Spring4D registration unit and no
design-time package, and `--client-dir` is not needed. `--save --apply` stores it as the repository setting `base_units`;
`off` clears it.

```
drag-lint repo init --repo sample.dlrepo
drag-lint repo seed-fb --ddl sample.sql --repo sample.dlrepo --apply
drag-lint repo gen-orm --repo sample.dlrepo --code-dir orm --base-units on --save --apply
drag-lint repo gen-dataservice --repo sample.dlrepo --server-dir orm --code-dir orm --apply
```

```pascal
Storage:= TMicThreadStorage.Create(Connection);       // your TFDConnection
Service:= TDataService_PARCEL_SERVER.Create(Storage, Log);
Row:= TmcPARCEL.Create(nil);                          // freed with its last interface reference
Row.PARCEL_ID:= 1;
Row.TITLE:= 'Two books';
if not Service.Save(Row) then
  Writeln(Log.TakeLastError);
Outcome:= Row.WriteTo(Stream);                        // the length of the body, then the body
```

`ReadFrom` puts the defaults into the object first and reads then. A stream that is too short or damaged gives
`Ok = False` with the reason and leaves the defaults, never a part of a row. A value arrives as it was written, also an
empty text in a column whose default is another one. A complete program with a value of every column type is in
`tests\dltester\areas\v270ormbin27\fixture` (`sample.sql`, `Sample.dpr.txt`, `SampleRows.pas.txt`).

### A client without FireDAC (2.14)

`IThreadStorage` names FireDAC classes. It stands in `uMicThreadStorage`, a unit of the server folder, so a client
with the row classes compiles no unit of FireDAC. A project whose `IuMicObject` declares it (2.13 and older) keeps it there: the generators look
into that unit and write everything else to match, so nothing changes for it. To move such a project over:

1. Delete `IThreadStorage` and `FireDAC.Comp.Client` from `IuMicObject`.
2. Delete `uMicThreadStorage`, `uMicServerDataService` and `uMicNextNumber`. In a copy with changes of yours keep the unit: put the interface into the
   first one, and that unit into the uses clause of the other two.
3. Run `gen-dataservice` again.
4. Use `uMicThreadStorage` in the interface section of each unit of yours that names `IThreadStorage` there.

The base class of the pipe clients, `uMicClientDataService`, has no `ThreadStorage` property in the new layout; no client used it.

### Names that are reserved words, bytes and streams (2.7)

A table or a column may have the name of a reserved word. Where Delphi reserves it (`LABEL`, `TYPE`, `STRING`), the units
write `&` before it, and so does your code: `Row.&LABEL:= 'x'`. Where Firebird reserves it (`ORDER`, `DATE`, `VALUE`,
`GROUP`), the SQL has the name in double quotes, spelled as in the repository.

2.9: any other name works as well.

| Name in the database | In Delphi | In the SQL |
|---|---|---|
| `order line`, `a-b`, `A$B` | `Order_line`, `A_b`, `A_B`: `_` for each character a Delphi name cannot have | in double quotes (`A$B` without) |
| `amount` | `Amount`: the first letter in upper case | `"amount"` |
| `1st` | `_1st` | `"1st"` |
| `A B` beside `A_B` | `A_B_2`: a column whose name is a Delphi name keeps it, the other one gets a number | `"A B"` |
| `X` beside `FX` | the field of `X` is `fX_`; the properties are `X` and `FX` | as they are |
| `MODIFIED`, `FMODIFIED` | `MODIFIED_2`, `FMODIFIED_2`: `Modified` is the change flag of every row object, not the column | as they are |
| `LENGTH`, `COPY`, `BYTE` and other names of the run-time library | the class writes the unit before the name it hides: `System.Length(..)` | as they are |

The key of a table with such a name draws from the sequence the repository has for the column (`SEQUENCE_NAME`), not from
`GEN_<table>_<column>`.

A table is refused, with the name in the way, when no class can be written: a column with the name of a method of the
class (`CREATE`, `ASSIGN`, `ASSIGNTO`, `INITIALIZE`, `DESTROY`, `READER`, `WRITER`, `BINREAD`, `BINWRITE`,
`DEFINEPROPERTIES`, and `GETX` or `SETX` beside a column `X`), a name with a quotation mark, a brace or a letter outside
ASCII, and a table whose class would have the name of the class of another table.

Up to 2.8 the property of a Boolean column `MODIFIED` was named `MODIFIED` and took the place of the change flag: setting any
property of the row saved the column as `True`, and after `Load` it was `False`. With another type the class did not compile, and
a Boolean `FMODIFIED` ended in a stack overflow. Run `update-orm` (or `gen-orm`) for such a table and write `Row.MODIFIED_2`
in your own code where you mean the column; `Row.Modified` still compiles and is now the flag.

A column of one byte (`Byte` or an enumeration in the repository) may be `BINARY(1)`, or since 2.9 `VARBINARY` or
`VARCHAR ... CHARACTER SET OCTETS`.

`TStream.WriteComponent` leaves out a property that holds bytes (`TBytes`) or a stream object, and says nothing. The units
now write and read these columns in `DefineProperties` (regions 16 / 17), as they do time stamps and enumerations; run
`update-orm` once to give the regions to older units. A class with a `DefineProperties` of its own keeps it, and the run
names the columns it has to write itself.

A stream column (type `TABZMemoryStream` in the repository and with `--stream-form both`, else `TMemoryStream`) is saved with
`TFDParam.LoadFromStream`; until 2.6 its `Save` ended in an access violation. An empty stream is saved as NULL where the column
allows NULL.

### Round-trip tests: `repo gen-orm-tests` (1.66)

`drag-lint repo gen-orm-tests --repo <r> --tests-dir <folder> [--table A,B] [--apply] [--no-backup]` writes one DUnitX
unit per table, `Test.BinRoundTrip.<T>.pas`, for the test project to list (the run prints `add to project: <file>`).
Dry run unless `--apply`, like `gen-orm`; an unchanged unit is not written. Each unit fills every stored column of
`Tmc<T>` (each column with a value of its own, characters above 127 in strings and lists), sends the object through
`BinWrite` and `BinRead` (regions 18 / 19) and compares the two objects column by column; `FirstDiff` names the first
column that differs, in `BinWrite` order. Four tests per table: `FilledRoundTrip` (equal, whole stream read),
`DefaultsOverwriteFilled` (an object at its `Initialize` defaults read over a filled one), `TruncatedStreamRaises` (one
byte short raises) and `FirstDiffNamesEachColumn` (the control: each column changed on its own is the one `FirstDiff`
names, so the comparison cannot pass vacuously). A table without a stored column gets `NoStoredColumnStreamsNothing`.
A picture is compared by the bytes `TPicture.SaveToStream` gives (what the writer sends); a timestamp field by field.
The test reaches the protected `BinWrite` / `BinRead` through a class of its own, so it also runs against a hand-written
`BinWrite` / `BinRead`. A table with a column whose type has no Binary form gets no unit: the run lists
`skipped <file>: column <C> has no Binary form (VAR_TYPE <V>); ...` (its `u<T>` does not compile either).
The unit names `uMicBinaryStream`, `u<T>` and, for an enumeration, `MSCTYPES`. An enumeration is filled with `High` and
changed to `Low` by the control, so a one-value enumeration fails `FirstDiffNamesEachColumn`.
Since 1.66 regions 10 / 11 write and read a `TDate` / `TTime` column through `TDateTime(fX)`: without the cast
`WriteB(fX)` is ambiguous between the `Double` and `TDateTime` overloads of MStreams (E2251) and `Read(fX)` matches none
(E2250).
2.17: a new test unit declares one variable per line and keeps the save-and-load part of `NullSurvivesLoadSave` in a routine of
its own, so `duplicate-code` (on by default) and `grouped-declaration` have no finding in it. A unit that is in the folder
already keeps the form it has; delete the file to get the new form.
1.67: the object fixture `TOrmObject<T>Tests` (MStreams / Component round trip, Assign and the interface Assign as a deep
copy, Initialize) and `Test.ServerLoad.<T>.pas` (SERVER Load miss / NULL). The SERVER tests need a unit `uOrmTestDb` in the test
project: `OrmTestThreadStorage: IThreadStorage` (a TEST database: the tests save, update and delete one row per table) and
`OrmTestLog: IABZLoggingSys`. `NullSurvivesLoadSave` is in DUnitX category `OrmNull` while owner decision H6 (NULL semantics) is
open; `--exclude:OrmNull` leaves those tests out of a run. Known findings the tests report on today's code: the Component round
trip loses TBcd / TBytes / TSQLTimeStamp / stream columns that no DefineProperties carries (M2), and the MStreams string
format drops every character above U+00FF (`MStreams.WriteB(string)` goes through RawByteString).

`--save-form legacy|current` picks how region 9 (Save) binds its parameters. Without the option `update-orm` keeps the form each unit has
(2.12; until 2.11 it wrote `legacy`). `legacy` (the default of `gen-dataservice`) is the form
existing generated units carry (TableTools before 2026-05-19): the `FIELD_AS_TYPE` accessor (`.AsString`, `.AsInteger`, ...),
`.AsString` for a `TStringList`, a timestamp without a NULL guard. An enumeration of a one-byte (`BINARY(1)`, `AsByte`)
column is bound with `Set1Byte(QRYSave.Params[n], Obj.X.ToByte)` in both forms since 2.5, and an enumeration key on
Load with `Set1Byte(QRYLoad.ParamByName('X'), Obj.X.ToByte)`: the older `.AsByte:= Obj.X.ToByte` raises FireDAC
`[Stan]-19 Data type conversion is not supported` on such a parameter. `update-orm` reads that older line in a region
without a hash as generator output and replaces it (on a copy of a production code base: all 31 such lines, no new
REFUSED region). `current` is TableTools
2026-05-19: `.Value`, `.AsWideMemo` (FB-338), `Set1Byte` for an enum, `Clear` when the timestamp `Year = 0`.
A `TIMESTAMP WITH TIME ZONE` column is a record, so `current` sets it with `.AsSQLTimeStampOffset` and the same `Clear` since 2.6
(`.Value` did not compile, E2010).

**DATE, TIME, SMALLINT and text BLOB columns (2.5).** The generated query is prepared before its parameters are set, so FireDAC
has already typed each parameter. Region 9 therefore writes `QRYSave.Params[n].Value:= Obj.X` for a `DATE`, `TIME` or
`SMALLINT` column in both save forms, and `QRYSave.Params[n].Value:= Obj.X.Text` for a text BLOB in the legacy form (`current`
keeps `.AsWideMemo`); regions 8 / 8K write `QRYLoad.ParamByName('X').Value:= Obj.X` for such a key.
A `SMALLINT` line has a check before it that raises `ERangeError` for a number outside -32768 .. 32767, because FireDAC would
cut the number without an error. Up to 2.4 the legacy lines
were `.AsDateTime:=`, `.AsInteger:=` and `.AsString:=`, which change the type, and every Save of the table (and every Load by such a key) failed with FireDAC
`-338 Param type changed`. `update-orm` reads those older lines in a region without a hash as
generator output and replaces them; another accessor written by hand (`.AsMemo:=`) stays hand code and is reported as REFUSED.
The column needs its `FIELD_TYPE` (7, 12, 13, 28 or 261) in the repository, which `seed-fb` and `import-fb` write; without it the
line keeps the old accessor. A NULL date still loads as 0 and is saved as the none date `1899-12-30` / `00:00:00`.

**Text in `CHARACTER SET OCTETS` and `VARBINARY` (2.6).** FireDAC treats such a column as bytes, whatever its Delphi type is. A
`string` property of a `CHAR` / `VARCHAR` `CHARACTER SET OCTETS` column is saved with `.Value:= Obj.X` and loaded with
`string(QRYLoad.Fields[n].AsAnsiString)`: one byte per character of the Windows ANSI code page. The line before the save raises
`ERangeError` for a character that code page does not have; otherwise `?` would be stored without a word. A `CHAR` is read without the
zero bytes Firebird fills it with. A `TBytes` property of a `VARBINARY(n)` column is saved with `.Value:= Obj.X`; `BINARY(n)` and one-byte
columns keep `SetBytes` / `Set1Byte`. An empty text or array is stored as an empty value, not as NULL, and a value longer than the
column raises FireDAC `-345`. The same lines bind such a key on Load. Firebird itself takes `x'01'` and `x'0100'` for the same key.
Up to 2.5 Save failed with `-338`, or (text, `--save-form current`) Load gave other characters. `update-orm` replaces the older
`.AsString` and `SetBytes` lines of a region without a hash; a line of your own stays and is reported as REFUSED. The repository must
know the character set or the sub type (`seed-fb` and `import-fb` write both); without them the text lines stay as they were.
A repository filled by an older build may hold neither, and the generator cannot see it: an empty character set also means
'the default of the database'. The way out: `repo migrate`, then `repo refresh-schema --ddl <file> --apply`, then `repo update-orm --apply`.

**Why `VARCHAR(n) CHARACTER SET OCTETS` is a `string` and `VARBINARY(n)` a `TBytes`.** Firebird 4 keeps the two apart: both have
character set 1, but `RDB$FIELD_SUB_TYPE` is 0 for `CHAR` / `VARCHAR ... CHARACTER SET OCTETS` (a domain too) and 1 for `BINARY` /
`VARBINARY`. `seed-fb` and `refresh-schema` read it the same way from a script and from a database. Sub type 0 is taken as text, because such
columns also hold codes and names, and `TBytes` would change the type of a property your code uses.

* On a computer with a one-byte Windows code page (1250 to 1258, 874) every byte from 0 to 255 has a character of its own, and Save, Load
  and the binary stream give the same bytes back. With page 932, 936, 949, 950 or 65001 (UTF-8) some or all bytes above 127 change on Load: do not keep
  binary data in such a property there.
* For binary data declare the column `VARBINARY(n)` or `BINARY(n)`: `ALTER TABLE T ALTER COLUMN C TYPE VARBINARY(n)` keeps the stored bytes.
  Then `repo refresh-schema` shows `VAR_TYPE: string -> TBytes` and `repo update-orm` names the column; your own code that uses the property
  as text must change, and client and server are built together.
* `VAR_TYPE` set to `TBytes` by hand on a `CHARACTER SET OCTETS` column stays; up to 2.13 the next `refresh-schema` proposed `string` again.
* A script (`--ddl`) with `CREATE DATABASE ... DEFAULT CHARACTER SET x` or `ALTER DATABASE SET DEFAULT CHARACTER SET x` gives `x` to the text columns after it
  that name none (2.15); without that line their character set is unknown. The same reader takes `DECIMAL` up to 9 digits for an `INTEGER` and only
  `NUMERIC` up to 4 digits for a `SMALLINT`, as Firebird stores them; up to 2.14 a short `DECIMAL` was a `SMALLINT`, and the next `refresh-schema` shows the difference once.

**Date and time defaults (2.5).** Region 3 (`Initialize`) of `u<T>.PAS` writes an ISO column or domain default as a constant
that no Windows date format changes: `'1899-12-30'` is `0`, `'2026-01-02 03:04:05'` is
`EncodeDate(2026, 1, 2) + EncodeTime(3, 4, 5, 0)`, and a `TSQLTimeStamp` column wraps it in `DateTimeToSQLTimeStamp(...)`. The
keyword form (`DEFAULT TIMESTAMP '...'`, `DATE '...'`, `TIME '...'`) reads the same. Up to 2.4 the line was
`StrToSQLTimeStamp('...')` / `StrToDateTime('...', FormatSettings)`, which raises `EConvertError` in `Create` unless the
Windows short date is `yyyy-mm-dd`: run `update-orm` over units generated before. Since 2.6 Firebird's other numeric dates are
constants too, read as the server reads them: `'01/02/2026'` and `'01-02-2026'` are 2 January, `'01.02.2026'` is 1 February,
`'2026/01/02'` and `'2026.01.02'` are 2 January. A two-digit year (its century depends on the server's date) or a month name
keeps the `StrToDateTime` line, and `CURRENT_TIMESTAMP`, `'NOW'` or no default stay `NullSQLTimeStamp` / `0`.

`--timestamp-bind <Unit>.<Routine>` (2.5, opt-in, `update-orm` and `gen-dataservice`) hands every `TSQLTimeStamp`
parameter of region 9 to a routine of your own, in either save form: `BindTimeStamp(QRYSave.Params[2], Obj.CTIME);`
instead of `QRYSave.Params[2].AsSQLTimeStamp:= Obj.CTIME;`. Use it when your project never stores NULL for an empty
date (it writes a "none" date such as 1899-12-30 instead): the routine decides what an empty timestamp becomes. It takes
`(pParam: TFDParam; const pValue: TSQLTimeStamp)`. The unit part (everything before the last dot) goes into the uses
clause: a new `_SERVER` unit lists it in its implementation uses, and `update-orm` adds it to a unit whose regions call
the routine (also without `--db`). A bare `<Routine>` writes the call and leaves the uses clauses alone. Without the
option (the default) the output is unchanged. With it, an unhashed region 9 that already calls the routine counts as
generated, not as hand code: on a copy of a production code base this took 29 of 30 `REFUSED region 9, hand code`
lines away; the 30th region also held other hand-written lines and stays REFUSED. The option is per run unless you keep it: `--save` (with `--apply`) stores the value as the repository setting
`timestamp_bind` (DL_META), and every later `update-orm` / `gen-dataservice` run WITHOUT `--timestamp-bind` uses it, so the
29 regenerated units cannot silently go back to `.AsSQLTimeStamp`. `--timestamp-bind none` overrides the setting for ONE run
(the setting stays); `--timestamp-bind none --save --apply` clears it. A dry run with `--save` stores nothing. Without
the option AND without a setting, `update-orm` REFUSES a unit whose region 9 already calls a bind routine (the line
`<Routine>(<query>.Params[n], <obj>.X);`) instead of putting `.AsSQLTimeStamp` back: the REFUSED line names the routine and
the two ways out (`--timestamp-bind <Unit>.<Routine>`, or `none` to revert on purpose); an `--apply` run exits 5.

**A binding per domain (2.6).** `--domain-bind "<DOMAIN>:<key>=<Unit>.<Name>;..."` (opt-in, repeatable; `gen-orm`,
`update-orm`, `gen-dataservice`, `gen-orm-tests`) says how the generators treat every column whose Firebird domain is
`<DOMAIN>`. The generator knows no domain name of its own: without a binding the output does not change by a byte.

| key | value | effect |
|---|---|---|
| `type` | `<Unit>.<Type>` | the type of the property `X` in the class and the interface |
| `read` | `<Unit>.<Function>` | `function(const Stored: S): T`, used by the getter |
| `write` | `<Unit>.<Function>` | `function(const Value: T): S`, used by the setter |
| `same` | `<Unit>.<Function>` | `function(const A, B: T): Boolean`: the setter leaves an equal value alone, the generated tests compare with it |
| `reset` | `<Unit>.<Function>` | `function: S`, the value of a new object (region 3), instead of the column default |
| `save` | `<Unit>.<Routine>` | `procedure(Param: TFDParam; const Value: S)`, binds the save parameter of region 9 |

`S` is the stored type of the column, `T` the bound type. `type`, `read`, `write` and `same` come together; `reset`, `save`
and `same` also work alone. An example with a duration stored as days in a `DOUBLE PRECISION` domain:

```text
drag-lint repo update-orm --repo orders.dlrepo --code-dir ORM --server-dir SERVER --save --apply
  --domain-bind "D_WORKTIME:type=System.TimeSpan.TTimeSpan;read=uDurations.DaysToSpan;write=uDurations.SpanToDays;same=uDurations.SameSpan"
```

(one command line). The column `SPENT D_WORKTIME` is now `property SPENT: TTimeSpan`. The field `fSPENT`, the database, the dataset and the
binary streams stay `Double`: load, save, `Assign` and the generated tests go through the extra public property
`SPENT_Stored: double`, so a load followed by a save writes back the same bits, and setting `SPENT` to the value it already
shows does not mark the object modified. The units of the type and the functions go into the uses clauses.

The functions are yours. For days in a `Double` these keep every value a form shows:

```pascal
function DaysToSpan(const Days: Double): TTimeSpan;    // not TTimeSpan.FromDays: it rounds to whole milliseconds
begin
  Result:= TTimeSpan.FromTicks(Round(Days * TTimeSpan.TicksPerDay));
end;

function SpanToDays(const Span: TTimeSpan): Double;    // not Span.TotalDays: its last bits differ
begin
  Result:= Span.Ticks / TTimeSpan.TicksPerDay;
end;

function SameSpan(const A, B: TTimeSpan): Boolean;
begin
  Result:= A.Ticks = B.Ticks;
end;
```

0 days is `TTimeSpan.Zero` in both directions. The binding is a setting, not DDL: `repo ddl` does not write it, so a new
repository filled by `seed-fb` needs the option once.

`--save` with `--apply` stores the binding in the repository (DL_META `domain_bind:<DOMAIN>`); it survives `refresh-schema`,
`migrate`, `backup` and `restore`, and later runs need no option. A binding reaches a column through its `DOMAIN_NAME`: when
`refresh-schema`, `seed-fb` or `import-fields` takes a bound domain away from a column (the script or database no longer
uses it there), the run warns, also as a dry run: `W_DOMAIN_CHANGED <TABLE>.<FIELD>: domain <D> -> <new>` with the binding. `repo info` lists it (`domain binding: ...`, `--json`:
`domainBindings`). A binding given on the command line replaces the whole saved binding of its domain for that run.
`<DOMAIN>:none --save --apply` gives the plain code back; `none` stays stored. When a unit already uses a binding and
neither the option nor the repository names it, `update-orm` REFUSES the unit, names the column and the option, and
exits 5 with `--apply`.

Refused by name, before anything is written: an unknown key or domain, an incomplete `type` / `read` / `write` / `same` set, a
value that is no `<Unit>.<Name>`, a `type` for a key column, for a stored type that is no plain value (text, blob) or beside a
column named `X_STORED`, and a `save` for a `TIMESTAMP` domain while `--timestamp-bind` or its setting is active. A column with an
enumeration type keeps it; one `note:` line names such columns.

**Instants: `TIMESTAMP WITH TIME ZONE` (2.6).** Such a column is a `TSQLTimeStampOffset`, loaded and saved through
`AsSQLTimeStampOffset` only, in either save form; `AsDateTime` would lose the offset. The object, the binary streams and the
database keep the offset, so 01:10 -05:00 and 01:10 -06:00 of an autumn night stay two values.

- *New object.* A default with a fixed zone (`'1899-12-30 00:00:00 UTC'`, `GMT`, `+05:30`) is a constant in region 3:
  `DateTimeToSQLTimeStampOffset(0, 0, 0)`. A default without a zone, with a region name or with `-00:30` has no such constant:
  the field starts as `NullSQLTimeStampOffset`, which cannot be saved in the legacy save form (`current` stores NULL). Give
  the domain a `reset` function then.
- *Save.* Firebird keeps 0.1 ms and a region name (`America/Chicago`); FireDAC gives the object neither. So region 9A of a table
  with such a column (outside its key) is a `MERGE` instead of `UPDATE OR INSERT`: when the stored value is in the same
  millisecond and has the same offset as the one being saved, the stored value stays. Any other value is written, with whole
  milliseconds and an offset. Regions of tables without such a column do not change.
- *Compare.* The generated tests compare the moment in UTC (or with the `same` function of the domain) and check the offset on
  its own after every round trip.
- Do not store offsets from -00:59 to -00:01: FireDAC reads them with the wrong sign.
**Enumerations with explicit ordinals (2.5).** `gen-orm`, `update-orm` and `gen-dataservice` read the enumeration
source `MSCTYPES.PAS` from the code folder or its parent (for example `--code-dir COMMON\OBJECTS` finds `COMMON\MSCTYPES.PAS`;
read only, never changed). An enumeration declared there with ordinals that are not exactly 0..n -- `stNone = -1`,
`stLetter = 65`, gaps -- has no RTTI, and the generated units handle it without any:

- the property keeps the enumeration type in the row interface and the row class; the class lists it in a `public`
  section at the end of region 2 (a published property of such a type is E2134). Nothing writes `{$M+}` into an `i` unit;
  the base interface `IMicObject` must not declare it either;
- `BinRead` (region 19) and the `_SERVER` Load of a one-byte column (region 8) read the byte, check it against the
  members and call `T.FromByte`; a byte that is no member raises
  `EMicStreamError('ENT25.STATUS: enum byte 7 is not a member of TSampleState')`. Never `ReadEnumByte<T>`, `GetEnumName` or
  `TypeInfo`. Save writes `Set1Byte(QRYSave.Params[n], Obj.X.ToByte)`;
- the helper (`ToInteger` gives -1, never 255; `ToByte`, `FromInteger`, `FromByte`) is the one `MSCTYPES.PAS` declares
  (`record helper for T`) when it has one -- kept, no duplicate -- else the generated unit `uMicEnumHelpers.PAS` in the
  code folder (written again on every run, for every such enumeration a column of the repository names; it raises
  `EConvertError` for a value that is no member). The members keep their ordinals: no filler, no renumbering.

An enumeration with RTTI (0..n, the `enum-gen` form with fillers) is generated exactly as before; so is every unit when
no `MSCTYPES.PAS` is found. On a copy of a production code base (no explicit-ordinal enumeration column yet) the
`update-orm` dry run is line-for-line the same as 2.4's. Text above the `unit` line (a `dl:wiki` block, a `//` pointer)
is kept byte for byte and is no hand code.
Golden (release gate): `tests\autotest\run_fieldrepo_ormgen_golden.ps1 -RequireForm -RepoFile <dev.dlrepo>` runs
`update-orm` over a COPY of a production code base: 521 of 528 units come out the same ignoring blanks and case, 260 of them only
after the 1.54 changes above are turned back (`@region` lines of the drift file), and nothing outside the regions moves; the 7 others are listed with their reason in `tests\fieldrepo\ormgen-golden-known-drift.txt`
(schema drift, a hand-ported unit, a hand-edited region). Byte parity is not the gate: the existing units were
re-formatted after TableTools wrote them.

IDE: **drag-lint > Field Repository > Generate / Update ORM Source...** (pick the `i/u` folder; table names =
`gen-orm`, empty = `update-orm`, optionally with the `_SERVER` / `_CLIENT` folders) and **Generate DataService
Units...** run the dry run, show its summary and write after **Yes**. **Param Array Assistant...** runs
`gen-param-array --plan` on the unit in the active editor (optionally with `--prepare-queries`) and, after
**Yes**, `--apply --project` through the compile gate.

In both commands one of the two folders is enough (2.14): press Cancel for the one the project does not have. The run goes on, and its title says
which units it leaves out. Cancel for both stops with a message. They pass the index of the active project and its
platform library, so uses clauses are cleaned as with `--db`; a project without an index gets the line `uses clauses not cleaned`.

## gen-param-array

`drag-lint repo gen-param-array` ports the TableTools FireDAC Param Array assistant: it reads a unit's
text DFM (the table's fields, the parameterised `TFDQuery`'s params with their types), matches params to
fields by name and type, and produces the Array-DML loop (`Params.ArraySize`, one `Params[parX].AsY[I] :=
tblZ...AsW` line per pair, `Execute(I)` every `STEPSIZE` rows). It needs no repository.

| Call | What it does |
|---|---|
| `--in <unit.pas> [--dfm <file>]` | one unit; the DFM is `<unit>.dfm` beside it unless `--dfm` names it |
| `--project <X.dproj> --all [--only a,b]` | every `u*` unit of the project (the exclusion list: `uFolderCheck`, `uCOMPGRP`, `uTestHelper`) |
| no mode flag | prints the block (what the IDE assistant put on the clipboard) |
| `--plan` | prints the unified diff per unit, writes nothing |
| `--apply --project <X.dproj>` | inserts the block as a braced comment before the final `end.`, or in place of the block of an earlier run, through ONE compile gate for the whole run (baseline build, all-or-nothing write under `.BCK<n>`, after build, rollback); a compile error retries once without the units dcc names |
| `--query <Name>` / `--table <Name>` | pick the components by name; the default is the LAST parameterised query and the LAST table. A named component that is absent is exit 1, never a fallback |
| `--step-size <n>` / `--progress-form <Form>` | `STEPSIZE` (default 20000); the loader-form progress lines of the original (default none) |
| `--json` | `{mode, units:[{unit, status, query, table, matched, type_mismatch, missing_params, missing_fields, plan?, block?, error?}], gate?:{applied, refusal, detail, rolled_back}}` |

Status words: `up-to-date`, `edited-block` (both 2.10, below), `applied`, the plan-only word (a unit that would be written; see `--json`), `refused-by-gate`, `no-insert-point`, `no-block`, `excluded`,
`binary-dfm`, `missing-dfm`; a binary or missing DFM is reported per unit, never skipped silently.
Exit 0 = every processed unit is ready to write, written or up to date; 1 = a unit refused (a block edited by hand too), no block (single unit), or the gate
rolled back; 2 = bad flags, a write failure, or a baseline that does not build.

The block is a fragment, not code: a column that does not match leaves a marker line (`##### TYPE
MISMATCH #####`, `// MISSING PARAMS`, `#### MISSING FIELDS ####`) for a human to finish. In 1.52 it is
therefore inserted as a comment, so the compile gate proves "the unit still builds" (and a block holding
`}` is refused before any build).

**A second run (2.10).** The comment stands between two lines, `// region DL-PARAM-ARRAY <query> <table> hash=...` and
`// endregion DL-PARAM-ARRAY`; the hash is that of the generated text.

| The unit holds | What `--plan` / `--apply` do |
|---|---|
| the block of the same input | nothing: `up-to-date`, exit 0, no compile, no backup. What you finished by hand in the block stays |
| the block of another input (a column, a parameter, `--step-size`), as it was generated | it is replaced where it stands |
| the block of another input, changed by hand, or without its end mark | the unit is not written: `edited-block`, exit 1. Delete the block with its marks to get the new one |
| the block of a query or table that is no longer in the form | it is replaced |
| the block of another query or table of the form (`--query`, `--table`) | it stays, the new one gets marks of its own |
| the same block without marks, once or more (up to 2.9 every run added one) | one marked block takes their place. An unmarked block of another input stays: delete it by hand |

The comparison with an existing hand-written loader is a report of assignment
triples, not text equality.

## Text backup

`repo backup` writes 7-bit ASCII with CRLF line ends and no BOM: fixed table order, rows in
key order, NULL columns left out, one `#end <table> <count>` trailer per table.
`restore(backup(F))` is byte for byte `F`, so the text file is the committed, reviewable form
of the repository; the binary `.dlrepo` is not committed.

## Connection strings

`--connection` is a FireDAC list separated by `;`, for example
`"Database=host:D:\data\sample.fdb;User=SYSDBA;Password=...;DriverID=FB"`. `DriverID=FB` and
`CharacterSet=UTF8` are added when missing. The password is never printed or stored; the
repository keeps only the `Database` value (`source_database`).

(1.53) A connection string that names `OpenMode`, `CreateDatabase`, `DropDatabase`, `ConnectionDef` or `ConnectionDefName` is refused (import-fb, seed-fb, refresh-schema, fb-snapshot): `DropDatabase=Yes` used to delete the database. `refresh-schema --json` writes exactly one JSON document to stdout; a `--select` id that is not in the change set exits 2.

## Field kinds, schema versions and `repo migrate` / `repo check` (1.53, 1.54, 1.55)

A repository created by 1.60 is **schema 6** (grid column caption, width, event names and view class, unbound column entries); a 1.56 file (schema 5) and a 1.55 file (schema 4) still open, as does a 1.52 file (schema 1), a 1.53 file (schema 2) and a 1.54 file (schema 3) still open
and are handled as their own schema until you run `repo migrate`. Nothing is dropped or renamed.

| Schema | Adds |
|---|---|
| 2 (1.53) | `DL_FIELDS_INFO.CALC_BODY`, `DOMAIN_NAME`, `CHAR_LENGTH`; `DL_LAYOUT_EVENTS`, `DL_EXCEPTIONS` and the four schema-fact tables |
| 3 (1.54) | the six event columns of `DL_FIELDS_INFO` (last, in this order): `ONGETTEXT_BODY`, `ONSETTEXT_BODY`, `ONVALIDATE_BODY`, `ONCHANGE_BODY`, `GRID_DISPLAYTEXT_BODY`, `GRID_DRAWCELL_BODY`; `DL_GRID_COLUMNS` |
| 4 (1.55) | `DL_RELATIONS`, `DL_RELATION_COLUMNS`, `DL_FIELD_INPUTS` (cross-table fields, below); no column and no row changes |
| 5 (1.56) | `DL_GRID_COLUMNS.PROPERTIES_CLASS_NAME` (Str(128), the column's `PropertiesClassName`), `DL_GRID_COLUMNS.PROPERTIES` (text, the column's `Properties.*` lines), `DL_FIELDS_INFO.NOTES` (text, free text per field; lineage block written from 1.57), `DL_FIELDS_INFO.DERIVED_KIND` (Str(10): `direct`, `aggregate`, `unknown`; NULL = not derived) |

`read-dfm` and `gen-handlers` need schema 4 (1.55: read-dfm writes `DL_FIELD_INPUTS` / `DL_RELATIONS` rows); the other verbs work on every schema.

### Field kinds

`DL_FIELDS_INFO.FIELD_KIND` says what a row is (NULL reads as data):

| Code | Kind | Meaning |
|---|---|---|
| NULL / 1 | data | a real table column |
| 2 | calc | calculated; the Pascal body is in `CALC_BODY` |
| 3 | lookup | `SOURCEKEY` = key field(s) here, `DESTTABLE` = lookup table, `DESTKEY` = its key (empty = its primary key), `DESTVALUE` = result field |
| 4 | internal-calc | stored like calc |
| 5 | aggregate | the expression is in `CALC_BODY` |
| 10 | graphical | no data field: a grid column drawn by events |

`ISCALCULATED` must equal "kind is 2 or 4" and `ISLOOKUP` must equal "kind is 3". A calc body names
other fields of the same table with `{{FIELD}}` macros. A macro is the field COMPONENT of the dataset and the body writes the
member (1.54): `{{TOTAL}}.AsFloat := {{QTY}}.AsInteger * {{PRICE}}.AsFloat;` (`{{ALIAS.FIELD}}` is an error unless the field declares the alias, schema 4 below; there
are no escapes). A body without members (`{{TOTAL}} := {{QTY}}`, the 1.53 text) still parses but generates no code that
compiles: read it again from the form. The dependencies of a calc field are every macro except its own assignment
target (`{{TOTAL}}.AsFloat :=`, `{{TOTAL}}.Clear`) and reads of the field behind such a statement; an internal-calc field may
read itself.

The per-dataset field selection is NOT stored in the repository: the persistent fields on the dataset
(the DFM) are the selection.

### Event code and grid columns (1.54)

One column of the field row per event: `ONGETTEXT_BODY`, `ONSETTEXT_BODY`, `ONVALIDATE_BODY`, `ONCHANGE_BODY` for the TField
events, `GRID_DISPLAYTEXT_BODY` (OnGetDisplayText) and `GRID_DRAWCELL_BODY` (OnCustomDrawCell) for the column events of the common
`TcxGridDBTableView`. `DL_LAYOUT_EVENTS` (`TABLE_NAME`, `FIELD_NAME`, `LAYOUT_TYPE`, `EVENT_NAME`, code in `EVENT_CODE`) holds only
view-level events (`FIELD_NAME = ''`) and the events of other layout types. The layout type `Field` of 1.54 development builds
is gone: `repo migrate` moves its rows, `repo check` reports one that is left.

`DL_GRID_COLUMNS`: one row per form + grid view + column (`FORM_NAME`, `VIEW_NAME`, `COLUMN_NAME` = the component names, the
primary key) with `TABLE_NAME`, `FIELD_NAME` (NULL for an unbound column; `TABLE_NAME` alone NULL when the dataset has no table)
and the 0-based `COLUMN_INDEX`. `repo read-dfm` writes it. Two columns of one field are two rows.

`ALIGNMENT` is NULL (the default of the field type) or 0 left, 1 right, 2 center. The TableTools value -2 becomes NULL in
`import-fb` and `repo migrate`; new rows have NULL.

### `repo migrate`

```
drag-lint repo migrate (--repo <file> | --project <project file>) [--apply]
```

Without `--apply` it prints the plan and changes no byte: `v4 -> v5: add DL_FIELDS_INFO.NOTES, DERIVED_KIND, add DL_GRID_COLUMNS.PROPERTIES_CLASS_NAME, PROPERTIES, ALIGNMENT -2 to NULL in N rows, user_version 5` (one `add` per table that gets columns; `create ...` only when a table is new; from schema 3 also `create DL_RELATIONS, DL_RELATION_COLUMNS, DL_FIELD_INPUTS`); from schema 2 also `add DL_FIELDS_INFO.ONGETTEXT_BODY, ...`, `DL_GRID_COLUMNS`,
`move N Field events into columns`; from schema 1 also the columns and tables of schema 2 and `FIELD_KIND 2 for N ISCALCULATED
rows` (kind NULL or 1). With `--apply` it first writes
`<repo>.before-migrate-<yyyymmdd-hhnnss>.txt` (the text backup in the old schema), then runs one transaction. A schema-15
file prints `already at schema 15` (exit 0). The rows of every table are counted before and after in the same transaction (`rows kept: N in M tables`); a difference stops the run and nothing is written. To schema 15 (2.15) the plan has `add DL_FIELDS_INFO.LONG_LABEL, SENSITIVE` ([[repo-field-marks]]). To schema 14 (2.9) the plan has `create DL_DATASET_EVENTS`. To schema 13 (2.9) the plan has `create DL_EVENT_SIDES` and `derive the side of N events` ([[repo-event-side]]). To schema 12 (2.0) the plan has `widen DL_FIELDS_INFO.DESTTABLE 35 to 68`: the
rows go into a new table of the same name. A `Field` event whose field has no row, or that has no column, stays where it is.

A drag-lint before 2.15 cannot open a schema-15 file: it says so and changes nothing. `repo migrate --undo` prints what the way
back to schema 14 would lose (the long labels and the marks for sensitive data), `--undo --apply` goes it, after the text backup
`<repo>.before-undo-<yyyymmdd-hhnnss>.txt`. No other command changes the schema of a file: restore, import and refresh keep it.

### `repo check`

```
drag-lint repo check (--repo <file> | --project <project file>) [--json]
```

Read-only. Reports kind/flag mismatches, lookup wiring that is incomplete or points at an unknown table
or field (a `DESTKEY` that is not the lookup table's primary key is a warning), calc macros that name an
unknown field, calc dependency cycles (named once, `A -> B -> A`; a read of the own field counts unless every path before it has written the field), event code (columns and layout events) whose macros are
malformed or name an unknown field, layout-event rows for an unknown field; as warnings an `ALIGNMENT` outside NULL / 0 / 1 / 2 and
a grid column that names a field without a row. On schema 4 also the cross-table rules (below). Exit 0 when clean, 1 when there are findings. A NOTE (2.0: `lookup-origin-unknown`, see [lookup caches](repo-lookup-caches.md)) is no finding.

### Cross-table fields (1.55, schema 4)

A field belongs to its own table, also when its code reads other tables: `ORDER_LINES.LINE_TEXT` reads
`CUSTOMERS.DISCOUNT` two steps up. Its body names such an input `{{ALIAS.FIELD}}`, and `DL_FIELD_INPUTS` declares the alias:

| Table | Key | Holds |
|---|---|---|
| `DL_RELATIONS` | `RELATION_NAME` | one N:1 step: `CHILD_TABLE`, `PARENT_TABLE`, `SOURCE` (`FK` / `FORM` / `HAND`), `CONSTRAINT_NAME` (for FK), `PARENT_KEY` (the PK / UNIQUE constraint that makes the parent row ONE row), `IS_DEFAULT` (the stored answer when several paths exist) |
| `DL_RELATION_COLUMNS` | `RELATION_NAME`, `POSITION` | `CHILD_COLUMN` = `PARENT_COLUMN` pairs |
| `DL_FIELD_INPUTS` | `TABLE_NAME`, `FIELD_NAME`, `BINDING`, `ALIAS` | `PATH` (relation names, `>`-separated, from the home table), `TARGET_TABLE`; `BINDING` '' = the default, `FORM.DATASET` = an override with the same aliases |

```pascal
{{LINE_TEXT}}.AsString := FloatToStr({{AMOUNT}}.AsFloat) + IntToStr({{CUST.DISCOUNT}}.AsInteger);
```

with `ORDER_LINES | LINE_TEXT | '' | CUST | FK_ORDER_LINES_ORDER>FK_ORDERS_CUSTOMER | CUSTOMERS`. Selecting the field brings its inputs,
transitively: a parent's calc field brings its own inputs with the paths joined. 1.55 stores and checks these rows,
finds the paths (`repo paths`, below) and reads them from forms: `repo read-dfm` places a join calc field over
several tables in its child end and writes its inputs and the FK / FORM relations they use (see
[Read a form into the field repository](repo-read-dfm)). `repo gen-handlers` and `repo write-dfm` refuse a body with
`{{ALIAS.FIELD}}` as BLOCKED (`the code reads fields of other tables (...)`) until the SQL that brings those inputs is
composed.

`repo check` on schema 4: `input-alias-undeclared`, `input-unknown-field` (the target table has no such field),
`input-no-field-row`, `input-path-broken` (an unknown relation, or a step that does not start where the last ended),
`input-target-mismatch`, `binding-no-default`, `binding-alias-set`, `relation-source-invalid`, `relation-no-columns`,
`relation-two-defaults`, `relation-key-not-unique`, `relation-fk-missing`, `relation-fk-mismatch`, and as warnings
`relation-key-unknown` / `relation-fk-gone` (the schema facts do not hold the constraint: run `repo refresh-schema`).
A calc cycle through aliases is named with full names: `calc dependency cycle across tables: ORDER_LINES.LINE_TEXT -> CUSTOMERS.LABEL -> ORDER_LINES.LINE_TEXT`.

#### `repo paths` (1.55)

```
drag-lint repo paths (--from <table> --to <table> | --stats) [--depth <n>] (--repo <file> | --project <project file>) [--json]
```

Read-only. The relation graph has one edge child -> parent per relation whose parent side is a key: every FK of the
schema facts whose referenced constraint is a PK / UNIQUE, plus the `DL_RELATIONS` rows of SOURCE `FORM` / `HAND` whose
`PARENT_KEY` is a PK / UNIQUE of the parent on exactly the parent columns. A `DL_RELATIONS` row of SOURCE `FK` gives
its FK edge the role name and the `IS_DEFAULT` flag. A relation onto a parent with no key is never an edge (the rows
would multiply). `repo paths` lists every simple path up from `--from` to `--to` of at most `--depth` steps (default
3), shortest first, each with its default input alias (`CUSTOMERS`, then `CUSTOMERS_2`, ...), and the rule that chooses:

| choice | when |
|---|---|
| `default` | the only path whose steps are all `IS_DEFAULT` (or whose steps no default role overrides) |
| `single` | exactly one path |
| `ambiguous` | several paths: the dialog asks once and stores the answer as `IS_DEFAULT` of each step; never chosen by data |
| `none` | no path within the depth (exit 1) |

(The stored binding of a field and the form's own joins come first: `repo read-dfm` applies those, see [Read a form into the field repository](repo-read-dfm).)

```
repo paths ORDER_LINES -> CUSTOMERS (depth 3): 2 path(s)
  1 CUSTOMERS: ORDER_LINES -(FK_ORDER_LINES_ORDER FK ORDER_ID=ID)-> ORDERS -(FK_ORDERS_CUSTOMER FK CUSTOMER_ID=ID)-> CUSTOMERS
  2 CUSTOMERS_2: ORDER_LINES -(FK_ORDER_LINES_SHIPMENT FK SHIPMENT_ID=ID)-> SHIPMENTS -(FK_SHIPMENTS_ADDRESS FK ADDRESS_ID=ID)-> ADDRESSES -(FK_ADDRESSES_CUSTOMER FK CUSTOMER_ID=ID)-> CUSTOMERS
choice: ambiguous (several paths: asked once in the dialog, the answer is stored as IS_DEFAULT of each step)
```

`--stats` counts, over every table, the ordered pairs with at least one path and with more than one, at depth 1..n.
On a production schema copy (297 FKs): 274 / 1,089 / 1,653 pairs at 1 / 2 / 3 steps, 10 / 332 / 1,165 of them with
more than one path (a two-column key is one edge). `--json` prints one object: `paths[]` with `alias`, `path`,
`steps[]` (`relation`, `child`, `parent`, `source`, `parent_key`, `columns`, `default`), `choice` and `chosen`
(1-based, 0 = none); with `--stats`, `tables`, `relations`, `not_edges` and `depths[]`.

### Text backup versions

A schema-6 repository writes `#DLREPO 6`; a schema-5 file still writes `#DLREPO 5`; a schema-4 file still writes `#DLREPO 4` (`DL_FIELD_INPUTS` last); a schema-3 file writes `#DLREPO 3`, a schema-2 file `#DLREPO 2` and a schema-1 file
`#DLREPO 1`, byte for byte as before. Restoring an older backup into a newer repository is accepted (new tables empty, new
columns NULL); its rows get the row changes up to the TARGET file's schema of `repo migrate` (FIELD_KIND 2, `ALIGNMENT` -2 to NULL,
`Field` events into the event columns) in the same transaction, so the result is the migrated file; restoring a newer backup into an older file is refused with exit 2 ("migrate first"); restoring into a missing file creates
the file at the backup's own version. A `#DLREPO 4` backup restores into a schema-6 file (the new cells NULL); `#DLREPO 6` into an older file is refused.

### Lint exceptions

`DL_EXCEPTIONS` (rule id or `*`, dataset, table, field, property, reason) lets the schema lint accept a
known deviation; a finding is silenced when every non-empty key column of some row matches it.

## Generated registry unit (`repo gen-const`, `repo check-const`, 1.53)

`repo gen-const` is the read-only replacement for the `FIB$` tables at run time: it turns the repository
into ONE Pascal unit that the SERVER and the CLIENT both use, so neither needs the registry tables in
Firebird.

```
drag-lint repo gen-const (--repo <file> | --project <project file>) [--unit uFieldRegistry] --output <file.pas>
                         [--table DL_X,...] [--datamodule <Name>] [--dry-run]
drag-lint repo check-const (--repo <file> | --project <project file>) --unit-file <file.pas>
```

* **Where it writes.** Only to `--output`; there is no default path. The shared folder (for example
  `MyApp\COMMON`) is your choice at the first generation; the output folder must already exist.
* **Tables.** By default `DL_FIELDS_INFO`, `DL_DATASETS_INFO`, `DL_ENUMVALUES`, `DL_ERROR_MESSAGES`. `--table`
  takes a comma list of these (case-insensitive). `DL_META`, `DL_EXCEPTIONS`, `DL_LAYOUT_EVENTS`, `DL_GRID_COLUMNS` and the schema
  tables (`DL_DOMAINS`, `DL_CONSTRAINTS`, `DL_CONSTRAINT_COLUMNS`, `DL_GENERATORS`) are never generated; an
  unknown or refused name exits 2, as does a `--unit` that is not an identifier or a missing `--output`.
  It works on every schema (`CALC_BODY` appears in the schema 2 record, the event columns in the schema 3 record). A
  migration to schema 3 adds columns to `DL_FIELDS_INFO`, so its hash changes: `check-const` says STALE until the unit is
  generated again.
* **Constant arrays (always).** Per table a record `T<TABLE>Row`, `<TABLE>_ROW_COUNT` and
  `<TABLE>_ROWS: array[0..N-1] of T<TABLE>Row` in primary-key order (an empty table gets only the count
  `= 0`: Delphi has no empty constant array). A column that holds a NULL somewhere gets a companion field
  `<Col>IsNull`, set to `True` on those rows. `<TABLE>_FIB_NAME` names the Firebird table it replaces.
  Text is written as 7-bit ASCII literals (`''` for an apostrophe, `#nnn` for control and non-ASCII
  characters, `#13#10` for a line break) in pieces of at most 200 characters joined by `+`, so no line passes
  250 characters.
* **Pre-filled data module (`--datamodule <Name>`).** Writes, INSTEAD of the constant unit, a data module unit and
  its text `.dfm` (class `T<Name>`, one `TFDMemTable` per table named `mt` + the table in PascalCase, for example
  `mtDlFieldsInfo`). The rows are the FireDAC binary `Content` of the form, so `TdmFieldRegistry.Create(nil)` gives open,
  filled, read-only tables under the `FIB$` names, types and sizes (`VARCHAR(n)` as `ftWideString` n, `BOOLEAN` as
  `ftBoolean`, text as `ftWideMemo`; NULL stays NULL), with no fill code. Run the verb twice to have both units. The
  unit name is the `--output` base name (`--unit` may only repeat it: the form is found by that name). No global
  variable is declared: the reader creates the module. `FireDAC.Stan.StorageBin` is in its uses clause.
* **Never edit the generated files.** The repository is the master. If a later Delphi reads the FireDAC stream
  differently, generate again.
* **Repository mark.** Both kinds of unit carry, in the header comment, a SHA-256 per table over its columns and its
  canonical `repo backup` text, one hash over all of them, and that hash again as the constant `REPO_CONTENT_HASH`
  (in the data module a constant of the class). It depends on the content only: not on the file time, `DL_META` or a
  table that is not generated. The data module's header also carries the hash of its `.dfm` (line ends do not count).
* **`repo check-const`** compares those marks with the repository: exit 0 `current`; 1 `STALE`, one line per changed
  table (or the missing / edited form); 2 when it cannot tell (no repository, no unit file, a file without a mark).
  It writes nothing. As a pre-build step of the project that uses the units (Project Options > Building > Build
  Events > Pre-build events, with "Cancel on error"; one line per unit, the path to your `drag-lint.exe` in front):

  ```
  drag-lint.exe repo check-const --project "$(PROJECTPATH)" --unit-file "..\COMMON\DL-REPO\uFieldRegistry.pas"
  drag-lint.exe repo check-const --project "$(PROJECTPATH)" --unit-file "..\COMMON\DL-REPO\uFieldRegistryDm.pas"
  ```

  A build then stops until the units are generated again; a stale unit never reaches the exe unseen.
* **Why preloaded.** Measured 2026-11-22 on 2,229 registry rows, Release, 30 fresh processes each, median time from
  nothing to the first row readable: constants plus generated fill code 31.7 ms (Win32) / 35.9 ms (Win64),
  hand-tuned fill code 21.8 / 23.9 ms, pre-filled data module 12.7 / 12.3 ms, a lookup in the constant array alone
  0.3 / 0.4 ms. Use the arrays where a dataset is not needed, the data module where it is. The fill procedures an
  early 1.53 build offered (`--memtable`) are gone.
* **Deterministic.** The same repository gives the same bytes (CRLF; 7-bit ASCII, or UTF-8 with a mark when a name holds a character above 127, 2.10), the form included (two
  uninitialised padding bytes in FireDAC's stream header are set to zero).
* `--dry-run` prints the row count per table and writes nothing.

Proof: the DLTester twin `DLT.T4e3.Constgen` (`tests\dltester\areas\t4e3`) restores the golden fixtures into temp repositories, generates
both units, compiles a probe program against them with `dcc32` and `dcc64`, creates the data module and requires the
dump of its tables to equal `repo backup` of the four tables; it then changes one row and requires `check-const` to
exit 1 naming exactly that table.

## Schema facts in the repository (1.53)

The repository, not the project index, holds what the database says about itself: `DL_DOMAINS`,
`DL_CONSTRAINTS` (PK / UNIQUE / FK with rules), `DL_CONSTRAINT_COLUMNS` (ordered key columns) and
`DL_GENERATORS`, plus `DL_FIELDS_INFO.DOMAIN_NAME` and `CHAR_LENGTH`. The index tables `fb_*` of
`fb-snapshot` are unchanged. `DL_META` records `schema_read_at_utc`, `schema_source` (`live` or `ddl`) and
`schema_database` (the Database value only, never a password). Read them through
`DRagLint.FieldRepo.SchemaFacts` (`HasSchema`, `SchemaInfo`, `ColumnCharLength`, `PrimaryKey`).

`--ddl` reads one or more SQL files offline: CREATE DOMAIN / TABLE / GENERATOR / SEQUENCE and ALTER TABLE ADD
[CONSTRAINT]; CREATE INDEX is ignored, SET TERM blocks are skipped, unknown statements are listed with file and
line as warnings and never stop the run. A malformed CREATE TABLE is an error naming file and line and nothing is
written. With a DDL source only what the DDL declares can be proposed for deletion.

Every change set line reads `[id] op target prop: old -> new`; an unchecked change is followed by `  (unchecked)`
and the header ends `, U unchecked`. Dry runs change no byte of the repository.

### Three databases

The Firebird database is READ; the repository file (`.dlrepo`) is WRITTEN by `repo`; the project index
(`_D-RAG\<project>.sqlite`) holds only code facts and lint findings. Schema-aware features read the repository.

### Banded views are the table family

`TcxGridDBBandedTableView` derives from `TcxGridBandedTableView`, which derives from `TcxGridTableView`. The
banded view adds only four view events (plus the band-header events, which live on the band, not the view), so the
repository treats it as
the same family as the plain table view: one set of column properties, the extra events live in
`DL_LAYOUT_EVENTS`.

## import-fields: fields from a data module (2.4, experimental)

```
drag-lint repo import-fields --kind <k> (--conn-file <file.json> | --conn-env <VAR>) [--password-stdin]
  [--table <T>[,...]] [--table-prefix <P>] [--zone <Z>] [--text-size <T.F|DOMAIN>=<n|text|none>[,...]]
  (--repo <file> | --project <project file>) [--apply | --select <id file>] [--json]
```

fills (empty repository) or refreshes the repository from the tables a data module describes -- a Paradox folder, a
CSV folder, an Excel workbook. It is the same change-set contract as `refresh-schema`: dry run by default, checked
inserts and updates, unchecked deletes, `--apply` / `--select`. No row data moves and no database is created.

* **Which modules.** The module must list the capability `field-meta` (protocol `dl-data 1` revision 2: csv, paradox,
  excel). A kind without it -- `firebird`, or any 2.3 module -- is refused `E_CAP_MISSING` before the connection is
  read or the repository is touched; for Firebird use `repo refresh-schema --connection` (or `seed-fb`).
* **Names.** Table = `--table-prefix` + the source name, field = the column label, both normalised: trimmed,
  upper-case, every character outside `A-Z 0-9 _ $` becomes `_`, runs of `_` collapse, a leading digit gets `T_` /
  `F_`, at most 63 characters (a table at most 56: its provenance key is `import:<TABLE>`). Two fields that collide
  get `_2`, `_3` (warning `W_NAME_SUFFIXED`); two tables that collide are refused `E_NAME_COLLISION`. The source
  text is kept in `DISPLAY_LABEL` of a new row.
* **Types.** bool = BOOLEAN NOT NULL DEFAULT FALSE; integers SMALLINT / INTEGER / BIGINT; floats FLOAT / DOUBLE;
  decimals NUMERIC(p,s) (DECFLOAT(34) when the precision is unknown, a Money column NUMERIC(18,4) typed Currency);
  date DATE and timestamps TIMESTAMP WITH TIME ZONE, both NOT NULL DEFAULT the none-date 1899-12-30 (the zone the
  data will get is `--zone`, default the station's, recorded in the provenance); sized text VARCHAR / CHAR UTF8;
  unsized text VARCHAR(10 / 20 / 35 / 50 / 100 / 200) over the longest value the module measured, BLOB SUB_TYPE TEXT
  above 200; a binary blob is typed TBytes (TPicture only for an image column); an autoincrement column becomes BIGINT
  with the sequence `GEN_<TABLE>_<FIELD>`; a key gives `PK_<TABLE>` and a dataset definition. A column without a wire
  type BLOCKS its table's changes (`wire unsupported: <col> (<native>)`); the other tables go on.
* **Ownership.** Each imported table gets a `DL_META` key `import:<TABLE>` = `kind=..;conn=..;source=..;label=..;zone=..;at=..`
  (never a password). A table that already has rows from another source (Firebird, `read-dfm`, a hand edit) or from
  another import is refused `E_TABLE_OWNED` -- import it under another name with `--table-prefix`. Deletes are only
  proposed for the tables whose key names this kind and connection.
* **New-row values.** A new row also gets what the module states: the label, an Excel number / date format (only a
  fixed list: `0`, `0.00`, `#,##0`, `#,##0.00`, `yyyy-mm-dd`, `dd.mm.yyyy`, `dd/mm/yyyy`, `hh:mm` -> `hh:nn`,
  `hh:mm:ss` -> `hh:nn:ss`, `yyyy-mm-dd hh:mm:ss`), a width, a default, an edit mask, a comment. An update never
  writes these hand-kept columns.
* **Exit codes.** 0 done (a dry run included), 1 failure, 2 refused (`repo import-fields: REFUSED <code> <kind> <table>: <message>`), 3 unknown flag.

* **Domains (2.6).** A module has no domains. A column that already has a `DOMAIN_NAME` in the repository keeps it (and with it
  its `--domain-bind`) as long as the domain's type, scale and text length are the ones of the source. Otherwise the
  domain is cleared and `W_DOMAIN_CHANGED` names the column, the domain and the reason. Up to 2.5 every import cleared it.
* **Text sizes (2.6).** `--text-size <TABLE>.<FIELD>=<n>` makes a text column `VARCHAR(n)` (1 to 8191 characters), `=text`
  makes it `BLOB SUB_TYPE TEXT`, in place of the measured type. A domain name in place of `<TABLE>.<FIELD>` sizes every
  text column whose `DOMAIN_NAME` in the repository is that domain, and the domain itself. Repeat the flag or separate
  with commas.
  * Table and field are the repository names (`--table-prefix` included), in any case.
  * `<TABLE>.<FIELD>` wins over the domain; such a column is then written with its own type, not the domain's.
  * `--apply` / `--select` save the sizes in the repository (`DL_META`), and later imports without the flag keep them; a
    dry run saves nothing. `=none` removes a saved size.
  * An unknown table (`E_NO_TABLE`), field (`E_NO_COLUMN`) or domain (`E_NO_DOMAIN`), a column that is not text, a key
    column as `text` or a bad size (`E_TEXT_SIZE`) is refused by name and nothing is written.
  * `W_TEXT_SIZE` warns when the size is shorter than the source text, and when tables outside the run use the domain.
* **Existing generators (2.6).** The import plans `GEN_<TABLE>_<FIELD>` for an autoincrement column. When the repository
  already names another generator for that field, `W_GENERATOR_NAME` reports it, the name stays and no second generator is
  added. A generator in `DL_GENERATORS` whose name only looks like the table's is reported too. Nothing is renamed.

## Reading a form

`repo read-dfm` (1.54) reads the persistent fields, lookup wiring, calc and event code and the grid column order of a DFM: see [Read a form into the field repository](repo-read-dfm).

## Known limits

* Firebird is read only; writing the repository back to Firebird (`repo publish-fb`) is not in
  1.52, so the run-time `FIB$` readers of an application still need their Firebird copy.
* `repo info` of a file that is not a repository, and every other failure, print one line on
  stderr starting with `repo <verb>:` and exit 1.

## Help on the command line

`dl-field-repo.exe` and `dl-field-repo-std.exe`: `--help` (`-h`, `/?`) prints the switches and `--version` the version; both exit 0 and open no window. An unknown switch, or a switch without its value, prints the reason and the help and exits 2. Without a console or redirected output the text is a message box.

**Services that are written already (2.15).** `repo update-orm ... --server-dir <folder> --list-delete` gives them List and Delete: the class derives from `TMicServerListService`, gets `NewRow`, the unit uses `uMicServerListService` (written when the folder has none). A unit whose class does not derive from `TMicServerDataService` is named as REFUSED and stays.
