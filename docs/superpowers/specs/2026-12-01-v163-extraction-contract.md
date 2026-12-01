# CONTRACTS-163 -- contract C1 (new index facts of the 1.63 extraction bump) -- DRAFT, part EXT163-PREP.0

Status: FROZEN 2026-12-01 by EXT163-PREP.1 (lane/v163-ext commit 1) -- section 0 below overrides every "PROPOSED"
in sections 1-4; those sections are kept as the design text. Original status line follows.
Status (part .0): SKELETON / PROPOSED. Written 2026-11-30 by EXT163-PREP.0 from the specs and a desk read of 1.61.0-alpha
(`git show efeb7e1a9:<path>`). Nothing built, indexed or committed. It is FROZEN by EXT163-PREP commit 1 on
lane/v163-ext (part .1), after the fixture T0 of section 4 has run; until then every "PROPOSED" may change.
Inputs: PLAN-163 sections 0, 2.1, 3.1-3.3; PLAN-162 row 22 + section 2.4; LOOKUP spec (v162\LOOKUP-SPEC, phase-1
text, section 7.2 -- LOOKUP-SPEC rev 3 is being written now: re-read 7.2 before the freeze); 1.61 reports EMIT,
EXTFIX, G79, EXT-PIN, REV-161 REVIEW.md. PENDING: PROBE3 (e) (X5, X7), PROBE3 (a) (X7), CASTLIB (X4), Q163-5 = A
(X3 = expression-argument residual only, applied).

## 0. FREEZE (EXT163-PREP.1, 2026-12-01) -- decisions, T0 results, RED runners

Branch lane/v163-ext @ 79cbe56f7 (1.61 tip). Runners: tests\autotest\run_v163_*.ps1, fixtures tests\fixtures\v163\*,
shared helper tests\fixtures\v163\_lib\V163Lib.ps1. A copy of this file is committed as
docs\superpowers\specs\2026-12-01-v163-extraction-contract.md. RED = run on the 1.61.0-alpha engine copy.

| Row | Runner | 1.61 result | Decision |
|---|---|---|---|
| X1 | run_v163_X1_kept_update | RED on T1b (1.50 ms per rewritten symbol > 0.5); T1 ratio 1.78 passes; T2 identity passes | PERF; design 0.1 |
| X2 | run_v163_X2_include_body | RED 3/4 fail-checks (uBodyHost 13,1 / uExprHost 6,19 parse errors; uExprHost.W lost) | as section 2 |
| X3 | run_v163_X3_expr_args | RED 2 (fX.ToByte, S.Trim ambiguous); PC + negative pass | + cast arg `DoOne(TBar(P))` (X9 runner) is in X3 scope |
| X4 | none yet | CASTLIB (1.62) has not reported | stays CONDITIONAL |
| X5 | run_v163_X5_element_recv | RED 1: only `L[i].X` on a GENERIC default property (TGList<TFoo>) | NARROWED, see 0.2 |
| X6-1 | run_v163_X61_member_mode | RED (column missing) | option A FROZEN: refs.access_mode |
| X6-2 | run_v163_X62_concat | RED (table missing) | string_exprs FROZEN as section 2 |
| X6-3 | run_v163_X63_sql_text | RED (table missing) | member_string_writes FROZEN as section 2 |
| X6-4 | run_v163_X6_t0 (pin) | GREEN | DROPPED: call_literal_args ident rows give class + variable + order |
| X6-5 | run_v163_X6_t0 | RED (table missing) | KEPT: table call_arg_counts, see 0.3 |
| X6-6 | run_v163_X6_t0 (pin) | GREEN | DROPPED: '' is a lit_kind 'string' row with value '' |
| X6-7a | none (no spec text for the fixture yet) | -- | EXT163-FACTS writes its fixture from LOOKUP-SPEC rev 3 7.2 |
| X9 | run_v163_X9_two_tfoo | RED 2 (both DoIt calls ambiguous, not mis-picked) | as section 2 |
| P1 | run_v163_P1_guard_drift | GREEN (guard CAN fail on an unlisted PutV163Foo) | R4 holds |
| P0 | none | needs a reader surface (HasV163Facts) | EXT-READERS / EXT163-EMIT writes it with the probe |

