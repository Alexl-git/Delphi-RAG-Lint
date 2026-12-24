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
| `lint` and `lint-all` ended with FATAL when another program held an indexed member file open without read sharing. | The file is skipped and named; the run exits 1 with findings, 2 without. |
| t170at (3) | Two fixture pins were older than the 2.3 generator; re-pinned. |
| Generated Save of NUMERIC / DECIMAL up to 9 digits (-338); a server unit whose KEY is NUMERIC, DECIMAL, DECFLOAT, INT128, BINARY(n) or VARBINARY(n) did not compile. | Fixed in the ORM generator. |
| Generated Save of a TIMESTAMP WITH TIME ZONE column and Load by such a key (-338). | Bound as TSQLTimeStampOffset. |
| Generated Save / Load of CHARACTER SET OCTETS text and of VARBINARY(n) columns (-338, or wrong text read back). | Fixed in the ORM generator; run `repo update-orm` over existing units. |
| `update-orm` refused a hand-edited region and wrote the others, so a unit was left half changed. | The units of a table are written together or not at all; exit codes 4 and 5. |

## Open at stage 1 (to be closed or classed at the freeze)

| What | Class | Next step |
|---|---|---|
| t4fs1, t4cs5 version guards. | PIN | Red on purpose until the one extractor and one resolver bump of 2.6. |
| ps2509, paradox runner. | ENV | Repeat when the BDE of the build machine is free. |
| parity P4. | DESIGN | Needs the full exe-mode run. |

## Known limits carried over from 2.5

| What | Class | Next step |
|---|---|---|
| A routine that lazily creates a unit-level object and then adds to it has no `g` witness. Never stored effect-free. | DESIGN | Do not treat the creation as a memo when the same routine writes through the object. |
| LspClient.pas is at the unit-too-large limit (2000 lines). | DESIGN | Split. |
| DRagLint.CLI.pas is at 94 % of the largest file the engine parses (2048 KB): 1,968,297 of 2,097,152 bytes. | DESIGN | Split in 2.7; do not let it grow. |
| `lint` and `lint-all` end with FATAL when another program holds `drag-lint-lint.json` open without read sharing. | DESIGN | Read the settings file with a retry. |
| `lint-all --fix --json --output FILE` ignores `--output` without a message. | DESIGN | Open. |
| Six routines of the run-time library lost the "effect-free" result without need: NewStr (2), GetTlsSize, Max, TMarshal.UnsafeAddrOf, _WStrToPWChar. | DESIGN | The safe direction: nothing is called effect-free that is not. |

## Known limits of the 2.6 ORM generator

| What | Class | Next step |
|---|---|---|
| Generated Save / Load of text in a CHAR / VARCHAR CHARACTER SET OCTETS column still fails (-338) or reads other characters when the repository holds neither its character set nor sub type 1 (a repository below schema 8, or never refreshed since). | DESIGN | Run `repo migrate` and `repo refresh-schema`, then `repo update-orm`. |
| A VARBINARY / VARCHAR OCTETS column whose repository type was set by hand to Byte or to an enumeration is still bound with `Set1Byte`, which makes the parameter ftBytes: by reading the code Save and Load by key fail with -338 (not run). BINARY(1), the type seed-fb gives Byte, works. | DESIGN | Declare the column BINARY(1), or type it TBytes. |
| Text in OCTETS uses the Windows ANSI code page: a character it lacks raises ERangeError on Save; bytes written on a computer with another code page read as other characters. | BYDESIGN | Use a UTF8 column for such text. |
| Loading a NULL text or VARBINARY and saving it stores an empty value instead of NULL, as for every string column. | BYDESIGN | A decision on NULL semantics of the generated units. |
| `repo ddl --none-record`: a none record whose own foreign key points to a parent without a none record gets no warning; phase 3 then fails and names the key. | DESIGN | Add a none record for that parent too. |
| `repo regen-plan` and `repo regen-build` write no none records; only `repo ddl` does. | DESIGN | Run `repo ddl` for them. |
