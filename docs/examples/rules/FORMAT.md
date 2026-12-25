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
| `no-proof: <why>` | the test cannot check the pair with the rule: it would need 1500 lines, a binary file or a build. Only then |
| `config: <JSON>` | the lint configuration for the example: a rule that is silent without a policy, or a lower limit that keeps the example short |
| `library: yes` | with `scope: project`: the rule needs to know RTL or VCL classes. The test then uses the small stand-in units of `tests\fixtures\v280examples28\library` as the library index; add a class there when one is missing |

## The code

* A block may carry a file name: ` ```text Shapes.inc `. Several units, a form or an include file make one example together;
  a form gets the name of the unit before it, and a form alone gets an empty unit. Such an example is compiled by itself, so its unit names need not be unique.
* With `scope: project` the test writes a program and a project file around the units. An example may bring its own `.dpr`; then the
  units that the `.dpr` names are the members of the project. It may bring its own `.dproj` too.
* A block ` `	ext Repository.txt ` stands for the database. Each line is one row of the field repository:
  `TABLE: COLUMN=value, COLUMN=value`, no comma inside a value. The test builds the repository beside the project.
* About 15 lines. Realistic, with neutral names; no code from other projects.
* The wrong version is what people really write. The right version is what a good Delphi developer would write, not the
  shortest text that keeps the rule quiet.
* Valid for Delphi 13. 7-bit ASCII.
* Write declarations first, then routines. The test puts a unit around the code: the declarations and the headings of the
  routines go to its interface section, the routines to its implementation section. A block that starts with `unit`,
  `program`, `library` or `package` is used as it is.

## A good pair

* One cause. The wrong version has one mistake, the one the rule is about. If other rules report it too, first look for a
  cleaner example; use `also` only when the second report is right as well.
* Realistic. Somebody could have written the wrong version on a busy day. A line that nobody writes teaches nothing.
* The right version does the same task and differs only where it matters, so that a reader can compare the two line by line.
* A rule with several forms shows the most frequent one. The others belong on the wiki page of the rule.
* The text says what goes wrong and when somebody notices it, not what the rule looks for: the title says that already.
* Delphi 5: add the section when the right version uses something newer (generics, `for..in`, `Exit(Value)`, inline
  variables, the if expression, digit separators, TEncoding in a way that matters). Say which version brought it, and what
  to write instead.
* Habits that keep the default rules quiet: parameters start with `A`; text files are read and written with
  `TEncoding.UTF8`; large numbers are named constants; no variables at unit level; a thread body has its own `try..except`.
* An example with `scope: project` knows no RTL types, because the test uses no library index. Declare a small class of
  your own, or write `library: yes` when the rule is about the RTL or VCL class itself.

## What the test checks

* Its rule reports the wrong version. With the default rules switched on, no other rule does, except those in `also`.
* No rule reports the right version.
* Both versions compile with the 64-bit compiler; the right one without a hint or a warning.
* Every rule of `drag-lint rules` has a file here or a line in `missing.txt`. That list only gets shorter: a new rule comes
  with its example.

Run it: `tests\battery.bat run --include v280examples28`. A rule that stays silent on its obvious wrong example is a defect
of the rule. Report it; do not bend the example until it fires.