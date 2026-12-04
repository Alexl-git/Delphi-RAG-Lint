# OrmGen v2 -- lint-clean generated units (design)

Lane v158 ORMGEN, 2026-11-29. Source: `docs\INBOX-ormgen-v2-lint-clean-output.md`, owner ruling
Q156-UUIL (findings stay ON; fix the generator, not the rules). Open choices: lane
`QUESTIONS.md` (C:\TEMP\claude\lanes\v158\ORMGEN\QUESTIONS.md); each default below is the
recommendation there.

## Generator surface

* `src\sql\DRagLint.FieldRepo.OrmGen.pas` -- `TOrmGenerator`: `GenerateNewTableObject` (i / u
  unit), `GenerateNewServerObject` (`u<T>_SERVER`), `GenerateNewClientObject` (`u<T>_CLIENT`),
  `UpdateRegions` (update-orm: regenerates only the `DB-RAD <id>` region bodies of an existing unit;
  every byte outside a region is kept).
* `src\sql\DRagLint.FieldRepo.DataServiceGen.pas` -- the DataService registration side (not part of
  the fixture below; measured in a later slice).

## Measurement

No field repository or Firebird connection is available to the lane (no `.dlrepo`, no
`DL_TEST_FB_CONNECTION`), so "every ORM3 table" cannot be generated here. The sample is the
generator's own fixture: `OrmGenTests.exe --emit-fixture <dir>` (tables ORMFIX, PLAINFIX, EMPTYFIX:
12 units: i / u for all three, _SERVER / _CLIENT for two), copied beside the stub units of
`tests\fieldrepo\ormgen`, indexed with `index --project OrmGenAssignRun.dpr` into a private DB, a
private copy of the pre-re-parse Win64 library (`library-Win64.sqlite.before-fresh`) passed as
`--library-db`, linted with `lint-all --enable magic-literal,multiple-statements-per-line,commented-out-code`
(the INBOX acceptance set = "std"). Script: lane `measure.ps1`. The 96 opt-in rules ("all") are
measured too, for information only (QUESTIONS Q5).

Without the library the run differs (TInterfacedObject / TComponent unresolved -> type-name-prefix
"cannot decide", 2 unused-unit-in-uses on FireDAC.DatS): the acceptance run needs the library.

### Baseline (main 762643b2b), generated units only, std set: 66

| rule | n | cause | class |
|---|---|---|---|
| param-name-prefix | 29 | template names `Obj`, `Source`, `Dest`, `IValue`, `ThreadStorage` | generator |
| field-name-prefix | 6 | private fields `QRYLoad`, `QRYSave`, `CmdNextID` | generator |
| duplicate-code | 6 | per-table _SERVER / _CLIENT bodies are the same template | generator (structure) |
| ifthen-to-if-expression | 5 | template `if C then X:= A else X:= B` | generator |
| unit-used-by-no-unit | 4 | fixture: the DPR is the only user (ORM3 registers them in uContainerConfig) | harness |
| money-as-float | 3 | column AMOUNT mapped to `double` | type mapping |
| review-marker-unused | 3 | the generator writes `dl:ok unused-unit-in-uses` on the inline-only units (H2443); with the library the rule already counts them used | generator |
| too-many-exit-points | 3 | _CLIENT Load / Save / NextID: 6 guard `Exit`s | generator |
| dataset-open-without-close | 2 | _SERVER Load opens QRYLoad without a Close in a finally | generator |
| duplicate-interface-guid | 2 | fixture: one fixed GUID provider for all tables | harness |
| high-response | 1 | TmcORMFIX RFC 52 (> 50), a wide table | generator (structure) |
| locale-sensitive-conversion | 1 | default value written with StrToDate / StrToTime without TFormatSettings | generator |
| magic-literal | 1 | _CLIENT literal in a template line | generator |

"all" adds (info): missing-begin-end 60, missing-doc 46, trivial-accessor 25,
member-could-be-private 17, nil-comparison 12, method-order 7, separate-query-from-modifier 6, ...
(264 in all; lane `lint0b\all.lines.txt`).

unused-unit-in-uses on FRESH output is already 0 (the 1.54 GENFIX-3 computed uses lists). The 1798
ORM3 findings of the INBOX are in EXISTING units: update-orm rewrites region bodies only, and the
uses clauses there are the TableTools boilerplate (Spring.Container.Common 269, Data.FmtBcd 268,
System.Classes 239, Data.SqlTimSt 236, FireDAC.Comp.DataSet 136, System.StrUtils 135, ...; ORM3
SERVER lint report 2026-11-26). Fixing those needs update-orm to own the uses clause: slice S6.

## Compatibility rule (all renames)

update-orm regenerates region bodies inside headers it does not rewrite. A body that names `pObj`
inside a method whose existing header still says `Obj` does not compile. So every rename of a name
that region bodies use goes through one mechanism:

* region generators keep writing the legacy name; a whole-word, case-sensitive rename (not after a
  `.`, so `pObj.OBJ` / `LSource` are safe) maps it to the target name;
* fresh units (`GenerateNew*Object`): target = the v2 name (`pObj`, `pSource`, `pDest`), unless the
  table has a column of that name (a parameter would hide the property), then the legacy name;
* `UpdateRegions`: target = the name the unit's own method header declares (`Tmc<T>.Assign(<n>:
  TPersistent)`, `.AssignTo(<n>: TPersistent)`, `TDataService_<T>_*.<m>(const <n>: Imc<T>)`),
  the legacy name when the text has no such header. Old units stay byte-identical (the golden runner
  proves it), regenerated v2 units stay identical too.

Names used only outside regions (`ThreadStorage` constructor parameter, `IValue`) are renamed in the
template text directly.

## Slices

* **S1 (this lane)** -- param-name-prefix (29) and review-marker-unused (3): the rename mechanism
  above; the inline-unit marker dropped (plain uses line). Acceptance: 0 for both rules on the
  fixture, the other rules unchanged, the golden / run batteries green.
* **S2** -- field-name-prefix (6): `QRYLoad` -> `FQryLoad`, `QRYSave` -> `FQrySave`,
  `CmdNextID` -> `FCmdNextID`, same mechanism (target from the class's field declaration).
* **S3** -- template bodies: ifthen-to-if-expression (5), too-many-exit-points (3, one
  validation routine returning the message), dataset-open-without-close (2, Close in finally),
  magic-literal (1, named const), locale-sensitive-conversion (1, `TFormatSettings.Invariant`).
* **S4** -- structure: duplicate-code (6) and high-response (1): shared Load / Save scaffolding
  moves to a generic base class in the ORM3 runtime (QUESTIONS Q2).
* **S5** -- money-as-float (3): type mapping (QUESTIONS Q3).
* **S6** -- update-orm owns the uses clause of an existing unit (the 1798 ORM3 findings,
  QUESTIONS Q4).
* **S7** -- harness: per-table GUIDs in the fixture, a DI-registration stub so unit-used-by-no-unit
  sees a user; the run battery then asserts std = 0 for EVERY rule (today it checks 8).
* **S8** -- acceptance on a real repository: gen-orm of every ORM3 table into a scratch copy,
  index + lint (needs the repository / dev DB; owner or a lane with the connection).

No slice changes extraction: DRAGLINT_EXTRACTOR_VERSION stays.

## S1 result (lane v158 ORMGEN)

Fixture, std set, generated units: 66 -> 34 (param-name-prefix 29 -> 0, review-marker-unused 3 -> 0;
every other rule unchanged). OrmGenTests 193/0 (N1..N10 new, watched red first: 7 fail); run battery
13/0 with the new `named\` form (pre-v2 names, re-stamped) as the upgrade-orm-headers target.

## S4 / S5 / S6 result (lane v159 ORMGEN2, owner answers Q158-ORM-2/3/4)

* **S4** -- `DRagLint.FieldRepo.OrmBase`: the generator writes `uMicServerDataService`
  (`TMicServerDataService<I: IMicObject>`: Ready / Load / Save / NextID / CheckKeys, transactions, logging) and
  `uMicClientDataService` (`TMicClientDataService<I>`: Send / Load / Save / DeleteByKey / RequestNextID).
  A fresh service unit is a thin descendant whose overrides are regions: _SERVER 8A, 9A, **8K** (key check +
  key params), 8 (row copy only), **9K** (generator keys + key check), 9 (column params only); _CLIENT CL-LOAD
  (KeyError body), CL-KEY, CL-NEXTID (`RequestNextID`), CL-DEL (fills `Missing`). update-orm recognises a thin
  unit by its base class and writes the thin region forms with the v2 field names; a pre-1.59 (fat) unit keeps
  the full forms (`TOrmGenerator.FatServices` writes that shape for tests). ORM3 COMMON receives the two base
  units as written by `repo gen-dataservice` (stubs it relies on: IMicObject.Modified / Reader / Writer,
  IDataService / IDataService<I>, IThreadStorage, IABZLoggingSys, TLogContext.ForDB, TPipeClientConnection,
  Pipes.Protocol, EUndefinedKeyValue, MStreams.NewName / TABZMemoryStream).
  high-response: `TmcX` has two accessors per column behind the Imc interface properties -- no base class can
  take them -- so the generator estimates the response set as the rule counts it and writes a hashed
  `dl:ok high-response@<hash>` on the declaration when it passes 50.
* **S5** -- rule side: `money-as-float` skips declarations inside a `DB-RAD` region (the type is the
  repository's VAR_TYPE, update-orm rewrites the line; owner: these columns are statistics, not money). Fixture
  `tests\lint\money-as-float-dbrad`.
* **S6** -- `DRagLint.FieldRepo.OrmUses`: uses clauses computed from the symbols a unit names (identifiers not
  declared in it, plus member-syntax needs such as the string helper of `.Trim`); the index
  (`--db` / `--library-db` -> `TOrmUnitResolver`) says where a symbol is declared, the generator's table
  answers when the index does not know it or is ambiguous. With the index, update-orm refreshes the clauses of an
  existing unit: removes TableTools boilerplate nothing names, adds needed units, keeps every other unit and
  System.SysUtils.
* Fixture, acceptance set (default + magic-literal, multiple-statements-per-line, commented-out-code): 11 -> 0,
  base units included; the run battery has no open slice left.

## S7 result (lane v158 ORMGEN, a8024a5c3; recorded by v160 ORMGEN3)

Per-table fixture GUIDs (`NextFixtureGuid`), the DI-registration stub `tests\fieldrepo\ormgen\uFixtureRegistry.pas`,
and `run_fieldrepo_ormgen_run.ps1` asserts std = 0 for EVERY rule on the generated units (no open-slice list left),
with a positive control (`LintBad.pas`) per controlled rule. The slice was done in 1.58; only this section was missing.

## v160 ORMGEN3 result (items 7, 8, 9)

* **Item 7 (REV-159 S7, owner Q160-8 A)** -- `PlanGenDataService` plans `uMicServerDataService` / `uMicClientDataService`
  only when the unit is absent from its target folder, from every search folder (`repo gen-dataservice --code-dir`) and
  from the index (`--db` / `--library-db` place `TMicServerDataService` / `TMicClientDataService` in a unit). A kept unit
  prints `skipped <unit>.PAS: base unit already present (<file> | the index), not planned`.
* **Item 9** -- `OrmPickUnit` (OrmUses) weighs the index rows `IndexUnitResolver` reads: unit-level declarations win, a
  compiler intrinsic is `System`, then unscoped enum values. `Integer` no longer resolves to a dxRichEdit enum value.
* **S8 acceptance, part 1 (compile)** -- `repo gen-orm` + `gen-dataservice` of every table of a MICRONITEV6A repository
  copy (140 tables, 562 units, DI units excluded as in the fixture) compile with the ORM3 runtime stubs: 0 errors,
  0 hints / warnings, after four generator fixes the run found (region 3 defaults: a context variable 'NOW' / CURRENT_*
  is a server-side default -> no client value; a trailing domain comment `/* D_... */` is dropped; a quoted number on a
  numeric column is the number, a quoted char `Ord('A')`, a hex literal `x'00'` is `$00`; a class column takes no
  literal) and one uses fix (string-helper members `.Replace` / `.ToUpper` / ... need System.SysUtils).
  On the ORM3 FIB$ repository (137 tables) a FRESH unit set cannot compile where ORM3 declares hand-written types
  outside the regions (iFOLDERS `TLotStatusCode`): those tables are accepted through update-orm (the golden), not gen-orm.
* **Golden** -- `run_fieldrepo_ormgen_golden.ps1 -RequireForm` on the ORM3 FIB$ repository: PASS, 521 / 528 same
  ignoring blanks and case (deliberate regions), 7 known drift, 0 outside-region changes.
* **Marker on the attribute line** -- the high-response finding starts on the `[ComponentPlatformsAttribute]` line and the
  lint hashes that one line (`HashWindow` widens only a lone keyword), so all 29 MICRONITEV6A markers carry `@3c46` and none
  goes stale when its class is edited. The marker reason now says so; widening the hash for an attribute anchor is a
  lint-side change (corpus-wide re-hash) for the owner of DRagLint.Lint.ReviewMarker.
* **S8 part 2 (index + lint)** -- DONE (v165 ORMGEN5, 2026-12-03). `repo gen-orm` + `gen-dataservice` of every table of the
  Micronite repository copy (292 object units + 296 SERVER / CLIENT / DI units, 598 unique units with the 14 runtime stubs;
  engine built from lane/v165-ormt-a3, so ORMT-A1/A2/A3 are in) indexed (599 files, 0 parse errors) and `lint-all` with
  `magic-literal, multiple-statements-per-line, commented-out-code` + the ORMGEN S7 acceptance set: the three extra rules
  fire 0 times (positive control: LintBad.pas fires magic-literal on the same engine); no generator or template change was needed.
  Remaining default-rule findings are not in the three-rule scope: unit-used-by-no-unit (no DI user in the stub project),
  cyclomatic / cognitive complexity and duplicate-code on the large SERVER / CLIENT units, and unused-unit-in-uses MSCTYPES on
  8 i-units (the stub MSCTYPES lacks the real enum, e.g. TTktVerd, so the reference does not resolve: a stub gap, not a generator one).