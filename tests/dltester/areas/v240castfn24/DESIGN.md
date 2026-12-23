# CASTFN24 -- unsafe-typecast-without-is silent on TButton(Sender) with a store + library

Lane CASTFN24 (PLAN-240 wave 0-D), base v2.3.0 1cf002f6a. Engine measured: `_engine23` copy (drag-lint.exe hash =
deployed dll-win64 2.3.0), scratch DBs only, library = copy of `_dbs\library-Win32-D13.sqlite`.

## Verdict: failing stage

**Stage: the store path's cast-TARGET typing in `DRagLint.Lint.RefTypeRules` (lint rule unit; not QueryRules, not
CallResolver, not extraction).** The fixture was not the problem; the existing `tests\lint` fixture only ever ran the
no-DB AST path.

Chain for `TButton(Sender)` with `--db` + `--library-db`:

1. `TRefTypeScan.CheckCast` -> `CastParts` -> `CastTarget` -> `WrittenType(entity)`.
2. No ref fact with a project symbol id for `TButton` -> `FactsOfName('TButton')`: project store miss ->
   `LibraryFacts('TButton')`.
3. `LibraryFacts` = `MergeSymbols(FLib, FLib.FindSymbolsByExactName('TButton'))`: the Win32 platform library holds
   **four** `TButton` classes -- `Vcl.StdCtrls`, `FMX.StdCtrls`, `Winapi.Microsoft.UI.Xaml.ControlsRT`,
   `Winapi.UI.Xaml.ControlsRT` -> `Homonym := True` (closure intersected).
4. `CheckCast` (RefTypeRules.pas:1466) `if (not Outer.IsClass) or Outer.Homonym then Exit;` -> `CheckUnsafeCast` never runs.

The unit's uses clause (`Vcl.StdCtrls`) -- and for `Vcl.StdCtrls.TButton(Sender)` the written qualifier, which
`WrittenType` drops (it keeps only `rhs`) -- names the one class Delphi binds; nothing consults it.

### Evidence (scratch runs, engine 2.3.0)