### 0.1 X1 design (EXT163-EMIT)
- Cause narrowed by reading 1.61: FQUpdateSymbol (PrepareStatements, Storage.SQLite.pas ~9746) SETs all 22 columns,
  so every changed row rewrites all SIX symbols indexes (name, qname, file, parent, name NOCASE, qname NOCASE) even
  when only positions moved -- no index holds a position column. A position-moving edit changes ONLY positions for
  kept symbols, and SymbolRowFingerprint (11170) already excludes exactly id/file_id/parent_id/positions.
- Design: compute the new row's fingerprint at claim time with the SAME field order / text as SymbolRowFingerprint
  (one helper over TSymbol, unit-tested for equality against the dataset form); equal -> FQUpdateSymbolPos
  (`SET start_line, start_col, end_line, end_col, impl_start_line, impl_end_line WHERE id = :id AND (<the six>
  IS NOT ...)`, plus parent_id only when it differs); different -> the 1.61 full UPDATE. One execute per row either
  way (no extra round trip).
- MEASURED by PREP.1 (run_v163_X1_kept_update, 800 classes = 4801 symbols, one engine folder each, machine under
  lane load, 1 s resolution): 1.61 emit phase fresh 9 s / position-moving in place 16 s -> T1 ratio 1.78 (PASS),
  T1b extra 1.50 ms per rewritten symbol (FAIL, target 0.5). At 3000 classes: fresh ~100-104 s, move 179 s,
  T1 1.61-1.72, trailing-comment-only edit 1.50 -> the in-place path costs ~1.5x even when NO symbol changes,
  so the per-KEPT-row execute (bind + ExecSQL of the IS NOT probe) dominates, not the index rewrite of changed rows.
  So the RED check is T1b (per row), and the whole-phase ratio T1 is diluted by parse time on this fixture.
- REFUTED hypothesis (probe build, patch kept in the lane scratch x1-probe-bindtypes.patch, reverted): BindSymbolParams
  flips 4 params ftString -> ftWideString on every call (her, pa, dirs, gp); typing them ftWideString once gave
  1.32 ms/row vs 1.50 -- noise, not the cause.
