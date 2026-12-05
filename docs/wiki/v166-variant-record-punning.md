# variant-record-punning: one branch written, another read (lane R5, 1.66)

A variant record keeps its branches in the same storage. Writing one branch and then reading another reinterprets the
bytes: an `Integer` read over a `Single`, a byte array read over an `Integer`, a `Pointer` read over an `Integer` whose
upper half is stale on Win64. Sometimes that is the point (byte swapping, bit casts); often it is a bug, and it is
always invisible to the compiler. The rule shows every place it happens.

```
drag-lint lint <unit.pas> --db <project.sqlite> --rule variant-record-punning
drag-lint lint-all --db <project.sqlite> --rule variant-record-punning
```

| rule | category | severity | default | needs the index |
|---|---|---|---|---|
| `variant-record-punning` | bug-patterns | warning | OFF | yes (variant_path, 1.63; no re-parse needed on a 1.63+ index) |

Turn it on with `--enable variant-record-punning` or `"enabled": ["variant-record-punning"]` in the lint config.

## What it reports

```pascal
type
  TNum = record
    case Integer of
      0: (I: Integer);
      1: (S: Single);
  end;

function Bits(AValue: Single): Integer;
var
  N: TNum;
begin
  N.S := AValue;
  Result := N.I;   // reported: reads branch 0 after N.S wrote branch 1
end;
```

The finding is on the read. It names the field read, the record, the receiver, the field written and its line.

A read is reported when the write reaches it on SOME path of the routine's control-flow graph with nothing in between
that could put the read's branch back:

* `if C then N.S := 1.5; Result := N.I;` is reported (on the path where `C` holds).
* a read at the top of a loop body after a write at the bottom is reported (the next turn of the loop).
* branches are told apart by their position, not by their tag: fields of one branch never pun each other, a nested
  variant part only puns inside its own branch, and a fixed field or the tag field never takes part.
* an element access `T.B[1]` is a write of its branch on the left side of an assignment and a read anywhere else.
* the receiver can be a local, a parameter, `Result`, a field chain (`FRec`, `Self.FRec`) or the implicit `Self` of a
  method of the record itself.

## What keeps it silent

* the same field, or another field of the same branch;
* a read before the write, or in the other arm of an `if` / `case`, or after an `Exit`, `raise` or a call to a
  `noreturn` routine on the write's path;
* any other write through the receiver in between (`N.I := 2`), a whole use of the variable (`N := M`,
  `FillChar(N, ..)`, `@N`, `N.Clear`), an access inside a `with`;
* a receiver that is not a plain name or chain: `Arr[I].S`, `P^.S`, `PNum(@X).S` are not followed;
* a receiver that is not a local, a parameter or `Result` (a field, a global, `Self`): any call in between, because the
  callee may write the field;
* records declared outside the project (`TMessage`, `LARGE_INTEGER`, `Int64Rec`): their fields are in the library
  index, not the project index.

## Measured (2026-12-04, 1.66 build, DB copies)

| project | variant fields in the index | findings | wrong |
|---|---|---|---|
| ORM3 Micronite2027 | 44 (all in `COMMON\MStreams.pas`) | 2 (MStreams.pas:4148, 4171) | 0 |
| M2022 Micronite | 0 | 0 | 0 |

Every Micronite2027 finding is the deliberate byte-swap idiom of `TABZMemoryStream.Read`
(`t.B[1] := ..; .. A32Bit := t.integer`): punning on purpose, a true finding of the rule's statement. The rule ships OFF
for that reason: punning is often intended, and the rule is a review aid, not an error. The two 16-bit overloads of the
same idiom are not seen: both declare a local `TWordBytes`, the index gives the two types one qualified name and leaves
their member accesses unresolved (a 1.68 extraction row).

## Runner

`tests\autotest\run_v166_R5_variant_punning.ps1` on `tests\fixtures\v166-r5-vrp` (11 lines that must report, a unit of
18 routines that must stay silent, default OFF, lint-all = lint).