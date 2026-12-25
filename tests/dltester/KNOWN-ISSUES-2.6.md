# DLTester known issues at the 2.6 freeze (INT26)

Final battery on de78c3da0, 2026-12-24, with the Win64 Release engine that is published (SHA256 C1179384D636AE5AEF0E6297B7CC86EE4D76FA5D381153900BC1CD2D407AF893; 2.6.0 in the product, extractor and resolver version):
- DLTester, 773 areas: 48189 pass, 30 fail, 209 skip.
- Paradox / BDE areas ps2509, ps2602b, v220d01: 143 pass, 0 fail, 1 skip. run_pipemod_paradox: 49 pass, 0 fail.
- 11 script runners pass. Tests without a category: 20 of 20. Parity: 68 of 68.
- The 30 reds: 22 are fixed after that commit, in the tests only (t4e10 21, v210r22 1). The other 8 have a row below: t4fS10 F1 2, ExeFreshness 2, the YADF mirror 2, v169int 1, VscodeInstalled 1.
- The areas changed after de78c3da0, up to 4e3cf0daa, ran again with the same engine: 2504 pass, 2 fail (ExeFreshness), 41 skip.
- NOT run: the skipped checks. Most need an interactive desktop or an archived old engine. They are not counted as passed.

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
| Symbols after a conditional directive that is written over several lines had line numbers too low by its extra lines (System.pas: 1 to 5). | The blanked directive keeps its line ends. |
| t170at (3) | Two fixture pins were older than the 2.3 generator; re-pinned. |
| Generated Save of NUMERIC / DECIMAL up to 9 digits (-338); a server unit whose KEY is NUMERIC, DECIMAL, DECFLOAT, INT128, BINARY(n) or VARBINARY(n) did not compile. | Fixed in the ORM generator. |
| Generated Save of a TIMESTAMP WITH TIME ZONE column and Load by such a key (-338). | Bound as TSQLTimeStampOffset. |
| Generated Save / Load of CHARACTER SET OCTETS text and of VARBINARY(n) columns (-338, or wrong text read back). | Fixed in the ORM generator; run `repo update-orm` over existing units. |
| `update-orm` refused a hand-edited region and wrote the others, so a unit was left half changed. | The units of a table are written together or not at all; exit codes 4 and 5. |

## Not run or red for a known reason

| What | Class | Next step |
|---|---|---|
| T4fs19 YadfMirror; v169allowfix ReviewMarkerMirrorIdentical (the same copy). | XTEAM | Copy ReviewMarker.pas to the YADF repository again. |
| t4fS10 F1 and t4e5 `jobs=2 ... index --all exits 0` (now and then). The first `index --all --jobs N` into an output folder that does not exist yet can lose a section: two children create the folder at the same moment, the second ends with "FATAL: EInOutError: Cannot create a file when that file already exists", the run names the section under "FAILED sections" and exits 1. Not new: 8 sections, 8 jobs, new folder, 25 runs each: 9 failed with 2.5.0, 6 with 2.6; with 2 sections 4 of 269. | DESIGN | Create the folder first, or run the command again. A fix exists and waits for the next version. |
| v169int T2PlainWriteIsReported. `thread-writes-global-unlocked` misses a plain write that is reached through three calls (Execute, PumpFramed, DrainFramed). Red since 2.2. | DESIGN | Engine: follow the calls of the thread routine further. |
| T4fs19 VscodeInstalled. | OWNER | The engine copy of the installed VS Code extension is 1.70.0: reload the window. |
| v220lsps1t `T2_DeathRestartsOnceThenIncomplete` (seen once under load). Only `typefacts`, and only when DelphiLSP ends in the middle of a run: a server that is ending has closed its pipe but still counts as running for a moment, so it is not restarted. The user sees what every incomplete run shows: "INCOMPLETE" and exit code 3, with more sites counted as errors; an answer is never wrong and the run is never called complete. Rare: 0 of 40 server deaths in a repeat on a busy machine. How often DelphiLSP itself ends in a run was not measured. | OPEN | Run `typefacts` again. A fix exists and waits for the next version. |
| misc preprocessor oracle (16: AsmQuotes, IncludeModes, IncludeResolve, OracleCorpus). Not red in the final battery; red in a worktree where the oracle program is not found. | BYDESIGN | The oracle program is not in this repository; the checks say "oracle absent" and are not counted as passes. |
| t220psfhelp ExeFreshness (2: the exe in third_party\dll-win64 and the one in src\cli). | BYDESIGN | The check compares file times. dll-win64 holds the previous release until the deploy; the exe in src\cli is older than sources that a later checkout wrote again. |
| A test with an embedded Firebird (seen: v260ormsave26, 5 reds) fails with "Timeout when waiting callback from other process" while other Firebird processes start or end. Firebird keeps one user mapping per machine (C:\ProgramData\firebird\fb13_user_mapping); a private lock folder does not separate it (KNOWN-ISSUES-2.2). | ENV | Repeat the area alone; v260ormsave26 is then green (9 of 9). |
| v250ormbindts25: `ControlExplicitOrdinalEnumHasNoTypeInfo` was red twice and then green twice on the same sources (2.6 integration tree); not red in the final battery. The compiler ended with exit code 1 and no error line. | OPEN | Cause not known. The test now prints the end of the compiler output; read it at the next red. |

