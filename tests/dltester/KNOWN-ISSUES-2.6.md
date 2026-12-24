# DLTester known issues at the 2.6 freeze (INT26)

DRAFT, written at the merge of the finished tracks (INT26 stage 1). The freeze battery has not run yet: its numbers, the engine hash and the final red list are filled in at the freeze.

Classes as in KNOWN-ISSUES-2.5: ENV, LOAD, XTEAM, PIN, DESIGN, BYDESIGN, OWNER.

## Known issues of 2.5 that 2.6 closes

| Was in 2.5 | Fix |
|---|---|
| A routine whose only file work is ForceDirectories / CreateDir / DeleteFile / RenameFile lost its `touches file system` fact. | The SysUtils / Windows file writers are in the touch list, bare or qualified by their unit. |
| `@G := @X` was recorded as a read, so the routine was stored as free of side effects. | Recorded as a write of G. |
| `parse-errors=` missed a syntax error nested deeper than 30 tree nodes. | The walk has no depth limit. |
| `index --all` with two sections that share one database. | One clear, sections one after another, no eviction between them; `--only <Section> --rebuild` is refused there. |
| The re-index hint after an ambiguity fix had no registry entry and no --help line. | A help line on change-signature, a question on change-signature, create-overload and move-member. |
| t170a LintDisablePrunes (called a timing ratio). | No timing pin: `lint` did not hand the report filter to the built-in checkers. It does now. |
| t170at (3) | Two fixture pins were older than the 2.3 generator; re-pinned. |
| Generated Save of NUMERIC / DECIMAL up to 9 digits (-338); a server unit whose KEY is NUMERIC, DECIMAL, DECFLOAT, INT128, BINARY(n) or VARBINARY(n) did not compile. | Fixed in the ORM generator. |
| Generated Save of a TIMESTAMP WITH TIME ZONE column and Load by such a key (-338). | Bound as TSQLTimeStampOffset. |
| `update-orm` refused a hand-edited region and wrote the others, so a unit was left half changed. | The units of a table are written together or not at all; exit codes 4 and 5. |

## Open at stage 1 (to be closed or classed at the freeze)

| What | Class | Next step |
|---|---|---|
| Generated Save of CHARACTER SET OCTETS and VARBINARY(n) columns. | DESIGN | Take the final state from the ORM track that saves these types. |
| t4fs1, t4cs5 version guards. | PIN | Red on purpose until the one extractor and one resolver bump of 2.6. |
| ps2509, paradox runner. | ENV | Repeat when the BDE of the build machine is free. |
| parity P4. | DESIGN | Needs the full exe-mode run. |

## Known limits carried over from 2.5

| What | Class | Next step |
|---|---|---|
| A routine that lazily creates a unit-level object and then adds to it has no `g` witness. Never stored effect-free. | DESIGN | Do not treat the creation as a memo when the same routine writes through the object. |
| LspClient.pas is at the unit-too-large limit (2000 lines). | DESIGN | Split. |
| DRagLint.CLI.pas is at 94 % of the largest file the engine parses (2048 KB): 1,963,759 of 2,097,152 bytes. | DESIGN | Split in 2.7; do not let it grow. |
| `lint` and `lint-all` end with FATAL (exit 3) when another program holds an indexed member file open without read sharing. | DESIGN | Skip the file with a warning. |
| `lint-all --fix --json --output FILE` ignores `--output` without a message. | DESIGN | Open. |
