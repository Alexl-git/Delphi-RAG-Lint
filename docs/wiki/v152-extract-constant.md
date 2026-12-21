# Extract constant (manual fix for magic literals)

drag-lint turns one literal into a named constant and replaces every occurrence of that literal in the unit, like MMX's Extract Constant. It is the fix of `magic-literal`, `large-magic-number` and `case-magic-numbers`, and of the on-demand rule `extract-constant`, which reaches any number or string literal (no other rule flags strings).

## From the command line

```
drag-lint lint --in <F.pas> --db <db> --enable extract-constant --fix --fix-rule extract-constant --fix-line <n> --col <c> --name <ident> [--apply] [--project <X.dproj>]
drag-lint lint --in <F.pas> --db <db> --enable magic-literal --fix --fix-rule magic-literal --fix-line <n> [--name <ident>] [--apply]
```

* `--fix-line` picks the line, `--col` the literal when the line holds several (1-based, any column inside the literal).
* `--name` is the constant's name. Without it the plan proposes one and shows it: `c` + the assigned or compared identifier + the value for numbers (`cCount5000`), `s` + the first three words for strings (`sHelloBigWorld`). A name already used in the unit is refused, and nothing is written.
* Without `--apply` nothing is written; the preview shows the inserted `const` block and every replaced position.
* With `--project <X.dproj>` the write goes through the compile gate: the project is built before and after, and a result that does not compile is rolled back.

The report goes to stderr:

```
extract-constant: name cMaxCount = 5000 (given), placed in the implementation section; 2 occurrence(s) replaced, 3 left (positions as before the edit)
extract-constant:   left GfUnit.pas:14:12 -- inside a const declaration
extract-constant:   left GfUnit.pas:31:11 -- a different type context: Double (the extracted literal is Integer)
```

## What is replaced and what is left

* The constant goes into a new `const` block right after the uses clause of the `implementation` section when every replaced occurrence is there, else of the `interface` section.
* Every occurrence of the same literal token is replaced (numbers compare case-insensitively, strings exactly), except: inside another `const` / `resourcestring` declaration, an attribute, a uses clause, a label, a composite string such as `'a'#13`, and a context of a different declared type. The type context is the declared type of the identifier the literal is assigned to, compared with, or the `case` selector: `Ratio:= 5000` with `Ratio: Double` is left when the extracted `5000` was assigned to an `Integer`. An unknown type never counts as different.
* The fix is risky (the same value can mean two things) and manual only: a batch `lint --fix` without `--fix-rule` never applies it and says so. `rules --json` shows `fix_manual_only: true` for the four rule ids.

## RAD Studio

Put the caret on a number or string literal, then choose Extract Constant (literal at cursor)... from the Refactor submenu of the drag-lint main menu (drag-lint > Refactor) or from the drag-lint submenu of the editor's right-click menu. The unit is saved after asking, the engine computes the plan, and the shared refactor dialog opens with the proposed name in its one field. Preview lists every replaced occurrence as a hunk (3 occurrences, 3 hunks) before anything is written; Apply runs exactly that previewed command (`--name <ident> --apply`) and reloads the editor. Editing the name makes the preview stale: Apply stays disabled until you preview again. A target with unsaved edits is refused. Close writes nothing.
