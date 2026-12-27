# DLTester known issues at the 2.9 freeze

Status: frozen for 2.9.0. The numbers of the final battery are added when it has run on the release engine.

Classes: ENV (machine), LOAD, XTEAM (another repository), DESIGN (known limit), BYDESIGN, OWNER.

## Not run or red for a known reason

| What | Class | Next step |
|---|---|---|
| T4fs19 YadfMirror; v169allowfix ReviewMarkerMirrorIdentical (the same copy). | XTEAM | Copy ReviewMarker.pas to the YADF repository again. |
| T4fs19 VscodeInstalled. | OWNER | The engine copy of the installed VS Code extension is 1.70.0: reload the window. |
| v260guidesk26 OwnStation_HoldsTheProgramsOfTheDriver and, in most runs, VclProgram_ClosesAndLeavesNoAtom. Edge, WebView2 and a monitor program keep the unnamed window station alive since the sign-in, so it never becomes empty; about 2490 names of killed programs are in it, and a new program that gets a used process id leaves the old name behind. Table listed before and after 6 runs: new names only from the test that kills on purpose. | ENV | Sign out and in. A station with a name needs administrator rights. |
| `areareg` in a battery that is run in parts names the areas of the other parts, and v210celog, whose tests run under v170console. | BYDESIGN | None. |
| `areareg` names v169ttreconview (0 tests ran). All its 15 checks skip under `--own-station`: a click selects a grid row only in a grid with the focus. | NOT RUN | The Reconcile tab is not proved by a battery with `--own-station`. It needs one run on an interactive station; no entry in AREAREG-ALLOW.tsv. |
| t4fs6 V152AsyncHover (hover within 300 ms), V152Hovercap (check-init --max-seconds 2). | LOAD | Red once at 100 % CPU; the hover test is green in 12 of 12 single runs. Repeat both on a quiet machine. |
| t5cs3 LspNonblocking C6 ("the engine was sent $/cancelRequest for the superseded id"). The client sends no cancel when the answer is already in; under load the test stub answers before the test cancels. Green 3 of 3 alone. | LOAD | The test is rewritten for 2.10. |
| t5cs3 ProcrunStanddown S1 (4 checks). The plugin asks a run once to stop; when the pipe of that run is not open yet, the request fails at once and is not repeated, and the run is ended after its 10 seconds of grace. The test asks after 1.5 seconds, and under load the test program (320 MB) needs about as long to start. Red 4 times, then green 3 of 3 with the same program. For a user: a run cancelled in its first moment is ended hard after 10 seconds. | LOAD | Repeat the request until the pipe is open. 2.10. |
| v220d01 PipemodDefaultsCheck.V1 when the pipeline modules are not staged beside the engine. | SETUP | Run build\build_pipemod_all.bat <engine dir> before the final battery. |
| t220psfhelp ExeFreshness (2: the exe in third_party\dll-win64 and the one in src\cli). | BYDESIGN | The check compares file times. dll-win64 holds the previous release until the deploy; the exe in src\cli is older than sources that a later checkout wrote again. |
| t170i `a foreign-target closure writes nothing under the temp folder` and t4ds7 `outline of an indexed path made no temp DB`, only with a test engine that carries EurekaLog (every `-NoStage` build): EurekaLog itself writes four files to the temp folder at start. | BYDESIGN | Build the engine for the final battery with `DL_ENGINE_EL=0`. |
| A test with an embedded Firebird (seen: v260ormsave26, 5 reds) fails with "Timeout when waiting callback from other process" while other Firebird processes start or end. Firebird keeps one user mapping per machine (C:\ProgramData\firebird\fb13_user_mapping); a private lock folder does not separate it (KNOWN-ISSUES-2.2). | ENV | Repeat the area alone; v260ormsave26 is then green (9 of 9). |
| v171docfix FindingsMapSkipsTheRow fails when the temporary folder of the run is deep: the test path then has more than 260 characters. | ENV | Run it with a short TEMP folder. |
| ps2602b (BDE) and the Paradox runner run alone, one at a time, never inside a batch. | BYDESIGN | None. |

## Known limits of the engine