| run | result |
|---|---|
| no DB (`lint <file>`), old fixture | 12 + 15 fire (AST path, name heuristic) |
| `--db`, no library | 0 (AST path defers when the index knows the operand's type; store path: `TObject` unknown -> declines). lint-all names the rule DEGRADED; `lint <file>` prints no such note |
| `--db --library-db`, CASTCRACK23 fixture | 14 TPlain fires, 12/13 crackers silent -> **CASTCRACK23's code is correct**; INT23F's "TPlain silent with --db" was a no-library run |
| `--db --library-db`, probe | `TCheckListBox(Sender)` (1 library class) and `TStaticText(Sender)` (1) FIRE; `TButton(Sender)` (4) and `Vcl.StdCtrls.TButton(Sender)` SILENT |

Library counts: TButton 4, TComboBox 4, TEdit 4 (2 are JVCL example forms in the library DB), TBitBtn 2, TMaskEdit 3.
So most common VCL control names are homonyms -> the rule is blind on exactly the casts it exists for.

## Fix design (W1, after "Delphi back")

In `TRefTypeScan` (RefTypeRules.pas), scope library homonyms by the scanned file's visibility:

1. `ScanFile`: load `FFileUses := ['System'] + GetUnitUsesForFile(FFileId)` (order kept; interface then
   implementation, as stored).
2. New `LibraryFactsVisible(ALeaf, AQualifier)`: rows := library type rows named ALeaf (TYPE_KINDS).
   If > 1 row: the unit of a row = `QualifiedName` minus `'.' + Name` (top-level types only; a nested type keeps
   today's merge).
   * AQualifier given (`Vcl.StdCtrls.TButton`): keep rows whose unit = AQualifier.
   * else keep rows whose unit is in FFileUses; Delphi binds the one in the unit listed LAST -> keep that unit's rows.
   * kept rows from ONE unit -> `MergeSymbols` of those rows with `Homonym` cleared (one unit = forward + full
     declaration, e.g. System.TObject has 2 rows); none kept -> today's merged facts (unchanged behaviour).
3. `WrittenType`: for `NODE_DOT` / `NODE_TYPEREF_DOT` pass the lhs text as AQualifier.
4. Caches: `FByName` is per scan across files; key the visible result by `<chosen unit>|<leaf>` (new dictionary),
   leave `FLibName` (merged, leaf-keyed) as is.

X column: **n** (lint rule only; no extraction, no resolver surface, no re-pin). The plan's guess "QueryRules cast
routine OR CallResolver cast typing" is neither.

### Open decision (W1 measures, controller rules)

The same `FactsOfName` feeds is-always-true, is-never-true, upcast-then-downcast, redundant-cast, argument-narrows
(every Homonym check at RefTypeRules.pas:1296/1317/1344/1363/1466). Option A (default): scope homonyms for all of
them -- more true findings on VCL names in ON-by-default rules. Option B: scope only the cast target of
unsafe-typecast-without-is. W1: run both rule sets on the ORM3 CLIENT/SERVER/COMMON copies before/after, per-rule
delta, 20-sample judged; B if any ON rule gains > 50 findings with < 90 % TP.

## Tests (RED sources written in wave 0)

Area `v240castfn24`, `DLT.V240castfn24.HomonymCast.pas` (registered in DLTester1.dpr + .dproj search path).
Two inline fixture units indexed with the platform library; lint-all and `lint <file>`, `--rule unsafe-typecast-without-is`.

| marker | line | base 2.3.0 (measured on Win32 lib) | after fix |
|---|---|---|---|
| C1 `TButton(Sender)` | CastFnU 18 | silent (RED) | fire |
| C2 `Vcl.StdCtrls.TButton(Sender)` | CastFnU 19 | silent (RED) | fire |
| C3 `if Sender is TButton then TButton(Sender)` (own unit: guards are file-scoped) | CastFnG 15 | silent | silent |
| C4 `TCheckListBox(Sender)` (one library class) | CastFnU 20 | fire (positive control) | fire |
| C5 own-unit `TFnAccess` cracker | CastFnU 21 | silent | silent |
| C6 local `TFnPlain` | CastFnU 22 | fire | fire |

Test count: 10 MarkerVerdict cases + LintAllIsNotEmpty = **11** (non-zero check after the build); RED expected on
exactly 4 (C1/C2 x 2 scopes), the other 7 green on base.
The area uses the Win64 library by default (DLTESTER_LIBRARY_DB overrides); the W0 measurement used the Win32 copy --
W1 confirms the 4 RED on Win64 before the fix (the four TButton units exist on both platforms).

W1 adds, per the option ruled: sibling-rule cases (e.g. `TButton(B)` with `B: TButton` for redundant-cast under A),
a uses-order case (`uses FMX.StdCtrls, Vcl.StdCtrls` binds VCL), and the ORM3 count table.

## W1 outcome (2026-12-23, RAD Studio 13.2)

Owner ruling A (PLAN-240-FP.md section 7): per-site scope resolution for every rule sharing FactsOfName, timed.
Implemented as designed in RefTypeRules (FactsOfName -> VisibleFacts / VisibleUnit / LoadFileScope), plus: a uses
entry that matches two units only by its unit-scope tail (StdCtrls -> Vcl. and FMX.) declines (the index holds no
unit scope names); a project homonym also tries the file's own unit first; forward + full declaration in one unit keep
the row with the longer closure.

| check | result |
|---|---|
| area v240castfn24 (12 tests, C7 = is-always-true sibling case added) | base RED 5 (C1, C2 x 2 scopes, C7) -> GREEN 12/12 |
| ref-type rule areas (24 categories, 5914 tests) | 5884 pass, 2 fail unrelated (YADF ReviewMarker mirror, VSCode private engine version), 28 skip |
| ORM3 copies, 10 RefTypeRules rules, Win64 library | COMMON 417 = 417, SERVER 13513 = 13513, CLIENT per rule identical (0 lost, 0 gained) |
| lint-all time old / new | COMMON 12.8 / 12.8 s (3 pairs), SERVER 374.7 / 351.9 s: no slowdown |
