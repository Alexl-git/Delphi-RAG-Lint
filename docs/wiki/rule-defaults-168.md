# Rule defaults changed in 1.68

1.68 changes the default of six rules and the threshold of two. Each change was measured on DB copies of four real
projects: drag-lint itself (DL), a large client project, a large server project and a desktop application. The counts below are findings / files at the
old default. `drag-lint explain <rule>` prints the same reason on its `Default why:` line, and `rules --json` prints it
as `default_reason`.

## Now ON by default

Both rules fired rarely, and every finding in the sample was a real case.

| rule | DL | client | server | app | sample | why |
|---|---|---|---|---|---|---|
| `sql-select-star` | 9 / 3 | 0 | 0 | 0 | 9 of 9 true | ON from 1.68 to 2.8 (OFF since 2.9: 11 of 34 read were worth a change); every hit was a literal SELECT * assigned to SQL.Text |
| `processmessages-in-handler` | 0 | 6 / 5 | 0 | 0 | 6 of 6 true | ON since 1.68: rare and precise; every hit was ProcessMessages called directly in an event handler |

## Now OFF by default

These rules flooded the projects with style and design hints. In LoopZero on drag-lint they could only be cleared by
hundreds of `dl:ok` lines, not by fixes. Turn one back on with `--enable <rule>` or `"enabled": ["<rule>"]` in the
project lint config.

| rule | DL | client | server | app | sample | why |
|---|---|---|---|---|---|---|
| `boolean-flag-parameter` | 566 / 251 | 49 / 27 | 30 / 9 | 14 / 4 | 1 of 4 worth splitting | OFF since 1.68: most flagged parameters are mode or endianness switches, not two routines in one. Since 2.18 the rule passes over the write accessor of a property, a `var` parameter that the routine sets or hands on to a call that may set it, a comparison with another value (`AValue <> FValue`), and an argument or an index inside the condition; the counts of this row are older |
| `data-clump` | 382 / 163 | 29 / 12 | 34 / 12 | 3 / 2 | 1 of 4 a real clump | OFF since 1.68: half the sample were context parameters (connection + transaction, session context) or vendored code |
| `default-parameter` | 331 / 118 | 285 / 159 | 147 / 18 | 1 | 25 of 25 true | OFF since 1.68: a default value only costs across a package or DLL boundary, and an .exe recompiles every caller |
| `method-order` | 123 / 108 | 273 / 243 | 192 / 161 | 0 | 25 of 25 true | OFF since 1.68: pure layout; reaching zero moves method bodies in hundreds of files |

## New thresholds (the rules stay ON)

| rule | old | new | DL | client | server | why |
|---|---|---|---|---|---|---|
| `routine-nesting-depth` | max_depth 1, max_nested 3 | 2, 6 | 216 -> 49 | 6 -> 1 | 9 -> 3 | limits 2 / 6 since 1.68: a depth-2 helper or six helpers in one routine is normal Delphi; the routines still reported nest 7 to 20 routines |
| `duplicate-code` | 90 tokens | 150 tokens | 180 -> 25 | 270 -> 99 | 59 -> 16 | threshold 150 since 1.68: at 150, 5 of 5 sampled hits were real copies (ViewModel twins of 190-338 tokens); at 90, case arms and declaration windows were reported |

The old values are still available in the lint config:

```json
{ "thresholds": { "routine-nesting-depth": 1, "routine-nesting-depth.max-nested": 3, "duplicate-code": 90 } }
```

## Unchanged after measurement

* `uses-global-census` stayed ON until 2.11; since 2.12 it is OFF and part of the [profile `style`](house-profiles). Its findings were sampled 10 of 10 true on DL and 7 of 8
  on the large projects. Counts: DL 184, client 247, server 195.
* The other OFF rules stay OFF. These were measured with every OFF rule enabled, and each
  falls into one of these groups:
  * Zero findings on all four projects: no evidence either way.
  * A false-positive sample:
    * `inherited-order`: 2 of 2 were destructors that must close the pipes before they wait on the reader thread.
    * `quit-from-thread`: 3 of 3 were reviewed watcher threads.
    * `class-passed-as-interface`: 3 of 6 were registration calls that keep the reference.
    * `absolute-overlay`: deliberate size-equal bit casts.
  * Design floods, such as `missing-begin-end`, `grouped-declaration` and `nil-comparison`.

## Tests

`tests\dltester\areas\lint\DLT.Lint.Defaults168.pas` (DLTester, category `lint`) pins the following:

* every changed default, both in the catalogue and in what a run keeps;
* each measured reason;
* the new thresholds;
* the `rules --json` and `explain` output;
* plain `lint` / `lint-all` behaviour, each with its `--rule` positive control.
