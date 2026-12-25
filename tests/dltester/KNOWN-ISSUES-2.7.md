# DLTester known issues for 2.7

Carried over from KNOWN-ISSUES-2.6.md without the rows that 2.7 closes. No 2.7 battery has run yet: the freeze writes its numbers here.

Classes as in KNOWN-ISSUES-2.5: ENV, LOAD, XTEAM, PIN, DESIGN, BYDESIGN, OWNER.

## Known issues of 2.6 that 2.7 closes

| Was in 2.6 | Fix |
|---|---|
| The first `index --all --jobs N` into an output folder that did not exist could lose a section (t4fS10 F1, t4e5). | Folders are made by one routine that accepts a folder another process makes at the same moment; used by every unit that parallel runs use. |
| `typefacts` did not restart a type server that ended in the middle of a run while its process still counted as running (v220lsps1t). | A broken pipe is a lost server. |
| The Paradox module could not open a session when the temp folder of the job was deep (BDE: "Directory is controlled by other .NET file"). | Above 126 characters for its own folder the module works in a short folder under the local application data and removes it; a longer `netdir` of the caller is refused with a message. |

## Not run or red for a known reason

| What | Class | Next step |
|---|---|---|
| T4fs19 YadfMirror; v169allowfix ReviewMarkerMirrorIdentical (the same copy). | XTEAM | Copy ReviewMarker.pas to the YADF repository again. |
| v169int T2PlainWriteIsReported. `thread-writes-global-unlocked` misses a plain write that is reached through three calls (Execute, PumpFramed, DrainFramed). Red since 2.2. | DESIGN | Engine: follow the calls of the thread routine further. |
| T4fs19 VscodeInstalled. | OWNER | The engine copy of the installed VS Code extension is 1.70.0: reload the window. |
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

## Carried to 2.8 (RACE27)

| What | Class | Next step |
|---|---|---|
| The field repository commands and the GUI tools (dl-console, view host, URI handler, LSP switch, rule editor, field repository editor) still make folders with TDirectory.CreateDirectory / ForceDirectories: two processes that make the same new folder at the same moment can lose one of them. | DESIGN | Use CreateFolderIfMissing there too and add them to the `hyg` guard. |
| A Paradox data module that is killed while it works in its short folder (only with a deep temp folder) leaves `dlpdx-*` under the local application data. | DESIGN | Sweep old `dlpdx-*` folders at the next open. |
| t4e2 FeaturegenTests `a summary line (the runner did not crash)` with exit=-1 on a loaded machine: the program needs about 150 to 500 s for this one fixture and the tester ends a child after 600 s. Seen in a 4-shard run at full CPU; alone 197 of 197 (same sources, and on 9d0e3b2f5). | LOAD | Run the area alone; give this twin a longer limit. |
