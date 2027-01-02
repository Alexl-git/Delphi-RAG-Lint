# Using drag-lint with your AI agent (MCP + CLI)

> Code intelligence for Delphi: explains, checks, documents and refactors your projects.

> Windows-only, RAD Studio 13 / Delphi 13 focus.
> Feedback shapes it ? see warnings at the bottom. Suggestions welcome:
> https://github.com/Alexl-git/Delphi-RAG-Lint/issues
> Windows-only, RAD Studio 13 / Delphi 13 focus.
> Suggestions welcome: https://github.com/Alexl-git/Delphi-RAG-Lint/issues

drag-lint builds a **symbol-exact index** of your Delphi/Pascal code. Instead of your AI
reading whole `.pas` files, it asks the index for the symbol or context it needs: AST-exact
(no string-literal, comment or backup-copy noise) and far fewer tokens. The index is read
through the **MCP tools** (52 of them) or the **command line**, never by opening the
`.sqlite` file: its layout changes between versions, the tools and verbs are the supported
way in. Section 3 lists the tools, section 2 the command line in full.

## Paste this to your AI

> This Delphi project has a drag-lint index. Ask the index; do not read whole `.pas` files
> first and never open the `.sqlite` file. Use the `drag-lint` MCP tools when they are
> registered; otherwise run the same question on the command line:
> `drag-lint <verb> --db <db>` (find `<db>` with `drag-lint resolve-dbs --in <file.pas>`).
>
> | Question | MCP tool | Command line |
> |---|---|---|
> | Where is `X`, its signature | `find_symbol` | `query --name X` |
> | Who calls `X` (bare name: `Bar`, not `TFoo.Bar`) | `find_callers` | `query find-callers --name X` |
> | Where is `X` read, written, used | `find_usages` | `usages --name X` |
> | What does `X` call | `find_callees` | `find-callees --name X` |
> | What breaks if `X` changes | `get_impact`, `get_neighbors` | `impact --qname Unit.TType.X` |
> | What runs after `A`, through messages and timers too | `flow` | `flow --from A --only-project` |
> | What starts `A`, back to the timer, click or message | `flow` | `flow --to A` |
> | Where can threads of this project deadlock | `flow` | `flow --deadlocks` |
> | Call path from `A` to `B` | `shortest_path` | `call-path --from A --to B` |
> | Hot spots (god nodes), the group of units a unit belongs to, graph size | `god_nodes`, `get_community`, `graph_stats` | `report --json`, `communities --json` |
> | Understand or change `X` (use the qualified name) | `get_context_bundle` | `context --task "modify Unit.TType.X" --format markdown` |
> | Members of a type / one body | `get_surface` / `get_slice` | `surface --qname ...` / `slice --qname ...` |
> | What is in this file | `outline` | `outline --in F.pas` |
> | Which unit goes in `uses` | `find_unit` | `find-unit --name X --in F.pas` |
> | Where does this message, caption or SQL text come from | `search_text` | `query --text "<phrase>"` |
> | Who uses unit `U` | `get_unit_usage` | `query unit-usage --unit U` |
> | Who implements an interface, DI and form events | `get_implementors`, `get_wiring` | `implementors --target IFoo`, `wiring --qname IFoo` |
> | Raise / handler sites | `get_exception_facts` | `exception-facts --target X` |
> | Type under the cursor | `get_type_at_position` | `typeat F.pas:L:C --db <db>` |
> | Syntax check without the compiler | `run_ast_checks` | `check-ast F.pas --db <db>` |
> | Lint one file / the whole project | `lint` / (CLI only) | `lint F.pas` / `lint-all --db <db>` |
> | Rename | `rename_symbol` with `dry_run` first | `rename --kind symbol --name Unit.X --to Y` (previews; `--apply` writes) |
> | Anything else (a join, a count) | (CLI only) | `sql --query "SELECT ..." --db <db> --json`; run `schema --format json` first |
>
> Rules that avoid silent zeros:
> - Exit code `1` of a read verb means "answered, nothing found", not an error. `lint` / `lint-all`
>   exit `1` when findings survive. Never report a per-file `lint` as "clean": the project-wide
>   rules fire only in `lint-all`.
> - A `modify X` bundle with no `## Impl slice`, an empty class surface, or zero callers for a
>   symbol you know is called is a defect: say so, do not treat it as a small answer.
> - Read a source file only after `outline` / `get_slice` named the lines, and only that range.
>
> **When an answer looks stale or short.** A `note: N of M indexed file(s) changed since this
> index was built` line, or an empty answer for something you just wrote, means the index is
> behind the source. Call `index_status` (CLI: `drag-lint info --db <db>`): any verdict other
> than `current` (for example `files-changed`) comes with a remedy line. Then call `reindex` with the project's
> `.dproj` (CLI: `drag-lint index --project X.dproj --db <db>`, incremental, parses only the
> changed files) and ask again. A refusal that names `--rebuild` is the owner's decision. Do
> not fall back to grep silently: say what was asked, what came back, and that you reindexed.

---

## 0. Common questions -> command

The fastest command for each question people actually ask. This table is also the
first thing `drag-lint --help` prints, and it lives in `README.md` too;
the three must agree (see the DOCS-IN-SYNC rule in `CLAUDE.md`).

| Question | Command |
|---|---|
| What is in this unit? | `drag-lint outline --in <U.pas> --db <db>` |
| Is this report still true? | `drag-lint compare --in <U.pas> --line <L>` |
| Which unit declares `X`? | `drag-lint find-unit --name X --in <U.pas> --db <db>` |
| Where is `X`, what is its signature? | `drag-lint query --name X --db <db>` |
| Who calls `X`? | `drag-lint query find-callers --name X --db <db>` |
| Who calls `X` in all my projects? | `drag-lint query find-callers --qname Unit.X --group all` (`X` may be an RTL / VCL routine; or a group of the manifest, or a .groupproj; 2.8) |
| Which program handles the command this one sends? | `drag-lint query border-links --group app --name cmdLoad`; unknown constants: `query border-links --candidates --group app` lists likely ones with the manifest line and writes nothing (2.8) |
| Change `X` without reading the file | `drag-lint context --task "modify <Unit.TType.X>" --db <db> --format markdown` |
| Is unit `U` part of project `P`? | `drag-lint query --name U --db <P.sqlite> --exact` |
| What are the members of a type? | `drag-lint surface --qname <Unit.TType> --db <db>` |
| Where does a DOC COMMENT say this? | `drag-lint query find --doc-contains "<phrase>" --db <db>` |
| Which DECLARATIONS say this? | `drag-lint query find --decl-contains "stored IsFontStored" --kind property --db <db>` |
| Where is this message / caption / SQL? | `drag-lint query --text "<phrase>" --db <db>` |
| Find by meaning / doc prose (name unknown)? | `drag-lint query --concept "<words>" --db <db>` |
| Which files reference unit `U`? | `drag-lint query unit-usage --unit U --db <db>` |
| Which database covers this file? | `drag-lint resolve-dbs --in <U.pas>` |
| Re-hash a stale review marker? | `drag-lint allow <U.pas> --fix-line <L> --fix-rule review-marker-stale --apply` |
| What is wrong with this file? | `drag-lint lint <U.pas>` |
| ...with the whole project? | `drag-lint lint-all --db <db>` (`--library-db <lib>|none` names the library; a missing file refuses) |
| ...only on what changed since a revision? | `drag-lint lint-all --db <db> --changed-since <rev>` (git or hg; refuses with exit 2 instead of guessing: unknown revision, no working copy) |
| Record that a finding was reviewed | `drag-lint allow <U.pas> --fix-line <L> --fix-rule <id> --apply` (re-stamp after re-reading: add `--reason "REVIEWED <yyyy-mm-dd> <why>"`; one quoted string, never split at a comma); exit 1 when lint reports no such finding on the line. A stale marker is re-hashed in place with `--fix-rule review-marker-stale --fix-line <marker line>` (reason kept, REVIEWED stamp dropped). |
| Repair what the linter can repair | `drag-lint lint-all --db <db> --fix` (preview), then `--fix --apply` |

> **A git worktree is a different project, on purpose.** The manifest keys on the
> absolute .dproj path, so a worktree (e.g. C:\work\wt\feature\src\App.dproj)
> resolves to out-of-scope and never to the main checkout's DB: mapping it onto
> the main DB would answer with the wrong tree and let another checkout's index writes land in
> the shared DB. Index a worktree into a COPY: drag-lint index --project <wt>\...\x.dproj --db <scratch.sqlite>,
> or give it a private manifest section via --config. Reads of the main checkout
> (the folder the manifest section names) resolve normally.

> Since 2.8 every verb given a `--db` that is not there also writes a stderr line with the path and `resolve-dbs`; a placeholder (`<db>`) exits 2; `link-orm`, `import-log` and `reconcile-project` no longer make an empty database there.
>
> **Pass only databases `resolve-dbs` printed.** An explicit `--db` that does not
> exist is exit 2, never a narrower answer: the verb names the path and its
> position on stderr and returns nothing. Match on the EXIT CODE, not the prose.
> Omitting `--db` is safe for the verbs that resolve a manifest set (`query`, `find-callers`, `lint-all` ...) -- the manifest resolver drops absent files. **`usages` is the exception**: `usages --name X` with no `--db` is exit 2 ("usages does not read the manifest"); pass the `--db` that `resolve-dbs` printed, or `--in <file.pas>`, which finds the unit's project and database (no index: prints the command, exit 2; two projects: names both, exit 2; no project: library unit on an assumed platform, unless it uses units the library lacks).
> **First use of a project (1.44).** A verb that needs the project's own index and finds none at its proper path (the manifest owner, else `<project dir>\_D-RAG\<base>.sqlite`) builds it fresh when `--project <x.dproj>` names the project and no `--db` was given, and says so on ONE stderr line; `--no-create` skips that. It never builds with an explicit `--db`, with no project known, or from a private engine copy (anything not under `third_party\dll-win64`, Program Files or LocalAppData\Programs, or with `DRAGLINT_NO_AUTOCREATE=1`); two creators cannot race (an exclusive `<db>.creating` lock: the loser builds nothing). `resolve-dbs` stays read-only: it marks EVERY missing path on stderr (`NOTE: <path> (missing) -- not built yet; build it with: <command>`) and leaves stdout the bare path list. `usages --in <file>` finds the project itself and follows the same rule; the `lsp` and `serve` servers never build.
> With `--project` and no `--db` (a `"db"` in `.drag-lint.json` counts as an
> explicit `--db`), readers resolved through the consumer DB list open ONLY that
> project's own index (its exact manifest section, else
> `<project dir>\_D-RAG\<base>.sqlite`) plus the platform library; with no index
> of its own such a reader prints `NOTE: no index owns ...` (or names the
> claiming sections) and consults no other project's DB. Two exceptions:
> `outline --in F --project P` also opens the DBs that hold or folder-match
> `F` (siblings included), and `lint`'s `dl:shared` check opens the sibling
> projects a shared unit declares, on purpose.
> `index` (given `--project` or a `.dpr`/`.dproj`) and `refresh-findings` write
> to that same own index and refuse, naming both, when two sections claim the
> project. `compile-check` caches only into an explicit `--db` or the project's
> unique manifest section, and otherwise reports without caching.
> A MALFORMED manifest (beside the exe, a local `.drag-lint.json` -- its
> defaults keys included -- or `--config`) makes the write verbs exit 2:
> `index` (even with `--db`), `index --all`, `refresh-findings` without `--db`,
> `register-project` (and `purge-locals` when the bad key is in `.drag-lint.json`,
> which may be what named its `db`). Every path prints the same line,
> `ERROR: <verb>: refusing to write -- the manifest could not be parsed: <file>:
> <key path>: expected <type>, got <type>` -- a write never falls back to the
> part that did parse. `compile-check` compiles and reports but caches nothing.
> Read verbs print `WARNING: could not parse config at <file>: ...` once and
> carry on.
>
> **Output encoding (every verb, stdout and stderr).** The default is 7-bit ASCII:
> each non-ASCII UTF-16 code unit is written `\uXXXX` (lower-case hex; a character
> outside the BMP is its surrogate pair), which inside `--json` is the JSON escape
> itself, so a JSON reader gets the exact string back; in text output it is
> reversible unless the original held a literal backslash-`u`-four-hex sequence.
> ASCII output is byte-for-byte what it always was. `--output-encoding utf8` or
> `utf16` writes UTF-8 / UTF-16LE instead (no BOM); `"outputEncoding": "utf8"` in
> `.drag-lint.json` sets it when the command line does not; any other value is an
> argument error (exit 3). Files a verb writes (`--output`, reports) obey it too. When an ascii run turns non-ASCII characters into `\uXXXX` escapes it prints ONE stderr warning naming the count and how to switch (`--output-encoding utf8`, or `"outputEncoding"` in `.drag-lint.json`); a JSON file written with `--output` then also carries a leading `"lossy_output": N`. Text reports (`implementors --output` included, since 1.44) follow `--output-encoding` and never carry a BOM; files whose FORMAT fixes the encoding (the manifest and other JSON written by `WriteJsonFileAtomic`, `compare` HTML) are UTF-8 without BOM whatever the option says.
> Non-ANSI characters in paths are stored in the index intact (they were `?`
> before 2026-10-26).
>
> User defaults (1.69): `--no-user-defaults` (every verb), env `DRAGLINT_NO_USER_DEFAULTS=1`
> (inherited by `index --all` workers), a file `drag-lint.no-user-defaults` beside the exe, or
> `"settings": {"ignoreLocalConfig": true}` in the engine's own `drag-lint.json` make the engine
> read no `.drag-lint.json` above the working directory. Use one of them for every engine copy
> (lanes, A/B runs) so a `.drag-lint.json` in a parent folder cannot choose its `--db`.
>
> Rule isolation (2.4, wider in 2.7): a rule that raises costs only its own findings for that unit; see
> `rule-skipped-error` under the exit codes below. The test seam: env `DRAGLINT_TEST_FAULT` holds the rule ids that raise,
> comma separated (`<id>/<exception class>` picks the class; `EStackOverflow` fills the stack, `EStackOverflow.Small` with small
> frames, `EStackOverflow.Lost` so that it cannot be repaired). `internal-test-crash` in it turns on an internal project rule
> that commits one deliberate access violation; that id is no catalogue rule: it is absent from `rules --json`, the rule
> counts and every `--enable` sweep. Never set the variable outside a test.
> A stack overflow inside a rule is such a failure too (2.15: in the 32-bit engine as well; before, it ended the run with
> `FATAL: EStackOverflow` and no report). When the stack cannot be repaired, the run starts again without that rule, or its
> group, on that file, and says so on stderr.
> A rule that runs in a small group is recorded the same way; when the whole group fails, one line and one row name all its rules.
>
> Engine isolation (1.70): `"isolated": true` at the top of the engine's own `drag-lint.json`
> (beside the exe) is the FULL switch -- no walked-up `.drag-lint.json` AND no `%APPDATA%`
> manifest (layout v2); only `DRAGLINT_MANIFEST` / `--manifest` can replace that file.
> `manifest where` shows `local: ... (ignored (isolated))`. Fail closed (2.2): an `isolated` key under `settings` or not a JSON boolean (`"true"`) is treated as `true` with a stderr warning naming the file and the fix. A copy that is neither the deployed build (`third_party\dll-win32|dll-win64`) nor isolated REFUSES to write (`index`, `repo migrate --apply`) a db a `.drag-lint.json` `db` / `project` key chose: exit 2, nothing written; pass `--db` explicitly. Library Studio:
> `"settings": {"studio": "37.0"}` names the BDS key for every project (beats a `.dproj`
> ProjectVersion; `--target-compiler` beats it); unset = BDS 37.0 when registered, else the
> newest installed BDS. `index` prints `Library path: BDS <key> (<why>)` when it is not 37.0.
>
> **The same applies to a `--db` that exists but is at an OLD SCHEMA** (exit 2,
> reason and both migrate commands on stderr). A stale index cannot answer, so it
> is refused rather than skipped -- reindex it (`index --project <x.dproj> --db
> <db>`, or `index <dir> --db <db>` for a library index) or drop it from the list.
>
> **Exit codes of the read-only verbs follow grep -- `1` is an ANSWER.**
>
> | code | meaning |
> |---|---|
> | `0` | answered, with results |
> | `1` | answered, and the answer is EMPTY or NOT FOUND -- `query --name/--qname/--text/find`, `query find-callers`, `find-callees` (a routine that calls nothing, since 1.52 -- GitHub #17), `ancestors`, `descendants`, `context`, `call-path`, `reverse-calltree`. A valid result, not an error: a shell tool that reports a non-zero exit as a failure is wrong here |
> | `2` | usage error (including an unknown `callgraph --format`), or a `--db` that is missing or at an OLD SCHEMA -- nothing was answered. Also `sql` stopped by its `--timeout-ms` cap (1.52, GitHub #17; was 1), a manifest-resolved list whose EVERY database is stale, and an index that does not cover the asked path (`lint-tree` on an empty index answers "does not cover", exit 2 -- not 0). From 2.7 also a source or settings file that stays locked by another program (`3` before; see below) |
> | `3` | FATAL: an unrecognised flag, a word without a flag that the command does not read (2.16; it was ignored), or an unexpected exception (message on stderr); also a stdout pipe the reader closed early (`| head`; since 2.11 one plain sentence on stderr, no FATAL line) -- a truncated run never exits 0, so pipefail / CI cannot read it as clean |
> | `10` | the program cannot work at all (2.12): `tree-sitter.dll`, one of the two grammars or `sqlite3.dll` is missing, damaged, from another version or for the other bitness. One message on stderr names the file; stdout is empty, also for `lsp` and `serve`. No window opens |
>
> Measured table per verb: docs/wiki/exit-codes.md (tested).
> These answer `0` even when empty: `usages`, `outline`, `ambiguous-calls`, `query name-like|type-usage|unit-usage`, and `sql` (zero rows is exit `0`, owner ruling 1.52 -- the one exception to the grep convention among the query verbs).
> `lint` / `lint-all` use the opposite polarity: `1` = findings survived (see `--fail-on`). With `--fix --apply`: `0` = every change was written, `1` = a change was refused or left out (2.16; it was `0` for a refused rename and others). Read the text for what was written. `document` / `document-all --apply` likewise: `1` = a comment was refused, the others are written (2.16).
> A source file that exists but cannot be opened (locked by another process, no access) is skipped and named on stderr (`drag-lint: notice: unreadable-files -- SKIP <path>: ...`; notice row `unreadable-files`); the other files are linted, and a run that would exit 0 exits 2.
> A rule that raises an exception (2.7) costs only its own findings for that unit, in `lint`, `lint-all`, `lint-project`, the language server and the MCP server. stderr says `rule <id>: skipped for <file> (<class>: <message>)`, and the `--json` array holds a `rule-skipped-error` row marked `"kind": "notice"`. Every other rule reports, and a run that would exit 0 exits 2. A rule that runs out of memory is skipped in the same way (2.20), and the run ends with exit 3. A broken database, an index that is too old and unreadable settings still end the run. A rule that runs over its time budget (`rule_time_budget_ms`) on a file makes the run incomplete in the same way (2.8): the count line ends ` -- incomplete: N rule(s) not finished in time on M file(s): <rules>`, stderr names the rules, the `--json` array holds a `rule-skipped-budget` row per file (`"kind": "notice"`, `skipped_rules`, `"incomplete": true`), SARIF has `invocations[0].properties.incomplete`, and a run that would exit 0 exits 2.
>
> From 2.7 this holds for every command. The engine waits up to half a second for a locked file (one second for a settings file, three seconds in one run), then:
>
> - Commands that answer over many files (`lint`, `lint-all`, `lint-project`, `query`, `usages`, `syntax-count`, `todos`, `metrics`, the `bookmarks` list) go on without the file. It is named on stderr and in the `--json` document: an `unreadable-files` row at the end of an array, the member `unreadable_files` in an object. The exit code is not 0.
> - Commands that need the file (one routine, a rename, a project's settings, `index`) stop with `error[unreadable-file]: ...` (one JSON object on stderr under `--json`) and exit 2.
> - A settings file that cannot be read (`drag-lint-lint.json`, a baseline, a rule file, `drag-lint-project.json`) stops the run with `error[unreadable-settings]: ...` and exit 2. Nothing is linted with other settings than yours.
> - The servers (`lsp`, `serve`) wait anew in every request and go on running. MCP: the answer of the tool names the file (a row or the member `unreadable_files` in a JSON answer, a last line in a text answer); a tool that needs the file answers `isError`. LSP: one `window/showMessage` warning per file and request, never a diagnostic.
> - Before 2.7 the second and third kind ended with `FATAL` and exit 3 (for example `index` with a locked source or project file). A script that tests for 3 there has to test for 2.
>
> Under `--json` stdout holds the document only: lines for a person (`ERROR: ...`, `Database not found ...`) go to stderr. The exit code did not change.


**The traps, because each one turns a correct command into a silent zero:**

* `find-callers` matches the **bare member name**. `--name TFoo.Bar` returns 0;
  `--name Bar` returns the call sites.
  The 0-caller hint says so and names the bare name. A property getter/setter (`GetFoo`) is also 0 in the plain form -- the default
  stays name-based -- and its hint points at `usages --rw`, which lists the readers and writers of a member, plain backing fields included (`find-callers --resolved` still reaches it through the property).
  `usages` counts a qualified call `FHost.Feed(x)` once (it used to count the stored call + member-access pair twice). A field given to a routine the index does not know (`Show(Order.Total)`) has the access `maybe by reference` and is listed with the reads; only a proven `var` / `out` parameter counts as a write (2.8).
  `usages --scope symbol|project|group|everywhere` (1.52): the default `symbol` answers the declaration a position (`--in F --line L --col C`) or a qualified name is bound to, in this project; `project` every object of the name in this project (a bare `--name` with no position; `symbol` and `project` skip a `library-*.sqlite` database unless every `--db` is one), `group` the name in every project of `--group <x.groupproj>`, `everywhere` the name in every index the manifest knows. The IDE (Find Usages submenu + panel scope box), the LSP references (`dragLint.usagesScope`) and the MCP `find_usages` tool use the same four words.
  `usages` / `impact` / `find-callers` (1.67): a component bound from another .dfm (`DataSet = dmMain.qryCust`) is a usage -- group `dfm_bindings`, impact `dfm bindings: N in M .dfm file(s)`, find-callers rows `[dfm]` (exit 0 when only .dfm files bind it).
  2.13: a component whose name is the text of a string (`FindComponent('Page1')`, an array of names) shows `named in a string: N` with the places -- usages JSON `named_in_strings`, find-callers JSON kind `named-in-string`, impact `named_in_strings`. Check it before you remove a component.
* lsp edges (2.2, experimental): after `typefacts`, the next `index` binds the call sites its own resolver left unbound from the
  DelphiLSP answers (last stage `lsp-edges`). `find-callers`, `usages`, `impact`, `context` and the MCP tools include them, tagged
  `[lsp]` (text) and `"resolved_by": "lsp"` (JSON; `impact`: `[lsp: N]` / `lsp_callers`); `--dl-only` (MCP `dl_only: true`) answers
  from the DL edges alone -- the answer that is identical on every machine. [Wiki](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lsp-edges)
  `lint`, `lint-all` and the charts (`ask`) read lsp edges too: each run prints `edges: dl N, lsp M, facts coverage X %` on stderr
  (`--json`: a `lint-edges` note row with an `edges` object, once lsp edges or facts are in play), a finding only an lsp edge makes ends in `[lsp]` (JSON `"via": "lsp"`),
  a `--baseline` or a `pr-report --previous` bundle of the other edge mode (`dl` / `dl+lsp`) is refused (exit 2), and `--dl-only`
  works on all three -- use it in CI. Since 2.4 `--dl-only` also keeps the typefacts sidecar from the typed rules (no DelphiLSP
  data reaches a rule or a chart); a run that read type facts is mode `dl+lsp` and tags the findings only the facts make `[lsp]`.
* `find-callers` also reports interface dispatch (RB-5): a method reached only THROUGH an interface method it implements
  lists those sites as a separate `via <IFoo.Bar> dispatch` group; `--json` rows gain `via` (the interface method),
  `via_kind` (`interface`) and, when the `implements` edge is ambiguous, `via_edge`, all placed before `resolution`.
  `impact` lists an interface method's implementors (`--format json`: `implementors`, `via_dispatch` [of via, kind, sites]),
  `context` adds `## Callers via interface dispatch` sections (JSON: a `via_dispatch` array of `{via, kind, sites}`), and `call-path` follows an interface method to its implementors.
* `implementors --target <IFoo|IFoo.Bar|TFoo|TFoo.Bar>` is the interface report (1.40): which classes implement an
  interface and how (`lists` / `via` a derived interface / `inherited` / `delegated` by an `implements` property), which
  method answers an interface method in each class (resolution clauses `IJob.Execute = RunJob` included), the call/read/write
  sites of an interface member (attributed to the member, RB-5), a class's interfaces and what answers each member, and for a
  class method the members it answers (`--uses`: the sites reaching it). `--json` = `implementors/1`; `--format dot|mermaid`;
  `--library-db` adds library implementor counts (`--include-library` lists them). Chart: `ask implementors`; on a name that several symbols have it exits 1, `implementors` exits 2. `query implementors` is an alias of the same verb (same flags and exit codes; `--name` is accepted for `--target`). MCP: `get_implementors`.
* `find-unit` for an **RTL / VCL / third-party** symbol needs the **platform
  library** database (`resolve-dbs --platform win64`), not a project DB - a
  project DB holds only that project's own units.
* `query --name U --exact` against a **project** DB answers MEMBERSHIP in both
  directions: a project DB is exactly the compile closure, so a miss is a real
  answer, not a lookup failure.
* `query unit-usage` without `--in` (`--limit N`: the first N importers, full counts kept) answers the project-wide question (which files
  reference the unit, and which merely IMPORT it); with `--in` it answers about one
  file. Its candidate set is the uses graph, since in Delphi you cannot name an
  export without a uses entry. For an RTL/VCL/third-party unit whose exports live
  in the platform library index, the project DB alone still answers the
  project-wide form: you get the importer list with the `uses` line, and an
  explicit note that reference counts were NOT computed -- never `DEAD IMPORT`,
  which without the export surface would be an artefact rather than a fact. Pass
  the library DB as a second `--db` for the breakdown. The `--in` form still
  exits 2, because "which of U's exports does this file use" is unanswerable
  without U's exports.
* `query --text` searches **string literals, DFM, SQL and COMMENT PROSE** -- `//`,
  `{ }`, `(* *)` and `///`. It still does NOT search source text (identifiers,
  declarations); use `query find --decl-contains` for a declaring line.
  Narrow with `--kind literal|const|resourcestring|format|comment|doc|dfm-prop|sql-exception|sql-joined|name-ref`;
  `--kind literal` reproduces the behaviour from before comments were indexed.
  SQL built over several `SQL.Add` lines or a `SQL.Text` / `CommandText` concatenation is also
  stored JOINED, so a phrase spanning the lines matches (`--kind sql-joined`, also under `--source sql`).
  A parameter or field named through a constant (`ParamByName(FLD_X)`, `FieldByName`, `FindParam`,
  `FindField`) answers the constant's VALUE: each `const` hit is followed by those call sites
  (`--kind name-ref`, text `FLD_X = value`; matched by the constant's name).
* `lint <file>` is a strict **subset** of `lint-all`: project-wide rules
  (unused-public-symbol, unused-unit-in-uses, the uses-edge and duplicate-global
  rules) can only fire in `lint-all`. Never report "clean" from a per-file run.
* `context` wants the **fully qualified** name - `Unit.TType.Member`. It is about
  60x leaner than reading the source files; add `--full-surface` only when the
  task is about a form's components, DFM or event wiring.
* A `note: N of M indexed file(s) changed since this index was built` line means
  **reindex first**. The answer may be stale.
  The note is on **stderr**, never inside a JSON document. The object envelopes of
  `reverse-calltree`, `butterfly`, `callgraph`, `sql`, `schema` and `deps-report`
  also carry `"stale": true|false` and `"stale_files": <n>`, so a consumer can
  surface staleness without reading stderr (`stale` is `false` for an index too
  old to carry the freshness stamp, exactly as the note is silent then).

  `lint-all --json` (and `--format json|sarif`) writes NOTHING to stderr on the success path (no
  progress lines, no control-channel line, no scope notes), so a `2>&1` capture is still one
  parseable document; errors and warnings stay on stderr. Run notices add one stderr line (`drag-lint: notices: N ...`); `--quiet` drops it.

  lint-all --json can also end with a run-level NOTE row, not a finding: rule `library-rules-not-run` (severity `info`,
  empty `file_path`, `reason` = `no-platform-library`, `rules` = {id: `not-run` or `degraded`}), written when no platform
  library is attached and a library-dependent rule was wanted (`--library-db none` writes no row). It takes no part in
  `--fail-on`, the baseline or the exit code. A consumer that counts or iterates the rows must skip it by its `rule` id
  (the same goes for the `third-party-skipped` row), never by position.
  Since 2.5 a run notice `program-file-rules-not-run` (in `--notices-file`; same shape, `reason` = `no-program-file`, `rules` = {id: `not-run`})
  is written when the index holds no program file (.dpr) and unit-used-by-no-unit, init-order-hazard or
  finalization-after-dependency was wanted: those rules start at a program file, so a folder / library / section index
  cannot run them (a project index can). The console prints the same note, the report has the line and the summary a
  ` -- N program-file rule(s) not run (no .dpr)` suffix. Skip the row by its `rule` id like the others.
  Since 2.0 a second note row, `shared-unit-checks-withheld` (same shape, `reason` = `sibling-index-not-current`,
  `rules` = {id: `withheld`}, `projects` = {project name in lower case: checks withheld}), is written when an unused-symbol
  check on a unit that other projects list could not be decided because the index of one of them is missing or not fresh.
  A drop in unused-global / unused-public-symbol findings beside this row is not a fix: reindex the named projects and lint
  again. Skip it by its `rule` id too; the report has the same line and the summary a ` -- N check(s) on shared units
  withheld` suffix.

Add `--json` to any query for machine-readable output.

A symbol row carries `directives` (schema v22): every routine directive in
canonical lowercase, declaration order, space-joined -- `virtual overload
stdcall`, and `external` for an external routine. `''` means the routine
declares none; the field being ABSENT means the engine or index predates v22, so
absent and empty are different answers. `vis_explicit` is `false` only for a
member in a class's unlabelled leading section, which under `$M+` is actually
published while `modifiers` says `public` for both.
`is_class_method` (1.40) is `true` for a routine declared with `class`: a
class constructor / destructor carries kind `constructor` / `destructor` with
`is_class_method: true`; class procedures, functions and operators stay kind
`method`. The text row is tagged `[class]`, `hover` names it `class constructor`.
A routine with a body also carries `[impl A-B]` in the text row (`impl_start_line` /
`impl_end_line` in JSON, 0 = no body; `start_line` stays the declaration).
---

## 1. Setup (once)

1. Download `drag-lint.exe` + the three `tree-sitter*.dll` files from
   [Releases](https://github.com/Alexl-git/Delphi-RAG-Lint/releases) and keep
   them in the same folder (put it on PATH for convenience).
2. Build an index. **Prefer one DB per project** -- `index --project` the
   `.dproj`, and it stores exactly that project's compile closure:
   ```
   drag-lint index --project C:\path\to\MyApp.dproj --db C:\path\to\_D-RAG\MyApp.sqlite
   ```
   - The **target declares the scan type**: `--project <.dpr|.dproj>` gives a
     *project* scan (compile closure -- members + transitively-used
     project-local units + sibling `.dfm` + `{$I}` includes + the project file;
     Library/Browsing-path units and loose unreferenced files are excluded), a
     **folder** gives a *library* scan of the whole tree. A POSITIONAL
     `index <X.dproj>` (no `--project`) is NOT a closure scan: it refreshes only
     that one file, with no project defines.
   - **One file into a project DB (1.53.1)** keeps the DB's own build and stamp;
     when that build cannot be reproduced it exits 2 and names `index --project`.
   - **A project DB belongs to one project.** A project-scoped run into a DB
     whose `project_tag` names ANOTHER project exits 2 (`refusing to index a
     project into ANOTHER project's database`, both named, plus
     `resolve-dbs --project <x>`) and writes nothing; `--rebuild` proceeds with
     a NOTE and replaces that closure wholesale. An untagged DB is accepted.
   - The **mode is chosen per run**: `--recompile` (default, incremental) or
     `--rebuild` (from scratch). `--rebuild` clears the WHOLE database, so a folder or file
     target narrower than what the database holds (`index <subdir> --rebuild --db <library>`)
     is refused (exit 2, nothing written); use `--force-reparse` to re-parse only that target.
     When two manifest sections share one database, `index --all --rebuild` clears it once and
     keeps the files of both (2.6). They never evict each other's files. `--only <Section> --rebuild`
     that leaves out a section on that database is refused (exit 2; the message names the others and
     the command that rebuilds all). `rebuild_in_progress` stays set until every section on it succeeded.
     `index --project <X.dproj> --db <that database>` follows the same rules when the manifest is found from the
     project's folder: it keeps the other sections' files, refuses `--rebuild` (exit 2) and leaves the mark.
   - The run prints its scope **capped at 20 paths** plus the count, then the
     stage lines and a `Done.` summary. `--dry-run` lists every scope entry and
     indexes nothing -- use it when you need the whole closure.
   - `--scan-libraries` to index the installed RTL/VCL/DevExpress/Spring4D.
   - `--watch [--interval N]` to keep it fresh as you edit.
   - **On-disk convention:** a project's own DB lives at
     `<project folder>\_D-RAG\<project file base name>.sqlite` -- a hidden
     folder beside the `.dproj`, named after the project file (not the repo).
     Only the per-platform library DBs stay in a shared folder. Never guess
     the path -- `drag-lint resolve-dbs --project <x.dproj>` (or `--in
     <x.pas>`) resolves it.
   (`index --project` refuses, exit 2, a project under a library root or a library DB as its `--db`.)
3. Point every query at that `--db`. Re-run `index` after large code changes.
   With per-project DBs, a **cross-project** question (typically `find-callers`)
   needs **several `--db` flags** -- or omit `--db` and let the manifest
   resolver supply the full set. Use `drag-lint resolve-dbs --platform <p>` to
   list them, or `--project <x.dproj>` / `--in <x.pas>` to resolve just one.

   **Order matters: the FIRST `--db` is the primary, every later one is an
   extra store.** The primary answers the query and is the only store that
   contributes **resolved** call edges; extras are searched by **name** for
   callers and used-in units. Put the DB that owns the code you are asking
   about first and the platform library after it. Every verb follows this --
   `document`, `lint-all`, `lint-project` and the exporters included -- so one
   `--db` list is valid across verbs. (Before 2026-08-25 `document` took the
   *last* `--db`, which made a block it wrote unclearable by `lint-all`.)

---

## 2. The command line in full

A double quote inside an argument is written `\"` (2.9): `query --text "say \"hi\" twice"`. Quotes come in pairs, the
first one behind a blank or an opening character; one alone is read directly before the end (`"size 5\"`). A path that
ends in a backslash keeps its meaning: `--db "C:\dir\"` ends at that quote, as before.

The short block at the top is what to paste. This section is the longer text for an AI that
runs `drag-lint` as a command (or needs a verb that has no MCP tool). `<DB>` is a path that
`resolve-dbs` printed.

> Use:
>
> - **Find a symbol:** `drag-lint query --name <Name> --db <DB> --json`
>   (or `--qname <Unit.TClass.Member>`). Adds kind, signature, section
>   (interface/implementation), and `usable_from_other_units`.
> - **Who calls it:** `drag-lint query find-callers --name <Name> --db <DB> [--context N]`
> - **Which unit do I add to `uses`?** `drag-lint resolve-uses --name <Name> --db <DB>`
>   (won't suggest implementation-only symbols).
> - **Understand or modify a symbol -- get a lean context bundle, do NOT open the
>   files:** `drag-lint context --task "modify <Unit.TClass.Method>" --db <DB> --format markdown`
>   If the task phrase is a project WORD rather than an identifier, the bundle
>   answers with the matching `dl:wiki` topic and its symbols instead of nothing.
>   It returns the doc + class surface (signatures) + that symbol's own body +
>   its callers. Add `--full-surface` ONLY when working on a form's
>   components/DFM/layout (otherwise the auto-generated component fields are
>   stripped to save tokens). For a MEMBER target the lean surface also drops
>   comment-only lines (the other members' `///` docs); a TYPE target keeps them.
>   Pass a QUALIFIED name when you have one. A bare name resolves only when it is
>   UNAMBIGUOUS; an ambiguous one deliberately returns nothing rather than
>   guessing, and the header always names the symbol it chose - check it.
>   A CLASS-qualified name (`modify TIndexer.ApplyInheritedFieldFacts`, or
>   `TList<T>.Add`) resolves the same way (2026-09-17): when exactly one symbol's
>   qualified name ends with that dotted suffix, segment-aligned; the same
>   `Class.Member` declared in two units still returns nothing.
>   **Verify the bundle carries the section you needed.** A `modify X` bundle with
>   no `## Impl slice`, an empty class surface on a type, or zero callers on a
>   symbol you know is called, is a defect worth reporting - not a small answer.
> - **ORIENT with the index, ACT with a targeted read.** The big cost is reading a
>   Delphi unit WHOLE, not reading at all. Use `drag-lint outline --in <F.pas> --db <DB>`
>   to get every type/method and its line without opening the file, then read only
>   that range. **Never read a `.pas` over ~2,000 lines without first knowing which
>   lines you want.** (Numbers: Measurements, near the end.)
> - **Class shape / member signatures:** `drag-lint surface --qname <Unit.TClass> --db <DB>`
> - **One symbol's source body:** `drag-lint slice --qname <Unit.TClass.Method> --db <DB>`
> - **Blast radius before a refactor:** `drag-lint impact --qname <...> --db <DB>`
> - **Third-party dependencies:** `drag-lint deps-report --db <DB> [--edges] [--format text|json|csv]`
>   Rollup of the external/library units the project depends on (RTL, DevExpress,
>   Spring4D, ...): per external unit, which project units import it, the count,
>   the shortest uses-path, and a library grouping. `--edges` = the flat
>   (project-unit -> external-unit) list. External = a used unit that is not
>   indexed OR resolves to a library path.
> - **Who calls X, and who calls them (upward tree):** `drag-lint reverse-calltree
>   --qname <Unit.TClass.Member> [--depth N] [--format text|json|dot|mermaid] --db <DB>`
>   N-deep reverse call tree with call sites (`unit:line`) and cycle markers.
>   `--format json` nodes also carry `file` (absolute path) + `line` per node
>   (in addition to the `unit:line` `site` string), for tools that want direct
>   navigation targets. Repeat `--db` to search multiple indexes (first one
>   that resolves the qname wins). Exit codes: `0` = ok, `1` = qname not
>   resolved in any DB, `2` = usage error or bad `--db`. Also available in the
>   IDE: the top **drag-lint** menu (or **Ctrl+Alt+K**) runs **"Reverse Call
>   Tree (clickable, Messages window)"**, which posts each node as a clickable
>   row in the IDE Messages window -- double-click a row to jump to that call
>   site (a richer in-dock tree/graph rendering is still a filed TODO).
> - **Introspect the index (for other tools):** `drag-lint schema --db <DB> [--format json]`
>   Dumps the live schema -- schema_version + every table with its columns + row
>   counts (read-only). See [docs/INDEX-SCHEMA.md](INDEX-SCHEMA.md) for the full
>   index reference and the project-vs-external boundary rule. Read the index through
>   `sql` (below) or the verbs, never by opening the file.
>   With `--format json` each column may also carry `description` and an
>   enumerated `values` list where the vocabulary is closed -- `refs.kind`
>   is exactly {read, call, member-access, write, type_use}, and
>   `symbols.section` has THREE values, one of which is the EMPTY string.
>   Read those before writing a query: table names are discoverable,
>   semantics are not.
> - **When the task uses a word that is not an identifier:**
>   `drag-lint wiki --term "<the phrase>" --db <DB>`
>   A `dl:wiki` block is a concept note a human wrote INSIDE an ordinary `///`
>   comment, naming the aliases the team actually uses and the symbols that
>   implement the concept. Nothing infers these -- if the answer is there, it is
>   there because somebody wrote it down. Reach for it BEFORE guessing an
>   identifier from a project noun: a wrong guess costs a fruitless
>   `query --name-like` sweep, and this costs one 25 ms scan.
>   Exit code 1 means "no topic matches", which is an answer, not an error.
>   `--check` resolves every `SeeCode` entry and exits 1 on drift -- run it after
>   editing a block, the same way `lint` is run after editing code.
>   Authoring format: [docs/wiki/Wiki-Blocks-Authoring.md](wiki/Wiki-Blocks-Authoring.md).
> - **A lint rule of your own (2.9):** one `SELECT` on the index in `<project>\_D-RAG\rules\<name>.dlrule.json` with `id`, `title`,
>   `severity` and the columns `file` and `line`. `drag-lint rule-check <file.dlrule.json> --db <DB> [--json]` tries it (exit 0 works, 1 wrong /
>   refused / too slow, 2 not checked); `lint`, `lint-all`, `lint-project` and the MCP tool `lint` then report its rows. The rules of a
>   project run only after the user has allowed them, and a new or changed one is asked for again (`drag-lint rule-allow --db <DB>`; `--dry-run` names them, `--revoke` takes it back); the notice
>   `index-rules-not-allowed` asks for that: put the question to the user, do not answer it yourself. Keys, limits and exit codes: [docs/wiki/own-rules.md](wiki/own-rules.md).
> - **Ask the index anything (no verb needed):**
>   `drag-lint sql --query "SELECT ..." --db <DB> [--json] [--limit N | --max-rows N] [--timeout-ms N]`
>   (or `--in <q.sql>`). This is the escape hatch for questions no canned
>   verb answers -- a join across `symbols`/`refs`/`files`, a distribution, a
>   spot check on what the extractor wrote.
>
>   **The safety model, because you should not have to trust prose.** It is
>   enforced by SQLite, not by pattern-matching your query: the connection is
>   `PRAGMA query_only = ON`; an **sqlite3 authorizer** permits only SELECT,
>   table/column reads, `WITH RECURSIVE`, transaction control and safe scalar
>   functions, and denies everything else -- `ATTACH` (which `query_only` does
>   NOT block), `DETACH`, `PRAGMA`, all DDL, all writes, `load_extension` and
>   friends; and a progress handler enforces the wall-clock cap so a runaway
>   join is interrupted rather than left to pin the machine. On top of that:
>   exactly ONE statement (a `;` inside a string or comment does not count),
>   and a row cap that ANNOUNCES itself when it truncates -- a silent cap
>   would read as the complete answer.
>
>   **The handshake: run `schema --format json` FIRST.** Table names are
>   discoverable; semantics are not. That document carries each column's
>   description and, where the vocabulary is closed, its enumerated values, so
>   you do not assume a `refs.kind` that does not exist and get an empty
>   result that reads like an answer. When a query does fail, the error names
>   that command for you.
>
>   `--json` emits the stable `sql/1` document: `columns`, `rows`,
>   `row_count`, `truncated`, `stale`, `stale_files`, `row_cap`, `timeout_ms`,
>   `elapsed_ms`. Rows are
>   **arrays positionally matching `columns`**, not objects -- a query may
>   return two columns with the same name and an object would lose one -- and
>   cell types are preserved, so an integer column is a JSON number. The
>   document is alone on stdout; diagnostics go to stderr.
>   Exit codes: `0` ok (also zero rows), `2` usage error or stopped by the time cap (no answer; 1.52, was 1), `1` refused / SQL error.
> - **Introspect the engine itself:** `drag-lint info [--json]` -- engine
>   self-info: version, build date, tree-sitter versions, capabilities (FTS5,
>   CLI verb count, `apply_unit_rules` -- JSON `true` since 1.20.6: convert-apply
>   applies `#unuse`/`#use`/`#useswap`; `book_depth`, `progress_lines`,
>   `lazy_validate`; `inherited_instances` -- JSON `true` since 1.22.0:
>   convert-apply skips and reports inherited/inline `.dfm` instances in
>   `inherited[]` instead of refusing the unit; `batch_units` and
>   `only_skips_unit_rules` -- JSON `true` since 1.23.0: repeatable`--unit`,
>   and `--only` skips a strand-only-excluded unit-rule removal; `only_type` -- JSON `true` since 1.47.0: `convert-apply --only-type T1,T2` converts every instance of those bare `#convert` From types (nested and inline too; exclusive with `--only`, both = exit 2; an unmatched type is in `only_unmatched[]`); `descendant_warnings`
>   -- JSON `true` since 1.25.0: convert-apply lists descendant units still
>   streaming or using a converted instance in `descendants[]`; `book_warn` and
>   `check_ref` -- JSON `true` since 1.26.5: the book's `#warn` and `#check-ref`
>   directives (items[] kinds `book-warning`, `ref-path-like`, `ref-dangling`,
>   `ref-not-checked`); `uses_reconcile` -- JSON `true` since 1.27.0: convert-apply
>   reconciles uses (watch list kept by `.dfm` needs, introduced names added,
>   ambiguity in `uses_unresolved[]`, `kept`/`moved` rows, `uses_reindex` -- a
>   re-index child still running after 10 minutes is terminated, `failed`;
>   `--no-reconcile-uses`, `--no-reindex`); `cast_site_refusal` -- JSON `true` since 1.27.0: a
>   `#link` carrying a cast never rewrites a `.pas` access site -- one items[]
>   `cast-not-applied` per site (instance, file, line, value = the cast), kind
>   `cast-applied` retired; `value_cast_strip_db` -- JSON `true` since 1.27.0: the
>   castlib `value strip-db` VALUE cast (`#link X <- X : StripDB`), items[]
>   `value-cast-applied` / `value-cast-check`; `pas_uses` -- JSON `true` since 1.27.0: apply/1
>   `pas_uses[]` lists what the `.pas` still uses that the map does not cover
>   (status `mapped` / `cast-refused` / `not-rewritten` / `same-name` / `unmapped` / `global-dangling`); `pas_uses_resolution`
>   -- JSON `true` since 1.28.2: each `pas_uses[]` row carries `resolution` (`resolved` / `ambiguous` /
>   `class-not-found` / `member-not-found` / `kind-unknown`) and `candidates[]`; the From class is
>   resolved through the unit's uses scope, never by bare name; `migrate_members` -- JSON `true`
>   since C18 slice 1: `#migrate Old -> New` / `#migrate Old -> DL_NONE` inside a `#convert` block
>   rename or wrap (`DL_NONE(inst.Old)`) the member at the converted instances' bound `.pas` sites --
>   items[] `migrate-applied` / `deliberate-break` / `migrate-check`, `pas_uses[]` status `mapped`; `old_platform_enum_map` -- JSON `true` since 1.43: `convert-apply --old-platform-db <file>` (repeatable) reads an enum type `#migrate`'s From members from the index of the platform the code was written against, then today's `--db`; it never answers for a target; `convert_qualify_fix` -- JSON `true` since the link-scope fix (owner ruling 2026-10-11): an ambiguous bare `#convert` class is inferred (project framework, `.dfm` properties) with a `convert-class-inferred` warning or refused, either way with apply/1 `qualify_fixes[]` (ready-to-paste qualified lines); `inherited_retype`
>   -- JSON `true` since 1.26.0: an inherited instance of a converted ancestor is
>   retyped, and its fields followed in code, `inherited[].action`); `convert_encoding_guard` -- JSON `true` since 1.34.1: convert-apply refuses a unit whose value does not fit the file's encoding (apply/1 `refusal_kind` `encoding_refused` + `encoding_refused{file,file_encoding,raise_to,chars_total,chars[]}`), accepts `--raise-encoding "<path>=utf8-bom[:<code page>]"` (the page is needed for an ANSI file with letters outside ASCII, 2.12) and writes `#codes` into a text `.dfm`. Read-only. This is what the IDE
>   Help>About box calls. Each `--db <index>` adds that index's freshness
>   verdict: in `--json` an `indexes` entry, in text an
>   `index: <path>  verdict: <v>` line plus `  remedy: ...` when one is owed.
  `grammar_dlls_differ` (with `grammar_dlls_stored` / `grammar_dlls_loaded`;
  text: a `grammar: DIFFERS` block) is true when the index was parsed with other
  tree-sitter DLLs than this engine loads -- the verdict is unchanged, run
  `index --rebuild`.
> - **Framework wiring (Spring4D DI + DFM events):** `drag-lint wiring --qname <IIntf|TForm> --db <DB> [--format json]`
>   Answers "who implements `IFoo` and where is it resolved" (DI: impl class +
>   lifetime + resolve-sites) and "what handles this form's events" (DFM
>   component event -> handler method) in one call. `--coverage` lists DI
>   registrations not resolved into an interface->impl edge (named / instance /
>   delegate / factory).
> - **Syntax check without the compiler:** `drag-lint check-ast <file.pas> --db <DB>`
>   (reports `(line,col): error syntax-error`).
> - **Type at a cursor position:** `drag-lint typeat <file>:<line>:<col> --db <DB>`
> - **Dead code:** `drag-lint find-deadcode --db <DB>`
> - **Compiler diagnostics:** `drag-lint compile-check <target.dproj|.pas> --db <DB> --format json`
>
> Prefer these over reading files. Only open a file when the bundle/slice is
> insufficient.

Add `--json` to most commands for machine-readable output.

### 2a. Full verb reference (grouped)

Every verb below is a real `drag-lint` subcommand. Most take `--db <file>`
(repeatable) and `--json`. `--help` is accepted after any verb and prints the
FULL banner (only `menu-tree` and `menu-drift` print help of their own), so read the
banner's line for the verb you want (`drag-lint --version` prints just the
engine version). This is the canonical list an AI should reach for; the
pure-diagnostic verbs are broken out in 2b.

**Flag aliases** (generated from `features\flag-aliases.json`; policy `docs\CLI-FLAG-ALIASES.md`):

<!-- dl:registry:begin flag-aliases -->
A verb's usage line names the canonical flag only. Each alias is accepted wherever its canonical flag is and means exactly the same, so scripts that use one keep working; write the canonical spelling. `drag-lint --help` lists them in its "Flag aliases:" section. Policy: `docs/CLI-FLAG-ALIASES.md`.

| Canonical | Aliases | Why |
|---|---|---|
| `--force-reparse` | `--no-skip` | back-compat: the first spelling of the index re-parse switch |
| `--help` | `-h`, `-?` | convention: the short help tokens every CLI user tries first |
| `--in` | `--file` | one input-file option (TArgs.InFile); --in is the spelling the ask verb's own parser accepts, so it is the one that works on every verb |
| `--output` | `--out`, `--report` | back-compat: scripts that use --out keep working; --report (1.52) names the lint-all report file |
| `--scan-libraries-win` | `--scan-libraries` | back-compat: the spelling before --scan-libraries-all existed |

<!-- dl:registry:end flag-aliases -->

**Exit codes common to every verb.** An unknown VERB exits `2` (`ERROR: unknown command: X`, then the
banner). An unknown FLAG exits `3`: `error[unknown-flag]: unknown option --db for font-report` and a line `options of font-report: ...`
(2.11; before, `FATAL: ... Unknown argument`). An empty value (`--members ""`) is the same error, for `repo` commands with exit `1` (2.17); `--enable ""` and `--disable ""` still mean none. Any other fatal (`FATAL: <class>: <message>` on stderr) exits `3` -- the
same code `ask`, `menu-tree` and `menu-drift` use for a STALE INDEX. Tell the two apart by stderr, not
by the code: a stale index names the reindex command, a fatal starts `FATAL:`. Left as is on purpose
(2026-10-23): guards and documented verb contracts (`proptree --progress-interval` on a convert verb,
`convert-apply` given its retired validate-all-blocks switch, which every `#convert` block now gets
by default) pin the unknown-flag `3`. A verb's own line in `--help` can
define further codes.

**Machine-readable reason (A14, 2026-10-25).** The three ambiguous exits also say WHY, exit codes unchanged: with `--json` one object on stderr `{"error":"<reason>",...}` (stdout stays empty), otherwise a stderr line that starts `error[<reason>]:`. Reasons: `unknown-verb` (exit 2), `unknown-flag` (3), `write-protected` (2, since 2.16; a file to change is read-only: `file` names it, nothing was written), `write-failed` (2, since 2.16; a write failed and every file has its old text again; 3 when one has not, the message names it), `unknown-profile` (2; `--profile` or a settings file names a profile that does not exist; the text lists the known names), `stale-index` (3; `menu-tree` / `menu-drift`; `ask` and `compare` keep their own stale prose and add the `error[stale-index]:` line after it -- `compare --format json` writes the JSON object on stderr and still prints its `compare/1` envelope on stdout). Parse the reason, not the code.

**Query / search (find symbols, callers, text)**
| Verb | What it does |
|------|--------------|
| `query --name X` / `query --qname U.T.M` | locate a symbol (text rows end in ` place=<p>`, JSON rows gain `place`; repository rows (repo-field / repo-table) come from the field-repository copy in the project index with id 0 / start_line 0 -- a reader that requires id>0 must filter place=repository; `--place library,project,repository` narrows; notes on stderr (`--quiet` drops them); kind, signature, section, `usable_from_other_units`); auto-fuzzy on a miss, `--exact` suppresses the fallback so 0 rows means "no such symbol", `--case-sensitive` opts out of the NOCASE retry. Exit 0 = hits / 1 = zero hits / 2 = bad usage (no selector, or an explicit `--db` that is missing or at an old schema) / 3 = fatal (unrecognised argument). **A same-named VCL/FMX tie is ordered by the framework the run's own project uses** -- see below. **Generics (schema v23 / extractor 1.17.0):** a generic is indexed under its BARE name; rows carry `generic_params` as the source spells it (`T`, `K, V`, `T: class`, `I: IMicObject`; `''` for a non-generic) and `--name` accepts a generic written as in source (`TList<T>`) -- it matches the bare name and prefers a row of the same arity, so `TList<X>` finds the same row. The text table shows `TList<T>`; `name`/`qualified_name` are bare. A forward stub (`TFoo = class;`) is folded into the real declaration -- one row, with `forward_line` (JSON) / `forward at line N` (text). |
| `query --text "<phrase>"` | full-text search (`--place library,project,repository`; every row carries `place=<p>`, `--source repo` reads the field-repository copy in the project index) over `.pas`/`.dfm`/`.sql` constants AND COMMENT PROSE: messages, DFM captions, SQL exception text, and `//` / `{ }` / `(* *)` / `///` comment text (`--any-order`, `--substring`, `--source pas\|dfm\|sql\|md\|number` (md = Markdown text nodes: the `.md` files beside a project file; number (2.13) = numbers written as a call argument: a phrase that is a number (`8080`, `$1F90`, `-1`) finds `BindTCP(8080)`, compared as written -- a number in an assignment, a constant or a subscript is not indexed, so no hit is no proof), `--kind literal\|const\|resourcestring\|format\|comment\|doc\|dfm-prop\|sql-exception\|sql-joined\|name-ref\|number`; a phrase must sit inside ONE string literal / comment -- a message built as `'a ' + 'b'` over several literals is not one phrase (search one piece, or `--any-order`) -- except SQL built over several `SQL.Add` lines or a `SQL.Text` / `CommandText` concatenation, which is also stored joined (`--kind sql-joined`, also under `--source sql`), `--near <QName> [--hops 1..3] [--hops-uses] [--near-boost]` to keep only hits in routines near a symbol, `--limit N`) |
| `query --concept "<words>"` | ranked BM25 concept search over identifier words (camelCase split) + doc-comment prose, porter-stemmed; also finds fields by their screen caption (repository copy made by `index --project`) and lists where each field is shown, edited and used; each hit carries its place (text lines end in ` place=<p>`; JSON `place`, `tier`; searches the project index, the field-repository copy inside it and the library index; notes on stderr and in `places[]`) (`--place library,project,repository`, `--links N`, `--limit N`, `--kind k,...` also `repo-field` / `repo-table` / `dfm-caption`, `--json`); exit 0 hits / 1 none / 3 no concept table yet (run `index` once, no re-parse) |
| `query --pattern <p> --name X` / `query --scm "<query>"` | search by SYNTAX over one unit (`--in U.pas`, no index needed) or all units of an index (`--db`): `call`, `call-inside-except`, `call-inside-finally`, `call-inside-loop`, `call-inside-with`, `assignment`, or an own tree-sitter query (`--scm @file` avoids quoting); prints `path:line:col  <source line>`, never capped; syntax only -- which routine is meant is `find-callers` (2.9, wiki `query-scm`) |
| `query find-callers --name X` | callers of a symbol (lists field write sites too, tagged `[read]` / `[write]`; `--context N`; `--resolved` for precise call-edge callers; a site that takes the routine's address and does not call it -- `P := Handler`, `@Handler`, `R.Attach(Handler)` -- is marked `[address]`, json `"edge": "address"`, in the plain form too since 2.6; with `--resolved` it is a `[callback]  [address]` row; `--calls-only` (2.6) lists calls only: no address site, `.dfm` event or component binding, or `[callback]` row). **Every `--resolved` row names the CALL SITE** (since 2026-09-23): text prints `(<full path>:<site line>)` (Q-RESOLVED-PATH, 1.42: it opens), JSON `line` is the same number, and the caller routine's declaration line is the separate key `caller_line` (omitted at unit level); JSON key order `caller_qname, file, confidence, target_qname, line, caller_line, mode, path, resolution` (`file` is the bare name; `path` the full path of the caller file, 1.42) (`resolution` = `exact` / `ambiguous` / `external` / `name-only`, derived, always last -- also on the name path, `find-callees`, `usages` and the `context` bundle (`caller_resolution` counts); trust `name-only` rows least). Before that, JSON `line` was the caller's DECLARATION line on every row except a callback. `--resolved` also reports routines **reached as a callback** -- handed somewhere by bare name, `@X`, or an event assignment -- marked `[callback]` rather than `[certain]`/`[ambiguous]`, because that is a reach, not a call. Without it a live predicate passed to e.g. `TDirectory.GetFiles` read as dead. **A PROPERTY or FIELD name works too (2026-09-16):** each bound access is a row tagged `[certain, read]` / `[certain, write]` (JSON `mode`) -- since resolver 1.8.0-alpha BARE reads count too: a member of a `with` target, a property of the enclosing class, `Self.X`, and -- since resolver 1.12.0-alpha (DEC-19) -- a bare FIELD read of the enclosing class or an ancestor (`if FConnected`, the receiver `tblFtrs` of `tblFtrs.Post`), unless a local/parameter/`with` member of the name shadows it; a property READ is also a resolved call to its getter and a WRITE to its setter, and a field that backs an accessor lists those accesses as its own uses. Indexes resolved before resolver 1.3.0-alpha answer 0 for properties until re-resolved (`index --all --resolve-only`). **An ENUM VALUE name works too (2026-09-23, resolver 1.6.0-alpha):** each bound read -- bare (`cmdDelta`) or qualified (`TCommandID.cmdDelta`) -- is a row tagged `[certain, read]` (JSON `mode`); a read the resolver could not bind with certainty (two visible candidates, or a same-named local/const in scope) is NOT listed. **Rows are per SITE, not per caller** (as for properties/fields): one routine reading the value three times yields THREE rows carrying the same `caller_qname`, so a consumer counting callers must dedupe on `caller_qname` (or `caller_qname`+`file`) rather than taking the row count. Indexes resolved before 1.6.0-alpha answer 0 for enum values until re-resolved (`index --all --resolve-only`). **Two known wrong-bind risks, both on BARE enum reads only, neither detectable from the row itself:** (1) a **`with` whose target the index cannot type** -- since resolver 1.8.0-alpha the `with` scope IS modelled: where the target types, a with member wins and the read binds to it, and a bare CALL under an untypable target (a library class, a form descending from `TForm`) binds nothing; only an enum read under such a target keeps its binding, and `enum-read-inside-with` reports the collisions it can prove (measured: 0 such bindings inside with bodies on a large client project -- the 178 counted at 1.6.0 were in `with`-bearing routines, outside the bodies); (2) a **`{$SCOPEDENUMS ON}`** unit -- measured **0** across all 33 project databases, but **NOT measured on the platform LIBRARY indexes**, where RTL/VCL scoped enums live; since X4 the extractor records the switch on each enum type (`symbols.directives = 'scopedenums'`) and the lint rule `enum-bare-read-scoped` reports every bare read bound to such a value, once the DB is re-parsed. In either place verify a bare-name binding against the declaration before trusting it. A QUALIFIED read (`TEnum.Value`, `Unit.Value`) is unaffected by both, because the source qualified the name itself. Numbers and method: the enum-value bullet in `CHANGELOG.md`, detail in `docs/MEASURED-enum-value-refs-2026-09-23.md`. **Bound WRITES are rows too (1.18.0-alpha, D31):** a bare write the resolver bound (`FFlag := True`, a local, a unit var) is a row tagged `[certain, write]` (JSON `mode` `write`); before D31 it was bound but reported by no arm. **A UNIT-QUALIFIED var or const works too (resolver 1.9.0-alpha, D22):** `uStyles.SkipRefresh` read or written through its unit is a row tagged `[certain, read]` / `[certain, write]` by its `member_accesses` mode (a const is always `read`); indexes resolved before 1.9.0-alpha answer 0 for these until re-resolved (`index --all --resolve-only`). **Known gap:** `Self.FField := X` is still reported as a `read` (`docs/INBOX-self-qualified-field-write-indexed-as-read.md`); 2.7: a `.dfm` event binding is a binding, not a call: marked `[event-binding]` and counted apart; `--resolved` lists it under `dfm bindings:` (json `"mode": "event-binding"`); MCP `find_callers` takes `calls_only` and lists the same bindings |
| `query regions` | Indexed symbols per `{$REGION}` id (DB-RAD regions of generated code): `--in <unit mask> --region <id> [--list]`; a body-fragment region names its enclosing routine (1.65); with no `--db`, `--file` or `--project` only the index(es) holding a file under the current folder are read (2.4) |
| `query find-callers --name X --receiver-type <mask>` | Only the call sites whose receiver's static type matches; library-bound sites included (1.65) |
| `repo adopt-regions` | Wraps generator-identical members of existing ORM units in hashed DB-RAD A- regions; `--include-edited`, `--json`, dry run unless `--apply` (1.65) |
| `repo verify-preserve` | ORM redo T8: proof that a generator run changed nothing outside the generator's regions -- `outside_changed=<n>` per unit; `--before <folder|file> --after <folder|file>` or `--run <id>` (a recorded run), `--run-dir`, `--json`; exit 1 on a change (1.66) |
| `repo restore --run` | ORM redo T10: undoes one `--apply` run of the ORM generator verbs from its run manifest (`<repo folder>\dl-orm-runs\<id>\manifest.json`, moved by `--run-dir`, skipped by `--no-manifest`); a file changed since the run is REFUSED; dry run unless `--apply` (1.66) |
| `repo alter-table --to-bytetag` | Plans CHAR(1)/SMALLINT enum columns -> D_BYTETAG as alter.sql / rollback.sql / report.txt; never runs DDL (1.65) |
| `repo regen-plan` / `regen-build` / `regen-verify` | Database regeneration (public since 1.67): plan a NEW Firebird database from the field repository and a source database (data-losing changes BLOCKED until selected by id), build it into a NEW local file (dry run unless `--apply`; `--discard` removes a failed build) and verify it row by row; `--for-swap` prints the swap card. drag-lint never replaces a live database: the swap is an owner step. SQL dialect 1 databases refused, legacy UDFs declared again (1.66); `--via-modules` moves the rows through `modules\dl-data-firebird.exe` -- one commit and one BATCH journal line per 1000 rows (1.67, experimental, opt-in) `repo ddl` (2.5) writes the DDL of a NEW empty database from the repository as three phase files a loader runs around its own load: tables and primary keys, sequences, then unique keys / checks / foreign keys / indices (`--phase`, `--constraints-late`); `--none-record "<TABLE>:<COLUMN>=<value>;..."` (2.6, kept with `--save`) adds the row with key 0 or 'N/A' of a parent table before the foreign keys. |
| `repo gen-orm-tests --tests-dir <folder> [--table A,B] [--apply]` | Per-table DUnitX tests of the generated ORM units: Binary / MStreams / Component round trips, Assign + interface Assign deep copy, Initialize (Test.BinRoundTrip.<T>.pas), and SERVER Load miss / NULL (Test.ServerLoad.<T>.pas) (1.66, 1.67) |
| `query --kind <k> --all` | list EVERY symbol of one kind (e.g. every unit in a DB) -- no name, no doc clause, no row cap; `--public`, `--json`. Use this, not `query find --no-docs`, to enumerate |
| `query find` | doc-driven find (`--doc-tag`, `--doc-contains`, `--no-docs`, `--kind`, `--name`, `--public`; `--kind` and `--name` narrow `--doc-tag` / `--doc-contains` too, 2.4); **`--no-docs` is a FILTER** (undocumented symbols only; `--unit U` keeps only unit U, 2.4), never a listing; `--decl-contains Z` matches the DECLARING SOURCE LINE (clauses the index does not model) and needs `--kind`, `--name` or `--unit` |
| `query type-usage --in <f.pas>` | **"does this file reference any of these type names?"** asked of a LIST in one pass (`--names A,B,C` or `--names-file <f>`; `--json`). Counts declarations, `X.Create` construction sites (seen through `receiver_text`) and inheritance. A name appearing only in a COMMENT or a STRING LITERAL is correctly NOT a reference -- that is the whole reason to use this over grep. **Name-keyed**: `refs.symbol_id` is NULL for `type_use` rows -- since 2026-08-31 it is populated, but only for `call` and `member-access` refs and only where the resolver was CERTAIN -- so a project type sharing an RTL name is still indistinguishable here, and the output says so |
| `query unit-usage --in <f.pas> --unit <U>` | **"is this `uses` entry dead?"** Lists unit U's EXPORT SURFACE -- the interface-section children of its unit symbol -- and reports which of them this file references. `0 of N export(s) referenced` = nothing from U is used. **Pass BOTH databases** for an RTL/VCL/third-party unit: the unit is resolved in whichever store has it, the file's refs come from the store that has the file, and a PROJECT index deliberately excludes library-path units. Members (methods, fields, properties) are NOT part of the surface -- they are not addressable by bare name, and folding them in makes a loop counter named `I` inside a unit look like a reference to it |
| `query ancestors --name T` | transitive class/interface hierarchy (`--of <ancestor>`) |
| `query descendants --of T` | the REVERSE of `ancestors` -- every **class** descending from `T`, across all scanned DBs. Derived **interfaces are excluded by design** (it backs the conversion editor's class pickers), so `--of <an interface>` lists implementing classes and never sub-interfaces. Exit 1 means no such ancestor, not an error |
| `query typecat --name T` | resolve a type's category (float/string/class/interface/...) |
| `query hints` | stored compiler messages (`--name <code>`, `--rule <severity>`): every dcc hint / warning / error is kept under its own code after `refresh-findings --project X.dproj` (MCP `run_compile_check`; the LSP publishes them as `source: "dcc"`); overlapping rules (unused-local ~ H2164, write-only-local ~ H2077, used-before-assignment ~ W1036, function-result-not-set ~ W1035, hides-ancestor-virtual ~ W1010, unused-private-member ~ H2219, deprecated-rtl-function ~ W1000) stay and add what wiki `compiler-messages` lists |
| `resolve-uses --name X` | which unit to add to `uses` (won't suggest implementation-only symbols) |
| `find-unit --name X --in F [--place library,project,repository]` | add the declaring unit to F's `uses` clause; JSON edits gain `place`; `--place` narrows, notes on stderr (`--quiet` drops them); `--apply` is gated by default (built with `--project <X.dproj>`, `--rsvars`, `--build-timeout`; rolled back on a failed build); `--no-compile-gate` writes unbuilt. |
| `usages --name X` | every read/write/use of X (`--width wide\|very-wide` prints `<group> file:line:col` site rows; `--in <file>` with no `--db` finds the unit's project and database; `--rw` splits the users of a property or member into readers and writers, plain backing fields, Inc/Dec and var/out arguments of resolved calls included (1.64: a site that reads and writes is tagged `[readwrite]`, a var / out argument `[var]`, JSON field `access`; 2.0: `--rw` lists a write through a member chain, `Edit1.Font.Size := 9` for Edit1, as a writer tagged `[write-through]`); `--scope symbol\|project\|group\|everywhere` (default symbol = the bound declaration at `--in F --line L --col C` or of a qualified name; `--group <x.groupproj>` for group); `--width narrow\|wide\|very-wide`; `--limit N` keeps the first N rows of each JSON group -- declarations included -- and adds `limit` and `totals`, the full counts) |
| `exception-facts --target R` / `--name T` | which routine raises and handles which exception type, one row per site, each saying how the type is known (`via`); no ancestry, no callers (`ask exception-paths` walks those) |
| `outline --in F.pas` | all symbols declared in one file (REGION pairs are listed as kind `region` rows: line, end_line, depth; `--kind <k[,k...]>` keeps only those kinds, `--no-locals` drops `local_var` and `param` -- most of a large unit's rows -- and `--limit N` prints the first N and says how many matched; without them every row, as the IDE reads it). Since extractor 1.17.0 that includes nested-routine locals and inline `var` / `for var` declarations, emitted as `local_var` symbols parented to the INNERMOST routine (`U.T.M.Nested.I`). A forward stub row is tagged `[forward -> line N]` (`forward_target_line` in JSON); both rows are listed. A routine with a body is tagged `[impl A-B]` (JSON `impl_start_line` / `impl_end_line`, plus `end_line`; 1.40) and a `class` routine `[class]` (JSON `is_class_method`). |
| `syntax-count --db <db>` / `--in <f.pas>` | count modern syntax in the parse, uncapped -- `if-expr`, `is-not`, `not-in` (Delphi 13), `inline-var`, `inline-const`, `anon-method`, `multiline-string`; shapes, not text, so strings and comments never count (use it, not `query --text`, for "how much D13 syntax"). `--feature a,b` picks some, `--per-file` lists files with hits, `--hits` gives path:line:col, `--json`. Read-only (1.42) |
| `uses-recover --db <db> --library-db <lib> --hpp-dir <dir>` | what a compiled-only library unit depends on: every unit the index uses with no source in `--db` or a `--library-db`, with its interface `uses` from the vendor's `.hpp` header (DevExpress, EurekaLog ship them; RTL headers only with C++Builder installed), followed through sourceless targets; `--map <App.map>` (dcc `-GS`/`-GD`) adds `in_map` and `map_only` (linked, no header reaches it = implementation uses); `--project <App.dproj>` resolves unit aliases (`DCC_UnitAlias` + `WinProcs`/`WinTypes` defaults) first. Read-only unless `--apply`: then the recovered headers are STORED in `--db` (`files.language = 'hpp'`, interface `unit_uses`, project rows bound) so `cycles` / `impact` / the uses graph see past the library's edge; re-run after a re-index is not needed (the uses pass keeps the binding), re-run when the vendor library changes. Never reads a `.dcu` (owner ruling x2) |
| `compare --old R --command "<id> --target T --project P"` / `--in U.pas --line L [--update-doc]` | is this report still true? Reruns the report's COMMAND (in-process, no PowerShell; `--command` is read in either style, `"<id> --target T --project P"` (1.56) or `"<id> -Target T -Project P"` (1.55 and earlier), and a snapshot saved by 1.55 compares without spelling-only differences) against the current index and diffs the normalised text (forms CSV by row, chart by nodes and edges). Exit 0 same, 1 differs, 2 usage/setup, 3 stale index (the new run never accepts a stale index). `--new F` (two saved outputs, no rerun) / `--question ID --target T` / `--old-db` / `--db F` / `--auto` / `--save` / `--snapshot-dir D` / `--show` / `--format text\|json\|html` / `--open`; `--format json` is schema `compare/1`. Page: [compare](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/compare) |
| `migrate-reports <dir> [--dry-run] [--json]` | bring saved reports to the 1.56 COMMAND style (`<file-or-folder>...`, `--project <P.dproj>` adds that project's snapshot folder). `--json`: `{verb, dryRun, files, migrated[{path,format,line,old,new}], current[..reason], leftAlone[..reason], failed[..reason]}`. A left-alone file is never an error (exit 0); `compare` reads both styles. |
| `metrics --db <db> [--level routine,class,unit,folder\|all] [--in <prefix>] [--top <n>] [--save] [--trend] [--halstead] [--duplication] [--json]` | complexity / size rows per routine, class, unit, folder (cyclomatic sum / max, body_loc, lines, comment lines, params, fan_in, fan_out; + repeated parameter groups, single implementors); read-only; `--save` appends a snapshot to `<db>.metrics.jsonl`, `--trend` compares the last two. `--halstead` (1.63, opt-in) adds Halstead volume / difficulty / effort and a 0..100 maintainability index per routine (JSON `halstead_*`, `maintainability(_min)`; text column `mi`). `--duplication` (1.69, opt-in) adds the duplicated-lines percentage, blocks and files (JSON member `duplication`, one text line). `--json` schemas `metrics/1`, `metrics-trend/1`. Exit 0 answered, 1 history file unreadable / not writable, 2 usage / bad index / `--trend` with fewer than two snapshots, 3 unknown flag. "Where is the complexity?" |
| `metrics --repair-order --db <db> [--findings <lint-all.json>] [--sort <column>] [--since <rev\|day>] [--coverage-db <idx>] [--json \| --html] [--output <file>]` | Where to start with many lint findings: units and routines ordered by findings, change history (git, hg; a routine by the commits its lines come from), callers, complexity and coverage, each with the reason and the next command; `--sort` takes one column instead. See the wiki page `repair-order` |
| `routine-history --db <db> [--in <path prefix>] [--name <part>] [--top <n>] [--max-files <n>] [--no-names] [--json]` | Who changed each routine last and when, with the number of commits and people its lines come from and the lines not committed (git blame, hg annotate). Kept beside the index in `<db>.routine-history.txt`, so a second run reads only changed files; the hover card, `site --history` and `metrics --repair-order` use it. `--no-names` prints letters. Exit 0 answered, 1 no history, 2 usage, 3 unknown flag |
| `import-tests --in <results.xml> [--in <results.xml> ...] --db <db> [--json]` | Reads the result file of a test run (NUnit 2 as DUnitX writes it, NUnit 3, JUnit XML), matches every test to a `[Test]` method of the index and keeps the last import in `<db>.tests.json` plus one summary line in `<db>.tests.jsonl`; the index is not written. Tests that match no method are listed. Exit 0 imported / 1 a file not writable / 2 usage, unknown root element, unreadable index / 3 unknown flag. Page: [test-results](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/test-results) |
| `tests --db <db> [--failed] [--slowest <N>] [--not-run] [--fail-on-failed] [--json]` | The last `import-tests` of this index: counts and every test with outcome, seconds and file:line; `--failed` only the failed and errored, `--slowest N` the slowest, `--not-run` the `[Test]` methods that no result covers (the unregistered test unit), `--fail-on-failed` exits 1 on a failure. Exit 0 answered / 1 a failure with `--fail-on-failed` / 2 usage or no import yet / 3 unknown flag. Page: [test-results](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/test-results) |
| `doc-coverage (--db <db> \| --project <x.dproj>) [--unit <name>] [--under <pct>] [--missing] [--baseline <file>] [--write-baseline <file>] [--changed-since <rev>] [--fail-under <pct>] [--json]` | Share of the public declarations that have a doc comment a person wrote, per unit and in total (the population of the rule `missing-doc`; a comment with generated text only is counted on its own). A gate for new code: `--baseline` fails for a declaration without documentation that is not in the file `--write-baseline` wrote, `--changed-since` for one on a line changed since a git or hg revision. Exit 0 = written, gate passed; 1 = gate failed; 2 = usage, no index, no baseline, unknown revision; 3 = unknown flag |
| `coverage --db <db> [--by unit|routine] [--under <pct>] [--changed-since <rev>] [--fail-under <pct>] [--json]` | Line coverage from the last `import-coverage`, per unit (or `--by routine`); `--under` lists only those below the percentage; `--changed-since` counts only the lines changed since a revision (coverage of new code); `--fail-under` exits 1 when the covered share is below it (a CI gate). Read-only. |
| `sbom --project <x.dproj> [--output F.cdx.json] [--exe E] [--app-version V] [--db D] [--library-db L\|none] [--catalogue F] [--map M.map] [--bsi [--creator N] [--creator-email A]] [--vex V.json] [--fonts]` | CycloneDX 1.6 JSON software bill of materials from the project index + library index (source closure; `--map` reads a detailed linker map and marks each component `drag-lint:linked` yes / partial / no; `--bsi` adds the BSI TR-03183-2 fields with `--creator` / `--creator-email` and names what it cannot fill, `drag-lint:bsi:unfilled`; `--vex` writes a CycloneDX VEX verdict per known vulnerability: `not_affected` `code_not_reachable` (no reference by name, no dispatch-reachable routine; 1.66: or only references inside library routines the caller walk proves unreachable from the project) / `code_not_present`, else `in_triage`, never `exploitable`); editable library catalogue `rules\sbom-libraries.json` (supplier, name, version, licence, purl; an unlisted group is "unknown supplier", never dropped); `--exe` adds its SHA-512. Read-only. Exit 0 written (`--out`, else stdout), 1 index / catalogue / exe unreadable, 2 no `--project` / no index, 3 unknown flag |
| `component-report (--project P \| --db DB \| --root DIR) [--class A,B] [--by-library \| --by-unit] [--units] [--places] [--fit CLASS] [--library-db DB\|none] [--json \| --html] [--output F]` | components on the forms (`.dfm` text, binary): per class components, forms, properties and events really set, code sets / reads, created only in code; unit and library; `--units` = uses entries that give no component and no type; `--fit` = used properties / events the class does not have (exit 1); 2.13: `--class` shows the values with counts and `not set: N (default X)`, JSON per property `values[]` (value, count), `not_set`, `default`, `default_may_differ` (a `stored` clause); JSON `component-report/1` with `not_known`; `--html` = a page for a person; form counts need no index |
| `font-report (--project P \| --root DIR) [--places] [--allowed-fonts] [--json \| --html] [--output F]` | fonts set in `.dfm` (text, binary) and code: units, places, sizes with the height of their letters, styles; per unit its fonts; `--allowed-fonts` prints the fonts in use as the `allowed_fonts` list of the lint settings; read-only, no index; JSON `font-report/1`: fonts (each with `origin`: windows-10, windows-11, windows-optional, office, microsoft-other, windows-system, unlisted), by_unit, places, not_known (computed / copied), without_name, problems; `sbom --fonts` = the same fonts as external components (CycloneDX 1.7) |
| `code-list <list>\|all (--db DB \| --project P) [--unit U] [--json \| --html] [--output F]` | lists to read before a clean-up, no defects: `own-unit`, `var-params` (could be `out` / `const`; `note` says when `out` clears the caller's value before the call), `used-outside`, `duplicate-names`, `called-once`, `recursive`, `marked`, `conditionals`, `literals`, `help-contexts`; own files only, one project; JSON `code-list/1`: notes, lists[{list, title, count, rows[{name, kind, unit, file, line, ...}]}] |
| `export-texts (--project P \| --root DIR) [--repo R] [--output F] [--separator comma\|semicolon\|tab] [--skip-marked] [--language L] [--only-open]` | with `--language`: also `translation_L,state_L,was_L` (state new, ok, outdated, offered); every user-visible text as CSV (UTF-8; BOM only with `--output`): `key,kind,text,no_user_text,place,file,line,property,item,max_length,note,text_hash`; `no_user_text` = why it probably is no text for the user, empty = it is one; a text Excel would change has one leading apostrophe; counts on stderr, then `N text(s) of the table can be a password` with `file:line  reason` for each (place only: no character, no length, no shape of the text; its table row is not masked), exit code unchanged; read-only, no index; exit 2 also when a file was not read to its end |
| `import-texts --project P --language L (--from T \| --undo) [--repo R] [--output F] [--clear-empty] [--remove-gone] [--apply]` | reads the table of `export-texts --language L` back into `_DL-REPO\<project>.L.po` (PO-like). Preview unless `--apply`; writes that file and its `.undo` only. Refused rows are printed as `row N REFUSED: <reason>` with key, text, translation. An outdated or offered translation that comes back unchanged is not taken until `state_L` is `ok`. Exit 0 all taken, 1 rows refused, 2 usage or unusable table, 3 unknown flag |
| `check-texts --project P --language L [--repo R]` | compares the kept translations with the texts of today: `OUTDATED`, `RENAMED`, `OFFERED`, `GONE` lines and a line of counts; new texts are only counted. Exit 0 nothing open, 1 something new/outdated/offered |
| `form-check (FORM \| --project P \| --db DB) [--form NAME] [--library-db L\|none] [--font-change "OLD[:SIZE]=NEW[:SIZE]"] [--scale PCT] [--text-growth PCT] [--language CODE] [--font-as "OLD=NEW"] [--target-compiler VER] [--html F] [--pages DIR] [--json]` | all rules of category `visual` (also the ones OFF by default) on the forms of an indexed project, text and binary `.dfm`; same findings as `lint-all --rule <those ids>`; read-only; JSON `form-check/1`: findings (count), possible (count), rules[{id, title, on_by_default}], forms[{name, file, pixels_per_inch, findings[{no, rule, severity, control, class, line, message, frame{left, top, width, height} in form pixels or null + why_no_frame}], possible[{rule, control, class, line, message, why}] (no findings: places code can change; look yourself; not in a what-if), not_judged[text: controls and the reason; not in a what-if]}], not_read (forms nothing is known about), partly_read (a part of the form or of its ancestor is missing), texts{measured, height_only, not_measured, reasons[{why, count}]} (how much was looked at: read it before you trust 0 findings), notes, unreadable_files (path and reason); `--html F` = page with an SVG picture per form, `no` = the frame; `--pages DIR` = one page per form, `page` in its JSON; what if (`--font-change`, `--scale`, `--text-growth`, `--language CODE` = the captions import-texts keeps, needs `--project`; writes nothing; only rules that can compare, the others are in notes): what_if, new_findings, per form touched, gone, notes, per finding change = new / kept / unsure; `--target-compiler 5` (or an index of a Delphi 5 project) = forms drawn and judged after loading, per form `loaded` (sentence); `--font-as` = stand-in for a missing font; exit 0 also with findings, 1 = did not run, 2 = usage / no index / no such form, and with a complete answer: a form is in not_read or partly_read |
| `format-method --in U (--line N \| --qname TClass.Method \| --range A-B) [--ini F \| --no-ini] [--file-name U] [--formatter EXE] [--apply] [--json]` | one method formatted, every other byte of the unit kept; preview unless `--apply`; `result` in the JSON (`format-method/1`) is `change`, `same`, `refused` (with `reason` and `message`) or `failed` |
| `undo-change --in F [--json]` | the last change of `format-method`, `rename`, `document`, `font-replace` or `lint` / `lint-all --fix` with `--apply` taken back (the middle three since 2.16), all files or none; refused when one was changed since |
| `form-colours (--project P \| --db D) [--library-db L] [--form F[;F2]] [--code] [--all] [--apply \| --undo] [--json \| --preview-json] [--output F]` | fixed colours equal to a colour of Windows -> `clWindow` / `clWindowText` / `clBtnFace` in `.dfm`, with `--code` in units; preview without `--apply`, all files or none, backups, `--undo`; JSON `form-colours/1`: items (file, line, control, property, old, new, changes, reason, sentence) |
| `form-realign (--project P \| --db D) [--library-db L] [--form F[;F2]] [--max-client-width N] [--max-client-height N] [--target-compiler VER] [--apply \| --undo] [--json \| --preview-json \| --html] [--output F]` | repair cut texts, labels under fields, controls cut off by a panel or group box that is too small (2.17: the container grows where there is room; 2.20: one tied to the right or lower edge is pulled in, move `inside`), and buttons cut off by the window border (`Width` / `Height` get the lost pixels) in `.dfm`; preview without `--apply`, all forms or none, backups, `--undo`; `--json --html --output F` = page in F and JSON on stdout; JSON `form-realign/1`: findings (moves or reason + sentence), changes (control, property, line, old, new), scaled_off (the form gets `Scaled = False`: rule dfm-scaled-at-load, Delphi 5 and older), not_read, partly_read; a partly read or UTF-16 form is never written; exit 2 with an answer = a form is in not_read or partly_read |
| `form-remove-container (--project P \| --db D) [--library-db L] [--form F] [--name N] [--apply [--no-compile-gate] [--platform P] [--rsvars B] [--build-timeout S] \| --undo] [--json \| --preview-json]` | take a `TPanel` / `TGroupBox` / `TRzPanel` off a form, field and object together, its controls stay at their place on the screen; no `--name` = list of all with reasons; preview without `--apply`; `--apply` needs `--project` (builds before and after) or `--no-compile-gate`; JSON `form-remove-container/1`: containers (can_go, reasons with file + line, changes, notes), backups; exit 2 = the named one is refused |
| `font-replace (--project P \| --root DIR) --from "A" [--from "A2"]... --to "B" [--size-map "8=9"] [--include-alike] [--select F] [--db D] [--library-db L] [--fail-on-new-visual] [--apply [--backup-dir D]] [--json \| --preview-json \| --html] [--output F]` | replace a font in `.dfm` (text, binary) and code; dry run without `--apply`, all files or none, backups; needs no index, with one the texts the new font cuts are warnings and `visual` (checked, reason, forms, new, not_checked) counts them; `--fail-on-new-visual` = exit 2, nothing written, also when not checked; 2.13: several `--from` = one plan, one backup per file (JSON `from_fonts`), `--backup-dir` = backups below that folder; JSON `font-replace/1`: plan, changes (id, file, line, old, new, takes, overrides, notes, warnings, chosen, held_back), undecided, held_files, refused_files; `--select` = ids below a `# plan <id>` line; exit 2 = nothing written |
| `map-report --map M.map [--top N] [--json]` | units a detailed linker map links, biggest first: bytes (all segments), share, segments; read-only, no index; JSON `map-report/1` is never cut by --top |
| `team-export --project <x.dproj> [--db <db>] --output <store folder> [--revision <rev>] [--commit-time <iso time>] [--branch <name>] [--name <project>] [--author] [--no-messages]` | Runs `lint-all` and stores its result, the metrics line and the coverage totals as one zip per project and revision in a shared folder; no source text, full path or user name ([team-results](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/team-results)) |
| `pr-report --project <x.dproj> [--db <db>] --base <rev> --output <comment file> [--previous <bundle.zip>] [--format markdown\|github\|gitlab] [--min-new-coverage <pct>] [--fail-on error\|warning\|info\|hint\|none]` | Runs `lint-all` and writes the text of a pull-request comment: the new findings on lines changed since `--base` (20 at most, then a count), the fixed ones and the status pass / fail; `--previous` names the `team-export` zip of the base revision (a finding it holds is not new). `--min-new-coverage` adds the coverage of the changed lines (from `import-coverage` line data) and fails the status under the limit; `--format gitlab` writes a GitLab Code Quality report (JSON) instead of a comment, with a sample `.gitlab-ci.yml` in the wiki page. A hidden marker line lets the build step replace its earlier comment; drag-lint never posts. Exit 0 written + pass, 1 written + fail (a finding reaches `--fail-on`, or new-code coverage is under the limit), 2 usage, 3 unknown flag ([pr-report](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/pr-report)) |
| `team-site --store <store folder> --output <html folder>` | Static pages of that folder, no server: trend by severity, new and fixed findings since the previous revision, top rules and units, size, coverage. A trend breaks, with the reason, where runs are not comparable |
| `site (--db D \| --project P) --output DIR [--max-pages N] [--full] [--source] [--guides DIR] [--link NAME=DIR[=URL] ...] [--rtl-help] [--library-db DB\|none ...] [--history [--no-names]]` / `site (--db D \| --project P) --guides DIR --check-guides` | static offline HTML API reference of a project index (hub + search, page per unit and class / interface with DocInsight text, members, one chart; deterministic). Read-only. `--history` says on each routine when and by whom it was last changed (`--no-names`: letters). `--source` adds a page with the highlighted source text of each unit (an anchor per line, names linked). `--guides` makes pages of the Markdown files below DIR (`[[Unit.TClass.Member]]` links, `region:Unit.Name` code blocks, "mentioned in" on the reference pages); `--check-guides` writes nothing and prints each dead link as `file(line): name, nearest: name`, exit 1. `--link` links the types and units of another project to the site in DIR (or to its URL), `--rtl-help` those of the RTL, VCL and FireDAC to the online help; a name neither holds gets no link and nothing is loaded; `--library-db` names the index that says which unit declares a name (default: the manifest's). A type page lists its inherited members. Exit 0 written, 1 index / dot failure, 2 usage / no index / not a site folder, 3 unknown flag |
| `explorer (--db D \| --project P) [--output F.html] [--findings lint.json] [--changes-since REV\|DAY] [--owners] [--json] [--no-source-links]` | Project Explorer: one offline HTML page with the own units, classes and routines by area, with source links; the map can be coloured by size, complexity, findings (`--findings`, a `lint-all --json` document), coverage (from `import-coverage`) commits (`--changes-since`) and number of authors (`--owners`: counts, no names); `--json` = the same data (`drag-lint.explorer/1`: areas, units with measures, links, routines with their certain calls, maps, tour); `--no-source-links` leaves out every full path, for a file that leaves the team. Same index, same bytes. Read-only. Exit 0 written / 1 index unreadable or file not writable / 2 usage, no index, no own units, unreadable findings or history / 3 unknown flag |
| `explorer (--db D \| --project P) [--output F.html] [--json] [--no-source-links] [--wiki DIR [--guides DIR] [--link NAME=DIR[=URL] ...] [--rtl-help] [--library-db DB\|none ...]]` | Project Explorer: one offline HTML page with the own units and classes by area, with source links; `--json` = the same data (`drag-lint.explorer/1`: areas, units, links, maps, tour); `--no-source-links` leaves out every full path, for a file that leaves the team; `--wiki DIR` = a folder instead: overview, a page per area, the map and the `site` pages, linked both ways (needs Graphviz; a re-run writes changed files only). Same index, same bytes. Read-only. Exit 0 written / 1 index unreadable or file not writable / 2 usage, no index, no own units / 3 unknown flag |
| `datamodule report <X> (--db D \| --project P) [--json]` | what does data module X hold, who uses it: components by connection, per-dataset code calls and .dfm bindings (`DataSet = dmMain.qryCust`), consumers, links, unused components; a ViewModel with dataset fields is a code holder (1.67) |
| `datamodule list [--all] (--db D \| --project P) [--json]` | which data modules are big / have unused parts: one line of sizes per module, biggest first (1.67) |
| `datamodule split <X> --plan [--threshold N] (--db D \| --project P) [--json]` | how would data module X split into smaller ones, and which units / forms would change: parts with components, handlers, routines, consumers, the core, refusals; plan only, nothing written; MCP: `datamodule_split_plan` (2.2) |
| `datamodule split <X> --part N --preview-json --project P` / `--part N --apply --project P [--plan-hash H] [--no-backup]` | what would moving part N of data module X into a new module change (refactor-preview/1, nothing written), and do it behind the compile gate (build, write all or none, build, roll back on failure); exit 0 applied, 1 gate refused, 2 named refusal; MCP: `datamodule_split_preview` (2.2) |
| `data modules\|probe\|list\|export\|resume\|discard [--kind K] [--conn-file F.json \| --conn-env VAR] [--password-stdin] [--table T[,...]]... [--describe T] [--output NEWDIR] [--job-dir DIR] [--batch-rows N] [--timeouts name=ms,...] [--apply] [--verbose] [--json]` | (1.67, experimental) plug-in data modules `dl-data-<kind>.exe`, protocol dl-data 1: `modules` = what is installed and usable (manifest `data.modules.<kind>` > `<engine>\modules\` > `modules\x86\`, never PATH); `probe --kind`; `list --kind --conn-file` (+ `--describe T`); `export` = source module -> CSV module into a NEW folder, batches of `--batch-rows` (1000) with one flushed BATCH journal line each in `<out>\.dl-data-job\journal.txt`, counts + chains checked, dry run without `--apply`, `--timeouts` host waits, `--verbose` module stderr; `resume --job-dir` = continue from the last committed batch; `discard --job-dir` = delete a job-owned export folder only. `--conn` / `--password` are refused (use `--conn-file` / `--conn-env` + `--password-stdin`). Exit 0 / 1 warnings / 2 refused / 3 unknown flag |
| `happens-before (--a <event> --b <event> \| --preset randomize\|format-settings\|before-app-run\|before-login [--a <event>]) --db <db> [--json]` | order question over index sites: YES / NO proven, MAY otherwise with a reason per site; events write: / read: / call: / extcall: / extwrite: / app-run: / site: / use: / free: / final-free: / held:; presets randomize, format-settings, before-app-run, use-after-free, finalization, lock-held-when. `--max-routines N` (default 2000), `--max-seconds S` (default 60, 0 = none). Exit 0 YES, 1 NO or MAY, 2 usage / unknown target / missing or stale `--db`, 3 unknown flag |
| `run-order start\|end --project <x.dproj\|x.dpr> [--platform win32\|win64] [--config <name>] [--define A;B] [--depth N] [--own] [--json \| --html] [--output <file>]` | a program crashes or hangs while it starts or ends: every step before `Application.Run` / after it returns, in the true order for that build, each with `file(line)`, what it calls and frees one level deep. In JSON each mark has `severity` `warning` (the source shows a use of something freed) or `note`; no warning is no proof. `--own` = only units of the project. No index needed |
| `ask <id> --target T --project P` / `--in U.pas` / `--db D` | one report question (47 ids, incl. `value-origin` / `value-use` -- rows tagged `[currency value]` etc., the class of the value --, `class-diagram`, `sequence`, `control-flow`, `sent-not-handled` (needs `--counterpart-db`), `dependency-matrix`, `main-sequence`, `architecture-delta` (needs `--counterpart-db`: the before index, `--db` is the after index), `risk` (ranks routines by complexity x missing coverage; feed it with `import-coverage`), `hotspots`, `change-coupling` (`--since <rev|YYYY-MM-DD>`, `--min-support N`), `container-map`, `field-journey` (1.65), `table-relations` (ER page of the field repository: FKs, stored FORM/HAND relations, DESTTABLE lookups; `--target project|TABLE [--depth N]|<form>`; table_relations.csv), `form-data-map` (one form or data module: datasets, sources, master-detail, bound controls, lookups; DataSet/MasterSource loops red; form_data_map.csv), `findings-map` (treemap of lint findings per unit: `--mode density|severity`, `--to <old lint-all.json>` = new/fixed; `--target project` runs lint-all; findings_map.csv), `thread-map` (thread entries and the UI classes, globals and DI resolves they reach; `--depth`, default 4; thread_map.csv) (1.66), `datamodule-map` (`--target <module>`: components by role, who binds / calls each, links to other modules, unused components; 1.67), `knowledge-map` (units at risk because few people have changed them, from the git or hg history: people and shares per unit, single-owner units with the most used first; `--if-leaves "<person>"` = units nobody else changed, `--no-names` = letters A1, A2 for names, `--since`, `--html` = one page on stdout; with `--json` the map is the member `report`, schema `drag-lint/knowledge-map/1`; no `--target` needed; about units, never a rating of people; 2.9)) as text: the DocInsight remarks block the IDE Reports menu copies, or `--plain` for the plain answer (header, COMMAND, BUNDLE, INDEX, text). Every question is answered in-process on the live index; no PowerShell is needed. Exit 0 answered, 1 refused, 2 usage/setup, 3 stale index (stderr prints the incremental reindex command; `--allow-stale` answers anyway). `--to B` / `--server-db` / `--sql-db` / `--counterpart-db` / `--depth` / `--cap` / `--surface-cap` / `--control` / `--mode` / `--max-rows` / `--since` / `--min-support` / `--coverage-db` (risk: the test project index that holds `import-coverage` / `import-tests`; coverage and the last test result show with their date) / `--out-root` / `--pairs-file` / `--open` / `--resolve-only`. Page: [ask](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ask) `--json` = one `drag-lint/ask/1` document (exit 0/1; nothing on stdout for 2/3). `who-calls` / `what-it-calls` / `path`: one overload is `--target "U.T.M(Integer)"` or `U.T.M@<line>`; stderr says the answer is for one of N. |
| `describe --bundle <folder> [--dry-run]` | an opt-in, labelled AI-written paragraph beside a chart bundle (`description.ai.md`, a box in `index.html`, `meta.json` `aiDescription`), from the bundle's `facts.json` only (names, relative files, lines, counts -- never source). OFF by default: `aiDescribe.enabled` in `%APPDATA%\drag-lint\settings.json` (exit 2 naming the setting otherwise; `DRAGLINT_AI_DESCRIBE=0` is an organisation kill switch). One OpenAI-compatible endpoint (default `http://localhost:11434/v1`); a non-local endpoint needs `allowRemote`. The answer is validated (every cited `[nN]` exists in the facts, every sentence with a number or a node name is cited, 120 words) or nothing is written (exit 1). `--dry-run` / `ask --describe-dry-run` print the exact request (key shown as `Bearer ***`) and send nothing. `compare` never reads the description. `document --qname X --describe-in-remarks <bundle> [--apply] [--no-backup]` copies the validated text into X's doc block as an `<ai-description>` element (one `AI-written (<model>, <date>, facts <sha12>):` line per sentence, no `drag-lint:auto` marker, outside the facts fence): autodoc keeps it byte-for-byte, `--strip` and doc-drift ignore it; no model call; exit 2 when off / bundle unusable / about another symbol, 1 when X has no doc block yet |
| `ai-credential set\|clear\|status --integration describe [--endpoint <url>]` | the ONE credential store of every drag-lint AI feature: Windows Credential Manager, target `drag-lint/ai/<integration>/<host>`. `set` reads the key from a prompt (no echo) or stdin, never argv. `DRAGLINT_AI_KEY` is the less secure headless fallback. The key is never written to settings, logs, bundles or dry-run output |
| `surface --qname U.T` | class surface / member signatures (`--include-impl`, `--all-visibility`) |
| `slice --qname U.T.M` | one symbol's source body |
| `typeat F:L:C` | resolve the identifier at a cursor position; JSON `by_name_only: true` (text line `Guess:`) = found by spelling alone, not a fact; several such candidates = `resolved` empty, exit 1 |
| `hover --qname U.T.M` | hover card (`--format plain\|md\|json`; `--line N` picks one overload of an overloaded qname by its declaration or implementation line -- without it the first is shown and a stderr NOTE names the overloads). On an **interface** it also answers "what satisfies this contract": `Implemented by:` (classes) and `Extended by:` (derived interfaces), capped with a `(+N more)` suffix. Absent entirely when nothing implements it -- never `(none)`. `--format json` also carries `effect_free` (-1/0/1), `effect_summary` (`g,h,s,p<k>,?`) and `effect_witness` -- the stored purity verdict and its first blocker -- plus `type` / `declared_in`: the declared type of a property/field/var/const/param/local, and for a bare `property Text;` the ancestor that declares it (the type itself is stored by `index`, prop-types stage; hover is read-only) |
| `helpers-of T` | record/class helper edges targeting type T |
| `top` | most-depended-on symbols (`--by fanin`, `--limit N`) |
| `gain` | counted savings: sums `%LOCALAPPDATA%\drag-lint\usage.log` (one line per `context` / `query` / `find-callers` run, best effort, off with `DRAGLINT_USAGE_LOG=0`) per verb and per day -- `tokens_returned`, `tokens_avoided` (= source bytes the answer stood in for / 4), ratio (`--since yyyy-mm-dd`, `--json`). `tokens_returned` is measured for `context` (bundle estimate) and `query --text` (printed characters / 4) and estimated at 15 tokens per row for the other readers. |
| `overview` | the agent's first call: one bounded page (freshness, counts per kind, units by layer, top fan-in, entry points, forms); `--max-rows N`, `--json`; a capped section says `N omitted by cap M; rerun with --max-rows K` |
| `report` | codebase health in one bounded page, library stubs excluded: god nodes / god units (degree >= max(10, mean + 3 sd), role hub / widely-used / orchestrator) and surprising connections (against-flow, rare-link) across folders, and the unit communities with a graph header line, cross-community links (the only link between two communities) as a third kind of surprise, the isolated units, "questions to ask next" (runnable drag-lint commands, no AI) and the key paths of the top surprising pairs; `--limit N`, `--json` (report/1), `--format dot`, `--render <folder>`; metrics: wiki page report |
| `communities` | groups of own units (or routines) that use and call each other (Louvain, the pass Project Explorer splits large folders with): id, size, cohesion, label, members; `--level unit\|routine`, `--resolution <r>`, `--exclude-hubs`, `--limit <n>`, `--algorithm louvain\|leiden` (leiden: no disconnected group), `--stability` (modularity, disconnected count, stability score), `--json` (communities/1), `--output <file>`; wiki page communities |
| `codemap new\|add\|remove\|related\|group\|note\|show\|check\|list\|edit <map> [<qname>...]` | a map of chosen units, types, routines and fields in `_D-RAG\maps\<map>.dlmap.json` (schema `codemap/1`: names, groups, notes; no link, no path). `show [--json\|--html\|--dot]` reads the links from the index (`codemap-show/1`); `related --kind callers\|callees\|uses\|used-by\|ancestors\|descendants\|fields [--add] [--json]` finds neighbours; `group ... --group <group>\|--clear`, `note ... --text "<note>"\|--clear`; `check` exits 1 and gives the nearest names for a node that is gone or ambiguous. Overloads: `"Unit.Class.Method(Integer)"`. Exit 1 = a name does not fit, nothing changed; 2 = usage, index or map file `edit --do <step>` is what a click in the DL Console (Charts, Project: Maps) or RAD Studio (drag-lint > Reports > Maps of the project) runs: a working copy, one page, exit 1 = refused. |

**Analysis / reports (call graph, deps, cycles, impact)**
| Verb | What it does |
|------|--------------|
| `context --task "verb qname"` | curated context bundle (doc + surface + body + callers); `--full-surface` only for form/DFM work; `--max-callers N` caps the caller list and `--context N` the source lines around each; on a whole TYPE `--max-body-tokens N` caps the method bodies (default 20000, 0 = every body; the rest are listed as header + line range under `## Omitted bodies`, and their member docs leave the class surface; `"modify TFoo Bar"` always keeps `Bar`'s body and docs); the Library calls count includes query-time library-bound calls (json `library_calls.via` stored|oracle), from `--library-db <lib>`, else the manifest's library for the DB's platform; `--library-db none` turns that off. Adds a `## Wiki` section when the task phrase matches a `dl:wiki` alias (suppressed by `--no-docs`). **A qname that resolves to nothing now exits 1 and says `NOT FOUND`** -- it used to render an empty bundle at exit 0 |
| `impact --qname U.T.M` | transitive caller blast radius (`--depth N`; a routine walks its resolved callers, as `find-callers --resolved`; a qname naming no symbol exits 1); an interface method also lists its implementors, an implementor the interface sites reaching it (`--format json`: `implementors`, `via_dispatch`). `--all-projects` (no `--db`; `--platform`, `--config`): every manifest DB, one block per section; a project DB answers callers + implementors, the library declarations only; a section it could not ask is a `NOT INDEXED` / `OLD SCHEMA` / `UNREADABLE` / `STALE` line with its repair command. **Read `complete` / the coverage line before trusting a low count**: it covers manifest sections only, you run the repairs, and counts match by name |
| `implementors --target IFoo\|IFoo.Bar\|TFoo\|TFoo.Bar` | interface report: implementing classes (lists / via / inherited / delegated), the method answering each interface method per class, member call/use sites (RB-5); `--uses`, `--max-sites N`, `--library-db` + `--include-library`, `--format text\|json\|dot\|mermaid` |
| `wiring --qname IIntf\|TForm` | Spring4D DI edges + DFM event handlers (`--coverage` for unresolved DI registrations) |
| `find-callees --qname U.T.M \| --name <bare> [--db P --db LIB \| --library-db LIB]` | resolved outgoing calls of a routine (`--name`: every routine of that bare name, each under a `# <qname>` header when several -- the find-callers spelling, 1.52.1), one line per call SITE (a target called N times repeats N times; distinct callees: `callgraph --qname U.T.M --direction callees --depth 1`); library-bound callees follow, marked `(library`, in text, and as `{"external": true, "via": "edge"\|"oracle", "receiver_type": ...}` rows in `--json` (`edge` = stored `refs.external_target`, `oracle` = bound at read time against the named library). With no library open the text ends `M external (library not open)`. 1.68 (GitHub #24): a routine only ASSIGNED or PASSED there (`R.OnPage := Handler`, `R.Attach(Handler)`, `@Proc`) is an address edge -- text `[address]`, json `"edge": "address"`; `--calls-only` leaves it out. 2.13: the `GetEnumerator` / `MoveNext` rows of a for-in over an array, a string or a set are left out; `--all` lists them |
| `flow --from A [--to B]`, `flow --to B` | `--to B` alone: what starts B, backward to the component event, timer or message that begins the chain (2.20; the call verbs show calls only). A and B can be a component or event: `tmrAuto`, `TfrmMain.btnGo.OnClick`. `--from`: what CAN run after routine A, also where no call leads: window messages to `message` methods, timers to `OnTimer`, event properties, `Invalidate` / `Repaint` to `Paint` and `OnPaint`, `Application.OnMessage`, form, thread and dataset events (`--depth N`, `--min-confidence medium` = no guesses, `--only-project`, `--json` = `flow/1`). `?` = only known at run time; low links are listed, not followed. A = the program name: starts at the main block of the .dpr. Use it for "why does this run twice / late / by itself"; exit 1 = no way to B, 2 = unknown or ambiguous name |
| `flow --deadlocks` | where threads of the project can wait for each other for ever: main thread and worker over a lock or a wait, two locks in opposite order, callbacks run under a lock. `PROVED` = both sides with their calls; `POSSIBLE` = the line `missing` says what is not proved; `CHECKED` = a callback with nothing against it. On a platform library or a `--shallow` index it says `not complete` (`light_files`) and proves nothing. Read-only, only `--json` (`deadlocks/1`) and `--db`; not in the MCP tool |
| `call-path --from A --to B` | shortest resolved call path A -> ... -> B, with a `CONDITIONAL` line per call that runs only under a condition (JSON `conditional`, 2.11) (`--max-depth N`; exit 1 = no path; walks address edges -- a handler assigned or passed -- unless `--calls-only`, 1.68; `--run-time` counts messages, timers, events, forms, threads and datasets as steps too, 2.8; `--uses` with two UNIT names = the shortest chain of `uses` entries, one hop per line with interface/implementation and file:line, exit 1 = no chain, 2.1) |
| `callgraph --qname X` | N-deep resolved call tree; a call under a condition is marked `CONDITIONAL only when ...` (JSON `only_when`, 2.11) (`--direction callers\|callees`, `--depth N`, `--calls-only` (skip address edges, 1.68), `--json` or `--format text\|json`; cycle-guarded; `--format dot\|mermaid` is refused -- use `reverse-calltree`) |
| `reverse-calltree --qname X` | N-deep call tree with call sites; a call under a condition is marked `CONDITIONAL only when ...` (JSON `only_when`, 2.11) (`--direction callers\|callees`, default callers = *upward* "who calls X"; `--depth N`, `--calls-only`, `--format text\|json\|dot\|mermaid`) |
| `butterfly --qname X` | composes callers (upward wing) + callees (downward wing) into one chart; a call under a condition is marked with it in every format (JSON `only_when`, 2.11) (`--depth N`, `--calls-only`, `--format dot\|mermaid\|text\|json`, default `dot`; static-export counterpart to the in-IDE butterfly tab). 1.69: the DOT of `butterfly`, `reverse-calltree`, `implementors`, `graph` and `cycles --format dot` comes from one writer -- parallel call sites merged into one edge `xN`, nodes `Class.Method` + unit (tooltip = full name), coloured by unit with a one-row legend at the bottom, root highlighted; `cycles` draws each cycle as a ring with ONLY the edge the fix plan breaks in red, labelled `fix breaks this`. `--render <folder>` on those five verbs lays the DOT out with Graphviz into a chart bundle (`index.html`, `graph.svg`, `graph.png`; prints `BUNDLE <folder>`; exit 3 + `DOT <file>` without Graphviz) -- the IDE's Show as Graph |
| `proptree --qname X` | recursive deep-property enumerator: flattened dotted paths of a class's own + inherited properties, recursing into class-typed types down to `TPersistent` (`--depth N`, else the `#depth N` of the `--rules <book>`, else 5 -- a K-segment path needs depth >= K-1; a bad value exits 2; `--no-to-persistent`, `--refs-as-leaves` leaves `TComponent`-typed properties unexpanded -- references, not owned sub-objects; `--no-write-back` is accepted and changes nothing: the command only reads, and the type of a property that is declared again without one is stored while the index is made; `--min-visibility published\|public`, `--format text\|json`; `--progress-interval S` (off by default: one JSON line on STDERR at most every S seconds while the tree is built -- `{"progress":{"elapsed_s","verb","class","depth","max_depth","classes_done","classes_queued","nodes"}}`; stdout unchanged; every stderr line is flushed BEFORE the stdout document, which is written in one piece -- a merged pipe reads notes, then the whole document; cancel = kill the process), rejected by convert-apply / convert-validate with exit 3; JSON schema `proptree/2` -- adds per-leaf `is_writable`/`visibility`/`member_kind` + class-accurate `type`, additive over `proptree/1`) |
| `convert-scaffold --from F --to T` | auto-draft a VALID reFind-superset conversion-rules file from the real F/T property trees: concrete `#link` on 1 leaf-name+type match, `???` for ambiguities, `DROPPED` notes for orphaned source props (`--output <f>`, `--only-used` + `--project P` = only the properties the forms and code of the project use, about one line each -- prefer it; `--all-paths` = also what no form file can set, left out for `dfm`: below unpublished properties (Parent, Canvas) and other components (PopupMenu, Images); past 20,000 paths the default depth is lowered; `#note not listed` lines say so; `--surface dfm\|pas` default `dfm` -- restricts auto-linked TARGETS to writable/in-surface leaves; `--depth N` / `--rules <book>` with the same `--depth` > `#depth` > 5 precedence as `proptree`; `--progress-interval S` as `proptree`) -- see `docs/CONVERSION-RULES.md` |
| `convert-validate --rules F` | parse + validate a reFind-superset conversion-rules DSL; `--from`/`--to` check `#link`/`#default` paths against the real `--from`/`--to` classes (a bare `--from TLabel` resolves through the book's own `#convert` qualification of it, else a lone unit-level declarer -- never a nested class, never the first class of that name; an ambiguous one exits 1 with `ERROR: --from TLabel is ambiguous -- declared by <units> ...` and one `  use: --from <Unit>.TLabel` line per candidate, and `convert-reemit` does the same), resolved lazily per class, segment by segment, with no tree built and no depth limit -- `--depth` is not used by validation (nor by `convert-reemit`); on the `.dfm` surface the leaf must be published and each hop published, or public and class-typed (ruling R8); a private member never resolves; a path whose members all EXIST but one is inaccessible (private or protected anywhere, a public leaf; a non-class-typed hop is NOT FOUND whatever its visibility; a path into a private member stops there) is a WARNING on stdout, not an error -- `line N: warning: <path>: <Member> is <visibility> in <Class>; never applied unless a descendant class changes its visibility` -- only a segment naming no member is "not found" (exit 1); no JSON mode; a `#link` glyph expression (`<FromPath> G[I/N]`, stitched `G[1/6]G[2/6]`, per-N alternatives by comma, `G[count]`) is checked in either mode, errors name its column; `line N: warning:` lines never change the exit code; `convert-apply` refuses a G-linked book until CV-2 realises it; a From-only header (`#convert TFoo -> `, trailing space and no To, or `#convert TFoo`) parses as From `TFoo` with an empty To and is a `line N:` error `#convert TFoo has no To type` -- never a class named `TFoo ->` -- and `#useswap X -> ` is `#useswap X has no replacement unit` (1.20.6, R27) (`--print-parsed`; `--glyph-stitch` also errors on a G-link whose `--from` class has no glyph-count reader; exit 0 valid / 1 errors / 2 bad args) |
| `convert-apply --unit F.pas [--unit G.pas ...] --rules F --db D` | `--glyph-stitch` (OFF by default; without it a `G[I/N]` book is refused) slices and stitches a `TBitmap` strip per the book's glyph expressions on the `.dfm` surface; apply/1 `glyphs[]` (always present) lists each outcome. Rewrites all 5 conversion surfaces (`.pas` decl retype, `.pas` uses-add, `.dfm` object-block re-emit, `.pas` property/event access-site rewrite, runtime-creator retype + TODO marker) for `.dfm` instances matching a `#convert` rule; dry-run (preview) by default, `--apply` writes for real with `.BCK<n>` backups + `recovery.txt` unless `--no-backup` (`--only Name1,Name2,...` to restrict instances, or `--only-type Type1,Type2,...` (1.47.0, `only_type`) for every instance of those bare From types -- exclusive with `--only`, both = exit 2 -- matched case-insensitively; a name matching no `#convert` instance is ignored, never an error, and reported in JSON `only_matched[]` / `only_unmatched[]` (always present, spelled as given) and a text line `--only: no #convert instance named X (ignored)`, 1.23.0); **batch** (1.23.0): `--unit` may repeat -- every unit runs in ONE process with one rule-book validation and one member cache (DMTEST, BDE-to-FireDAC.rules: 3 units 45.7 s batched vs 114.7 s as three processes); text prints one `=== unit i of N: <path> ===` section per unit and a `batch: N unit(s) -- a ok, b refused, c failed; classes_built K; exit E` line; JSON is ONE `apply-batch/1` document `{schema, mode, rules_file, units_count, ok, exit_code, ok_count, refused_count, failed_count, classes_built, units[]}` whose `units[]` are ordinary `apply/1` objects in `--unit` order, each equal to that unit's single-unit run (`classes_built` included: the unit's own; the wrapper's is the run total); under `--apply` a unit with a read-only or locked file fails alone (exit 2, `cannot write <file>: ... -- unit not changed, nothing written`) before anything is written (a single `--unit` still emits a bare `apply/1`); a unit's refusal or failure never stops the others and the exit code is the worst unit's; gate on `capabilities.batch_units`; 1.33.0: every `apply/1` (single or `units[]`) carries `exit_code` (that unit's), a `--unit` no `--db` indexes is REFUSED (dry run and `--apply`, reason `<unit> is not covered by any supplied --db ...`), and `--progress` writes one STDERR line per finished unit `{"progress":{"verb":"convert-apply","unit_done":i,"units":N,"unit":...,"ok":b,"refused":b,"exit_code":E}}` (stdout unchanged, off by default; gate on `capabilities.batch_progress`); `--format json` (or `--json`) emits schema `apply/1` -- the six report surfaces plus `items[]`, one typed entry per reported line carrying a machine-readable `kind`, so an agent can DISPATCH on the conversion remainder (the `todos` / `reemit_notes` / `warnings` subset) instead of parsing prose, plus `resolved_defaults[]` -- informational receipts (a property absent because it sat at its declared `default`, carried across explicitly), kept OUT of `items[]` since 2026-09-14 because on a real form they run to thousands and buried the remainder. `items.length` always equals the sum of the six arrays and **`resolved_defaults` is NOT part of that sum** -- **step-by-step agent procedure in [`docs/AI-CONVERT-RUNBOOK.md`](AI-CONVERT-RUNBOOK.md)**; DSL reference in `docs/CONVERSION-RULES.md`. **StripDB value cast** (1.27.0, C15): `#link TableName <- TableName : StripDB` with the shipped castlib (`cast StripDB` / `value strip-db`) removes one trailing `.db` (any case) from the string in the `.dfm` of each converted instance and in `.pas` assignments `<inst>.<Prop> := '<literal>';` whose literal is followed on the SAME line only by blanks / closed comments and `;` (anything else -- a literal ending its line, `#nn`, `+`, an `else`-ended statement -- is a check); other right-hand sides, reads, and every OTHER reference to the member (a `with` block, an unverified site) get no edit and an `items[]` `value-cast-check` warning naming the line; every change is a `value-cast-applied` item `{old_value, value, file, line}`; an unknown castlib `value` keyword fails the unit; gate on `capabilities.value_cast_strip_db`. **What is left** (1.27.0): `pas_uses[]` (always present, dry run and `--apply`) has one row per (instance, member) the code reaches through a converted instance -- the rewrite's own bound sites -- and one per global from a unit the reconciliation removes: `{instance, from_type, to_type, member, kind, visibility, declaring_unit, declared_in, status, lines[], count}`, `status` `mapped` | `cast-refused` | `not-rewritten` (a `#link` covers it but convert-apply makes no `.pas` edit for that link shape -- a dotted To or From path such as `#link Properties.X <- X`) | `same-name` | `unmapped` (the work list) | `global-dangling`; text `pas uses: N unmapped, M global-dangling, K same-name, J mapped, C cast-refused, R not-rewritten` plus one line per unmapped and per not-rewritten member; gate on `capabilities.pas_uses`. A `#link` carrying a cast NEVER rewrites a `.pas` access site (1.27.0, interim): each bound site is one `cast-not-applied` warning (`instance`, `file`, `line`, `value` = the cast; text ends `convert this access site by hand`), no `.pas` edit, the `.dfm` half unchanged -- gate on `capabilities.cast_site_refusal`. `--castlib <file>` names the `.castlib` whose `enum` blocks translate a `#link` value when the link carries a `: Cast` suffix -- **without it a cast-bearing `#link` passes the value through UNCHANGED**, so pass it whenever the rules file casts. **Unlinked source properties** (present on some converted instance, carried by no `#link`, acknowledged by no `#ignore`) are warned ONCE per (source type, property) as `TFrom.Prop: no #link carries it -- dropped on N of M converted instance(s)` (kind `unlinked-source-property`) -- read the fraction, not the count: `2 of 20` is the two controls somebody deliberately styled and is the STRONGER signal; `20 of 20` is a structural non-mapping. `--format json` carries the same as `unlinked_source_properties` (rows), `unlinked_source_property_sites` (sum of sites) and `unlinked[]` (`from_type`, `path`, `sites`, `instances`); `--no-warn-unlinked` drops the warnings and keeps all three. **Unit rules** (1.20.6): the book's `#unuse Old` / `#use New` / `#useswap Old -> New1, New2` change the unit's uses clauses in the same plan -- remove Old, add each New once (case-insensitive, never a duplicate in either section) into the section Old was in (`#use` adds to the implementation uses, creating the clause if none; a `#useswap` whose Old the unit does not use makes NO edit); a unit both added and removed is kept (ADD wins); an entry inside a `{$IF...}` region REFUSES the unit (exit 1, nothing written). No sibling `.dfm`, no `#convert` block, or no matching instance: the unit rules run alone (a book with no unit rules still exits 1 without a `.dfm`; 1.46: a book with no `#convert` block or with a parse error says so instead of naming the `.dfm` -- `the rules file holds no rules`, `conversion rules failed validation: line N: ...`, `no #migrate line of the rules file has a site in <unit>`, `the rules file has no #convert block, unit rule or #migrate line`, exit 1). JSON adds `component_part` (`applied` / `skipped-no-dfm` / `skipped-no-convert-rules` / `skipped-no-instances`), `uses[]` (`action` remove/add, `unit`, `section` interface/implementation, `line` in the unit as read, `rule` e.g. `#useswap Old -> New1, New2`, `reason` -- `""` except on an `action: skipped` row), `uses_removed`, `uses_added`; the `#convert` uses-add goes to the INTERFACE uses when the retyped field is declared in the interface section (1.23.0) -- MOVED there when the unit used it only in its implementation clause -- else the implementation uses; text prints `Uses: N removed, M added` then one line per change. **Rule-book validation** (1.20.6): EVERY `#convert` block is validated against its OWN From/To types and a `#mapping` against the block(s) that `#apply` it; each path is resolved segment by segment against a per-class member cache -- no property tree is built, no depth limit (convrules\BDE-to-FireDAC.rules, whole-book dry run on a TQuery unit: ~25 s, 32 classes resolved; before: hours) -- under the `.dfm` rule: the leaf a published property, each hop published or public-and-class-typed (a collection's `Items`), private never; a path through a referenced component (`Connection.X`) does not resolve. A `#link`/`#default`/`#mapping` line whose path names members that exist but are inaccessible (owner ruling 2026-09-30) is SKIPPED per `#convert` block -- never applied, never an error, the unit converts the rest; a `#mapping` keeps its branch order and loses only its unreachable targets, and one whose `#when` source is unreachable is skipped whole (no `#else`) -- and reported: text `line N: warning: ...` under `Warnings:`; JSON `unreachable[]` objects `{line, path, member, visibility, class, reason: "unreachable", message}` (always present), the same `message` appended to the STRING array `warnings[]`, and `items[]` kind `rule-path-unreachable` (schema stays `apply/1`, additive). A `#convert` type that resolves in no `--db` REFUSES the unit, dry run and `--apply` alike (1.23.0, owner ruling: an index gap in the library or project index, not a rule-book error): `REFUSED: <Type> (line N) resolves in no --db -- index gap in the library or project index; reindex, or report it, before converting` (several: `A (line 1), B (line 12) resolve in no --db -- ...`), reported before any rule error; a BARE `#convert` type resolves in the converted unit's own scope (its own class, the last uses entry declaring it, a lone unit-level declarer -- never a nested class, never the first class of that name across the `--db` files), the class the block's paths are checked against and its `.dfm` re-emitted from, a bare To type is first settled by the unit the book makes it use (`#use`, a `#convert` trailing unit, a `#useswap` New); one still ambiguous is INFERRED when exactly one candidate survives (owner ruling 2026-10-11: the project's `.dproj` `FrameworkType` / `DCC_Namespace`, then the form file's kind -- a `.dfm` form is VCL, so an `FMX.*` candidate is excluded (a `.fmx` form the reverse) -- then the properties the unit's `.dfm` streams on objects of that class) -- converted, with a warning `#convert TLabel resolved to Vcl.StdCtrls.TLabel (line 1): inferred from ...; qualify the line to silence this: <line>` (`items[]` kind `convert-class-inferred`) -- else the unit is REFUSED in detail: `REFUSED: #convert TLabel -> TSolo (line 1): the bare name TLabel is ambiguous in this unit's scope -- candidates FMX.StdCtrls.TLabel (not in the unit's uses), Vcl.StdCtrls.TLabel (not in the unit's uses) -- qualify the #convert line ...`, then the qualified lines ready to paste; JSON `qualify_fixes[]` (always present) `{rule_line, current, name, side, outcome refused|inferred, chosen, inference, suggestions[{replacement, candidate, why, alternative}], alternative}` for a one-click fix -- gate on `capabilities.convert_qualify_fix`; a path error ends with `(#convert line N: From -> To)`; validation and the plan share one cache per `--db` (json `classes_built` = classes whose members were resolved). The freshness guard covers every block: a stale type of any block warns on a dry run and refuses `--apply`, a unit-rules-only run included. **Inherited / inline instances** (1.22.0, C8 N1): a `.dfm` object of a From type opened with `inherited` or `inline` is SKIPPED -- its ancestor declares it; one whose ancestor is already converted is RETYPED instead (1.26.0, below) -- while the unit's own instances, code and unit rules convert (until 1.21.1 the whole unit was refused); each is reported as text `line N: warning: inherited instance <Name>: <Type> skipped -- <reason>`, in JSON as that string in `warnings[]`, an `items[]` entry of kind `inherited-instance-skipped`, and an object in `inherited[]` (always present) `{name, type, line, ancestor_unit, ancestor_state, reason, action}`; `ancestor_state` is `unconverted` / `converted` / `mismatched` / `outside` -- the declaring ancestor (nearest ancestor class, via the index's ancestor chain, whose `.dfm` opens the component with `object`; a frame's children resolve through the frame's class) still has the From type, already has the To type (RETYPED since 1.26.0, see below), has a third type (named in `reason`), or is not determinable -- in no `--db`, or an ancestor `.dfm` on the way is missing or binary, which STOPS the walk rather than crediting a farther ancestor (`ancestor_unit` `""` exactly for `outside`, never guessed); `--only` filters `inherited[]` too; gate on `info --json` `capabilities.inherited_instances`. **Retyping** (1.26.0, C8 N2 / N2a): an instance whose declaring ancestor ALREADY has the To type is converted, not skipped -- `inherited X: TFrom` becomes `inherited X: TTo` (keyword kept; nested blocks and `inline`-frame children too), the properties the block overrides convert per the book through the same re-emit as an own instance (a property the block does not stream is INHERITED: no default is resolved, no `#default` written, a `#mapping` whose source it does not stream is skipped silently), its code access sites are rewritten as for an own instance and the To type's unit is added; there is no field declaration or creator site to retype in the descendant -- except a field the descendant's own class redeclares (1.46): that line is retyped too, and its To unit goes to that section's uses. Every code access on a field a converted ancestor declares -- several levels up, BOUND to that field by the resolver (`refs.symbol_id`), the ancestor `.dfm` opening it with the To type -- is rewritten too, whether or not the `.dfm` re-opens it (a local of the same name is not the field). `inherited[]` carries `action`: `retyped`, `code` (no `.dfm` block; `line` = its first `.pas` reference) or `skipped` (every other state, and a retype whose block cannot be located or re-emitted -- `reason` says why); a retyped instance is a `converted[]` line `<Name>: inherited <TFrom> -> <TTo> (declared in <Unit>)` with `items[]` kind `inherited-instance-retyped`, not a warning; `--only` filters both and a code-only name counts in `only_matched[]`; R26 does not count a retyped instance as unconverted. Every code rewrite (own and inherited instances) is scoped to the instance's FIELD: a receiver bound to that field, or unbound / bare / `Self.` inside a routine of the `.dfm` root class with no same-named local or parameter -- a local, a parameter or another class's same-named field is never rewritten. A `--db` resolved before resolver 1.12.0 (or unstamped) is REFUSED, dry run too, naming the `index ... --resolve-only` fix; a site the index cannot vouch for (no receiver reference on its line, `with X do`, an unbound reference to a converted ancestor's field -- `inherited[]` action `unverified`) is NOT rewritten and is reported as `access site <file>:<line> ... not verified against the index -- not rewritten`, `items[]` kind `access-site-unverified`, json `access_sites_unverified`. Gate on `capabilities.inherited_retype`. A code-only use of an UNCONVERTED ancestor's field is listed too (1.26.7): action `skipped`, `ancestor_state` `unconverted`, reason `ancestor not converted`, line its first `.pas` reference, nothing rewritten -- gate on `capabilities.inherited_code_unconverted`. **Descendant warnings** (1.25.0): for every instance the run converts, each DESCENDANT unit -- a class descending from the unit's root class at any level (the index's `type_ancestors`), or a form hosting that class as an `inline` frame -- whose `.dfm` re-opens the instance (`inherited`/`inline`, still the From type) or whose code references the field (a method of a descendant class; resolved to the field, or unresolved with no receiver or `Self` and no local / parameter of that name -- a descendant's own same-named field does not count; an `inline` host's frame class is matched by symbol, not by name) is reported, because it will fail at load (`EClassNotFound` / `EReadError`) or compile until it is converted next: text `line N: warning: descendant <Unit> still streams <Name> as <TOld> -- convert it next (needs C8 N2)` (the text predates 1.26.0 and stays: converting the descendant next is what retypes it), N = the instance's object line in THIS unit's `.dfm`; JSON that string in `warnings[]`, `items[]` kind `descendant-not-converted`, and `descendants[]` (always present) `{unit, name, type, line, reason}` -- `line` the descendant `.dfm`'s block, else its first code reference; `reason` `dfm` / `code` / `both`; `--only` filters it; in batch mode each unit's `apply/1` carries its own. A WARNING, never a refusal, and descendants are NOT edited. LIMIT: only descendants the `--db` indexes hold are seen -- the list covers the project index, not other projects. Gate on `capabilities.descendant_warnings`. **All-or-nothing** (1.25.1): the whole plan is checked before anything is written, dry run included; an edit set the applier would refuse (overlapping delete ranges -- an engine defect) fails the unit: exit 1, `ERROR: refused N edit(s) to <file> -- overlapping delete ranges (an engine defect) -- unit not changed, nothing written` (json `ok: false`, `refused: false`, that `error`), no file touched, no `.BCK`, no `recovery.txt`; a write that fails AFTER the writability pre-check is ROLLED BACK -- every file of the unit restored byte-identical (from its `.BCK`, or under `--no-backup` from the bytes read before the write), exit 2, `write failed for <unit>: ... -- rolled back, unit not changed`; only a rollback that itself fails leaves `... -- rollback FAILED for <files>: the unit may be PARTLY converted; ...`; in batch mode only that unit fails. A bare `#ignore X` of a collection (no `#link X.*` item links) is a deliberate, SILENT drop. A `.dfm` component nested inside another converted one (a `TField` of a `TTable`) is SPLICED into its parent's re-emit -- written by its own re-emit, its `.pas` surfaces as before -- and `--only` naming the parent converts such a child too, `.pas` included, listed in `only_included[]` `{name, parent}` (always present) and a text line `--only: <child> converts too -- nested in <parent>`. **Collections** (1.25.1): a collection property (`FieldDefs = < item ... end>`) is one leaf; item links `#link X.Items.M <- X.Items.M` (all identity) carry it whole when the To type publishes `X` with the same collection type (reemit note `collection X carried, items unchanged ...; N item(s)`), otherwise it is NOT carried -- a reemit note with the reason and item count -- and counted as dropped (`dropped X`, the `dropped on N of M` warning, `unlinked[]`), an `#ignore X` notwithstanding. **Refusals are uniform** (1.20.6, T2f): the unit-rules `{$IF...}` refusal and the stale-`.dfm` refusal (`<Name>: index is stale for this .dfm -- reindex`: the recorded span no longer opens `object <Name>:`, its FIRST `end` at the opener's indent is not the recorded end line -- a block that shrank onto a sibling's `end` included -- or the `.dfm` was cut short so the span runs past its end) and the R26 refusal (`--only` filters instances, never unit rules: a `#unuse` / `#useswap` removing the unit that declares the From type of an instance left unconverted -- skipped, inherited/inline, or excluded by `--only` -- would break the compile: `<rule> would leave <N> unconverted instance(s) of <Type> -- unit not changed`, e.g. `#unuse LibA would leave 1 unconverted instance(s) of TSrcBtn -- unit not changed`; EXCEPT, since 1.23.0, when `--only` is given and EVERY such instance is one `--only` left out: then the removal is SKIPPED -- the unit stays in uses, `uses[]` carries `{action: "skipped", unit, section, line, rule, reason: "would leave N unconverted instance(s) of <Type>"}`, `warnings[]` `line N: warning: <rule> skipped -- ...` and `items[]` kind `unit-rule-skipped`; gate on `capabilities.only_skips_unit_rules`) write nothing, exit 1, print ONE text line `REFUSED: <reason>`, and in JSON set `ok: false`, `refused: true`, `reason: "<reason>"` (`error` carries the same text). `refused` (a JSON bool) and `reason` are ALWAYS present -- `false` / `""` on success and on every genuine failure (rule errors, freshness guard, missing files) -- so key on `refused == true`, not on parsing `error`; the converter editor keys its "refused -- not changed" row on exactly that. An UNREACHABLE warning is not a refusal. A class cast whose `dfm` hint is `keep-bytes-if-compatible` carries a streamed graphic RE-FRAMED for the target property's filer format -- the castlib's `dfmdata graphic|bitmap|metafile|picture`, else the VCL `yields` class -- never the source bytes verbatim; an unknown TPicture wrapper class, a size field that disagrees with its bytes, an image format outside `compat` or an unknown target framing is reported per instance (`mismatched <path>: ... -- bytes NOT carried`) and nothing is written (1.26.2). convert-* verbs do NOT read a `.drag-lint.json` defaults file (1.26.2): pass `--db` explicitly; a file holding a key the defaults reader applies gets one stderr note naming it, and one holding `"db"` or `"project"` with no `--db` on the command line is an ERROR (exit 3) naming the file and key -- never a silent fall back to an index the verb picks itself. Stream order (1.20.6): every stderr line (notes; the `(loaded defaults ...)` banner of a non-convert verb) is flushed BEFORE the JSON document, which is written in one piece -- a merged pipe reads notes, then the whole document; the same holds for `convert-reemit`, `info --json`, `query --name --json`, `outline --format json` and `sql`. |
| `glyph-vacuum --root D [--root D ...] --output D [--append] [--db X ...]` | measure every streamed graphic under the roots BEFORE writing a glyph rule: `instances.tsv` (one row per component+graphic property: wrapper/format/size/bpp, count property + value + declared default, inferred N, agree, sha), `classes.tsv` (per class: distributions, disagreements, runtime_refs), `skipped.tsv`, `images\`, `gallery.html`; `--append` merges; `--db` only qualifies |
| `cycles` | circular unit deps (`--edges`, `--causes`, `--hub` = per group the hub units whose removal leaves the rest acyclic, with edges / reference weights / surfaces per side and the dead uses -- read-only, no planner, `--plan --hub-surface [--cycle <n> | --unit <stem>] [--apply] [--no-backup]` = recipe R3 for a group with exactly one hub read through one global: a new leaf unit `<Hub>.Hub` with an interface of the members the spokes read, the hub class implements it, receiver-only rewrite in the spokes, the hub's free routines through R1 pointers in `<Hub>.Hub`, ancestor members typed from the platform library, per-spoke refusals; the dry run is the playbook with R3 + the `--hub` block in place of Part A for a hub-shaped group -- since 1.51 `--plan` does that WITHOUT the switch for a group R3 predicts to break (`--no-hub-surface` = the planner plans every group; `--hub-surface` by name is still needed for `--apply` and for the JSON fix object, and adds a note per group R3 refuses) --, `--causes --format json --hub-surface` = R3's `fix` object (`part: r3`) without the planner, `--plan --hub-surface --apply` writes one group with no compile gate; `--fix --hub-surface [--cycle <n> | --unit <stem>] [--apply]` (1.51.1) writes R3 for one group THROUGH the compile gate like `--fix` (baseline build, write under `.BCK<n>` backups, build after the edit, rollback on a new error, re-index + verify; cycle-fix/1 `part r3`, recipe `hub-surface`, refusal `hub-surface-group-stays`), and the `--causes --format json --hub-surface` fix object names those gated commands, `--f2047 [--unit <stem>]` = only the interface-only cycles dcc rejects with F2047, each interface edge with its forcing symbols and the next `--plan` / `--fix` commands (`--unit` = the name in dcc's message; a unit in no such cycle is exit 0 with a note; JSON `[{units[],edges[{from,to,symbols[]}],plan,fix}]`), `--plan` for a mechanical refactoring playbook: per-symbol recipe, uses decisions, new-unit text, bottom-up edits, checklist with the predicted re-check output; `--ctor-wide` (with `--plan` or `--fix`, off by default) = the wider constructor-inversion whitelist (a store to a pulled field, `L.Add(TX.Create(..))`, an `override` left in the class; a lifted site is not a cut cycle); `--fix --project <X.dproj>` = the mechanical fix of ONE group, picked by `--cycle <n>` / `--unit <stem>` or the first mechanical one (text names the groups it did not plan); dry run = verdict and `cycle-fix/1` JSON, no source written, but the project IS built unless `--no-compile` (dcu/exe), exit 0 mechanical / 1 refused / 2 error; `--apply` writes it (`<file>.BCK<n>` backups unless `--no-backup`), builds, re-indexes unless `--no-reindex` and re-runs `cycles` against the prediction: exit 0 written and verified (or written with `--no-reindex`, unverified) / 1 refused, rolled back after a compile error or build timeout, or written but not verified / 2 error: a write or build failed part-way (rolled back, project not changed, or the rollback failure is named) or bad flags; `--apply --no-compile` = exit 2; `--part a\|b\|all` (`all` needs `--apply`, refuses `--no-reindex`); `--shadow-out <dir>` (debug: stage the result in a shadow tree there; default `C:\TEMP\draglint_cyclefix_<pid>\`); `--rsvars <rsvars.bat>` (the Studio build environment the compile gate calls, when the registry / BDS names none; a missing file = exit 2); `--build-timeout <s>` (whole seconds one build may take; default 0 = no limit; 2.19: every command with a check build refuses another value, exit 3, `cycles --fix` and `form-remove-container` exit 2); `--build-in-project` (2.12: build into the project's own folders, with its build events; default: temporary folders); (while a build, re-index or child run is waited on, stderr says `cycles --fix: <step> -- started` and every 10 s `cycles --fix: <step> -- <n> s ...`, and the heartbeat (the IDE status strip) reads `cycles --fix: <step> <n> s`; a stand-down request -- `stop-now --db` or the IDE Cancel -- kills the build, rolls an `--apply` back and exits 1 "cancelled -- rolled back"); `--format json --causes [--project <X.dproj>]` adds per-group `fix{available,part,dry_run,apply,edges[],reason,followup}`) `--format dot` / `--render` mark `fix breaks this` on exactly the edges the default `--plan` / `--fix` removes: R3's in a group R3 breaks, else the planner's; `--no-hub-surface` = the planner's everywhere (1.69.1). `--fix` refuses (exit 2, files named, nothing written) when a unit it could edit has a name that several indexed files carry. |
| *every verb with `--json`* | 2.8: stdout is exactly ONE JSON document on success and on nothing found; a usage error or refusal leaves stdout empty (message on stderr, exit code); notes go to stderr; 2.12: with `--apply` a refused change (exit 1 or 2) answers `drag-lint/apply-result/1` with `applied: false` and `refused` (`code`, `reason`), and `rename` / `safe-delete` / `extract-method` / `find-unit` `--apply --json` write and answer `applied: true`, `edits`, `files` (before 2.12 they listed the edits, wrote nothing and ended with 0); with `--output <file>` the answer is in the file and stdout stays empty; `doc-drift --json` is one `drag-lint/doc-drift/1` document (`findings` as objects). Without an answer of its own: `drag-lint/not-found/1` or `drag-lint/cli-result/1` (`lines`). Schemas added: `cycles/1` (`--format json` keeps the bare array), `cycles-plan/1`, `find-deadcode/1`, `pp-profile/1`, `uses-report/1`, `index/1`, `resolve-dbs/1` (`--project` naming no index: `error`, `sections`, `convention_db`, `convention_db_exists`, exit 2). `find-callees --json` rows carry `file` / `line` of the call |
| `uses-report --output f.csv` | full uses-graph rollup to CSV, or with `--json` and no `--output` as `rows[]` on stdout (`--depth N`, `--include-external`, `--all-sources`, `--name <pattern>`). A `--name` that matches NO source unit exits 2 with `ERROR: uses-report: no index passed contains a source unit named <pattern>` on stderr and writes NO file -- it does not answer `0 source units, 0 rows` with exit 0 (converter gap 2026-09-16) |
| `deps-report` | third-party dependency rollup (`--edges`, `--format text\|json\|csv`) |
| `graph --format graphify --output graph.json [--level unit\|symbol] [--with-report]` | one node-link `graph.json` (the graphify format) of **resolved** uses, ancestors, calls and handlers; `confidence` is EXTRACTED, INFERRED or AMBIGUOUS. Tens of MB at symbol level: read `GRAPH_REPORT.md` (`--with-report`) first, or cut a part with `--name <substr>` / `--level unit` |
| `graph --format graphml --output graph.graphml` | the unit dependency graph as GraphML 1.0 (Gephi, yEd, Cytoscape): one node per unit (`kind`, `file`), one directed edge per referring -> defining pair (`weight`, `provenance` EXTRACTED / INFERRED, `confidence`); the `line` and `community` keys are declared, filled where known; names and paths XML-escaped, same bytes for the same index |
| `graph --format cypher --output graph.cypher [--level unit\|symbol] [--with-docs <dir>]` | the same resolved graph as Cypher text for Neo4j / FalkorDB: one `MERGE` per node (labels Unit, Class, Routine, Text, Symbol), one `MATCH ... MERGE` per link (USES, INHERITS, CALLS, MENTIONS, CONTAINS, HAS_METHOD, CASE_OF; properties `provenance`, `confidence`, `weight`), one statement per line, strings escaped, ASCII only. No driver and no network: pipe it into `cypher-shell`. `--with-report` is refused |
| `graph --format obsidian --output <dir> [--force] [--name <substr>]` | the unit graph as an Obsidian / Markdown vault: one `<Unit>.md` per unit that takes part in an edge (front matter `unit`, `folder`, `community`, `fan_in`, `fan_out`, tag `community-N`; its unit summary, `## Uses` and `## Used by` as `[[Unit]]` links, `## Classes` with their DocInsight summaries), `index.md` and `_communities/community-N.md`. The links number as many as the edges of `graph --format json`. Output is deterministic; a non-empty folder is refused with exit 2 and nothing written unless `--force` (which writes beside existing files). Only `--name` and `--force` apply |
| `graph --format json|html|graphify|cypher --with-docs <dir|file|glob>` | adds `.md` / `.txt` / `.sql` / `.ini` / `.json` documents (a `.pdf` as a file-name-and-title node) the index never read (a docs tree, a wiki checkout): document and section nodes linked to the units and symbols they name. An exact qualified name links `certain`, the only match of a backticked name `inferred`; an ambiguous name is counted (`doc_dropped`), never guessed |
| `graph --format dot|json|html|graphml|graphify|cypher --communities` | the Louvain community of each unit on every node: graphify node field `community`, cypher `n.community`, a json / html `nodes` array, the graphml `community` key, dot one fill per community with a legend; -1 = none (project file, external or document node, unlinked unit); mermaid refuses it; without the flag nothing changes |
| `graph --format html --interactive --output graph.html [--node-limit N] [--community <id>] [--name <part of a path>] [--symbol-budget <KB>]` | one self-contained page (no network, no Graphviz) of the own units, coloured by community: search box (`/`), click a unit for its file, uses and used by and the next `drag-lint` commands, hover, zoom, pan, community check boxes. Above `--node-limit` (default 400) one node per community with a notice; `--community` keeps one community. **Open symbols** (or a double-click, or `#<unit>` in the address) drills into a unit: its classes, interfaces and routines laid out one disc per class, with the call edges inside the unit and the calls into and from other units; each unit's symbols are embedded in their own data element, parsed only when opened, up to `--symbol-budget` KB in all (default 8192; 0 = none; a unit that does not fit gets a notice); same index, same bytes |
| `graph --rationale on|none` | every graph format (default on) draws the comments that open with NOTE, WHY, RATIONALE, IMPORTANT, HACK, WARNING, TODO, FIXME or BUG (capitals, or followed by `:` / `(`) as note nodes: graphify `file_type` `rationale` with a `rationale_for` link (EXTRACTED) to the symbol the comment is anchored to; json `rationale_nodes` / `rationale_edges`; dot / mermaid / html as note boxes beside the unit. Secret-looking tokens are masked (`***`) unless `--no-rationale-mask` or the setting `rationaleMask: false`; one comment keeps its text with `DL:UNMASK`. A marker comment continued on the next `//` lines is one note. `--rationale-max <n>` keeps at most n notes (default 300, 0 = all; rationale class first; the dropped ones are named on the error output). Exact trigger rules: docs/wiki/Graph-Rationale-Nodes.md |
| `graph --format dot\|mermaid\|json\|html` | export the symbol/uses graph for a viewer or a script (edges match **names**: in `json` each edge says `provenance` EXTRACTED = backed by a resolved uses, ancestor, call or handler, or INFERRED = the name alone; `json` = `drag-lint.graph/1` edges plus `text_nodes` / `text_edges`: the Markdown beside the project file, linked to the unit declaring each `` `backticked` `` name; `html` = one self-contained page; `--name <root-substr>`) |
| `arch-diagram --db <db> --output F.html` | one self-contained HTML layer diagram of the units by folder: which folder sits on which, back-edges, the `uses` lines behind each arrow; `--json` for the model (`ask architecture` needs Graphviz and adds the third-party groups) |
| `schema` | live index schema: version + tables + columns + row counts (read-only) |
| `query --name-like <substr>` | SUBSTRING search over symbol NAMES -- the DISCOVERY query, when you do not know the identifier yet (`--kind class,interface,...`, `--limit N` default 50, `--json`). Distinct from `--name`, which is exact with an edit-distance fallback and CANNOT match mid-name; distinct from `--text`, which searches string literals. JSON rows carry `match_kind: substring` |
| `sql --query "SELECT ..."` | guarded READ-ONLY SQL over the index -- one statement; `--in <q.sql>`, `--limit N` (default 200; `--limit 0` = every row), `--timeout-ms N` (default 10000; it holds for every statement: what SQLite cannot stop, such as one `LIKE` or `GLOB` on a very long value, ends the process 0.5 s after the cap, exit 2), `--json` (`truncated`, `total_rows`, `row_limit`; stopped by the cap: an object with `error` = `time-cap` and `message`, no `rows`: check the exit code or `error` before you read rows), `--output <file>` (without `--limit`: every row) |
| `wiki --term "<phrase>"` | route a HUMAN word to the code -- looks a phrase or alias up against the `dl:wiki` concept topics authors wrote in `///` comments, and prints the owning symbol, its resolved `SeeCode` participants and the body. **Use this when a task names something that is not an identifier** ("the scheduler", "delta streaming") -- it is the only query that maps team vocabulary to symbols. `--list` prints every topic, `--check` is the drift gate (exit 1). Exits 1 on no match, so "not in the wiki" is branchable. `--json` |
| `ide-release` | ask a running Delphi IDE plugin not to respawn `drag-lint.exe` while a hold lasts, so the engine binary can be rebuilt while the IDE stays open (`--seconds N` default 120, `--owner NAME`, `--resume [--all]`, `--status`, `--json`). No DB. A script that holds names itself (`--owner build-123`) and resumes with the same `--owner`: that ends only its own hold, never one a re-parse, a deploy or the owner holds (`--resume --all` ends every hold; `--status --json` lists them under `holds`). It frees nothing by itself. The staging step of `build_draglint_win64.bat` does this automatically when it hits the lock. While a hold lasts the IDE plugin's job queue also DEFERS its heavy jobs (reindex / lint-all / autodoc / forms-CSV / refresh-findings) rather than starting them; they run when the hold lifts |
| `manifest where` | read-only: which `drag-lint.json`, log folder and library folder this engine resolves, and each lookup rung. Order: explicit `DRAGLINT_MANIFEST` / `--manifest <path>`, then (installed layout v2, the default since 2.1; `DRAGLINT_LAYOUT=v1` turns it off) the file in `%APPDATA%\drag-lint`, then beside the exe. A missing explicit file never falls through. Also shows the local `.drag-lint.json` found from the working folder and its effect (JSON key `local`): one that declares `"indexes"` REPLACES the resolved file's indexes block whole -- sections are never merged (1.67) -- one without it only overrides `settings` / `docs` keys. `migrationPending` (text: a `migrate:` line) is true while a v2 engine still reads the exe-side file. Creates, moves and renames nothing (`--json`) |
| `manifest migrate` | one-time move of the exe-side `drag-lint.json` to `%APPDATA%\drag-lint` (layout v2, phase 2): plans without `--apply`; with `--apply` under layout v2 (the default since 2.1; refused with `DRAGLINT_LAYOUT=v1`) writes the roaming file with absolute outDir / includes (DBs stay put) and renames the old file to `drag-lint.json.migrated-<date>`; never deletes or overwrites; `--dry-run` overrides `--apply`; exit 2 = refused; never run by the engine itself: until it is done a v2 engine prints one note per run on stderr (`DRAGLINT_MIGRATE_NOTED` silences it) (`--json`) |
| `stop-now` | ask every running engine of THIS user + logon session that was started in `lsp` mode (editor language servers -- the processes that linger and hold an index) to close its stores and exit 0, so an index can be re-parsed or the engine re-staged without `TerminateProcess` (which leaves `-wal`/`-shm` behind). Named-pipe transport with a per-user DACL, never TCP; the channel does only `status` + `stop-now`. `--db <f>` keeps only engines holding that index, `--exe-dir <folder>` (2.6) only engines whose exe lies directly in that folder -- use it before replacing files there; every other engine is sent nothing and its index run goes on; `--dry-run` lists and changes nothing (reach for it first), `--wait <sec>` (default 5; 0 asks once and does not wait) bounds the graceful wait, an engine mid-request answers BUSY and stays (exit 1), `--force` terminates ONLY an engine that refused or did not answer and says ESCALATING. `--all` is refused with an error (exit 2) since 1.64 -- stop-now already asks every reachable engine. Audit: engine stderr + `%LOCALAPPDATA%\drag-lint\control-channel-audit.log`. `index` and `lint-all` runs listen too and exit 4 (partial: an `index` run leaves the database marked `incomplete`, see `info`); `serve` and other one-shot verbs do not |
| `info` | engine self-info: version, build date, tree-sitter versions, capabilities, exe path, platform (`--json`; read-only). `--db <index>` (repeatable) adds per-index freshness -- in text, one `index: <path>  verdict: <v>` line per index plus `  remedy: ...` when owed; with `--json`: fingerprints, `indexer_stale`/`resolver_stale`/`indexer_newer`/`resolver_newer`, a `verdict` (`current` / `files-changed` / `resolve-owed` / `reparse-owed` / `index-newer` / `incomplete` / `missing` / `unreadable`), a `remedy`, `stale_files`, `incomplete` and (when true) `incomplete_reason`. `incomplete` (2.6) = an index run was stopped, crashed or was killed: files or edges are MISSING, run the command in `remedy` before trusting a count or a "no result"; `query`, `lint`, `lint-all` say the same as a `NOTE: ... is INCOMPLETE` on stderr, the MCP server before its answer. `files-changed` (1.66) = fingerprints current but indexed files changed on disk since the build: run the incremental index command in `remedy` before trusting answers. `index-newer` = built or resolved by a NEWER engine: reads work, `index` with this one is refused, use a newer engine -- never re-resolve it. |
| `find-deadcode` | unreferenced symbols (`--kind`, `--include-private`); a form component that a string of the code names is left out (2.13) |
| `doc-drift --qname X` | doc-vs-code drift findings for one symbol |
| `top` | fan-in ranking (also above) |
| `diff --db old --db new` | symbol-level diff between two indexes |

**Refactor / fix (write source; dry-run unless `--apply`)**
| Verb | What it does |
|------|--------------|
| `rename --kind symbol --name QName --to New` | cross-unit rename (interface + impl header + call sites); refuses (exit 2, names the file) when the old name is used in an indexed `.inc` -- no `{$I}` refs until extractor 1.22; an event handler rename also rewrites its text `.dfm` binding (`OnClick = Name`), a binary `.dfm` holding the name refuses (exit 2); `--json` edits sit on the identifier itself. **`--apply` is proved and gated (1.44.1):** every identifier token of the old name is decided as an edit, another symbol's (binding, or the receiver's static type via `ref_types` + `ref_receivers`), or a named refusal (exit 2, nothing written); every token of the new name is checked for capture, because a rename that compiles can still bind differently. A method renames with its overloads, overrides and implementers. `--plan [--json]` reports it all, exit 0. A write needs `--project <X.dproj>` (or a DB at `<folder>\_D-RAG\<base>.sqlite`, whose project it is) and passes the compile gate: baseline build, all-or-nothing write, after build, rollback. `--no-compile` is refused with `--apply`. A form component (a published field of a form class) renames with its text `.dfm` (`object` / `inherited` headers, `Prop = Name`) and its descendants' forms; a string that names it (`FindComponent('Name')`) refuses `[name-in-string]`, a frame's component overridden in a host form under `inline` refuses `[dfm-name-unbound]`; `--apply` prints the `compile gate:` lines of both builds on stderr (1.51). |
| `rename --kind unit (--name Unit \| --in Unit.pas) --to New --project X.dproj` | rename of a whole unit, also to another unit scope: file, form, include file, heading, uses entries and paths, `.dpr` / `.dpk` / `.dproj`, unit aliases, `Unit.Name` in code; every project whose index holds it and each `--also-project Y.dproj`, others are only reported in `notes`; without `--apply` a preview (`--json` = `rename-unit/1`: `places`, `moves`, `refusals`); all or nothing, builds before and after, `undo-change --in <file>` takes it back. Do not rename a unit by hand edits |
| `rename --kind param --in F --line L --col C --to New` | routine-local param/var rename, a parameter also from its heading in the class or interface section; an occurrence under a `with` is decided by the index (`--db`), else refused; a routine already using the new name refuses; `--apply --project` passes the compile gate |
| `rename ... --apply --verify-edits` and `lint <unit> --fix --apply --verify-edits` | give it to every write you make: DelphiLSP checks the new texts and their dependants in memory first. A new compile error = nothing written, `file(line): Error` on stderr, exit 1; errors that were there before do not count. No settings file or no answer = `verify-edits: NOT VERIFIED` and written as without the option; `--verify-strict` refuses instead (exit 2). Options `--delphi-lsp-config`, `--max-dependants`, `--timeout-ms`, `--delphi-lsp`, `--delphi-lsp-bits`, `--trace` as for `verify-edit` |
| `safe-delete --name QName` | delete a symbol iff it has zero references; `--apply` is gated by default (built with `--project <X.dproj>`, `--rsvars`, `--build-timeout`; rolled back on a failed build); `--no-compile-gate` writes unbuilt. A component of a form goes together with its object of the form file, both or none (2.13); exit 2 and nothing written when a string of the code names it (`FindComponent('Page1')`, with the places), when it holds child components, when a property of a form file links to it, when another form inherits it, or when the form file is binary. |
| `change-signature --name <QName[/N]> [--line <L>] (--add "<decl>=<default>" [--position N] [--keep-default] \| --remove P \| --order a,b,c)` | add / remove / reorder one parameter and rewrite every certain call site; plan by default, `--preview-json` prints it as `refactor-preview/1` (what the IDE dialog shows), `--apply` gated by default (`--project <X.dproj>`) and all-or-nothing; a refusal exits 2 with `REFUSED (code)` (ambiguous caller, method pointer, .dfm handler, overload collision, override / interface family, caller outside the project, parameter the body reads, a comment the rewrite would lose, a use in a branch of a conditional that the index did not read). Limits: a block comment inside a kept argument moves with it, any other comment inside a rewritten parameter / argument list refuses (comment-in-list) instead of being dropped, a multi-line call is joined onto its first line, any unresolved reference carrying the name refuses |
| `extract-method --in F --from-line L1 --to-line L2 --name N` | pull a statement run into a new method |
| `unwith --db D [--in F [--line N]] --plan` / `--apply --project X.dproj` | remove `with` blocks: closure + index + compile gate + re-index proof; every refusal named |
| `move-member --name <unit.Symbol> --to-unit <Unit> --plan --db D` / `--apply --project X.dproj` / `--preview-json` | move a unit-level routine, const or type to another unit: uses entries added to every user, none removed; `--to-class <Class> [--via <Field>] [--widen-visibility]` moves a class member instead (pull-up to an ancestor, or delegate through a field; the target class may live in another unit, which gains interface / implementation uses entries, cycle checked; callers untouched); compile gate on `--apply`; every refusal named |
| `create-overload --db D --name <QName[/N]> [--line <L>] --signature "<params>" [--body-args "<a,b>"] --plan` / `--apply --project X.dproj` / `--preview-json` | add an overload of a routine whose body calls the original: refuses with a named code (exit 2) when an existing call would become ambiguous or move, then compile gate; `--preview-json` prints refactor-preview/1 |
| `create-overload --db D --name <QName[/N]> --signature "<params>" [--body-args "<a,b>"] --plan` / `--apply --project X.dproj` / `--preview-json` | add an overload of a routine whose body calls the original: refuses with a named code (exit 2) when an existing call would become ambiguous or move, then compile gate; `--preview-json` prints refactor-preview/1 |
| `lint --in F --db D --fix --apply --project X.dproj [--compile-gate \| --no-compile-gate]` | the compile gate is the default with an existing `.dproj` (1.51; `--compile-gate` was opt-in 1.47-1.50): build 1 keeps every message and an error stops the run (nothing written), build 2 rolls back on an error; stderr gives `compile gate:` counts of both builds, every error line, and `compile gate: new: ...` for each warning / hint build 2 added (matched by file + code + text, not line); `--no-compile-gate` writes unbuilt, naming renames stay gated. Every check build (this one, `cycles --fix`, `rename`, ...) writes into temporary folders and runs no build event (2.12): the user's exe / bpl / dcp / dcu stay; `REFUSED (own-output)` = the project writes to a place that cannot be moved, ask before you pass `--build-in-project` |
| `lint F.pas --fix --apply` (no project, no index) | 2.12: the unit is compiled by itself before and after (`compiled by itself before and after: ...`); broken by the repairs = `REFUSED (does-not-compile)`, exit 1, nothing written; not compilable at all = only comment / white space / letter case repairs, the others `possible` / `not-compiled`; `--no-compile-gate` writes all. `not compiled: WHY; backup: FILE` on stderr also ends `convert-apply`, `font-replace`, `form-realign` and `uses-fix --apply`: build the project then |
| `lint-all --db D --fix --diff` / `--fix --preview-json` / `--fix --json` | 2.4 fix tiers: rows carry `fix_tier` (`certain` / `possible` / `suggestion` / `none`), `possible_reason`, `superseded_by`, `suggestion`; a batch `--apply` writes the certain rows only; since 2.7 a fix whose result can differ for some input is `possible` / `result-may-differ` and is written only when `--fix-rule <id>` names its rule; since 2.8 such a fix is `certain` where it is proved that nothing changes at that place, and stderr names each fix held back (`<file>:<line> <rule>: possible, not written: <reason>`); `--diff` = unified diff of the certain edits + a `possible:` section (reason + the `rename` / single-fix command) + a `suggestion:` section, writes nothing; `--preview-json` = the same plan as one `refactor-preview/1` document (the certain edits as hunks, each possible / suggestion fix a `notes` row with `fix_tier` and `possible_reason` / `suggestion`; needs `--fix`, no `--apply`, else exit 2), writes nothing; `rules --json` has `fix_tier` per rule (`auto`, `auto-guarded`, `possible`, `resolver-certain`, `suggestion`, `none`) |
| `narrow-param --routine <QName> [--param <name>] --plan --db D` / `--all` / `--show-bound` / `--apply --project X.dproj` | retype a class-typed parameter to the deepest ancestor its uses need: proof, then the compile gate; every refusal named |
| `<refactor verb> ... --preview-json` | rename, safe-delete, extract-method, create-enum-helper, extract-interface, lazy-init, narrow-param, unwith, change-signature, move-member, create-overload, extract-superclass, `lint --fix --fix-rule extract-constant`: print `refactor-preview/1` (path, encoding, line_break, unified hunks, `apply_cmd`) from the bytes `--apply` would write; writes nothing; refused = `refused {code, reason}`, `files: []`, exit 2; lazy-init, extract-interface, narrow-param and unwith refuse the preview that names no `--project` (code `no-project`), so `apply_cmd` always runs; a file the apply CREATES (e.g. `extract-interface --own-unit`) is listed with `created: true` and one all-`+` hunk (old 0,0), an existing path is refused `file-exists`; a binary `.dfm` shows `encoding: binary-dfm` with hunks over its text form |
| `extract-interface --class <name> --plan --db D` / `--class TA,TB --name IFoo` / `--own-unit UnitName` / `--members a,b` / `--name IFoo` / `--reparent-interfaced[=norefcount]` / `--retype-consumer Routine.param` / `--apply --project X.dproj` | declare an interface from the members the project uses and add it to the class: plan by default, scratch build then the compile gate on `--apply`; no consumer retyped. Several classes (`--class TA,TB`, `--name` required): the members all declare alike, every class gains the interface (`not-common`, `signature-mismatch` left out). `--own-unit <UnitName>`: the interface in a new unit, each source unit uses it, the .dpr/.dproj register it (`names-source-type` left out). Second step, after a re-index: `--retype-consumer <Routine>.<param>` retypes ONE parameter from the class to the interface, only when the class's `IInterface` never counts references (`TSingletonImplementation`, `TNoRefCountObject`, `TComponent`, or an own `_AddRef` that returns -1; else `lifetime-refcounted` / `lifetime-unknown`) and the body uses the parameter only through the interface, a nil test or `Assigned` |
| `extract-superclass --class <unit.TFoo> --name TBase --members a,b --plan --db D` / `--preview-json` / `--apply --project X.dproj` / `--no-compile-gate` / `--no-backup` / `--base-unit Unit` | pull members of a class up into a new base class of the same unit (generic, nested and helper classes too) or, with `--base-unit`, of a new unit (registered in the .dpr / .dproj with `--project`): plan by default (guarded text edits), `--preview-json` = refactor-preview/1, `--apply` through the compile gate; a pull-up that would not compile is refused with a code (reads-staying-member, private-used-by-staying, interface-split, form-streaming, outside-roots, ...), exit 2 |
| `lazy-init (--unit <name> | --all) --plan --db D` / `--name <routine>` / `--apply --project X.dproj` / `--defer` | first phase: heavy statements and globals of an initialization section; `--apply` moves the body verbatim into a run-once routine the section calls, scratch build then the compile gate; `--defer` (one `--unit`) drops the section's call and calls the routine first in every routine of the unit that touches what it writes |
| `create-enum-helper --qname TEnum` | generate a Byte-family record helper for an enum (`--methods`, `--tostring rtti\|case`) |
| `uses-audit <unit.pas>` | interface->impl `uses` moves + unused units (report only; since 1.52 a unit is credited only through symbols it exports, like `unused-unit-in-uses`) |
| `uses-fix <unit.pas> --project P` | compiler-verified `uses` cleanup (`--remove-unused`, `--apply`). A path means that file; a bare name that two indexed files bear is exit 2 with both paths, nothing written (`document`, `safe-delete`, `create-enum-helper`, `narrow-param`, `lazy-init --unit` and `rename` refuse such a name too). `--format json` emits schema `uses-fix/1`: every CANDIDATE with `kind` (move/remove), `line` and `status` -- `verified` (compiled clean, in the write set), `skipped` (+`reason`), or `deselected` (excluded by `--only`, never compiled). `counts` carries all four totals, so it sums to `items.length`. **`applied` is the OUTCOME, not the flag** -- `--apply` on a unit with nothing to change reports `false` and writes no backup. When a write did happen the document also carries `backup` (the `.bak` path) and `warning` (the per-unit verify is best-effort; run a full build). `--only <unit,...>` restricts which candidates are compiled and written, so a reviewed partial apply is expressible; unmatched names come back in `unmatched` rather than being dropped. A name `--only` gives that IS in the uses clause but in no project index (an RTL/VCL/library unit -- the index-driven pass never sees those) is decided by compiling: removed when it has no initialization section (needs `--remove-unused`; the section is read from the `--library-db` / platform library index), else moved to the implementation section, else `skipped` -- a unit with an initialization section is never removed. This is what the IDE's "Fix it" on an `unused-unit-in-uses` finding runs. The SWEEP form (`uses-fix` with no unit) honours neither flag and says so on stderr |
| `format <file>` | reformat via YADF (`--yadf-path`). **Writes the file in place** -- use `--dry-run` (resolve + version-check, write nothing) or `--diff` (format a copy, print the diff) first. Pascal source only (.pas, .dpr, .dpk, .inc, .pp, .lpr): any other file, a form file too, is refused with exit 2. Resolution is `--yadf-path` or `HKCU\Software\YADF\ExePath`; there is no hardcoded fallback. Exit 3 = no YADF, 4 = YADF older than 1.0.6.6 (nothing written), 5 = formatting changed the declared symbols and the file was restored. YADF's own exit 3 (declined: content guard refused, file unchanged) is reported as exit 0 with a `Declined:` line, not a failure |
| `shared-unit --in <file.pas>` | read or extend the `dl:shared` marker that declares a unit shared by several projects (`--add-project <name>`, repeatable; dry-run without `--apply`, `--json`) |

**Docs (DocInsight generation)**
| Verb | What it does |
|------|--------------|
| `document --qname U.T.M` | generate/repair one managed DocInsight comment -- on EVERY overload of the name, since overloads have no qname of their own (never filtered -- see accessor note below). Two declarations on ONE line are skipped with a note: a block above a shared line belongs to neither |
| `document --unit F` / `--project P` | document every public decl in a unit/project (`--stubs`, `--include-accessors`, `--since [--base-dir <repoRoot>]` for a `<since>` date from git or hg -- left out, with a warning on stderr that says why, without a repository). `<seealso cref>` links are ON by default in every document mode: `--no-seealso` turns them off, and `--seealso` is an accepted no-op left over from when it was the opt-in. `--project` also takes `--reindex` (brackets the run with `index`, so hover/LSP are correct immediately after) and `--document-third-party` (write into the vendored roots it otherwise names and skips) **Refuses instead of deleting (wave 146)**: a declaration whose stored block names `Calls:` entries (`uB.Q`) of a unit the chosen `--db` does not hold is left UNTOUCHED, explained on stderr as `doc: REFUSED <qname> (<file>:<line>): ...` (text summary `N declaration(s) REFUSED`, JSON `refused` count, `--qname` JSON `refused` text); exit stays 0. Inbound entries are kept by the merge, not refused. **Refuses the whole run (1.53.1), exit 1, nothing written:** `--apply` on an index whose run is still at work or did not finish (`doc: REFUSED -- its index run / the resolve of its last index run / a --rebuild of it is running or did not finish`; finish it with `index --project <file.dproj>`, `index <folder>` or `index <file> --rebuild`), and `--apply` when a file's stored facts disagree with its source and the rescan of that file failed (`doc: REFUSED -- the rescan of <file> FAILED`: a define changed since the project was indexed; run `index --project`). A dry run prints the same line as WARN and goes on; `--strip` reads no facts and is never refused. A reindex the verb runs itself (`--reindex`, the stale-anchor retry) keeps the platform and the build config the DB was built with. A `<param>` tag naming several real params (`S, WordDelims`) or a `var`/`const`/`out`-prefixed one is kept byte for byte and not marked stale. |
| `document-all` | document every public decl in every indexed unit (`--include-accessors`) |
| `document ... --only-stale` | refresh only (`--unit` / `--project` / `document-all`): rewrite the lines between an existing `drag-lint:auto BEGIN` and `END` marker and nothing else -- no new block, no removed block, every hand-written `///` line byte-identical; the summary counts decls whose full merge would change more ("withheld by --only-stale", `--json` `onlyStaleWithheld`) |
| `document --check-examples (--qname N \| --unit F \| --project P) [--platform W] [--json]` | compile every `<code checked="true">` example of the doc comments against the project: `{checked, findings, not_checked}`; writes no source file; exit 1 = an example does not compile or could not be checked, 2 = usage, no project or no compiler. In `lint-all` the same check is the OFF rule `doc-example-does-not-compile` |
| `document --strip --apply` | REMOVE the engine's own managed blocks and marked tags, leaving everything else byte-identical |
| `document ... --migrate-pure` | regenerate stored legacy `<para>Pure</para>` lines (purity v1). Without it a block whose ONLY difference is that line stays byte-identical and `doc-drift` does not report it -- the migration is one explicit run |
| `document ... --library-db <file>` | accepted and IGNORED (2.3): `document` opens no library index, so it warns once on stderr and judges from the `--db` index(es) alone |
| project tags (automatic) | on a block reconciled across projects (`dl:shared`, or holding facts this `--db` cannot see) inbound entries (`Called from:`, `Used by:`, `Used in:`, `Used in units:`, `Covered by:`) read `[ProjA,ProjB]uX.Foo (uX.pas)`: the projects whose index rendered them, named by the project's name recorded in the index (the `--db` base name for indexes built before 1.18.0). A run adds/removes only its own tag, an entry goes when its set empties, untagged legacy entries are kept while this index cannot see their unit (`Registered as:` is tagged too since 1.54.1, in every block of such a unit: `[CliApp]IFoo (singleton), [SrvApp]IFoo (transient)`), and such lists are never `(+N more)` windows (except `Covered by:`, capped at 5 by its producer; a capped line is not merged). Convergence is one write per project per line. Grammar: `[Tag1,Tag2]entry` -- the tag set sits directly before the entry, tags de-duplicated case-insensitively, sorted, comma-joined with no blank (a comma inside `[...]` never separates entries). A `[YADFSetup]` prefix in a doc comment is this grammar, not leaked text: `doc-forget --list-tags` counts the tags, `--project <Tag>` removes one |
| `doc-forget --scope <file\|dir>` | reap tags, text-only: `--project <Tag>` removes it, `--rename <Tag>=<New>` renames it, `--untagged` drops untagged entries in tagged blocks, `--list-tags` counts every tag in scope; dry run unless `--apply` (`--no-backup`) |
| `generate-docs --qname U.T.M` | emit a doc comment (`--format xmldoc\|pasdoc`) |
| `generate-test --qname U.T.M` | scaffold a DUnitX/DUnit test (`--framework dunitx\|dunit`) |

> **THE PROVENANCE CONTRACT -- read this before editing a generated comment.**
> Every tag drag-lint owns carries the marker `<!-- drag-lint:auto -->`
> immediately after its opening tag, and the facts block is fenced by
> `<!-- drag-lint:auto BEGIN -->` / `<!-- drag-lint:auto END -->`. Ownership is
> decided by that marker and by nothing else:
>
> - **A tag WITHOUT the marker is yours. drag-lint never touches its BYTES** -- not
>   its text, not its whitespace, whatever it says. It MAY move the tag to the
>   engine's fixed slot order (summary, deprecated, params, returns, exceptions,
>   example, seealso, since, remarks): a hand-written `<returns>` placed above the
>   `<param>`s comes back byte-identical but below them. Owner ruling 2026-09-16:
>   position is not part of the guarantee, bytes are.
> - **A tag WITH the marker is the engine's, and its contents are regenerated on
>   every run.** If you edit the text INSIDE a marked tag, your edit WILL be
>   overwritten the next time `document --apply` runs over that file. This is
>   not a bug and the engine cannot avoid it: "a human edited inside the
>   markers" and "the source comment this was harvested from changed" are the
>   same string comparison, so both refresh. What you get instead is a
>   **report** -- the `doc-drift` finding `ddHarvestDrift` names the symbol and
>   both texts, so the overwrite is visible rather than silent.
> - **To take ownership, DELETE THE MARKER** (just the
>   `<!-- drag-lint:auto -->` comment). The tag is then hand-written and is
>   preserved verbatim from that moment on.
>
> `document --strip --apply` is the exact inverse of a `document` run: it
> removes the managed blocks and the marked tags and leaves every other byte
> alone, which is only possible BECAUSE ownership is marker-keyed.
>
> **Comment harvesting.** A plain `//` comment sitting above a declaration is
> promoted into a managed `<summary>` (its first paragraph) plus `<remarks>`
> prose (the rest), XML-escaped. The interface-side comment is preferred; the
> implementation side is used when there is none there. **COPY, NEVER MOVE** --
> your original comment stays exactly where you wrote it. A comment is only
> accepted when it is a plain comment block immediately above the declaration
> (one blank line tolerated) that is not already a DocInsight `///` region, not
> a commented-out block of code, and not a divider/banner rule; anything else is
> left alone. A HAND-WRITTEN `<summary>` always beats a harvest.

> **Trivial accessor skip (batch modes only).** `document --unit`/`--project`
> and `document-all` silently skip a public `Get*`/`Set*`-named method whose
> recorded impl body is `<= docs.accessor_trivial_max_lines` lines (default
> `2`, on by default) -- cuts noise from one-line property accessors. The run
> summary reports "N trivial accessor(s) skipped"; pass `--include-accessors`
> to document them anyway. `document --qname` (one explicit symbol) is never
> filtered, even when it names a trivial accessor.
>
> **Docs config (manifest `docs` section, all keys optional).**
> `docs.max_return_cases` (production ships `6`) caps the mined
> `Result := ...` cases appended to `<returns>` as an "Observed: ..." suffix
> -- `0` disables mining, and a `<returns>` with nothing left to say is then
> not written at all (there is no `TODO:` placeholder any more); absent
> defaults to `20`. `docs.max_callers` (production ships `5`) caps the generated
> reference list, appending `(+N more)` beyond the cap; absent defaults
> to `5`. It caps **both** labels: a callable symbol renders `Called from:`,
> and a class / interface / record / enum / type alias renders `Used by:` over
> the same list, so one cap governs both. A **property or field** with resolved
> uses (wave 147, default ON) renders `Used in: Routine (file.pas) [r|w|rw]`
> instead of `Used by:` -- one entry per routine, built from the resolved
> member accesses only (no name-matched guesses), same cap; since 1.52 the whole
> argument of `Inc`/`Dec` or of an `out` parameter reads `[w]` and of a `var`
> parameter `[rw]`, the directions `usages --rw` gives the same site; `hover` (md, json,
> LSP) carries the same line. Since wave 148 the list also takes the resolved
> uses recorded in every extra `--db` (looked up by full qualified name), and
> a getter / setter keeps `Called from:` and adds `Used in (via property X):`
> -- the property accesses that ran it, same modes and cap (hover too; hover
> reads its one `--db` only). The first `document --apply` after an upgrade
> rewrites those blocks once, and `doc-drift` reports them stale until then.
> `docs.accessor_trivial_max_lines`
> (default `2`, code-level -- stays
> ON even with no `docs` section at all) is the trivial-accessor threshold
> above. `docs.complexity_min` (default `10`) is the cyclomatic-complexity
> threshold at/above which the Phase 2 `Complexity:` fact line renders (see
> "Phase 2 analysis facts" below) -- applied at RENDER time, not when the
> fact was computed, so changing it takes effect on the very next
> `document`/`hover` call with **no reindex needed**. `docs.dialog_routines`
> (default the VCL four: `ShowMessage`, `MessageDlg`, `Application.MessageBox`,
> `Application.HandleException`) names the routines whose call inside an
> exception handler makes the `Catches:` disposition `dialog: <name>`;
> matched on the LAST dotted segment, case-insensitively; an explicit `[]` is
> the off switch (no `dialog:` ever). `docs.max_handles` (default `8`)
> caps the `Catches:` entries with a visible `(+N more)`. Both are read
> by `document`, `doc-drift`, `hover` and the LSP alike, so the writer and
> the checker cannot disagree. All five numeric keys
> must be `>= 0`. Only **Max return cases** has a GUI field (Linter options
> page, see `docs/INSTALL.md`); `max_callers`, `accessor_trivial_max_lines`,
> `complexity_min`, `dialog_routines` and `max_handles` are manifest-only for now.
>
> **When the mined `<returns>` says nothing.** The enumeration is a display
> aid, not an authority, and it prefers silence to naming a value the routine
> does not return. No `Observed:` suffix is emitted **at all** when: the
> routine changes `Result` **in code** by `Inc`/`Dec`/`SetLength` or by a
> self-referential `Result := ... Result ...` (the whole-`Result` assignments
> are then only a seed -- "Observed: AFrom" for a loop that walks away from
> `AFrom` was the reported defect; "in code" is literal -- comments and string
> literals are blanked before that test, so an `Inc(Result)` parked in a
> `{...}` comment does not silence anything); the right-hand side does not END
> on its own line (the capture is single-line, and half an expression is worse
> than none); or every candidate is a `Result.<Field> := ` / `Result[i] := `
> member assignment (those build the result, they are not return values, and
> one real case populates 42 fields). A **nested** routine's or anonymous
> method's `Result` belongs to that routine, never to the enclosing one.
>
> A **stale span** is the last reason for silence, and the rule is narrow on
> purpose. `impl_start_line` is normally the header line; when it is not, the
> header is still accepted as the body's *lead* token -- the first token, or
> the routine keyword of a `class function`, whose `class` token comes first --
> **but only when the dotted name that header declares is a component-wise tail
> of this routine's qualified name**. Anything else is silence. That check is
> not a formality: a lead token can sit arbitrarily many lines down (comments
> and blank lines emit none), so without it the anchor latches onto whichever
> routine the stale span happens to head and publishes *that* routine's return
> values under this one's name. Measured on one shipping index, 85 of the 100
> spans the anchor was eligible for headed some other routine
> (the one-off `returns_blast.py` measurement script, retired in 1.68; see git history). The **qualified** name
> and not the simple one, because `TAlpha.Same` and `TBeta.Same` share the
> latter and such pairs -- overloads, same-named methods on sibling classes --
> sit adjacent in the implementation section, which is exactly where a stale
> span lands (that index holds 73 `(file, simple-name)` groups with more than
> one distinct `impl_start_line`, over 158 symbol rows). `hover` shares the
> miner, so it says exactly the same thing.
>
> **New managed-block fact lines.** The generated `<!-- drag-lint:auto -->`
> block can also carry (each omitted when empty): `Overrides: TAncestor.M`,
> `Overridden by: A, B (+N more)`, `Implements: IFoo.Bar` (a name-based
> heuristic match against interface ancestors, not a compiler-verified
> check), `Overload k of n`, and bare `virtual`/`abstract` markers. A
> per-symbol Platform/`{$IFDEF}` fact was designed but remains **not yet
> shipped** -- distinct from the six Phase 2 *analysis* facts below (which
> did ship this release); the index still has no per-symbol
> conditional-compilation guard.
>
> **Phase 2 analysis facts (index-time, always-on).** Six deeper *analysis*
> facts -- a bounded dataflow/CFG/escape-analysis pass over the routine
> body, not a simple index lookup -- round out the managed block, persisted
> per routine in a new `symbol_facts` table (schema **v18**). They are
> computed for **every** `index` run, including a full library reindex --
> there is no opt-in flag (see the benchmark note in the CHANGELOG). Each
> line below is independently omit-when-empty; `document` and `hover
> --format md` render all six from the same `symbol_facts` row via one
> shared formatter, so the two surfaces can never disagree:
> - `Complexity: N (cyclomatic), M lines` -- cyclomatic complexity + body
>   LOC, shown only when `N >= docs.complexity_min` (default `10`; see
>   above).
> - `Reads: a, b   Writes: c` -- instance fields the routine reads vs.
>   writes (an `:=` LHS or an `Inc`/`Dec` first argument = write;
>   everything else = read). Own-class fields are listed first, then
>   INHERITED fields nearest-ancestor-first (v23 / extractor 1.17.0, the
>   `facts-inherited` index stage), resolved within the SAME database -- a
>   base class that lives in the platform library is out of reach from a
>   project index, so its fields do not appear. **Limitations:** a field
>   passed to an ordinary call's `var`/`out` parameter is not resolved as
>   a write -- it is counted as a read (absence over a wrong write); an
>   ancestor gaining a field does not re-derive the facts of descendants in
>   unchanged files on an incremental run (the periodic rebuild does). Each
>   side capped at 8, with `(+N more)`.
> - `Owns returned: new (caller owns)` / `borrowed` / `self` -- conservative
>   escape analysis on `Result`, emitted ONLY when every return site in the
>   routine unanimously agrees: `T.Create` on a bare/qualified TYPE
>   reference (not a var/param/field/`Self` already held) = `new`; a
>   parameter (any mode) or an own-class field = `borrowed` (a same-named
>   LOCAL variable is never `borrowed` -- Pascal scoping shadows the
>   field); bare `Self`/`Self as T` = `self`. `borrowed`/`self` additionally
>   require the function's own return type to actually be a reference
>   (class/interface) type, so a plain `Integer`/record-returning getter
>   never renders one. Any disagreement between sites, or any
>   `Result.Free`/`DisposeOf`/`FreeAndNil(Result)` in the body, omits the
>   line entirely -- absence over a wrong verdict (a wrong `new` invites a
>   double-free).
> - `Handles: Button1.OnClick` -- the `.dfm` event a published method is
>   wired to, from the unit's own paired `.dfm` sibling.
> - `Catches: EConvertError (dialog: ShowMessage); Exception (re-raise)` --
>   the exceptions the body HANDLES, one entry per (class, disposition),
>   mined from SOURCE at doc time (not a `symbol_facts` column -- no reindex
>   ever needed). An `else` arm and a bare `except .. end` both count as
>   `Exception`. Dispositions, first match wins: `re-raise` (a bare
>   `raise;` or `raise` of the handler's own variable), `raises X` (the
>   handler raises a different class), `dialog: <name>` (a call on
>   `docs.dialog_routines`, the witness spelled as the source spells it),
>   `empty`, else `swallowed`. Sorted by class name, deduped, capped at
>   `docs.max_handles` with `(+N more)`. A `try..finally` contributes
>   nothing; a handler in a comment or string literal is never reported.
> - `SQL: reads A, B; writes C` -- table names mined from SQL-shaped string
>   literals in the body (`FROM`/`JOIN` = reads; `INSERT INTO`/`UPDATE`/
>   `DELETE FROM` = writes). Best-effort and deliberately not a SQL
>   grammar: dynamically-concatenated SQL (any non-literal operand in the
>   `+` run), subqueries, derived tables, and CTE bodies contribute nothing
>   -- absence over a wrong table. Each side capped at 8, with
>   `(+N more)`.
> - `Covered by: A, B (+N more)` -- tests that reach the routine through resolved
>   calls, direct or over up to 3 calls, capped at 5. A test is a method with
>   `[Test]` / `[TestCase]`, a method of a descendant of `TTestCase`, or, in a file
>   named `*Test.pas`/`Test*.pas` that holds no such attribute, a routine `Test*` or a
>   method of a class named after a test. A test that only calls the same NAME, with
>   no declaration found for the call, stands last and marked: `(unverified)` in a
>   documentation block, `(same name only)` in `hover`. When more than 3
>   routines carry the name, such a call is not listed. No line means: no test found.
>
> **Index-time, except one.** The first five facts above are computed **at
> index time** and persisted -- like the rest of the index, a `document
> --apply` (which shifts line numbers) or any source edit leaves them
> stale until the next `index`/reindex (the recurring stale-index trap --
> see Warnings below). **Covered by is the one exception:** it is computed
> LAZILY at `document`/`hover` render time straight from the live call
> graph, so it never needs a reindex to reflect a newly-added test, and
> adds zero index-time cost.
>
> **IDE menu.** drag-lint menu -> **Generate && Export** -> **"Auto-Document
> Whole Project..."** runs `document --project <active.dproj> --apply` on
> the active project directly -- no preview dialog; a `.bak` per modified
> file (plus git) is the safety net. No verb writes over an older backup:
> the next one is `.2.bak`, then `.3.bak`; the highest number is the newest.

**Lint**
| Verb | What it does |
|------|--------------|
| `rules` | list every lint rule (`--category`, `--json`; marks `fixable`; `fix_opt_in` is deprecated and always false -- every fix is on by default, `"autofix_off": [...]` in drag-lint-lint.json is the only brake; `--rules-dir <dir>` loads the external `.scm` pack from another folder -- `lint` takes it too; each rule shows its CWE/CERT/MISRA ids, `--json` adds a `compliance` object, `--standard cwe|cert|misra` lists only rules labelled under one standard; `lint` / `lint-all` take `--labels` to append the ids to text findings -- see `docs\wiki\compliance-labels.md`; `--target-compiler <ver\|auto>` (with `--project` for auto) answers for that target: each row carries `needs_compiler`, `compat_since`, `target_active`, the root `target_compiler`) |
| `rules` (1.56 additions) | catalog now 482 rules (386 ON by default, 370 built-in + 112 external `.scm`, 132 fixable, 18 categories). New ids: `ambiguous-unit-reference`, `assignment-narrows` (needs `ref_types`), `abstract-method-not-overridden`, `handler-type-never-raised` (all ON); `noreturn-contract`, `lock-order-inversion` (`lint-all` only) (ON); `container-items-leak` (ON), `class-passed-as-interface` (OFF), `fresh-instance-as-argument` (OFF; now built-in, needs an index); security taint ids `taint-sql-injection`, `taint-command-injection`, `taint-path-traversal` plus `taint-deserialization`, `taint-html-output` (ON) and `taint-log` (OFF); `variant-in-loop` (OFF) |
| `repo` | field repository: `init`, `info`, `import-fb`, `seed-fb`, `refresh-schema`, `preview-change` (2.14: what a change of one field touches, before it is made; read-only: `--field <TABLE.FIELD> --change <kind>=<value>` with caption, width, format, type, not-null, check or rename, `--connection` adds the database, `--max-places <n>` the places per kind, `--html --output <file>` a page with links), `suggest-by-domain` (2.18: a display format, edit format and alignment from the other fields of the same database domain; offered when two or more fields have it, 80 % of them agree and half of the domain's fields have one, otherwise only shown; same flags as `suggest-by-name`, but `--all` instead of `--offers-only`: only offered values are printed, with a count per reason for the rest), `suggest-by-name` (2.14: a first caption and width for columns that have none, from columns of the same name in other tables; offered when two or more tables of the same type agree and none differs, otherwise only shown; `--table <T,...>`, `--field <F,...>`, `--offers-only`, `--select <id file>` writes what you chose, `--undo`), `long-label` (2.15: the long caption of a field for hints and places with room, `--list` or `--set TABLE.FIELD=text`), `sensitive` (2.15: marks a field as personal, health, financial, secret or other, `--list` or `--set TABLE.FIELD=kind`; `gen-dataservice`, `update-orm` and the rule `schema-sensitive-field-exposed` then warn; `describe --field-marks` shows both texts, `write-grid --header-hints` puts the long label into `HeaderHint` of cxGrid columns), `setup-like` (2.20: `--table <dataset>=<table>` names the table of a dataset that states none, a `TFDMemTable` for example; without a table the field names decide and nothing is checked; 2.19: event code names the grid columns of the target, `--library-db <file>` for the units of other names; 2.16: `--charset` for a target database with another character set; 2.14: sets up one dataset and its grid like another one on the same table, no repository needed: `--from <form.dfm> --dataset <name> --to <form.dfm> --to-dataset <name>`, `--view` / `--to-view <name>` or `--view none`, `--apply`, `--select <id file>`, `--undo --to <form.dfm>`), `read-orm` (2.9: the properties of hand-edited ORM units against the repository; `--code-dir <folder>`, a new property is an unchecked `add-column`, `--size <TABLE.FIELD>=<n>[,<scale>]` for a string or TBCD, `--select <id file>` writes it to the repository; then `alter-table` or `ddl`), `event-side` (2.9: which side runs each stored field event, client, server or both; `--list`, `--set <TABLE.FIELD.Event>=<side>` by hand, `--derive [--apply]` stores the sides of the rule; code for the server that uses the user interface gets a warning; `describe --json --event-sides` adds the sides; `gen-orm`, `gen-dataservice` and `update-orm --field-events on` write the events for the server into the generated units, `off` takes them out), `runtime-sources` (2.16: where the program connects its data sources in code, for example to datasets of view models; read-only), `sync-events` (2.16: `--from-repository` writes the stored field events into a form, handler and code in one step, `--undo` takes the last run back; 2.9: the field events of one form, `--from`, into the repository and into other forms, `--to`, and server data modules, `--to-server`, or a list, `--targets`, as one plan; `--apply` / `--select`; `--server-project` also lists server code that sets a field past a client-only check), `import-fields` (2.4, experimental: the tables a data module with cap field-meta describes, as a change set; `--kind`, `--conn-file` / `--conn-env`, `--table`, `--table-prefix <P>` names the imported tables, `--zone <Z>` the zone recorded for zone-less timestamps, `--text-size <TABLE.FIELD or DOMAIN>=<n, text or none>` (2.6) a saved size for a text column; a kind without field-meta is refused E_CAP_MISSING), `backup`, `restore`, `migrate`, `check`, `paths`, `gen-const`, `check-const`, `read-dfm`, `reconcile`, `write-dfm`, `read-grid`, `write-grid`, `gen-memtable`, `gen-param-array`, `gen-orm`, `gen-orm-tests` (1.66), `update-orm`, `upgrade-orm-headers`, `gen-dataservice`, `alter-table`, `gen-handlers`, `gen-maxlen`, `renumber-regions`, `copy-grid`, `field-usage`, `fib-readers`, `gen-calc`, `gen-events`, `gen-wiki`, `describe`, `lookup-source`, `read-origins` (2.2), `gen-lookup-layer`, `gen-fib-consumer`, `enum-candidates`, `enum-gen`, `ddl` (2.5: the DDL of a NEW empty database as three phase files), `regen-plan`, `regen-build`, `regen-verify` (`--repo <file>` / `--project`, `--replace`, `--dry-run`; `backup` / `restore` take `--format text\|sql\|zip` (text = the default diffable file, sql = DDL + one INSERT per row, zip = a consistent copy of the repository file); copy-grid (events of a grid view, its columns and their events to another view of the SAME form, or with `--event` ONE event; dry run unless `--apply`; `--list` shows the views): `--dfm <file.dfm>`, `--unit <file.pas>`, `--from <view>`, `--to <view>`, `--event <name>`, `--from-column <col>`, `--to-column <col>`, `--list`, `--select <id file>` (needs the `# plan` line of its dry run), `--json`; field-usage `--fields "A,B,C" [--json] [--db <index> | --project <proj>]` (where the project index finds a field: dfm, grid, lookup, code); gen-wiki `(--repo <file> | --project <file>) --output <dir> [--per-field] [--table <T,...>] [--db <project db>] [--dry-run] [--json]` (one Markdown page per repository table, one anchored section per field; `--per-field` = one page per field, the table page becomes an index; a second run with no change writes nothing, a stale page is listed, never deleted); paths (read-only: the relation paths UP from one table to another, each with its default alias and the choosing rule; ambiguous = several paths, none picked): `--from <table>`, `--to <table>`, `--depth <n>` (default 3), `--stats` (reachable / ambiguous pairs at depth 1..n), `--json`; seed-fb / refresh-schema: `--ddl <file.sql>` instead of `--connection`, `--select <id file>` (a change set; `--apply` writes it); read-dfm (a form's persistent fields into the repository, dry run unless `--apply`): `--dfm <file.dfm>[;...]` or (1.67) `--project-dfms --db <project index>` (1.71: with `--db` a lookup on a memory table is stored with the tables or SQL, unit and routine that fill it, repository schema 12) (every DFM of the project index; datasets with no table go to a dataset home `@<Form>.<Dataset>`, schema 9), `--dataset <Name>`, `--direction dfm-to-repo`, `--select <id file>`, `--json` (with `--dataset` also the field lists); write-dfm (the repository into a form: persistent fields and their declarations, dry run unless `--apply`): `--dfm <file.dfm>[;...]`, `--dataset <Name>`, `--names <FIELD,...>\|all`, `--charset <name\|none>` (2.14, also of read-dfm: character set of the FireDAC connection when the DFM does not state it; it decides between TStringField and TWideStringField), `--direction repo-to-dfm`, `--select <id file>` (needs the `# plan` line of its dry run), `--json`; gen-const: `--unit`, `--output`, `--table`, `--datamodule <Name>` (a pre-filled data module + .dfm); check-const: `--unit-file <file.pas>`; gen-param-array needs no repository: `--in <unit.pas>` or `--project <X.dproj> --all`, `--dfm`, `--only`, `--query`, `--table`, `--step-size`, `--progress-form`, `--plan` / `--apply` (compile gate: `--no-backup`, `--platform`, `--rsvars`, `--build-timeout`), `--prepare-queries`, `--json`; gen-orm / update-orm / upgrade-orm-headers / gen-dataservice: `--code-dir`, `--server-dir`, `--client-dir`, `--table`, `--save-form legacy\|current` (default legacy = the older form), update-orm / gen-dataservice `--timestamp-bind <Unit>.<Routine>|none`, `--save` (2.5, opt-in: region 9 binds a timestamp with your routine and the unit joins the uses clause; `--save` with `--apply` keeps it as the repository setting `timestamp_bind` for every later run, `none` overrides it for one run, and without option or setting update-orm REFUSES a unit whose region 9 already calls a bind routine; 2.7: the same four verbs take `--stream-form both|services|binary` (default since 2.10 `binary`: no `Writer` / `Reader` and no `MStreams`; `services` keeps both methods in the row classes, `both` also sends through them; without option or setting `update-orm` leaves each existing unit in the form it has and counts the older ones; it never removes hand code, it names it and exits 4) and `--base-units on|off` (writes the small public base units a new project needs, binary form only) and `--begin-end on|off` (2.11: `begin`..`end` around one statement) and `--field-labels on|off` (2.16: short and long label as an attribute of the property, unit `uMicFieldLabels`; update-orm and check-all name a label that differs); update-orm takes `--clean-uses` (2.18: takes the units nothing needs out of the uses clauses; it finds the index of `--project` and stops with exit 1 when there is none); update-orm / gen-dataservice take `--new-key-reply` (2.12: the client saves a new row with the key 0 and gets the key from the reply); gen-dataservice takes `--list-delete` (2.14: the server units get List with a filter and Delete, unit `uMicServerListService`); `--save` stores them (`stream_form`, `base_units`); 2.6: gen-orm / update-orm / gen-dataservice / gen-orm-tests `--domain-bind "<DOMAIN>:<key>=<Unit>.<Name>;..."` (repeatable; keys `type`, `read`, `write`, `same`, `reset`, `save`, or `<DOMAIN>:none`) binds every column of a domain to a Delphi type and functions of your own, `--save` with `--apply` keeps it in the repository, `repo info` lists it, and a unit with a binding nobody declares is REFUSED), dry-run diff unless `--apply`, `--no-backup`, update-orm `--overwrite-edited <id,...\|all>` (overwrite hand-edited regions; else kept and REFUSED, 1.55) (2.6: a table's units are written together or not at all; exit 4 = regions kept, 5 = units not written, `--legacy-exit-codes` = 1 for both); upgrade-orm-headers `--fix-callers --db <index>` (1.66, T5: also rewrites the calls of `AssignI` the index resolves onto a converted pair's `Tmc<T>` / `Imc<T>`, in any file; other receivers and untyped calls stay, a file that no longer matches the index is listed as stale); gen-orm / update-orm / gen-dataservice `--db <index>` / `--library-db <db>` (1.59: uses clauses from the index; update-orm removes a TableTools unit only on positive evidence and lists a clause with `{$IFDEF}` / comments as `uses ?-X` / `?+X` instead of rewriting it); alter-table: `--safe-path`, `--order`, `--hook`, `--backup-dir`, `--backup-name <name>`, `--verify full\|quick`; `backup` with `--connection` is a backup of the DATABASE (`--verify`, `--table`, `--backup-dir`, `--backup-name <name>`; `backup list`, `backup purge --keep <N>` dry run unless `--apply` with `--connection`), without it the text backup of the repository; gen-handlers: `--dfm`, `--dataset`; gen-maxlen / renumber-regions: `--code-dir`, `--table`, `--in <file.pas>[;...]`; all three dry run unless `--apply`; `gen-calc` writes a dataset's stored calc bodies into one volatile `OnCalcFields` region (dependency order, macros expanded, calc cycles refused; `gen-handlers` skips it); `gen-events` writes stored grid column event code into new hashed DLFR handlers and assigns the DFM event (table, banded and layout views; add only); `fib-readers` lists every routine that names a FIB$ table or generator, classed write / read / pipe / name / message (read-only); `read-grid` / `write-grid` also handle TcxGridDBBandedTableView (bands, Position.BandIndex / ColIndex / RowIndex) and TcxGridDBLayoutView (layout groups): these need schema 7, a band or group the form lacks is built from DL_GRID_CONTAINERS, write stays add-only; at schema 7 read-dfm / write-dfm also keep LOOKUP_DATASET, LOOKUP_CACHE and FIELD_PROPS of non-data fields; `gen-dataservice` adds the base units only when absent from the target folder, `--code-dir` and the index; gen-calc: `--dfm`, `--unit`, `--dataset`, `--select`, `--apply`, `--json`; gen-events: `--dfm`, `--unit`, `--to <view>`, `--table`, `--select`, `--apply`, `--json`; fib-readers: `--db` \| `--project`, `--all`, `--json`, `--output`; describe (1.62; read-only, the field repository's per-field attributes of one table, the reader contract of the FDGridProvider): `--table <T>`, `--form <F> --view <V>` (overlay the grid rows), `--kinds <list>` (default data,calc,lookup,unbound), `--json`; lookup-source (1.62; read-only, which dataset feeds each lookup field of a form): `--table <T>`, `--form <file.dfm>`, `--tables`, `--field <Dataset.Field>`, `--explain`, `--fail-on blocked\|ranked`, `--db <index>`, `--json`; gen-lookup-layer (1.62; dry run unless `--apply`): `--client-dir`, `--server-dir`, `--impl none\|orm`, `--table <T,...>`, `--no-backup`, `--json`; write-grid `--columns <names\|*>` (1.62: differing properties of the chosen existing columns as unchecked changes, written only via `--select`; `--apply` alone still only adds); lookup-source `--server-unit <file>` (1.63: the server cache unit whose region DL-LOOKUP-TABLES proves the server route per table; refused with `--tables`); gen-fib-consumer (1.63; the consumer of one FIB$ table, `const` = constant array + Find<Stem>Row, `dfm` = pre-filled data module + Locate<Stem>Row): `--table <DL_ or FIB$ table>`, `--mode const\|dfm`, `--unit <name>`, `--datamodule <name>`, `--output <file.pas>`; write-grid (1.63) also writes into an FDGridProvider TFDGPGridTableView (new columns are TFDGPGridColumn, the table from DescribeKey TABLE=, handler macros of unbound entries expanded in the provider dialect); repository schema 8 (1.63): `migrate` takes a schema-7 file to 8, `seed-fb` / `refresh-schema` capture the column / index / constraint facts, `check` has 9 schema-8 rules; `enum-candidates` (1.64; read-only: the columns, fields and properties that are really enums, scored from code, DFMs, the repository and the database; `--db <index>` (repeatable), `--project`, `--repo` (reads the ISENUM column), `--connection`, `--fields`, `--json`, `--output`), `enum-gen` (1.64; writes Delphi enums, record helpers and DUnitX round-trip tests from the candidates, ordinal = stored code; `--in <enum-candidates.json>`, `--legacy <file or folder>`, `--output <Unit.pas>`; docs\wiki\enum-gen.md) and `regen-plan` / `regen-build` / `regen-verify` (1.64 / 1.65, public since 1.67: plan a NEW Firebird database from the schema-8 repository, build it into a NEW local file, verify it; never replaces a live database -- `--for-swap` prints the owner's swap card; `--output`, `--plan-dir`, `--seed-dir`, `--select`, `--apply`, `--discard`, `--for-swap`, `--backup-manifest`, `--source`, `--target`; docs\wiki\repo-regen-db.md); `gen-events` / `read-grid` also take an FDGridProvider TFDGPGridTableView and `write-grid` writes a calculated field's column read-only (1.64); `check-all` (2.14; the one check of a build server, read-only: do repository, database, forms and generated units agree; `--connection`, `--dfm` or `--project-dfms --db`, `--code-dir`, `--server-dir`, `--client-dir`, `--unit-file`, `--skip <part,...>`, `--json`; exit 0 clean, 1 differences, 2 could not check; docs\wiki\repo-check-all.md), `compare-db` (2.14; the structure of two Firebird databases, read-only, no script: `--connection <first>`, `--other-connection <second>`, `--skip <kind,...>`, `--json`; same exit codes; docs\wiki\repo-compare-db.md), `reconcile` (1.69; per field x property every value the forms and grids state, with sources, votes, a status and a majority preselect; `--dfm` or `--project-dfms --db <project index>`, `--table <T,...>`, `--property <P,...>`, `--only-status <status,...>`, `--include-agree`, `--absent-votes`, `--json`; `--apply --select <picks file>` writes the picks into DL_FIELDS_INFO and DL_FIELD_PROVENANCE, schema 10; docs\wiki\repo-reconcile.md)) |
| `repo` | field repository: `init`, `info`, `import-fb`, `seed-fb`, `refresh-schema`, `backup`, `restore`, `migrate`, `check`, `paths`, `gen-const`, `check-const`, `read-dfm`, `reconcile`, `write-dfm`, `read-grid`, `write-grid`, `gen-memtable`, `gen-param-array`, `gen-orm`, `gen-orm-tests` (1.66), `update-orm`, `upgrade-orm-headers`, `gen-dataservice`, `alter-table`, `gen-handlers`, `gen-maxlen`, `renumber-regions`, `copy-grid`, `field-usage`, `fib-readers`, `gen-calc`, `gen-events`, `gen-wiki`, `describe`, `lookup-source`, `read-origins` (2.2), `gen-lookup-layer`, `gen-fib-consumer`, `enum-candidates`, `enum-gen`, `ddl` (2.5: the DDL of a NEW empty database as three phase files), `regen-plan`, `regen-build`, `regen-verify` (`--repo <file>` / `--project`, `--replace`, `--dry-run`; `backup` / `restore` take `--format text\|sql\|zip` (text = the default diffable file, sql = DDL + one INSERT per row, zip = a consistent copy of the repository file); copy-grid (events of a grid view, its columns and their events to another view of the SAME form, or with `--event` ONE event; dry run unless `--apply`; `--list` shows the views): `--dfm <file.dfm>`, `--unit <file.pas>`, `--from <view>`, `--to <view>`, `--event <name>`, `--from-column <col>`, `--to-column <col>`, `--list`, `--select <id file>` (needs the `# plan` line of its dry run), `--json`; field-usage `--fields "A,B,C" [--json] [--db <index> | --project <proj>]` (where the project index finds a field: dfm, grid, lookup, code); gen-wiki `(--repo <file> | --project <file>) --output <dir> [--per-field] [--table <T,...>] [--db <project db>] [--dry-run] [--json]` (one Markdown page per repository table, one anchored section per field; `--per-field` = one page per field, the table page becomes an index; a second run with no change writes nothing, a stale page is listed, never deleted); paths (read-only: the relation paths UP from one table to another, each with its default alias and the choosing rule; ambiguous = several paths, none picked): `--from <table>`, `--to <table>`, `--depth <n>` (default 3), `--stats` (reachable / ambiguous pairs at depth 1..n), `--json`; seed-fb / refresh-schema: `--ddl <file.sql>` instead of `--connection`, `--select <id file>` (a change set; `--apply` writes it); read-dfm (a form's persistent fields into the repository, dry run unless `--apply`): `--dfm <file.dfm>[;...]` or (1.67) `--project-dfms --db <project index>` (2.0: with `--db` a lookup on a memory table is stored with the tables or SQL, unit and routine that fill it, repository schema 12) (every DFM of the project index; datasets with no table go to a dataset home `@<Form>.<Dataset>`, schema 9), `--dataset <Name>`, `--direction dfm-to-repo`, `--select <id file>`, `--json` (with `--dataset` also the field lists); write-dfm (the repository into a form: persistent fields and their declarations, dry run unless `--apply`): `--dfm <file.dfm>[;...]`, `--dataset <Name>`, `--names <FIELD,...>\|all`, `--charset <name\|none>` (2.14, also of read-dfm: character set of the FireDAC connection when the DFM does not state it; it decides between TStringField and TWideStringField), `--direction repo-to-dfm`, `--select <id file>` (needs the `# plan` line of its dry run), `--json`; gen-const: `--unit`, `--output`, `--table`, `--datamodule <Name>` (a pre-filled data module + .dfm); check-const: `--unit-file <file.pas>`; gen-param-array needs no repository: `--in <unit.pas>` or `--project <X.dproj> --all`, `--dfm`, `--only`, `--query`, `--table`, `--step-size`, `--progress-form`, `--plan` / `--apply` (compile gate: `--no-backup`, `--platform`, `--rsvars`, `--build-timeout`), `--prepare-queries`, `--json`; gen-orm / update-orm / upgrade-orm-headers / gen-dataservice: `--code-dir`, `--server-dir`, `--client-dir`, `--table`, `--save-form legacy\|current` (default legacy = the ORM3 form), update-orm / gen-dataservice `--timestamp-bind <Unit>.<Routine>|none`, `--save` (2.5, opt-in: region 9 binds a timestamp with your routine and the unit joins the uses clause; `--save` with `--apply` keeps it as the repository setting `timestamp_bind` for every later run, `none` overrides it for one run, and without option or setting update-orm REFUSES a unit whose region 9 already calls a bind routine; 2.7: the same four verbs take `--stream-form both|services|binary` (default since 2.10 `binary`: no `Writer` / `Reader` and no `MStreams`; `services` keeps both methods in the row classes, `both` also sends through them; without option or setting `update-orm` leaves each existing unit in the form it has and counts the older ones; it never removes hand code, it names it and exits 4) and `--base-units on|off` (writes the small public base units a new project needs, binary form only) and `--begin-end on|off` (2.11: `begin`..`end` around one statement) and `--field-labels on|off` (2.16: short and long label as an attribute of the property, unit `uMicFieldLabels`; update-orm and check-all name a label that differs); update-orm / gen-dataservice take `--new-key-reply` (2.12: the client saves a new row with the key 0 and gets the key from the reply); gen-dataservice takes `--list-delete` (2.14: the server units get List with a filter and Delete, unit `uMicServerListService`); `--save` stores them (`stream_form`, `base_units`); 2.6: gen-orm / update-orm / gen-dataservice / gen-orm-tests `--domain-bind "<DOMAIN>:<key>=<Unit>.<Name>;..."` (repeatable; keys `type`, `read`, `write`, `same`, `reset`, `save`, or `<DOMAIN>:none`) binds every column of a domain to a Delphi type and functions of your own, `--save` with `--apply` keeps it in the repository, `repo info` lists it, and a unit with a binding nobody declares is REFUSED), dry-run diff unless `--apply`, `--no-backup`, update-orm `--overwrite-edited <id,...\|all>` (overwrite hand-edited regions; else kept and REFUSED, 1.55) (2.6: a table's units are written together or not at all; exit 4 = regions kept, 5 = units not written, `--legacy-exit-codes` = 1 for both); upgrade-orm-headers `--fix-callers --db <index>` (1.66, T5: also rewrites the calls of `AssignI` the index resolves onto a converted pair's `Tmc<T>` / `Imc<T>`, in any file; other receivers and untyped calls stay, a file that no longer matches the index is listed as stale); gen-orm / update-orm / gen-dataservice `--db <index>` / `--library-db <db>` (1.59: uses clauses from the index; update-orm removes a TableTools unit only on positive evidence and lists a clause with `{$IFDEF}` / comments as `uses ?-X` / `?+X` instead of rewriting it); alter-table: `--safe-path`, `--order`, `--hook`, `--backup-dir`, `--backup-name <name>`, `--verify full\|quick`; `backup` with `--connection` is a backup of the DATABASE (`--verify`, `--table`, `--backup-dir`, `--backup-name <name>`; `backup list`, `backup purge --keep <N>` dry run unless `--apply` with `--connection`), without it the text backup of the repository; gen-handlers: `--dfm`, `--dataset`; gen-maxlen / renumber-regions: `--code-dir`, `--table`, `--in <file.pas>[;...]`; all three dry run unless `--apply`; `gen-calc` writes a dataset's stored calc bodies into one volatile `OnCalcFields` region (dependency order, macros expanded, calc cycles refused; `gen-handlers` skips it); `gen-events` writes stored grid column event code into new hashed DLFR handlers and assigns the DFM event (table, banded and layout views; add only); `fib-readers` lists every routine that names a FIB$ table or generator, classed write / read / pipe / name / message (read-only); `read-grid` / `write-grid` also handle TcxGridDBBandedTableView (bands, Position.BandIndex / ColIndex / RowIndex) and TcxGridDBLayoutView (layout groups): these need schema 7, a band or group the form lacks is built from DL_GRID_CONTAINERS, write stays add-only; at schema 7 read-dfm / write-dfm also keep LOOKUP_DATASET, LOOKUP_CACHE and FIELD_PROPS of non-data fields; `gen-dataservice` adds the base units only when absent from the target folder, `--code-dir` and the index; gen-calc: `--dfm`, `--unit`, `--dataset`, `--select`, `--apply`, `--json`; gen-events: `--dfm`, `--unit`, `--to <view>`, `--table`, `--select`, `--apply`, `--json`; fib-readers: `--db` \| `--project`, `--all`, `--json`, `--output`; describe (1.62; read-only, the field repository's per-field attributes of one table, the reader contract of the FDGridProvider): `--table <T>`, `--form <F> --view <V>` (overlay the grid rows), `--kinds <list>` (default data,calc,lookup,unbound), `--json`; lookup-source (1.62; read-only, which dataset feeds each lookup field of a form): `--table <T>`, `--form <file.dfm>`, `--tables`, `--field <Dataset.Field>`, `--explain`, `--fail-on blocked\|ranked`, `--db <index>`, `--json`; gen-lookup-layer (1.62; dry run unless `--apply`): `--client-dir`, `--server-dir`, `--impl none\|orm`, `--table <T,...>`, `--no-backup`, `--json`; write-grid `--columns <names\|*>` (1.62: differing properties of the chosen existing columns as unchecked changes, written only via `--select`; `--apply` alone still only adds); lookup-source `--server-unit <file>` (1.63: the ORM3 server cache unit whose region DL-LOOKUP-TABLES proves the server route per table; refused with `--tables`); gen-fib-consumer (1.63; the consumer of one FIB$ table, `const` = constant array + Find<Stem>Row, `dfm` = pre-filled data module + Locate<Stem>Row): `--table <DL_ or FIB$ table>`, `--mode const\|dfm`, `--unit <name>`, `--datamodule <name>`, `--output <file.pas>`; write-grid (1.63) also writes into an FDGridProvider TFDGPGridTableView (new columns are TFDGPGridColumn, the table from DescribeKey TABLE=, handler macros of unbound entries expanded in the provider dialect); repository schema 8 (1.63): `migrate` takes a schema-7 file to 8, `seed-fb` / `refresh-schema` capture the column / index / constraint facts, `check` has 9 schema-8 rules; `enum-candidates` (1.64; read-only: the columns, fields and properties that are really enums, scored from code, DFMs, the repository and the database; `--db <index>` (repeatable), `--project`, `--repo` (reads the ISENUM column), `--connection`, `--fields`, `--json`, `--output`), `enum-gen` (1.64; writes Delphi enums, record helpers and DUnitX round-trip tests from the candidates, ordinal = stored code; `--in <enum-candidates.json>`, `--legacy <file or folder>`, `--output <Unit.pas>`; docs\wiki\enum-gen.md) and `regen-plan` / `regen-build` / `regen-verify` (1.64 / 1.65, public since 1.67: plan a NEW Firebird database from the schema-8 repository, build it into a NEW local file, verify it; never replaces a live database -- `--for-swap` prints the owner's swap card; `--output`, `--plan-dir`, `--seed-dir`, `--select`, `--apply`, `--discard`, `--for-swap`, `--backup-manifest`, `--source`, `--target`; docs\wiki\repo-regen-db.md); `gen-events` / `read-grid` also take an FDGridProvider TFDGPGridTableView and `write-grid` writes a calculated field's column read-only (1.64); `check-all` (2.14; the one check of a build server, read-only: do repository, database, forms and generated units agree; `--connection`, `--dfm` or `--project-dfms --db`, `--code-dir`, `--server-dir`, `--client-dir`, `--unit-file`, `--skip <part,...>`, `--json`; exit 0 clean, 1 differences, 2 could not check; docs\wiki\repo-check-all.md), `compare-db` (2.14; the structure of two Firebird databases, read-only, no script: `--connection <first>`, `--other-connection <second>`, `--skip <kind,...>`, `--json`; same exit codes; docs\wiki\repo-compare-db.md), `reconcile` (1.69; per field x property every value the forms and grids state, with sources, votes, a status and a majority preselect; `--dfm` or `--project-dfms --db <project index>`, `--table <T,...>`, `--property <P,...>`, `--only-status <status,...>`, `--include-agree`, `--absent-votes`, `--json`; `--apply --select <picks file>` writes the picks into DL_FIELDS_INFO and DL_FIELD_PROVENANCE, schema 10; docs\wiki\repo-reconcile.md)) |
| `settings` | per-project settings: `list`, `get`, `set`, `unset` (`--project <.dproj>` / `--db` / `--in`, `--local` = this machine only, `--json`) |
| `lint <path>` | lint a file/dir -- a dir reports the union of `lint <file>` over every scanned .pas/.inc/.dpr, built-in checkers included (`--rule <id>[,<id>...]` runs only those rules, `--disable`, `--fix`, `--output <file>` for the text, `--json` or `--format sarif`; see 4b). The MCP tool `lint` gives the same findings, settings and `dl:ok` markers included. Conditionals are resolved the way the indexer resolves them, so code inside a branch the compiler never sees is NOT reported; `--no-preprocess` lints the raw bytes instead. Add `--db <index>` to enable the store-backed checks and this file's project rules (incl. the ON opt-in `discarded-effect-free-result`; the OFF opt-in project rules need `--rule`) -- without it type resolution and exception ancestry degrade conservatively. `--library-db <lib.sqlite>` overrides the manifest-resolved library index (the cross-store hop that lets a project class reach `TCustomForm`); absent, it resolves as before |
| `lint <f> --db <db> --project-rules` | adds per-file `doc-drift`/`missing-doc`; off by default (per-decl cost can exceed the IDE's 8s budget); `--rule <doc-drift id or missing-doc>` runs that one rule without it (2.3) |
| `lint <snap> --stand-in-for <real>` | lint a temp snapshot of an unsaved buffer as though it were `<real>`: store membership, file id, unit-name check and reported path all use the real path |
| `lint --project P.dproj` | project-level rules (e.g. `unit-not-in-dpr`). Since 2026-09-08 a plain `lint-all --db <db>` ALSO evaluates `unit-not-in-dpr`: it infers the project file from the manifest section that owns the DB, so the canonical run no longer skips the membership check. Passing `--project` explicitly additionally SCOPES the report; inference does not |
| `lint-project --db DB` | index-wide rules (god-class, circular-uses, layering-violation, ...); `--rule help` lists every rule id, here and on `lint`; `--layers <f.json>` is the architecture-layer config `layering-violation` needs (else `drag-lint-layers.json` in the CWD); a file that is missing or describes no layer is a failed rule (stderr, `rule-skipped-error` row, exit 2 without findings), as is the rule asked for by name without a file; otherwise a run without one says nothing |
| `lint-all` | lint everything indexed (`--taint-profile strict|desktop` (2.4) = the taint SOURCE profile, wins over the config's `taint.profile`: desktop trusts the command line, environment, own registry / INI and dialog file names, typed text / network / database sources stay; `--counterpart-db <db>` = the other side's index for sent-not-handled (1.69); `--changed-since <rev>` keeps only the findings on lines changed since a git or hg revision, exit 2 on an unknown revision or no working copy; `--write-baseline <file>` / `--baseline <file>`: a baseline works in every checkout of the project, and `--format sarif` results carry the same fingerprint in `partialFingerprints` (1.72); on a `--db` copy inside a `_D-RAG` folder of a git worktree the shared-unit scope reads the sibling DBs from the same relative place under the worktree root (1.58); only declared projects are asked about a shared unit -- manifest section, same `.groupproj`, `dl:shared` header, `--shared-db`, not a database that only lies in the same folder -- and stderr names each index asked, with its answers "used there", and each that could not be opened (2.8), `--notices-file` in one notice `other-project-indexes` (`used[]`, `left_out[]` with the reason, 2.9); `--shared-db none` (2.9) asks no other project; A copy of a project index lints like the original (1.61): config and `ownRoots` / `excludeRoots` come from the project it was indexed from, and `lint <file> --db` finds its config the same way; a note `N file(s) have no call edges (stale index)` means reindex before trusting effect / caller rules; `--output report.txt` (alias `--report`; default `lint-report-YYYYMMDD.txt` in `<temp>\drag-lint\reports\<db base name>\`, never the source tree or the current directory; `lint-all` on a DB copy resolves the project from the index's recorded program file, and rules it still cannot run are listed in `note: N project rule(s) not run`); with `--json` / `--format sarif` it receives that document instead, a note on stderr; `--quiet`; `--shared-db <db>`, repeatable: other projects' indexes as evidence for a closure-dependent `dl:ok` on a `dl:shared` unit, which is stale or unused only if no given DB produces the finding -- a second `--db` stays the library slot); refuses `--in` with exit 2 (it was silently ignored -- use `lint <file> --db <db>` for one unit); `--rule <id>` reports only that rule and opts an OFF-by-default rule in for the run, exactly as `lint --rule` does (no `--enable` needed; unknown id exits 2; `--rule a,b` takes a comma list: each id is validated and opted in, the report is limited to them, `--disable` still wins), and RUNS only the checkers and the `.scm` query that can emit it (a `review-marker-*` rule still runs everything it is computed from); a `"rule"` key in `.drag-lint.json` is IGNORED by `lint-all` (with a stderr note) and honoured, with a note, only by `lint`; with no `_D-RAG\drag-lint-project.json` the run says which ownRoots it DEFAULTED to (the project folder) and how many files that skipped; `--project <.dproj>` reports only that project's compile closure; `--lint-third-party` reports the vendored roots too instead of naming them as skipped; `--no-stand-down` keeps a timing / measurement run whole (no stand-down channel, never PARTIAL / exit 4); `--no-budget` (1.52: no per-rule time budget for this run -- a rule that would exceed `rule_time_budget_ms` on a file is not skipped, so no `rule-skipped-budget` note; see [rule-time-budget](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/rule-time-budget)) |
| `lint-project --db DB` | index-wide rules (god-class, circular-uses, layering-violation, ...); `--rule help` lists every rule id, here and on `lint`; `--layers <f.json>` is the architecture-layer config `layering-violation` needs (else `drag-lint-layers.json` in the CWD); a file that is missing or describes no layer is a failed rule (stderr, `rule-skipped-error` row, exit 2 without findings), as is the rule asked for by name without a file; otherwise a run without one says nothing; 2.4: stderr gets one `lint-project: <phase>` line per phase (project-rules, interface-reference-cycle, used-unit-not-resolvable, missing-doc, doc-drift, report) -- a large index runs minutes, silence is not a hang; `--quiet` / `--json` suppress them |
| `lint-all` | lint everything indexed (`--own-root <folder>` (repeatable, 2.10) = one more folder of the project's own code; a project with only a `.dpr` and no `.dproj` owns the folder of the `.dpr` and below and the folders of the units the `.dpr` names with a path; what only a search path finds is left out and counted (`--lint-third-party` = all); `--no-tips` (2.10) = no advice line at the end of a text report with more than 1,000 findings; `--counterpart-db <db>` = the other side's index for sent-not-handled (1.69); `--companion-db <db>` (repeatable, 2.10) = the index of the test program or another project with the same units: speculative-generality stays silent for a type with another heir there; `--changed-since <rev>` keeps only the findings on lines changed since a git or hg revision, exit 2 on an unknown revision or no working copy; `--write-baseline <file>` / `--baseline <file>`: a baseline works in every checkout of the project, and `--format sarif` results carry the same fingerprint in `partialFingerprints` (1.72); on a `--db` copy inside a `_D-RAG` folder of a git worktree the shared-unit scope reads the sibling DBs from the same relative place under the worktree root (1.58); only declared projects are asked about a shared unit -- manifest section, same `.groupproj`, `dl:shared` header, `--shared-db`, not a database that only lies in the same folder -- and stderr names each index asked, with its answers "used there", and each that could not be opened (2.8), `--notices-file` in one notice `other-project-indexes` (`used[]`, `left_out[]` with the reason, 2.9); `--shared-db none` (2.9) asks no other project; A copy of a project index lints like the original (1.61): config and `ownRoots` / `excludeRoots` come from the project it was indexed from, and `lint <file> --db` finds its config the same way; a note `N file(s) have no call edges (stale index)` means reindex before trusting effect / caller rules; `--output report.txt` (alias `--report`; default `lint-report-YYYYMMDD.txt` in `<temp>\drag-lint\reports\<db base name>\`, never the source tree or the current directory; `lint-all` on a DB copy resolves the project from the index's recorded program file, and rules it still cannot run are listed in `note: N project rule(s) not run`); with `--json` / `--format sarif` it receives that document instead, a note on stderr; `--quiet`; `--shared-db <db>`, repeatable: other projects' indexes as evidence for a closure-dependent `dl:ok` on a `dl:shared` unit, which is stale or unused only if no given DB produces the finding -- a second `--db` stays the library slot); refuses `--in` with exit 2 (it was silently ignored -- use `lint <file> --db <db>` for one unit); `--rule <id>` reports only that rule and opts an OFF-by-default rule in for the run, exactly as `lint --rule` does (no `--enable` needed; unknown id exits 2; `--rule a,b` takes a comma list: each id is validated and opted in, the report is limited to them, `--disable` still wins), and RUNS only the checkers and the `.scm` query that can emit it (a `review-marker-*` rule still runs everything it is computed from); a `"rule"` key in `.drag-lint.json` is IGNORED by `lint-all` (with a stderr note) and honoured, with a note, only by `lint`; with no `_D-RAG\drag-lint-project.json` the run says which ownRoots it DEFAULTED to (the project folder) and how many files that skipped; `--project <.dproj>` reports only that project's compile closure; `--lint-third-party` reports the vendored roots too instead of naming them as skipped; `--no-stand-down` keeps a timing / measurement run whole (no stand-down channel, never PARTIAL / exit 4); `--no-budget` (1.52: no per-rule time budget for this run -- a rule that would exceed `rule_time_budget_ms` on a file is not skipped, so no `rule-skipped-budget` note; see [rule-time-budget](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/rule-time-budget)); `--notices-file <path>` (2.4: the run's notices as a JSON array, rows with `kind: notice`, written even when empty -- the `--json` array holds findings only, SARIF carries them as `toolExecutionNotifications`, stderr gets one `notices: N` line; a notice never counts toward `--fail-on` or a baseline); `--notices-in-findings` (the 2.3 shape; will be removed in a later release); both on `lint` too; `--no-reindex` (2.4, also on `lint`): do not refresh a stale project index first. **Stale index (2.4):** `lint` and `lint-all` over a PROJECT index whose indexed files changed on disk first run an incremental `index --project` of it (the `--project`, else the project the index was built from; a writable project index only -- a library, folder or read-only index is only reported) and say so on stderr: `drag-lint: notice: stale-index -- N of M indexed file(s) had changed ...; reindexed incrementally before linting ...` (or `NOT reindexed (<why>)`); `--notices-file` holds a `stale-index` notice row (kind notice; never in the `--json` findings array) (`reindexed` true/false, `reason`, `changed`, `checked`, `reindex_ms`) -- a notice, never a finding. `--no-reindex` lints the index as it is (frozen copies, measurements, A/B runs) and keeps the stale note. An up-to-date index is never reindexed. The MCP server and the LSP only report. |
| `lint-all --db <db> --repo <file.dlrepo>` | (2.2) the field repository of the `schema-*` rules for this run; wins over the project's `fieldRepository`; `lint <file> --db <db> --repo <file>` too; an older repository is named once on stderr (`run repo migrate --apply`); `--rule schema-precision-loss` (OFF by default): AsInteger on BIGINT / NUMERIC with decimals, AsFloat on DECFLOAT(34) / NUMERIC(p>15), AsSingle on INTEGER and wider, AsCurrency past 4 decimals -- only where the dataset states its table, never by field name alone |
| `check-init <QName> --db <db>` | is a unit variable / class var / field set before every use? SET / NEVER-SET / MAY-BE-UNSET / UNKNOWN-CALLEE (exit 0 all SET, 1 otherwise, 2 error); `--at <file>:<line>[:<col>]` judges one use (and names the target), `--explain` adds roots + reasons per use, `--max-routines N` caps the work (default 2000), `--max-seconds S` caps the wall clock (default 60, 0 = none; a stopped query is never SET), `--json` for tools; record unknown callees in `_D-RAG\drag-lint-project.json` `checkInit.callees` |
| `rules disable\|enable --rule <id> --scope line\|unit\|project --reason "<text>"` | switch one rule off for a line (`--in <F> --line <N>`: a `dl:ok` marker; refused with exit 1 when the rule reports nothing there), a unit or the project (`rule_overrides`, with reason + date); `--reason` is required |
| `lint-tree` | does an interface edit to a unit reach any dependent? `--unit B.pas --db <db>` fingerprints B's interface; `--write-baseline f.json` captures the OLD side once per edit episode, `--baseline f.json` diffs against it, `--buffer f` reads an unsaved buffer, `--with-rules` also harvests the dependents' lint findings, `--compile` also compiles the dependents in a shadow dir. Exit 0 whether or not anything was found; 2 = could not run. A baseline from a different extractor/schema is REFUSED, not diffed. |
| `exceptions-sync` | materialise the project's derived exception classes into the exceptions unit (`--apply`; dry-run without it; `--json` emits one machine-readable document on stdout with the counts and the classes it would add, prose to stderr). Harvests every bare `raise Exception.Create('literal')` project-wide and declares ONE class per DISTINCT message inside a `drag-lint:auto` managed block. Opt in with an `"exceptions"` block in `drag-lint-lint.json` -- an empty one is enough; key `unit` names the unit (default `uExceptionDefinitions`, **created if absent**) and key `root` the ancestor (default `Exception`). **The same-line `//` comment after each declaration IS the key**, so renaming a generated class is safe and editing its comment makes the next run add a second class for the old message. It is a VERB and not a `--fix` because its input is project-wide and its output is one file |
| `verify-edit (<unit.pas> [--buffer <file>] \| --stdin)` | run it after editing a unit: the compile errors of the unit AND of the units that depend on it, from DelphiLSP; writes nothing. Options `--project`, `--delphi-lsp-config`, `--db`, `--max-dependants` (default 40), `--timeout-ms`, `--delphi-lsp`, `--delphi-lsp-bits`, `--trace`, `--json`. Exit 0 = OK, 1 = errors, 2 = NOT CHECKED (no `.delphilsp.json`, no DelphiLSP, no answer in time), 3 = INCOMPLETE (no error found, but a dependant or the index is missing: read `reasons` and `notChecked`). Only exit 0 means that everything found was checked, and it is still not a build: read `coverage`, which says what was checked and how many `unresolvedMatches` in other units nobody checked (`null` = unknown). `--stdin` keeps one DelphiLSP warm: one `<unit>` or `<unit><TAB><buffer>` per line in, one JSON line per answer out |
| `typefacts --project <x.dproj> --db <db>` | EXPERIMENTAL (2.2). Asks DelphiLSP the static type of the names the index cannot type (project units only; `--sites doubtful` default, `--sites chains` (2.4, opt-in) adds the chains the index typed but could not bind, `--sites rules` adds the positions the typed rules read, `--sites all` for measurement, `--sites-file <list.txt>` (2.3) asks exactly the listed `file:line:col` sites instead), keeps the answers in `<db base>.typefacts.sqlite` beside the index (`--facts <file>`), and asks again only missing or stale sites (`--rebuild` empties it); the next `index` binds call sites from them (lsp edges, `--dl-only` hides them). `--max-sites`, `--budget-s` (default 300; a whole number from 1, else exit 2), `--timeout-ms`, `--in-flight` (1; DelphiLSP 13 drops concurrent hovers). Exit 0 COMPLETE, 2 NOT CHECKED, 3 INCOMPLETE; DelphiLSP 13.2 access-violates while it shuts down, and a crash AFTER every site was answered stays COMPLETE (exit 0) with one stderr `warning` line, while a loss before that is INCOMPLETE. A hover that fails (an error reply such as `Request removed` or `Server not responding`, or a timeout) is asked once more (`retried=`); a site that still fails is an `error` and stderr names it (`file(line,col) name: reason`). A run the budget, `--max-sites` or a lost DelphiLSP cut short lists the sites it did not ask in `<facts base>.unasked.txt` (a `--sites-file` list; JSON `unaskedFile`, also named on stderr); a hover DelphiLSP does not answer within `--timeout-ms` (2.5) is listed there too (JSON `timedOut`), never stored as a fact, so a run with a longer `--timeout-ms` on that list asks it again; a run that leaves none removes it. [Wiki](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/typefacts) |
| `lsp-stats --db <db>` | EXPERIMENTAL (2.2). Deterministic DL-versus-DelphiLSP report from the `typefacts` sidecar (no model, no DelphiLSP start): GAPS (DL bound nothing, DelphiLSP resolved) by site kind -- cast, generic, with, inline-var, chain, intrinsic, other -- with counts and `--examples` file:line (3), CONFLICTS (both answers), and the counts stored per DL version in the index table `lsp_stats_trend` (`--dl-version`, `--no-record`; `--trend` lists them with the change). A site DL stored as a compiler intrinsic or namespace segment counts as agree; `--library-db <db>` (2.3) also agrees a site bound to a library name that library declares where DelphiLSP says. `--json`. Exit 0 report, 2 NOT CHECKED. [Wiki](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lsp-stats) |
| `check-unit <unit.pas>` | in-memory semantic check of one unit (`--project`, `--platform`, `--resolve-uses`; `--shadow <dir>` compiles an unsaved buffer staged there instead of the file on disk). Exit 1 = the compile failed, also when it stopped in ANOTHER unit (1.69): those errors are then listed under their own file and the summary names that unit, the checked unit was not fully checked. Code `DLX0001` (drag-lint's own, not a compiler or lint id; file empty, line 0) = the compiler failed and no error could be read from its output |
| `compile-check <target>` | real compiler diagnostics for a `.dproj`/`.pas`; caches them only into an explicit `--db` or the project's unique manifest section (`--project`, else a project-file target), otherwise reports without caching |
| `refresh-findings --project X [--db D]` | recompile stale units (mtime > `files.last_compiled_unix`) + refresh `compiler_findings` per file; `>=2` stale -> full build, 1 stale -> incremental, `--full` forces full; feeds the IDE compiler overlay (surfaces DCC hints even for clean unchanged units). the new findings replace the old ones in one piece, so a run that is stopped leaves the old ones, and after a failed compile units without a new message keep theirs (2.20); `--json` emits `mode` (full\|incremental\|noop) + counts; exit 1 if an Error survived, 2 = usage / no db. **Point `--db` at the project's OWN index, not a shared/library index** -- a full build clears + re-stamps `compiler_findings` for every indexed `.pas`/`.dpr`/`.dpk` file, so a shared index would lose findings for files outside this project |
| `check-ast <file>` | syntax check without the compiler (`(line,col): error syntax-error`); `--rule <id>` narrows the report |
| `todos [path]` | scan TODO/FIXME/HACK/XXX/REVIEW/NOTE |

**Index / DB management**
| Verb | What it does |
|------|--------------|
| `index <path>` | build/refresh an index; `--project <.dpr/.dproj>` = project (compile-closure) scan parsed against the project's ACTIVE build config (`--build-config <name>` overrides; see `index --all`); a `.dpr` / `.dpk` without a `.dproj` takes search folders, include folders, defines and unit aliases from its `.cfg`, then its `.dof` (2.12: line `Project options:`, `WARN: search folder does not exist:`; listed units without a file follow the `Done` line), a folder = library scan. A POSITIONAL `.dpr`/`.dproj` refreshes ONLY that one file (no project defines, into the project's own DB) -- not a closure scan. **One file into an indexed DB (1.53.1)** is parsed with the platform, config, defines and include / used-unit context the DB was built with, and never stamps the whole DB; exit 2 (`refusing to index one file into the project index`, nothing parsed) when that build cannot be reproduced: no index run ever completed the DB, its project file is not on disk, the defines changed since, or `--platform` names another build -- run `index --project`. `--recompile` (default) / `--rebuild`; also `--project` (a `.dproj`, `.dpr` or `.dpk`; a POSITIONAL project file beats the `project` key of `.drag-lint.json`, an explicit `--project` beats both), `--watch`, `--deep`, `--dir <path>` (= the positional path), `--use-ignore` (the default, accepted for old scripts). **Exit 1 when any file failed to store** (stderr `ERROR` line names it; the file keeps its old rows) and, for `index --all`, when any section failed. `--scan-libraries-win` (alias `--scan-libraries`) indexes the IDE's registered Win32+Win64 Library+Browsing paths, `--scan-libraries-all` every platform. After the walk every run resolves in this order: `uses-targets`, `ancestry`, **`facts-inherited`** (v23 -- inherited fields into `symbol_facts.reads_fields`/`writes_fields`; runs only when the run parsed files, so a no-change run does nothing here), `helpers`, **`prop-types`** (2026-10-29: stores the declared type of every bare re-published property -- `published property Text;` -- on its own row as `: <type>`, taken from the nearest ancestor that declares it, so hover / the read-only LSP / library DBs need no runtime climb; a run that parsed files re-checks the bare rows of those files plus the same-named rows of the properties they declare, so editing an ancestor's type updates unchanged units; skipped on a no-change run once the index carries the `prop_types_filled` marker, so an older index is filled by its next plain run; never stores an unresolved type), `calls` (skipped when no file changed and the edges already hold), **`purity`** (purity v2: the interprocedural `Effect-free (proven)` verdict into `symbol_facts.effect_free` / `effect_summary` / `effect_witness`; runs whenever `calls` ran or any routine lacks a verdict). One run per database: a run holds `<db>.indexing.lock` until it exits, and a second `index` on the same database exits 2 at once (readers and `--dry-run` never take it) | **Library-first resolve (`libraryResolve` sections):** before the walk the run probes the section's platform library (platform = `--platform`, else the project DB's `plat=` stamp, else the .dproj `<Platform>`, else the manifest default) and prints `library: <path> (<platform>) READY ...` or `NOT READY -- <why>` (rebuilding, stale extractor, schema old, never completed, incomplete = an index run of the library did not finish, missing). Not ready = the run CONTINUES against the project only and says it is pending (`library: PENDING ...`); `--wait-library <min>` polls every 30 s first (a whole number from 0, else exit 3); `--require-library` makes it ERROR, exit 2. `index --all --dry-run` lists `library: <path> (<platform>, <state>)` per opted-in section. Probe API: `DRagLint.CLI.LibraryReady` (`ProbeLibraryReadiness`, `TLibraryGate`). `--library-db` with a path that is no file (a folder, a missing file) is refused, exit 2, nothing written (1.69.1); `none` = no library; every other verb refuses a folder there too.
| any `index` run | mode and sweep: `--force-reparse` re-parses every walked file even when path+mtime+sha are unchanged -- once per DB after an engine upgrade that extracts something new; `--no-prune` is the one "delete nothing" switch (a dry look: both sweeps are computed and reported, nothing deleted), `--prune` forces the sweep for a single-FILE walk. Walk scoping: `--exclude <glob>` / `--exclude-under <dir>` / `--include-only <glob>` (all repeatable; since 1.69 `--exclude` and the manifest `exclude` also keep the `.md` / `.sql` / `.ini` / `.json` / `.pdf` beside the project file out of `index --project`, and `.ini` / `.json` / `.pdf` values that may be secrets are stored as `<masked>`), `--max-file-kb N` skips any file larger than N KB (default 2048; 1.66: each skip is a stderr `warning:`, the `Done.` line counts it, and `outline` / `query` / `find-callers` say a unit was skipped for size; 2.7: a `.dfm` / `.fmx` counts without its picture data), a binary `.dfm` / `.fmx` has the same rows as its text form (2.7: event bindings, components, properties; the file has no lines, so every place is the line and column of the text the IDE shows after View as Text; a damaged file is named as `binary DFM ... cannot be read` and has no rows), `--no-use-ignore` opts out of the `.gitignore` / `.hgignore` pattern files honoured by default (a folder holding a `.scanignore` marker file is always pruned), `--no-sql-ms` indexes EVERY `.sql` file rather than only the `MS*.sql` migration scripts, `--deep` vs `--shallow` (usage refs on / off; a folder or project walk is deep by default, `--scan-libraries` and library sections shallow). Under `--project`, `--exclude-under` never drops a compile-closure unit: a project's members are its listed units plus every non-library unit reached through `uses`, so a closure unit under the root is kept and named in a NOTE. Since 2.4 a folder walk with `--exclude-under` keeps the rows already indexed under that root (it prunes the walk, it does not evict the tree; an `--exclude` glob still evicts what it now matches), and the root matches in `/` and relative form; an explicit `--deep` / `--shallow` re-parses a unit whose stored parse has the other depth (`Depth: re-parsed N file(s)`), while a run that names no depth, or the same one, keeps the up-to-date skip. |
| any `index` run | extraction workers (2.1): `--workers N` (or `DRAGLINT_INDEX_WORKERS`, default 1, capped to logical processors - 2, in the 32-bit engine to 8, and to what the free memory carries; a value that is no number from 1 is refused, 2.20) parses and extracts on N threads while one writer stores in walk order -- rows identical to one thread; it shortens the reading only, the resolve pass after it is one thread (since 2.11 about as fast as with one worker, before slower); above 1 the engine runs on the Windows process heap with a stock of small blocks per thread; `DRAGLINT_PROFILE=1` prints `INDEX WORKERS: N, memory manager: ...` |
| `index ... --stall-exit-min <min>` | A long stage prints `NO PROGRESS` after 15 minutes with a standing counter and `LOW MEMORY` under 512 MB free; both only print. With this flag, a counter that stands still for `<min>` minutes (a quarter of that when RAM is critical) ends the run with exit 8 (exit 9 when RAM is critical) and a `STALLED` line; a moving counter is never stopped, however slow. The open transaction rolls back. Set it above the longest counter-less step (use 60 on a library index). 0 = no exit; anything but a whole number is refused, exit 3. |
| `warm-rule-cache --db <project.sqlite>` | fill the `lint <file>` rule cache for a project index now, in this process (`--library-db` as for `index`; `--detached` is the form an index run starts, with every line of output sent to NUL). A project `index` run (and each project section of `index --all`, `--jobs N` included) runs the same warm before it returns; `--rule-cache-warm background` starts it in a DETACHED process instead and returns at once (that process keeps the index open until it ends), `off` skips it, and `DRAGLINT_RULE_CACHE_WARM=<mode>` sets the default. Until a warm finishes, the next `lint <file>` fills the cache itself |
| any verb that opens a DB | `--size-guard-mb N` / `--force32` (`index`, `query`, `lsp`, `serve`): the 32-bit engine warns on stderr about a database larger than the guard (1500 MB), because it can run out of memory; the first moves the threshold, the second makes the 64-bit engine warn too. A 32-bit process can have 4 GB of addresses (2.16; 2 GB before). A command of either engine that runs out of memory prints `FATAL: out of memory` on stderr and ends with 3, never with 0 or 1 (2.16; not `lsp` and `serve`): what it wrote to stdout is not the whole answer |
| `index <path> --resolve-only` | re-derive call edges / ancestry / helper targets and purity verdicts from the STORED parses, skipping the walk. Use when `schema_meta.resolver_fingerprint` shows the edges predate the current resolver -- minutes, against the hours a re-parse costs, because no parse became wrong. It writes edges INSIDE that one index only: **no cross-store `call_edges` row is ever written**. A library-bound call is recorded by qualified NAME on `refs.external_target`, and only when a library store is open for the run: `--library-db <lib.sqlite>`, or the manifest section key `"libraryResolve": true` (default false -- the 2026-10-25 no-attach ruling: nothing opens a library nobody named). `refs.receiver_type_text` (the receiver's declared type, leaf-normalised; empty = bare or untypable) is written either way and drives the `Called from:` type filter and `find-callees`. **The walk is skipped, so nothing checks that the sources still match:** a file edited since its parse is withheld, and with the whole-DB clear it ends with NO call edges or member accesses until a plain `index` re-parses it (YADF, 3 edited files: 1810 -> 760 edges; the plain run restores them). A plain `index` after a resolver change re-derives every edge too and has no such gap; prefer it unless the walk itself is the cost. **It walks nothing, so it never marks a re-parse finished:** after a fingerprint change or a killed `--rebuild`, `indexer_fingerprint` and `rebuild_in_progress` stay as they are, and the run names the file count a plain `index` still owes (it re-parses those, good parses kept). A run killed in its calls pass, every file already current, IS promoted |
| named library | `"libraryResolve": "<section name or path>"` names the library index of a section (e.g. a Delphi 5 library); an unknown name is an error with the section names. A listed unit that the library of the run holds is not reported missing by `index`; one with 0 symbols reads "found in the library, but nothing could be read from it". |
| library-first marker (index, info, context) | A libraryResolve section resolved WITHOUT a ready platform library stores schema_meta.library_resolve_state = JSON {state: pending\|bound, platform, library, reason, since_unix, ...}; bound = resolved against the library. A pending DB answers library-bound callers/callees INCOMPLETELY: context prints one NOTE on stderr with the exact remedy, JSON envelopes carry index_notes[] (kind: library-pending, 
emedy), and info --json --db D gives the verdict library-resolve-owed plus library_resolve {state, reason, since_unix, library_state}. Remedy: index --project P --resolve-only once the library is ready. --wait-library <min> (poll 30 s) and --require-library (error, exit 2) on index pick the behaviour when it is not ready; the default continues and marks pending. Readers never write the marker. Page: wiki library-first-resolve |
| `index --all` | build every DB in the manifest (`--only`, `--platform`, `--jobs`, `--dry-run`, `--build-config <name>`). A PROJECT section is parsed against the project's ACTIVE build config (the `.dproj` `Config` marker, else `delphilsp.json` `-D` defines; `--build-config` overrides) and its fingerprint carries `;cfg=<config>;defs=<8hex>` (`cfg=<json>` when the define set came from `delphilsp.json`), so a config switch or define edit re-parses that DB; library / folder sections are unchanged |
| `index --all --fresh` | rebuild every platform library FROM SCRATCH (1.68): one child engine per platform, in parallel (`--sequential`, `--platform <p>`; fewer at once when free RAM is short of ~3 GB per child), each into `<db>.fresh` beside the live DB, swapped in only on success (old kept as `<db>.before-fresh`, `--no-keep` deletes it); a failed or killed child leaves the live DB untouched and a re-run resumes the `.fresh` file. Refuses (exit 2) a held DB -- `ide-release` then `stop-now --db <db>` -- or too little disk; `--dry-run` prints the plan and writes nothing; `--progress-sec <n>`; exit 1 when any platform failed. `--fresh-into <file>` is the child's flag |
| `register-project` | add a NEW project to the manifest as its own section, so `index --all` and the IDE's reindex can see it. Dry-run by default; `--apply` writes. A manifest with settings only, or an empty one, gets its first section; one that is not valid JSON is refused and left as it is. The file written is the one the engine takes its projects from: the nearest `.drag-lint.json` with an `indexes` block, else the manifest; when there is none, `%APPDATA%\drag-lint\drag-lint.json` is created. A `drag-lint.json` beside another copy of the engine (an older version unpacked next to it) is named and left alone. Exit 0 registered or already registered, 1 refused (no project file, two owners, no manifest), 2 a manifest that cannot be parsed, with `--json` too. |
| `resolve-dbs` | print the consumer DB list a query/lsp/serve would use (`--platform`), or resolve the single DB covering one target (`--project <x.dproj>`, `--in <x.pas>`) |
| `reconcile-project <folder> --unused-files` | (2.13) the .pas files that no `.dproj`, `.dpr` or `.dpk` of the folder compiles, with a fixed `reason`: `nobody`, `copy`, `commented-out`, `only-by-unused`. Apart: `only_included` (`{$I x.pas}`), `other_projects` (with `--project <App.dproj>`, or an index of a project outside the folder with `--db`, read only), `not_clear` (named by a project, but its search path does not lead there). Needs no index, never writes; `--apply` is refused. A project outside the folder is not seen: do not delete on this report alone |
| `reconcile-project <App.dproj>` | sync project member list; flag stale used units (`--apply`). Since 2.12 NOT FOUND (`unitsNotFound` in --json: `unit`, `file`) lists the units the program names and that have no file. A STALE unit names its cause (built-in pattern, date stamp or indexes.exclude glob; `reason` per stale item in --json) and a package .dproj (MainSource .dpk) reconciles (1.66). MISSING lists every used unit that is neither listed nor in the library (registry library path, or a folder in the manifest library section's `include`); each item carries `owner` (project / third-party, by the project's own roots), `suggestedFix` (project / library; `none` with `owner` include for a `{$I}` file, reported but never a fix target) and `folder`. A listed unit under a library root is not an EXTRA: the closure leaves library files out by design. `--apply --to library` writes the selected units' folders into that `include` (`<cfg>.bak` first; `--config` names the manifest, else the exe-dir `drag-lint.json`) instead of editing the project; the text report prints both fix commands pre-narrowed with `--only`. `--only <unit,...>` restricts MISSING -- and therefore what `--apply` writes -- to a reviewed selection, so a dry run with `--only` is an exact preview of the apply. EXTRA and STALE stay unfiltered: they are advisory, and `--apply` never touches them. Unmatched `--only` names appear in the `--json` document as `unmatched` AND on stderr; stdout stays pure JSON. `--json` carries `applied` -- the OUTCOME of `--apply`, always present and `false` on a dry run or when there was nothing to write, so exit 0 no longer covers both cases -- plus `backups` (the `.bak` paths taken) and `edited` (the project files that actually changed), present only with `--apply`. Those two are separate on purpose: a backup is taken before the edit is attempted and both editors are idempotent, so offer a revert on `backups` and report "N units added" from `edited`. `refused` (present only when `--apply` actually refused something) names closure entries that were REPORTED as MISSING but deliberately not written -- today the `{$I}` includes, which the closure carries alongside `.pas` and which would otherwise have been spliced in as `uses ..., QDefs;`. They stay in the report and are refused by the write, so a caller diffing `missing` against `edited` can explain the difference |
| `library-drift` | registry roots missing from the library index (exit 2 = drift; roots the section `exclude` prunes are listed as `excludedRoots`, not counted) |
| `workspace index\|status\|add` | multi-project workspace operations |
| `forms-csv --project P --db DB` | tester CSV, one row per form -- menu/ribbon/tab path from the main form, control, handler, opening routine, modal, before-you-start preconditions for every hop, confidence (algorithm v9: menu items added in code under a `.dfm` menu item, and DevExpress bar items linked in code into a `.dfm` bar / popup / sub-item, are part of the path; a `?` modal always says why in Notes; popup forms are declared under `popupForms` in `<project>\_D-RAG\drag-lint-project.json`; `--output <f.csv>`; `--root <TfrmMAIN>` names the form navigation starts from; 1.69: the last three columns are Launch proof PROVED / UNPROVED, Proved launch path and Unproved reason; `--unproved <f.csv>` writes the UNPROVED list) |
| `menu-tree --project P --db DB` | the menu tree a program builds in code, read statically (helpers recognised by body, wrappers, callbacks, const-array / case captions; external roots for DFM items given code-added children); `--format text\|json\|paths` (`menu-tree/1` JSON; paths = `path<TAB>handler<TAB>file:line<TAB>confidence`), `--root <QName>` = one builder, `--with-dfm` = the `.dfm` menus (DevExpress bars / ribbon / backstage / bar popups, VCL menus) as roots with the code-added links grafted in (`## dfm <Form.component>` in paths; root `ident` / `identPath` / `form` in JSON), `--output <f>`; exit 3 = stale index (a `.dfm` too, with `--with-dfm`) (reindex), 2 = usage/setup `<verb> --help` prints this verb's own help. |
| `menu-drift --project P --db DB --registry features` | the code-built menu tree vs the registry's `ide-menu` paths (and an application's `app-menu` surfaces with a `form`, keyed by form + path, which imply `--with-dfm`; `--registry` defaults to `<project>\_D-RAG\menu-registry`): `MISSING` (with a `renamed?` hint) / `MOVED` (`now at`) / `UNREGISTERED` (with a skeleton surface) / `NOTE`, then `menu-drift: missing=N unregistered=N moved=N notes=N`; `--with-dfm`, `--format text\|json` (`menu-drift/1`), `--output <f>`; exit 0 no drift, 1 drift, 2 usage/setup, 3 stale index `<verb> --help` prints this verb's own help. |
| `import-log <logfile>` | ingest a dcc/msbuild log into the index |
| `export enums\|obsidian` | export enums (firebird-sql/csv/json/delphi-const; `--output <file>` writes it to a file) or an Obsidian vault (`export obsidian --db D --output-dir <dir>`; `--open` launches the vault when done) |
| `migrate-dbs` | move project indexes into each project's own `_D-RAG` folder, the one-DB-per-project layout. Dry-run by default; `--apply` performs the moves (`--config <drag-lint.json>`) |
| `top` / `schema` / `sql` / `diff` | (also above) index introspection |
| `diff --db <old> --db <new> --meaning` | after a merge or a refactoring: the calls whose text is the same but that now lead to another declaration (new name nearer, new overload, unit added, other uses order); exit 1 = at least one |

**Servers**
| Verb | What it does |
|------|--------------|
| `serve --db DB` | MCP stdio server (JSON-RPC 2.0) -- see section 3. Opens every `--db` given (repeatable); with none, the project's index plus every library section of the platform (1.51) |
| `mcp-config (--claude-code\|--vscode\|--cursor\|--all)` | registers `serve` with an MCP client by editing its user config: `--claude-code` -> `"mcpServers"` in `~\.claude.json` (`CLAUDE_CONFIG_DIR` wins unless `--home-dir` is given), `--vscode` -> `"servers"` in `%APPDATA%\Code\User\mcp.json`, `--cursor` -> `"mcpServers"` in `~\.cursor\mcp.json`, `--all` all three (a client that is not installed is `skipped`). Entry `{"type":"stdio","command":"<engine>","args":["serve"(,"--db","<index>")]}` (+ `"env":{}` for Claude Code). Merged (only that entry changes), backed up (`<file>.bak-<stamp>`), idempotent (`unchanged` writes nothing); user keys on our entry survive an update; `env` / `headers` values print `***` (a not-ours entry prints only `(not ours)`). Refuses (exit 1) an entry by that name running something other than `drag-lint.exe`, a file with comments/trailing commas (prints the entry to paste), invalid JSON. `--remove`, `--dry-run`, `--name <n>`, `--db <index>` (must exist; exit 2), `--engine <exe>`, `--config-path <file>` (one target), `--json` (array of `{Target,Path,Action,Backup,Before,After,Error,ExitCode}`), `--home-dir` / `--appdata-dir` (tests). Never runs a child process. Replaces `charts\src\Set-DragLintMcpConfig.ps1` |
| `init --project <file.dproj> [--dry-run]` | one command from a project to a wired client: runs `register-project --apply`, `index --project`, `resolve-dbs --project`, then `mcp-config --all --db <that index>` (child processes of this exe; a client that is not installed is skipped; each step echoed as `step n/4`; a failing step stops the run with its exit code). `--dry-run` prints the four commands and runs none. `--home-dir` / `--appdata-dir` are passed to `mcp-config` (tests) |
| `protocol register\|unregister\|status` | the per-user `draglint://` click-to-source registration (`HKCU\Software\Classes\draglint`, never HKLM). `register [--handler <drag-lint-open.exe>] [--dry-run] [--force]` points it at `drag-lint-open.exe` (default: beside `drag-lint.exe`; a missing handler exits 2; a `*-wt\` path or a FOREIGN registration is refused with exit 1 unless `--force`; the legacy PowerShell registration is replaced silently). `unregister [--dry-run] [--force]` removes ours or the legacy one (foreign needs `--force`). `status [--json]` prints `ours\|legacy-powershell\|foreign\|none` and the command; exit 0 only when `ours`; `--json` is `{"schema":"protocol/1","registered","class","command","handler"}`. No sub-verb: usage on stderr, exit 2. Replaces `charts\src\Register-DragLintProtocol.ps1` |
| `lsp --db DB` | LSP stdio server. Beyond the standard methods it answers `draglint/hoverBundle` -- hover markdown + the `hover --format json` model + caller rows for one position (at most 200 of each kind, the calls of the hovered symbol first; when rows were left out, `callersCut` is true and `resolvedCallersTotal` / `nameCallersTotal` give the full number), in a single reply (what the RAD Studio plugin uses instead of spawning the exe three times per tooltip); `draglint/callerCounts` -- every routine's caller count for one file in one reply (as `query find-callers --qname` counts; with `count` 0 also `possible` = calls by that name that are bound to no routine, and `events` = form events; the reply is kept until the index changes, and `$/cancelRequest` or closing the file ends a count that still runs: error -32800); and `draglint/usages` (params `name`, optional `width`/`depth`) -- **the exact payload `usages --format json` prints**, built from the already-open stores, replacing a process spawn measured at 1,678 ms per Find Usages; and `draglint/callView` (params `file` plus `line` + `character`, 0-based, or `name`, or `db` + `id` + `name` of an earlier row) -- the symbol there, who calls it and what it calls, for a view that follows the cursor; `state` is `found`, `ambiguous` (`candidates`), `none`, `not-indexed` or `no-index`, `olderIndex` = built by an older drag-lint; `callViewLevel` (+ `direction`) gives one more level, `callViewUses` every use, `callViewReach` the form events and tests that lead to it and the number of files changed since the index; and `draglint/ping` -- {pong, version, stores}; capability `draglint.ping`; the feature registry's liveness probe; and `textDocument/prepareRename` + `textDocument/rename` -- the `rename --kind symbol` edit set as a WorkspaceEdit the editor applies (the server writes no file), refusing a reserved word, a sibling collision, a use inside an indexed `.inc`, a non-identifier or a token the index no longer places with error -32803. `--parent-pid <n>` makes the server exit when that process dies (the IDE plugin passes its own pid, so a killed IDE never leaves an orphaned engine); `--stdio` and `--clientProcessId <n>` are accepted and IGNORED -- editor clients send them, and stdio is the only transport `draglint/callViewBorder` (2.8) gives both sides of a command between two programs; `draglint/callView` has `border` when that question has an answer. |
| (all lsp, lint, lint-all) | each file is preprocessed with its OWN project's active-build defines: explicit `--project`, else the project owning the file through `--db` membership, else the single `.dproj` in its folder; the `.dproj` Config marker first, then `<base>.delphilsp.json`; an explicit `--project` now means that project's ACTIVE build (`.dproj` markers), no longer Release; `pp-profile --in <file.pas>` prints the answer. |
| `lsp --no-exception-facts` | The exception fact in the editor is ON by default (1.47, owner ruling): hover on a routine adds `Raises: EFoo (bound), EBar (spelled)` (markdown and `draglint/hoverBundle` model facts, so the IDE popup shows it), and `textDocument/codeLens` adds `raises N types, handles M types` on the routine header. Both read `DRagLint.Query.ExceptionFacts`, the reader `exception-facts` uses. This flag switches both off (hover byte-identical to 1.46). See docs\wiki\editor-exception-facts.md. |
| `lsp --full-rules` | OFF by default for the bare server; the VS Code extension passes it unless `dragLint.fullRules` is `false`. Publishes the FULL built-in rule set on every didOpen/didSave (`lint <file> --json` run out-of-process, 8 s budget) instead of the subset, which is shown at once and replaced when the full set is there (2.10); after a save the last full findings stay, at their lines in the new text, until the new set is there (2.15); per-save ms + finding count on stderr (`drag-lint lsp: full-rules <file> <ms> ms <n> findings`). Falls back to the subset on timeout/failure. A platform-library unit (covered by a `library-*.sqlite`, e.g. an RTL file) runs neither the project, the flow nor the type-aware rules -- `lint` of one does the same -- and its full-rules child gets 16 s instead of 8 s; the IDE plugin's live lint uses the same budget (one shared constant, `DRagLint.Core.LintBudget`). |
| `lsp --proxy [--delphi-lsp PATH] [--delphi-lsp-bits 32\|64] [--trace FILE] [--no-project-settings] [--merge-diagnostics] [--merge-completion] [--merge-hover] [--merge-definition] [--merge-navigation] [--merge-budget-ms N]` | LSP relay: spawns RAD Studio's `bin64\DelphiLSP.exe` (`--delphi-lsp-bits 32`: `bin\DelphiLSP.exe`; `--delphi-lsp PATH` wins over it) and forwards the protocol, so registering drag-lint as the IDE's Code Insight server keeps the compiler front end. DelphiLSP's replies are relayed unchanged by default. While the client sends no project settings (RAD Studio sends a registered server none), the proxy writes DelphiLSP a `workspace/didChangeConfiguration` with the `settings` of the `<Project>.delphilsp.json` that lists the open file -- before the first file, on a project change, when the file or the `.dproj` changed on disk; where the file is missing, unusable or older than the `.dproj`, the settings are made from the `.dproj` in memory (2.16: `msbuild` is asked for the compiler line, about 1 s, nothing is compiled or written; Win32 / Win64; not for a project with build steps of its own); a client message with `dccOptions` / `settingsFile` ends that for the session; no settings possible = plain relay with one `NOTE` line (stderr and trace) and one `window/showMessage` warning with the reason; traced `P>S`; `--no-project-settings` switches it off. `--merge-diagnostics` appends drag-lint's lint/syntax/clone findings (`source: "drag-lint"`) to DelphiLSP's OWN `textDocument/publishDiagnostics` frame (one notification per URI -- a separate one would erase the compiler's set); fail-open: a URI with a `didChange` since its last `didSave`/`didOpen`, a clean file, an unparseable frame (one stderr line naming the merge) or a lint over `--merge-budget-ms N` (default 300; 0 = never wait; first overrun reported once on stderr) forwards the original bytes. No index is opened for diagnostics (findings are per-file lint). `--merge-completion` records each `textDocument/completion` request by id, computes drag-lint's items at once on the merge worker (index = `--db`, else resolved like plain `lsp`, lazily on first use; the `didOpen`/`didChange` buffer text is tapped so completion sees unsaved edits), and appends them to DelphiLSP's reply when their (label, kind) is absent -- theirs first; a `CompletionList`, a bare array or `null` all handled. Fail-open: no drag-lint items, an error reply, drag-lint not done within `--merge-budget-ms` of the request (reported once), or no index (one stderr line, completion merging off for the session) forwards the reply byte-identical. `--merge-hover` records each `textDocument/hover` request on the same id table; when DelphiLSP's reply arrives, its declaration link (`file#line`) picks the index symbol (name under the cursor, declared or implemented at that line) and drag-lint's hover markdown for it is computed on the worker, without the summary, parameter, return, remark and caller lines DelphiLSP already shows; no link, no match or more than one match appends nothing, and the budget counts from the reply: DelphiLSP's contents (a `MarkupContent`, or a `MarkedString` string / `{language, value}` / array, normalised to markdown first) + LF LF `---` LF LF + drag-lint's; DelphiLSP `null` -> drag-lint's hover alone; no drag-lint hover, an error reply or over budget forwards the reply (or its `null`) byte-identical. `--merge-navigation` adds `typeHierarchyProvider`, `callHierarchyProvider`, `typeDefinitionProvider`, `documentHighlightProvider` and `foldingRangeProvider` (true) to DelphiLSP's `initialize` result, each only when absent, `false` or `null`, and ANSWERS the requests of every one it added with the plain server's registered feature (`TLSPServer.ComputeFeatureResult`) -- never forwarded, exactly one reply, `[]` when no index opens; a provider DelphiLSP advertises stays its own. `--merge-definition` records each `textDocument/definition` on the same table: a DelphiLSP result of `null` or `[]` is replaced by drag-lint's Location[] (`TLSPServer.ComputeDefinition`, computed on the worker), a non-empty one is forwarded untouched (theirs wins, no wait), drag-lint empty or over budget forwards byte-identical. It also adds `referencesProvider` / `workspaceSymbolProvider` (true) to DelphiLSP's `initialize` result when absent, `false` or `null` (an options object counts as advertised; both advertised -> byte-identical), and then ANSWERS `textDocument/references` (includeDeclaration honoured) and `workspace/symbol` in the proxy -- never forwarded, exactly one reply, `[]` when no index opens; a provider DelphiLSP advertised itself leaves that request to DelphiLSP. Proxy-answered frames are traced `C>P` / `P>C`. `--trace` appends every relayed message to FILE tagged `C>S` / `S>C` -- off by default, and records the bytes actually forwarded (the rewritten frame after a merge). `--typefacts-on-save` (2.2 LSPS8) refreshes the typefacts sidecar for a saved project unit from the proxied DelphiLSP, within `--typefacts-budget-ms` per save. |
| `drag-lint-switch --vscode --status\|--on\|--off` | (separate RTL-only exe) toggle `servers["delphi-lsp"]` in `<workspace>\.vscode\mcp.json`. `--off` backs the whole file up as `mcp.json.draglint-<yyyymmdd-hhmmss>.bak` and removes only that entry; `--on` restores it from the newest backup (or `--template <file>`). Exit 0 done, 1 already in that state, 2 VS Code running (file untouched), 3 failure. JSONC (comments) in mcp.json -> exit 3, file untouched; the rewrite is JSON-equal, not byte-equal (original kept in the `.bak`) |
| `drag-lint-switch --delphi --status\|--on\|--off [--exe <drag-lint.exe>] [--params "lsp --proxy ..."] [--profile <name>]` | (the same exe) RAD Studio's language server for Pascal. `--on` registers drag-lint (`LSP\UserDefined\drag-lint`) AND selects it (`Insight Manager` of `Borland.EditOptions.Pascal`); `--off` writes a `.reg` backup, restores the previous value exactly and unregisters; `--status` says `active for Pascal: YES` or `no` with the reason. Off by default. Exit 0 done, 1 already in that state, 2 RAD Studio running, 3 failure. While on, `--on` with another executable or command line changes the registration (2.13; the one not given stays). RAD Studio writes `<Project>.delphilsp.json` only while its own server is selected; since 2.16 the proxy makes the settings from the `.dproj` where that file is missing or old |

### 2a-i. VCL vs FMX: a bare name that two frameworks both declare

`TEdit`, `TButton`, `TLabel` and ~32 further names are declared **twice** in a
library index -- once under `Vcl.*`, once under `FMX.*` -- and nothing in either
row tells them apart. Alphabetical order used to hand every caller the FMX one.

`query --name` now puts the framework **the run's own project actually uses**
first, derived from that project's `uses` clauses. There is no `--framework`
flag and no built-in VCL-over-FMX default: the preference is evidence or it is
absent.

A run names its project in one of three ways, each *unique or nothing* -- a
guessed project would reorder on an unrelated project's evidence:

| how | example |
|---|---|
| `--project <x.dproj>` | `query --name TEdit --project C:\Projects\MyTool\MyTool.dproj` |
| `--in <file.pas>` | resolves to the one index containing that file |
| one non-library `--db` | `query --name TEdit --db library-Win64-D13.sqlite --db C:\Projects\MyTool\_D-RAG\MyTool.sqlite` |

**With no project context the tie is reported exactly as before** -- and it is
still reported *with* one: this **reorders, never filters**, so both rows come
back and a consumer that wants to say "2 classes carry that name" still can.
A project that writes both frameworks equally expresses no preference.

Asking a **library** index alone can never resolve the tie, and that is not a
gap: the library legitimately carries both frameworks because the IDE Library
Path does. The project index cannot resolve it either -- it holds neither
`TEdit`. The answer only exists when you put the two together.

### 2b. Advanced / diagnostic verbs

These exist for debugging drag-lint itself or one-off resolver introspection.
An AI rarely needs them; listed so the set is complete, not silently omitted:
`contrast-selftest`, `selftest`, `bench-context`, `dump-refs`,
`dump-call-edges`, `ambiguous-calls`, `purge-locals`, `preprocess-file`,
`pp-profile`, `dump-pp-lex`, `dump-pp-eval`, `fb-snapshot`, `link-orm`,
`ghost-check`, `ghost-recover`.

Flags on the ones you might actually reach for: `preprocess-file --in F`
takes `--define SYM` and `--numeric K=V` (repeatable) to set the define
profile, `--include-mode off|defines-only` (how `{$I}` includes are handled,
default `off`), `--no-near-search` (resolve includes strictly beside the
source), `--tolerances` (opt into the dcc-tolerance `;` replacement pass) and `--include-sites` (print one TSV line per active include instead of the source: depth, line, col, bytes, MD5, path);
`pp-profile [--dproj P] [--platform win32|win64] [--config Release|Debug]`
prints the resolved define profile (platform built-ins plus the `DCC_Define` of
the `.dproj`'s `Base`, `Base_<Platform>`, `Cfg_N` and `Cfg_N_<Platform>` groups;
the two platform groups were skipped before extractor 1.18.0-alpha, so an older
index could parse the wrong branch of a per-platform `{$IFDEF}` and drop units
from a project closure). Not a diagnostic but a real question -- **"what does
this project's BUILD do?"** -- is `project-facts --dproj P [--platform
win32|win64] [--config Release|Debug] [--db <projectDb>] [--json]`: the defines
that are ON and which group / option set / built-in sets each, every `<Import>`,
the output paths and runtime packages, and a notice when EurekaLog or madExcept
is compiled in without its build step imported (an msbuild exe then dies at
start-up); `--db` adds the units whose uses name that tool. Reach for it before
grepping a `.dproj`. `fb-snapshot --connection "..." --db
<sql.sqlite>` snapshots a live Firebird schema; `ghost-check <dproj>` compiles
an UNSAVED buffer from a shadow dir -- `--unit <real.pas> --buffer <buf>` for
one unit or `--overlays <manifest>` for several, and `--in-place` restores the
old overwrite-then-restore behaviour, which can lose live edits if the IDE
reloads inside that window; `bench-context [--n N]` times N context bundles.

---

### 2c. Registered verbs (generated from the feature registry)

The table between the markers is written by `featuregen build` from
`features\entries\*.json` (entries whose `audience` is `agent` or `both` and that
have a `cli` surface). Do not edit it by hand; edit the entry and regenerate.

<!-- dl:registry:begin agent-verbs -->
| Verb | Feature | Summary | Requires |
|---|---|---|---|
| `ai-credential` | [AI chart description](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ai-chart-description) | An opt-in, labelled AI-written paragraph beside a chart, written from its facts.json only, through one OpenAI-compatible endpoint |  |
| `allow` | [allow](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/allow) | Records a dl:ok review of one finding, so it stops being reported without being fixed |  |
| `allow` | [Allow this message](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Allow-this-message) | Records a dl:ok review of one finding, so it stops being reported without being fixed |  |
| `ambiguous-calls` | [ambiguous-calls](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ambiguous-calls) | Resolver-coverage diagnostic that reports call sites the engine could not pin to exactly one target -- unresolved or ambiguous calls | index |
| `arch-diagram` | [arch-diagram](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/arch-diagram) | Draws one self-contained HTML layer diagram of a project's units by folder, with the layers measured from the uses clauses | index |
| `ask` | [ask](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ask) | Ask one report question and print the answer as text | index, graphviz |
| `ask` | [Chart questions](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Diagrams-and-Charts) | Every chart question of the Reports submenu and drag-lint ask, imported from REPORT_QUESTIONS | index, graphviz |
| `ask` | [datamodule report](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/datamodule-report) | What a data module (or form, or dataset ViewModel) holds and who uses it, from code and .dfm files; list = sizes per module; chart datamodule-map |  |
| `ask` | [Round-trip data-flow diagram](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/round-trip-data-flow) | Draw where an edited field goes, client to server to column and back: ask round-trip --mode data-flow | index, graphviz |
| `bench-context` | [bench-context](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/bench-context) | Benchmarks the context command by building context bundles for a sample of symbols against a database |  |
| `bookmarks-restore` | [bookmarks](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/bookmarks) | Lists or finds the dl:bk comment-anchor bookmarks in a unit or a folder, and strips / restores them on request |  |
| `bookmarks-strip` | [bookmarks](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/bookmarks) | Lists or finds the dl:bk comment-anchor bookmarks in a unit or a folder, and strips / restores them on request |  |
| `bookmarks` | [bookmarks](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/bookmarks) | Lists or finds the dl:bk comment-anchor bookmarks in a unit or a folder, and strips / restores them on request |  |
| `butterfly` | [butterfly](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/butterfly) | Composes a symbol's callers (upward wing) and callees (downward wing) into one combined chart in a single command | index |
| `butterfly` | [Show as Graph](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Show-as-Graph) | Draws the graph-shaped reports (call graph, call tree, implementors, unit graph, circular uses) as a picture | index, graphviz |
| `call-path` | [call-path](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/call-path) | Finds the shortest resolved call path from one symbol to another | index |
| `callgraph` | [callgraph](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/callgraph) | Prints an N-deep resolved call tree for a symbol, in either direction | index |
| `change-signature` | [change-signature](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/change-signature) | Adds, removes or reorders one parameter of a routine at its declaration, implementation and every certain call site |  |
| `check-ast` | [Run AST Checks](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Run-AST-Checks) | Runs drag-lint's AST-level checks against a file |  |
| `check-init` | [check-init](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/check-init) | Answers whether a variable or field is set before a given use on every execution (SET / NEVER-SET / MAY-BE-UNSET) | index |
| `check-texts` | [check-texts](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/check-texts) | Says which kept translations are new, outdated, only offered or gone after the program changed |  |
| `check-unit` | [Add Missing Units to uses (whole unit)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Add-Missing-Units-to-uses-whole-unit) | The whole-unit form of the undeclared-identifier quick-fix: resolves every unresolved name in a unit at once and adds the units that declare them |  |
| `code-list` | [code-list](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/code-list) | Ten lists of your own code to read before a clean-up: names only their unit uses, var parameters that could be out or const, routines called once and more |  |
| `codemap` | [codemap](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/codemap) | Keeps a map of the units, types, routines and fields you choose, draws the links between them from the present index, and says which entries are gone | index |
| `communities` | [communities](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/communities) | Finds the groups of own units (or routines) that use and call each other, with the Louvain method: size, cohesion, a label and the members of each |  |
| `compare` | [Compare a report with current code](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/compare) | Reruns a saved or pasted report and shows before / delta / after | index |
| `compile-check` | [compile-check](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/compile-check) | Runs a compiler-backed check against a single Delphi project (.dproj) or source file (.pas) and reports the result |  |
| `component-report` | [component-report](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/component-report) | Counts the components on the forms by class, library or unit, with the properties really set, and checks whether another class can take their place |  |
| `context` | [context](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/context) | Returns a compact context bundle for a symbol -- its doc comment, class surface (signatures), the target's own body, and a capped list of callers |  |
| `contrast-selftest` | [contrast-selftest](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Maintenance) | Self-test for the hover contrast computation, driven by a test runner |  |
| `convert-apply` | [convert-apply](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/convert-apply) | Locates .dfm component instances that match a #convert rule from a conversion-rules file and rewrites all five surfaces: declaration retype, uses-add | index |
| `convert-apply` | [convert-apply #migrate (member, type and enum rename / DL_NONE)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/convert-apply-migrate) | #migrate renames or DL_NONE-breaks a member at its .pas access sites; at file scope (or with a uses unit) it renames a type, enum or identifier | index |
| `convert-reemit` | [convert-reemit](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Maintenance) | The DFM re-emit stage of the conversion pipeline, driven by convert-apply and by test runners |  |
| `convert-scaffold` | [convert-scaffold](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/convert-scaffold) | Auto-generates a valid conversion-rules file from the real property trees of a from-type and a to-type | index |
| `convert-validate` | [convert-validate](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/convert-validate) | Parses and validates a conversion-rules file (a reFind-superset DSL), checking its #link/#default paths against the real property trees |  |
| `coverage` | [coverage](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/coverage) | Shows how many lines the tests run per unit, only for lines changed since a revision (coverage of new code), and fails a build under a limit |  |
| `create-enum-helper` | [create-enum-helper](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/create-enum-helper) | Generates a Byte-family record helper (ToByte/FromByte/ToInteger/ FromInteger/ToString/FromString) for an enum type |  |
| `create-enum-helper` | [Create helper class](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Create-helper-class) | Generates a Byte-family record helper for an enum type represented by a Structure-tree node |  |
| `create-enum-helper` | [extract-method and create-enum-helper through the compile gate by default](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/fixer-compile-gate) | extract-method / create-enum-helper --apply build before and after the write; no project = REFUSED; 1.66: build 2 must prove every rewritten unit compiled |  |
| `create-overload` | [Create Overload: a second routine of the same name whose body calls the original](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/create-overload) | Adds an overload of a routine whose body calls the original; plan by default, every refusal named, --apply through the compile gate |  |
| `cycles` | [Circular Uses Report (cycles + fix plan)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Circular-Uses-Report-cycles-fix-plan) | Finds uses cycles among indexed units and, on request, proposes a followable refactoring plan to break them | index |
| `cycles` | [Cycles fix (mechanical, compile-gated)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Circular-Uses-Report-cycles-fix-plan) | Plans, compile-gates and (with --apply) writes the mechanical fix of one circular uses group, verified against the predicted cycles output | index, compiler |
| `cycles` | [One JSON document on stdout](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/JSON-Output) | Under --json stdout is exactly one JSON document: success and nothing found; a usage error leaves it empty |  |
| `cycles` | [Show as Graph](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Show-as-Graph) | Draws the graph-shaped reports (call graph, call tree, implementors, unit graph, circular uses) as a picture | index, graphviz |
| `cycles` | [Cycles fix through recipe R3 (hub surface, compile-gated)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Circular-Uses-Report-cycles-fix-plan) | cycles --fix --hub-surface writes recipe R3 through the compile gate: build before and after, rollback, re-index and verify |  |
| `datamodule` | [datamodule report](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/datamodule-report) | What a data module (or form, or dataset ViewModel) holds and who uses it, from code and .dfm files; list = sizes per module; chart datamodule-map |  |
| `datamodule` | [datamodule report](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/datamodule-report) | What a data module (or form, or dataset ViewModel) holds and who uses it, from code and .dfm files; list = sizes per module; chart datamodule-map |  |
| `datamodule` | [datamodule split](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/datamodule-split) | Proposes how to cut a data module into smaller ones, previews the edits of moving one part out, and applies them behind the compile gate with rollback |  |
| `data` | [data (plug-in data modules)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/data-modules) | Lists and drives the plug-in data modules: the tables of a source, an export to a NEW folder of CSV files in journaled batches, its resume and discard |  |
| `deps-report` | [deps-report](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/deps-report) | Produces a third-party dependency rollup from an index: which external units/libraries an indexed codebase depends on | index |
| `describe` | [AI chart description](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ai-chart-description) | An opt-in, labelled AI-written paragraph beside a chart, written from its facts.json only, through one OpenAI-compatible endpoint |  |
| `diff` | [diff](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/diff) | Compares two index databases: what was added, removed or changed. With --meaning: calls that now lead to another declaration although nobody edited them | index |
| `doc-coverage` | [doc-coverage](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/doc-coverage) | Shows how much of the public surface has a doc comment, per unit and in total, and fails a build when a new public declaration has none | index |
| `doc-drift` | [doc-drift](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/doc-drift) | Diagnostic that computes deterministic doc-vs-code drift findings for one symbol | index |
| `doc-facts-selftest` | [doc-facts-selftest](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Maintenance) | Self-test for the doc-facts renderer, driven by test runners |  |
| `doc-forget` | [doc-forget](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features) | Reap or rename the project tags on inbound and Registered as: documentation facts; a dry run unless told to apply |  |
| `document-all` | [document-all](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/document-all) | Documents every public declaration in every indexed unit, with no project scope |  |
| `document` | [AI chart description](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ai-chart-description) | An opt-in, labelled AI-written paragraph beside a chart, written from its facts.json only, through one OpenAI-compatible endpoint |  |
| `document` | [doc-example-does-not-compile: checked examples in doc comments](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/doc-examples) | Compiles the code examples in doc comments that are marked checked="true" and reports those that no longer compile (rule OFF, warning) | index, compiler |
| `document` | [document](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/document) | Writes or repairs managed DocInsight comments from the facts in the index | index |
| `document` | [Document it](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Document-it) | Generates or repairs a managed DocInsight comment on the single symbol represented by a Structure-tree node |  |
| `document` | [Document project](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Document-project) | Generates or repairs managed DocInsight comments for every public declaration of the active project, started from the Structure form right-click menu |  |
| `document` | [Document unit](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Document-unit) | Generates or repairs managed DocInsight comments for every public declaration in the unit open in the active editor (facts-only) |  |
| `dump-call-edges` | [dump-call-edges](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/dump-call-edges) | Diagnostic that dumps every resolved call edge in the index as refid|targetqname|confidence rows | index |
| `dump-parse-uses` | [dump-parse-uses](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Maintenance) | Diagnostic dump of what the Delphi parser reports for one file's uses clauses and implementation line, without an index |  |
| `dump-pp-eval` | [dump-pp-eval](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Maintenance) | Diagnostic dump of preprocessor expression evaluation, paired with dump-pp-lex |  |
| `dump-pp-lex` | [dump-pp-lex](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Maintenance) | Diagnostic dump of the preprocessor lexer; the documented preprocessor verbs are preprocess-file and pp-profile |  |
| `dump-refs` | [dump-refs](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/dump-refs) | Diagnostic that dumps every ref in a file together with its enclosingsymbolid attribution | index |
| `exception-facts` | [exception-facts](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/exception-facts) | Lists which routine raises and handles which exception type, by routine or by type | index |
| `exceptions-sync` | [exceptions-sync](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features) | Declare one exception class per distinct raise Exception.Create message, then rewrite the raise sites |  |
| `explain` | [explain](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/explain) | Explains one lint rule in plain words: what it means, why it matters, a bad and a good example, its default, whether it can be fixed, and how to suppress it |  |
| `explain` | [Rule defaults measured in 1.68](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/rule-defaults-168) | Six lint rule defaults and two thresholds changed in 1.68 on measured counts; rules --json and explain print each measured reason |  |
| `explorer` | [Project Explorer](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/explorer) | Writes one offline HTML page that shows the units, classes and routines of a project by area, with links to the source | index |
| `export enums` | [Export Enums (Delphi const)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Export-Enums-Delphi-const) | Uses export enums with --format delphi-const to dump indexed enum types as Delphi const declarations | index |
| `export obsidian` | [Export to Obsidian](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Export-to-Obsidian) | Uses export obsidian to write the indexed project out as a set of Obsidian vault markdown pages | index |
| `export-texts` | [export-texts](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/export-texts) | Writes every text a program can show, from forms, field repository and code, into one table that Excel opens, with its place and a key that stays |  |
| `extract-interface` | [Extract an interface from the members used (scratch + compile gate)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/extract-interface) | Declares an interface from the members of a class the project uses and adds it to the class; --apply through a scratch build and the compile gate |  |
| `extract-method` | [extract-method](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/extract-method) | Pulls a run of statements out of a routine into a new method |  |
| `extract-method` | [extract-method and create-enum-helper through the compile gate by default](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/fixer-compile-gate) | extract-method / create-enum-helper --apply build before and after the write; no project = REFUSED; 1.66: build 2 must prove every rewritten unit compiled |  |
| `extract-superclass` | [extract-superclass](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/extract-superclass) | Pulls members of a class up into a new base class of the same unit, a new unit or an existing unit, proved by the compile gate |  |
| `fb-snapshot` | [fb-snapshot](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/fb-snapshot) | Connects to a Firebird database and captures a snapshot into a sqlite index | index |
| `find-callees` | [find-callees](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/find-callees) | Lists the resolved outgoing calls of one routine, plus the library-bound ones | index |
| `find-deadcode` | [Find Dead Code](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Find-Dead-Code) | Scans the index for code with no references -- candidates to delete |  |
| `find-deadcode` | [CLI fixes in 1.51.1](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v1511-cli-fixes) | lint-all --rule a,b runs only those rules, a DB copy stays on the copy; rules --rule; info versions; index parse-errors; resolve-only warning |  |
| `find-unit` | [find-unit](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/find-unit) | Finds which indexed unit declares a symbol, and adds that unit to a file's uses clause | index |
| `flow` | [flow](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/flow) | Shows what can run after a routine, and what starts it, through calls, messages, timers, events, painting, forms, threads and datasets | index |
| `font-replace` | [font-replace](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/font-replace) | Replaces one font by another in all forms and code of a project, with a preview of every place, backups, and all files or none |  |
| `font-report` | [font-report](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/font-report) | Lists the fonts a project sets in its forms and code, with units, places, sizes and the height of their letters, as text, JSON or a page you can click through |  |
| `form-check` | [Form Check](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/form-check) | Checks how the forms of a project look without starting them, and shows every finding as a numbered frame in a picture of the form |  |
| `form-colours` | [form-colours](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/form-colours) | Turns fixed colours that are the colour of Windows for their role into its name, in forms and code, with a preview and an undo |  |
| `form-realign` | [form-realign](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/form-realign) | Gives cut texts, labels under a field and controls cut off by their panel the room they need: moves controls and enlarges the frame, with preview and undo |  |
| `form-remove-container` | [form-remove-container](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/form-remove-container) | Takes a panel or a group box off a form and leaves its controls where they stand on the screen, with a preview and an undo |  |
| `format-method` | [format-method](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/format-method) | Formats one method of a unit and leaves every other byte of the file as it was, with a preview and an undo |  |
| `format` | [Format Whole Project with YADF](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Format-Whole-Project-with-YADF) | Runs YADF formatting across a project's files, with indexing involved as part of the same action |  |
| `format` | [Format with YADF](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Format-with-YADF) | Reformats one Pascal unit by driving the external YADF formatter |  |
| `forms-csv` | [Forms for testers (CSV)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Generate-Test-Helper-CSV) | A CSV of a project's forms, one row per form, telling a tester how to reach each one from the main form | index |
| `gain` | [Gain (counted savings)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Gain-usage-log) | Sums the per-user usage log: tokens returned versus source bytes avoided, per verb and per day |  |
| `generate-docs` | [Doc Comment Stub (symbol)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Doc-Comment-Stub-symbol) | Uses generate-docs to produce a doc-comment stub for one qualified symbol |  |
| `generate-test` | [Unit Test Stub (symbol)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Unit-Test-Stub-symbol) | Uses generate-test to produce a unit-test skeleton for one qualified symbol |  |
| `ghost-check` | [ghost-check](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ghost-check) | Compiles a project with one or more units' content temporarily replaced by their unsaved editor buffers, then restores the original files unchanged |  |
| `ghost-recover` | [ghost-recover](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ghost-recover) | Scans a project's hidden D-RAG folder for recovery journals left behind when a ghost-check overlay was interrupted by a crash |  |
| `glyph-vacuum` | [glyph-vacuum](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/glyph-vacuum) | Measure every streamed glyph or picture under a tree before writing a glyph rule |  |
| `graph` | [Export Graph (DOT)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Export-Graph-DOT) | Exports the graph as DOT, Mermaid, JSON, HTML (or interactive), graphify, GraphML, Cypher for Neo4j / FalkorDB, or an Obsidian vault | index |
| `happens-before` | [happens-before](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/happens-before) | Answers whether one event (a write, a read, a call, a source line, an Application.Run) has happened before another on every execution: YES, NO or MAY | index |
| `helpers-of` | [helpers-of](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/helpers-of) | Lists record/class helper edges targeting a given type, anywhere in the index | index |
| `hover` | [Conditional-define-aware indexing](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/conditional-index) | Library units your defines compile differently get a project copy; hover and help show every project's notes plus a divergence line |  |
| `hover` | [Hover at Cursor](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Hover-at-Cursor) | Hover card for the symbol under the caret: signature, type, documentation, callers; an interface method also lists its implementers |  |
| `ide-release` | [ide-release](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ide-release) | Asks a running drag-lint Delphi IDE plugin not to respawn its drag-lint.exe child processes for a while -- and to drop the running one on its next request |  |
| `impact` | [Impact / Blast Radius (symbol)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Impact-Blast-Radius-symbol) | Reports what would be affected if a chosen symbol changes -- the set of code to retest |  |
| `implementors` | [Interface Implementors Report](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/interface-implementors) | Who implements an interface, which method answers each interface method in each class, and who calls or uses an interface member |  |
| `import-coverage` | [import-coverage](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/import-coverage) | Reads the text XML report of a Delphi code coverage tool into the index and lists routines that are complex but not covered by tests |  |
| `import-log` | [Import Build Log](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Import-Build-Log) | Parses an external dcc or msbuild build log and folds its errors and warnings into drag-lint's stored findings | index |
| `import-tests` | [test-results](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/test-results) | Reads a DUnitX / NUnit / JUnit result file, matches the tests to the index, and lists failed, slowest and never-run tests |  |
| `import-texts` | [import-texts](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/import-texts) | Reads a translated table back, checks each row and keeps the good translations in one text file for each language |  |
| `index` | [Conditional-define-aware indexing](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/conditional-index) | Library units your defines compile differently get a project copy; hover and help show every project's notes plus a divergence line |  |
| `index` | [Format Whole Project with YADF](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Format-Whole-Project-with-YADF) | Runs YADF formatting across a project's files, with indexing involved as part of the same action |  |
| `index` | [Include-file indexing and IF evaluation](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/inc-indexing) | Include files are indexed under the active build, value defines and IF expressions are evaluated, and an undecidable IF is reported as a pp-unresolved-if hint |  |
| `index` | [index](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/index) | Builds or updates a drag-lint index from a project, a folder, the manifest or the library paths |  |
| `index` | [Index a project against its active build config](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/index-build-config) | Parses a project index against the project's active build config (the .dproj Config marker or delphilsp.json) instead of a fixed Release, with an override flag |  |
| `index` | [Conditional symbols of a library index (--define)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/index-defines) | index of a folder reads the sources with your conditional symbols: `--define NAME[=n]`, or "defines" of a manifest section |  |
| `index` | [What an index run could not read](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/index-not-readable) | the summary line counts apart: parse errors in library files, files for .NET, include parts, units without a symbol |  |
| `index` | [Index on several extraction threads](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/index-workers) | Parses and extracts files on N worker threads while one writer stores them in walk order, so the index rows are those of a one-thread run |  |
| `index` | [Rebuild platform libraries from scratch (index --all --fresh)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Maintenance) | Rebuild every platform library from scratch in one command: one child engine per platform in parallel, each into a new file swapped in only on success |  |
| `index` | [Programs without a .dproj: .cfg and .dof](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Old-program-options) | Reads search path, include path, defines and unit aliases of a Delphi 1 to 7 program from its .cfg and .dof; names missing folders and units |  |
| `index` | [Rebuild Index for This Project](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Rebuild-Index-for-This-Project) | Walks a project's .dproj compile closure and (re)builds its index |  |
| `index` | [Rescan this unit](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Rescan-this-unit) | Re-indexes the active project and re-lints the current unit on demand, so the Diagnostics panel drops findings already fixed |  |
| `index` | [Source files in another code page](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/source-code-page) | Old source and form files without a byte order mark are read and written in the code page the project declares: 1251, 866, 932 and others |  |
| `index` | [Library path of the project's Delphi](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/target-bds-library-path) | index reads the library path, IDE variables and $(BDS) from the BDS key of the project's target; a missing key falls back to 37.0 with a one-line note |  |
| `index` | [Target compiler (--target-compiler)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/target-compiler) | Names the Delphi the code is for: lint drops advice needing a newer compiler; index parses `VER<N>0` / `CompilerVersion` branches for it |  |
| `index` | [CLI fixes in 1.51.1](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v1511-cli-fixes) | lint-all --rule a,b runs only those rules, a DB copy stays on the copy; rules --rule; info versions; index parse-errors; resolve-only warning |  |
| `index` | [References for declaration positions](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/index-declaration-refs) | The index keeps a reference for pointer base types, generic constraints, generic method headers, dotted property specifiers and message constants |  |
| `index` | [Library bindings for bare reads, paren-less calls and function-result receivers](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/library-first-resolve) | Bare reads of library vars (Application), paren-less library calls and members on a library function result bind to refs.external_target |  |
| `index` | [Resolver fixes in 1.52](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/library-first-resolve) | Generic receivers (`TObjectList<T>.Create`) typed; index --resolve-only without a library keeps the last library bindings |  |
| `index` | [Per-rule time budget in the rule frame (rule-skipped-budget)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/rule-time-budget) | A v151/v152 rule over rule_time_budget_ms (2000 ms) on a file is skipped there with one note (lint-all: explicit budget only); index warns near the parse limit |  |
| `index` | [Stable symbol ids on an incremental index](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/symbol-id-reuse) | An incremental index keeps the id of every unchanged symbol, so a body edit of a hub unit no longer rebinds every reference to its names |  |
| `info` | [About and Status](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/About-and-Status) | The plugin's status window -- versions, connection health, and which indexes are actually in use |  |
| `info` | [info](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/info) | Prints engine self-info: version, build date, license (MIT), tree-sitter details, and capabilities |  |
| `info` | [Source files in another code page](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/source-code-page) | Old source and form files without a byte order mark are read and written in the code page the project declares: 1251, 866, 932 and others |  |
| `info` | [CLI fixes in 1.51.1](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v1511-cli-fixes) | lint-all --rule a,b runs only those rules, a DB copy stays on the copy; rules --rule; info versions; index parse-errors; resolve-only warning |  |
| `init` | [init: one command from a project to a wired AI client](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/init-verb) | Registers a project in the manifest, indexes it, finds its index and wires Claude Code, VS Code and Cursor to serve it, in one command |  |
| `lazy-init` | [Prepare heavy initialization for lazy loading (first phase)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lazy-init) | Names what an initialization section does; --apply moves its body verbatim into a run-once routine, through a scratch build and the compile gate |  |
| `library-drift` | [Library Drift Check](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Library-Drift-Check) | Flags registered library roots that have source on disk but nothing in the index |  |
| `link-orm` | [link-orm](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/link-orm) | Links a project's code index to a SQL index so ORM-style relationships between Delphi symbols and SQL objects can be resolved across both | index |
| `lint-all` | [Ancestor not in project (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ancestor-not-in-project) | Project-wide lint rule (error): a form, frame or data module whose ancestor class is declared in no project unit and not in the platform library |  |
| `lint-all` | [Fix tiers: certain, possible, suggestion](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/autofix-tiers) | every --fix row carries fix_tier certain / possible / suggestion; a batch --apply writes certain only; --diff and --preview-json print the plan |  |
| `lint-all` | [Fix tiers: certain, possible, suggestion](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/autofix-tiers) | every --fix row carries fix_tier certain / possible / suggestion; a batch --apply writes certain only; --diff and --preview-json print the plan |  |
| `lint-all` | [Bug-shape rules: comparisons and calculations that cannot mean what they say](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/bug-shape-rules) | Eight lint rules: PChar address compare, operand applied twice, constant Min/Max, a..y ranges, missing Abs, Equals mistakes |  |
| `lint-all` | [Complexity counts the if-expression](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/complexity-if-expression) | cyclomatic-complexity, cognitive-complexity and the autodoc Complexity fact count a Delphi 13 if-expression as a decision point |  |
| `lint-all` | [Compliance labels (CWE, CERT, MISRA)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/compliance-labels) | Rules carry CWE, CERT and MISRA ids and their OWASP Top 10 (2021) class; --labels prints the ids, rules --standard filters, JSON has a compliance field |  |
| `lint-all` | [Cycle edge written in an include (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/cycle-edge-in-include) | Project lint rule: a uses entry or declaration a uses cycle runs through is written in an include, which cycles --fix never edits; write it in the .pas |  |
| `lint-all` | [Data clump (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/smell-rules-and-repair-time) | Project rule, OFF by default: a group of 3+ parameters travels together through 3+ differently named routines (G-58) |  |
| `lint-all` | [Data-shape rules: records, dictionary keys, guards and exceptions](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/data-shape-rules) | Seven lint rules: record keys compared as bytes, records written raw or copied with a resource, guards under $B+ |  |
| `lint-all` | [Data module reaching a global form (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/datamodule-form-global) | Project lint rule, ON by default since 1.52: a data module unit reads or writes another unit's global form variable |  |
| `lint-all` | [Spring4D container rules: resolve, registration, captive and build order](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/di-container-rules) | Ten Spring4D container rules: unregistered or per-thread-in-task Resolve, duplicate / dead / never-resolved registrations, impl mismatch, captive, build order |  |
| `lint-all` | [Spring4D container rules: resolve, registration, captive and build order](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/di-container-rules) | Ten Spring4D container rules: unregistered or per-thread-in-task Resolve, duplicate / dead / never-resolved registrations, impl mismatch, captive, build order |  |
| `lint-all` | [Spring4D container rules: resolve, registration, captive and build order](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/di-container-rules) | Ten Spring4D container rules: unregistered or per-thread-in-task Resolve, duplicate / dead / never-resolved registrations, impl mismatch, captive, build order |  |
| `lint-all` | [Spring4D container rules: resolve, registration, captive and build order](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/di-container-rules) | Ten Spring4D container rules: unregistered or per-thread-in-task Resolve, duplicate / dead / never-resolved registrations, impl mismatch, captive, build order |  |
| `lint-all` | [Spring4D container rules: resolve, registration, captive and build order](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/di-container-rules) | Ten Spring4D container rules: unregistered or per-thread-in-task Resolve, duplicate / dead / never-resolved registrations, impl mismatch, captive, build order |  |
| `lint-all` | [Spring4D container rules: resolve, registration, captive and build order](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/di-container-rules) | Ten Spring4D container rules: unregistered or per-thread-in-task Resolve, duplicate / dead / never-resolved registrations, impl mismatch, captive, build order |  |
| `lint-all` | [Spring4D container rules: resolve, registration, captive and build order](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/di-container-rules) | Ten Spring4D container rules: unregistered or per-thread-in-task Resolve, duplicate / dead / never-resolved registrations, impl mismatch, captive, build order |  |
| `lint-all` | [Spring4D container rules: resolve, registration, captive and build order](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/di-container-rules) | Ten Spring4D container rules: unregistered or per-thread-in-task Resolve, duplicate / dead / never-resolved registrations, impl mismatch, captive, build order |  |
| `lint-all` | [Spring4D container rules: resolve, registration, captive and build order](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/di-container-rules) | Ten Spring4D container rules: unregistered or per-thread-in-task Resolve, duplicate / dead / never-resolved registrations, impl mismatch, captive, build order |  |
| `lint-all` | [doc-cref-unresolved: references in doc comments that lead nowhere](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/doc-cref) | Lint rule (ON, warning): a cref in a doc comment names a class or member that is declared nowhere, most often because it was renamed | index |
| `lint-all` | [doc-engine-refresh: engine-written doc text is behind the index](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/doc-engine-refresh) | Lint rule (ON, info, fixable) split from doc-drift: a facts block or marked `<summary>` drag-lint wrote is behind the index; doc-drift keeps human-written text | index |
| `lint-all` | [doc-example-does-not-compile: checked examples in doc comments](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/doc-examples) | Compiles the code examples in doc comments that are marked checked="true" and reports those that no longer compile (rule OFF, warning) | index, compiler |
| `lint-all` | [Effect-free call in a loop that could move out (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/effect-free-in-loop-invariant) | Project-wide lint rule, ON by default since 1.43: a proven effect-free call inside a loop whose arguments, and the state it reads, cannot change in that loop |  |
| `lint-all` | [Finalization reaching a unit already finalized (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/finalization-after-dependency) | Project lint rule: a finalization section reaches a global that a unit finalized earlier in the computed order tears down |  |
| `lint-all` | [Portable finding fingerprints](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/finding-fingerprints) | A baseline written in one checkout holds in every other one; SARIF results carry the same value as partialFingerprints; old baselines keep working |  |
| `lint-all` | [Data-flow rules that know a parameter's mode](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/flow-out-arg-rules) | Two OFF out-argument rules; a local passed by value to a method before assignment reports under used-before-assignment when it is proved |  |
| `lint-all` | [Lint rule: form no menu or click reaches (form-no-ui-path)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/form-no-ui-path) | Project-wide lint rule: a form of the program that no menu / click path from the main form reaches (forms-csv walker, registries and by-name lookups excluded) |  |
| `lint-all` | [Lint rule: form no menu or click reaches (form-no-ui-path)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/form-no-ui-path) | Project-wide lint rule: a form of the program that no menu / click path from the main form reaches (forms-csv walker, registries and by-name lookups excluded) |  |
| `lint-all` | [Global set in initialization and never freed (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/global-set-in-initialization-never-freed) | Project lint rule: a unit's initialization sets its own global to a new object and no source that names the variable frees it |  |
| `lint-all` | [Heavy work in an initialization section (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/heavy-initialization) | Project lint rule: an initialization section reaches the file system, the registry, the network, a database or a dialog |  |
| `lint-all` | [Identifier case mismatch (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/identifier-case-mismatch) | Lint rule, OFF by default since 2.11 (info): a name spelled in a different case from its declaration |  |
| `lint-all` | [Initialization reaching a unit that initializes later (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/init-order-hazard) | Project lint rule: an initialization section reaches a global that a unit initializing later in the computed order sets in its own initialization |  |
| `lint-all` | [Interfaced object set to nil (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/interfaced-object-nil-leak) | Lint rule, OFF by default: an object reference to a TInterfacedObject descendant is set to nil while it holds a fresh instance, which leaks it |  |
| `lint-all` | [lint-all](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-all) | Lints every unit of a project index with the full rule set, including the project-wide rules a single-file lint cannot run | index |
| `lint-all` | [lint-all](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-all) | Lints every unit of a project index with the full rule set, including the project-wide rules a single-file lint cannot run | index |
| `lint-all` | [Lint only what changed since a revision](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-changed-since) | `lint-all --changed-since <rev>` keeps findings (review markers too) on lines changed since a git or hg revision; unknown revision or no working copy: exit 2 |  |
| `lint-all` | [Estimated repair time (lint-all line)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/smell-rules-and-repair-time) | lint-all prints one line with the estimated repair time of the run: per-rule minute constants summed, worded as an estimate (G-52) |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.65](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-165) | New lint rules from the 1.65 research wave: bug patterns, thread start, secrets, division-by-zero flow, enum shapes and field-repository drift |  |
| `lint-all` | [Lint rules new in 1.66](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-166) | Seventeen rules new in 1.66: eight research rules (OFF), the R4 rule reserve (DI, labels, RSA keys, IVs, cookies) and variant-record-punning (OFF) |  |
| `lint-all` | [Lock misuse rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lock-misuse-rules) | Four rules for locks that cannot work: wrong release kind, nothing protected, a copied lock record, an unsuitable lock object |  |
| `lint-all` | [Misread-code rules: code that does not do what it seems to do](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/misread-code-rules) | Five lint rules: dangling else, write to a read-only file or key, useless try..except, deprecated in a comment only, a doubled word |  |
| `lint-all` | [Opaque to analysis (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/opaque-to-analysis) | Project-wide lint rule (info, off by default): a routine whose non-library calls are mostly unresolvable, so impact and call trees are blind inside it |  |
| `lint-all` | [Parameter type too wide (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/parameter-type-too-wide) | Project lint rule, OFF by default since 2.8 (warning, autofix): a class-typed parameter that an ancestor type could carry, proved by the narrow-param plan |  |
| `lint-all` | [Read but never assigned (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/read-never-assigned) | Project-wide lint rule: a field or global that is read but that nothing in the project assigns or creates |  |
| `lint-all` | [Lint rules on the static type of a reference](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ref-type-rules) | Lint rules on ref_types: is-always-true, is-never-true, argument-narrows, UI access from a thread, quit from a thread; sharper redundant-cast and unsafe casts |  |
| `lint-all` | [Field repository DFM lint rules (repo-size-drift and five more)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-lint-rules) | Six project-wide rules comparing a form with the field repository: size, caption, unknown column or field, Required, UpdateTableName |  |
| `lint-all` | [Field repository DFM lint rules (repo-size-drift and five more)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-lint-rules) | Six project-wide rules comparing a form with the field repository: size, caption, unknown column or field, Required, UpdateTableName |  |
| `lint-all` | [Field repository lookup lint rules (keyfields drift, dataset missing)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-lint-rules) | Two project-wide rules, OFF by default: lookup KeyFields drift from the repository, and a LOOKUP_DATASET no component declares |  |
| `lint-all` | [Field repository lookup lint rules (keyfields drift, dataset missing)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-lint-rules) | Two project-wide rules, OFF by default: lookup KeyFields drift from the repository, and a LOOKUP_DATASET no component declares |  |
| `lint-all` | [RTTI unavailable (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/rtti-unavailable) | Lint rule, OFF: declarations losing classic or extended RTTI (typeless enums, record properties, narrowing directives, published generics, inline field types) |  |
| `lint-all` | [Run Lint All (Full Report)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Run-Lint-All-Full-Report) | Runs the whole rule catalog against a project's indexed code and reports every surviving finding -- the overall project health check |  |
| `lint-all` | [Schema-aware lint (lint rules)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/schema-lint) | Default-on lint rules: MAXLEN constants, literals, Copy counts, Size and DFM string fields checked against the field repository's column lengths |  |
| `lint-all` | [Simplification and platform-call rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/simplification-rules) | Ten lint rules: Min/Max/EnsureRange, CreateFmt, RTL loops, default arguments; RWX memory, COM strings, root certificates |  |
| `lint-all` | [Smell rules: replace temp with query, primitive obsession, derived variable](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/smell-rules-g60-and-halstead) | Three refactoring smells as per-file lint rules, OFF by default: temp to query, primitive signatures, derived fields (G-60) |  |
| `lint-all` | [Smell rules: replace temp with query, primitive obsession, derived variable](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/smell-rules-g60-and-halstead) | Three refactoring smells as per-file lint rules, OFF by default: temp to query, primitive signatures, derived fields (G-60) |  |
| `lint-all` | [Speculative generality (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/smell-rules-and-repair-time) | Project rule, OFF by default: an interface with one implementor or a class with one direct descendant in the index (G-59) |  |
| `lint-all` | [Lint rules on SQL joins, keys and Firebird procedures](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/sql-schema-rules) | Finds unjoined tables, missing keys, date keys, lists in a column and, in Firebird code, hidden errors, unused variables and open cursors |  |
| `lint-all` | [Stream buffer used after free (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/stream-buffer-after-free) | Lint rule, OFF by default: a pointer into a memory stream buffer is used after the stream was freed |  |
| `lint-all` | [Taint analysis (SQL, command, path, deserialization, HTML, log)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/taint-analysis) | Six taint rules (SQL, command, path, deserialization, HTML, log) follow index data_flows facts from a source to a sink |  |
| `lint-all` | [Target compiler (--target-compiler)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/target-compiler) | Names the Delphi the code is for: lint drops advice needing a newer compiler; index parses `VER<N>0` / `CompilerVersion` branches for it |  |
| `lint-all` | [Text, message and nil-test rules: calls and tests that do nothing](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/text-and-nil-rules) | Seven lint rules: empty exception message, dead Self = nil test, replacement without effect, duplicate dictionary key and more |  |
| `lint-all` | [Threads nobody waits for](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/thread-not-waited-for) | Reports a thread or task that is started and that nobody waits for before the program ends, with what can happen and what to do |  |
| `lint-all` | [Thread safety rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/thread-safety-rules) | Eight rules for threads and locks: Execute called directly, COM, shared connections, freed objects, locks taken twice, Synchronize deadlocks, read-lock writes |  |
| `lint-all` | [type-name-prefix: expected letter from the ancestor chain](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Type-Name-Prefix-Origin) | type-name-prefix picks E or T from the ancestor chain (project, then library index); untraceable ancestors are an index gap; autofix uses the finding's letter |  |
| `lint-all` | [Application-level lint rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/application-level-rules) | Whole-program lint rules: TLS checks off, UI calls in console/service apps, DUnitX tests without asserts, weak ciphers, asm without Win64, GUI WriteLn |  |
| `lint-all` | [Application-level lint rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/application-level-rules) | Whole-program lint rules: TLS checks off, UI calls in console/service apps, DUnitX tests without asserts, weak ciphers, asm without Win64, GUI WriteLn |  |
| `lint-all` | [Component-authoring lint rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/component-authoring-rules) | Lint rules for component and IDE-expert code: FreeNotification, property defaults, palette bitmaps, repainting setters, DPI, OTA notifiers |  |
| `lint-all` | [Form and unit consistency rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/form-unit-consistency-rules) | Lint rules comparing a form unit with its .dfm and .dpr: fields vs objects, form resource, inherited handlers, self-free, auto-created forms |  |
| `lint-all` | [Exception and inherited lint rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/exception-and-inherited-rules) | Lint rules for exception handlers and inherited calls: shadowed handlers, hand-freed exceptions, wrong or missing inherited, Destroy for Free |  |
| `lint-all` | [Memory and string-pointer lint rules (PChar, raw memory, leaks, byte counts)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/memory-string-pointer-rules) | Eight memory lint rules, one widened: PChar of Char or temporaries, @S[1], read-only CreateProcess lines, raw memory over managed types, leaks, chars as bytes |  |
| `lint-all` | [Object-model lint rules (Equals/hash, events, GUIDs, exports)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/object-model-rules) | Ten single-file lint rules: Equals/GetHashCode, event calls, duplicate GUIDs, DLL exports, money as float, default params, accessors, forwards, legacy lists |  |
| `lint-all` | [RTL collection and environment lint rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v151-rtl-collection-rules) | Lint checks for dictionary reads without a key check, string-list leaks, Null compares, HKLM writes, Random without Randomize and Now used as a stopwatch |  |
| `lint-all` | [Thread lifetime lint rules (v151 THR-A)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v151-thr-a-rules) | Six thread-lifetime lint rules (anonymous thread, Synchronize in destructor, Terminated, FreeOnTerminate, threadvar, Queue nil) plus FreeAndNil coverage |  |
| `lint-all` | [Text rules: bidi, invisible, control chars, TODO, header, strings](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/text-rules) | Six raw-text lint rules: bidi-control, invisible-char, control-char, todo-comment, file-header, hardcoded-string |  |
| `lint-all` | [Typing and ownership lint rules (casts, Self as interface, destructors)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/typing-and-ownership-rules) | Five rules: unrelated class casts, Self as interface during construction, nil-unsafe destructors, Free without nil, unclear field ownership |  |
| `lint-all` | [CLI fixes in 1.51.1](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v1511-cli-fixes) | lint-all --rule a,b runs only those rules, a DB copy stays on the copy; rules --rule; info versions; index parse-errors; resolve-only warning |  |
| `lint-all` | [Reserved words as names, implicit package imports, contract-unit globs](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v152-atla-rules) | reserved-word-identifier and implicit-package-import rules; contractUnits globs in drag-lint.json for contract-unit-declares-class |  |
| `lint-all` | [member-could-be-private lint rule](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v152-atlb-rules) | Hint (OFF) on a public member used only in its own unit, now proposing the tighter visibility; published, virtual, interface and attributed members stay silent |  |
| `lint-all` | [Documentation policy: missing-doc, doc-placeholder, doc-malformed-summary](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v152-docpol) | missing-doc skips published form handlers (1.69, optional handler notes); doc-placeholder flags template summaries, doc-malformed-summary declaration-like ones |  |
| `lint-all` | [Per-rule time budget in the rule frame (rule-skipped-budget)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/rule-time-budget) | A v151/v152 rule over rule_time_budget_ms (2000 ms) on a file is skipped there with one note (lint-all: explicit budget only); index warns near the parse limit |  |
| `lint-all` | [unit-used-by-no-unit rule; unit-not-in-dpr outside the project roots](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v152-proj2) | Warns (ON) on a unit only the .dpr lists that nothing reaches (a form counts when opened); unit-not-in-dpr covers the closure minus library roots |  |
| `lint-all` | [parameter-type-too-wide: the autofix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v152-ptw) | parameter-type-too-wide (OFF by default since 2.8) has an autofix that retypes the parameter through the compile gate |  |
| `lint-all` | [Third-party code in a project lint-all](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v154-own-filter) | A project lint-all leaves findings in vendored and library code out, says how many and why, and never hides your own shared units |  |
| `lint-all` | [Lint rules schema-unknown-column, -type-mismatch and -required-not-set](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v154-schema-rules) | Warns about fields, SQL columns and accessors that do not fit the tables of the field repository, and (off by default) INSERTs that leave out a required column |  |
| `lint-all` | [Lock order inversion rule](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v156-lock-order-rule) | One project-wide lint rule: two places take the same two locks in opposite order, directly or through a called routine, so two threads can deadlock |  |
| `lint-all` | [Lint rules: ambiguous uses, narrowing assignments, open abstracts, dead handlers](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v156-oo-a-rules) | Warns about a name two used units declare, a wide integer assigned to a narrow one, an open abstract method, a handler for an exception nothing raises |  |
| `lint-all` | [Lint rules: ambiguous uses, narrowing assignments, open abstracts, dead handlers](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v156-oo-a-rules) | Warns about a name two used units declare, a wide integer assigned to a narrow one, an open abstract method, a handler for an exception nothing raises |  |
| `lint-all` | [Lint rules: ambiguous uses, narrowing assignments, open abstracts, dead handlers](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v156-oo-a-rules) | Warns about a name two used units declare, a wide integer assigned to a narrow one, an open abstract method, a handler for an exception nothing raises |  |
| `lint-all` | [Lint rules: class and literal hygiene (locals, literals, DUnitX, Variant loops)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v156-oob-rules) | Finds private fields that could be locals, string literals typed five or more times, DUnitX attribute mistakes and Variant use inside loops |  |
| `lint-all` | [Data-module rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/datamodule-rules) | Four project-wide rules on data modules, ON by default: too large, unused component, UI unit in uses, dataset shared by unrelated forms |  |
| `lint-all` | [Data-module rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/datamodule-rules) | Four project-wide rules on data modules, ON by default: too large, unused component, UI unit in uses, dataset shared by unrelated forms |  |
| `lint-all` | [Data-module rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/datamodule-rules) | Four project-wide rules on data modules, ON by default: too large, unused component, UI unit in uses, dataset shared by unrelated forms |  |
| `lint-all` | [Data-module rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/datamodule-rules) | Four project-wide rules on data modules, ON by default: too large, unused component, UI unit in uses, dataset shared by unrelated forms |  |
| `lint-all` | [Index-backed form and call rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-g4) | Four rules (one on by default) on the project index: input controls on a form root, default-property names, dropped guard interfaces, unused form components |  |
| `lint-all` | [Taint sinks: format string, open redirect, regex injection](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-g5) | Three OFF taint rules on the interprocedural taint engine: taint-format-string (CWE-134), taint-open-redirect (CWE-601), taint-regex-injection (CWE-1333) |  |
| `lint-all` | [Taint sinks: format string, open redirect, regex injection](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-g5) | Three OFF taint rules on the interprocedural taint engine: taint-format-string (CWE-134), taint-open-redirect (CWE-601), taint-regex-injection (CWE-1333) |  |
| `lint-all` | [Taint sinks: format string, open redirect, regex injection](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-g5) | Three OFF taint rules on the interprocedural taint engine: taint-format-string (CWE-134), taint-open-redirect (CWE-601), taint-regex-injection (CWE-1333) |  |
| `lint-all` | [Faster lint-all project phase](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-all-project-phase-speed) | lint-all reads each index row once in its project phase; DRAGLINT_PROFILE names the v151 lanes; a --library-db is never a sibling project |  |
| `lint-all` | [metrics duplication percentage, taint-ssrf](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v169-sonar-3) | metrics --duplication adds the duplicated-lines percentage; taint-ssrf (CWE-918, OFF) flags a tainted URL reaching Indy / System.Net HTTP clients |  |
| `lint-all` | [Web and crypto Sonar rules, secrets in config files, sent-not-handled](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v169-sonar-4) | Six Sonar parity rules (cookies, CORS, Server header, unsalted hash, RSA padding), secrets in config files, sent-not-handled via --counterpart-db |  |
| `lint-all` | [Crypto and web Sonar rules: weak hash, seeded RNG, short keys, IV, routes](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v170-sonar-crypto) | Five Sonar parity rules: weak-hash (OFF), seeded-csprng, crypto-key-too-short, predictable-cipher-iv, web-route-any-method |  |
| `lint-all` | [Data-sized allocations, open kernel objects, unchecked privileged actions](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v200-access-rules) | Five security rules: alloc-size-from-data, world-access-dacl, named-pipe-default-security, and (OFF) decompress-without-limit, privileged-action-without-check |  |
| `lint-all` | [Credentials in URLs, logs and errors; SQL macro text](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v200-credential-rules) | credential-in-url-or-header, credential-exposure (logs, exception text, files) and FireDAC macro sinks for taint-sql-injection |  |
| `lint-all` | [Connection and input security rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v210-connection-and-input-security) | db-transport-not-secured, ssh-host-key-not-checked, taint-mail-header (all OFF by default) |  |
| `lint-all` | [unused-parameter on stubs, duplicate-global-decl wording](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/unused-parameter-stub-210) | unused-parameter skips empty or comment-only bodies (option, default on); duplicate-global-decl says same signature or different signature, hides |  |
| `lint-all` | [Plain-text secrets by key name in config files and source reads](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v210-secret-files) | Two OFF lint rules: plain-text secret-named values in .ini / .json / .dproj, and secret reads with no decryption |  |
| `lint-all` | [Lint rule schema-precision-loss and lint --repo](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/schema-precision-loss) | Warns (OFF) about a field read that loses digits: AsInteger on BIGINT or NUMERIC, AsFloat on DECFLOAT(34); lint takes --repo for the schema rules |  |
| `lint-all` | [Weak crypto and certificate-check taint rule](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v220-taint-weak-crypto) | taint-weak-crypto: request text that picks a cipher or decides a certificate check (OFF by default) |  |
| `lint-all` | [Run notices stay out of the findings (--notices-file)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/run-notices) | lint / lint-all keep run notices out of the --json and SARIF findings; --notices-file writes them, rules --json flags them with notice true |  |
| `lint-all` | [lint / lint-all refresh a stale project index first (--no-reindex)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/stale-index-reindex) | lint / lint-all over a stale project index run an incremental index --project first and print a stale-index notice; --no-reindex opts out |  |
| `lint-all` | [Desktop taint source profile](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v240-taint-desktop-profile) | Opt-in desktop profile: the taint rules trust the command line, environment, own registry / INI and dialog file names |  |
| `lint-all` | [Form files that fail to load (lint rules)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/dfm-load-rules) | Three rules report a .dfm line that stops the form from loading: an unpublished property, an invalid value, a class that is no component |  |
| `lint-all` | [Field written but never read (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-written-never-read) | Project-wide lint rule: a private class field that is assigned but that nothing reads |  |
| `lint-all` | [Override with another default value (lint rule, OFF)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/override-changes-default-param) | An opt-in project-wide rule: an override or interface implementation with another default parameter value |  |
| `lint-all` | [Reset that leaves a field out (lint rule, OFF)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/reset-misses-field) | An opt-in project-wide rule: a Clear, Reset or Initialize that sets most fields of its class but not all |  |
| `lint-all` | [Blocking wait behind a form event lint rule (OFF)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ui-handler-reaches-blocking-wait) | An opt-in rule: a form event reaches Sleep, WaitFor or a similar wait through other routines, so the window stands still |  |
| `lint-all` | [User input inside a transaction lint rule](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/user-input-inside-transaction) | Application.ProcessMessages or a dialog lets the user click while a database transaction is open, directly or through calls |  |
| `lint-all` | [Fonts of Windows 11 and Office, and font files in the setup (OFF)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/font-rules) | Reports fonts a PC may not have (Windows 11, Office, optional, in no Microsoft list) and font files that go out with the program; five OFF rules |  |
| `lint-all` | [Deadlock with the main thread lint rule (OFF)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/main-thread-deadlock) | An opt-in rule: the main thread waits for a lock or a thread, and the worker that keeps it calls Synchronize or SendMessage first |  |
| `lint-all` | [Unused results, constant arguments, datasets saved open (three rules)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/call-rules) | Reports a function whose result no call uses, a parameter that gets the same value in every call, and a dataset or connection saved open in a form file |  |
| `lint-all` | [Files under a lock or in frequent events, old names in comments (three rules)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/fact-rules) | Reports a lock held while a file, database or network is used, a file read in a paint, typing or timer event, and a comment that names a missing member |  |
| `lint-all` | [lint-all in several processes (--jobs)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-all-jobs) | lint-all --jobs 4 looks at the files in four processes; the report is the same byte for byte |  |
| `lint-all` | [lint-all says where its time went (--timings)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-all-speed) | lint-all --rule computes only what the listed rules need; --timings names the seconds of every phase and the skipped ones |  |
| `lint-all` | [Names, parameters, calls and directives of one unit: seven rules (OFF)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/local-rules) | Reports and / or without brackets, a repeated call, inline without effect, a message left off, var for out, hidden and unshared names |  |
| `lint-all` | [Constructor order, callbacks, dataset loops and small shapes: six rules (OFF)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/proof-rules) | Reports an override that runs before its constructor, an exception that leaves a callback, a visible dataset loop and three small shapes |  |
| `lint-all` | [Proved and uncertain data-flow findings (used-before-assignment, object-leak)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/proved-flow-findings) | used-before-assignment and object-leak report what is proved and are on; the uncertain rest has the OFF rules maybe-used-before-assignment and maybe-object-leak |  |
| `lint-all` | [Resource injection taint rule](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v290-taint-resource-injection) | taint-resource-injection: text that names the database a connection opens (OFF by default) |  |
| `lint-all` | [Half-filled records, code page texts, comments in forms: six rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/own-fault-rules) | Reports a record result with an unset field, a text that depends on the code page, a comment in a form file, and three faults that follow calls |  |
| `lint-all` | [Colours for light and dark (rules)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/visual-colours) | Finds colours that break a dark style or skin: half a pair of colours, fixed white and black, colours the style hides, painting that does not ask the style |  |
| `lint-all` | [Texts that do not fit their control (two rules)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/visual-cut) | Reports labels, buttons, check boxes and group boxes whose text does not fit the size stored in the form file, with the pixels that are lost and the cause |  |
| `lint-all` | [Letters, colours and fonts of a form (four rules)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/visual-ideas) | Finds doubled Alt keys across a form, texts whose colour is close to their background, fixed colours, and forms that mix fonts |  |
| `lint-all` | [Controls that reach outside their parent (rules)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/visual-outside) | Reports controls, alone or stacked by Align, that end outside their parent: for good, or until the user makes the window larger |  |
| `lint-all` | [Controls that overlap (three rules)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/visual-overlap) | Reports labels whose text lies under another control, controls that overlap by a narrow strip, and controls in the same place, with the cause |  |
| `lint-all` | [Forgotten events, incomplete Assign, replaced objects: five rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/class-contract-rules) | Reports an event nobody calls, an Assign that leaves out a property, a property that replaces an owned object, swapped arguments and an unknown dataset field |  |
| `lint-all` | [Wrong use of Windows and RTL calls: seven rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/system-call-rules) | Reports a file opened without a share mode, a registry read that needs administrator rights, process handles nobody closes, and four tests that never succeed |  |
| `lint-all` | [Rules for faults the user of a form meets (fifteen rules)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ui-faults) | Fifteen lint rules for forms that do something else than the user expects: a Cancel button that answers OK, a dead button, a grid that stays small |  |
| `lint-all` | [Rules from the UI guidelines for Windows (nineteen rules)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ui-guideline-rules) | Finds dialogs that Esc or Enter does not serve, picture buttons without a hint, missing Alt keys and message boxes whose buttons do not fit the question |  |
| `lint-all` | [Captions, shortcuts, dialogs and messages by the UI guidelines (eleven rules)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/ui-wording-layout) | Finds dialogs that open where they stood in the designer, commands without an ellipsis, shortcuts that mean something else, and messages with the wrong icon |  |
| `lint-all` | [Fonts too small to read or not on this PC (four rules)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/font-sizes) | Draws the letters of each font in its size and says which are too small to read, which sizes a bitmap font does not have, and which fonts are missing on this PC |  |
| `lint-all` | [Components named in a string](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/component-names) | FindComponent and lists of names use a component by its name: usages shows it, no command calls that component unused, and a rule finds names on no form |  |
| `lint-all` | [Old 3D borders and fonts outside your list (OFF)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/old-forms) | Two OFF rules for old forms: 3D borders, also when only the class says so by its default, and fonts that are not in your list |  |
| `lint-all` | [Counts and borders: five rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/off-by-one-rules) | Reports an index check that lets the count through, a buffer length in bytes, a Move of one entry too many, and lines that fail for an empty text or list |  |
| `lint-all` | [Lint rules for keys, indexes, stored handlers and generated units](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repository-query-rules) | Reports joins that miss the foreign key, searches without an index, form handlers and ORM units that no longer match the field repository |  |
| `lint-all` | [Lint rules for values the database refuses](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/schema-stored-values) | Reports a value that the CHECK of its column refuses, a write to a computed column, and NULL in a required column; needs a field repository |  |
| `lint-all` | [Lint rule for sensitive data in logs, files, lists and JSON](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/schema-sensitive-field-exposed) | Reports code that hands the value of a field marked as sensitive to a log, a text file, a list on the screen or JSON; needs a field repository with marks |  |
| `lint-all` | [Forms that Delphi multiplies when it loads them](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/visual-scaled-at-load) | Finds forms whose stored TextHeight does not fit their font, so Delphi 5 multiplies every control at loading and controls leave the window |  |
| `lint-project` | [lint-project](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-project) | Runs project-scoped structural lint rules against an index -- checks such as god-class, unused-public-symbol | index |
| `lint-tree` | [lint-tree](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-tree) | Answers one question lint-all cannot: does an interface edit to this unit reach any dependent? |  |
| `lint` | [Fix tiers: certain, possible, suggestion](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/autofix-tiers) | every --fix row carries fix_tier certain / possible / suggestion; a batch --apply writes certain only; --diff and --preview-json print the plan |  |
| `lint` | [Autofix for fixable rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/autofix-wave) | lint --fix repairs findings of the 168 fixable rules; --json reports per finding whether it was applied; lint accepts a folder |  |
| `lint` | [Bug-shape rules: comparisons and calculations that cannot mean what they say](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/bug-shape-rules) | Eight lint rules: PChar address compare, operand applied twice, constant Min/Max, a..y ranges, missing Abs, Equals mistakes |  |
| `lint` | [Copy Diagnostics (Current File)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Copy-Diagnostics-Current-File) | Puts the current file's lint findings onto the clipboard |  |
| `lint` | [Cycle edge written in an include (lint rule)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/cycle-edge-in-include) | Project lint rule: a uses entry or declaration a uses cycle runs through is written in an include, which cycles --fix never edits; write it in the .pas |  |
| `lint` | [Data-shape rules: records, dictionary keys, guards and exceptions](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/data-shape-rules) | Seven lint rules: record keys compared as bytes, records written raw or copied with a resource, guards under $B+ |  |
| `lint` | [Spring4D AST rules: resolve in loop, service locator, swallowed errors](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/di-container-rules) | Three dependency-injection rules on one parse tree: Resolve in a loop (ON), service locator (OFF), registration error swallowed (ON) |  |
| `lint` | [Spring4D AST rules: resolve in loop, service locator, swallowed errors](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/di-container-rules) | Three dependency-injection rules on one parse tree: Resolve in a loop (ON), service locator (OFF), registration error swallowed (ON) |  |
| `lint` | [Spring4D AST rules: resolve in loop, service locator, swallowed errors](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/di-container-rules) | Three dependency-injection rules on one parse tree: Resolve in a loop (ON), service locator (OFF), registration error swallowed (ON) |  |
| `lint` | [Spring4D container rules: resolve, registration, captive and build order](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/di-container-rules) | Ten Spring4D container rules: unregistered or per-thread-in-task Resolve, duplicate / dead / never-resolved registrations, impl mismatch, captive, build order |  |
| `lint` | [Field repository: generated calc fields](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository-calc-gen) | Writes a dataset's stored calculated-field bodies into one volatile OnCalcFields region, in dependency order |  |
| `lint` | [Fix all in unit](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Fix-all-in-unit) | Applies autofixes for every fixable finding in the current unit, starting from the Structure form |  |
| `lint` | [Fix all reliability (1.31.3)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Fix-all-reliability) | Fix all no longer drops every rename for library-root members, shows a wait cursor and refuses a second fix, and keeps E-prefixed exception classes |  |
| `lint` | [Fix it](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Fix-it) | Applies the fix for the single lint finding on a Structure-tree node; an unused unit is removed or moved to implementation by compiling |  |
| `lint` | [lint](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint) | Lints one file or a project file set, and previews or applies automatic fixes |  |
| `lint` | [Lint Buffer (Unsaved)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Lint-Buffer-Unsaved) | Lints the current editor buffer's in-memory content, including unsaved edits, without writing it to disk first |  |
| `lint` | [Lint --fix through the compile gate](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-fix-compile-gate) | lint --fix --apply --project X.dproj writes through the compile gate; build 2 must prove every rewritten unit (1.66); 2.1 retries without a file that fails |  |
| `lint` | [Lint rules new in 1.66](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-166) | Seventeen rules new in 1.66: eight research rules (OFF), the R4 rule reserve (DI, labels, RSA keys, IVs, cookies) and variant-record-punning (OFF) |  |
| `lint` | [Lint rules new in 1.66](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-166) | Seventeen rules new in 1.66: eight research rules (OFF), the R4 rule reserve (DI, labels, RSA keys, IVs, cookies) and variant-record-punning (OFF) |  |
| `lint` | [Lint rules new in 1.66](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-166) | Seventeen rules new in 1.66: eight research rules (OFF), the R4 rule reserve (DI, labels, RSA keys, IVs, cookies) and variant-record-punning (OFF) |  |
| `lint` | [Lint rules new in 1.66](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-166) | Seventeen rules new in 1.66: eight research rules (OFF), the R4 rule reserve (DI, labels, RSA keys, IVs, cookies) and variant-record-punning (OFF) |  |
| `lint` | [Lint rules new in 1.66](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-166) | Seventeen rules new in 1.66: eight research rules (OFF), the R4 rule reserve (DI, labels, RSA keys, IVs, cookies) and variant-record-punning (OFF) |  |
| `lint` | [Lint rules new in 1.66](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-166) | Seventeen rules new in 1.66: eight research rules (OFF), the R4 rule reserve (DI, labels, RSA keys, IVs, cookies) and variant-record-punning (OFF) |  |
| `lint` | [Lint rules new in 1.66](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-166) | Seventeen rules new in 1.66: eight research rules (OFF), the R4 rule reserve (DI, labels, RSA keys, IVs, cookies) and variant-record-punning (OFF) |  |
| `lint` | [Lint rules new in 1.66](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-166) | Seventeen rules new in 1.66: eight research rules (OFF), the R4 rule reserve (DI, labels, RSA keys, IVs, cookies) and variant-record-punning (OFF) |  |
| `lint` | [Lint rules new in 1.66](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-166) | Seventeen rules new in 1.66: eight research rules (OFF), the R4 rule reserve (DI, labels, RSA keys, IVs, cookies) and variant-record-punning (OFF) |  |
| `lint` | [Lint rules new in 1.66](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-166) | Seventeen rules new in 1.66: eight research rules (OFF), the R4 rule reserve (DI, labels, RSA keys, IVs, cookies) and variant-record-punning (OFF) |  |
| `lint` | [Lint rules new in 1.66](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-166) | Seventeen rules new in 1.66: eight research rules (OFF), the R4 rule reserve (DI, labels, RSA keys, IVs, cookies) and variant-record-punning (OFF) |  |
| `lint` | [Lint rules new in 1.66](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-166) | Seventeen rules new in 1.66: eight research rules (OFF), the R4 rule reserve (DI, labels, RSA keys, IVs, cookies) and variant-record-punning (OFF) |  |
| `lint` | [Lint rules new in 1.66](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-166) | Seventeen rules new in 1.66: eight research rules (OFF), the R4 rule reserve (DI, labels, RSA keys, IVs, cookies) and variant-record-punning (OFF) |  |
| `lint` | [Lint rules new in 1.66](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-166) | Seventeen rules new in 1.66: eight research rules (OFF), the R4 rule reserve (DI, labels, RSA keys, IVs, cookies) and variant-record-punning (OFF) |  |
| `lint` | [Lint rules new in 1.67](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-167) | Rules new in 1.67: structure, naming, size, switches, rounding, KDF, concurrency, tests; OFF until the 1.67 defaults step |  |
| `lint` | [Lint rules new in 1.67](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-167) | Rules new in 1.67: structure, naming, size, switches, rounding, KDF, concurrency, tests; OFF until the 1.67 defaults step |  |
| `lint` | [Lint rules new in 1.67](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-167) | Rules new in 1.67: structure, naming, size, switches, rounding, KDF, concurrency, tests; OFF until the 1.67 defaults step |  |
| `lint` | [Lint rules new in 1.67](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-167) | Rules new in 1.67: structure, naming, size, switches, rounding, KDF, concurrency, tests; OFF until the 1.67 defaults step |  |
| `lint` | [Lint rules new in 1.67](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-167) | Rules new in 1.67: structure, naming, size, switches, rounding, KDF, concurrency, tests; OFF until the 1.67 defaults step |  |
| `lint` | [Lint rules new in 1.67](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-167) | Rules new in 1.67: structure, naming, size, switches, rounding, KDF, concurrency, tests; OFF until the 1.67 defaults step |  |
| `lint` | [Lint rules new in 1.67](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-167) | Rules new in 1.67: structure, naming, size, switches, rounding, KDF, concurrency, tests; OFF until the 1.67 defaults step |  |
| `lint` | [Lint rules new in 1.67](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-167) | Rules new in 1.67: structure, naming, size, switches, rounding, KDF, concurrency, tests; OFF until the 1.67 defaults step |  |
| `lint` | [Lint rules new in 1.67](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-167) | Rules new in 1.67: structure, naming, size, switches, rounding, KDF, concurrency, tests; OFF until the 1.67 defaults step |  |
| `lint` | [Lint rules new in 1.67](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-167) | Rules new in 1.67: structure, naming, size, switches, rounding, KDF, concurrency, tests; OFF until the 1.67 defaults step |  |
| `lint` | [Lint rules new in 1.67](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-167) | Rules new in 1.67: structure, naming, size, switches, rounding, KDF, concurrency, tests; OFF until the 1.67 defaults step |  |
| `lint` | [Lint rules new in 1.67](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-167) | Rules new in 1.67: structure, naming, size, switches, rounding, KDF, concurrency, tests; OFF until the 1.67 defaults step |  |
| `lint` | [Lint rules new in 1.67](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-167) | Rules new in 1.67: structure, naming, size, switches, rounding, KDF, concurrency, tests; OFF until the 1.67 defaults step |  |
| `lint` | [Lint rules new in 1.67](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-167) | Rules new in 1.67: structure, naming, size, switches, rounding, KDF, concurrency, tests; OFF until the 1.67 defaults step |  |
| `lint` | [Lint rules new in 1.67](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-167) | Rules new in 1.67: structure, naming, size, switches, rounding, KDF, concurrency, tests; OFF until the 1.67 defaults step |  |
| `lint` | [Lint rules new in 1.67](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-167) | Rules new in 1.67: structure, naming, size, switches, rounding, KDF, concurrency, tests; OFF until the 1.67 defaults step |  |
| `lint` | [Lint rules new in 1.67](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-167) | Rules new in 1.67: structure, naming, size, switches, rounding, KDF, concurrency, tests; OFF until the 1.67 defaults step |  |
| `lint` | [Lint rules for error codes, call order and lost objects](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-210) | Late GetLastError, wrong HRESULT tests, evaluation order, getters that build new objects, and three more |  |
| `lint` | [Lint rules for error codes, call order and lost objects](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-210) | Late GetLastError, wrong HRESULT tests, evaluation order, getters that build new objects, and three more |  |
| `lint` | [Lint rules for error codes, call order and lost objects](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-210) | Late GetLastError, wrong HRESULT tests, evaluation order, getters that build new objects, and three more |  |
| `lint` | [Lint rules for error codes, call order and lost objects](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-210) | Late GetLastError, wrong HRESULT tests, evaluation order, getters that build new objects, and three more |  |
| `lint` | [Lint rules for error codes, call order and lost objects](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-210) | Late GetLastError, wrong HRESULT tests, evaluation order, getters that build new objects, and three more |  |
| `lint` | [Lint rules for error codes, call order and lost objects](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-210) | Late GetLastError, wrong HRESULT tests, evaluation order, getters that build new objects, and three more |  |
| `lint` | [Lint rules for error codes, call order and lost objects](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-210) | Late GetLastError, wrong HRESULT tests, evaluation order, getters that build new objects, and three more |  |
| `lint` | [Lint rules added in 2.3: regex range, epsilon, Format, credential, cursor](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lint-rules-230) | Five OFF rules: suspicious regex range, epsilon too small, invalid Format specifier, hard-coded credential compare, busy cursor without finally |  |
| `lint` | [Lock misuse rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lock-misuse-rules) | Four rules for locks that cannot work: wrong release kind, nothing protected, a copied lock record, an unsuitable lock object |  |
| `lint` | [Misread-code rules: code that does not do what it seems to do](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/misread-code-rules) | Five lint rules: dangling else, write to a read-only file or key, useless try..except, deprecated in a comment only, a doubled word |  |
| `lint` | [Rename across every project that compiles a shared unit](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Multi-Project-Rename) | A naming fix on a unit several project indexes own renames it in every owner or in none, after an IDE confirmation listing the projects |  |
| `lint` | [Remove redundant casts (compile-gated)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/redundant-cast-fix) | Removes hard casts whose operand already has exactly the target type, proved from the index's static types and written through the compile gate |  |
| `lint` | [Simplification and platform-call rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/simplification-rules) | Ten lint rules: Min/Max/EnsureRange, CreateFmt, RTL loops, default arguments; RWX memory, COM strings, root certificates |  |
| `lint` | [Smell rules: replace temp with query, primitive obsession, derived variable](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/smell-rules-g60-and-halstead) | Three refactoring smells as per-file lint rules, OFF by default: temp to query, primitive signatures, derived fields (G-60) |  |
| `lint` | [Lint rule: SQL built with Format (sql-injection-format)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/sonar-security-rules) | Security rule, ON: a Format(..) string whose %s lands in a value position of SQL text; identifier positions are not reported |  |
| `lint` | [Lint rules on SQL joins, keys and Firebird procedures](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/sql-schema-rules) | Finds unjoined tables, missing keys, date keys, lists in a column and, in Firebird code, hidden errors, unused variables and open cursors |  |
| `lint` | [Lint rules on SQL text: NULL, INSERT, joined words, LIKE wildcard](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/sql-text-rules) | Finds = NULL and NULL in NOT IN, INSERT without a column list, SQL strings joined with no blank and (OFF) LIKE '%x', in Pascal strings, forms and .sql files |  |
| `lint` | [Target compiler (--target-compiler)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/target-compiler) | Names the Delphi the code is for: lint drops advice needing a newer compiler; index parses `VER<N>0` / `CompilerVersion` branches for it |  |
| `lint` | [Text, message and nil-test rules: calls and tests that do nothing](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/text-and-nil-rules) | Seven lint rules: empty exception message, dead Self = nil test, replacement without effect, duplicate dictionary key and more |  |
| `lint` | [Threads nobody waits for](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/thread-not-waited-for) | Reports a thread or task that is started and that nobody waits for before the program ends, with what can happen and what to do |  |
| `lint` | [Thread safety rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/thread-safety-rules) | Eight rules for threads and locks: Execute called directly, COM, shared connections, freed objects, locks taken twice, Synchronize deadlocks, read-lock writes |  |
| `lint` | [type-name-prefix: expected letter from the ancestor chain](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Type-Name-Prefix-Origin) | type-name-prefix picks E or T from the ancestor chain (project, then library index); untraceable ancestors are an index gap; autofix uses the finding's letter |  |
| `lint` | [type-name-prefix: expected letter from the ancestor chain](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Type-Name-Prefix-Origin) | type-name-prefix picks E or T from the ancestor chain (project, then library index); untraceable ancestors are an index gap; autofix uses the finding's letter |  |
| `lint` | [Lint rule: typed text between quotes of an SQL text (typed-text-in-sql-literal)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/typed-text-in-sql) | Finds typed text between quotes of an SQL or filter text, where a name like O'Brien breaks the statement, and shows the parameter to use |  |
| `lint` | [Missing unit in uses (unit-missing-from-uses)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/unit-missing-from-uses) | Lint rule: names the unit that declares an undeclared identifier and adds it to the interface or implementation uses clause, cycle-checked |  |
| `lint` | [unwith](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/unwith) | Removes with blocks, proving every name binds to what it bound before |  |
| `lint` | [Application-level lint rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/application-level-rules) | Whole-program lint rules: TLS checks off, UI calls in console/service apps, DUnitX tests without asserts, weak ciphers, asm without Win64, GUI WriteLn |  |
| `lint` | [Component-authoring lint rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/component-authoring-rules) | Lint rules for component and IDE-expert code: FreeNotification, property defaults, palette bitmaps, repainting setters, DPI, OTA notifiers |  |
| `lint` | [Form and unit consistency rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/form-unit-consistency-rules) | Lint rules comparing a form unit with its .dfm and .dpr: fields vs objects, form resource, inherited handlers, self-free, auto-created forms |  |
| `lint` | [Form-file data-binding rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v151-dfm-binding-rules) | Six lint rules check the text .dfm beside a unit: bad data links, duplicate bindings, field-type mismatches, unreachable required fields |  |
| `lint` | [Dataset and transaction lint rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/dataset-rules-v151) | Lint checks: dataset edited but never posted, SELECT * in SQL text, transaction committed but never rolled back, dataset loop that never advances |  |
| `lint` | [Exception and inherited lint rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/exception-and-inherited-rules) | Lint rules for exception handlers and inherited calls: shadowed handlers, hand-freed exceptions, wrong or missing inherited, Destroy for Free |  |
| `lint` | [RTL collection and environment lint rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v151-rtl-collection-rules) | Lint checks for dictionary reads without a key check, string-list leaks, Null compares, HKLM writes, Random without Randomize and Now used as a stopwatch |  |
| `lint` | [RTL string and path lint rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v151-rtlstr-rules) | Seven lint rules for RTL string, path and conversion mistakes: swapped Pos arguments, StrictDelimiter, FormatSettings writes, path joins, file-name compares |  |
| `lint` | [Style, loop and ordering rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v151-style-loop-rules) | Eleven style and loop lint rules (begin/end, if-chains, SetLength and repaint in loops, loop bounds, method order); five are on by default |  |
| `lint` | [Thread lifetime lint rules (v151 THR-A)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v151-thr-a-rules) | Six thread-lifetime lint rules (anonymous thread, Synchronize in destructor, Terminated, FreeOnTerminate, threadvar, Queue nil) plus FreeAndNil coverage |  |
| `lint` | [Thread race and blocking rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v151-thread-race-rules) | Four lint rules: racing writes in parallel bodies, non-atomic global increments in threads, unbounded waits in forms, lost task exceptions |  |
| `lint` | [Typing and ownership lint rules (casts, Self as interface, destructors)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/typing-and-ownership-rules) | Five rules: unrelated class casts, Self as interface during construction, nil-unsafe destructors, Free without nil, unclear field ownership |  |
| `lint` | [Wider built-in rules (1.51)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v151-wid-ast-rules) | Six built-in rules read more constructs: code-page and label exemptions, named zero constants, implied else-if, thread dialogs, Supports aliases |  |
| `lint` | [Wider scm rules and three new fixers](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v151-wid-scm-rules) | Seven built-in rules read more constructs; empty-finally, format-string-not-formatted and shared-marker-legacy-shape gain autofixes |  |
| `lint` | [Reserved words as names, implicit package imports, contract-unit globs](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v152-atla-rules) | reserved-word-identifier and implicit-package-import rules; contractUnits globs in drag-lint.json for contract-unit-declares-class |  |
| `lint` | [debug-display-placeholder + attribute-aware member-could-be-private](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v152-attrrules) | Warning (OFF in 1.52) on a DebuggerDisplay placeholder naming no member; member-could-be-private reads attributes from the index |  |
| `lint` | [Default-on form, dataset and data-module rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/rule-defaults-152) | Four lint rules on by default since 1.52 (form object/field, foreign form access, edit without post, data module form global); a shipped exempt-class list |  |
| `lint` | [Extract constant (manual fix for magic literals)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v152-extract-constant) | Turns one number or string literal into a named constant and replaces every occurrence in the unit; manual fix of the magic-literal rules |  |
| `lint` | [Array index possibly out of range lint rule (index-possibly-out-of-range)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/index-possibly-out-of-range) | OFF from 2.4 (audit sweep): warns on the write of an array index no dominating guard bounds on both sides; manual-only InRange autofix |  |
| `lint` | [Per-rule time budget in the rule frame (rule-skipped-budget)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/rule-time-budget) | A v151/v152 rule over rule_time_budget_ms (2000 ms) on a file is skipped there with one note (lint-all: explicit budget only); index warns near the parse limit |  |
| `lint` | [parameter-type-too-wide: the autofix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v152-ptw) | parameter-type-too-wide (OFF by default since 2.8) has an autofix that retypes the parameter through the compile gate |  |
| `lint` | [Lint rules unconnected-control, command-does-nothing and hanging-handler](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v152-unconn-rules) | Warns on an input control nothing wires, on a button or menu item that does nothing, and on an event handler that no form binds and no code calls |  |
| `lint` | [Fast one-file lint on a large index](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/one-file-lint-speed) | One-file lint asks the index per name for unused-public-symbol's own-unit tier, not every ref: Export.pas 20.5 -> 9.1 s on a 712k-ref index |  |
| `lint` | [Lint rules for form files: tab order, accelerators, shortcuts, actions, hints](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v154-dfm-form-rules) | Reports tab order, accelerator and shortcut clashes in form files, Action plus OnClick, and (OFF) default names, hidden hints, data components on a form |  |
| `lint` | [Lint rules for repeated, impossible and misleading expressions and source text](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v154-expr-rules) | Warns about repeated or impossible conditions, misleading Boolean precedence, a function reading its own name, warnings left off, look-alike letters |  |
| `lint` | [Lint rules for results, parameters, nested addresses and overlays](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v154-flow-rules) | Eight rules: a managed Result read too early, one variable in two var parameters, nested routine addresses, overlays, parameters, constant returns |  |
| `lint` | [Lint rules sql-param-mismatch and query-in-loop](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v154-sql-rules) | Warns when ParamByName names a parameter the SQL does not have or a SQL parameter is never set, and hints at a query run once per loop iteration |  |
| `lint` | [Lint rules: Single-precision Math calls and form-file smells](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v156-math-dfm-rules) | Finds Power calls on Single variables that run in Single precision for a Double result and a handler wired to many events |  |
| `lint` | [Lint rules: Single-precision Math calls and form-file smells](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v156-math-dfm-rules) | Finds Power calls on Single variables that run in Single precision for a Double result and a handler wired to many events |  |
| `lint` | [Lint rules for unfreed container items and unowned instances](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v156-mem-rules) | Three rules: new objects in a container that does not own them, a new instance passed to a routine that only reads it, a class instance passed as an interface |  |
| `lint` | [Lint rules for unfreed container items and unowned instances](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v156-mem-rules) | Three rules: new objects in a container that does not own them, a new instance passed to a routine that only reads it, a class instance passed as an interface |  |
| `lint` | [Lint rules for unfreed container items and unowned instances](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v156-mem-rules) | Three rules: new objects in a container that does not own them, a new instance passed to a routine that only reads it, a class instance passed as an interface |  |
| `lint` | [Lint rule for calls that never return (noreturn)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v156-noreturn-contract) | One rule on the stored noreturn fact: code after a never-returning call, a never-returning routine not declared noreturn; falls-off follows dcc64 W1080 (1.66) |  |
| `lint` | [Lint rules: ambiguous uses, narrowing assignments, open abstracts, dead handlers](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v156-oo-a-rules) | Warns about a name two used units declare, a wide integer assigned to a narrow one, an open abstract method, a handler for an exception nothing raises |  |
| `lint` | [Lint rules: class and literal hygiene (locals, literals, DUnitX, Variant loops)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v156-oob-rules) | Finds private fields that could be locals, string literals typed five or more times, DUnitX attribute mistakes and Variant use inside loops |  |
| `lint` | [Lint rules: class and literal hygiene (locals, literals, DUnitX, Variant loops)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v156-oob-rules) | Finds private fields that could be locals, string literals typed five or more times, DUnitX attribute mistakes and Variant use inside loops |  |
| `lint` | [Lint rules: class and literal hygiene (locals, literals, DUnitX, Variant loops)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v156-oob-rules) | Finds private fields that could be locals, string literals typed five or more times, DUnitX attribute mistakes and Variant use inside loops |  |
| `lint` | [Six small rewrites with a safe --fix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-f1) | contains-before-remove, empty-argument-list, explicit-tobject-inheritance, free-then-nil-to-freeandnil, pascal-style-result, use-last-element with gated fixes |  |
| `lint` | [Six small rewrites with a safe --fix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-f1) | contains-before-remove, empty-argument-list, explicit-tobject-inheritance, free-then-nil-to-freeandnil, pascal-style-result, use-last-element with gated fixes |  |
| `lint` | [Six small rewrites with a safe --fix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-f1) | contains-before-remove, empty-argument-list, explicit-tobject-inheritance, free-then-nil-to-freeandnil, pascal-style-result, use-last-element with gated fixes |  |
| `lint` | [Six small rewrites with a safe --fix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-f1) | contains-before-remove, empty-argument-list, explicit-tobject-inheritance, free-then-nil-to-freeandnil, pascal-style-result, use-last-element with gated fixes |  |
| `lint` | [Six small rewrites with a safe --fix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-f1) | contains-before-remove, empty-argument-list, explicit-tobject-inheritance, free-then-nil-to-freeandnil, pascal-style-result, use-last-element with gated fixes |  |
| `lint` | [Six small rewrites with a safe --fix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-f1) | contains-before-remove, empty-argument-list, explicit-tobject-inheritance, free-then-nil-to-freeandnil, pascal-style-result, use-last-element with gated fixes |  |
| `lint` | [Six small rewrites with a safe --fix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-f1) | contains-before-remove, empty-argument-list, explicit-tobject-inheritance, free-then-nil-to-freeandnil, pascal-style-result, use-last-element with gated fixes |  |
| `lint` | [Text hygiene rules with a gated fix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-f2) | superfluous-semicolon, tab-character and trailing-whitespace (all OFF) with compile-gated autofixes |  |
| `lint` | [Text hygiene rules with a gated fix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-f2) | superfluous-semicolon, tab-character and trailing-whitespace (all OFF) with compile-gated autofixes |  |
| `lint` | [Text hygiene rules with a gated fix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-f2) | superfluous-semicolon, tab-character and trailing-whitespace (all OFF) with compile-gated autofixes |  |
| `lint` | [Text hygiene rules with a gated fix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-f2) | superfluous-semicolon, tab-character and trailing-whitespace (all OFF) with compile-gated autofixes |  |
| `lint` | [Declaration-section tidy-ups with a gated --fix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-f3) | Four declaration-section hints (legacy initialization ON by default; empty sections, consecutive sections and uses order OFF) with compile-gated lint --fix |  |
| `lint` | [Declaration-section tidy-ups with a gated --fix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-f3) | Four declaration-section hints (legacy initialization ON by default; empty sections, consecutive sections and uses order OFF) with compile-gated lint --fix |  |
| `lint` | [Declaration-section tidy-ups with a gated --fix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-f3) | Four declaration-section hints (legacy initialization ON by default; empty sections, consecutive sections and uses order OFF) with compile-gated lint --fix |  |
| `lint` | [Declaration-section tidy-ups with a gated --fix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-f3) | Four declaration-section hints (legacy initialization ON by default; empty sections, consecutive sections and uses order OFF) with compile-gated lint --fix |  |
| `lint` | [Declaration-section tidy-ups with a gated --fix](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-f3) | Four declaration-section hints (legacy initialization ON by default; empty sections, consecutive sections and uses order OFF) with compile-gated lint --fix |  |
| `lint` | [Index-backed form and call rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-g4) | Four rules (one on by default) on the project index: input controls on a form root, default-property names, dropped guard interfaces, unused form components |  |
| `lint` | [Index-backed form and call rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-g4) | Four rules (one on by default) on the project index: input controls on a form root, default-property names, dropped guard interfaces, unused form components |  |
| `lint` | [Index-backed form and call rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-g4) | Four rules (one on by default) on the project index: input controls on a form root, default-property names, dropped guard interfaces, unused form components |  |
| `lint` | [Four PRO-GAPS rules: suffixes, inline types, bitwise not, cast before Free](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-p) | type-name-suffix, inline-declaration-explicit-type, explicit-bitwise-not, cast-before-free: OFF checks other Delphi analysers report |  |
| `lint` | [Four PRO-GAPS rules: suffixes, inline types, bitwise not, cast before Free](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-p) | type-name-suffix, inline-declaration-explicit-type, explicit-bitwise-not, cast-before-free: OFF checks other Delphi analysers report |  |
| `lint` | [Four PRO-GAPS rules: suffixes, inline types, bitwise not, cast before Free](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-p) | type-name-suffix, inline-declaration-explicit-type, explicit-bitwise-not, cast-before-free: OFF checks other Delphi analysers report |  |
| `lint` | [Four PRO-GAPS rules: suffixes, inline types, bitwise not, cast before Free](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v167-rc-p) | type-name-suffix, inline-declaration-explicit-type, explicit-bitwise-not, cast-before-free: OFF checks other Delphi analysers report |  |
| `lint` | [Encoding, parameter-name and inherited-call rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v168-sca-gap-rules) | source-utf8-without-bom, source-non-ascii, param-name-mismatch (with --fix), inherited-called-twice; ParamByName in loops on by default |  |
| `lint` | [Encoding, parameter-name and inherited-call rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v168-sca-gap-rules) | source-utf8-without-bom, source-non-ascii, param-name-mismatch (with --fix), inherited-called-twice; ParamByName in loops on by default |  |
| `lint` | [Encoding, parameter-name and inherited-call rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v168-sca-gap-rules) | source-utf8-without-bom, source-non-ascii, param-name-mismatch (with --fix), inherited-called-twice; ParamByName in loops on by default |  |
| `lint` | [Encoding, parameter-name and inherited-call rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v168-sca-gap-rules) | source-utf8-without-bom, source-non-ascii, param-name-mismatch (with --fix), inherited-called-twice; ParamByName in loops on by default |  |
| `lint` | [Encoding, parameter-name and inherited-call rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v168-sca-gap-rules) | source-utf8-without-bom, source-non-ascii, param-name-mismatch (with --fix), inherited-called-twice; ParamByName in loops on by default |  |
| `lint` | [Interface and object mixing across routines rule](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v169-alias-mixing-rule) | interface-object-mixing-across-routines (OFF, needs --db): a refcounted instance freed by hand while a callee holds it as an interface |  |
| `lint` | [const-string-param-mutated: const string parameter mutated in place](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v169-const-string-param-mutated) | New lint rule (1.69, on by default): a const string parameter mutated in place (P.Insert, Insert, Delete, SetLength, PChar write) |  |
| `lint` | [Implicit ANSI conversion and inconsistent lock rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v169-rch1-rules) | implicit-ansi-string-conversion and inconsistent-lock-protection: two OFF rules that read declared types from the index (need --db) |  |
| `lint` | [Implicit ANSI conversion and inconsistent lock rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v169-rch1-rules) | implicit-ansi-string-conversion and inconsistent-lock-protection: two OFF rules that read declared types from the index (need --db) |  |
| `lint` | [SetLength uninitialised read and thread global write rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v169-rch2-rules) | setlength-uninitialized-read and thread-writes-global-unlocked: two OFF rules that read declared types and TThread ancestry from the index (need --db) |  |
| `lint` | [SetLength uninitialised read and thread global write rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v169-rch2-rules) | setlength-uninitialized-read and thread-writes-global-unlocked: two OFF rules that read declared types and TThread ancestry from the index (need --db) |  |
| `lint` | [Web and crypto Sonar rules, secrets in config files, sent-not-handled](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v169-sonar-4) | Six Sonar parity rules (cookies, CORS, Server header, unsalted hash, RSA padding), secrets in config files, sent-not-handled via --counterpart-db |  |
| `lint` | [Crypto and web Sonar rules: weak hash, seeded RNG, short keys, IV, routes](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v170-sonar-crypto) | Five Sonar parity rules: weak-hash (OFF), seeded-csprng, crypto-key-too-short, predictable-cipher-iv, web-route-any-method |  |
| `lint` | [Data-sized allocations, open kernel objects, unchecked privileged actions](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v200-access-rules) | Five security rules: alloc-size-from-data, world-access-dacl, named-pipe-default-security, and (OFF) decompress-without-limit, privileged-action-without-check |  |
| `lint` | [Credentials in URLs, logs and errors; SQL macro text](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v200-credential-rules) | credential-in-url-or-header, credential-exposure (logs, exception text, files) and FireDAC macro sinks for taint-sql-injection |  |
| `lint` | [Lost object and local time rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v200-lost-object-and-local-time-rules) | field-object-overwritten, guarded-variable-reassigned, local-time-as-instant: an object lost by overwriting its variable; the local clock used as an instant |  |
| `lint` | [Lost object and local time rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v200-lost-object-and-local-time-rules) | field-object-overwritten, guarded-variable-reassigned, local-time-as-instant: an object lost by overwriting its variable; the local clock used as an instant |  |
| `lint` | [Lost object and local time rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v200-lost-object-and-local-time-rules) | field-object-overwritten, guarded-variable-reassigned, local-time-as-instant: an object lost by overwriting its variable; the local clock used as an instant |  |
| `lint` | [Connection and input security rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v210-connection-and-input-security) | db-transport-not-secured, ssh-host-key-not-checked, taint-mail-header (all OFF by default) |  |
| `lint` | [Overflow tests, floating-point counters, NaN and random ranges](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v210-number-rules) | eight rules for number code: overflow tests after the sum, 0.1 loop steps, Ln(0), NaN comparisons, Abs of the smallest integer, xor as power, Random(1) |  |
| `lint` | [Plain-text secrets by key name in config files and source reads](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v210-secret-files) | Two OFF lint rules: plain-text secret-named values in .ini / .json / .dproj, and secret reads with no decryption |  |
| `lint` | [Lint rule schema-precision-loss and lint --repo](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/schema-precision-loss) | Warns (OFF) about a field read that loses digits: AsInteger on BIGINT or NUMERIC, AsFloat on DECFLOAT(34); lint takes --repo for the schema rules |  |
| `lint` | [Fixed-array counter unchecked lint rule (fixed-array-counter-unchecked)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/fixed-array-counter-unchecked) | Warns at the access when a step counter or count copy indexes a fixed-size array with no capacity check (OFF by default since 2.8) |  |
| `lint` | [Run notices stay out of the findings (--notices-file)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/run-notices) | lint / lint-all keep run notices out of the --json and SARIF findings; --notices-file writes them, rules --json flags them with notice true |  |
| `lint` | [lint / lint-all refresh a stale project index first (--no-reindex)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/stale-index-reindex) | lint / lint-all over a stale project index run an incremental index --project first and print a stale-index notice; --no-reindex opts out |  |
| `lint` | [Desktop taint source profile](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v240-taint-desktop-profile) | Opt-in desktop profile: the taint rules trust the command line, environment, own registry / INI and dialog file names |  |
| `lint` | [Bare re-raise and Equals overload lint rules (both OFF)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/reraise-and-equals-rules) | Two opt-in rules: a raise; outside every except handler, and a typed Equals(T) that never overrides Equals(TObject) |  |
| `lint` | [Unquoted program path lint rule (OFF)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/createprocess-unquoted-path) | An opt-in rule: a CreateProcess or WinExec command line whose program path is not in double quotes (CWE-428) |  |
| `lint` | [Monitor on Self lint rule (OFF)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lock-on-shared-object) | An opt-in rule: TMonitor.Enter(Self) in a class other units can see, where any caller can take the same lock |  |
| `lint` | [Nil-use, property-field, bare-Free and hidden-member lint rules (all OFF)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/nil-use-and-hiding-rules) | Four opt-in rules: a use of a nil variable, a property that reads one field and writes another, a bare Free in finally, and a member that hides an inherited one |  |
| `lint` | [Fonts of Windows 11 and Office, and font files in the setup (OFF)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/font-rules) | Reports fonts a PC may not have (Windows 11, Office, optional, in no Microsoft list) and font files that go out with the program; five OFF rules |  |
| `lint` | [Dropped results of value-returning RTL functions (OFF)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/rtl-result-discarded) | Reports Trim(S); S.Replace(..); or IncDay(D); as a statement: the new value is lost and the variable keeps the old one |  |
| `lint` | [Unused results, constant arguments, datasets saved open (three rules)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/call-rules) | Reports a function whose result no call uses, a parameter that gets the same value in every call, and a dataset or connection saved open in a form file |  |
| `lint` | [Files under a lock or in frequent events, old names in comments (three rules)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/fact-rules) | Reports a lock held while a file, database or network is used, a file read in a paint, typing or timer event, and a comment that names a missing member |  |
| `lint` | [Names, parameters, calls and directives of one unit: seven rules (OFF)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/local-rules) | Reports and / or without brackets, a repeated call, inline without effect, a message left off, var for out, hidden and unshared names |  |
| `lint` | [Constructor order, callbacks, dataset loops and small shapes: six rules (OFF)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/proof-rules) | Reports an override that runs before its constructor, an exception that leaves a callback, a visible dataset loop and three small shapes |  |
| `lint` | [Half-filled records, code page texts, comments in forms: six rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/own-fault-rules) | Reports a record result with an unset field, a text that depends on the code page, a comment in a form file, and three faults that follow calls |  |
| `lint` | [Wrong use of Windows and RTL calls: seven rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/system-call-rules) | Reports a file opened without a share mode, a registry read that needs administrator rights, process handles nobody closes, and four tests that never succeed |  |
| `lint` | [Old 3D borders and fonts outside your list (OFF)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/old-forms) | Two OFF rules for old forms: 3D borders, also when only the class says so by its default, and fonts that are not in your list |  |
| `lint` | [Counts and borders: five rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/off-by-one-rules) | Reports an index check that lets the count through, a buffer length in bytes, a Move of one entry too many, and lines that fail for an empty text or list |  |
| `lint` | [Lint rules for keys, indexes, stored handlers and generated units](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repository-query-rules) | Reports joins that miss the foreign key, searches without an index, form handlers and ORM units that no longer match the field repository |  |
| `lint` | [Lint rules for values the database refuses](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/schema-stored-values) | Reports a value that the CHECK of its column refuses, a write to a computed column, and NULL in a required column; needs a field repository |  |
| `lint` | [Lint rule for sensitive data in logs, files, lists and JSON](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/schema-sensitive-field-exposed) | Reports code that hands the value of a field marked as sensitive to a log, a text file, a list on the screen or JSON; needs a field repository with marks |  |
| `lint` | [--verify-edits: compile check before a rename or fix is written](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/verify-before-write) | rename --apply and lint --fix --apply show the new texts to DelphiLSP first; a new compile error means nothing is written |  |
| `lint` | [Lint rule: weak TLS version (weak-tls-version)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/sonar-security-rules) | Security rule, ON: a weak protocol constant (SSL 2 / SSL 3 / TLS 1.0 / TLS 1.1) used as a TLS version |  |
| `lsp-stats` | [lsp-stats](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lsp-stats) | Where DL and DelphiLSP disagree: gaps by site kind, conflicts, and the trend per DL version |  |
| `lsp` | [Exception facts in the editor](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/editor-exception-facts) | Hover, code lens and an MCP tool show which exception types a routine raises and handles |  |
| `lsp` | [lsp](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lsp) | Starts the LSP stdio server; client setting renameCompileGate (1.66, default off) builds a rename on a scratch mirror through the compile gate first | index |
| `lsp` | [LSP full rule set on save](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lsp-proxy-merge) | Runs the full lint rule set on save so the editor shows what the CLI shows |  |
| `lsp` | [LSP proxy merge](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/lsp-proxy-merge) | Merges drag-lint diagnostics, completion, hover, definition and navigation (hierarchy, type definition, highlight, folding) into a DelphiLSP proxy session |  |
| `manifest migrate` | [manifest where / migrate (installed layout v2)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/installed-layout-v2) | Shows which drag-lint.json this engine reads and why; moves the exe-side one to %APPDATA% once (renamed, never deleted). Layout v2 is the default since 2.1 |  |
| `manifest where` | [manifest where / migrate (installed layout v2)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/installed-layout-v2) | Shows which drag-lint.json this engine reads and why; moves the exe-side one to %APPDATA% once (renamed, never deleted). Layout v2 is the default since 2.1 |  |
| `manifest` | [Engine isolation from user defaults (--no-user-defaults)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/no-user-defaults) | Engine copy reads no shared config: --no-user-defaults, env, marker file or "isolated": true; settings.studio names the library Studio |  |
| `map-report` | [map-report](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/map-report) | Lists the units a Delphi linker map links, biggest first, with bytes, share of the image and segment count |  |
| `mcp-config` | [Register the MCP server (Claude Code, VS Code, Cursor)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Register-MCP-Server) | Adds drag-lint serve to Claude Code, VS Code and Cursor MCP config: merged, backed up, idempotent, removable |  |
| `menu-drift` | [Code-built menu tree and registry drift](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Menu-Tree) | The menu tree a Delphi program builds in code, read statically, and a check that the registered menu paths still match it | index |
| `menu-tree` | [Code-built menu tree and registry drift](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Menu-Tree) | The menu tree a Delphi program builds in code, read statically, and a check that the registered menu paths still match it | index |
| `metrics` | [metrics](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/metrics) | Size and complexity rows from the index per routine, class, unit and folder, repeated parameter groups, single implementors, and a saved trend |  |
| `metrics` | [Halstead counts and maintainability index (metrics)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/smell-rules-g60-and-halstead) | metrics --halstead (opt-in, G-53): Halstead volume, difficulty, effort and a 0..100 maintainability index per routine; without it the 1.62 output |  |
| `metrics` | [Repair order: where to start with many findings](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repair-order) | Orders the units and routines with lint findings by findings, change history, callers, complexity and tests, and says why |  |
| `metrics` | [Live routine metrics (Structure form)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Structure-Live-Metrics) | Shows the length and cyclomatic complexity of the routine under the caret, from the index |  |
| `metrics` | [metrics duplication percentage, taint-ssrf](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v169-sonar-3) | metrics --duplication adds the duplicated-lines percentage; taint-ssrf (CWE-918, OFF) flags a tainted URL reaching Indy / System.Net HTTP clients |  |
| `migrate-dbs` | [Conditional-define-aware indexing](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/conditional-index) | Library units your defines compile differently get a project copy; hover and help show every project's notes plus a divergence line |  |
| `migrate-dbs` | [migrate-dbs](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/migrate-dbs) | Moves project index databases into each project's own D-RAG folder, matching the current index layout |  |
| `migrate-reports` | [Migrate saved reports](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/migrate-reports) | Rewrites the old PowerShell-style COMMAND line of saved reports to the CLI style and lists every file it left alone, with the reason |  |
| `move-member` | [Move a routine, constant, type or class member](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/move-member) | Moves a unit-level routine, constant or type to another unit (with the uses entries it needs), or a class member to another class; refuses with a named reason |  |
| `narrow-param` | [Narrow parameter types (compile-gated)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/narrow-param) | Retypes a class-typed parameter to the deepest ancestor that declares every member the routine uses, when a static proof holds, through the compile gate |  |
| `outline` | [outline](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/outline) | Prints the file-scoped symbol outline for one Pascal unit |  |
| `overview` | [Overview (first-turn summary)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Overview-first-turn) | One bounded call: freshness, counts, units by layer, top fan-in, entry points and forms | index |
| `pp-profile` | [pp-profile](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/pp-profile) | Diagnostic that prints the resolved preprocessor define profile for a project, one symbol per line |  |
| `pr-report` | [pr-report](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/pr-report) | Writes the text of a pull-request comment: the new findings on changed lines, the fixed ones and a pass or fail status; the build step posts it |  |
| `preprocess-file` | [preprocess-file](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/preprocess-file) | Diagnostic that prints a file's {$IFDEF}-resolved source to stdout under a given define set |  |
| `project-context` | [project-context](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/project-context) | Writes or checks the `.dlcontext.json` file beside a project: platform, config and define set, with the .dproj SHA-1 for staleness |  |
| `project-facts` | [project-facts](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features) | Report what the build does: defines that are on and what sets each, imports, output paths and packages |  |
| `proptree` | [proptree](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/proptree) | Recursive deep-property enumerator for a class: flattens its own and inherited properties into dotted paths, recursing into class-typed properties | index |
| `protocol` | [Click-to-source: the draglint:// handler](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Draglint-Protocol-Handler) | Registers draglint:// so a chart row opens its line in RAD Studio; a GUI helper exe, no PowerShell |  |
| `purge-locals` | [purge-locals](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/purge-locals) | A size escape hatch for an index database that has grown too large: it drops local-variable and parameter symbols and runs VACUUM to reclaim space | index |
| `query ancestors` | [query ancestors](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query-ancestors) | Resolves the transitive class/interface hierarchy of a type |  |
| `query border-links` | [query border-links](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query-border-links) | Shows which program sends a constant over a pipe, socket or message and which one handles it | index |
| `query descendants` | [query descendants](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query-descendants) | The reverse of query ancestors: lists every class that descends from a given ancestor, across all scanned databases |  |
| `query find-callers` | [query find-callers](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query-find-callers) | Lists callers of a routine by name, with an option to restrict results to precise, resolved callers |  |
| `query find` | [Find Undocumented (public)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Find-Undocumented-public) | Uses query find to list indexed symbols filtered by documentation state, kind, or visibility |  |
| `query hints` | [Compiler Hints](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Compiler-Hints) | Uses query hints to surface compiler hint/warning findings that have been imported into the index, filtered by code or severity | index |
| `query implementors` | [Interface Implementors Report](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/interface-implementors) | Who implements an interface, which method answers each interface method in each class, and who calls or uses an interface member |  |
| `query regions` | [query regions](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query-regions) | Counts or lists the indexed symbols inside each REGION of a unit, e.g. the DB-RAD regions of generated ORM code |  |
| `query type-usage` | [query type-usage](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query-type-usage) | Answers one question, of a list of type names, about one file |  |
| `query typecat` | [query typecat](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query-typecat) | Resolves a type's category -- float, string, class, interface, and so on |  |
| `query unit-usage` | [query unit-usage](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query-unit-usage) | Shows which files reference a unit, or - with --in - which of its exports one file actually uses |  |
| `query` | [query --concept: captions, places and field links](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/caption-concepts) | Find a database field by its screen caption; every hit says which place it came from and where the field is shown, edited and used | index |
| `query` | [query --concept](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/concept-search) | Ranked BM25 concept search over identifiers, doc-comment prose and (1.56) field captions, in the project, its repository copy and the library | index |
| `query` | [query](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query) | Finds symbols by name or qualified name, and searches text, captions and SQL in the index | index |
| `query` | [query --kind --all](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query-kind-all) | Lists every symbol of one kind -- every unit, every class, every enum -- with no name, no doc clause and no row cap |  |
| `query` | [query --name-like](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query-name-like) | Case-insensitive substring search over symbol names | index |
| `query` | [query --scm and --pattern](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query-scm) | Finds places by syntax: a tree-sitter query, or a ready-made pattern such as calls of X inside except |  |
| `query` | [query --text --near](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/query-text-near) | Keeps only text hits in routines within N call-graph hops of a symbol | index |
| `query` | [Symbol Search](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Symbol-Search) | Searches symbols by part of their name across the indexed projects |  |
| `query` | [Per-host bindings for refs in a shared include](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/inc-indexing) | A ref inside an include that several units include keeps one binding per host (table ref_host_bindings, schema 26); find-callers and usages read it |  |
| `reconcile-project` | [Reconcile Project Members (.dpr/.dproj)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Reconcile-Project-Members-dpr-dproj) | Lists every unit a project uses that is neither a project member nor in the library, judges each one (project unit or third-party) and fixes it either way |  |
| `reconcile-project` | [Library path of the project's Delphi](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/target-bds-library-path) | index reads the library path, IDE variables and $(BDS) from the BDS key of the project's target; a missing key falls back to 37.0 with a one-line note |  |
| `reconcile-project` | [Files that no project uses](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/unused-files) | Lists the .pas files of a folder that no program, library or package compiles, each with the reason |  |
| `refresh-findings` | [Full Compile Sweep](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Full-Compile-Sweep) | Recompiles every unit of a project (a forced full build, refresh-findings --full) and refreshes its stored compiler findings | index |
| `register-project` | [register-project](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features) | Add a new project to the manifest so index --all and the IDE can see it |  |
| `rename` | [Rename Symbol](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Rename-Symbol) | Renames a symbol across the whole indexed project; LSP rename: the renameCompileGate setting builds the edits on a scratch mirror first (1.66) | index |
| `rename` | [Rename a whole unit](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Rename-Unit) | Gives a unit a new name or another unit scope: file, form, uses entries, project files and qualified names in every project that compiles it, all or nothing |  |
| `rename` | [--verify-edits: compile check before a rename or fix is written](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/verify-before-write) | rename --apply and lint --fix --apply show the new texts to DelphiLSP first; a new compile error means nothing is written |  |
| `repo adopt-regions` | [Field repository: adopt ORM regions](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-adopt-regions) | Wraps the generated but unmarked code of existing ORM units in hashed DB-RAD A- regions, byte for byte, so repo update-orm can regenerate it |  |
| `repo alter-table` | [Per-table ALTER from the field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-alter-table) | Makes one Firebird table match the field repository: exact DDL, refused or lossy changes blocked before anything runs, dry run by default |  |
| `repo alter-table` | [Enum columns to D_BYTETAG: repo alter-table --to-bytetag](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-alter-table-bytetag) | Plans CHAR(1)/SMALLINT enum columns -> D_BYTETAG as isql scripts with a rollback; byte = enum-gen ordinal; never runs DDL |  |
| `repo backup` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo backup` | [Field repository backup formats: text, SQL, zip](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-backup-formats) | Backs the field repository up as the diffable text file (default), an SQL script or a zip of a consistent copy, and restores each of them |  |
| `repo backup` | [Verified database backups and their purge](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-db-backup) | Backs a Firebird database up through the service API, restores it into a temporary database to prove it, lists and purges only its own files |  |
| `repo check-all` | [One check for a build server: do repository, database, forms and units agree](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-check-all) | repo check-all: one read-only check of repository, database, forms and generated units; exit code 0 clean, 1 differences, 2 could not check; JSON |  |
| `repo check-const` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo check` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo check` | [Field repository: generated calc fields](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository-calc-gen) | Writes a dataset's stored calculated-field bodies into one volatile OnCalcFields region, in dependency order |  |
| `repo check` | [Lookup caches and what fills them](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-lookup-caches) | repo read-dfm stores a lookup on a memory table with the tables or SQL, unit and routine that fill it; write-dfm makes the field again |  |
| `repo check` | [Dataset homes for tables without a database table](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/tt1-dataset-homes) | repo read-dfm keeps the fields of memory tables and table-less datasets in a dataset home (schema 9); write-grid builds their grid columns |  |
| `repo compare-db` | [Compare the structure of two Firebird databases](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-compare-db) | repo compare-db: tables, columns, types, keys, indexes, procedures and triggers of two databases; text or JSON, read only; exit code 0 same, 1 differences |  |
| `repo copy-grid` | [Copy events and columns between grid views](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-copy-grid) | Copies the events of a grid view, its columns and their events to another view of the same form, or one event, as a change set; dry run by default |  |
| `repo ddl` | [Database regeneration: plan, build and verify](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-regen-db) | Plans, builds and verifies a NEW Firebird database from the field repository and a source database; never writes the source -- the swap stays yours | firebird |
| `repo describe` | [Field repository: describe a table's fields](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-describe) | Prints the per-field attributes of one repository table (kind, type, size, caption, width, events) as JSON or text, with an optional form/view overlay |  |
| `repo enum-candidates` | [Enum candidates: repo enum-candidates](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/enum-candidates) | Reports columns, fields and properties that are really enums, scored from code, DFMs, the repository and the database; read only |  |
| `repo enum-gen` | [Enum helper generator: repo enum-gen](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/enum-gen) | Generates Delphi enums with record helpers and DUnitX tests from the enum candidates; ordinal = stored code, fillers for gaps, out of range raises |  |
| `repo event-side` | [Field repository: which side runs a field event](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-event-side) | repo event-side: whether a stored field event runs in the client, on the server or on both, by a rule or as you set it; warns about dialogs in server code |  |
| `repo fib-readers` | [FIB$ reader inventory](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-fib-readers) | Every routine that still names a FIB$ table or generator, classed SQL read / write, pipe load, name or message, from the project index |  |
| `repo field-usage` | [Where a field is used](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-field-usage) | Tells per field name whether the project index finds it in a DFM control, a grid column, a lookup or code; the IDE Select Fields dialog uses it |  |
| `repo gen-calc` | [Field repository: generated calc fields](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository-calc-gen) | Writes a dataset's stored calculated-field bodies into one volatile OnCalcFields region, in dependency order |  |
| `repo gen-const` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo gen-dataservice` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo gen-events` | [Generate grid column event handlers from the field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-gen-events) | Writes stored grid column event code and grid view event code into new handlers of a form and keeps the handlers it made up to date; dry run by default |  |
| `repo gen-fib-consumer` | [FIB$ table consumers (generated)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-gen-fib-consumer) | Generates the code that reads one FIB$ registry table from the field repository: a constant array with a Find function, or a pre-filled data module with Locate |  |
| `repo gen-handlers` | [Field repository: generated handlers](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository-handlers) | Writes the field repository's event code and MAXLEN constants into hash-checked DLFR regions of existing units |  |
| `repo gen-lookup-layer` | [Generate the lookup layer interface unit from the field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-gen-lookup-layer) | Writes DLLookupLayerIntf.pas (and with --impl orm its implementation units) into a client folder; dry run by default, backup on --apply |  |
| `repo gen-maxlen` | [Field repository: generated handlers](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository-handlers) | Writes the field repository's event code and MAXLEN constants into hash-checked DLFR regions of existing units |  |
| `repo gen-memtable` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo gen-orm-tests` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo gen-orm` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo gen-param-array` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo gen-wiki` | [Field repository wiki pages](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-gen-wiki) | Writes one Markdown page per repository table with a section per field: caption, type, kind, descriptions and where the project index shows, edits and uses it |  |
| `repo import-fb` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo import-fields` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo info` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo init` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo long-label` | [Field repository: long labels and sensitive fields](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-field-marks) | A long caption for a field, and a mark for fields with personal or secret data that warns where such data leaves the program |  |
| `repo lookup-source` | [Which dataset a lookup field takes its values from](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-lookup-source) | For each lookup field of a form: the dataset that holds its table unfiltered, proved from the DFM and the index, ranked, or the tier fallback |  |
| `repo migrate` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo migrate` | [Lookup caches and what fills them](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-lookup-caches) | repo read-dfm stores a lookup on a memory table with the tables or SQL, unit and routine that fill it; write-dfm makes the field again |  |
| `repo migrate` | [Reconcile field properties across forms](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-reconcile) | repo reconcile: every value forms and grids state per field property, with sources and votes; majority preselected; picks written with provenance |  |
| `repo migrate` | [Dataset homes for tables without a database table](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/tt1-dataset-homes) | repo read-dfm keeps the fields of memory tables and table-less datasets in a dataset home (schema 9); write-grid builds their grid columns |  |
| `repo paths` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo preview-change` | [Field repository: preview a change of a field](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-preview-change) | repo preview-change: what a change of one field touches in forms, code, SQL and the database, each place marked breaking, check, not clear or harmless |  |
| `repo read-dfm` | [Lookup caches and what fills them](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-lookup-caches) | repo read-dfm stores a lookup on a memory table with the tables or SQL, unit and routine that fill it; write-dfm makes the field again |  |
| `repo read-dfm` | [Read a form into the field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-read-dfm) | Reads the fields and calc / event code of a DFM into the field repository; a join field gets its own table, a calc over several tables its child end |  |
| `repo read-dfm` | [Datasets of an inherited form or data module](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-read-dfm-ancestor) | repo read-dfm follows link sources, lookups and grid datasets, and inherited datasets, into the ancestor DFM, and finds modules of used units in the project |  |
| `repo read-dfm` | [Dataset homes for tables without a database table](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/tt1-dataset-homes) | repo read-dfm keeps the fields of memory tables and table-less datasets in a dataset home (schema 9); write-grid builds their grid columns |  |
| `repo read-grid` | [Read grid columns into the field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-read-grid) | Read the columns of every TcxGridDBTableView and TDBGrid of a form, and its unbound columns, into the field repository |  |
| `repo read-origins` | [Memory tables: record which table fills them](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-read-origins) | repo read-origins: traces each memory table a class owns to the one table its fills name and records it, so the schema rules check its FieldByName reads |  |
| `repo read-orm` | [Field repository: read hand-edited ORM units back](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-read-orm) | repo read-orm: a property added to a generated ORM unit, or given another type, becomes a repository change and from there a column of the database |  |
| `repo reconcile` | [Reconcile field properties across forms](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-reconcile) | repo reconcile: every value forms and grids state per field property, with sources and votes; majority preselected; picks written with provenance |  |
| `repo refresh-schema` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo regen-build` | [Database regeneration: plan, build and verify](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-regen-db) | Plans, builds and verifies a NEW Firebird database from the field repository and a source database; never writes the source -- the swap stays yours | firebird |
| `repo regen-plan` | [Database regeneration: plan, build and verify](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-regen-db) | Plans, builds and verifies a NEW Firebird database from the field repository and a source database; never writes the source -- the swap stays yours | firebird |
| `repo regen-verify` | [Database regeneration: plan, build and verify](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-regen-db) | Plans, builds and verifies a NEW Firebird database from the field repository and a source database; never writes the source -- the swap stays yours | firebird |
| `repo renumber-regions` | [Field repository: generated handlers](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository-handlers) | Writes the field repository's event code and MAXLEN constants into hash-checked DLFR regions of existing units |  |
| `repo restore` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo restore` | [Field repository: ORM preservation proof and run rollback](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-verify-preserve) | Proves an ORM generator run changed nothing outside the generator's regions (outside_changed per unit) and undoes one --apply run from its run manifest |  |
| `repo runtime-sources` | [Data sources that the program connects at run time](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-runtime-sources) | repo runtime-sources: lists where code gives a data source, grid view or control its dataset, and whose dataset it is; a report, it changes nothing |  |
| `repo seed-fb` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo sensitive` | [Field repository: long labels and sensitive fields](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-field-marks) | A long caption for a field, and a mark for fields with personal or secret data that warns where such data leaves the program |  |
| `repo setup-like` | [Field repository: set up a dataset and its grid like another one](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-setup-like) | repo setup-like: gives one dataset and its grid the fields, captions, events, calculated fields and columns of another one, as one plan with undo |  |
| `repo suggest-by-domain` | [Field repository: suggest formats and alignment from the domain](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-suggest-by-domain) | repo suggest-by-domain: suggests format and alignment for fields that have none, from the fields of the same database domain |  |
| `repo suggest-by-name` | [Field repository: suggest captions and widths by column name](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-suggest-by-name) | repo suggest-by-name: suggests a first caption and width for columns that have none, from columns of the same name in other tables; you choose what is written |  |
| `repo sync-events` | [Field repository: the events of one form in every form and server module](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-sync-events) | repo sync-events: takes the field event code of one form into the field repository and writes it to other forms and server data modules, as one plan |  |
| `repo update-orm` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo upgrade-orm-headers` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `repo verify-preserve` | [Field repository: ORM preservation proof and run rollback](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-verify-preserve) | Proves an ORM generator run changed nothing outside the generator's regions (outside_changed per unit) and undoes one --apply run from its run manifest |  |
| `repo write-dfm` | [Write the field repository into a form](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-write-dfm) | Brings the persistent fields of a text DFM, and their declarations in its unit, in line with the field repository as a change set, dry run by default |  |
| `repo write-grid` | [Write grid columns from the field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/repo-write-grid) | Adds the columns a cxGrid view, an FDGridProvider TFDGPGridTableView or a TDBGrid lacks for the fields of a repository table; add only, dry run by default |  |
| `repo write-grid` | [Dataset homes for tables without a database table](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/tt1-dataset-homes) | repo read-dfm keeps the fields of memory tables and table-less datasets in a dataset home (schema 9); write-grid builds their grid columns |  |
| `report` | [Codebase health report](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/report) | Summarises the health of a project's own code: god nodes, god units and surprising cross-folder connections, library stubs excluded | index |
| `repo` | [Field repository](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/field-repository) | Keeps the TableTools field registry in one SQLite file per database, filled from Firebird (read-only), with a diffable text backup |  |
| `resolve-dbs` | [Conditional-define-aware indexing](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/conditional-index) | Library units your defines compile differently get a project copy; hover and help show every project's notes plus a divergence line |  |
| `resolve-dbs` | [Show Resolved DBs (debug)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Show-Resolved-DBs-debug) | Prints which database(s) drag-lint would actually use for a given project, file, or platform, without running a real query |  |
| `resolve-uses` | [resolve-uses](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Maintenance) | Internal lookup verb: ranks the units that declare a symbol, to decide which unit a uses clause needs |  |
| `reverse-calltree` | [Call Graph (Butterfly)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Call-Graph-Butterfly) | Shows callers and callees of one symbol together in a single "butterfly" view | index |
| `reverse-calltree` | [Reverse Call Tree (clickable, Messages window)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Reverse-Call-Tree-clickable-Messages-window) | The same reverse call tree, rendered into the IDE's Messages window so each line navigates to the caller | index |
| `reverse-calltree` | [Reverse Call Tree (who calls this, N-deep)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Reverse-Call-Tree-who-calls-this-N-deep) | Builds the tree of callers of a chosen symbol, transitively, to a chosen depth | index |
| `reverse-calltree` | [Show in Call Graph](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Show-in-Call-Graph) | Opens the call graph rooted at the symbol represented by a Structure-tree node | index |
| `routine-history` | [routine-history](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/routine-history) | Who changed each routine last, and when, from git blame or hg annotate; kept beside the index, so only changed files are read again |  |
| `rule-allow` | [Rules of your own](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/own-rules) | Turns one read-only SELECT on the index into a lint rule of your own, with id, title and severity | index |
| `rule-check` | [Rules of your own](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/own-rules) | Turns one read-only SELECT on the index into a lint rule of your own, with id, title and severity | index |
| `rules disable` | [Disable rule (this line, this unit, this project)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v152-disable-rule) | Silence one lint rule for a line (dl:ok marker), a unit or the project (rule_overrides in drag-lint-lint.json), with a reason and date; rules enable undoes it |  |
| `rules enable` | [Disable rule (this line, this unit, this project)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v152-disable-rule) | Silence one lint rule for a line (dl:ok marker), a unit or the project (rule_overrides in drag-lint-lint.json), with a reason and date; rules enable undoes it |  |
| `rules` | [Fix tiers: certain, possible, suggestion](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/autofix-tiers) | every --fix row carries fix_tier certain / possible / suggestion; a batch --apply writes certain only; --diff and --preview-json print the plan |  |
| `rules` | [Compliance labels (CWE, CERT, MISRA)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/compliance-labels) | Rules carry CWE, CERT and MISRA ids and their OWASP Top 10 (2021) class; --labels prints the ids, rules --standard filters, JSON has a compliance field |  |
| `rules` | [drag-lint: Project Rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/drag-lint-Project-Rules) | Right-click a project in the Project Manager to make it the active project and open its Lint Options tab in the drag-lint dock |  |
| `rules` | [Gap-wave lint rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/gap-wave-rules) | About 50 new lint rules (bug patterns, dead code, data flow, platform, structure) added in the 1.37.0 gap wave |  |
| `rules` | [Lint rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/rules) | Every lint rule the engine ships, imported from rules --json |  |
| `rules` | [Engine isolation from user defaults (--no-user-defaults)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/no-user-defaults) | Engine copy reads no shared config: --no-user-defaults, env, marker file or "isolated": true; settings.studio names the library Studio |  |
| `rules` | [Target compiler (--target-compiler)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/target-compiler) | Names the Delphi the code is for: lint drops advice needing a newer compiler; index parses `VER<N>0` / `CompilerVersion` branches for it |  |
| `rules` | [CLI fixes in 1.51.1](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v1511-cli-fixes) | lint-all --rule a,b runs only those rules, a DB copy stays on the copy; rules --rule; info versions; index parse-errors; resolve-only warning |  |
| `rules` | [Default-on form, dataset and data-module rules](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/rule-defaults-152) | Four lint rules on by default since 1.52 (form object/field, foreign form access, edit without post, data module form global); a shipped exempt-class list |  |
| `rules` | [Disable rule (this line, this unit, this project)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/v152-disable-rule) | Silence one lint rule for a line (dl:ok marker), a unit or the project (rule_overrides in drag-lint-lint.json), with a reason and date; rules enable undoes it |  |
| `rules` | [Rule defaults measured in 1.68](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/rule-defaults-168) | Six lint rule defaults and two thresholds changed in 1.68 on measured counts; rules --json and explain print each measured reason |  |
| `rules` | [Run notices stay out of the findings (--notices-file)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/run-notices) | lint / lint-all keep run notices out of the --json and SARIF findings; --notices-file writes them, rules --json flags them with notice true |  |
| `rules` | [Superseded rules report one finding per site](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/superseded-rules) | A superseded rule's twin row on a site its superseder also reports is dropped, so one dl:ok reviews it; rules --json names the superseder (superseded_by) |  |
| `rules` | [Form rules in one category: visual](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/visual-rules) | The form rules about what the user meets (cut text, covered control, Tab order, label accelerator) stand in the category visual |  |
| `run-order` | [run-order](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/run-order) | Shows what a program runs before Application.Run and after it returns, in the true order, with links to the source and marks for likely crashes |  |
| `safe-delete` | [safe-delete](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/safe-delete) | Deletes a symbol if and only if it has zero references in the index | index |
| `sbom` | [sbom](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/sbom) | Writes a CycloneDX 1.6 JSON software bill of materials for a project from its index: the application, its library components and their dependencies |  |
| `schema` | [Index DB schema reference](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Index-DB-Schema) | Table-by-table reference of the SQLite index file: every table, column, key, writer pass and schema version 23 to 27 |  |
| `schema` | [schema](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/schema) | Prints the live schema of an index database: schemaversion, every table and column, and row counts | index |
| `selftest` | [selftest](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Maintenance) | Umbrella self-test dispatcher (manifest-merge, glob, closure, dbselect, drift) used by the test battery, not a user verb |  |
| `serve` | [serve](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/serve) | Starts the MCP (Model Context Protocol) stdio server, for AI clients such as Claude or Cursor to query a drag-lint index | index |
| `settings get` | [Project settings](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/project-settings) | Per-project settings store: drag-lint settings list|get|set|unset over _D-RAG\drag-lint-project.json and a local overlay |  |
| `settings list` | [Project settings](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/project-settings) | Per-project settings store: drag-lint settings list|get|set|unset over _D-RAG\drag-lint-project.json and a local overlay |  |
| `settings set` | [Project settings](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/project-settings) | Per-project settings store: drag-lint settings list|get|set|unset over _D-RAG\drag-lint-project.json and a local overlay |  |
| `settings unset` | [Project settings](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/project-settings) | Per-project settings store: drag-lint settings list|get|set|unset over _D-RAG\drag-lint-project.json and a local overlay |  |
| `settings` | [Project settings](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/project-settings) | Per-project settings store: drag-lint settings list|get|set|unset over _D-RAG\drag-lint-project.json and a local overlay |  |
| `shared-unit` | [shared-unit](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/shared-unit) | Reads or extends the dl:shared marker on a unit, recording which projects share it |  |
| `site` | [site](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/site) | Offline API reference site from the index: hub + search, a page per unit / class: DocInsight, members, callers, impact, DFM wiring, tables; incremental |  |
| `slice` | [Symbol Slice](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Symbol-Slice) | Shows the slice of code relevant to one symbol: its declaration, body, and immediate context |  |
| `sql` | [Index DB schema reference](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Index-DB-Schema) | Table-by-table reference of the SQLite index file: every table, column, key, writer pass and schema version 23 to 27 |  |
| `sql` | [Output encoding (--output-encoding)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/output-encoding) | Chooses the bytes verbs write to stdout, stderr and --output files: ASCII with \uXXXX escapes (default), UTF-8 or UTF-16LE, never a BOM; lossy ascii warns once |  |
| `sql` | [sql](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/sql) | Runs one read-only SQL statement against an index database and prints the result set | index |
| `sql` | [Custom attributes in the index](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Index-DB-Schema) | Every custom attribute is stored with its argument text and the symbol it decorates (table attributes), library indexes too |  |
| `stop-now` | [stop-now](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Features) | Ask running engines (lsp, cycles --fix, index, lint-all) to stand down cleanly, so an index can be rebuilt or an engine replaced |  |
| `surface` | [Class Surface](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Class-Surface) | Shows the public surface of a class: its members and signatures, without the method bodies |  |
| `syntax-count` | [syntax-count](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/syntax-count) | Counts modern syntax in the parse of every unit, uncapped: Delphi 13 if-expressions, is not, not in; inline var/const; anonymous methods; multiline strings |  |
| `team-export` | [team-export](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/team-results) | Writes the lint result, metrics and coverage of one revision as a small zip into a shared folder, without full paths or user names |  |
| `team-site` | [team-site](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/team-results) | Makes static HTML pages from the results team-export stored: trend, new and fixed findings, top rules and units per project |  |
| `test-store-freshness` | [test-store-freshness](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Maintenance) | Store-freshness probe used by a test runner; it needs --db and does nothing else |  |
| `tests` | [test-results](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/test-results) | Reads a DUnitX / NUnit / JUnit result file, matches the tests to the index, and lists failed, slowest and never-run tests |  |
| `todos` | [Scan TODOs / FIXMEs](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Scan-TODOs-FIXMEs) | Scans source for TODO/FIXME/HACK/XXX/REVIEW/NOTE markers |  |
| `top` | [Top Symbols (fan-in)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Top-Symbols-fan-in) | Ranks indexed symbols by fan-in -- how many places reference them | index |
| `typeat` | [Type at Cursor](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Type-at-Cursor) | Resolves the static type of the expression under the editor caret |  |
| `typefacts` | [typefacts](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/typefacts) | Asks DelphiLSP the static type of names the index cannot type and keeps the answers in a sidecar beside the index |  |
| `undo-change` | [undo-change](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/undo-change) | Takes back the last change that a repair, a rename, document, font-replace or format-method wrote to a file |  |
| `unwith` | [unwith](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/unwith) | Removes with blocks, proving every name binds to what it bound before |  |
| `usages` | [Find Usages](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Find-Usages-context) | Lists references to the symbol represented by a Structure-tree node |  |
| `usages` | [usages](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/usages) | Finds usage sites of a symbol in one of four scopes (this bound symbol, project, group, everywhere), with a choice of report width |  |
| `usages` | [References for declaration positions](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/index-declaration-refs) | The index keeps a reference for pointer base types, generic constraints, generic method headers, dotted property specifiers and message constants |  |
| `usages` | [Per-host bindings for refs in a shared include](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/inc-indexing) | A ref inside an include that several units include keeps one binding per host (table ref_host_bindings, schema 26); find-callers and usages read it |  |
| `usages` | [Library bindings for bare reads, paren-less calls and function-result receivers](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/library-first-resolve) | Bare reads of library vars (Application), paren-less library calls and members on a library function result bind to refs.external_target |  |
| `usages` | [Components named in a string](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/component-names) | FindComponent and lists of names use a component by its name: usages shows it, no command calls that component unused, and a rule finds names on no form |  |
| `uses-audit` | [Uses Audit -- interface->impl moves + unused (this unit)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Uses-Audit-interface-impl-moves-unused-this-unit) | For one unit, reports which uses entries could move from the interface section to implementation, and which are unused entirely | index |
| `uses-fix` | [Fix it](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Fix-it) | Applies the fix for the single lint finding on a Structure-tree node; an unused unit is removed or moved to implementation by compiling |  |
| `uses-fix` | [Uses Cleanup Preview (compiler-verified, this unit)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Uses-Cleanup-Preview-compiler-verified-this-unit) | The removals a Uses Audit suggests, but verified by actually compiling | index |
| `uses-recover` | [uses-recover](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/uses-recover) | Recovers the uses edges of units that ship without source, from the vendor's .hpp headers and a dcc map; never reads a .dcu; --apply stores them in the index |  |
| `uses-report` | [Uses Report (CSV)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Uses-Report-CSV) | Exports the project's unit-dependency data as a CSV file |  |
| `verify-edit` | [verify-edit](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/verify-edit) | Compile errors of an edited unit and of the units that depend on it, from DelphiLSP, before anybody trusts the edit |  |
| `verify-index` | [verify-index](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/verify-index) | Measures drag-lint resolution against DelphiLSP: samples resolved references and reports the mismatch rate and the rows |  |
| `warm-rule-cache` | [warm-rule-cache](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/warm-rule-cache) | Fills the lint rule cache for a project index; index runs warm it, or start it in the background (--rule-cache-warm) | index |
| `wiki` | [wiki](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/wiki) | Looks up the dl:wiki concept topics a team has written into their own doc comments, and routes a human phrase to the code that implements it | index |
| `wiki` | [dl:wiki concept blocks](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Wiki-Blocks-Authoring) | The format of a dl:wiki block -- the concept notes the wiki verb reads | index |
| `wiring` | [Show Wiring (Spring4D DI + DFM events)](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Show-Wiring-Spring4D-DI-DFM-events) | Surfaces bindings the compiler does not make obvious: Spring4D container registrations and DFM event hookups for a type |  |
| `workspace add` | [workspace add](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/workspace-add) | Registers a project file into a .drag-lint-workspace.json workspace config, so multi-project workspace commands know about it |  |
| `workspace index` | [workspace index](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/workspace-index) | Indexes every project of a .drag-lint-workspace.json config in one pass: each project into its own index, scan_dir folders into the workspace index |  |
| `workspace status` | [workspace status](https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/workspace-status) | Reports the status of every project registered in a .drag-lint-workspace.json workspace config |  |
<!-- dl:registry:end agent-verbs -->

Every row links the feature's wiki page; `features\generated\manifest.json` holds the same data
expanded (families included) for a tool that would rather read JSON than this table.

## 3. MCP mode (structured tools)

Start the server (one per project; an MCP client does this from its config):
```
drag-lint serve --db C:\path\to\_D-RAG\MyApp.sqlite
```
Register it with Claude Code / VS Code / Cursor instead of editing their config by hand:
`drag-lint mcp-config --all [--db <index>] [--dry-run]` (merged, backed up, idempotent; see the
Servers table in section 2), or `drag-lint init --project <X.dproj>` to register + index + wire in one go.
It speaks **JSON-RPC 2.0 over stdio**. The MCP surface is a **curated subset**
of the CLI -- exactly **58 tools**:

> **Three tools do more than read.** `rename_symbol` changes source files unless
> `dry_run` is true (the default is false; it then needs `project` and passes the
> compile gate). `reindex` writes the index of one project, never a source file.
> `run_compile_check` starts a compiler, and with `db` it stores the messages in that
> index (the answer says `stored`). Every other tool only answers; the
> refactoring tools marked PLAN ONLY return their edits and write nothing.

> **Like the CLI's read verbs**, the other tools open every index READ-ONLY (the
> `--db` of `serve` and a per-call `"db"` argument alike) and never migrate it:
> an index at an older schema is refused, and the error names the schema and the
> rebuild command. When files changed since the index was built, the answer
> carries the freshness note as a SECOND text item, so the first stays the plain
> answer (JSON stays JSON). A tool that fails answers that one call with
> `isError: true` and the reason; the server keeps serving.

> **Every relevant database (1.51).** `serve` opens EVERY database it is given:
> repeated `--db` as given, or with no `--db` the project's own index (first)
> plus every library section of the platform; other projects' indexes in the
> manifest are not served, and stderr says how many. The served list is printed
> on stderr. The first database answers the call-graph tools (`find_callers`,
> `get_impact`, `get_neighbors`, `shortest_path`, `get_implementors`, `get_wiring`) and the doc
> listings; `find_symbol` searches every database (first database's symbols
> first); `get_symbol_doc`, `get_surface`, `get_slice` and `get_context_bundle`
> answer from the first database that declares the qname; `rename_symbol`'s
> dry-run proof reads the served library sections, but a write (`dry_run=false`) reads a library only when `library_db` is passed. A
> per-call `"db"` argument still answers from that one index only.

| Tool | Purpose |
|------|---------|
| `find_symbol` | locate a symbol by name/qname |
| `find_callers` | callers of a symbol, resolved through the call graph (a name match only when nothing resolves, said so); a site that takes the address is marked `[address]`, `"edge":"address"` in a `context` answer |
| `find_usages` | where a name is used (reads, writes, calls, type uses ...) in one of four scopes: symbol (default), project, group, everywhere (same words as `usages --scope`) |
| `find_by_doc_tag` | symbols carrying a given doc tag |
| `find_undocumented` | public symbols with no doc comment |
| `get_symbol_doc` | doc comment for a symbol; a method without a text of its own answers with that of the nearest base (`doc_source` = `inherited`, `inherited_from`); `project_notes` + `conditional_divergence` when the loaded indexes compile its unit differently |
| `get_impact` | transitive caller impact; `group` (a group of the manifest, a .groupproj, or `all`) asks several projects at once, as `impact --group`; `find_callers` takes the same `group` (2.8) |
| `get_neighbors` | call-graph neighbourhood within 1..3 hops (callers + callees), <= 200 rows, omitted count stated; `run_time: true` adds `run_time_links`: what the symbol starts by messages, timers, events, forms, threads, datasets |
| `shortest_path` | fewest-hop call path from `from` to `to` (same walk, path and `conditional` list as `call-path --json`: `conditional` names each call that runs only under a condition, 2.11); `found` false = no path within `max_depth`; `run_time: true` counts run-time links as steps and adds `links` |
| `get_exception_facts` | raise / re-raise / handler sites with their exception type, by routine (`target`) or type (`name`); same JSON as `exception-facts --json` |
| `get_implementors` | Interface report (`implementors/1`): implementing classes, answering methods per class, member call/use sites |
| `get_wiring` | Spring4D DI edges (impl class + lifetime + resolve-sites) and DFM event handlers, by interface or form name |
| `get_surface` | class surface (signatures) |
| `get_slice` | a symbol's source body |
| `get_context_bundle` | curated minimal context for a symbol (`full_surface` optional; `max_body_tokens` caps a whole type's method bodies, default 20000, 0 = every body; the served library stores bind the Library calls count by default, `library_db: none` turns that off) |
| `get_type_at_position` | resolve identifier at file:line:col |
| `lint` | run lint over a file/dir/project |
| `rename_symbol` | rename across the index (writes files) |
| `run_ast_checks` | syntax check without the compiler |
| `run_compile_check` | real compiler diagnostics |
| `check_init` | init-before-use verdict for a unit variable or field: SET / NEVER-SET / MAY-BE-UNSET (scaffold until the happens-before solver lands) |
| `find_unit` | which unit to add to `uses` for a symbol, with the edit (never applied); same JSON as `find-unit --json` |
| `search_text` | message / caption / SQL text search; same options and JSON as `query --text --json` |
| `outline` | what one file contains; same JSON as `outline --json` |
| `get_unit_usage` | who uses a unit, or what one file (`in`) uses of it; same JSON as `query unit-usage --json` |
| `find_callees` | what a routine calls; same JSON as `find-callees --json` |
| `index_status` | is the index up to date, and the command that repairs it; same JSON as `info --json` |
| `reindex` | incremental reindex of one project; writes the index, never a source file |
| `change_signature` | plan adding / removing / reordering one parameter and every call site; plan only (apply with `change-signature --apply`); same JSON as `change-signature --plan --json` |
| `safe_delete` | PLAN ONLY, never applies: preview (never apply) deleting a symbol that has zero references; returns the refactor-preview/1 document of `safe-delete` (preview) |
| `extract_method` | PLAN ONLY, never applies: preview pulling a statement run into a new method; returns the refactor-preview/1 document of `extract-method` (preview) |
| `extract_interface` | PLAN ONLY, never applies: preview an interface extracted from a class; returns the refactor-preview/1 document of `extract-interface` (preview) |
| `lazy_init` | PLAN ONLY, never applies: preview lazy initialisation of the fields of a unit; returns the refactor-preview/1 document of `lazy-init` (preview) |
| `narrow_param` | PLAN ONLY, never applies: preview narrowing a parameter type; returns the refactor-preview/1 document of `narrow-param` (preview) |
| `unwith` | PLAN ONLY, never applies: preview removing with blocks; returns the refactor-preview/1 document of `unwith` (preview) |
| `create_enum_helper` | PLAN ONLY, never applies: preview a record helper for an enum; returns the refactor-preview/1 document of `create-enum-helper` (preview) |
| `rename_unit` | PLAN ONLY, never applies: preview renaming a whole unit (`unit`, `to`, `project`, `also_projects` separated by `;`); a file with a new name has `moved_to`; `notes` name projects that keep the old name; returns the refactor-preview/1 document of `rename --kind unit` |
| `move_member` | PLAN ONLY, never applies: preview moving a unit-level routine, constant or type to another unit; returns the refactor-preview/1 document of `move-member` (preview) |
| `create_overload` | PLAN ONLY, never applies: preview an overload of a routine whose body calls the original; returns the refactor-preview/1 document of `create-overload` (preview) |
| `extract_superclass` | PLAN ONLY, never applies: preview a base class extracted from members of a class; returns the refactor-preview/1 document of `extract-superclass` (preview) |
| `datamodule_split_plan` | how a data module would split into smaller ones (plan only); same JSON as `datamodule split --plan --json` |
| `datamodule_split_preview` | PLAN ONLY, never applies: preview moving one part of a data module into a new module; returns the refactor-preview/1 document of `datamodule split --part N --preview-json` |
| `uses_audit` | Which uses entries of one file can move to implementation or go (candidates): the JSON of `uses-audit --format json` |
| `unit_cycles` | The circular unit groups: the JSON of `cycles --format json` |
| `call_tree` | The resolved call tree of a routine over several levels (`qname`, `direction`, `depth`, `calls_only`): the JSON of `callgraph --json` |
| `type_ancestors` | What a class or interface descends from or implements: the JSON of `query ancestors --json` |
| `helpers_of` | The class and record helpers of a type: the JSON of `helpers-of --json` |
| `border_links` | Which program sends a command constant and which one handles it, over a group of projects: the JSON of `query border-links --json` |
| `run_order` | What a program runs before `Application.Run` or after it, in order, with marks for threads nobody waits for and for units used after their end: the JSON of `run-order --json` |
| `find_deadcode` | Routines, methods and fields nothing in the index uses, candidates only (optional `kind`, `include_private`): the JSON of `find-deadcode --json` |
| `metrics` | Size and complexity of the project, its folders, units, classes and routines (optional `level`, `in`, `halstead`): the JSON of `metrics --json` |
| `happens_before` | Has event A happened before event B on every execution (`a`, `b` or `preset`): the JSON of `happens-before --json` |
| `flow` | What can run after a routine (`from`), also through window messages, timers and event properties; with `to` the shortest way there: the JSON of `flow --json` |
| `repair_order` | Where to start with many lint findings (optional `findings`, `top`, `in`, `since`, `coverage_db`): the JSON of `metrics --repair-order --json` |

> **Bounded and checked.** The newest tools (`find_unit` to `datamodule_split_preview`) run the verb itself, so the answer is the verb's own
> document. An array holds at most `limit` rows (default 100, at most 500) and about 100,000 characters; an object over that size keeps every member and loses the end of its longest lists; a
> note in the second text item counts the rows left out. A missing, unknown or wrongly typed argument is
> refused with `-32602`. Use these tools or the command line; do not open the `.sqlite` file. Which verb has
> which tool: `docs\wiki\MCP-CLI-Tools.md`.

> **MCP is a subset -- shell out to the CLI for the rest.** The newer
> analysis/report and docs verbs are **CLI-only**, *not* exposed as MCP tools:
> `reverse-calltree`, `deps-report`, `schema`,
> `uses-report`, `sql`,
> `document` / `document-all`, and everything in 2a/2b without a tool above. An
> MCP client that needs one of these should run `drag-lint <verb> ... --db <DB>`
> directly and read stdout.

Example MCP client config (Claude Desktop / Cursor style):
```json
{
  "mcpServers": {
    "drag-lint": {
      "command": "C:\\tools\\drag-lint\\drag-lint.exe",
      "args": ["serve", "--db", "C:\\path\\to\\_D-RAG\\MyApp.sqlite"]
    }
  }
}
```

> **MCP first, command line for the rest.** Use the tools when the server is registered (they
> take the same arguments as the verbs and answer with the same JSON); run `drag-lint <verb>`
> for a verb with no tool. A tool schema stays resident in the model's context, so a script
> that runs thousands of queries is cheaper on the command line.

---

**Which bodies need begin-end (2.18).** `missing-begin-end` (off by default) reports a body without begin-end that covers 4 lines of code or more and holds
two or more control words (if, else, for, while, repeat, with, try, case). `"thresholds": { "missing-begin-end": 2 }` lets a body hold two. `"params": {
"missing-begin-end": { "bodies": "all" } }` reports every single statement, `"compound"` a body that is itself an `if`, a loop, a `with`, a `try` or a
`case`; `if A then Exit;` is accepted. `lint --fix` follows the setting.

**The interface part of unused-global (2.18)** is judged only with `"params": { "unused-global": { "sections": "all" } }`. `rules --json` lists
a setting with fixed values with `"values"` in its `params` entry.

**Opposite style rules (2.5).** `missing-begin-end` and `redundant-begin-end` (both off since 2.11) ask for opposite
spellings of a one-statement body. In one run they never both fire: while `missing-begin-end` is enabled,
`redundant-begin-end` stands down, so with every rule on the bracketed body is the clean spelling. `rules --json`
says so with `"yields_to": "missing-begin-end"` on `redundant-begin-end` (the only rule that carries the field).
An "every off-by-default rule" enable list built from `rules --json` that should keep the default
no-brackets style leaves out each rule named by a `yields_to`. No other pair of shipped rules excludes each
other on one construct (2.5 sweep).

## 4b. AutoFix (`--fix`)

A subset of rules have a registered, mechanical quick-fix. `rules --json` marks
each with `"fixable": true`; the NAMING fixes (const-casing, type-name-prefix, ...) rewrite every use project-wide and need a `--db`; since 1.37.0 they are ON like every other fix (`"fix_opt_in"` is emitted for compatibility and is always false). The only brake is `"autofix_off": [...]` in drag-lint-lint.json (a batch run then says `not fixed because "autofix_off" lists them`; ONE finding asked for with `--fix-line L --fix-rule <id>` still wins). The retired `"autofix": [...]` key is read and ignored, with one stderr note. A rename the engine cannot prove complete is SKIPPED and counted, never written: `skipped (dfm-referenced): N` (a binary form file names the symbol; a TEXT .dfm `On* = Handler` row is rewritten with the .pas), `skipped (dfm-unindexed): N` (another text .dfm/.fmx in the unit's folder names the symbol, or the unit's own form names it in a row that is not an `On*` event row, e.g. `AfterScroll = Handler` or `object X: TFoo`: the index holds no reference there) and `skipped (with-block): N` (a field read bare inside a `with`). The dry run prints `rename: N symbol(s) across M project(s)` on stderr before `--apply` writes. `const-casing` renames word by word to the first `const_case` style (`StationType_Operator` -> `StationTypeOperator` / `STATION_TYPE_OPERATOR`) and asks the index first: a name that already exists makes it try the next style, and with none free it leaves the constant alone. The `confusable-identifier` warning (naming, on by default) reports two unit/class-level consts or vars whose names differ only by underscores. Apply them with `--fix`:

- **One finding:** `lint --in F --fix --fix-line L --fix-rule R --json [--apply]`
  (omit `--apply` to preview; `--json` reports `fixable`/`applied`/`preview`/`risky`, and
  `declined` + `decline_reason` when an atomic fix group was refused whole -- see below). `--fix-rule` takes ONE known rule: a list or an unknown id is exit 2 (2.12).
- **Whole unit / project:** `lint --in F --fix --apply` / `lint-all --fix --apply`.
- **Groups of one-statement arms (2.18):** the arms of one `case`, or of one `if` / `else if` chain, that hold at most one call, assignment or jump without a decision in it count as one decision together against the `cyclomatic-complexity` threshold. Other arms, `and` / `or` in conditions and ifs one after the other count in full. The message gives both numbers when they differ; JSON `metric`, `dl:ok` hashes, `metrics`, charts and the `Complexity:` fact still count every arm.
- **Generated units and `ide_required_units` (1.62):** a unit carrying a generator `DB-RAD` region marker with `hash=` is exempt from `cyclomatic-complexity`, `cognitive-complexity`, `god-class`, `duplicate-code`, `unit-too-large` and `method-too-long` (every other rule still runs). The config key `ide_required_units` (unit-name prefixes, default `cx`, `dx`; a given list replaces the default) names the units `unused-unit-in-uses` never reports when the sibling `.dfm` instantiates a `Tcx` / `Tdx` component.
- **Atomic fix groups:** a fix with several edits (a uses-clause move, `unused-unit-in-uses`) applies ALL-OR-NOTHING. Before any write every edit of the group is checked against the file as it is on disk; if one would not apply, the whole group is dropped and nothing of it is written. In `--json` such a finding has `"declined": true` and a `"decline_reason"` string (and `applied: false`); the text output ends `, N declined (...)` with a stderr note. Read `declined` before treating an unapplied finding as a bug.
- **Naming fixes in a batch run:** no flag is needed (`--fix-naming` is accepted and does nothing since 1.37.0); in a unit several project indexes own the rename covers every owner (the `rename-owners:` / `rename-project:` / `rename-target:` plan), and it prints `rename-local: <N>` on stderr for the single-project renames. Since 1.51.1 an `--apply` of naming renames goes through the compile gate and builds EVERY owner project of the plan (the `--project`, or the project of a DB at `<dir>\_D-RAG\<base>.sqlite` -> `<dir>\<base>.dproj`); a `--db`-only run (the IDE form) is gated by the DB's project instead of being written unbuilt. The IDE's Fix all in unit sends it on BOTH runs -- the preview (no `--apply`) and the apply; only the apply waits for the user's confirm.
- **A uses clause inside a `{$I}` include** is indexed on the HOST (`unit_uses.origin_path` = the .inc, `include_line` = the directive's host line, start/end coordinates inside the .inc). Graph answers include it; no editor edits it: `cycles --fix`/`--plan`, `uses-fix`, `find-unit`, `create-enum-helper` and `rename` refuse or skip with kind `uses-in-include` and name the .inc. Lint findings about such an entry sit on the `{$I}` line, message suffix ` (in include <Name.inc>, line <n>)`.
- **`cycles --plan` / `--fix` refusal kinds (1.50):** besides `uses-in-include`, a symbol DECLARED in an include of a unit and a reference WRITTEN in one count for that unit (the plan names the .inc and its `{$I}` site and keeps the uses entry they need) and a cut that would have to edit the include is refused `declaration-in-include` / `reference-in-include`. An `init-order` edge of a 3+-unit cycle is no longer refused when every program's uses order proves the declaring unit initializes first: the plan prints a `- init order:` proof line and `--causes --format json` adds `fix.edges[].init_order`; a two-unit cycle stays refused ("whatever the .dpr order") and every other init-order or base-class refusal (E2033 var/out parameter, function result, E2010 generic argument, ref-counted ancestor) names its reason. The metaclass hand-over is labelled `metaclass hand-over` in the edge list and `Fix it`; its JSON `recipe` id stays `routine-inversion`. Lint rule `cycle-edge-in-include` (lint-all) reports a uses entry or declaration a cycle runs through that is written in an include.
- **certain / possible (2.4):** every `unused-unit-in-uses` and `uses-movable-to-implementation` finding carries `"certainty"` in `--json`. `certain` = `--fix` removes / moves it; `possible` = the message says `POSSIBLE ... (<code>: <evidence>; ...)` and no fixer touches it. Codes: `init-effect` (initialization / finalization / class constructor reaches another unit), `registration`, `dfm-streamed`, `resource` (`{$R}` other than the form file), `inactive-branch` (an unparsed `{$IFDEF}` branch names the unit or an export), `include-not-found` (an include file of the unit was not found and can name anything, 2.11), `init-order` (the host has its own initialization); for a move also `interposer` and `shadowing`. An unused unit still linked through another uses edge of the project is `certain`. `unused-unit-in-uses` is a `warning` in both categories; the move rule stays a `hint`.
- **A cycle is fixed by a verb, not by `--fix`:** `circular-uses` (off by default since 2.13, `--enable circular-uses`) stays `"fixable": false` in `rules --json`. `lint <file> --db <db> --format json` reports it on EVERY unit of a cycle -- at the file's first uses entry that names another unit of the cycle (implementation section preferred), with the lint-all message -- and adds `"fix_hint": "cycles --fix --project \"<X.dproj>\" --db \"<db>\" --unit <stem>"` (the `--project` given to `lint`, else that placeholder). `lint-all` keeps one finding per cycle, anchored on the SAME line as `lint` (the first unit's intra-cycle uses entry, no longer `:1:1`), with no `fix_hint` -- but its message, like `lint`'s, now ends with ` fix: drag-lint cycles --fix --project <X.dproj> --unit <stem>`. The IDE's Diagnostics tree offers *Fix this cycle (dry run)...* and *Apply cycle fix...* on that row, and on its top row for the open unit whether or not the rule is on.
- **Raise sites:** `lint <f> --db <db> --fix --fix-rule raise-bare-exception [--apply]` rewrites `raise Exception.Create('msg')` to the generated class for that message and adds the exceptions unit to `uses`. Requires `exceptions-sync --apply` to have run AND the index to be refreshed -- the class NAME is read out of the generated unit, never re-derived, so a rename survives. It SKIPS any file testing the class exactly (`ClassType = Exception`, `ClassNameIs('Exception')`), because narrowing a raise would break that test, and it says which.

**Batch fix respects the active rule set.** `--fix` applies quick-fixes only for
findings from *enabled* rules. A rule disabled in `drag-lint-lint.json` (its
`"disabled"` array) or via `--disable` is filtered out **before** the fix stage,
so its findings are neither reported nor fixed. Enabling/disabling a rule
therefore also controls whether it participates in batch autofix. (The separate
per-rule "auto-fix" checkbox in the IDE is a save-time auto-apply preference, not
the batch gate.)

**Risky fixes.** Most fixes are behaviour-preserving (they rewrite redundant code
to an equivalent). One rule -- `off-by-one-count` -- is behaviour-**changing**: it
assumes `for I := 0 to List.Count do` is a bug and rewrites the bound to
`... - 1`. Its fix is still applied by `--fix`, but the `--json` output flags it
`"risky": true` and the text preview prints a `[risky]` note. Review a risky fix
before trusting it in a batch apply -- a deliberately-inclusive loop would break.

### Naming-convention autofixes (on by default since 1.37.0)

The naming rules can also rewrite the offending identifier -- and every reference
to it -- through the rename engine. They are **on by default** like every
other fix; list a rule in the `autofix_off` array of `drag-lint-lint.json` to
withhold it. All are **dry-run unless `--apply`**. Two phases:

- **Phase 1 -- case-only (safe).** `method-pascalcase`, `local-var-casing`,
  `const-casing`. Re-cases the identifier only (`runjob` -> `RunJob`); no new
  characters. Every synthesized rename is collision-checked and skipped if
  unsafe. (Shipped v0.96 -- see the CHANGELOG.)
- **Phase 2 -- prefix-adding.** `field-name-prefix`, `param-name-prefix`,
  `type-name-prefix`. Adds the missing convention prefix (`client -> FClient`,
  param `x -> pX`, `myclass -> TMyClass`). (Shipped v0.97.)
  - `param-name-prefix` is **fully safe**: routine-local scope, pure-AST, with a
    collision guard that skips if the prefixed name already exists in scope.
    Since 1.52.2 the rule is ON by default (accepted prefixes `param_prefixes`,
    default `p`, `A`; `FName` always reported; typed Hungarian prefixes accepted
    while `param_hungarian` is `allowed`; since 2.6 the prefix may be set off with an underscore, `p_Code`; 1.54.0: the names in `param_exempt`, default `Value`, `Source`, `Owner`, are exempt). The fix is OPT-IN (owner 2026-11-20): it runs only when the run names the rule (`--rule`, `--enable` or `--fix-rule param-name-prefix`), never in a blanket `--fix --apply`. It adds `param_prefix` (default
    `p`; `FName -> pName`) at decl + impl header + body, and DECLINES with a note
    for virtual/override/abstract/message methods, interface-type methods and
    non-private methods of a class that implements an interface.
  - **Caveat -- review the diff for `field-name-prefix` / `type-name-prefix`.**
    These rely on the reference index, which does **not yet** capture
    `Self.`-qualified field uses or type-annotation references, so those
    occurrences may be left unrenamed. `--fix` on either rule emits a **stderr
    warning** telling you to review the resulting diff before committing. The `--fix-naming` rename uses the letter the finding reports; an index-gap finding is never auto-fixed.

Switch an autofix off by adding its rule id, e.g. in `drag-lint-lint.json`:
```json
{ "autofix_off": ["method-pascalcase", "param-name-prefix"] }
```
See the **v0.96 / v0.97** CHANGELOG entries for the full behaviour notes.

Name the time functions a project uses on purpose with `accepted_time_source` (a string or an array of strings, read by
`local-time-as-instant`): with `Now` in it stored and sent local times are accepted, any other name is what the message
recommends:
```json
{ "enabled": ["local-time-as-instant"], "accepted_time_source": ["Now"] }
```

The font rules (`font-needs-windows-11`, `font-needs-office`, `font-is-optional-in-windows`, `font-not-from-windows`,
`font-file-shipped`; all OFF) read three more keys: `lowest_windows` (10 or 11), `office_installed` (true or false) and
`allowed_fonts` (a string or an array: font names and font files, a `*` at the end is any rest). See `docs\wiki\font-rules.md`.

```json
{ "enabled": ["font-needs-windows-11", "font-needs-office"], "lowest_windows": 10, "allowed_fonts": ["Acme Sans"] }
```

### A naming fix in a unit several projects compile (1.29.0)

A unit can be a member of several project indexes (a shared `Basics.pas`
can be in four). A naming fix there renames the symbol in EVERY owning project, or
in none:

- **Owners are found by FULL PATH** in every DB the manifest lists for the
  platform (project and library), case-insensitive -- never by unit name, so
  another project's own copy of `BASICS.PAS` is not an owner.
- **A stale owner is reindexed first -- by `--apply` only** with
  `index --project <proj> --db <db>` (incremental: only changed files are
  re-parsed). The PREVIEW (no `--apply`) never reindexes: it reports the owner
  `index=stale (<n> changed file(s))` and plans on the index as it is, so its
  counts are provisional; the apply re-plans after reindexing. One that cannot
  be made fresh, a folder DB (no project file), a DB that exists but cannot be
  opened, or a manifest that did not load completely makes the rename
  UNVERIFIED. A configured DB whose FILE does not exist is "no index": not
  checked, never blocking, named on `rename-unindexed: <section> (<db>)`. A library
  owner refuses it ("a library unit is not project code").
- **Per-row freshness cannot see a row that is ABSENT**, so a project owner is
  also checked against its project file. An index stamped with ANOTHER
  project's `project_tag` is that project's closure: UNVERIFIED in a preview
  and an apply alike, never reindexed (`index was built from project <tag>,
  not <X>.dproj -- rebuild it: drag-lint index --project <pf> --db <db>
  --rebuild`); an empty tag (an index built before the stamp) is no mismatch.
  A member the `.dproj` (DCCReference) or `.dpr` (uses) declares that exists on
  disk but has no files row makes the owner stale (`<n> project member(s) not
  in the index: <paths>`): the preview plans on it as is, the apply reindexes
  it, and a member still missing afterwards is UNVERIFIED with the rebuild
  hint. Units the closure reaches only transitively are not checked.
- **One new name, free in every owner** -- the first candidate style no owner
  already declares; the edits of all owners are merged and exact duplicates
  dropped (the shared declaration is rewritten once).
- **Single finding (`--fix-line` + `--fix-rule`) is all-or-nothing:** any
  conflicted or unverified owner writes nothing and ends with
  `autofix: rename refused -- <project>: <reason>[; ...]`. **Batch** (`--fix`
  without `--fix-line`) drops only the unsafe renames and applies the rest.
- **Write-time check:** just before writing, every edit of a rename is
  re-checked against the file on disk; one that no longer matches drops the
  WHOLE rename (`rename-dropped-at-write:`), never part of it.

Output (only for a unit with 2+ owners, or when ownership is unknown -- a
single-project unit prints what it always did plus any `rename-unindexed:`
lines, and is refused when the manifest or an existing index cannot be read):

```
rename-owners: 4 of 37 indexes
rename-project: MyApp index=fresh
rename-project: MyAppTests index=reindexed      (apply; a preview says index=stale (<n> changed file(s)))
rename-project: TEST_X index=unverified (still stale after reindex: <file> -- ... rebuild it: ... --rebuild)
rename-project: MyAppTests index=unverified (index was built from project MyApp, not MyAppTests.dproj -- rebuild it: ...)
rename-project: TEST_Y index=stale (1 project member(s) not in the index: <file>)   (preview; the apply reindexes;
                                            a "member" is any .pas of the compile closure, transitively used units
                                            included -- one still missing after the reindex refuses the rename)
rename-unknown: <db>: <reason>             (a DB that exists but could not be read, or the manifest)
rename-unindexed: <section> (<db>)         (a configured DB whose file does not exist: not checked)
rename-target: L48 Lot_Notes -> LotNotes apply MyApp=3 MyAppTests=1
rename-target: L52 Other_X -> ? dropped project MyAppTests: name OtherX already declared in uFoo
rename-dropped-at-write: Lot_Notes -> LotNotes <file>:<line> (stale)
autofix: rename refused -- <reason>        (single finding only; always the LAST autofix: line)
```

`--json` keeps stdout one document (the `rename-*` lines go to stderr) and adds
`"projects": [{"name","index","refs"}]` and `"dropped_reason"` per finding.
With `--fix-naming`, `rename-local: <N>` (stderr) counts the single-project
naming renames. A naming fix the stale index cannot place says
`autofix: 0 fixable finding(s), N skipped (stale index) -- reindex: drag-lint index --project "<proj>" --db "<db>"`
-- never `no fixable findings`, and never a folder reindex hint.

IDE: Fix it and Fix all in unit run the preview first. For 2+ owners,
unknown ownership, or any `rename-unindexed:` line, a confirmation lists every owning project with its index
state and reference count, the renames (capped at 10), what will NOT be renamed,
that stale indexes will be reindexed before writing (when any is), and that
only projects with a drag-lint index were checked (naming configured ones with
no index built: `Not checked (no index): <section>[, <section>] -- projects
without a drag-lint index may still compile this unit.`); it defaults to No,
and No writes nothing. Any `rename-unindexed:` line brings up that confirmation
for a single-owner unit too (Fix it and Fix all), since a project with no index
may still compile the unit. Fix all otherwise confirms a single-project batch of renames
(`Rename N identifier(s) in <project>?`). A refusal shows on the Diagnostics
root row. Wiki: `Multi-Project-Rename`.

### Naming your exceptions unit (`raise-bare-exception` gets specific)

Tell drag-lint which unit owns your exception classes and `raise-bare-exception`
stops saying *"raise a specific subclass"* and starts naming **which** one:

```json
{ "exceptions": { "unit": "MyApp.Exceptions" } }
```

The `unit` key is **optional** -- it defaults to `uExceptionDefinitions`, so
`{ "exceptions": { } }` turns the feature on. Omitting the **block** is the off
switch, and that asymmetry is deliberate: the enrichment costs an extra AST walk
per linted file, so a project that never opted in must pay nothing.

Each finding then reports either `EInvoiceNotFound already covers this message
-- raise it instead.` or, when nothing covers it, the class that SHOULD exist:
`No existing exception class covers this message -- add EDiskQuotaExceeded to
MyApp.Exceptions.`

The generated name is derived from the message text and is **stable**: the same
message always yields the same name, and one message is one class no matter how
many sites raise it. Two DIFFERENT messages that would collide on a name are
separated by a numeric suffix. Runtime data never reaches a name -- format
specifiers and control-string parts are stripped -- and a leading
`TSomeClass.SomeMethod:` or `TSomeClass.SomeMethod ERROR` context prefix is
dropped, so a message that names its own call site does not put the whole call
path in the type name. A message with no nameable words (a bare variable, or a
pure control string) is **skipped by the namer, not by the rule**: the finding
still fires with the plain text, because inventing a name for a contentless
message would be the same unactionable advice this rule exists to fix.

A class's "message" is the literal at its own `raise` sites -- a declaration
carries no message -- and matching is **normalized** (casing, punctuation and a
short stopword list), so `'Invoice not found'` and `'Invoice was not found'`
resolve to the same class rather than inviting two near-duplicate classes.
Messages are read from the **AST**, so a doubled-quote escape or a `raise` split
across lines is handled; concatenations contribute their static prefix.

**Omit the block and nothing changes** -- the message is exactly what it always
was, and the extra AST walk is skipped rather than filtered.

---

## 4c. Writing code that passes the linter first time

Two companion documents, both meant to be handed straight to your agent:

- **[`docs/AI-CODING-CONVENTIONS.md`](AI-CODING-CONVENTIONS.md)** -- the naming,
  documentation, resource-handling and encoding conventions **stated as the rule
  ids that enforce them**, so what the agent is told and what the linter checks
  are the same thing. Paste it into your `CLAUDE.md` / `AGENTS.md`. It also
  points at **YADF** for layout: drag-lint owns semantics, YADF owns formatting,
  and code satisfying both needs no style review.
  Keep it in step with any naming-config change **in the same commit** -- a
  convention doc that drifts from its rules is worse than none, because the
  agent follows it confidently while the linter disagrees.

- **The `relint` skill** (`skills/relint/SKILL.md`) -- the full
  `reindex -> autodoc -> reindex -> lint-all` loop as a repeatable measurement,
  with a timestamped result file and a per-rule classification. Use it to
  re-baseline a project, and to harden the rules: each pass should leave the
  LINTER sharper, not only the code cleaner.

  Its preflight exists because each check has silently ruined a real run:
  `index --all` resolves its manifest **relative to the exe's own directory**,
  so an exe with no `drag-lint.json` beside it indexes **nothing**, prints
  nothing, and **exits 0** -- every downstream number then measures a stale
  database while reporting success.

### The flags that decide what a lint run reports

These are the CI/config contract, and an agent that does not know them will
either miss rules or fail a build on the wrong threshold:

| flag | what it does |
|---|---|
| `--enable id1,id2` | turn named rules ON for this run, over their catalog default. **Some rules ship OFF because they flood on LEGACY code** -- `magic-literal`, `multiple-statements-per-line`, `commented-out-code`. That is a property of the old code, not of yours: code written today should pass them, so pass `--enable` when linting NEW work and hold it to the whole standard. |
| `--profile <name>` | apply a named rule profile from `drag-lint-lint.json` instead of listing ids by hand; built-in: the compliance profiles (cwe, cert, misra, cwe-top25) and the house-style profiles of `rules\house-profiles.json` (`style`: the twenty-three rules of style that were on by default before, ten until 2.10 and thirteen until 2.11; `dl-house`, the generic `compact-house`, or `legacy` (2.10) for old programs: no rules of pure style; `"profile": "legacy"` in `drag-lint-lint.json` = for every run; `dl-house`: style rules the house does not follow off, `params` missing-begin-end allow-same-line / nil-comparison prefer=equals). |
| `--codepage <number\|system>` | (index, 2.13) the code page of the source files without a byte order mark that are no UTF-8, for this run, `1251` for example; default: the settings `source.codePageFiles` / `source.codePage`, `DCC_CodePage` of the .dproj (`--codepage:` in its `DCC_AdditionalSwitches` goes before it), `--codepage:` of the .cfg, else 1252. Only files whose page changed are parsed again; a run says `code-pages= 1251 (dproj): 212 files`. Commands that write leave a file alone that is declared in a page other than the one of Windows |
| `--code-pages` | (info, 2.13) list the files of each `--db` that are neither ASCII nor UTF-8 with their page, what decided it and what the bytes look like; also in `--json` (`code_page_files`) |
| `--target-compiler <ver\|auto>` | (index, 1.39.0) the Delphi the PREPROCESSOR describes -- VER<N>0, CompilerVersion, RTLVersion; default: the `--project` .dproj ProjectVersion (`index --all`: each section's own .dproj, also in `--jobs` children), then the installed RAD Studio, then 37; a non-37 target adds `cv=<N>` to the indexer fingerprint. (index, 1.42.0) the library path, platform list, IDE Environment Variables and `$(BDS)` come from that Delphi's BDS key: units only its Search Path names join the closure; key not installed = 37.0 plus `note: library path: ...` (and `library_path` in the `index --project --json` summary, `used_bds` in `index --all --dry-run --json` and `reconcile-project --json`). No target = no change. (lint / lint-all / rules, 1.38.0) the oldest compiler the code must compile on: `13`, `12`, `10.4`, `XE7`, a CompilerVersion (`36`) or `auto` (the `.dproj` ProjectVersion, with `--project`). Modernize findings whose advice needs a newer compiler are not reported (`is-not-operator` / `ifthen-to-if-expression` 37, `unreadable-literal` 35, `pos-for-contains` Contains 24, `nonminimal-bool` `not in` 37); the inline-`var` fixes (33) keep the finding and skip the edit. Since 2.8 `rules\compiler-needs.tsv` says this for every rule: silent, other message text, or no repair below its compiler. (index, 2.8) a `.dpr` / `.dpk` without a `.dproj` keeps the compiler its index was built for. Config key `"target_compiler"` (profile-overridable); the command line wins; default 37 changes nothing. An unknown token or an unmappable ProjectVersion exits 2. Sidecar keys `needs_compiler` / `compat_since`: rules/README.md. |
| `--fail-on <level>` | the exit-code threshold -- `error`, `warning`, `info`, `hint` or `none`. **Without it, ANY surviving finding exits 1** (a single hint included; the same as `--fail-on hint`) and only a clean run exits 0. `--fail-on error` makes a build gate that ignores warnings; `--fail-on none` always exits 0, which is how to run lint as a pure REPORT. |

**ON by default, new in 1.34.1:** `line-too-long` (structure, warning) flags any line over 1020 characters -- dcc64 37.0 compiles such a line only at some file offsets (F2069). Split the line, or review it with `dl:ok`.

---

## 5. Warnings (please read)

- **Stability.** The command line and the MCP tools are the supported interface, and they only
  grow: a command, an option or a tool is not removed, and does not change its meaning, without
  notice in CHANGELOG.md. Commands marked experimental can still change. The index file is an
  internal format: documented (docs\INDEX-SCHEMA.md), but it may change between versions, so do
  not read the file directly. A query for the `sql` command may need a change after an update.
- **Windows only.** Built for RAD Studio 13 / Delphi 13; the grammar targets
  modern Delphi (also parses DFM and Firebird SQL).
- **Paths are absolute.** The index stores absolute file paths; jump-to-source
  and `uses` resolution assume the code is where it was indexed.
- **Re-index after big changes** (or use `--watch`); a stale index gives stale
  answers.
- **Writing commands** (`rename`, `generate-docs`, `format`) modify your source
  -- keep it under version control / back up first.
- **Symbol-level "who calls THIS exact overload"** is matched by name and can
  be approximate for common/overloaded names; unit-level uses (`resolve-uses`,
  uses-clause data) are exact.

---

## 5b. Configuring drag-lint (GUI)

Everything above is driven by CLI flags, `drag-lint-lint.json`, or the
manifest (`drag-lint.json` / `.drag-lint.json`). If you (or the human you're
pairing with) are inside RAD Studio with the drag-lint IDE plugin installed,
the same settings have a GUI companion:

- **Tools > Options > Third Party > drag-lint** (or **drag-lint > drag-lint
  Options...** from the plugin menu) -- four pages: **General** (exe path, DB
  path template, workspace mode, auto-compile), **Indexer** (auto-index,
  auto-reindex on save, scan-libraries, extra index DB paths,
  include library DB), **Linter** (diagnostics toggles + inline markers,
  and **Max return cases** for AutoDoc's `<returns>` enumeration -- manifest-
  backed), **Editor** (hover, completion, signature help, code lens).
- **Project Manager right-click a project > "drag-lint: Project Rules..."** --
  activates that project and opens the drag-lint dock's Lint Options tab,
  which edits that project's `drag-lint-lint.json` (the same file `lint`/
  `lint-all` read via `--config` or auto-discovery).
- **Editor right-click a symbol > Uses & Dependencies > "Reverse Call Tree
  (who calls this, N-deep)..."** -- runs `reverse-calltree` for the symbol
  under the cursor and opens the text tree as a new editor buffer.
- **drag-lint menu > "Reverse Call Tree (clickable, Messages window)"**
  (also bound to **Ctrl+Alt+K**) -- runs `reverse-calltree` for the symbol
  under the cursor and posts each node as a clickable row in the IDE Messages
  window; double-click a row to jump straight to that call site. (No editor
  right-click submenu entry for this variant -- RAD Studio 37 exposes no
  supported OTA API for the editor's context menu, so the keybinding and top
  menu are the entry points.)
- **drag-lint menu > "Call Graph (Butterfly)..."** (also bound to
  **Ctrl+Alt+B**, and reachable by right-clicking a symbol in the Structure
  tab > "Show in Call Graph") -- opens the dock's Call Graph tab and renders
  callers above / callees below the symbol under the cursor as a navigable
  tree; double-click a node to jump to file:line. IDE-only: it calls
  `reverse-calltree` twice (once per direction) under the hood and adds no
  new CLI verb of its own.

These pages only matter for interactive/IDE use; a CLI-only agent workflow
never needs them -- the CLI reads the same backing files directly. One
exception to note: the dock's saved naming presets (`naming.presets` in
`drag-lint-lint.json`, added v0.99) are IDE-written and IDE-read only -- the
CLI does not yet consume that key.

## 5c. Environment variables (diagnostics)

These are **not CLI flags**; `--help` lists every one in its closing **Environment variables** section (one table, guarded against drift). They exist for
diagnosing the engine itself; none of them changes which findings you get,
except where noted. All are read once per process.

| Variable | Values | What it does |
|---|---|---|
| `DRAGLINT_PROFILE` | `1` | Prints a phase-by-phase timing breakdown to **stderr** at the end of a run (per-rule seconds, the flowchecker sub-breakdown, and the five `oracle ...` rows with call/miss counts). Findings and `--output` are unaffected. |
| `DRAGLINT_VERIFY_GEN` | `1`, `break` | Self-check for the per-block gen-set memo in definite-assignment. `1` recomputes each memoised transfer directly and raises `EDefAsgnGenMismatch` on disagreement. `break` corrupts the checked value first, so the check MUST fire -- the positive control. Costs roughly what the memo saves. |
| `DRAGLINT_VERIFY_ORACLE` | `1`, `break` | Self-check for the store-lifetime **flow-oracle** memo (owns, param-mode, record-def, record-type, managed-type). `1` recomputes every cache hit through the uncached path and raises `EFlowOracleMismatch` on disagreement; `break` corrupts the cached answer first so the check is SEEN to fail. Use it after changing anything those oracles read. |
| `DRAGLINT_DEBUG` | `1` | Extra internal tracing to stderr. `lint <file>` prints one `[lint-checker] <name>` line per heavy checker it enters (`type-aware`, `flow`, `with-hiding`, `project-rules`, `used-unit-resolvable`, `class-metrics`, `library-store`) -- how to see that a `--rule` run skipped the ones that cannot emit that rule. |
| `DRAGLINT_FIXDOC_TRACE` | `1` | Traces the doc-fix/autodoc rewrite path. |
| `DRAGLINT_NO_CLOSURE_CACHE` | `1` | `index --project` walks the compile closure cold: the stored per-unit scans (table `closure_cache`: each unit's uses names and include files, valid while the unit, every include file its scan read and the define profile / search path are unchanged) are neither read nor written. Diagnostic only -- slower (1.52.1). |
| `DRAGLINT_NO_SCOPED_PURITY` | `1` | The `purity` stage re-derives every routine, also after a scoped resolve pass. Unset, an incremental index re-derives only what the pass can have moved: the routines of the rewritten files, the routines around a ref whose binding changed, the methods of classes whose own or inherited members can have moved, and every transitive caller of those (1.52.1, GitHub #18); the `resolve: purity scope --` line says how many. Diagnostic A/B switch: the database is the same either way. |
| `DRAGLINT_NO_SCOPED_RESOLVE` | `1` | Disables the scoped call-resolution pass (falls back to the whole-index pass). Diagnostic only -- it is slower and can change resolution. |
| `DRAGLINT_NO_SYMBOL_ID_REUSE` | `1` | `index` writes a re-parsed file the 1.52 way: its symbols are deleted and inserted with new ids instead of being matched and rewritten in place. Same rows apart from the ids and the few bindings a 1.52 incremental run leaves stale. Diagnostic / roll-back -- slower (1.53.0). |
| `DRAGLINT_NO_FILE_FACTS` | `1` | Turns off the readers of the schema-v24 file-fact tables (`dfm_objects`, `file_includes`, `pp_regions`) and uses the text scans they replaced. Today: `convert-apply` finds the declaring ancestor of an inherited component from `dfm_objects` when the index is current for that `.dfm` (same bytes out either way); `forms-csv` and `menu-tree --with-dfm` build each form's `.dfm` tree from `dfm_nav_nodes` / `dfm_nav_props` under the same rule (`[dfm-nav] table|text <file>` with `DRAGLINT_DEBUG=1`). Absent tables, a stale `.dfm` or an empty table fall back to the scan on their own; with `DRAGLINT_DEBUG=1` each lookup prints `[dfm-facts] table|text <file> <name>` to stderr. From 1.50 `forms-csv`'s `.dfm` Caption / Action / shown-on-create reads also answer from `dfm_properties` under the same rule (`[dfm-props] table|text <reader> <file>`). |
| `DRAGLINT_NO_SCOPED_RECEIVER_CLOSURE` | `1` | Switches off the scoped resolve pass's receiver-side closure (150-RS2 (6): a call edge whose receiver type lives in an evicted file is put back in scope) to test whether it is wrong; the widening still runs. Diagnostic only (1.50). |
| `DRAGLINT_SCOPED_LOCAL_NAMES` | `1` | Puts local / parameter names back into the scoped resolve pass's name scope (the scope before 1.52.1, GitHub #18: they bind only inside their own file, so they are left out unless a changed file hosts or is an include) to test whether leaving them out is wrong. Diagnostic only -- slower (1.52.1). |
| `DRAGLINT_PP_TRACE` | `1` / `true` / `yes`, or a path | Preprocessor trace (directive evaluation and the define source per file, from the indexer and `ifdef-undefined`). `1` / `true` / `yes` (any case) write `%TEMP%\drag-lint-pp-trace.log` and print one NOTE naming it on stderr; any other value is the trace file's path; unset or empty = off (1.50; before, `1` created a file named `1` in the cwd). |
| `DRAGLINT_SCOPED_RESOLVE_ADDITIONS` | path | Writes the call edges the scoped pass ADDED, for A/B work. |
| `DRAGLINT_SCOPED_RESOLVE_REMOVALS` | path | Writes the call edges the scoped pass REMOVED, for A/B work. |
| `DRAGLINT_RULE_CACHE` | `0` | Turns off the `lint <file>` whole-graph rule cache (circular-uses, enum-helper-separate-units, duplicate-global-decl served from disk; `index --project` warms it). Off = computed live every run, as before 1.30.1. Under `DRAGLINT_PROFILE` every lint prints `rule-cache: hit / miss (<why>) / written / skipped (<why>)`. |
| `DRAGLINT_RULE_CACHE_DIR` | path | Where cache entries live (default `%LOCALAPPDATA%\drag-lint\cache`, one `rules-<hash>.json` per project index). The folder keeps the 500 entries used last, none older than 30 days (2.8). Tests point it at a scratch folder. Deleting the folder is always safe. |
| `DRAGLINT_MANIFEST` | path | Explicit `drag-lint.json`, honoured in both layouts; `--manifest <path>` sets it for the run and its children. A missing file answers with no sections and never falls through to another manifest. Tests use it to stay away from the real manifest. A local `.drag-lint.json` that declares `"indexes"` still outranks it for the indexes block (1.67: replaces, never merges). |
| `DRAGLINT_SHADOW_NOTED` | any value | Internal (1.67): `index --all --jobs N` sets it before it spawns its workers, so the "local `.drag-lint.json` replaces the manifest" note prints once, in the parent. Any value silences that note. |
| `DRAGLINT_LAYOUT` | `v1` | Installed layout v2 is the DEFAULT since 2.1 (unset or `v2`): manifest lookup adds `%APPDATA%\drag-lint`, the fatal log goes to `%LOCALAPPDATA%\drag-lint\logs`, a roaming manifest without outDir puts DBs in `%LOCALAPPDATA%\drag-lint\library`. `v1` (or any value other than `v2`) keeps the flat layout beside the exe. Moves nothing by itself. |
| `DRAGLINT_MIGRATE_NOTED` | `1` | Silences the layout-v2 note "run drag-lint manifest migrate --apply" (printed once per manifest per machine, recorded in `%LOCALAPPDATA%\drag-lint\migrate-noted.txt`, while a v2 engine still reads the exe-side `drag-lint.json`); the engine sets it after the note so its children stay quiet. |
| `DRAGLINT_RULE_CACHE_WARM` | `background` / `wait` / `off` | The default of `index --rule-cache-warm` (the flag wins; a bad value exits 2 naming the variable). `background` returns at once and warms in a detached process that keeps the index open until it ends. |
| `DRAGLINT_NO_BUDGET` | any value but `0` | Turns the per-rule lint time budget off for the whole process, like `--no-budget`. |
| `DRAGLINT_HOVER_SETBY_MAX_SECONDS` | number > 0 | Wall-clock cap of the hover `Set by` / check-init part (1.52; overrides the built-in default). |
| `DRAGLINT_HOVER_SETBY_MAX_ROUTINES` | whole number >= 1 | Routine (CFG) budget of the hover `Set by` part (overrides the built-in default). |
| `DRAGLINT_HOVER_TIMING` | `1` | LSP: one `hover-timing <section> <ms>` line per hover section on stderr -- the measurement behind which sections a deferred hover answers later. |

Schema 25 (1.50) adds two file-fact tables, both additive (absent on a schema 23 / 24 index, where readers fall back to the text): `dfm_properties` -- every property assignment of a text `.dfm`, with `object_ordinal` -> `dfm_objects`, `value_text` / `value_kind` and span; `comment_facts` -- one row per comment of a `.pas` / `.dpr` / `.dpk` / `.inc` / `.pp` / `.lpr` file (directives excluded, strings honoured: kind, text, offsets, `anchor_kind` end-of-line / next-declaration / statement / block, `anchor_symbol_id`). In 1.50 the DocInsight / `dl:ok` / `dl:bk` consumers still scan the text; `run_comment_facts_parity.ps1` proves the table equal to them. Columns: `drag-lint schema` and `docs\wiki\Index-DB-Schema.md`.

The two `VERIFY_*` pairs follow one rule that is worth stating: a verifier that
has never been observed to fail is indistinguishable from one that was never
wired up. That is why each has a `break` mode, and why the guards that use them
(`tests\autotest\run_defasgn_gen_memo.ps1`,
`tests\autotest\run_flow_oracle_memo.ps1`) assert BOTH that a clean run is clean
and that an injected fault is caught.

Guards under tests\ run under **pwsh 7** (pwsh -File ...), never Windows PowerShell 5: the engine prints a banner on stderr that PS5 turns into a terminating error under $ErrorActionPreference = Stop. The battery itself is a compiled program (`tests\battery.bat` builds and starts it) and refuses (exit 2) when it has a script runner to start and finds no pwsh.exe.

**Battery tiers (1.68).** `tests\battery.bat` runs the RELEASE tier by default: the fast, deterministic checks.
`tests\battery.bat --tier weekly` runs the rest -- GUI drivers, runners that need a real project or library DB, python or node, load / soak /
scaling guards, lint-all with extra rules over 15 s, and every runner measured at 20 s or more; `tests\battery.bat --tier all` runs both.
The tester (`DLTester1.exe`) is PINNED to release whatever its time; a pin carries its reason in the tsv. There is no special rule for dcc-building runners.
The tier is data: `tests\battery-tiers.tsv` (runner, tier, reason, seconds), regenerated by
`tests\battery.bat tiers` (`tests\battery.bat tiers --add-missing` for a new runner; exceptions and pins in `tests\battery-tier-overrides.tsv`).
The test `DLT.T4cs1.BatteryTierGuard` fails on an unlisted, duplicated or stale runner and on an empty weekly tier.
Release checklist: step 4 of `tools\publish-release.ps1` runs `tests\battery.bat --tier release`;
the weekly tier runs Sunday 01:00 on the INT tip (or main between releases), plus one weekly run on the INT tip the day before
each freeze; its reds are triaged before the freeze. 1627 runners are release, 438 weekly (1.68 timings: release ~248 min
serial, ~165 min with `tests\battery.bat --skip-verified <file>`; weekly ~382 min).

## 6. Bonus: the graph viewer (optional, experimental)

There is a companion **standalone VCL graph viewer** over the same index:
**[Delphi-RAG-Lint-Graph](https://github.com/Alexl-git/Delphi-RAG-Lint-Graph)**.
An interactive symbol graph with drill-in, a left **Structure panel** (units ->
interface/implementation -> types/consts/routines, initialization/finalization,
uses / used-by), symbol search, and click-to-jump into a running RAD Studio (via
a named pipe). Separate and even-more-experimental -- feedback welcome there too.

## 7. Report questions (charts)

Pictures (`ask`, `site`) run Graphviz `dot.exe`, found in this order: env `DRAGLINT_DOT`, the settings.json `dot` key, `dot.exe` on PATH, `%ProgramFiles%\Graphviz\bin` (the 64-bit folder in both engines), `%ProgramFiles(x86)%\Graphviz\bin`. The tests (DLT.DotExe) use the same order, then a Graphviz folder of the test machine, and SKIP when none is found.

The report verbs answer a PATH or a SET: what happens when a grid field is edited and saved, who
writes or reads a field, who calls a routine, what a change breaks, which tables it touches. Each row
of the answer is anchored `@File.pas:line`. They are answered in-process by the engine's `ask` verb; one command asks any of them, resolves every index itself and never reindexes (a stale index
stops it, exit 3, with the reindex command on stderr). A human in RAD Studio asks the same questions
from drag-lint > Reports (caret -> typeat -> `drag-lint ask`); an agent uses the command line:

    drag-lint ask round-trip --target frmBlueprint4.dxDBGrid1FtrsVNum --project C:\Projects\MyApp\CLIENT\MyApp.dproj

`--target` takes a bare name (`Save`), `Class.Member` or the qualified name, in any case. When several symbols fit, the question
is refused (exit 1) and stderr lists them, `Unit.Class.Member at File.pas:line`, with the total: ask again with one of these.

Add `--mode data-flow` (1.69) when a person will look at the picture: the bundle's graph then shows only
where the value goes; the text answer does not change.

Read the conditions before you conclude from an answer (2.11). In `round-trip`, `ONLY when ...` below a step names the
condition it runs under, `ASIDE steps a to b` marks a side branch, and `OMITS n step(s) that this request cannot reach` says
which key of the request rules a server branch out. `who-calls`, `what-it-calls` and `path` print `CONDITIONAL` lines, and
`meta.json` lists the same under `Conditional`. A step without such a line can still depend on a flag that another routine sets.
A program that talks to the database itself needs only its own index for `round-trip`.

A path or set across units, forms or processes -> the verb first. One member in one file -> `query` /
`find-callers` or Grep. Question ids, target forms, output and exit codes: `charts\README.md`
("For AI agents") and `charts\question-catalogue.md`.

## Measurements

The numbers behind "far fewer tokens". They are from 2026 measurements of one engine version
and are not a promise for your project.

* `drag-lint bench-context` measures a context bundle against reading the source files. On a real
  Delphi project (20 symbols): **~556 vs ~33,762 tokens (~60x)**. A single "where is X / what calls
  Y / what's the signature" query is a few hundred tokens against tens of thousands to read the
  relevant 2,000-line units.
* On the engine's own 25,198-line `DRagLint.CLI.pas`: **~338,500 tokens to read it whole, ~1,259 for
  the context bundle, ~1,009 to read just the 76 lines that mattered.** A targeted read is cheaper
  than the bundle and gives exact bytes for an edit; the whole-file read is what costs.

---

## Rule history

The always-loaded instruction files were trimmed on 2026-10-16 (owner ruling: keep every
live rule, shorten its wording, move the incident stories and measurements here). The text
below is the PRE-TRIM wording, copied verbatim; headings are demoted three levels and the
only edit is non-ASCII punctuation mapped to ASCII (em dash -> `--`, middle dot -> `|`,
arrow -> `->`; in one placeholder menu path the top level reads `<Top>` instead of the plugin's name, so the docs-sync menu-path check does not read the example as a real caption). The live rules are now in: `~/.claude/CLAUDE.md` (drag-lint index, shell /
approval), the workspace `CLAUDE.md` (shared Delphi context) and this repo's `CLAUDE.md`.

### 2026-11-14 -- MCP first, post-edit lint, conservative usage numbers

* **MCP first.** `.mcp.json` at the repo root registers the deployed `drag-lint serve --db
  src\cli\_D-RAG\drag-lint.sqlite` for Claude Code. `serve` opens every store read-only
  (`TSQLiteSymbolStore.Create(.., AReadOnly=True)`); measured: sha256 + size + mtime of the DB and its
  -wal/-shm identical before/after a scripted initialize / tools/list / find_symbol / find_callers
  session. The global drag-lint block now names the MCP tools first and keeps the CLI for find-unit,
  `query --text`, outline, reindex and lint-all (no MCP tool yet). `draglint-first.js` names the MCP
  tools first in every deny when the session's tree has such a `.mcp.json`, and counts an
  `mcp__drag-lint__*` call as an index call. Tool descriptions that say WHEN to use each tool:
  branch `feat/mcp-descriptions` (engine change, 1.51.x, not deployed).
* **Post-edit lint.** `hooks\draglint-post-edit.js` (PostToolUse Edit|Write|MultiEdit): `lint <file>
  --db <projectDb> --json`, findings on the CHANGED lines only, 20 s cap, silent on any error;
  `DRAGLINT_POST_EDIT_OFF=1`. `lint --db` was measured not to write the DB.
* **Conservative numbers** (owner: "better have a pleasant surprise"). The usage log claimed 41.9 M
  tokens avoided vs 3.0 M used; the old rule credited a whole-file read (bytes / 4) as the
  counterfactual. New rule: grep = matched lines x 25 + one 200-line slice per unit needed; read = the
  slice that would have been read; both capped at 6 k; new column `est_method` (`cons-v1`). Legacy rows
  are capped at 1.5 k (grep) / 3 k (read) by `tools\draglint-usage-report.cjs`: 1.93 M avoided vs
  2.97 M used on the 896 rows that logged both -- break-even or slightly negative on tokens; the case
  for the index is resolved callers and closure completeness, not token count. Policy:
  `docs\INBOX-claude-mcp-integration-152.md` section 2.

### From the workspace `CLAUDE.md` -- drag-lint, gap reporting, shell rule (pre-trim lines 5-80)

##### Delphi code search -- drag-lint FIRST, Grep second (GLOBAL RULE -- READ FIRST)
For ANY Delphi/Pascal symbol lookup ("find X", "where is Y called/used", "what implements Z", "where is this const/type defined"), query the **drag-lint** SQLite index **before** Grep. drag-lint is AST-exact (no string-literal/comment/`-Copy.PAS` noise) and sub-second on 1.5M symbols. Grep is the fallback for text-level matches, non-Delphi files, or when no index covers the code.
- exe (canonical, **Win64** -- handles large DBs; the old Win32 `dll\drag-lint.exe` OOMs on the ~1.4 GB whole-tree index): `<drag-lint>\third_party\dll-win64\drag-lint.exe`
- **indexes are ONE DB PER PROJECT, and each one lives in its OWN project folder (2026-08-11).** Table-by-table reference of what is inside one (schema 23, columns, codes, fingerprints, WAL notes, example queries): [`docs\wiki\Index-DB-Schema.md`](wiki/Index-DB-Schema.md). A project's DB is `<project folder>\_D-RAG\<project file base name>.sqlite` -- a hidden folder beside its `.dproj`, e.g. `C:\Projects\YADF\_D-RAG\YADF.sqlite`, `C:\Projects\MyApp\CLIENT\_D-RAG\MyApp.sqlite`. This supersedes the brief 2026-08-09->2026-08-11 layout that put all project DBs under a shared `C:\drag-lint-index\<Repo>-<Project>.sqlite` -- that shared-folder path is GONE too, along with the union DBs it replaced -- all DELETED.
  - A large application with eight projects has eight project DBs, each in its own project's `_D-RAG` folder.
  - This repo's own self-index is `<drag-lint>\src\cli\_D-RAG\drag-lint.sqlite` (`DragLint-Cli`; plus `DragLint-Wizard`, `DragLint-Tests`, `DragLint-CorpusScan`, each in their own project's `_D-RAG`).
  - The Win64 library DB (`library-Win64-D13.sqlite`) also covers the JVCL source tree since 2.1 (manifest `Library` `include`); ask it for JVCL classes with `find-unit` / `query --name`.
  - **Only DBs with no owning project folder still live in the shared location.** `<shared library dir>\library-Win32-D13.sqlite` / `library-Win64-D13.sqlite` (per-platform AND per-compiler libraries since 1.67, `D13` = Studio 37.0; a legacy `library-<Platform>.sqlite` is still read, with a `resolve-dbs` NOTE, until `drag-lint migrate-dbs --apply` renames it -- no re-parse) and `C:\Projects\MyApp\SQL\drag-lint-sql.sqlite` (SQL, its own absolute path). Everything else moved.
  - **Conditional defines (1.67, wiki `docs\wiki\conditional-index.md`).** Every index records each unit's conditional header (`file_conditionals`) and active-code fingerprint (`file_build`). With `settings.conditionalCopies` = `auto` (default: only when the project resolves against a library -- section `libraryResolve` or `--library-db`; `on` always; `off` disables) `index --project` holds a library unit the project's defines compile differently as a **copy** in the project DB (`Done. ... copies=<n>`; `off` / `n/a` for a pre-1.67 library; `index --all` prints an indented `cond-select:` line). Merging readers answer a copied unit once, from the copy; `lint-all` / `find-deadcode` / `document` never treat a copy as project code and autodoc never writes vendor source. When two indexes compile a unit differently, `hover` (md/json), the LSP popup and MCP `get_symbol_doc` show every build's notes under its project label (`[ProjA] Called from: ...`) after one line `Conditional code differs: ProjA (proj_x) | ProjB = library` (json: `project_notes[]`, `conditional_divergence`); `--project` narrows the answer, not the notes. 1.70: a new index run with `--library-db` takes the copies' finished rows from a seed file (`%LOCALAPPDATA%\drag-lint\cache\copies-*.seed`, `cond-seed:` lines; the index is the same row for row; `DRAGLINT_COND_SEED=0` = off). Treat such a line as a review point: two projects see different code -- intent or a bug.
  - **Do not guess a DB path -- ask the tool:** `drag-lint resolve-dbs --platform <p>` lists every configured DB; `... resolve-dbs --project <file.dproj>` or `... resolve-dbs --in <file.pas>` resolves the one that covers a given target; when no index covers the file, `--in` prints no path (`[]` with `--json`, exit 0) and says so in a `NOTE: no index covers <file>` line on stderr. (Unchanged advice -- still the right answer under the new layout.)
  - **AUTHORITATIVE SET = PLATFORM LIBRARY + PROJECT DB, and nothing else (owner ruling 2026-08-13).** A project DB is built ONLY from that project's member units (which may live in several folders); the platform library DB covers RTL/VCL/third-party. Every OTHER database -- another project's DB above all -- is noise and misleading, and is not to be passed. This SUPERSEDES the old "repeat `--db` for cross-project questions" advice: a cross-project caller surfaced through an unverified name match, which is exactly the mechanism that wrote `dxXMLWriter`, `FireDAC.Comp.QBE`, `Spring.Data.ExpressionParser` and `System.JSON` into YADF's shared source on 2026-08-13.
  - **AUTHORITY IS PER-QUESTION, not per-database.** The library DB is the right answer for "which unit declares X" (`find-unit`, type resolution) and the WRONG answer for "who calls X" -- a name match against the RTL is not a caller. Do not read "authoritative" as "may contribute to any fact".
  - **A stale DB is not authoritative.** Before trusting an answer, the project DB must be fresh against its member units; if it is not, RESCAN rather than reporting. Freshness = per-file mtime/sha (already stored) plus a DB-level last-indexed stamp, and must account for units modified in the IDE but not yet saved. Design: `docs/superpowers/specs/2026-08-13-db-authority-and-freshness.md`.
  - **`lint-all` reports only the project's own code, not everything the compile closure touched.** Ownership is declared in `<project folder>\_D-RAG\drag-lint-project.json` (key `ownRoots`, entries absolute or relative to that folder), defaulting to the project's own folder when the file is absent; since 1.54 an undeclared file outside it is still yours unless the project has only a `.dpr` (2.10: then a file outside the folder of the `.dpr` is yours only in the folder of a unit the `.dpr` names with a path, `--own-root <folder>` adds a folder) or it is third-party (a vendored folder name, an IDE / manifest library path and not listed in the project file; `own_paths` / `vendored_folders` in `drag-lint-lint.json` correct that, wiki page v154-own-filter). An optional `excludeRoots` array (same path rules) carves a vendored subfolder out of an owned root, e.g. `{ "ownRoots": ["."], "excludeRoots": ["vendor"] }`; a non-array `excludeRoots`, or one covering every own root, is a usage error (exit 2) like an empty `ownRoots`. A vendored/third-party root is reported as skipped (named, with its file count), not silently dropped (`--json` ends with a `third-party-skipped` note row, no finding); pass `--lint-third-party` to restore the old unscoped count. `god-class` alone also skips a vendored unit when there is no project (folder index), by the same signals; `"god_class_include_vendored": true` in `drag-lint-lint.json` or `--lint-third-party` reports it.
- **Scan TYPE and MODE are two independent axes.** TYPE is *declared* by the target in the manifest: an `include` entry ending `.dpr`/`.dproj` makes a **Project** section, a folder makes a **Library** section. MODE is *chosen* per run: `--rebuild` (from scratch) or `--recompile` (incremental, the default).
  - A **project index is exactly the compile closure**: the `.dproj` members + transitively-used project-local units + each unit's sibling `.dfm` + `{$I}` includes + the project file. Units on a Delphi Library/Browsing path are EXCLUDED (they belong to the library index), and loose unreferenced files sitting in the project folder are EXCLUDED.
- index manifest: named-DB config in `...\dll-win64\drag-lint.json` (`settings`+`indexes`). Build all: `drag-lint index --all --jobs 0`; preview: `... index --all --dry-run`; one section: `... index --all --only <Section>`. Consumers (query/lsp/serve/graph) auto-select DBs from the manifest + platform when no `--db` is given.
- usage: `drag-lint query --name <Sym> --db <db>` | `... query find-callers --name <Sym> --db <db>` | `... find-unit --name <Sym> --in <file> --db <db>` (which unit declares `<Sym>` -> add to `uses`) | add `--json`. Do NOT repeat `--db` across projects -- see the authoritative-set rule above.
- **Text / message / caption / string-constant search** (error messages, DFM captions, SQL exception text) is *also* an index job, **not Grep** -- `drag-lint query --text "<phrase>"` (default exact phrase; `--any-order`, `--substring`; `--source pas|dfm|sql`; `--limit N`). Hits are ranked before the limit cuts: a literal whose whole text is the query first, then string literals before comment/doc prose, then path/line; a Pascal-quoted query (`"'null'"`) is unquoted first (1.31.6, B-27). `--near <QName>` (with `--hops N`, default 2, max 3, call edges both ways; `--hops-uses` adds unit-uses edges; `--near-boost` keeps every row, nearest first) restricts hits to routines in that call-graph neighbourhood and prints `hop=N`; an unknown or ambiguous seed exits 2. _Status:_ **shipped v0.58.0-alpha** (FTS5 unicode61+trigram over `.pas`/`.dfm`/`.sql`). Caveat: SQL `CREATE EXCEPTION` messages are indexed only from `MS*.sql` files by default (migration-script convention; pass `--no-sql-ms` to index every `.sql`). Spec: `<drag-lint>\docs\superpowers\specs\2026-06-23-text-constant-index-design.md`.
- **Understand/modify a specific symbol -- context bundle, NOT whole files.** Before reading one or more large `.pas` files to work on a symbol, run `drag-lint context --task "modify <QualifiedName>" --db <db> --format markdown`. It returns doc + class surface (signatures) + the target's own body + capped callers -- measured **269x leaner** than reading `DRagLint.CLI.pas` (~1,259 vs ~338,500 tokens; `bench-context` on a real project: ~556 vs ~33,762). The MCP `get_context_bundle` tool wraps the same engine; prefer the CLI (no resident tool-schema overhead).
- **UNBOUNDED `Read` IS THE BIGGEST SINGLE TOKEN COST -- bigger than Grep.** Never `Read` a `.pas`/`.dfm` over ~2,000 lines without first knowing which lines you want. **Orient with the index, act with a targeted Read:** `outline --in X` (or `context --task`) gives the offsets; then `Read` with `offset`/`limit`. A targeted Read of the 76 lines that mattered above cost ~1,009 tokens -- *cheaper than the bundle* -- and gives the exact bytes `Edit` requires. The 300x saving is from not reading the file WHOLE, not from preferring one tool over the other. A whole-file Read of a large Delphi unit needs a stated reason in the same message, exactly like a Grep.
- **Check the bundle contains what you asked for.** A `modify X` bundle with no `## Impl slice`, an empty class surface on a type, or zero callers on a symbol you know is called, is a DEFECT to report -- not a small answer. Measured 2026-09-15: a bare-name bundle resolved correctly, named the right symbol in its header, and silently omitted the body (fixed same day; guard `tests\autotest\run_context_bare_name_body.ps1`). Bare names resolve when UNAMBIGUOUS; an ambiguous one returns nothing on purpose -- qualify and re-ask. A `> **WARNING: STALE INDEX**` line and a `stale-anchor` chunk mean the unit changed since it was indexed and the recorded line no longer holds the symbol: no body is shown (before 2026-10-23 another routine's body was), so reindex and ask again (guard `tests\autotest\run_context_stale_anchor.ps1`).
  - **Surface switch (DFM component fields):** default is **lean** -- the auto-generated published `Name: TType;` component dump of a form class is stripped (methods/properties/events/non-published fields kept). Add `--full-surface` (MCP `full_surface:true`) **only** when the task is about the form's components / DFM / layout / event-wiring; keep it lean for logic/method edits. (Form worst case: lean ~2.2k vs full ~9.4k tokens.)
- **Structure of ONE file (what does this unit contain?)** -- `drag-lint outline --in <path.pas> [--db <db>] [--format text|json]`. Types, methods and their lines without reading the file. Use it before opening a large unit.
- **Is unit X a member of project P?** -- `drag-lint query --name <Unit> --db <projectDb> --exact`. A project DB holds only that project's members, so a hit IS membership and a miss IS non-membership. Cheaper and more reliable than reading the .dproj.
- **`find-callers` (plain form) matches the BARE member name.** `--name TFoo.Bar` returns 0 there; `--name Bar` returns the call sites. `--resolved --name TFoo.Bar` (or `--qname Unit.TFoo.Bar`, 1.66) narrows to ONE class; `--resolved --name Bar` lists the callers of EVERY `Bar`. A name no symbol has says `no symbol <name> in this database` (1.66). A zero-result is a claim about your query before it is a claim about the index -- check the name form, then the verb, then the DB, then staleness, before reporting a gap.- **Token-savings log:** when a drag-lint query replaces what would have been a Grep **or a whole-file Read**, append one line to `<drag-lint>\stats\draglint-usage.log` (TSV, SIX fields: `ISO8601<TAB>what<TAB>units_avoided<TAB>tokens_avoided<TAB>tool<TAB>tokens_used`). `tool` is `grep` or `read` -- **it is what splits the daily report**, and a row without it lands in "unattributed". For a **read**, MEASURE `tokens_avoided` from the file's own size (`(Get-Item X).Length / 4`); for a **grep** it is an estimate, and the report labels it as one. `tokens_used` is the bytes drag-lint actually returned / 4 -- record it, because a saving that never subtracts its own cost is marketing. Fields 5-6 were added 2026-09-15 and are optional only for backward compatibility with older rows. The 4 pm daily report aggregates this and prints the per-tool net.

###### The index is a product -- report every gap you hit (HIGH PRIORITY)
Falling back to Grep silently is the failure mode: the index never improves and the next
session pays the same cost. Any time drag-lint does **not** answer a question it should
have, treat that as a defect to be filed, not an inconvenience to be worked around.

1. **Try the index first, always.** Symbol, callers, declaring unit, text/message/caption,
   SQL exception string, context bundle. Grep is the fallback, never the opening move.
2. **Diagnose before falling back.** Decide *which* of these it is -- the answer changes
   the fix, so name it explicitly:
   - **stale index** -- the symbol exists in the source but not the DB (recently written or
     built code). -> **Reindex incrementally and retry**, do not fall back:
     `drag-lint index --project <file.dproj> --db <db>` or `... index --all --only <DBName>`. **NEVER `index <dir> --db <projectDb>`** -- a folder target is valid only for a Library DB; against a project DB it adds every loose .pas under the folder and then makes that widened set the DB's own scope (measured 2026-09-02: DataCopy 39->72 files, findings 393->1123; this repo 198->200).
     If it errors "used by another process", kill orphaned `drag-lint.exe` /
     `drag_lint_graph.exe` first. Only if the retry still misses is it a real gap.
   - **out-of-scope path** -- the file is not covered by any configured index (check
     `...\dll-win64\drag-lint.json`). -> Note which root is missing from the manifest.
   - **unsupported construct** -- the code is indexed but the symbol/kind is not extracted
     (a parser or extractor gap). -> This is the highest-value class; capture the exact
     source snippet that failed to index.
   - **wrong/missing result** -- the index answers, but incorrectly.
3. **Log the gap** -- append one line to
   `<drag-lint>\stats\draglint-gaps.log` (TSV:
   `ISO8601<TAB>class<TAB>query<TAB>file:line<TAB>what_was_expected<TAB>what_came_back`)
   where `class` is one of `stale` / `out-of-scope` / `unsupported` / `wrong`.
4. **Tell the user in the same turn.** One line: what you asked, what came back, which
   class it is, and that you fell back to Grep. Do not bury it.
5. **File it when it is a real defect** (`unsupported` / `wrong` / a manifest gap, i.e.
   anything a reindex does not fix) -- add an INBOX note under
   `<drag-lint>\docs\INBOX-<topic>.md` with a reproducing query, the
   source snippet, expected vs actual, and which index/DB. Leave it untracked.
6. **Both logs are the scoreboard** -- `draglint-usage.log` records what the index saved,
   `draglint-gaps.log` records what it still owes. A session that used drag-lint and hit
   no gaps should still write the usage lines; a session that hit gaps and logged none has
   lost the only signal that would have fixed them.

##### Shell: PowerShell, not Bash (OWNER RULE, 2026-09-11)

**Use the PowerShell tool for command execution. Do not use the Bash tool.**

This is a Windows box: PowerShell is the native shell, the paths are native, and
the Bash tool is a Git-Bash translation layer that has repeatedly bitten this
work -- a heredoc silently eating a doubled backslash in a Windows path, `sed -i`
rewriting CRLF to LF on a no-match, `grep -P` refusing the locale, and `$?`
reporting the exit code of `head` rather than the command being measured.

Applies to file reads/writes too: prefer `[IO.File]::ReadAllText` /
`WriteAllText` with an explicit encoding over shell redirection, because that is
what keeps `.pas` files strict-ASCII + CRLF without a second normalisation pass.

The dedicated Read / Edit / Write / Grep / Glob tools remain first choice where
they fit; this rule is about which SHELL runs when a shell is needed.

### From the workspace `CLAUDE.md` -- lint-clean, compilation, CLI tools, Everything (pre-trim lines 114-186)

##### Lint-clean by default (GLOBAL RULE - applies to EVERY project here)

**Owner's standard, 2026-08-30:** *"all future development on ALL projects will
consult all linter rules to make all new code compliant, so I could review the
code and if I see a linter message I look into it and don't treat it as noise."*

That is a statement about TRUST, not tidiness. The linter is only worth reading
if a message means something. One known-but-unfixed finding left silently in the
report destroys that property for every other finding in it.

**So: code you write or change is not finished until it is lint-clean, or until
each surviving finding is explicitly justified.** "I'll clean it later" and
"that one is just noise" are not outcomes.

###### How, concretely

1. **Refresh the index for what you changed** - a lint run against a stale index
   is a lint of code that no longer exists (since 2.4 `lint` / `lint-all` refresh a stale writable
   project index themselves and print `notice: stale-index`; `--no-reindex` turns that off;
   since 2.8 they also finish an index run that was stopped, and a full read has no time limit:
   pass `--reindex-limit <seconds>` when your tool call must return; the next run goes on):
   `drag-lint index --project <file.dproj> --db <db>`  (incremental; never a full rescan). NOT `index <dir> --db <projectDb>` -- that silently widens a project DB into a directory DB.
2. **Run BOTH scopes.** `lint <file>` is a genuine SUBSET of `lint-all`:
   project-wide rules (unused-public-symbol, unused-unit-in-uses, the uses-edge
   and duplicate-global rules) can only fire in `lint-all`. Never report "clean"
   on the strength of a per-file run.
3. **Enable the full rule set for NEW code.** Some rules ship OFF because they
   flood on LEGACY code - `magic-literal`, `multiple-statements-per-line`,
   `commented-out-code`. That is a property of the old code, not of yours: code
   written today should pass them without effort. Pass `--enable <ids>` (or use
   a profile) so new work is held to the whole standard even while the global
   defaults are still being flipped one at a time.
4. **Resolve every finding one of two ways** - fix it, or annotate it with a
   `dl:ok` review naming WHY it is acceptable. Nothing is left unexplained.
5. **Say what you ran and what came back** in the handover. "Lint clean" with no
   command and no count is an assertion, not evidence.

###### The trap this rule exists to prevent

A finding count in the thousands IS the defect - and it is a defect in the RULE
as often as in the code. When a rule floods, the answer is to scope the rule or
fix the code, never to shrug and leave it. A rule that is on but permanently
ignored is worse than one that is off, because it teaches everyone to skim.

Scope, ordering and the token-cost strategy for retrofitting this onto EXISTING
code live in `Delphi-RAG-lint/docs/PLAN-all-rules-on-and-loopzero.md`. This rule
governs NEW work and starts now; the backlog cleanup is scheduled separately.


##### Compilation
Canonical command (MSBuild **with** the Embarcadero env loaded via `rsvars.bat`):
```bat
cmd.exe /c "call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat" && msbuild /t:Build /p:Config=Debug /p:Platform=Win32 /v:normal <Project>.dproj"
```
For 64-bit server projects: `/p:Platform=Win64`. A healthy build finishes in **under ~30s**; a much longer hang usually means the output exe/bpl/DLL is locked by a running instance.

**Build RULE (do this, not the traps):** to actually run a build, **invoke the `delphi-build` skill** -- it has the reliable recipe. In short: write a 3-line wrapper `.bat` (`rsvars` -> `cd` -> `msbuild`) and run it from **PowerShell `Start-Process -Wait`** with output redirected to a log; then read the log (`BUILD_EXITCODE=0`, no `[dcc] Error`).
- **Do NOT use the MCP build tool** (`mcp__mcpbuild__delphi_build`) for Delphi -- its environment has no `rsvars`, so msbuild isn't found (`CreateProcess failed`). Prefer the skill's recipe; don't route around it.
- **Do NOT** run `cmd.exe /c "build.bat"` from the **Bash tool** -- it spawns an interactive shell that hangs until timeout.
- **Reindex after a build that changed symbols.** If the just-built code is covered by a drag-lint index and you'll query/lint it next, reindex **incrementally** (only the changed files / the one project's DB) so the index reflects the new code -- `drag-lint index --project <file.dproj> --db <db>` or `... index --all --only <DBName>`. **NEVER `index <dir> --db <projectDb>`** -- a folder target is valid only for a Library DB; against a project DB it adds every loose .pas under the folder and then makes that widened set the DB's own scope (measured 2026-09-02: DataCopy 39->72 files, findings 393->1123; this repo 198->200). Do **not** full-rescan the whole tree after every build (slow + lock-prone); if it errors "used by another process", kill the orphaned `drag-lint.exe`/`drag_lint_graph.exe` first.

##### CLI Tools (no MCP)
- **Mercurial:** use Bash directly -- `hg status`, `hg diff`, `hg log -l 10`, `hg add <file>`, `hg revert <file>`, `hg commit -m "msg"`. Repo root: varies per project.
- **BeyondCompare:** `cmd.exe /c "\"C:\Program Files\Beyond Compare 4\BCompare.exe\" /silent \"<left>\" \"<right>\""` for diff; or use the built-in `mcp__beyondcompare__bc_diff_text` if the MCP is re-enabled.

##### Everything (voidtools) -- HTTP search API
Enable in **Everything -> Tools -> Options -> HTTP Server** (`http://localhost` or `http://localhost:<port>` if port 80 is taken). Official reference: [Everything HTTP](https://www.voidtools.com/support/everything/http/).

**JSON results** (for agents/scripts): use query parameters `search`, `json=1`, optional `count`, `path_column=1`, etc. Example:

`http://localhost/?search=FastMM4.pas&json=1&count=20&path_column=1`

Use **`WebFetch`** on that URL when the HTTP server is running to resolve file paths quickly (e.g. locate `FastMM4.pas`, third-party units). If the request fails, the server may be disabled or bound to another port -- fall back to `Glob` / workspace search.



### From the workspace `CLAUDE.md` -- Wiki (pre-trim lines 205-end)

##### Wiki
Vault: `<vault folder>`

**Each REGISTERED project has its OWN hot cache at `claude-obsidian/<Project>/hot.md`.**
`wiki/hot.md` is NOT it -- that is the shared cache for cwds with no partition, and it
is injected into every one of their sessions, so writing project state there taxes all
of them. (Its own header says so; a session still got this wrong on 2026-08-16 by
following the old wording here.)

- **Reading:** the SessionStart hook already injects the correct hot cache for the cwd.
  You normally do not need to open it at all.
- **Writing (handoff/save) -- RESOLVE the path, never assume it:**
  ```
  node "~/.claude/hooks/lib/add-project.js" --check .
  ```
  Prints `REGISTERED as "<Name>"` + the exact `hot cache:` path, or
  `NOT REGISTERED (falls back to the shared cache)`. `--list` shows every project.
  The registry is `~/.claude/hooks/lib/projects.json`; the same answer comes from
  `require('.../hooks/lib/memory-dual-write').hotFileForCwd(cwd)`, which is what the
  hook itself reads.
- If a cwd is NOT registered and is a real project, add it rather than writing to the
  shared cache: `node ".../add-project.js" <cwd> <Name>` (creates the vault folder and a
  stub `hot.md`). Never invent a row silently -- the registry is the user's map of what
  counts as a project.
- Anything genuinely written to `wiki/hot.md` must stay SHORT, for the reason above.

Deeper context, in order: the project's own `hot.md` -> its
`wiki/entities/<Project>.md` -> `wiki/index.md`. Per-session reasoning archives live at
`wiki/entities/<Project>-reasoning-<date>.md` and are deliberately NOT auto-loaded.

### From `~/.claude/CLAUDE.md` -- plan execution, subagent response length (pre-trim)

##### Plan execution -- offer the skill

Usage stats (2026-07-23): `writing-plans` 57 invocations vs `executing-plans` 7. Plans get
written formally, then executed conversationally. That is fine for small work, but when a
written plan has **3+ tasks, ordering constraints, or checkpoints**, say so and offer
`superpowers:executing-plans` (or `subagent-driven-development` for independent tasks)
before starting. Offer once, take the answer, do not nag.

##### Subagent response length

When spawning Agent/Explore subagents for research, lookup, or analysis tasks, always
append "Report in under 200 words." to the prompt -- unless the user explicitly asked
for a detailed/full/expanded answer, or the task requires returning structured data
(code, tables, file lists). The goal is to keep subagent results lean so they don't
bloat the main context window.

### From `Delphi-RAG-lint\CLAUDE.md` -- the whole pre-trim file

#### Delphi-RAG-lint -- project instructions

##### THE DOCS-IN-SYNC RULE (highest priority in this repo)

**`--help`, `README.md`, and `docs\AI-USAGE.md` are part of the product. A change
to the CLI surface is not finished until all three match the code.**

This is not style advice. It was written after a session found, in one afternoon:

* **four shipping verbs missing from `--help`** -- `usages`, `outline`,
  `ghost-check`, `ghost-recover`. They worked; the banner simply never listed
  them. They were discovered only because the IDE plugin issued them as command
  strings.
* **the entire autofix flag set undocumented** -- `--in`, `--fix`,
  `--fix-line`, `--fix-rule`, `--apply`, `--no-preprocess` on `lint` /
  `lint-all`. 22 of 173 rules are auto-fixable and **a user reading `--help`
  could not discover autofix at all.**
* **`README.md` and `INSTALL.md` claiming "130+ rules"** against a real 173.
* **`docs\AI-*.md` pointing at deleted databases** (`.drag-lint\*.sqlite`,
  `MyTool.sqlite`) months after the `_D-RAG` layout landed.

The common thread: each was correct when written, and nothing failed when it
stopped being correct. **Silence is the failure mode**, so the rule is enforced
by a guard, not by memory.

###### What "in sync" means, concretely

| Surface | Must satisfy |
|---|---|
| `--help` | every verb the CLI accepts is listed; every flag a verb accepts is listed on that verb's line |
| `README.md` | rule counts match `drag-lint rules --json`; the verb list is not missing whole features |
| `docs\AI-USAGE.md` | verb list covers the real surface; no DB path that no longer exists |

###### The guard

DLTester area `t4gs3` (`DLT.T4gs3.DocsSyncGuard`) runs in the battery and FAILS on drift.
If you add or change a verb or a flag, update the banner and the docs in the
SAME change; do not "fix the docs later".

If the guard is wrong, fix the guard deliberately -- do not weaken it to get
green. A guard that only ever passes is the thing that produced the list above.

##### Feature registry (5 lines, every shipped change, however small)

The registry is the master list of what drag-lint ships; the page is yours, the
list is the registry's. Spec (local, gitignored design spec): `docs\superpowers\specs\2026-10-05-feature-registry-design.md`;
page: `docs\wiki\Feature-Registry.md`.

1. Register it: `featuregen add` (id, title, group, owner, summary, intro, wiki page and the
   surfaces as `"<type>:<...> ;; <type>:<...>"`; `featuregen --help` has the option names) -- surfaces
   carry the FULL menu path (`ide-menu:<Top> > Submenu > Caption`), every level. Moving a
   menu item? `featuregen blast-radius` on the menu node first, then `featuregen move-menu` (old and new prefix), in
   the same commit as the plugin change.
2. Write or update the wiki page named in `wikiPage` -- you own it; the registry links to it.
3. Run `featuregen normalise` and `featuregen build --all` and commit the regenerated `docs\wiki` pages, the
   README / AI-USAGE blocks and `features\generated\manifest.json` WITH the feature.
4. Run `tests\battery.bat run --run DLT.Ps2606a.FeatureRegistryGuard` -- it names exactly what is missing and
   prints the JSON skeleton; a red battery is the only reminder there is.
5. Never hand-edit `Home.md`, `Features.md`, `Feature-Index.md`, `Quick-Help.md` or a
   `dl:registry` block -- edit the entry or the template under `features\templates\` and
   regenerate. Groups and teams are data (`featuregen add` creates a new one on request), not an enum.

`status: internal` is for accepted-but-unadvertised verbs; docs-sync check 1's
`$UndocumentedOnPurpose` stays a separate list in v1 (owner decision 2026-10-05).

##### Index layout (do not guess a path)

A project's index is `<project folder>\_D-RAG\<project file base name>.sqlite` --
named after the PROJECT FILE, not the folder. Only the per-platform library
indexes live in `C:\drag-lint-index\`.

Resolve, never guess: `drag-lint resolve-dbs --project <X.dproj>` /
`--in <X.pas>` / `--platform <p>`.

##### A PROJECT INDEX IS ONLY AS COMPLETE AS ITS `.dproj` / `.dpr`

**After every full reindex, and before trusting any `lint-all`, reconcile the
project's member list against the units it actually uses.**

Since the 2026-08-11 move to one DB per project, an index is built from the
COMPILE CLOSURE -- the `.dproj`/`.dpr` members plus transitively-used
project-local units. That makes the manifest load-bearing in a way it never was
when a folder walk swept up everything:

* a unit that exists on disk and is USED but is not listed is **not indexed**;
* so `query`, `find-callers`, `lint-all` and the doc facts for that project are
  all silently INCOMPLETE -- not wrong-looking, just short;
* and a project DB is authoritative for membership (`query --name <Unit> --db
  <projectDb> --exact` -- a miss IS non-membership), so the gap answers
  confidently.

**This is the failure mode the per-project layout traded for its speed, and
nothing detects it on its own.** A missing unit produces no error, no warning
and no empty result -- only a smaller answer than the truth.

The engine already carries both checks; the standing requirement is to RUN them:

```
drag-lint reconcile-project <App.dproj> --json                  (read-only report FIRST -- no --db)
drag-lint lint --project <App.dproj> --rule unit-not-in-dpr
drag-lint lint --project <App.dproj> --rule unit-not-in-library    (third-party units outside the library)
```

**`--db` is NOT a dry run.** With an explicit `--db`, reconcile-project runs its
coherence phase: it opens that index read-write, re-scans incoherent members and
re-runs the resolve pass -- with or without `--apply` (`--help`: "--db heals the
index"). Measured 2026-10-14: a read-only planner ran it on one project's index
believing this line, and the DB was written. For a read-only look, omit `--db`
or point it at a COPY; pass the real `--db` only when you mean to heal that index.

Report before `--apply`, always -- `--apply` edits the project file. Fix the
`.dproj`/`.dpr`, then re-index that project INCREMENTALLY (`index --project
<x.dproj> --db <db>`; **never** `index <dir> --db <projectDb>`, which widens a
project DB into a directory DB). Verify the closure actually grew by comparing
`files=` on the section summary before and after.

`files=` is a STOCK -- every row in the database, whichever run wrote it -- so
it is the right field for that before/after comparison and its name is stable.
The same line also carries `walked=`, the unique paths this run ADMITTED to the
walk: `files - walked` is the rows the run never visited and never evicted
(eviction is bounded to the evict roots), which is how a project DB that was
once widened by a folder-target index keeps reporting more files than its
closure has. `attempted=` and `up-to-date=` were previously called `parsed=`
and `skipped=`; the values are unchanged, but `attempted` counts attempts made
BEFORE the parse, so it legitimately exceeds `files=` when a parse fails, and
`up-to-date` is a DIFFERENT population from the log's `SKIP` lines. `committed=`
(last field before the timing, DEC-15) is the attempted files whose rows actually
landed this run: `attempted - committed` is the count of attempts that rolled back
(each also gets an `ERROR indexing` line on stderr and fails the section), so a
silently failed parse is visible at a glance; on an all-good run it equals `attempted=`.
The LAST field, `parse-errors=N` (after the timing bracket), is the count of files parsed this run whose syntax tree had ERROR or MISSING nodes (the `DIAG: ... parse error [..]` lines): their rows were committed, so `committed=` does not show them, and an unparseable construct otherwise indexes silently short. 0 on a clean run. Since 1.51.1 the Done line of `index --project` / `index <dir>` ends in the same `, parse-errors=N` (it was missing there in 1.51.0). Since 2.5 the section line carries `skipped-non-unit=N` after it (before `===`): files a folder / library walk met that failed to parse AND are not compilation units -- an `.inc` fragment parsed on its own, a `%NAME%` template header, a `unit X;` not followed by `interface` (script samples, macro templates), a `.pas` with no header. They keep their files row but no symbols, and are not in `parse-errors=`; each prints `NONUNIT: <kind>`. The `index <dir>` Done line adds `, skipped-non-unit=N` last, only when N > 0. Since 2.14 up to four more fields may follow it, each only when it is not 0: `errors-in-library=N` (the part of `parse-errors=` in library files), `other-platform=N` (files for .NET, left out of a folder index), `include-parts=N` (include files with a syntax error when read alone: log line `INCLUDE:`; whether the place is right inside its unit is not known, `lint` reports it), `no-symbols=N` (units found but not readable, named below the line). See `docs\wiki\index-not-readable.md`.

Procedure, triage rules and the per-project run list:
`docs\PLAN-project-completeness-sweep.md`.

###### `files > walked` means REBUILD. It is the only thing that clears those rows.

**Owner ruling, 2026-09-16: a periodic full reindex is the standing remedy for
index drift. There is no eviction verb and there will not be one.**

Incremental indexing is already correct for the two cases people assume it is
not, and it is worth knowing which case is which before reaching for a rebuild:

* **A refactored or gutted unit is NOT stale.** `OpenFileTx` is full re-emit --
  it DELETEs that file's symbols, refs, di_bindings, string_literals, unit_uses
  and docs by `file_id` *before* the parser emits anything. Re-indexing one unit
  wipes it clean and rebuilds it; nothing is merged. Move half a unit elsewhere
  and nothing of the old half survives.
* **A unit dropped from the `.dproj` IS evicted**, provided it lives under a
  scope root (the closure's directories plus the project dir) -- the normal case.
  Eviction runs on every `index --project`.

What incremental CANNOT clear is a row whose directory the closure never
mentions -- another project's unit that a hand-run `index <dir> --db
<projectDb>` swept in. Eviction is bounded to the scope roots on purpose, so
those rows are immortal: `index --project` never visits them, eviction never
considers them, and the freshness sweep keeps counting them.

**The tell is `files > walked` on the section summary line.** When you see it:

```
drag-lint index --project <X.dproj> --db <db> --rebuild
```

Do not read the difference as a defect in the indexer; read it as a DB that was
widened once and needs rebuilding. And do not add a `--db` that belongs to a
different project, which is how the shape is created in the first place.

##### Two version constants, and why they are separate

* `DRAGLINT_VERSION` -- the product version. Bump freely for a release.
* `DRAGLINT_EXTRACTOR_VERSION` -- **part of the indexer fingerprint.** Bumping it
  re-parses EVERY database (hours: ~7,000 library files plus every project
  index).

Bump the extractor version ONLY when extraction genuinely changes -- parser or
grammar, an extractor emitting different symbols/refs/uses/call edges, or the
preprocessor changing which branches are parsed. NOT for lint rules, output
formatting, docs, the IDE plugin, or the LSP.

Guarded by `tests\battery.bat run --run DLT.T4fs1.ExtractorVersionGuard`, which fails when
extractor sources change without the constant moving. The failure mode it
introduces, stated plainly: forgetting to bump after a real extractor change
leaves SILENTLY STALE PARSES, which is worse than a redundant re-parse, because
the index then looks complete and answers confidently with fewer results.

##### Encoding

`.pas`, `.dpr`, `.dfm`, `.bat`, `.ps1`: strict 7-bit ASCII, CRLF, no BOM. The
Write/Edit tools emit LF -- normalise after editing or `tests\battery.bat run --run DLT.V311nops.Encoding`
will fail.

##### Backing out working-tree changes: STASH, never `checkout --`, and CLEAN UP

**This tree usually holds another team's uncommitted work** (~28 dirty entries
under `src\tools\convrules-editor\` and `src\report\DRagLint.Convert.CastLib.pas`
at the time of writing). Their changes are not committed, not pushed, and some
are not even tracked -- so a destructive working-tree command here can erase work
that has no copy anywhere.

###### The rule

* **Never `git checkout -- <paths>`** to back out an experiment. It is
  irreversible, and a path list that is one glob too wide destroys someone
  else's day with no recovery and no prompt.
* **Never a bare `git stash`.** With no pathspec it stashes EVERYTHING, the
  other team's files included, and hands you a single blob to untangle.
* **Do this instead** -- always with an explicit pathspec and an identifying
  message:

  ```
  git stash push -m "agent:<task> -- <why>" -- <path> <path> ...
  ```

  Flags go BEFORE the `--`. `git stash push -- <path> --quiet` parses `--quiet`
  as a pathspec and silently does the wrong thing.

###### The cleanup is part of the task, not an afterthought

A stash you created is a loose end, and an orphaned one is indistinguishable
from someone else's. **Before you report, resolve every stash you made:**

* keeping the work -> `git stash pop` (then commit it, or leave it dirty and say so);
* discarding it deliberately -> `git stash drop <ref>`, and say in your report
  that you dropped it and why;
* genuinely unable to resolve it -> **name the exact `stash@{n}` ref and its
  message in your report** so the next person can find it. Never just leave it.

End by running `git stash list` and confirming what you created is gone -- or
accounted for by name. "I think I cleaned up" is not a verification.

The scratchpad-copy-then-revert pattern is no longer needed: a stash IS the
backup, and unlike a copy in `C:\TEMP` it survives in the repo and is visible to
anyone who looks.

###### Commit with a pathspec -- the staging area is shared

Several live sessions (engine, converter, charts) work in this ONE tree and
share ONE git index. `git add <mine>` followed by a bare `git commit` commits
whatever ELSE is staged too -- on 2026-10-05 an engine commit (a7a66e3d) swept
in the converter's staged `docs\GLYPH-CLASSES.md` seconds after they announced
it. So, always:

```
git commit -m "<message>" -- <path> <path> ...
```

Never `git commit -a`, never `git add -A`, never a commit without a pathspec.
Announce a merge to main to the other sessions before making it.

##### Two controllers on one tree, and the gate that cannot see backwards (2026-09-20)

Two process rules, each written after a real loss on 2026-09-20. Both apply to
any subagent-driven plan run in this repo.

###### Before resuming an SDD ledger found on disk, check who else is running it

A bare "resume" found `.superpowers\sdd\<plan>\progress.md` mid-loop and picked
the plan up. Another session was already executing it. For ~40 minutes two
controllers dispatched implementers into ONE working tree; each worker read the
other's edits as corruption, one ran `git stash push` on the other's files
twice, and the verdict the interrupted FIRST session never recorded had to be
re-dispatched -- lost at its own 02:32 interruption, before the bare resume
that caused the collision, not because of the collision itself (fix wave,
2026-09-20 whole-branch review, Minor 7). Nothing was destroyed only because
the stash held a superset and both controllers stopped when they found each
other.

**The rule:** before dispatching anything against a ledger you did not create in
this session, run `ListAgents` and look for a live session whose name or
`--check` output names this repo or this branch. If one exists, message it and
wait for its answer before touching the tree. A ledger on disk is a claim that
work is in progress, not a claim that nobody is doing it. Record in the ledger
which session owns the branch from that moment on.

###### A per-task lint gate cannot see an annotation go stale in a LATER task

Task 2 of a 13-task plan added `dl:ok unused-public-symbol` on a routine nothing
called yet. Task 3 called it. The annotation was stale from then on and survived
TEN more tasks, every one of which reported "0 findings on my lines" truthfully
-- the marker was not on their lines. The whole-branch review's lint sweep is
what caught it. Separately, 13 real findings on branch-authored lines surfaced
only at the end, because per-task "touched lines" filters miss lines ADJACENT
to a hunk and lines swept into a later task's rebuilt block.

**The rule:** the final whole-branch review dispatch MUST include a
stale-annotation sweep and a branch-wide lint over the FULL diff
(`<merge-base>..HEAD`), not the union of per-task hunks:

```
drag-lint lint-all --db <db> --enable multiple-statements-per-line,magic-literal,commented-out-code
one drag-lint lint <unit> --db <db> --enable ... per changed unit   (review-marker-stale included; lint takes ONE path)
```

Run `review-marker-stale` WITH the same `--enable` rules the branch's `dl:ok`
markers suppress, never on bare defaults: a suppressed rule that is OFF makes
every marker for it read as stale, because the finding it suppresses cannot
fire to prove the marker still matters. Measured 2026-09-20: 13 false
positives on defaults, 0 with `--enable magic-literal` (the rule this branch's
markers suppress) (fix wave, Minor 8).

and every `dl:ok` the branch ADDS is re-checked against the final tree: does it
still suppress a LIVE finding, and does its reason still hold. A marker whose
finding no longer fires is removed in the fix wave, not carried. The owner's
standard is that a linter message means something; a stale annotation is the
first thing that teaches a reader to skim.

##### Building

Use the `delphi-build` skill. For the CLI specifically,
`build\build_draglint_win64.bat` is the right entry point: it builds Win64 Debug,
stages the tree-sitter companions beside the linked exe, syncs `rules\` to both
exe directories, and deploys to `third_party\dll-win64\`. The deployed binary is
Win64 **Debug**, not Release.

Never invoke the engine by bare name -- `NoDefaultCurrentDirectoryInExePath` is
set, so `drag-lint ...` resolves off PATH to a stale build. Use `.\drag-lint.exe`
or a full path.

#### Two index runs on one database (2026-10-28, backlog item 12)

Two writers on one DB are serialised by `BEGIN IMMEDIATE`: the writer connection takes the lock at StartTransaction and every post-walk resolve pass (calls, ancestry, helpers, unit-uses, dispatch) opens its transaction ABOVE its candidate reads. Before, a second writer's per-file reindex could re-issue symbol ids between a pass's reads and its writes (`FOREIGN KEY constraint failed`, or a silently wrong ancestor id). A second writer WAITS for the lock: as long as the holder's heartbeat seq advances (1.41, the holder found through `status<TAB>beat<TAB>writing` on the heartbeat pipes, see `docs\wiki\heartbeat.md`), and until no holder has advanced for the writer timeout (120 s, was 5 s; override with the environment variable `DRAGLINT_BUSY_TIMEOUT_MS`, milliseconds) -- so a holder with no heartbeat keeps the fixed 120 s; readers keep 5 s. A wait past 5 s that saw progress prints one NOTE on stderr; guard: DLTester area `ps2604b` (`DLT.Ps2604b.BusyBeat`). A stale-resolver or `--resolve-only` run clears the call edges INSIDE the calls pass's transaction, so readers keep the previous edges until it commits; a reader of a database an index run is writing (its `<db>.indexing.lock` is live) gets a NOTE on stderr (1.41 IDX-HALFREAD, `tests\autotest\run_index_halfread_guard.ps1`). Guard (C6 = a 20 s hold): `tests\autotest\run_index_two_writers_fk.ps1`.
