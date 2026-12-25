# How an example file is written

One file per rule: `docs\examples\rules\<rule-id>.md`. It is the only copy written by hand. `featuregen build --all` makes
from it the README of this folder, the wiki pages `Rule-Examples*`, the website pages `rule-examples\` and
`rules\rule-examples.jsonl`, which `drag-lint explain <rule-id>` reads. The test area `v280examples28` proves each pair.

    ---
    rule: double-free
    units: System.SysUtils, System.Classes
    ---

    # double-free

    Why it matters, in one or two sentences: what goes wrong, and when you notice it.

    ## Wrong

    (one or more code blocks: pascal, dfm, sql, ini or text)

    ## Right

    (the same task, written well)

    ## Delphi 5

    (only when the right version needs another form in old versions: a sentence, or code)

## Header lines

| Line | Meaning |
|---|---|
| `rule: <id>` | the rule id, the same as the file name; required |
| `units: A, B` | the units the code uses |
| `also: <id>, <id>` | other rules that rightly report the wrong version too; each must report it |
| `scope: project` | the rule needs an index: the example is indexed as a project and checked with `lint-all` |
| `no-compile: <why>` | neither version compiles here, for example because it needs a third-party library |
| `wrong-no-compile: <why>` | only the wrong version does not compile, for example because newer compilers refuse it |

## The code

* About 15 lines. Realistic, with neutral names; no code from other projects.
* The wrong version is what people really write. The right version is what a good Delphi developer would write, not the
  shortest text that keeps the rule quiet.
* Valid for Delphi 13. 7-bit ASCII.
* Write declarations first, then routines. The test puts a unit around the code: the declarations and the headings of the
  routines go to its interface section, the routines to its implementation section. A block that starts with `unit`,
  `program`, `library` or `package` is used as it is.

## What the test checks

* Its rule reports the wrong version. With the default rules switched on, no other rule does, except those in `also`.
* No rule reports the right version.
* Both versions compile with the 64-bit compiler; the right one without a hint or a warning.
* Every rule of `drag-lint rules` has a file here or a line in `missing.txt`. That list only gets shorter: a new rule comes
  with its example.

Run it: `tests\battery.bat run --include v280examples28`. A rule that stays silent on its obvious wrong example is a defect
of the rule. Report it; do not bend the example until it fires.