| What | Class | Next step |
|---|---|---|
| A unit with extremely deep nesting ends `index`, `lint` and the language server with a stack overflow; an index run then loses the other files of that run too. Smallest failing case: about 15000 levels of the syntax tree. Deepest real unit measured: 818. 2.8.0 does the same. | DESIGN | Leave such a generated file out of the project. |
| `lsp --proxy --merge-hover`: when a file is edited in the short time while drag-lint still computes a hover in it, the drag-lint part of that hover can be shown again at the same line and column, although the text there has changed. Display only. Reproduced in a test that holds the hover job at that point; 2.8.0 has the same code. | DESIGN | The next edit or save of the file makes it right. 2.10. |
| The rule `secret-read-not-decrypted` (OFF by default) ends `lint` or `lint-all` with a stack overflow, and no report is written, when a file has an apostrophe without a partner for about 160 KB. Seen on generated C++ `.inc` files in a project folder, never on Delphi source. 2.8.0 has it too. | BUG | Leave the rule off, or exclude the folder. Repaired for 2.10. |
| `format` can say "Declined: left unchanged" (and show no difference with `--diff`) for a file that it formatted: a result field is not cleared. Only the message is wrong. Not seen with 2.9.0 itself, only in a later build. | BUG | 2.10. |
| A routine that lazily creates a unit-level object and then adds to it has no `g` witness. Never stored effect-free. | DESIGN | Do not treat the creation as a memo when the same routine writes through the object. |
| 2.8.0 cannot open a field repository that 2.9 has moved to schema 14. | BYDESIGN | Keep a copy before `repo migrate`; use 2.9 on every machine that opens the file. |
| A variable that is assigned on some paths only is reported by `maybe-used-before-assignment`, which is off. `used-before-assignment` reports it only when no path assigns it. | DESIGN | Switch the rule on for the project. |
| `taint-sql-injection` is off: 9 of 44 findings read were right after its repair; many of the others are table names from the database catalogue. | DESIGN | Switch it on for a program that takes text from outside. 2.10. |
| A data module without a global variable: `unit-missing-from-uses` asks for its unit and `unused-unit-in-uses` calls the same unit unused. | DESIGN | Mark the uses line with a review. 2.10. |
| `extract-interface --own-unit` turns a file with mixed line ends into CRLF from end to end; the text stays right. | DESIGN | 2.10. |
| `document --strip` and `document --only-stale` write nothing into a UTF-16 file, and do not say so. | DESIGN | 2.10. |
| `change-signature`, `extract-interface`, `extract-superclass` and `rename` refuse a type or routine whose name has characters outside ASCII. Nothing is written. | DESIGN | 2.10. |
| `reconcile-project` does not see that a unit is missing from the project when its name has characters outside ASCII and the file that names it is ANSI. | DESIGN | 2.10. |
| `document` writes a wrong `Calls:` line for names with characters outside ASCII in an ANSI file. The source text itself stays right. | DESIGN | 2.10. |
| Two programs that name one settings file in two ways (a mapped drive, a short name, a network name) do not share its lock. | DESIGN | Use one spelling. |
| Two programs that change the same list of the lint configuration (the disabled rules) at the same moment: the later one wins. | DESIGN | None. |
| `parameter-always-same-value` does not know that a call inside a wrapper of a Windows routine is bound to the Windows declaration. | DESIGN | 2.10. |

## Known limits of the ORM generator

| What | Class | Next step |
|---|---|---|
| Generated Save / Load of text in a CHAR / VARCHAR CHARACTER SET OCTETS column still fails (-338) or reads other characters when the repository holds neither its character set nor sub type 1 (a repository below schema 8, or never refreshed since). | DESIGN | Run `repo migrate` and `repo refresh-schema`, then `repo update-orm`. |
| Text in OCTETS uses the Windows ANSI code page: a character it lacks raises ERangeError on Save; bytes written on a computer with another code page read as other characters. | BYDESIGN | Use a UTF8 column for such text. |
| Loading a NULL text or VARBINARY and saving it stores an empty value instead of NULL, as for every string column. | BYDESIGN | A decision on NULL semantics of the generated units. |
| `repo ddl --none-record`: a none record whose own foreign key points to a parent without a none record gets no warning; phase 3 then fails and names the key. | DESIGN | Add a none record for that parent too. |
| `repo update-orm` with 2.9 over an older unit of a MODIFIED table: a domain binding that was written into the unit by hand is not carried over. | DESIGN | Name the binding with `--domain-bind`. |
| `repo update-orm` leaves a unit with a character above 127 unchanged and says so. | BYDESIGN | Save the unit without it, or change it by hand. |
| `repo regen-plan` writes SQL as 7-bit ASCII: a character above 127 in a literal or a comment of the DDL becomes `?`. | DESIGN | Correct the plan file by hand before it runs. |
