# DLTester known issues at the 2.7 freeze (INT27)

Status: DRAFT. Opened from KNOWN-ISSUES-2.6 with its open rows; a row goes to the first table when the lane that fixes it is merged. The numbers of the final battery are added before the freeze.

Classes as in KNOWN-ISSUES-2.6: ENV, LOAD, XTEAM, PIN, DESIGN, BYDESIGN, OWNER, OPEN.

## Known issues of 2.6 that 2.7 closes

| Was in 2.6 | Fix |
|---|---|
| A zip unpacked over an older folder keeps `rules\type-alias-not-distinct.json` and `.scm`, and the engine loads them without a word. | The engine names retired shipped rule files on stderr, once per folder and run. It still loads them: delete them by hand. The installer deletes them. |
| misc preprocessor oracle red in a worktree without the oracle program. | The checks are skipped with the reason; a wrong path in `DRAGLINT_PP_ORACLE` is still red. |
| v250ormbindts25 `ControlExplicitOrdinalEnumHasNoTypeInfo` red now and then: the compiler ended with exit code 1 and no error line. | A compiler that ends without reporting an error is started once more; a reported error is never repeated. |

## Not run or red for a known reason

| What | Class | Next step |
|---|---|---|
| T4fs19 YadfMirror; v169allowfix ReviewMarkerMirrorIdentical (the same copy). | XTEAM | Copy ReviewMarker.pas to the YADF repository again. |
| t4fS10 F1 and t4e5 `jobs=2 ... index --all exits 0` (now and then). The first `index --all --jobs N` into an output folder that does not exist yet can lose a section: two children create the folder at the same moment, the second ends with "FATAL: EInOutError: Cannot create a file when that file already exists", the run names the section under "FAILED sections" and exits 1. Not new: 8 sections, 8 jobs, new folder, 25 runs each: 9 failed with 2.5.0, 6 with 2.6; with 2 sections 4 of 269. | DESIGN | Create the folder first, or run the command again. A fix exists and waits for the next version. |
| v169int T2PlainWriteIsReported. `thread-writes-global-unlocked` misses a plain write that is reached through three calls (Execute, PumpFramed, DrainFramed). Red since 2.2. | DESIGN | Engine: follow the calls of the thread routine further. |
| T4fs19 VscodeInstalled. | OWNER | The engine copy of the installed VS Code extension is 1.70.0: reload the window. |
| v220lsps1t `T2_DeathRestartsOnceThenIncomplete` (seen once under load). Only `typefacts`, and only when DelphiLSP ends in the middle of a run: a server that is ending has closed its pipe but still counts as running for a moment, so it is not restarted. The user sees what every incomplete run shows: "INCOMPLETE" and exit code 3, with more sites counted as errors; an answer is never wrong and the run is never called complete. Rare: 0 of 40 server deaths in a repeat on a busy machine. How often DelphiLSP itself ends in a run was not measured. | OPEN | Run `typefacts` again. A fix exists and waits for the next version. |
| t220psfhelp ExeFreshness (2: the exe in third_party\dll-win64 and the one in src\cli). | BYDESIGN | The check compares file times. dll-win64 holds the previous release until the deploy; the exe in src\cli is older than sources that a later checkout wrote again. |
| t170i `a foreign-target closure writes nothing under the temp folder`, only with a test engine that carries EurekaLog (every `-NoStage` build): EurekaLog itself writes four files to the temp folder at start. | BYDESIGN | Build the engine for the final battery with `DL_ENGINE_EL=0`. |
| A test with an embedded Firebird (seen: v260ormsave26, 5 reds) fails with "Timeout when waiting callback from other process" while other Firebird processes start or end. Firebird keeps one user mapping per machine (C:\ProgramData\firebird\fb13_user_mapping); a private lock folder does not separate it (KNOWN-ISSUES-2.2). | ENV | Repeat the area alone; v260ormsave26 is then green (9 of 9). |

## Known limits of the engine (carried over from 2.6)

| What | Class | Next step |
|---|---|---|
| A routine that lazily creates a unit-level object and then adds to it has no `g` witness. Never stored effect-free. | DESIGN | Do not treat the creation as a memo when the same routine writes through the object. |
| LspClient.pas is at the unit-too-large limit (2000 lines). | DESIGN | Split. |
| One call that 2.5.0 bound is unbound in 2.6, on each platform: `CircleClock` inside `with FClockRect do` in the archived JVCL unit `JvxClock.pas` (line 544). 2.5.0 bound it to `TJvxClock.CircleClock`, which reads right. | OPEN | Found when the library indexes were compared (945 more bindings on Win64, 477 on Win32). |
| DRagLint.CLI.pas is at 94 % of the largest file the engine parses (2048 KB): 1,968,612 of 2,097,152 bytes. | DESIGN | Split in 2.7; do not let it grow. |
| `lint` and `lint-all` end with FATAL when another program holds `drag-lint-lint.json` open without read sharing. | DESIGN | Read the settings file with a retry. |
| `lint-all --fix --json --output FILE` ignores `--output` without a message. | DESIGN | Open. |
| `used-before-assignment` reports two shapes that are right: a variable set in a loop from 1 to a constant (the loop always runs), and a record whose field is filled through an `out` argument. | DESIGN | Open. |
| Six routines of the run-time library lost the "effect-free" result without need: NewStr (2), GetTlsSize, Max, TMarshal.UnsafeAddrOf, _WStrToPWChar. | DESIGN | The safe direction: nothing is called effect-free that is not. |

## Known limits of the ORM generator

| What | Class | Next step |
|---|---|---|
| Generated Save / Load of text in a CHAR / VARCHAR CHARACTER SET OCTETS column still fails (-338) or reads other characters when the repository holds neither its character set nor sub type 1 (a repository below schema 8, or never refreshed since). | DESIGN | Run `repo migrate` and `repo refresh-schema`, then `repo update-orm`. |
| A VARBINARY / VARCHAR OCTETS column whose repository type was set by hand to Byte or to an enumeration is still bound with `Set1Byte`, which makes the parameter ftBytes: by reading the code Save and Load by key fail with -338 (not run). BINARY(1), the type seed-fb gives Byte, works. | DESIGN | Declare the column BINARY(1), or type it TBytes. |
| Text in OCTETS uses the Windows ANSI code page: a character it lacks raises ERangeError on Save; bytes written on a computer with another code page read as other characters. | BYDESIGN | Use a UTF8 column for such text. |
| Loading a NULL text or VARBINARY and saving it stores an empty value instead of NULL, as for every string column. | BYDESIGN | A decision on NULL semantics of the generated units. |
| `repo ddl --none-record`: a none record whose own foreign key points to a parent without a none record gets no warning; phase 3 then fails and names the key. | DESIGN | Add a none record for that parent too. |
| `repo regen-plan` and `repo regen-build` write no none records; only `repo ddl` does. | DESIGN | Run `repo ddl` for them. |
