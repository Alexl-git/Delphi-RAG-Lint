# extract-method

Pulls a run of statements out of a routine into a new method. Reach for it
when refactoring a long routine and you want the mechanical extraction done
for you rather than by hand.

## Running it from the CLI

```
drag-lint extract-method --in <F> --from-line <L1> --to-line <L2> --name <N> [--json|--apply|--no-backup]
```

`--in` is the source file; `--from-line`/`--to-line` bound the statement
run to extract; `--name` is the new method's name. The usage line lists
`--apply` as a flag; whether omitting it produces a dry run is not
documented in the help text for this verb.

## Reaching it in the IDE
In the IDE choose drag-lint > Refactor > Extract Method (selection)... (Ctrl+Alt+M) with a
selection in the editor. The keyboard binding calls `InvokeExtractMethod`
(DragLint.Plugin.Keyboard.pas), the same routine behind the menu item.

## What it needs

No index required -- the usage line has no `--db` flag; `extract-method`
operates directly on the given file's line range.

## Example

Illustrative:

```
drag-lint extract-method --in C:\Projects\MyApp\Unit1.pas --from-line 120 --to-line 135 --name ValidateInput --apply
```

This would pull lines 120-135 of `Unit1.pas` into a new method named
`ValidateInput`.

## In the IDE (2.1)

Select the statements, then `drag-lint > Refactor > Extract Method (selection)...` (Ctrl+Alt+M). The dialog is the shared
refactoring dialog: it names the selection (file and lines), asks for the `Method name` and offers the backup box. **Preview**
runs `extract-method ... --preview-json` and shows the unit's change hunks (the new method and the call that replaces the
selected lines); **Apply** runs the preview's own `--apply` line and the editor reloads the file from disk. Editing the name
after Preview disables Apply until the next Preview.

## Compile gate (opt-in) and Cancel

With `--apply --project <X.dproj>` the edit goes through the compile gate: the project is built first (a project that
does not build is refused, nothing written), the file is written under a `.BCK` backup, the project is built again, and a
compile error rolls the write back. `--platform`, `--rsvars` and `--build-timeout <s>` shape the build as for `unwith`.
Without `--project` the verb writes as it always did, with no build. A refusal prints `REFUSED (<kind>): ...` on stderr
and exits 1.