## Known limits of the engine (carried over from 2.5, or new in 2.6)

| What | Class | Next step |
|---|---|---|
| A routine that lazily creates a unit-level object and then adds to it has no `g` witness. Never stored effect-free. | DESIGN | Do not treat the creation as a memo when the same routine writes through the object. |
| LspClient.pas is at the unit-too-large limit (2000 lines). | DESIGN | Split. |
| One call that 2.5.0 bound is unbound in 2.6, on each platform: `CircleClock` inside `with FClockRect do` in the archived JVCL unit `JvxClock.pas` (line 544). 2.5.0 bound it to `TJvxClock.CircleClock`, which reads right. | OPEN | Found when the library indexes were compared (945 more bindings on Win64, 477 on Win32). |
| A 2.6 zip unpacked over an older folder keeps `rules\type-alias-not-distinct.json` and `.scm`, and the engine loads them. | DESIGN | Delete the two files by hand. The installer deletes them. |
| DRagLint.CLI.pas is at 94 % of the largest file the engine parses (2048 KB): 1,968,612 of 2,097,152 bytes. | DESIGN | Split in 2.7; do not let it grow. |
| `lint` and `lint-all` end with FATAL when another program holds `drag-lint-lint.json` open without read sharing. | DESIGN | Read the settings file with a retry. |
| `lint-all --fix --json --output FILE` ignores `--output` without a message. | DESIGN | Open. |
| Three routines of the run-time library lost the "effect-free" result without need: NewStr (2) and GetTlsSize. Corrected 2026-12-25: an earlier version of this row also named Max, TMarshal.UnsafeAddrOf and _WStrToPWChar; 2.6.0 has them right. | DESIGN | The safe direction: nothing is called effect-free that is not. Fixed in 2.7. |

## Known limits of the 2.6 ORM generator

| What | Class | Next step |
|---|---|---|
| Generated Save / Load of text in a CHAR / VARCHAR CHARACTER SET OCTETS column still fails (-338) or reads other characters when the repository holds neither its character set nor sub type 1 (a repository below schema 8, or never refreshed since). | DESIGN | Run `repo migrate` and `repo refresh-schema`, then `repo update-orm`. |
| A VARBINARY / VARCHAR OCTETS column whose repository type was set by hand to Byte or to an enumeration is still bound with `Set1Byte`, which makes the parameter ftBytes: by reading the code Save and Load by key fail with -338 (not run). BINARY(1), the type seed-fb gives Byte, works. | DESIGN | Declare the column BINARY(1), or type it TBytes. |
| Text in OCTETS uses the Windows ANSI code page: a character it lacks raises ERangeError on Save; bytes written on a computer with another code page read as other characters. | BYDESIGN | Use a UTF8 column for such text. |
| Loading a NULL text or VARBINARY and saving it stores an empty value instead of NULL, as for every string column. | BYDESIGN | A decision on NULL semantics of the generated units. |
| `repo ddl --none-record`: a none record whose own foreign key points to a parent without a none record gets no warning; phase 3 then fails and names the key. | DESIGN | Add a none record for that parent too. |
| `repo regen-plan` and `repo regen-build` write no none records; only `repo ddl` does. | DESIGN | Run `repo ddl` for them. |
