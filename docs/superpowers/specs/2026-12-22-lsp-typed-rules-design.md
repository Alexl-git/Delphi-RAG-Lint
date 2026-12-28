# Typed rules: DelphiLSP types + DB schema (drag-lint 2.2 design, lane LSP3D)

Status: DESIGN ONLY (no product code). Owner item Q17 "LSP-3 / P17" (FEATURE-QUEUE-210.md line 41, 2026-12-20):
"DelphiLSP-backed rules that need compiler types + DB schema, e.g. AsInteger on a DECFLOAT column -- one 2.2 design lane".
Base: 5e2945f01. Written 2026-12-21 (file dated 2026-12-22 as briefed).

## 0. What earlier work already settled (read first)

| source | finding this design builds on |
|---|---|
| LSPV-SPIKE 1.69 (`tools\lspv-spike\RESULTS.md`) | DelphiLSP diagnostics are a fast one-unit compile gate; shipped as `verify-edit` / `--verify-edits` (1.70). |
| LSPSPIKE 1.71, commit 2af722f97 (`tools\lspv-spike\RESULTS-QUERY.md`, not merged to main) | hover p50 41-46 ms, definition p50 105 ms (drag-lint.dproj, machine at 90 % CPU); a typed signature for 419 of 420 names; NO type for operators and literals; NO column facts (`F.AsInteger` = `TField.AsInteger: Integer`). Idea 3 (type + schema rules) PARKED: `schema-type-mismatch` (1.54) covers the accessor case, the rest is data flow or a compiler-warning mirror. |
| N34 2.0 recount (`C:\TEMP\claude\lanes\v171\N34\NOTES.md`) | of the index's UNTYPED receivers, DelphiLSP hover named member + type for 47 of 50 sampled CLIENT sites; project-code untyped sites 394 (CLIENT) / 539 (SERVER), largest class with-scope (230 project sites in both DBs). |

So this design does NOT re-open "DelphiLSP knows column types" (it does not). The owner's reopened item is valid for a
narrower reason, measured below: (a) the schema rules are SILENT on the owner's own projects today, and (b) a set of rules
needs the static type of an expression the index cannot type (with-scope, typecast, call chain, generic, inline var,
left-hand side of an assignment, Format arguments). DelphiLSP closes (b); (a) is a schema-plumbing problem that needs no
DelphiLSP at all and is the cheapest win (slice S2).

## 1. Measurements made for this design (2026-12-21, private copies only)

