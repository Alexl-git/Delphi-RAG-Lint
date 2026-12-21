# Interface / object mixing across routines (1.69)

`interface-object-mixing-across-routines` is the first lint rule that reads the 1.69 ALIAS facts (G-57: which class
and interface references of a routine may hold the SAME instance, what happens to that instance, and what each routine
does to its parameters). It is OFF by default and needs a project index built by a 1.69 engine: a lint without `--db`,
or over an older index (no alias tables), reports nothing.

```
drag-lint lint <unit.pas> --db <project.sqlite> --enable interface-object-mixing-across-routines --rule interface-object-mixing-across-routines
drag-lint lint-all --db <project.sqlite> --enable interface-object-mixing-across-routines
```

| rule | category | severity | default | fix | CWE |
|---|---|---|---|---|---|
| `interface-object-mixing-across-routines` | bug-patterns | warning | OFF | no | CWE-416 |

## What it finds

One instance of a reference-counted class (it descends from `TInterfacedObject`) can be held by OBJECT references,
which do not count, and INTERFACE references, which do. Freeing it through the object reference while an interface
reference still counts it leaves the interface pointing at freed memory: the later `_Release` is a use-after-free or a
double free.

```pascal
procedure StoredThenFreed(pH: THolder);
var
  vObj: TWork;            // TWork = class(TInterfacedObject, IWork)
begin
  vObj := TWork.Create;
  pH.Keep(vObj);          // Keep stores it in THolder.FIntf: IWork (counted)
  Kill(vObj);             // reported: Kill frees it; FIntf now points at freed memory
end;

procedure TempThenFreed;
var
  vObj: TWork;
begin
  vObj := TWork.Create;
  Consume(vObj);          // Consume(const pW: IWork): an implicit interface reference
  vObj.Free;              // reported
end;
```

The finding sits on the free site -- the `Free` / `FreeAndNil` call or the call of the routine that frees -- and its
message names the other side (which routine stores it, takes it as an interface parameter, or frees it).

## What it needs to report

- the two references are in one alias set of the routine (a copy `A := B`, `as`, a hard cast or `Supports` joins
  them; two `Create` calls stay two instances);
- the instance is freed through an object reference (own `Free` / `FreeAndNil` / `Destroy`, or a call of a routine
  whose summary says it frees that parameter or `Self`);
- an interface reference counts it (an interface variable in the same set, an assignment to an interface, a callee
  that stores the parameter in an interface field or global, or a callee whose parameter is an interface);
- at least one of the two sides is in ANOTHER routine. When both are in the routine itself, `interface-object-mixing`
  (same-routine slice) is the rule that answers;
- the class is proven reference-counted: the index (with the library index, when given) shows it descends from
  `TInterfacedObject`, and the class does not declare its own `_Release`.

## Silent on purpose

Classes that do not count (`TComponent`, a `TObject` that implements `IInterface` with `_AddRef` returning -1, a
class that declares its own `_Release`), an instance stored only as an object, two different instances, calls whose
target the resolver did not decide with certainty, and library routines without alias facts.

## Precision limits

The alias sets are flow-insensitive (a variable reused for a second instance merges both), one member level deep,
and per routine; callee summaries are depth 0 (what the callee itself does, not its callees -- the depth > 0 stage is
not built yet); an instance shared through a FIELD of Self between two methods is not followed. The rule ships OFF
until its precision is measured on real code.

## Measured (2026-12-13)

Fresh scratch indexes built by a 1.69 engine (`--no-user-defaults`, Win64 library copy): drag-lint itself
(696 files, 58,954 alias slots) and the client of a large client/server app (667 files, 14,036 slots). Both report **0** findings, and both
have **0** candidate alias sets even before the reference-count check (no set has both a free and an interface
reference). Precision is therefore not measured yet: the rule stays OFF until real hits exist to sample.

Re-measured after a later 1.69 fix (recv events kept, Self `escapes`): fresh DL and client copies, still **0** findings.

## Measured again on 2.0 (2026-12-20) -- stays OFF

Copies of four project indexes parsed by the 2.0.0 engine, linted with the Win64 library copy
(`lint-all --db <copy> --library-db <lib copy> --rule interface-object-mixing-across-routines,interface-object-mixing`):

| index | files scanned | alias slots | alias events | findings | TRUE | FALSE |
|---|---|---|---|---|---|---|
| client of a large client/server app | 593 | 42,543 | 62,455 | 0 | 0 | 0 |
| server of the same app | 483 | 38,741 | 67,258 | 0 | 0 | 0 |
| a small IDE expert | 10 | 7,590 | 11,217 | 0 | 0 | 0 |
| drag-lint itself | 759 | 62,249 | 121,956 | 0 | 0 | 0 |

The same-routine slice `interface-object-mixing` also reports 0 on all four. The rule does fire on its fixture
(3 findings), so the silence is the code, not a dead rule. Only 10 candidate alias sets (a free and an interface
reference in one set) exist in the client and server, all in third-party units, and none is a reference-counted
class (for example a `TMemoryStream` merged with an earlier cast of the same variable -- the flow-insensitive limit
above). The default rule is TRUE rate >= 80 % on >= 20 findings; with 0 findings there is no rate, so the rule
stays OFF. Opt in per run with `--rule interface-object-mixing-across-routines`.
