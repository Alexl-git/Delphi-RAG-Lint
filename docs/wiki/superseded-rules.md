# Superseded rules

A superseded rule reports a subset of the sites another rule reports, with the same remedy. Since 2.4 the link
between the two rules is data, not only a title:

* `drag-lint rules --json` prints `"superseded_by": "<id>"` on the superseded rule's row. The key is absent on every
  other row.
* When both rules run and both report the same file and line, `lint`, `lint-all` and the IDE gutter keep ONE
  finding: the superseding rule's. One `dl:ok <superseding id>` marker therefore reviews the site.
* The superseded rule still fires alone where the superseding rule is silent (for example on a site the superseding
  rule skips) or is not running (`lint --rule <superseded id>`).

## Today's pairs

| superseded | superseded by | why |
|---|---|---|
| `public-writable-field` (OFF by default) | `public-field` | `public-field` names the writable field itself; running both put two rows on every public class field |
| `with-hides-outer-symbol` | `self-assignment` | since 2.18, `lint-all` only: when `Name := FName` in `with Dest as TMe do` copies nothing and every hidden name is a side of such an assignment, "copies nothing" says it all. A block that hides one more name keeps both findings. `rules --json` has no `superseded_by` here: the rule as a whole is not replaced |

Before 2.4 an all-rules run (`--enable` with every OFF rule) reported `public-writable-field` beside every
`public-field` finding, and a `dl:ok public-field` marker did not answer for it.

## Example

```
drag-lint lint Unit1.pas --enable public-writable-field
```

A plain class with a public field shows `public-field` only. A public field on a `TForm` descendant, which
`public-field` skips, still shows `public-writable-field`.

## Tests

`tests\dltester\areas\v240marksup24\DLT.V240marksup24.MarkerSupersede.pas` (DLTester, category `v240marksup24`)
pins the twin drop with its controls, the superseded rule running alone, the `superseded_by` key, and that a
routine-metric marker (`too-many-exit-points`) is honoured under `--enable` of every rule id.
