# For users of Pascal Analyzer

Which drag-lint command or rule answers the question of which Pascal Analyzer report.

This page is for people who know Pascal Analyzer (by Peganza) and want the same answer from drag-lint. The
report names are those of its manual. The two tools do not work alike, so the lists are not the same line
for line: drag-lint reads an [index](index) of the project, reports a finding only where it can
show the reason, and gives no list of "possible" cases.

`<db>` is the index of the project. Commands that take `--db` need `drag-lint index --project <x.dproj>` first.

## Lists and reports

| Pascal Analyzer | drag-lint |
|---|---|
| Totals, Complexity | `metrics --db <db> --level routine,class,unit --top 20`; limits as rules: `cyclomatic-complexity`, `method-too-long`, `unit-too-large`, `too-many-parameters` |
| Object-oriented metrics | `metrics --level class`; rules `deep-inheritance`, `too-many-children`, `high-coupling`, `high-response`, `low-cohesion` |
| Call tree | `callgraph --qname <X>`, `reverse-calltree --qname <X>` (also as a chart) |
| Call index | `query find-callers --name <X>`, `find-callees --qname <X>` |
| Cross-reference, Index | `usages --name <X>`: reads, writes, calls, form bindings |
| Exceptions | `ask exception-paths --target <routine>`, `exception-facts` |
| Uses | rules `unused-unit-in-uses`, `uses-movable-to-implementation`, `unit-used-by-no-unit`, `unit-not-in-dpr`; per unit: `query unit-usage` |
| Uses: order of initialization | rules `init-order-hazard`, `finalization-after-dependency` |
| Uses: units that use each other | `cycles --db <db>`, with a plan to break them |
| Used outside the unit | `code-list used-outside` |
| Third-party dependencies | `deps-report --db <db>` |
| Map file | `map-report --map <file.map>` |
| Clones | rule `duplicate-code` |
| Duplicate identifiers | `code-list duplicate-names`; rule `ambiguous-unit-reference` for the ones that matter to the compiler |
| Similar names | rule `confusable-identifier`; it knows look-alikes, not names that sound alike |
| Literal strings, constants, resource strings | `code-list literals`; `query --text "<words>"` searches them; rule `repeated-string-literal` |
| Conditional symbols | `code-list conditionals` |
| Directives (deprecated, platform, inline ...) | `code-list marked` |
| Help contexts | `code-list help-contexts`; the numbers are not checked against a help project |
| To-do | `todos <path>` |
| Forms, events, controls | `forms-csv --project <x.dproj>`, `ask event-wiring --target <form>` |
| Property values | rule `disallowed-dfm-property`, with your own list of properties and values |
| Software bill of materials | `sbom --project <x.dproj>` |

## Checks

All of these are lint rules: `lint-all --db <db>` runs them, `rules` lists them, and a [profile](house-profiles)
switches them on and off. Many have a fix.

| Pascal Analyzer | drag-lint |
|---|---|
| Warnings, Strong warnings | most have a lint rule; see the next table for the lists among them |
| Memory | `unprotected-object-free`, `create-inside-try`, `object-leak`, `double-free`, `use-after-free` |
| Optimization | `missing-const-param`, `virtual-never-overridden` |
| Code reduction | `unused-local`, `unused-private-member`, `field-could-be-local`, `redundant-parentheses`, `redundant-cast` |
| Convention compliance | `type-name-prefix`, `field-name-prefix`, `param-name-prefix`, `public-field`, `with-statement` |
| Inconsistent case | `identifier-case-mismatch`, `unit-name-matches-file` |
| Control warnings | `dfm-control-overlap`, `dfm-conflicting-accelerator`, `dfm-conflicting-shortcut`, `unconnected-control` |
| Tab order | `dfm-duplicate-tab-order`, `dfm-tab-order-not-visual` |

Some checks of Pascal Analyzer are lists in drag-lint, because an entry is not a defect:

| Pascal Analyzer | drag-lint |
|---|---|
| Interface identifier used only in its own unit | `code-list own-unit` |
| Var parameter never set, var parameter that could be out | `code-list var-params` |
| Recursive routines | `code-list recursive` |
| Routine called from one place only | `code-list called-once` |

## What drag-lint does not offer

* Lists of undecided cases ("possibly ...", "may be set by an unknown routine").
* A list of all places that create and free objects, and a list of all numbers.
* Prefixes of variable names by their type (`lbl` for a label).
* Fields used directly although a property exists, the order of visibility sections, digits in names.
* Controls that are almost aligned or almost the same size.
* Checks for the retired NextGen compilers.

## See also

[code-list](code-list), [lint-all](lint-all), [metrics](metrics), [ask](ask), [Quick Start](Quick-Start).