All on copies: index `C:\TEMP\claude\lanes\v171\N34\scratch\Micronite2027.sqlite` (N34's copy of the 2.0 re-parse),
repository copy `C:\TEMP\claude\lanes\v171\LSP3D\scratch\Micronite.dlrepo` (of `C:\Projects\DB\ORM3\COMMON\_DL-REPO\`).
Engine `third_party\dll-win64\drag-lint.exe` 2.0.x, `sql` verb (read-only authorizer). No real DB written, nothing indexed.

### 1.1 Schema side of ORM3

* `C:\Projects\DB\ORM3\CLIENT\_DL-REPO\` and `...\SERVER\_DL-REPO\` do not exist. The only repository is COMMON's
  `Micronite.dlrepo`, schema 8 (engine is at 12; no `DL_DATASET_HOMES` / `DL_DATASET_ORIGINS`). The schema rules resolve the
  repository of `--project` (default `<project folder>\_DL-REPO\<base>.dlrepo`), so for Micronite2027 and
  MicroniteMW1Service `schema-type-mismatch` has NO facts and is silent.
* COMMON repo: 2637 field rows, 137 datasets. Column types (FIELD_TYPE): DOUBLE PRECISION 566, INTEGER 531, VARCHAR 420,
  BIGINT 346, BOOLEAN 132, TIMESTAMP 76 (70 nullable), BLOB 62, CHAR 59, SMALLINT 13, TIME 3, DATE 1. **DECFLOAT: 0.**
  The owner's example is forward-looking (Firebird 4 stack, ORM3 objects redo); fixtures must be synthetic DDL.
* 31 enum columns over 17 enum types (`ISENUM`, `ENUMTYPE`, e.g. `FOLDERS.LOTSTATUSCODE` -> `TLotStatusCode`).

### 1.2 Accessor sites in CLIENT project code

445 `FieldByName('X').AsXxx` sites under `C:\Projects\DB\ORM3\`. 440 name a field the repository knows; 312 name a field
with ONE column type across all tables (the rest: the same name has different types in different tables). Joined by field
name only (a candidate list, not findings -- the dataset-to-table link is missing, see 1.4):

| accessor on column type | sites | today |
|---|---|---|
| AsInteger on BIGINT | 12 (+44 where the name is BIGINT in some tables) | not a `schema-type-mismatch` class at all (truncation, not a raise) |
| AsInteger on CHAR | 3 | an existing class, silent (no repository) |
| AsString on VARCHAR, AsInteger on INTEGER, AsFloat on DOUBLE, AsLargeInt on BIGINT, AsBoolean on BOOLEAN | 285 | correct |

Real candidate sites (AsInteger on a BIGINT-only name): `CLIENT\Blueprint4.ViewModel.pas:4091`
`FMTOperation.FieldByName('FLDRID').AsInteger`, `:4145-4147` (`MASTERID`, `FLDRID`, `OPERID`),
`CLIENT\AssignGroups.ViewModel.pas:392-395`, `CLIENT\AssignTools2.ViewModel.pas:395-398`, `CLIENT\uAutoTest.pas:725`
`DSF.DataSet.FieldByName('FLDR_SYSTID').AsInteger`.

The index already types these receivers: of 1,755 `As*` refs outside Program Files / third-party, 1,746 carry
`receiver_type_text`. For
`FieldByName(...)` accessors DelphiLSP adds nothing the index lacks. Its value is at the other sites (1.3, section 2).

### 1.3 DelphiLSP cost on the owner's project (new measurement)

`LspqSpike.exe` (from 2af722f97, built privately into the lane worktree, not committed) against
`C:\Projects\DB\ORM3\CLIENT\Micronite2027.delphilsp.json`, bin64\DelphiLSP.exe, 7 CLIENT units (429-4,690 lines), 56
accessor positions, hover + definition, 2 rounds, one request at a time, machine at 4-34 % CPU. Raw:
`C:\TEMP\claude\lanes\v171\LSP3D\scratch\out.tsv`, points `...\points.tsv`.

| step | time |
|---|---|
| initialize + initialized (handshake) | 158 ms |
| first request of the session (project load inside DelphiLSP, first unit) | 8,419 ms |
| first request in each further unit (didOpen + parse + answer) | 34-52 ms |
| hover, round 1 / round 2 | p50 30 / 29 ms, p90 40 / 42 ms, max 52 ms |
| definition, round 1 / round 2 | p50 245 / 231 ms, p90 271 / 260 ms, max 415 ms |
| whole run, 224 requests | 38.6 s |

* 56 of 56 hovers answered; every one is `property TField.AsXxx: <type>` with a `Data.DB.pas#line` link (no column).
* No access violation in this session (the 1.71 spike saw one on drag-lint.dproj at shutdown); `alive=TRUE` at the end.
* Per-file cost once warm is dominated by the sites asked, not the open: about 35 ms per unit + 30 ms per hover.
  Definition is 8x hover and is asked only where hover's link is missing (1.71: hover carries a link for 416 of 420).
* Budget for a project: CLIENT doubtful sites (section 3.2) are about 2,000 -> about 60 s warm + 8-10 s cold. The
  rejected alternative (every ref, 1.71 estimate 105 per unit) is 50 min for drag-lint's own index.

### 1.4 The dataset-to-table link is the real gap of the schema rules

ViewModel accessors read pipe-fed memory tables (`FMTOperation`, `FMTAssigned`): no SQL text in the unit, no `TableName`.
`schema-type-mismatch` therefore judges none of them even with a repository. The 2.0 repository (schema 12) records this
link in `DL_DATASET_HOMES` / `DL_DATASET_ORIGINS` (`repo read-dfm`); COMMON's file predates them. DelphiLSP cannot supply
it. A rule that joins by field name alone would print guesses as facts (the defect 1.71 found in `typeat`): forbidden here.

## 2. Candidate rules (13)

Column "needs": T = static types of expressions the index cannot type (DelphiLSP), S = schema facts (field repository),
D = form facts (.dfm). "Index alone today" says what the engine already has. Real examples are from ORM3 code unless marked
PATTERN (no live site found in this lane's sample; the slice must find one or drop the rule).

| # | rule id (proposed) | needs | what it reports | example | index alone today |
|---|---|---|---|---|---|
| R1 | `schema-precision-loss` | S (+T at with/var sites) | `AsInteger` / `AsSmallInt` on BIGINT, INT128, NUMERIC(p,s>0), DECFLOAT; `AsFloat` / `AsSingle` on DECFLOAT(34), NUMERIC(18,s), BIGINT above 2^53 | `Blueprint4.ViewModel.pas:4091` `FieldByName('FLDRID').AsInteger`, FLDRID BIGINT; owner's DECFLOAT case (synthetic) | FieldByName sites: yes, once S2 lands; with/var sites: no |
| R2 | `schema-type-mismatch` widened | T + S | the 1.54 classes at sites the index cannot reach: inside `with Q do ... FieldByName('X').AsInteger`, a field kept in a variable (`F := Q.FieldByName('X'); ... F.AsDateTime`), an inline `var F := ...` | with-scope is the largest untyped class (N34: 230 project sites); `F` variables: data flow + T for the variable's type | no |
| R3 | `nullable-read-as-value` | S + T | `AsDateTime` / `AsInteger` / `AsFloat` of a NULLABLE column into a non-Variant target without an `IsNull` check in the routine (NULL reads as 0 / 1899-12-30) | 70 of 76 TIMESTAMP columns are nullable; owner rule "no NULL, none-date in DB" (memory 2026-12-06) | column side yes, target type at member/with sites no |
| R4 | `narrowing-assign-from-field` | T | `I := F.AsLargeInt` with `I: Integer` / `Word` / `Byte` -- silent truncation, no compiler warning | the index's line-join FOUND ONLY A FALSE PAIR: `ControlPlan2.ViewModel.pas:841` (`for I:= ...` beside `PidF[I].AsLargeInt:= 0`). Needs AST assignment + T, not a line join | no |
| R5 | `enum-ord-out-of-domain` | S + T | `FieldByName('LOTSTATUSCODE').AsInteger := Ord(X)` where X's enum type differs from the column's `ENUMTYPE`, or a literal outside the enum | 31 enum columns, e.g. `FOLDERS.LOTSTATUSCODE` -> `TLotStatusCode` | column side yes, type of X at member/call sites no |
| R6 | `param-type-mismatch` | S + T | `ParamByName('P').AsXxx := v` where the SQL binds `:P` to a column of another kind, or v's type narrows it | PATTERN (ParamByName accessors exist; SQL-to-param binding is in `DRagLint.V154.SqlText`) | partly |
| R7 | `string-length-overflow` | S + D + T | `FieldByName('CODE').AsString := Edit1.Text` where CODE is VARCHAR(n) and the editor's `Properties.MaxLength` is 0 or > n (Firebird "string right truncation" at Post) | 420 sized VARCHAR columns; PATTERN for the editor side | no |
| R8 | `with-shadowing` | T | a name in a `with X do` body that both X's type and the enclosing scope declare (the compiler picks X's; the author often meant the outer one) | `COMMON\OBJECTS\uPLANLIST.PAS:2534` `pnl_AcNumber.Caption` inside a with (with-scope class, N34) | no -- the index cannot do with member lookup (N34 X5) |
| R9 | `unchecked-hard-cast` | T | `TDescendant(Expr)` where Expr's static type is an ancestor and no `is` / `Supports` check guards it in the routine | `CLIENT\BASICSF.pas:5887` `TcxGridDBColumn(AView.Items[i]).DataBinding.FieldName` (Items is `TcxCustomGridTableItem`) | cast target yes, operand type no (typecast class, 46 project sites) |
| R10 | `spring-implements-mismatch` | T | `RegisterType<TImpl>.Implements<IFoo>` where TImpl does not implement IFoo (Spring4D raises at Build, the compiler is silent) | `CLIENT\uClientContainer.pas:59` `GlobalContainer.RegisterType<TmcSTATIONS>.Implements<ImcSTATIONS>.AsSingleton` (generic class, N34) | heritage yes, the generic arguments of the chain no |
| R11 | `format-arg-type` | T | `Format('%d', [Q.FieldByName('AMT').AsFloat])` -- argument type vs the format specifier (EConvertError at run time; the compiler does not check) | PATTERN | literal args yes, member/call args no |
| R12 | `float-equality` | T | `=` / `<>` between two Double / Extended / Single operands (DelphiLSP answers null on operators: the rule types each operand) | PATTERN | simple locals yes, member paths no |
| R13 | `interface-object-mixing` widened | T | the shipped rule, at with / call-chain / generic receivers it cannot type today | existing rule, N34 classes | partly |

Not candidates: implicit string/AnsiString (compiler W1057/W1058, already in `--merge-diagnostics`; a rule would be a
mirror, refused by the 2026-11-23 ruling). Overload choice at a call (N34 X2, 809 `ambiguous` edges in project code) is a
resolution improvement, not a rule -- see S7.

## 3. How DelphiLSP is driven

### 3.1 Process

* Reuse `TLspVerifyClient` (`src\lsp\DRagLint.LSP.VerifyClient.pas`: `Start`, `Handshake`, `Request`, `Notify`,
  `Shutdown`; child in the drag-lint job object) and the settings discovery of `verify-edit` / `verify-index`
  (`<project>.delphilsp.json` beside the .dproj or `--delphi-lsp-config`; `--delphi-lsp <exe>`, `--delphi-lsp-bits`;
  `DRagLint.LSP.Proxy.Settings` for units an older settings file misses).
* ONE DelphiLSP per run and project configuration, one request in flight to start with. Whether DelphiLSP gains from
  several requests in flight was never measured; S1 measures 1 vs 4 before deciding.
* New verb `typefacts` (status `internal` in 2.2, like `verify-index`):
  `drag-lint typefacts --project <X.dproj> [--db <db>] [--sites doubtful|rules|all] [--max-sites N] [--budget-s N]
  [--timeout-ms N] [--json]`. It reads the index, chooses sites (3.2), asks hover, falls back to definition only when the
  hover has no declaration link, writes facts (4), prints counts: asked / answered / null / error / skipped / cached.
* Order: files grouped, didOpen once per file (didClose after its sites), sites in line order. On a timeout of one request:
  record `error`, go on; after 3 consecutive timeouts or the process gone: restart once, then stop with `INCOMPLETE`.

### 3.2 Which sites are asked (never "every ref")

Each typed rule declares a site query over the index; the collector asks the union:
1. untyped receivers in project code (N34 population: no symbol, no external target, no receiver type, no ref_types row);
2. names inside `with` bodies in project code (R2, R8, R13);
3. operands of hard casts and generic-chain receivers (R9, R10);
4. left-hand sides of assignments whose right-hand side is a field/param accessor, and inline `var` declarations (R3, R4);
5. arguments of `Format` / `FormatFloat` calls that are not literals (R11), operands of `=` / `<>` that are not locals (R12).
Third-party and library files are never asked (their facts are not rule input). `--sites all` exists for verify-index-style
measurement only.

### 3.3 Caching and staleness

A fact is keyed by `(file path, content hash, line, col)` and stores the DelphiLSP version, a hash of the settings that
change typing (`settings` of the .delphilsp.json: search path, defines, platform), the answer, and the DECLARATION file +
its content hash taken from the hover link. A fact is used only when the site file's hash AND the declaration file's hash
still match and the settings hash matches; otherwise it is stale and silently ignored (rule silent at that site, counted as
`stale` in the lint coverage line). A re-run asks only missing or stale sites (measured cost then scales with the edit).
An edit that changes a type without touching either file (e.g. a define) is caught by the settings hash; a change in a
third unit that re-types an inherited member is NOT caught -- accepted, named in the coverage text, cleared by `--rebuild`.

### 3.4 Timeouts and budgets

Defaults (from 1.3): handshake 60 s, first request 30 s (8.4 s measured), each further request 5 s (max seen 415 ms),
run budget `--budget-s 300`. A budget stop is `INCOMPLETE` with the count of unasked sites, never "clean".

## 4. Where the results land (no extraction bump)

Decision proposed: a SIDECAR SQLite beside the index, `<project folder>\_D-RAG\<base>.typefacts.sqlite`, table
`type_facts(file_path, file_hash, line, col, name, lsp_type_text, owner_qname, member_name, decl_path, decl_line,
decl_hash, settings_hash, lsp_version, outcome, asked_at)`.

* `DRAGLINT_EXTRACTOR_VERSION`: NO bump. Nothing the parser, grammar or emitted symbols/refs/uses/call edges do changes.
* Index schema: NO change (sidecar). The index stays writable only by `index`; DelphiLSP runs (minutes) never hold the
  index write lock the IDE plugin and the indexer need.
* Resolver baseline: NO re-pin in S1-S6, because the resolve pass does NOT read the sidecar. (Memory 2026-12: "a reader the
  resolve pass depends on IS resolve surface".) Only lint rules and, optionally, `typeat` / hover read it.
* S7 (optional, owner question Q5) would let the resolve pass use facts to fill `ref_types` / pick `call_edges` targets.
  That IS a resolution output change: resolver baseline re-pin, resolver version bump, still no extractor bump and no
  re-parse (re-resolve only, from stored parses).
Alternative rejected unless the owner prefers it (Q3): a `type_facts` table inside the index DB -- one file, but an index
schema bump, and long writes beside the indexer.

## 5. How schema facts come in

* Source of truth stays the field repository: `repo import-fb` / `repo seed-fb` / `repo refresh-schema` read Firebird
  metadata into `DL_FIELDS_INFO` (FIELD_TYPE, FIELD_SUBTYPE, FIELD_LENGTH, FIELD_SCALE, FIELD_PRECISION, NULL_FLAG,
  DOMAIN_NAME, ENUMTYPE, CHAR_LENGTH). DECFLOAT(16/34) and INT128 are Firebird 4 types 24/25/26 -- S2 checks that
  `import-fb` maps them (today no column of the owner's DB has them, so this was never exercised).
* Read by the rules through `DRagLint.FieldRepo.SchemaFactsEx` (`ISchemaFacts`), as `schema-type-mismatch` does
  (`src\lint\v154\DRagLint.V154.SCHEMA.Support.pas`, `FactsOf`). No new loader.
* Dataset-to-table link: SQL text (`DRagLint.V154.SqlText`), `TableName`, and the schema-12 `DL_DATASET_HOMES` /
  `DL_DATASET_ORIGINS` (`repo read-dfm`). A site whose dataset has no stated table stays silent (1.4). Never join by field
  name alone.
* ORM3 plumbing (S2): a project may name a repository other than `<project folder>\_DL-REPO\` (config key or `--repo`),
  so CLIENT and SERVER can use COMMON's file; `lint-all` prints one stderr line when the named repository is older than
  schema 12 ("run repo migrate --apply").

## 6. Failure modes

| situation | behaviour |
|---|---|
| no DelphiLSP.exe (no RAD Studio, build server) | `typefacts` exits 2 `NOT CHECKED: no DelphiLSP`; T-rules silent; `lint-all` coverage line `typed rules: no facts (DelphiLSP not run)` -- never a silent clean |
| no / unreadable `.delphilsp.json` (project never opened in the IDE) | same, names the missing file and the one-click fix (open the project once in RAD Studio) |
| Community Edition | UNMEASURED. CE ships code insight; whether bin64\DelphiLSP.exe exists and answers headless without a full licence is not known (owner question Q4). Design: detect by a handshake, never by edition name |
| licence prompt / DelphiLSP refuses to start (the big test machine move, open with Embarcadero) | handshake timeout -> NOT CHECKED, one stderr line |
| project does not compile | DelphiLSP still answers names in compiling regions; units it cannot parse answer null -> `null` outcome, rule silent there; 1.71 did not measure non-compiling code (S1 adds one fixture) |
| DelphiLSP access violation at shutdown (1.71) | answers already stored are kept; exit code of the child is ignored after `shutdown` was sent |
| timeouts | 3.1 / 3.4; INCOMPLETE with counts |
| stale facts | 3.3; counted, rule silent |
| facts from another configuration (Win32 vs Win64, Debug vs Release defines) | settings hash differs -> stale |
| repository missing or older than 12 | S-rules silent as today; stderr names the file (S2) |
| a site the index and DelphiLSP disagree on | the rule trusts DelphiLSP for the TYPE, the index for the DATASET/TABLE; a disagreement on the symbol is logged to verify-index style output, not reported as a finding |

## 7. Test strategy (no live IDE, no DelphiLSP in the battery)

* Pure halves first (TDD, RED then GREEN): hover-markdown parser (`[Data.DB.pas:765](file:///...)` + fenced signature ->
  owner, member, type, decl path/line) on RECORDED answers: this lane's 56 CLIENT hovers (`scratch\out.tsv`) and the 1.71
  spike's 420 (`2af722f97`). Property / function / variable / generic / inline-var / null shapes each get a case.
* Collector end-to-end with the existing stub server `tests\autotest\fixtures\lspproxy\LspStubServer.dpr` in SCRIPTED mode
  (it already answers scripted results with a correct Content-Length and logs requests): scripted hovers for a small
  fixture project, asserts on the sidecar rows, on cache hits after a re-run, on staleness after a file edit, on timeout
  -> INCOMPLETE, on missing exe -> NOT CHECKED (exit 2).
* Rules on a fixture index + a fixture `.dlrepo` + a fixture sidecar: each rule gets a positive control (fires), a negative
  (correct accessor), a "no fact" case (silent + counted), a "stale fact" case (silent + counted). The coverage line is
  asserted by its exact text (memory: a renamed output line made guards vacuous).
* Synthetic Firebird DDL fixture with DECFLOAT(16), DECFLOAT(34), INT128, NUMERIC(18,4), nullable TIMESTAMP, an enum
  domain -> `repo import-fb` on an embedded test DB if the battery has one, else a hand-written `.dlrepo` fixture built by
  the `repo` verbs (never by raw SQL).
* FireDAC behaviour behind R1 (what `TLargeintField.AsInteger` does above 2^31, which field class FireDAC creates for
  DECFLOAT on Firebird 4) is pinned by a small Delphi test in S2, not assumed.
* Live check (manual, optional, owner box only): `typefacts --project C:\Projects\DB\ORM3\CLIENT\Micronite2027.dproj` on a
  COPY of the index; compare counts with section 1.

## 8. Slices

| slice | size | model | content | depends on |
|---|---|---|---|---|
| S2 | S | session (FireDAC behaviour must be pinned, judgment) | schema plumbing: repository named per project (CLIENT/SERVER -> COMMON), schema<12 stderr line, `import-fb` maps DECFLOAT/INT128, R1 `schema-precision-loss` at the sites the index already types (no DelphiLSP). Ships value alone | - |
| S0 | S | sonnet | hover-reply parser + fact record, pure unit, recorded fixtures | - |
| S1 | M | session | `typefacts` verb: site queries 3.2, TLspVerifyClient driving, sidecar store, cache/staleness 3.3, budgets 3.4, stub-server tests, measure 1 vs 4 in flight | S0 |
| S3 | M | sonnet | facts reader for rules + coverage line; R2 widened, R3, R1 at with/var sites | S1, S2 |
| S4 | M | sonnet | type-only rules R8, R9, R10, R4 (AST assignment, not line join) | S1 |
| S5 | S | sonnet | R5, R6, R11, R12, R13 widened; R7 only if its PATTERN finds a live site | S3 |
| S6 | S | sonnet | docs-sync: `--help`, README rule counts, AI-USAGE verb list, featuregen entry + wiki page `typed-rules.md`, guard | S1-S5 |
| S7 | M | session | OPTIONAL (Q5): resolve pass reads facts for `ref_types` / overload edges; resolver re-pin, no extractor bump | S1 |
| S8 | S | sonnet | IDE: the proxy's warm DelphiLSP collects facts for the saved unit (no second DelphiLSP) | S1 |

Wall-clock as HPS: S2 + S0 in parallel; then S1; then S3 / S4 / S8 / S7 in parallel; S5; S6. Each rule slice is lint-clean
by the repo rule (both `lint` and `lint-all`, `--enable magic-literal,multiple-statements-per-line,commented-out-code`).

## 9. Owner questions (click-level; answer in C:\TEMP\claude\lanes\v171\OWNER-LIVE-RESULTS.md, one line each)

* **Q1 -- repository for CLIENT and SERVER.** Only `C:\Projects\DB\ORM3\COMMON\_DL-REPO\Micronite.dlrepo` exists (schema 8).
  Write `Q1: COMMON` to let both projects use it (S2 adds the setting; an agent then runs `repo migrate --apply` on it), or
  `Q1: own` for one repository per project, or `Q1: later`.
* **Q2 -- DECFLOAT.** Today 0 of 2637 columns are DECFLOAT; 566 are DOUBLE PRECISION. Write `Q2: yes <tables>` if the ORM3
  redo will use DECFLOAT (and which accessor you want there: `AsBCD`, `AsFMTBCD`, `AsString`), or `Q2: no` (R1 then
  covers BIGINT / NUMERIC only, DECFLOAT stays in the fixture).
* **Q3 -- where facts live.** `Q3: sidecar` (recommended: `_D-RAG\<project>.typefacts.sqlite`, no index schema change) or
  `Q3: index` (one file, index schema bump).
* **Q4 -- Community Edition.** Is there a machine with Delphi CE? If yes, write its name; an agent runs
  `"<CE bin64>\DelphiLSP.exe"` through `drag-lint verify-index --dry-run` + one handshake there. If no, write `Q4: none` and
  the docs say "CE untested".
* **Q5 -- let the resolver use DelphiLSP facts (S7)?** `Q5: yes` makes find-callers / with-scope resolution better on
  machines that ran `typefacts`, but answers then differ between machines with and without DelphiLSP. `Q5: no` keeps the
  index DelphiLSP-free (recommended for 2.2).
* **Q6 -- default on or opt-in.** `Q6: opt-in` (recommended: `lint-all --typed` or a prior `typefacts` run) or
  `Q6: auto` (lint-all starts DelphiLSP itself when found; adds about 10 s cold + 30 ms per doubtful site).

## 10. Risks

* Rules that join by field name would be wrong by construction (1.4); the design forbids it, so R1/R2 coverage on
  ViewModels waits for schema-12 dataset origins (`repo read-dfm` on the forms).
* Facts depend on one configuration; a project built for two platforms needs two collections (settings hash).
* The 56-site sample is accessor-only and one project; with-scope / cast / generic sites were sampled by N34 (47/50), not
  timed here. S1 re-measures on its own stratified sample before the budget defaults are frozen.
