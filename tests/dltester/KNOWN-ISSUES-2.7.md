# DLTester known issues at the 2.7 freeze (INT27)

Status: final battery of 2026-12-25 on the Release engine 2.7.0 (SHA256 2C587845...): 49651 tests, 49438 pass, 12 fail, 201 skip; the Paradox runner 49 of 49; 12 script runners pass; parity 68 of 68. Of the 12 reds 4 were green when repeated alone (load, or data modules not staged), 2 are repaired after it (an outdated test, a doubled line in a rule file), 6 have a row below. Rows opened from KNOWN-ISSUES-2.6; a row stands in the first table when its fix is merged.

Classes as in KNOWN-ISSUES-2.6: ENV, LOAD, XTEAM, PIN, DESIGN, BYDESIGN, OWNER, OPEN.

## Known issues of 2.6 that 2.7 closes

| Was in 2.6 | Fix |
|---|---|
| A zip unpacked over an older folder keeps `rules\type-alias-not-distinct.json` and `.scm`, and the engine loads them without a word. | The engine names retired shipped rule files on stderr, once per folder and run. It still loads them: delete them by hand. The installer deletes them. |
| misc preprocessor oracle red in a worktree without the oracle program. | The checks are skipped with the reason; a wrong path in `DRAGLINT_PP_ORACLE` is still red. |
| v250ormbindts25 `ControlExplicitOrdinalEnumHasNoTypeInfo` red now and then: the compiler ended with exit code 1 and no error line. | A compiler that ends without reporting an error is started once more; a reported error is never repeated. |
| The first `index --all --jobs N` into an output folder that did not exist could lose a section (t4fS10 F1, t4e5). | Folders are made by one routine that accepts a folder another process makes at the same moment; used by every unit that parallel runs use. |
| `typefacts` did not restart a type server that ended in the middle of a run while its process still counted as running (v220lsps1t). | A broken pipe is a lost server. |
| The Paradox module could not open a session when the temp folder of the job was deep (BDE: "Directory is controlled by other .NET file"). | Above 126 characters for its own folder the module works in a short folder under the local application data and removes it; a longer `netdir` of the caller is refused with a message. |
| Three routines of the run-time library lost the "effect-free" result without need: NewStr (2) and GetTlsSize. | Memory that a routine allocates for itself is its own. |
| A call through an element of an array of routines (`FList[1]()`) and `Inc` of a local declared `absolute` on a global were called effect-free; both have an effect. | Both count as an effect now, also through casts and pointer targets. |
| `lint` and `lint-all` ended with FATAL when another program held `drag-lint-lint.json` open without read sharing. | The settings are read again after a short wait; a file that stays locked ends the run with exit 2 and its name, nothing is linted. |
| DRagLint.CLI.pas was at 94 % of the largest file the engine parses (2048 KB). | Split into eight units without a change of the code; the largest one, DRagLint.CLI.LintRun.pas, is at 27 %. |
| A rule that raised on a unit silenced every rule of its group for that unit. | The group runs again rule by rule; only the failing rule has no findings, and stderr names it. The older checks outside the groups still lose the rest of the unit in `lint-all`. |

## Not run or red for a known reason

| What | Class | Next step |
|---|---|---|
| T4fs19 YadfMirror; v169allowfix ReviewMarkerMirrorIdentical (the same copy). | XTEAM | Copy ReviewMarker.pas to the YADF repository again. |
| v169int T2PlainWriteIsReported. `thread-writes-global-unlocked` misses a plain write that is reached through three calls (Execute, PumpFramed, DrainFramed). Red since 2.2. | DESIGN | Engine: follow the calls of the thread routine further. |
| T4fs19 VscodeInstalled. | OWNER | The engine copy of the installed VS Code extension is 1.70.0: reload the window. |
| v260guidesk26 OwnStation_HoldsTheProgramsOfTheDriver and, in most runs, VclProgram_ClosesAndLeavesNoAtom. Edge, WebView2 and a monitor program keep the unnamed window station alive since the sign-in, so it never becomes empty; about 2490 names of killed programs are in it, and a new program that gets a used process id leaves the old name behind. Table listed before and after 6 runs: new names only from the test that kills on purpose. | ENV | Sign out and in. A station with a name needs administrator rights. |
| `areareg` in a battery that is run in parts names the areas of the other parts, and v210celog, whose tests run under v170console. | BYDESIGN | None. |
| t220psfhelp ExeFreshness (2: the exe in third_party\dll-win64 and the one in src\cli). | BYDESIGN | The check compares file times. dll-win64 holds the previous release until the deploy; the exe in src\cli is older than sources that a later checkout wrote again. |
| t170i `a foreign-target closure writes nothing under the temp folder` and t4ds7 `outline of an indexed path made no temp DB`, only with a test engine that carries EurekaLog (every `-NoStage` build): EurekaLog itself writes four files to the temp folder at start. | BYDESIGN | Build the engine for the final battery with `DL_ENGINE_EL=0`. |
| A test with an embedded Firebird (seen: v260ormsave26, 5 reds) fails with "Timeout when waiting callback from other process" while other Firebird processes start or end. Firebird keeps one user mapping per machine (C:\ProgramData\firebird\fb13_user_mapping); a private lock folder does not separate it (KNOWN-ISSUES-2.2). | ENV | Repeat the area alone; v260ormsave26 is then green (9 of 9). |

