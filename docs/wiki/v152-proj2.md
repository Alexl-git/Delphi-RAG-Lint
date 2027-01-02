# unit-used-by-no-unit, and unit-not-in-dpr outside the project roots (1.52)

Two project-wide answers that `lint-all` gives from the project index.

## unit-used-by-no-unit

**Default:** ON. **Severity:** warning. **Category:** project-wide. **Where:** `lint-all` only
(it needs the whole project).

A unit fires when ALL of these hold:

1. the program file (`.dpr`) lists it in its `uses` clause;
2. no other indexed unit has it in a `uses` clause;
3. the code of no program in the index names one of its symbols (`Application.CreateForm(TMainForm, MainForm)`,
   `UnitX.Run`, an `exports` entry all count as a name);
4. it is not a self-registering unit -- see the exemptions.

The finding sits on the unit's `unit` line. It means: the unit is compiled in, but nothing can reach
it. Remove it from the project, or wire it in.

### Exemptions

| Unit | Result |
|---|---|
| Has an `initialization` section | silent: it registers itself; since 2.8 also when an `{$IFDEF}` leaves the section out of this build |
| A form whose `initialization` does more than `RegisterClass`, for example makes the factory of a property page | silent (2.8) |
| Registers a class in a DI container itself (`GlobalContainer.RegisterType<T>...`) | silent |
| A form (an indexed sibling `.dfm` / `.fmx`) that the program code creates | silent |
| A form whose class another unit names in a string (`FindClass('TNamedForm')`) | silent: opened by name |
| A form whose name or class stands in a property of another form of the program (`FormName = 'frmOrders'`, an item of `Forms.Strings`), for example of a page control that loads forms | silent (2.20); a caption, text or hint does not count |
| A unit that the code of another program in the index names (a service and its application) | silent (2.20) |
| A form with only an `initialization` section (`RegisterClass(TMyForm)`) that nothing opens | **fires**: a form is exempt only when something opens it |
| A `.dpk` member | never a candidate: a package lists its members by design |

To keep one on purpose, add a reviewed marker:
`drag-lint allow <unit.pas> --fix-line <L> --fix-rule unit-used-by-no-unit --apply`, then write the reason in the marker.

### Example

```
C:\App\UDeadUnit.pas:1:1  [warning] unit-used-by-no-unit: Unit "UDeadUnit" is listed only by App.dpr:
no other unit uses it, the program code never names it, and it does not register itself ...
```

## unit-not-in-dpr: closure units outside the project roots (O05)

`lint-all --project` walks only the files under the project's own roots, and drops findings on files
outside them. A unit that a project unit uses, found through the search path in a shared folder
OUTSIDE those roots, and listed in neither the `.dpr` nor the `.dproj`, was therefore never reported
(the `index` run named it; `lint-all` did not). It is now reported with the usual "in NEITHER ...
Add it to both" message, anchored on the program file, and the message ends with the unit's real
path: `Found at <path>, outside the project roots.`

Without `--project` nothing changes: that run already hands the rule every indexed file.

### A unit without a path in the `.dpr` (2.18)

RAD Studio writes a `DCCReference` into the `.dproj` for a unit with `in '...'` only. So `uses ExceptionLog7, MyUnit in 'MyUnit.pas';` with a
`.dproj` that names neither gives one finding, for `MyUnit`. Before, a copy of a library unit beside the project was reported too.

### Library / third-party roots are left out (1.52.2)

The rule covers the WHOLE compile closure -- own roots, shared folders, units reached only
transitively -- minus the library / third-party roots. Those are the same folders
`unit-not-in-library` and `reconcile-project` call "the library":

* the registry library paths of the project's Delphi (`MembershipLibraryRoots`);
* every folder a manifest `Library` section lists in `"include"`.

A closure unit under one of them is the library's, not the project's, and `unit-not-in-dpr` does
not report it, with or without `--project`, in `lint`, `lint-all` and the `index --project`
report alike. A shared folder that is NOT a library root stays a finding (and, outside the own
roots, `unit-not-in-library` names it too: list it in the project, or add its folder to the
library, and both go quiet).

| Unit (fixture) | Where | Result |
|---|---|---|
| `UDeep` | own root, reached only through `UMain -> UMid -> UDeep` | reported |
| `UShared` | `..\shared`, on the search path, not a library folder | reported once, on the `.dpr` |
| `UVendor` | `..\vendor`, listed in the manifest Library `"include"` | **not reported** |

Tested with a positive control (the same run
without the `"include"` reports `UVendor`). The owner confirmed this behaviour (2026-12-04); since 1.67 the test
also pins the other surfaces with a manifest that names the project: `lint-all --db` WITHOUT `--project` (project
inferred from the DB), `lint --project` (the project-level run) and the `index --project` report each name
`UShared` once and never `UVendor`.

### A program without a .dproj (2.9)

A `.dpr` with no `.dproj` beside it (Delphi 7 and older) names no search path and no library, so nothing tells a
shared folder of the project from the source of the VCL. For such a project the rule reports only units in the folder of the
program file or below it. A project with a `.dproj` and a package keep the behaviour above.

## Tests

Tested over the fixture `tests\lint\unit-used-by-no-unit\` (`app\` is the
project root, `shared\` sits outside it). Positive controls: `--disable` of each rule silences it.