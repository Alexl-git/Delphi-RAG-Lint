# Command Search (planned, 2.1)

One search box that finds every drag-lint command: the IDE menu items and the CLI verbs. Use it when you know what
you want to do but not which menu or verb does it.

Status: planned. Slice 1 (the shared matcher and the command catalogue) is in the engine source; the boxes in the IDE
(`drag-lint > Find Command...`) and in the DL Console come in the next slices.

## How it matches

Case-insensitive, against the command's name (the menu leaf, or the verb words); when the name does not match, against
the full menu path, ranked lower. Best match first:

| you type | finds | why |
|---|---|---|
| `rename symbol` | Rename Symbol... | exact |
| `ren` | Rename Symbol..., rename | starts with |
| `sym` | Rename Symbol... | a word starts with it |
| `name` | Rename Symbol... | contains it |
| `rs`, `qfc` | Rename Symbol..., query find-callers | initials of the words, in order |
| `*r*s*`, `r*s`, `f?nd` | Rename Symbol..., query find-callers | wildcard: `*` any run, `?` one character |

## Groups as a tree

When what you type matches a GROUP -- a feature group such as "Refactoring and code generation", or a menu such as
`drag-lint > Refactor` -- the result also shows that group with ALL of its commands below it. Type `refactoring` and
every refactoring command is listed, even the ones whose names do not contain the word.

## Where the list comes from

`console-commands.json`, written by `featuregen build --all` from the feature registry and installed beside
`drag-lint.exe`. Its `menus[]` array holds every IDE menu item with its full path; `verbs[]` holds every CLI command.
The IDE and the DL Console read the same file, so both find the same commands.

## In the DL Console

The box at the top of the DL Console filters as you type: a word, initials (qfc), a wildcard (*re*sy*) or a group name. A group hit shows all its commands as a tree. Enter (or a double click) picks the command exactly as a click in the command list does; Down moves into the results, Esc clears the box. Ctrl+K or Ctrl+F puts the cursor in the box. IDE menu items found there are marked IDE only.

Design: `docs\superpowers\specs\2026-12-21-command-search-design.md`.
