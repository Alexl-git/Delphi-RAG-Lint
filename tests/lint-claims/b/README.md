# Claim fixtures B

Every rule we say we have is proved here: a textbook case, everyday variants and correct code that must stay silent.
The units compile (`ClaimsB.dpr`; the two in `nocompile\` do not, on purpose). The test is
`tests\dltester\areas\v270claims27b`; the marks are stripped before a unit is linted, line numbers stay.

A mark ends the line on which the finding is expected: `//~<kind><needs>:<case>`, several marks separated by a space.

| kind | meaning | the test wants |
|---|---|---|
| `T` | textbook case | a finding |
| `V` | everyday variant | a finding |
| `N` | correct code | no finding |
| `G` | known gap, or a shape the rule leaves out on purpose | nothing: turn it into `V` when the rule learns it |

| needs | where the finding must appear |
|---|---|
| (none) | `lint <file>` without an index and `lint-all` |
| `*` | `lint-all` over the project index |
| `#` | `lint-all` with a library index (`library\` holds a small stand-in, not the real library) |

`claims-b.tsv` maps a case to the rules that may report it; one of them is enough. A new case needs a row there, a `T`
(or a `G`), at least one variant (`V` or `G`) and one `N`, except the cases the test lists as having no counterpart.
The size limits and the opt-in rules are switched on by the test itself and by `claims.config.json`.