- Next for EMIT, in order: (1) one profiled run (DRAGLINT_PROFILE=1 or a QueryPerformanceCounter pair around
  FQUpdateSymbol.ExecSQL and around Claims.NewKey / NoteEmitted) to split execute vs claim bookkeeping;
  (2) if execute dominates, skip the probe entirely for a kept row whose in-memory fingerprint AND positions equal
  the old row (Claims holds the old fingerprint; add old positions to LoadSymbolClaims' SELECT) -> zero executes for
  unchanged rows, the position-only UPDATE of the design above for moved ones; (3) if bookkeeping dominates, fix
  that. Also measured: 1.61 parse+emit of ONE generated file is super-linear (800 classes 9 s, 3000 classes ~100 s
  = 11x for 3.75x the text) -- a separate X7 intake line (X7-3).
- HASH NOTE: PrepareStatements is NOT in $emitRoutines, so the SQL text of FQInsertSymbol / FQUpdateSymbol /
  FQInsertRef that decides stored rows is outside the extractor hash today. EXT163-EMIT adds PrepareStatements to
  $emitRoutines in the same commit as the X1 change (or moves the SQL into UpsertSymbol); EXT-PIN re-pins once.

### 0.2 X5 narrowed (T0 on fixture x5-element-recv + PROBE3 (e))
- 1.61 ALREADY binds `A[i].X` for a static / dynamic / open array of a project class and for a project class's
  default indexed property (incl. `B.Items[i].X`).
- Open: (a) a GENERIC class's default indexed property (`L[i].X`, L: TGList<TFoo>) -- T not substituted;
  (b) LIBRARY-typed receivers ending ']' / ')' (PROBE3 (e): SERVER 4652 ']' refs, 235 resolved; CmdNextID.Define.Rows[0],
  QRYSave.Params[n], Format().Trim) -- resolver + platform library facts, NOT parser. No new table; ref_types row
  via = 'element' for the receiver, written by the resolver (resolver surface, EXT-PIN re-pins the resolver baseline).
- PROBE3 (e) closed the other 144-owed refs (inherited, property spec, record-constant field): no X5 sub-rows.

### 0.3 X6-5 frozen shape
- Table `call_arg_counts(file_id, call_line, call_col, arg_count, has_parens)`, PK (file_id, call_line, call_col);
  one row per 'call' ref (the ref row with kind 'call' at the same position); `Q.Open;` -> 0 / 0, `Q.Open()` -> 0 / 1.
  Written through PutExtFacts (R4). arg_count agrees with call_literal_args.arg_count where both exist (PC).
  Pre-1.63 DB: no row -> the reader answers "count unknown" (doubt), never 0.

### 0.4 X6-1 frozen vocabulary
- refs.access_mode TEXT NULL, written by the parser on every 'member-access' ref: read | write | readwrite | var |
  addr | ? -- the 1.61 member_accesses.mode words ('read' / 'write') are kept so the positive control can compare.
- Finding for X7 intake (1.61 defect, extraction): member_accesses.mode of a PROJECT member says 'read' for
  `Inc(P.Count)` and for `TakeVar(P.Filtered)` (var argument) -- fixture x61 lines 38 / 39. 1.63: derive
  member_accesses.mode from access_mode (readwrite / var) -- the runner's positive control compares only lines 35 / 37.

### 0.5 Intake list X7 (frozen at 1.62 release + 12 h; open)
- X7-1 member_accesses.mode for Inc / var args (0.4).
- X7-2 an .inc FRAGMENT indexed on its own (Body.inc, Ver.inc) reports its own parse error; with X2 the host
  parses clean but `files=` still counts the fragment's error. EXT163-PP decides: skip a fragment the X2 placeholder
  rule recognises, or keep and document.
- X7-3 parse + emit of ONE big file is super-linear on 1.61 (generated uBig.pas: 800 classes 9 s, 3000 classes
  ~100 s). Size + profile at intake; owner EMIT or PP.
- X7-4 hash blind spot: PrepareStatements (the INSERT / UPDATE SQL text) and BindSymbolParams (what each column is
  bound as) decide stored rows but are in neither $emitRoutines nor $notEmit (both version guards stayed GREEN on
  a BindSymbolParams edit, 2026-12-01). EXT-PIN adds both to $emitRoutines with the 1.63 bump (one re-pin).
- No 1.62 REPORT-FINAL carried a "1.63 (extraction)" line at 2026-12-01 01:15.

## 1. Rules every fact obeys (PLAN-163 3.3 rule for C1)

R1. No fact ships without (a) a RED-then-GREEN extraction runner `tests\autotest\run_v163_X*.ps1`, (b) ONE reader
    that uses it, with a positive control (the reader proves on the fixture WITH the fact, and the same fixture
    WITHOUT the decisive line gives the other answer), (c) a stated answer for a DB that predates the fact: the
    reader reports a DOUBT (RANKED / refused with a reason), never a proof.
R2. "Predates the fact" is NOT "the table is missing". `TSQLiteSymbolStore.Migrate` creates the additive tables on
    any writable open (SCHEMA_DDL_V156 precedent, Storage.SQLite.pas ~9261), so a 1.61 DB opened by a 1.63 engine
    HAS the empty tables. PROPOSED probe `ISymbolStore.HasV163Facts` = all V163 tables exist AND the stored
    `schema_meta.indexer_fingerprint` carries extractor >= 1.63.0-alpha (EMIT confirms the fingerprint text format,
    CLI.pas ~17997 / Storage.SQLite.pas ~22270). A file is re-parsed under a new fingerprint on the bump, so one
    DB-level answer is enough. Runner `run_v163_pre163_db.ps1` pins it (section 3, P0).
R3. DDL: a new array `SCHEMA_DDL_V163` in `src\storage\DRagLint.Storage.Schema.pas` (NOT in the extractor hash),
    created by Migrate, ADDITIVE, probed -> SCHEMA_VERSION stays 28 and SCHEMA_READ_MIN stays 23 unless EMIT
    finds a reason (then INT notes it). Every column referencing symbols(id) is classified in
    SYMBOL_ID_COLUMN_CLASSES (guard run_v153_symid_fk_classes.ps1); every FK child column leads an index (v0.85 rule).
R4. Writers: PROPOSED -- extend `TExtFileFacts` + `TSQLiteSymbolStore.PutExtFacts` (Storage.SQLite.pas 6302; one
    file transaction; already in `$emitRoutines` of run_extractor_version_guard.ps1, already upsert-on-key /
    write-on-difference since 1.61 EMIT). A NEW top-level `Put*/Upsert*/Insert*/Write*` routine instead MUST be
    added to `$emitRoutines` in the SAME commit or the guard's drift check fails ("no storage writer is outside the
    emit list"). Rows are keyed (file_id, ordinal) like call_literal_args, so the parser never needs a ref id;
    readers join refs on (file_id, start_line, start_col).
R5. Row records (`T*Row`) live in `src\core\DRagLint.Core.Model.pas` beside TCallLiteralArgRow. That file also
    holds DRAGLINT_EXTRACTOR_VERSION / DRAGLINT_RESOLVER_VERSION (EXT-PIN's lines): EMIT commit 1 adds the
    records; after that the file is EXT-PIN's (sequential single writer, ledger line).
R6. Texts are normalised with `NormaliseReceiverText` and capped like receiver_text (RECEIVER_TEXT_MAX 4096,
    REF_RECEIVER_TOO_LONG sentinel `(?)`) or like call_literal_args.value (CLA_VALUE_MAX). A capped value is a doubt.
R7. Hashed surface = run_extractor_version_guard.ps1 list at 1.61: src\parser\*, src\preprocess\*, src\index\*,
    Core.Indexer.pas, Doc.SymbolFacts.pas, Analysis.Cfg / DataFlow / Flow.Lattices, Storage.FileMembership.pas,
    and the Storage.SQLite.pas emit routines; resolver surface = tests\resolver-surface.txt (CallResolver.pas whole
    + the Resolve* writers). Only EXT163-* lanes edit it, on lane/v163-ext; version constants + baselines: EXT-PIN only.

## 2. Per row

Legend: NEW = new table/column; RES = resolver only (no stored-fact change beyond derived tables); PERF = no fact.

### X1 -- kept-symbol UPDATE cost (PERF) -- EXT163-EMIT
- Fact: none. Rows must stay byte-identical (all columns incl. ids) between fresh and in-place for symbols,
  symbol_extras, ds_field_accesses, loop_facts, call_literal_args, symbol_trigrams, refs, call_edges (EMIT 1.61 list)
  PLUS every V163 table.
- Owning code: Storage.SQLite.pas `UpsertSymbol` (hashed emit routine -> any change is an extractor change).
- Measure: ONE engine folder, before/after, same fixture; target in-place position-moving edit <= 2.0x fresh.
- Reader test: n/a; RED runner = run_v163_X1_kept_update.ps1 (ratio + row identity).

### X2 -- include that supplies a body / an expression (NEW behaviour, no new table) -- EXT163-PP
- Change: an include the preprocessor blanks 1:1 gets a SAME-LENGTH placeholder chosen by the left context:
  `0` after `=` / `:=` / `(` / `,`; `begin end;` after a routine header; otherwise blank as today. No line or
  column shift (every later byte stays at its offset).
- Owning code: src\preprocess\DRagLint.Preprocess.pas (include handling, ~145-182 doc), Preprocess.Tolerance.pas
  (same-length patch helpers), Core.Indexer.pas include view block (~2663-2740). PP owns these blocks only.
- Observable: `files.parse_errors` / summary `parse-errors=` drops on the hosts; pp_regions / file_includes rows
  unchanged; symbol start lines after the include unchanged.
- Absent in 1.61 DB: n/a (parse quality only).

### X3 -- G-79 residual: overload pick with an EXPRESSION argument (RES) -- EXT163-RES
- Scope (Q163-5 = A): `WriteB(fX.ToByte)`-shaped args (CLIENT 44 / SERVER 47); library-typed shapes NOT in scope.
- Owning code: CallResolver.pas `VariableArgShape` (~6454 at 1.60 numbering) / `NarrowByExactArgTypes` (6570).
  The arg's type comes from the type of its LAST ref (call result / member type, ref_types); check pass order
  (ResolveRefTypes vs ResolveCallTargets, Storage.SQLite.pas 21984 / 22626) before relying on ref_types.
- No new table. Unknown arg type -> stays ambiguous (doubt).

### X4 -- cast refs for library types -- EXT163-RES -- CONDITIONAL on CASTLIB (1.62)
- Today: RedundantCast.pas 1079-1096 refuses on pTypeId <= 0 ('type-not-indexed'); ref_types has no library binding
  for `TStringList(O)`. Contract written only if CASTLIB reports the reader cannot do it from the platform library DB.
- PROPOSED shape if needed: ref_types row with type_symbol_id NULL, type_qname = library qualified name, via = 'cast-lib'.

### X5 -- `A[i].X` element-type receiver -- EXT163-RES -- PENDING PROBE3 (e)
- Need: YADF rename refusal receiver-untyped 25 of 68 (INBOX-2026-11-06-144 "rename").
- PROPOSED (resolver first): when receiver_text ends in `]`, resolve the base, take its element type (static /
  dynamic array element, or the return type of the class's DEFAULT indexed property, incl. generic TList<T> /
  TObjectList<T> with T substituted) and write ref_types (via = 'element') for the receiver; then the member
  binds as for a typed receiver. A NEW parser fact only if PROBE3 (e) shows the parser holds no usable receiver
  text / base ref for the shape. Variant / untyped element -> no binding (doubt).
- The other 144-owed parser refs (`MakeA().Count`, `inherited X`, property specifier, record-constant field name):
  each classed extraction vs reader by PROBE3 (e) -> becomes an X5 sub-row or an X7 intake line.

### X6-1 -- read / write mode of a LIBRARY member access (NEW) -- EXT163-FACTS
- Today: member_accesses.mode exists only when the member is a PROJECT symbol (member_symbol_id NOT NULL; written by
  ResolveCallTargets from the source LINE, CallResolver.MemberAccessMode ~10207 / ~12657).
- PROPOSED A (recommended): new nullable column `refs.access_mode TEXT` (ALTER, additive, v13 precedent), written by
  the parser on every `member-access` ref: 'r' | 'w' (assignment target, incl. `with X do Y :=`) | 'rw' (Inc/Dec
  first arg, compound) | 'var' (var/out argument of a call -- callee unknown at parse time, so a doubt for a
  reader that needs read) | 'addr' (`@X.Y`) | '?' (parser could not decide). NULL = not recorded (pre-1.63 or not a
  member access). Cost: one column on a hot table; touches UpsertReference (hashed) + every `SELECT *` reader.
- PROPOSED B (fallback): sparse table `member_access_modes(file_id, ordinal, line, col, name_text, receiver_text,
  mode)` with rows for every member access whose mode is not 'r' -- smaller, but "no row = read" relies on the
  parser seeing every write shape; rejected unless A's cost is measured too high.
- Choice frozen at PREP commit 1 together with EMIT + FACTS (one line in the ledger).
- Reader: LOOKUP unfiltered proof (`if X.Filtered` no longer a doubt); control: `X.Filtered := True` stays a doubt.

### X6-2 -- operand order of a string concatenation / Format (NEW) -- EXT163-FACTS
- PROPOSED table `string_exprs` (one row per PART):
  file_id, ordinal (expression id in the file), part_index, symbol_id (enclosing routine, NULL at unit level),
  line, col (expression start), shape ('concat' | 'format'), part_line, part_col,
  part_kind ('lit' | 'const' | 'ident' | 'param' | 'call' | 'expr'), part_text (decoded literal / normalised text),
  param_index (index of the enclosing routine's parameter when part_kind = 'param', else -1),
  fmt_arg_index (Format: position in the open-array argument, -1 for the format string and for concat parts).
  PK (file_id, ordinal, part_index); index (file_id, line, col); index symbol_id.
- Scope: a `+` chain with at least one string literal operand; a `Format(` / `FormatSQL(`-named call whose first
  argument is a string literal or a file-local constant. Max 64 parts; more -> one 'expr' tail part (doubt).
- Reader: LOOKUP loader roles (which parameter follows `TABLE=` / `WHERE=`) RANKED -> PROVED; negative twin keeps RANKED.

### X6-3 -- folded string value assigned to a member (NEW) -- EXT163-FACTS
- PROPOSED table `member_string_writes`: file_id, ordinal, symbol_id, line, col (assignment target start),
  target_text (normalised LHS, e.g. `qry.SQL.Text`), name_text (last segment), receiver_text,
  value (folded text when every part is a literal or a constant declared in THIS file, else ''),
  complete (1 = value is the whole right side, 0 = not foldable here), expr_ordinal (string_exprs.ordinal of the
  right side, -1 when the right side is one literal / constant).
  PK (file_id, ordinal); index (file_id, line, col); index name_text COLLATE NOCASE.
- Cross-unit constants are NOT folded at parse time (complete = 0); a reader may fold through the index and says so.
- `SQL.Add('...')` / `SQL.Text` via call stays in call_literal_args (no duplicate rows).
- Reader: LOOKUP S2 (SQL set in code understood like DFM SQL); control: `:= F()` gives complete = 0 -> doubt.

### X6-4 / X6-5 / X6-6 -- CONDITIONAL on fixture T0 (section 4); desk T0 says likely DROP for 4 and 6
- X6-4 CreateForm order: 1.61 already has (i) the .dpr main block in data_flows (1.52 EXTGAPS, DataFlowFacts
  CollectMainBlock) and (ii) call_literal_args rows for `Application.CreateForm(TMainForm, MainForm)` -- both args
  are `Name` candidates not declared in the .dpr -> lit_kind IDENT, with call_line / ordinal giving the order.
  Desk verdict: fact exists -> DROP, if the fixture confirms.
- X6-5 arg count of a call with non-literal args: call_literal_args.arg_count exists only when >= 1 argument
  produced a row; an identifier declared in THIS file as a local / param / field is DROPPED by
  FilterConstCandidates, so `Open(sql)` with a local `sql` has NO row. Desk verdict: gap is real for that shape.
  PROPOSED if kept: table `call_arg_counts(file_id, call_line, call_col, arg_count)` for every call / subscript
  ref, PK (file_id, call_line, call_col) -- or a 'arg' placeholder row kind in call_literal_args (lit_kind 'NONE');
  FACTS picks the cheaper at freeze.
- X6-6 empty literal: LiteralArgValue takes every `literalString` node, `''` decodes to '' -> a row with value ''
  should exist. Desk verdict: DROP, if the fixture confirms the grammar gives `''` as literalString.

### X6-7 -- see finding F1 in REPORT-0: two different X6-7s exist; neither is an extraction row of EXT163-FACTS today.

### X7 -- intake (sized at the intake freeze, 1.62 release + 12 h)
- Sources: PROBE3 (a) FP shapes needing a fact (PENDING -- PROBE3 not run), every "1.63 (extraction)" line of a
  1.62 REPORT-FINAL (none on disk at 2026-11-30 ~18:00), any extraction defect found after the 1.61 tag, X5's
  owed-ref classification (PROBE3 (e), PENDING). Each intake line gets a section here before FACTS / RES take it.

### X8 -- CLOSED, drop the row
- Both limits (include found only by the near search; constant read transitively) were fixed in 1.52.3:
  8e6b6e31e "1.52.3 INCR: ... a near-search include or an indirect constant changed", INCRPP-LIMITS,
  pinned by tests\autotest\run_v1523_INCR_incremental.ps1. The INBOX file still lists them as limits (stale).

### X9 -- REV-161 resolver notes -- EXT163-RES
- for-in cap: CLOSED by 1.61 REVFIX a80fe0071 (one cap for all three implied refs; run_receiver_text_long R7).
- Remaining: `NarrowByExactArgTypes` (CallResolver.pas 6570) compares type KEYS textually -> two units each
  declaring `TFoo` can narrow to the wrong overload. Compare by symbol id when both sides have one; textual only
  when neither does; mixed -> ambiguous (doubt). RES only, no table.

## 3. Cross-cutting runners (PREP)

- P0 run_v163_pre163_db.ps1: index the X6 fixtures with a 1.61 engine COPY, open with the 1.63 engine: every V163
  reader reports doubt; positive control: the same fixture indexed by 1.63 proves.
- P1 guard positive control: a scratch copy of run_extractor_version_guard.ps1's drift check fed a fake
  `PutV163Foo` routine must FAIL (proves R4's guard can fail).

## 4. T0 still to run (part .1, fixture index with a private engine copy, NOT in .0)

X6-4, X6-5, X6-6 as above; F8 / F12 / F17 of LOOKUP spec 7.1 are LOOKUP-RES's T0, not ours.
