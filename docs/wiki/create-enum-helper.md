# create-enum-helper

Generates a Byte-family record helper (ToByte/FromByte/ToInteger/
FromInteger/ToString/FromString) for an enum type. Reach for it when you
have an enum and want the usual conversion helpers without writing them by
hand.

## Running it from the CLI

```
drag-lint create-enum-helper --qname <TEnum> [--apply|--json|--no-backup] [--methods <csv>] [--tostring rtti|case] [--db PATH]
```

`--methods` defaults to all six (tobyte,frombyte,tointeger,frominteger,
tostring,fromstring). `--tostring` defaults to `rtti` (RTTI `GetEnumName`)
or can be `case` (explicit case statement). Idempotent: if a helper for the
enum already exists anywhere in the index, the action reports `exists` and
makes no edit. The usage line lists `--apply` as a flag; whether omitting it
produces a dry run is not documented in the help text for this verb.

A name that enums of two indexed files bear is refused with both paths, exit
code 2, and nothing is written.

Under `{$SCOPEDENUMS ON}` the members are written as `TKind.One`. For an enum of the implementation section the bodies go
below it, above the first routine (2.11).

## Reaching it in the IDE
In the IDE choose drag-lint > Refactor > Enum Record Helper (symbol)... The dialog opens with the enum's qualified name filled in from the caret, a checklist of the six methods (all on) and a ToString style (rtti or case). Preview shows the helper as a diff before anything is written; Apply is enabled only for a preview of the values on screen, and it never saves your editors for you -- if the unit has unsaved changes it asks you to save it first.
It is also offered from the Structure form's right-click menu -- see
[Create helper class](Create-helper-class) for the IDE-side walkthrough. The
feature map's internal call site is `TDragLintStructureForm.NodeIsFixableFinding`
(DragLint.Plugin.StructureForm.pas).

## What it needs

The `--db` flag is optional -- drag-lint auto-resolves the index when
omitted. An index must still exist.

## Example

Illustrative:

```
drag-lint create-enum-helper --qname Unit1.TColorKind --apply --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite
```

This would generate a record helper with all six default methods for
`TColorKind`.

## Compile gate (opt-in) and Cancel

With `--apply --project <X.dproj>` the edit goes through the compile gate: the project is built first (a project that
does not build is refused, nothing written), the file is written under a `.BCK` backup, the project is built again, and a
compile error rolls the write back. `--platform`, `--rsvars` and `--build-timeout <s>` shape the build as for `unwith`.
Without `--project` the verb writes as it always did, with no build. A refusal prints `REFUSED (<kind>): ...` on stderr
and exits 1.
