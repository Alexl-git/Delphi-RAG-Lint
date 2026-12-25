# doc-coverage

Answers "how much of the public surface is documented?" per unit and in total, and stops a build that adds public declarations
without a doc comment. It reads the index and writes nothing but the baseline you ask for.

```
drag-lint doc-coverage (--db <file.sqlite> | --project <x.dproj>) [--unit <name>] [--under <pct>] [--missing] [--baseline <file.json>] [--write-baseline <file.json>] [--changed-since <rev>] [--fail-under <pct>] [--json]
```

## What is counted

The public declarations of the interface sections: types, methods, properties, routines and constants the rule `missing-doc` asks a
comment for, in the project's own code as `lint-all` sees it (the `ownRoots` of the project, else its folder; a note says how many are outside). So the number and the rule cannot disagree. Not asked for: an override, the getter or setter of a property, a test
method that its attribute names, an event handler of a form. One of these that has a comment counts as documented.

Each declaration is in one of three states:

| State | Meaning |
|---|---|
| documented | a person wrote something in the comment, or the comment says `<inheritdoc/>` |
| generated text only | the comment holds only what `document` writes (callers, types, exceptions), or its untouched template |
| no comment | nothing stands above the declaration |

Only the first counts as documentation. The second is shown on its own, because facts from the index do not say what a routine is for.

## What it prints

One line per unit (documented, all, percent) and the total last. `--under 50` lists only the units under 50 %; the total stays the
total of the project. `--unit <name>` counts one unit. `--missing` lists every declaration without documentation with file and line.

## A gate for new code

A project with old undocumented code cannot ask for 100 %. Two ways to stop only what is new:

- **Baseline.** `--write-baseline docs\undocumented.json` writes the names that have no documentation today; keep the file in version
  control. `--baseline docs\undocumented.json` then exits 1 and lists every declaration without documentation that is not in the file.
  The file counts overloads: a second undocumented overload of a name in the file is new. A renamed declaration is new too. Write the
  file again when old code got its documentation, so the debt can only shrink.
- **Revision.** `--changed-since main` exits 1 when a declaration on a line that changed since that git or hg revision has no
  documentation. No file to keep; but a changed parameter list makes an old declaration count as changed, which is the moment to
  document it.

With both, a declaration must be new by both. `--fail-under <pct>` fails when the total is under the limit; at the limit it passes.

The line numbers are those of the index: run `drag-lint index` before the gate. When files changed after they were indexed, a note
says how many.

## JSON

`documented`, `generated_only`, `none`, `total`, `percent`, `units[{unit, ...}]`, `files_outside_own_roots`, `stale_files`; `missing[]` with `--missing`;
`new_undocumented[]` with a baseline or a revision; `outside_working_copy` with a revision; `passed` when a gate was asked for. An item is
`{name, kind, file, line, doc}`.

Exit 0 = written, gate passed; 1 = gate failed; 2 = usage, no index, no baseline, unknown revision; 3 = unknown flag.

See also [doc-cref](doc-cref) for references in comments that lead nowhere, and [document](document) for the generated part.
