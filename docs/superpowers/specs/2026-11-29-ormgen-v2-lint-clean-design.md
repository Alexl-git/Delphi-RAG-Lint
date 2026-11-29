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
