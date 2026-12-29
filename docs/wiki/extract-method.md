# extract-method

Pulls a run of statements out of a routine into a new method. Reach for it
when refactoring a long routine and you want the mechanical extraction done
for you rather than by hand.

## Running it from the CLI

```
drag-lint extract-method --in <F> --from-line <L1> --to-line <L2> --name <N> [--json] [--apply|--no-backup]
```

`--apply --json` writes and answers with one `drag-lint/apply-result/1` document: `applied`, `edits`, `files`, or `applied: false` with the reason in `refused` and exit code 1 or 2 ([JSON output](JSON-Output.md)). Without `--apply`, `--json` lists the edits. (2.12)

`--in` is the source file; `--from-line`/`--to-line` bound the statement
run to extract; `--name` is the new method's name. The usage line lists
`--apply` as a flag; whether omitting it produces a dry run is not
documented in the help text for this verb.

## Reaching it in the IDE
In the IDE choose drag-lint > Refactor > Extract Method (selection)... (Ctrl+Alt+M) with a
selection in the editor. The keyboard binding calls `InvokeExtractMethod`
(DragLint.Plugin.Keyboard.pas), the same routine behind the menu item.

## What it needs

No index required: `extract-method` works on the given file's line range. With `--db <index>` it also knows which unit
declares a type, and refuses a method whose heading would name a type of a unit that only the implementation section uses.

## Example

Illustrative:

```
drag-lint extract-method --in C:\Projects\MyApp\Unit1.pas --from-line 120 --to-line 135 --name ValidateInput --apply
```

This would pull lines 120-135 of `Unit1.pas` into a new method named
`ValidateInput`.

## In the IDE (2.1)

Select the statements, then drag-lint > Refactor > Extract Method (selection)... (Ctrl+Alt+M). The dialog is the shared
refactoring dialog: it names the selection (file and lines), asks for the `Method name` and offers the backup box. **Preview**
runs `extract-method ... --preview-json` and shows the unit's change hunks (the new method and the call that replaces the
selected lines); **Apply** runs the preview's own `--apply` line and the editor reloads the file from disk. Editing the name
after Preview disables Apply until the next Preview.

## Where the new method goes, and what is refused (2.11)

A method stays a method of the same type, whatever its shape: a nested class, a generic class, a record, a helper. The new
declaration goes to the end of the last `private` section, below the types of the class; a type without one gets one. A class
method gives a class method, a `static` one a `static` one. A value that the routine returns stays `Result` in the new function.

Exit code 2, nothing written, with the reason:

| the selection | why |
|---|---|
| has the `begin` or the `end` of the block around it, or half of a statement | it is no list of statements |
| uses a constant, a type or a nested routine that the routine declares for itself | the new routine could not see it |
| declares an inline variable that the lines below use, or uses `var X: T;` of the lines above | the same |
| needs a value whose type has no name (`array[0..1] of Integer`) | a parameter cannot have it |
| reads `Result` before it sets it | the new function has a `Result` of its own |
| stands in a method with type parameters of its own (`procedure Put<T>`) | the new routine would not know `T` |
| has an `inherited` call, or a bare `raise` | it means something else, or nothing, in another routine |
| calls a constructor of the object itself | only a constructor may do that so |
| has an `{$IFDEF}` without its `{$ENDIF}`, or the reverse | one half of the condition would stay behind |
| uses a variable that an include file of the routine (`{$I x.inc}`) names too, or takes in the include file itself | that text would see the variable without the change that moved away; a variable that goes in and comes back is safe |
| stands inside an `{$IFDEF}` | the new routine would stand outside it |
| needs a value of a type that only the implementation section knows | the heading of a method stands in the interface section |
| gives back more than one value | only one result is written |

## Compile gate (opt-in) and Cancel

With `--apply --project <X.dproj>` the edit goes through the compile gate: the project is built first (a project that
does not build is refused, nothing written), the file is written under a `.BCK` backup, the project is built again, and a
compile error rolls the write back. `--platform`, `--rsvars` and `--build-timeout <s>` shape the build as for `unwith`.
Without `--project` the verb writes as it always did, with no build. A refusal prints `REFUSED (<kind>): ...` on stderr
and exits 1.
