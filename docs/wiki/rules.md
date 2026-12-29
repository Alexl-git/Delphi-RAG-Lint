# rules

Lists the full lint rule catalog: every rule drag-lint can check, with its
category, and its default enabled/fixable status. Reach for it to see what a
lint run can find, or to filter by category.

The catalog currently holds 880 rules -- 485 enabled by default, 166 marked
fixable -- across 23 categories. Of the 880, 719 are built-in, 156 are
external `.scm` rule files and 5 are samples of rules written as a query (off by default).

A wrong and a right Delphi example for the rules: [Rule examples](Rule-Examples).

## Which rules are on by default

A default rule is right in at least 80 % of the findings that were read in the source. A finding counts as right when
it is true and worth a change. A rule is judged when 20 of its findings or more were read, in open source code and in
programs; `rules --json` and `explain <rule>` give the figures of a rule that is off for this reason.

Four rules are below the line and stay on:

| Rule | Right / read | Why it stays on |
|---|---|---|
| `unprotected-object-free` | 30 / 38 (79 %) | just below the line, and 7 of the other 8 are true but rarely matter |
| `ui-access-in-thread-typed` | 18 / 26 (69 %) | none of the 26 was wrong, and the fault is hard to find by testing |
| `query-in-loop` | 11 / 25 (44 %) | a query per row is a common cause of slow programs |
| `with-hides-outer-symbol` | 8 / 32 (25 %) | 3 of the 32 were wrong; the rest are places where a new member can change what a name means |

Fewer than 20 findings were read of many other rules; they keep the default they had.

Ten rules of pure style are off since 2.11: `commented-out-code`, `trailing-whitespace`, `redundant-begin-end`,
`collapsible-if`, `ifthen-to-if-expression`, `manual-min-max`, `field-name-prefix`, `identifier-case-mismatch`,
`reserved-word-casing` and `dfm-default-component-name`. All 220 findings that were read are true, but none was worth a
change in a program that runs, and the ten made 41 % of all findings on older code. `--profile style` switches them on
again, `--enable <rule>` one of them. See [House-style profiles](house-profiles).

Thirteen more are off since 2.12, for the same reason and with the same way back: `with-statement`,
`explicit-default-property-reference`, `uses-global-census`, `index-loop-to-for-in`, `negated-condition-with-else`,
`consecutive-declaration-section`, `redundant-parentheses`, `pos-for-contains`, `length-zero-compare`,
`free-then-nil-to-freeandnil`, `explicit-tobject-inheritance`, `pascal-style-result` and `inline-assembly`. They made 30 % of
what was left on older code (51,104 of 172,925 findings in 47 sets of source). 420 of the 422 that were read are true, at most 25
worth a change. The rules that name the places where a `with` does harm stay on: `nested-with`, `with-hides-outer-symbol` and
`with-takes-newer-member`.

## Running it from the CLI

```
drag-lint rules [--json] [--category <name>] [--rules-dir <dir>]
```

## Reaching it in the IDE

CLI+internal: the IDE's Options dialog loads this catalog by running
`rules --json` internally, from `ReloadCatalogAndConfig (DragLint.Plugin.LintOptionsFrame.pas)`.
There is also a menu item that surfaces the catalog for one specific
project: right-click a project in the Project Manager and choose
"drag-lint: Project Rules..." -- see
[drag-lint: Project Rules...](drag-lint-Project-Rules).

## What it needs

No index required -- `rules` reads the static rule catalog, not any
project's indexed data.

## Example

Illustrative:

```
drag-lint rules --category naming --json
```

This would print the catalog of naming-category rules as JSON.
