# Four PRO-GAPS rules: suffixes, inline types, bitwise not, cast before Free (RC-P, 1.67)

Four rules that other Delphi analysers (SonarDelphi, nrodear StaticCodeAnalyser) report and drag-lint did not.
None has a fix. Every 1.67 rule ships OFF: turn one on with `--enable <id>` or `"enabled": ["<id>"]` in the lint config.

```
drag-lint lint <unit.pas> --enable <id> --rule <id>
drag-lint lint-all --db <project.sqlite> --enable <id> --rule <id>
```

| rule | category | severity | default | fix |
|---|---|---|---|---|
| `type-name-suffix` | naming | info | OFF | no (a rename) |
| `inline-declaration-explicit-type` | structure | hint | OFF | no |
| `explicit-bitwise-not` | bug-patterns | hint | OFF | no |
| `cast-before-free` | bug-patterns | hint | OFF | no |

## type-name-suffix

```pascal
TMark = class(TCustomAttribute)              // reported: attribute class without the Attribute suffix
TMarkAttribute = class(TCustomAttribute)     // fine: written [Mark] in an attribute list
TStrX = record helper for string             // reported: helper without the Helper suffix
TStringXHelper = record helper for string    // fine
```

An attribute class is a class whose FIRST (direct) parent's name ends in `Attribute` (plain or unit-qualified, e.g.
`System.TCustomAttribute`). A deeper descendant through a differently named base is not seen (the rule reads the source
only). A second parent (an interface), a metaclass (`class of TCustomAttribute`), a generic list of attributes and a
forward declaration are not attribute classes. Both suffix tests ignore case. The `T` prefix stays with
`type-name-prefix`.

## inline-declaration-explicit-type

```pascal
var W := 5;                       // reported
for var I := 0 to 3 do ...        // reported
for var S in List do ...          // reported
const C = 7;                      // reported (inline const)
var W: Integer := 5;              // fine
var L := TStringList.Create;      // fine: the constructor call names the type on the same line
```

A style policy: type inference is legitimate Delphi, so the rule is for code bases that want every inline declaration
typed. An initializer that is a constructor call (`TFoo.Create`, `TList<Integer>.Create`, `TFoo.CreateNamed(..)`) is
exempt.

## explicit-bitwise-not

```pascal
const MASK = not $0F;             // reported: evaluated in the literal's own type
W := W and not 3;                 // reported
W := W and not Word(3);           // fine: the width is written
if not Ready then ...             // fine: Boolean not
```

`not <number literal>` is evaluated in the literal's own integer type, which need not be the type the result meets
(`X and not $80000000` on an Int64 clears the upper 32 bits too). A typed operand (`not Byte($0F)`), a named constant
(`not MASK`) and every Boolean `not` stay silent. Not a compiler mirror: dcc warns (W1012) only when the result
overflows a narrower target.

## cast-before-free

```pascal
if Obj is TFoo then TFoo(Obj).Free;   // reported
(Obj as TFoo).Free;                   // reported: as raises EInvalidCast BEFORE freeing -- the object leaks
Obj.Free;                             // fine
GetFoo(Obj).Free;                     // fine: a call result, not a cast
TFoo(Obj).Run;                        // fine: any other method
TFoo(P).Free;                         // fine: P is a Pointer -- the cast is what makes .Free compile
TObject(List[I]).Free;                // fine: a TList item is a Pointer
TFoo(Node.Data).Free;                 // fine: not a declared variable
FreeAndNil(TFoo(Obj));                // reported since 2.7: the same cast
```

`Free` is TObject's own method and `Destroy` is virtual, so a cast in front of them adds nothing -- but only when the
operand already IS an object reference. The hard-cast form therefore reports only a variable, parameter or field whose
declared type is a class-like `T...` type; a field's type is known only with an index (`lint-all`, `lint --db`), so a
plain `lint` without one stays silent on it. A one-argument call counts as a cast when its callee looks like a type
name (`T` + an upper-case letter): `TryGet(X).Free` does not, and neither do lower-case vendor prefixes such as
`TcxGrid(X)` (a known miss). The `as` form reports any operand except one declared as an interface (`I...`).

## Overlap

Proven by the regression tests (every shipped id enabled): `type-name-prefix` stays silent on the
`type-name-suffix` lines; `redundant-cast`, `unsafe-typecast-without-is` and `upcast-then-downcast` stay silent on the
`cast-before-free` lines (also in `lint-all` with an index).