## Known limits of the engine (carried over from 2.6)

| What | Class | Next step |
|---|---|---|
| A routine that lazily creates a unit-level object and then adds to it has no `g` witness. Never stored effect-free. | DESIGN | Do not treat the creation as a memo when the same routine writes through the object. |
| LspClient.pas is at the unit-too-large limit (2000 lines). | DESIGN | Split. |
| One call that 2.5.0 bound is unbound in 2.6, on each platform: `CircleClock` inside `with FClockRect do` in the archived JVCL unit `JvxClock.pas` (line 544). 2.5.0 bound it to `TJvxClock.CircleClock`, which reads right. | OPEN | Found when the library indexes were compared (945 more bindings on Win64, 477 on Win32). |
| `lint-all --fix --json --output FILE` ignores `--output` without a message. | DESIGN | Open. |
| `used-before-assignment` reports two shapes that are right: a variable set in a loop from 1 to a constant (the loop always runs), and a record whose field is filled through an `out` argument. | DESIGN | Open. |

## Known limits of the ORM generator

| What | Class | Next step |
|---|---|---|
| Generated Save / Load of text in a CHAR / VARCHAR CHARACTER SET OCTETS column still fails (-338) or reads other characters when the repository holds neither its character set nor sub type 1 (a repository below schema 8, or never refreshed since). | DESIGN | Run `repo migrate` and `repo refresh-schema`, then `repo update-orm`. |
| A VARBINARY / VARCHAR OCTETS column whose repository type was set by hand to Byte or to an enumeration is still bound with `Set1Byte`, which makes the parameter ftBytes: by reading the code Save and Load by key fail with -338 (not run). BINARY(1), the type seed-fb gives Byte, works. | DESIGN | Declare the column BINARY(1), or type it TBytes. |
| Text in OCTETS uses the Windows ANSI code page: a character it lacks raises ERangeError on Save; bytes written on a computer with another code page read as other characters. | BYDESIGN | Use a UTF8 column for such text. |
| Loading a NULL text or VARBINARY and saving it stores an empty value instead of NULL, as for every string column. | BYDESIGN | A decision on NULL semantics of the generated units. |
| `repo ddl --none-record`: a none record whose own foreign key points to a parent without a none record gets no warning; phase 3 then fails and names the key. | DESIGN | Add a none record for that parent too. |
| `repo regen-plan` and `repo regen-build` write no none records; only `repo ddl` does. | DESIGN | Run `repo ddl` for them. |

## Carried to 2.8

| What | Class | Next step |
|---|---|---|
| The field repository commands and the GUI tools (dl-console, view host, URI handler, LSP switch, rule editor, field repository editor) still make folders with TDirectory.CreateDirectory / ForceDirectories: two processes that make the same new folder at the same moment can lose one of them. | DESIGN | Use CreateFolderIfMissing there too and add them to the `hyg` guard. |
| A Paradox data module that is killed while it works in its short folder (only with a deep temp folder) leaves `dlpdx-*` under the local application data. | DESIGN | Sweep old `dlpdx-*` folders at the next open. |
| Programs that list their units one by one are kept in step by hand: no test builds all of them, only packing does. | DESIGN | Unit-list guard over all programs. |
| The Lint Options tab cannot keep settings that it does not show (saved naming presets, members of a named profile such as `exclude_paths`): it names them and asks before Save. | DESIGN | Answer No and edit the file by hand. Planned for 2.8. |
| `--help` does not list the environment variables `DRAGLINT_VIEW_TRACE` and `DRAGLINT_VIEW_NO_PAGE` of the chart viewer (t1682 EnvHelpTable E3 stays red). Both are for diagnosis only. | DESIGN | Two rows in the table of `--help`; it is engine text. |
| `lint-all --json` prints no progress; the plain form does. A long run looks as if it hung. | DESIGN | Progress on stderr for `--json` too. |
| The `Used by` / `Called from` facts inside doc comments still name `DRagLint.CLI.pas` for routines that moved to its seven new units. | DESIGN | `document-all` over the engine sources. |
