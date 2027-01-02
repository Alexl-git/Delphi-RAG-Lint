unit DRagLint.Core.Model;

interface

uses
  System.Generics.Collections;

const
  /// <summary>The engine version, in ONE place.</summary>
  /// <remarks>It used to be written twice: DRagLint.CLI's VERSION said
  /// '1.2.2-alpha' while the LSP handshake's serverInfo.version said
  /// '0.40.5-alpha', eleven releases behind. Editors surface serverInfo.version
  /// in their language-server logs, so anyone debugging the VS Code or Zed
  /// integration read a version that had not existed for months and could not
  /// tell which binary they were actually talking to. Reported from outside
  /// (tree-sitter-delphi13's editor-integration note, 2026-08-09).
  /// This unit is the right home because it is the one both sides already use:
  /// DRagLint.LSP.Server uses Core.Model, and CLI uses LSP.Server, so a
  /// constant here reaches both with no new dependency and no cycle.</remarks>
  DRAGLINT_VERSION = '2.19.0';
  /// <summary>The one-line product description shown by --help, --version, info
  /// and the IDE about box (owner decision 2026-12-24).</summary>
  DRAGLINT_DESCRIPTION = 'Code intelligence for Delphi: explains, checks, documents and refactors your projects.';

  /// <summary>The identity of what this build EXTRACTS from a byte sequence.
  /// Part of the indexer fingerprint; <see cref="DRAGLINT_VERSION"/> is not.
  /// Bump this ONLY when a re-parse is genuinely required.</summary>
  /// <remarks>
  /// WHY THIS IS SEPARATE FROM THE PRODUCT VERSION. The indexer fingerprint used
  /// DRAGLINT_VERSION, so EVERY release re-parsed EVERY database whether or not
  /// extraction had changed. Cutting v1.4.0-alpha -- two memos, an emit-order
  /// sort and some instrumentation, nothing that changes what the parser sees --
  /// forced a full re-parse of ~7,000 library files plus every project index.
  /// That is hours of machine time bought for nothing, and it recurs on every
  /// version bump.
  ///
  /// SEEDED TO '1.4.0-alpha' DELIBERATELY: it is the value DRAGLINT_VERSION had
  /// when this constant was introduced, so the fingerprint STRING IS UNCHANGED
  /// and no existing index is invalidated by the refactor itself. The very first
  /// benefit lands on the next product bump, which will now cost nothing.
  ///
  /// BUMP IT WHEN, AND ONLY WHEN, A RE-PARSE IS REQUIRED:
  ///   * the parser or grammar changes what it produces (tree-sitter version,
  ///     src\parser)
  ///   * an extractor emits new/different symbols, refs, uses or call edges
  ///     (src\index, src\storage's write side)
  ///   * the preprocessor changes which branches are parsed (src\preprocess)
  ///   * a schema change alters stored parse content -- though `schema` is
  ///     already its own component of the fingerprint
  ///
  /// DO NOT bump it for: performance work, lint rules, output formatting,
  /// documentation, the IDE plugin, the LSP, or anything downstream of the
  /// index. Those cannot make a stored parse wrong.
  ///
  /// THE FAILURE MODE THIS INTRODUCES, STATED PLAINLY: forgetting to bump it
  /// after a real extractor change leaves SILENTLY STALE PARSES -- strictly
  /// worse than a redundant re-parse, because the index then looks complete and
  /// answers confidently with fewer results. `--force-reparse` is the manual
  /// escape hatch. Guarded by DLT.T4fs1.ExtractorVersionGuard,
  /// which fails when extractor sources change without this constant moving.
  /// </remarks>
  { 1.14.0-alpha -> 1.15.0-alpha (2026-09-09, PLAN-routine-directives-in-index.md).
    A GENUINE extraction change -- the textbook case this constant exists for,
    not a judgement call: every routine symbol now carries a new emitted fact
    (directives), every class/record member carries another (vis_explicit), and
    the DFM extractor emits a dfm-prop row for every value kind instead of only
    string-valued ones. Schema moves 21 -> 22 in the same change, which would
    force the re-parse on its own through IndexerFingerprint.
    WHAT IS STALE UNTIL THE RE-PARSE, stated plainly: every pre-v22 row answers
    NULL for both columns, so hover and the managed doc block show no
    Directives line, `query --json` reports directives '' for routines that do
    have them, and DFM text search still finds only quoted values. Nothing reads
    WRONG -- it reads SHORT, which is the failure mode this stamp exists to make
    visible rather than silent. }
  { 1.16.0 -> 1.17.0 (2026-09-17, extractor batch): generic type/method NAMES
    drop the parameter list into symbols.generic_params; nested-routine locals
    and inline vars are emitted as local_var; symbol_facts reads/writes_fields
    gain inherited fields via the facts-inherited post-pass. Re-parses every
    index. Spec: docs\superpowers\specs\2026-09-17-extractor-batch-*.md }
  { 1.17.0 -> 1.18.0 (2026-09-23): the define profile now reads the PLATFORM
    PropertyGroups (Base_<P>, Cfg_N_<P>) as well as Base and Cfg_N, so a define
    set only per-platform (Micronite2027: EUREKALOG) is active. That changes
    which IFDEF branches are parsed and which units the project closure
    admits -- the "preprocessor changes which branches are parsed" case.
    Re-parses every index. docs\INBOX-pp-profile-ignores-platform-propertygroups.md }
  { 1.18.0 -> 1.19.0 (2026-09-23, extractor batch 2, ONE bump for three fixes):
    D18 symbol_facts.sql_reads/sql_writes assemble consecutive `<ds>.SQL.Add`
    / `.CommandText.Add` literal lines per receiver before table extraction
    (readers built line by line were lost); D19 the SQL-script extractor keeps
    QUOTED table/column identifiers ("ACTION", "TABLE"), stored the Firebird
    way -- quotes stripped, "" unescaped, case verbatim; P1 the preprocessor
    neutralises Delphi 12+ multi-line string literals before the directive
    lexer and the grammar see them (a body with an apostrophe, or a 5-quote
    delimiter, made the whole unit unparseable). Schema unchanged. Re-parses
    every index. docs\INBOX-defects-found-2026-09-23-rule-work.md D18/D19 }
  { 1.20.0 -> 1.21.0 -> 1.21.1 (2026-10-05, Ref-gap F): a routine whose header
    is the ONLY place its signature exists now emits type_use refs for its
    parameter and return types. 1.21.0 covered implementation-only FREE
    routines; 1.21.1 adds NESTED routines (inside a free routine, a method impl
    or an interface-declared routine), which 1.21.0 missed. 1.21.0 was never
    released, but databases already stamped 1.21.0 hold the incomplete parse,
    so the second bump is what makes them re-parse. Before the fix an imported
    unit whose type appeared only in such a signature read as unused
    (unused-unit-in-uses false positive). Guard:
    DLTester DLT.T4cs2.ImplOnlySignatureTypeUses }
  { 1.21.1 -> 1.22.0 (2026-10-14, two fixes, one re-parse):
    (1) a statement-level `if C then Foo else Bar;` parses as
    (statement (exprIf ..)) -- the inline if-EXPRESSION -- and its bare-call
    branches emitted NO ref; they are now call refs. Siblings in the same
    change: a bare-identifier `ifElse` condition and the three slots of an
    expression-position exprIf now emit 'read'. Guard:
    tests\autotest\run_bare_call_in_exprif_refs.ps1.
    (2) symbol_facts SQL tables were cut at '$' (FIB$ENUMVALUES -> 'FIB', and
    a SELECT FROM such a table lost its read entirely). Guard:
    DLTester DLT.T4gs1.SqlDollarIdentifier. }
  { 1.22.0 -> 1.23.0 (2026-10-23, e3d/extractor-batch, one re-parse):
    (1) a type alias's target emits type_use refs (TTokList = TList<TTok>;
    plain and strong alias). Guard: tests\autotest\run_alias_rhs_refs.ps1.
    (2) routine-local type/const sections emit symbols + refs, and a local
    enum's values are scoped to their routine (TEnumValueDecl.OwnerRoutineId).
    Guard: DLTester DLT.T4gs1.RoutineLocalDecls.
    (3) the member of Self.X records receiver_text 'Self' at insert (read and
    write). Guard: DLTester DLT.T4as3.SelfMemberReceiver. }
  { 1.23.0 -> 1.24.0 (2026-10-25, X batch, ONE re-parse for five lanes):
    (X1) the parser takes a postfix ^ before a member access (P^.K) and a
    member chain off an array element (A[0].K, R.Arr[1].K) records its
    receiver. Guard: tests\callresolve\DLTester DLT.CR.LocalReadChainBind.
    (X4) an enum type declared under the SCOPEDENUMS ON directive carries the fact
    symbols.directives = 'scopedenums'. Guard:
    DLTester DLT.T4ds1.EnumBareReadScoped.
    (X5) the .dproj define reader REPLACES per config group and maps a
    custom config through its own groups, so which IFDEF branches parse
    can change. Guard: tests\preprocess\run_profile.ps1.
    (X6) a hard cast TEnum(x), extracted as a call ref, binds the enum type
    (resolver side; rides this re-parse). X2 is resolver-only. }
  { 1.24.0 -> 1.25.0 (2026-10-26, extract-136 = the 1.36.0 release, ONE re-parse for
    the EXTRACT base, XT-RAISE, XT-POLY, XT-T11 and A7-I):
    (E) a multi-line SQL.Add chain emits its table reads; non-ANSI identifiers and
    paths index. Guards: DLTester DLT.T4gs2.SqlReadsMultilineAdd,
    DLTester DLT.T4cs2.IndexNonansiIdentifiers, DLTester DLT.T4cs2.IndexNonansiPath.
    (RAISE) `raise E` and an `on E: T do` handler emit refs of kind raise / handle.
    Guard: DLTester DLT.T4bs2.RaiseHandleRefs.
    (POLY) a class-reference type emits kind classref; new tables dispatch_edges and
    classref_args (additive, no schema bump). Guards: run_classref_kind.ps1,
    tests\callresolve\DLTester DLT.CR.DispatchEdges, DLTester DLT.T4fs7.FormsCsvV10.
    (T11) untypable receivers record their receiver CST text. Guard:
    tests\callresolve\run_receiver_cst_capture.ps1.
    (A7-I) a PROJECT index preprocesses with the project's ACTIVE build config
    (not Release); its fingerprint gains ;cfg=..;defs=.. (library / folder DBs keep
    theirs). Guard: tests\autotest\run_index_active_config_guard.ps1. }
  { 1.25.0 -> 1.26.0 (2026-10-27, taint wave, ONE re-parse): new additive table
    data_flows (per routine: which source reaches which destination -- call
    argument, member write, field, global, var/out param, Result), emitted by
    DRagLint.Index.DataFlowFacts at index time; no schema bump (member_accesses /
    classref_args precedent). Bumped in T0 (the contract commit) so T1's
    extractor lands under it; no DB may be re-parsed under 1.26.0 before T1 is
    merged (an engine built from T0 alone stores EMPTY data_flows under this
    fingerprint). Plan: docs\superpowers\plans\2026-10-27-taint-interprocedural-plan.md.
    Guard: DLTester DLT.T4cs3.DataflowFacts (T1).
    Later lanes ride the SAME 1.26.0-alpha (no further bump, baseline re-pinned
    within it): INC/INC2/INC3 index only the ACTIVE include files under the
    includer's exact define values ($IF value defines, CompilerVersion, IFOPT,
    true constants, Declared()); ARGOUT trims data_flows rows; REFTYPE emits
    type_use refs for procedural-type signatures, generic arguments, initializer
    expressions and default parameter values; B-FLOW G5 emits a member-access ref
    for a hard cast T(X).M; R4X emits the `on E: T do` handler variable as a
    local_var symbol; lane EXT (1.37.0 gaps triage, 2026-10-28) strips comment
    nodes from routine signatures / declared types / const values (E1),
    mirrors G5 hard-cast receivers in DataFlowFacts (E2) and marks a typed
    constant with symbols.modifiers 'typed' so $IF refuses it (E4).
    Resolver-side companions are DRAGLINT_RESOLVER_VERSION
    1.16.0-alpha (refs.receiver_type_text, library oracle). One full re-parse
    covers all of it. }
  { 1.26.0 -> 1.27.0 (2026-10-30, 1.39 lane x139; outside PR #8 by Jonathas Paiva,
    rebased -- his 1.22.0 numbering predates ours):
    * overloads keep their own bodies: the body span was paired with its
      declaration by comparing the two signature TEXTS, and Delphi lets the
      implementation omit default values and wrap the list -- for those
      overloads the name-order fallback swapped them. The pairing now compares
      the parameter SHAPE;
    * symbol_facts comes from the same PREPROCESSED parse as the symbols
      (under index it came from a raw re-parse, which keeps an IFDEF's first
      branch);
    * the define profile names the Delphi the environment names (VERxxx), and
      CompilerVersion / RTLVersion follow it.
    Guards: run_overload_impl_shape.ps1, DLTester DLT.T2f1.IndexFactsUsePreprocessedParse,
    run_preprocess_compiler_version.ps1. }
  { 1.27.0 -> 1.28.0 (2026-11-01, release 1.39.2): the grammar DLL is rebuilt from
    tree-sitter-delphi13 v1.4.0 (12088ad), which changes the trees every file
    parses to: the 69 directive words parse as names in a name position (aliased
    identifier -- `Message: string;` and `Platform = Integer;` were ERROR nodes);
    `var X: T library;` carries a kLibrary child; Delphi 12+ multi-line strings
    ('''...''') are a token of their own and an ordinary '...' string no longer
    runs past end of line. No extractor code change rides on it (a multi-name
    declaration already emitted every name: DLTester DLT.T2e1.ExtractorMultiNameFields). }
  { 1.28.0 -> 1.29.0 (2026-11-01, 1.40 Phase B, feat/x129 -- ONE bump for the batch):
    * call: a method-resolution clause (`procedure IJob.Execute = RunJob;`) is a
      symbols row 'IJob.Execute' (directives 'resolution', signature '= RunJob'),
      no phantom method; dispatch_edges gains kind 'delegates' for an
      `implements` property (directives 'implements IJob'); a 9th calls stream
      binds `read` refs that name a type (TFoo.Create, C:= TFoo) to the type.
      Guards: run_method_resolution_dispatch, run_implements_delegation,
      run_type_read_bind (tests\callresolve).
    * doc: a trailing doc comment after code opens a new symbol_docs region
      (Parser.DocComments). Guard run_doc_glued_summary_owner.
    * kind: class constructor / destructor rows are kind constructor /
      destructor (were method); new column symbols.is_class_method.
      Guard run_class_method_flag. }
  { 1.29.0 -> 1.30.0 (2026-11-03, 1.42 wave 1, lane/142-int1 -- ONE bump for the wave):
    * grammar: tree-sitter-delphi13 v1.4.1 (ad17f6a) -- a last record field of an
      array / string[N] type without a trailing ';' no longer parses as ERROR
      (GRAMMAR-LASTFIELD). Guard run_grammar_last_field_array.
    * dataflow: index-time data_flows opt in to const-loop pruning (CFG-CONSTLOOP,
      Index.DataFlowFacts). Guard run_dataflow_facts (ConstWhile / ConstRepeat).
    * Storage.SQLite + CallResolver fingerprint units changed with the resolver
      fixes below (calls, sweeper-a) and doc2's doc-line split. }
  { 1.30.0 -> 1.31.0 (2026-11-05, 1.43, lane/143-int -- ONE bump for the wave):
    * preprocess: Delphi 5 and older as a target (D5-COMPILERVER: Expr, Decls,
      Preprocess, Profile, index PPUnitSource; guard run_target_compiler_d5);
      DECLARED with no library to ask reads True at the newest target and says so
      (YADF6; guard run_pp_declared_no_library).
    * index: --resolve-only no longer stamps the indexer fingerprint over stale
      parses (RESOLVE-ONLY-STAMPS; guard run_resolve_only_stale_stamp_guard);
      the library tail is searched in one closure walk (GH13-CLOSURE-TAIL,
      Index.Closure; twin DLT.T170i.TargetBdsLibPath).
    * Doc.SymbolFacts, Storage.SQLite (WAL threshold, stale-stamp count) and CallResolver
      / LibraryOracle fingerprint units changed with the resolver fixes below.
    Decided OUT of this bump: Inc/Dec and var/out arguments stay refs.kind read;
    see the 1.43 release notes, known limitations. }
  { 1.31.0 -> 1.32.0 (2026-11-06, 1.45, lane/145-int -- ONE bump for the wave):
    * parser: ref-gap G6, a member read off a call-rooted receiver (H.Names().FLeaf)
      now emits a refs row (Parser.Delphi13.IsCallRootedReceiver, complement of G5),
      so ref_types, member_accesses and call_edges grow for those shapes. Guards
      DLTester twins TDLT220psf22fRefTypeHelpersTest (run_ref_type_helpers, retired 2.2) and DLT.T2e2.FactsRefTypes (run_facts_ref_types, retired 1.70). The resolver code is unchanged. }
  { 1.32.0 -> 1.33.0 (2026-11-07, 1.46, lane/146-int -- ONE bump for the wave, over 1.45 which never deployed):
    * grammar b12b539: a final `external L name '...'` with no `;` parses (E-SHLOBJ-PARSE, lane b2).
    * parser: refs for `inherited X`, property specifiers (property-spec), `for .. in` iterators, record-constant
      field names (record-field); `absolute` is a read; symbols.directives holds sealed (E-PARSER-NOREFS, lane b1).
    * parser + storage: reraise / raise-expr carry the handler's type; raise and handle rows bind (lane b5).
    * storage write side: ref_element_types (lane b3).
    * Doc.SymbolFacts: purity reads a write to a by-value scalar as no effect (lane b7). }
  { 1.33.0 -> 1.34.0 (2026-11-08, 1.47, lane/147-int -- ONE bump for the wave):
    * grammar v1.4.4 (PR #2): an if statement whose branches also read as expressions is an ifElse
      statement, not an exprIf; about 13 percent of corpus files change trees (lane GP).
    * grammar v1.4.5 (owner ruling 2026-11-08, same unreleased bump, no new constant): Paul McGee's
      seven fixes (lane 148-GX: subrange char bounds, var hints, field callconv chain, codepage
      constant, optional program header, `is` right operand a type, generic `<` token) + the
      asmOrphan recovery node (lane 148-G7); comparison / `is` grouping changes refs and edges.
    * parser: bare / Self / with property and field writes record member_accesses (mode write) and
      the setter call edge (E-USE-EDGES-PHASE2, lane B1).
    * extractor: Markdown text nodes for the graph export (E-PARITY-GRAPHIFY, lane B2).
    * parser: default / indexed property facts ('indexed' / 'indexed default' in symbols.directives)
      (E-RENAME-RESIDUE, lane B5). }
  { 1.34.0 -> 1.35.0 (2026-11-09, 1.49, lane/149-INT -- ONE bump for the wave):
    * grammar v1.4.7 (lane GR): external L without a semicolon yields declProc rows; procExternal
      trees gain index / name children (D5 windows.pas / shlobj.pas, JvShDlg).
    * tree-sitter-dfm v1.2.0 (lane DF): a non-ASCII letter in an object identifier no longer
      truncates the stored symbol name.
    * parser: F()^.M / G(1,2)^.N member-access refs through a postfix deref (lane EX1); the right
      of is as a typerefDot / typerefTpl emits its type_use refs (GA E1, applied by INT).
    * storage schema 24: file_includes, dfm_objects, pp_regions fact tables and a uses list
      written as an include (lane EX2, F4/F5/F6).
    * uses-recover --apply writes header-recovered uses rows (lane HW). }
  { 1.35.0 -> 1.36.0 (2026-11-11, 1.50, lane/151-INT -- ONE bump for the wave):
    * storage schema 25: dfm_properties (every property assignment of a text .dfm) and comment_facts
      (every comment with offsets, kind and anchor) fact tables, additive and probed (lane ST API,
      producers lanes Y2 / W1).
    * Doc.SymbolFacts: returns_owner tier 1 trusts own-file declarations only, independent of the
      index order (lane X2R).
    * Preprocess: one DRAGLINT_PP_TRACE accessor (lane PP; no extraction change, hashed unit). }
  { 1.36.0 -> 1.37.0 (2026-11-11, 1.50, lane/152-INT2 -- ONE bump for wave 152b):
    * storage: string values are stored as written -- FireDAC StrsTrim off, trailing spaces kept
      (lane ST O5; Storage.FileMembership.pas joins the hashed surface).
    * Doc.SymbolFacts: the returns-owner verdict checks reference types against the whole index
      at read time, the declaration line is read past leading attributes, and the covered-by
      walk memoizes (lanes DF O7 / O6F).
    * Flow.Lattices: Automation named-argument values are read, labels are not (lane GF1).
    * grammar: tree-sitter-delphi13 v1.4.10 -- a field may be named Private / Protected /
      Public / Published (lane GR3). }
  { 1.37.0 -> 1.38.0 (2026-11-12, 1.50, lane/152-INT3b -- wave 152c; 1.37 was never deployed, so the
    release still has ONE re-parse):
    * Parser.Delphi13: a bare parameterless routine header that follows a type section in an include
      fragment (loose ERROR tokens at the fragment's top level) is emitted as a symbol (lane RINC2 a).
    * Core.Indexer: a uses-fragment include (every file_includes site in_uses = 1) is not a parse error
      -- no DIAG, no per-file error count, not in parse-errors=; the verdict no longer depends on the
      walk order (lanes RINC item 2, RINC2 c). }
  { 1.38.0 -> 1.39.0 (2026-11-14, 1.51, lane/v151-int -- ONE bump for wave v151):
    * grammar: tree-sitter-delphi13 v1.4.12 (supersedes v1.4.10 above) -- declStringCodePage and
      classBodyOrphan shapes are read by Parser.Delphi13 (lane GR11).
    * facts: an interface GUID literal is stored in symbols.signature, the noreturn directive is
      read, and a DI Register call no longer emits an unresolved fact (lane EXT).
    * include fragments: method bodies inside a code include are emitted as symbols, refs inside an
      include are bound in the host scope (lane INC; the b87964a0e workaround is gone). }
  { 1.39.0 -> 1.40.0 (2026-11-16, 1.51.1, lane/v1511-int -- ONE bump for wave v1511):
    * Parser.Delphi13: type_use for a pointer base type, a generic constraint, a generic method
      implementation header's class and the owner / arguments of TBox<T>.TInner; a dotted or indexed
      property specifier binds (property-spec root, record-field members); the constant of a message /
      dispid directive is read (lane EXT B26).
    * reading: a UTF-8-BOM file with an invalid byte is transcoded as CP1252 instead of failing the
      file (EnsureUtf8Bytes, lane ENC B07).
    * storage schema 26: ref_host_bindings keeps one binding per host for a ref inside an include
      several units include (lane INC2 B10; the resolver bump fills it).
    * grammar unchanged (tree-sitter-delphi13 v1.4.12, see the 1.39.0 entry; D04). B27 (Inline /
      Library as identifiers) was not delivered by the TS session -> 1.51.2. }
  { 1.41.0 -> 1.42.0 (2026-11-19, 1.52.1, lane/v1521-int -- ONE bump for 1.52.1):
    * INITDEP: init_deps facts (initialization / finalization dependencies) are written by the indexer.
    * SRC: the deferred extractor surface patch (slz-SRC) in Parser.Delphi13, Parser.DocComments, Preprocess,
      Index.Plan, Index.DataFlowFacts, Index.DispatchResolver, Analysis.Flow.Lattices, Core.Indexer.
    * grammar: tree-sitter-delphi13 v1.4.14 (6cbc96c; a line comment excludes its trailing CR). }
  { 1.42.0 -> 1.43.0 (2026-11-22, 1.53, lane/v153-grammar -- ONE bump for 1.53):
    * grammar: tree-sitter-delphi13 v1.4.15 (2d7ed53; a subrange bound is a constant expression:
      "set of 1 .. N * 2", shl / and / or / xor / div / mod, parentheses, "0 .. High(Byte) - 1").
    * refs: the const in the bound of a subrange-typed global ("G: 0..CMax"), and the consts and the
      element / index types of a classic local's array / set / subrange / string[N] type (no ref until now). }
  { 1.56.0 -> 1.57.0 (2026-11-29, 1.57, lane NITS-X):
    * call_literal_args: lit_kind 'ident' for an identifier argument whose root the file does not declare as
      const / enum member / enum type (was 'const'), and a string literal is decoded part by part (quoted
      parts, #n / #$n, ^X, triple-quoted multi-line). }
  { 1.57.0 -> 1.59.0 (2026-11-29, 1.59, lane RESOLVE -- ONE bump for 1.59; every index re-parses once):
    * calls: a member call whose receiver chain starts on an earlier line and passes the 512-char
      receiver_text cap (T-11) is declined, no longer bound as a bare call to a same-named routine
      (TCallResolver.ResolveOne, DotQualifiedName). }
  { 1.59.0 -> 1.61.0 (2026-11-29, 1.61, lane EXT -- ONE bump for 1.61; every index re-parses once):
    * refs.receiver_text: the cap is 4096 chars (was 512), and a longer receiver is recorded as the
      sentinel '(?)' instead of '' -- '' read as "no receiver" to every reader (item 10). A subscript
      whose entity passes the cap now gets its index-access ref (was none). }
  { 1.61.0 -> 1.63.0 (2026-12-01, 1.63, lane EXT-PIN -- ONE bump for 1.63; every index re-parses once):
    * new fact tables (contract C1, EXT163-EMIT / -FACTS): refs.access_mode (X6-1), string_exprs (X6-2),
      member_string_writes (X6-3), call_arg_counts (X6-5); member_accesses.mode for Inc / var args (X7-1).
    * an include supplying a routine body or an expression gets a same-length placeholder (X2, EXT163-PP).
    * kept symbols of an incremental run are decided in memory (X1, EXT163-EMIT). }
  { 1.63.0 -> 1.65.0 (2026-12-02, 1.65, lane EXT-DFMEV -- EXT-PIN folds every 1.65 lane into ONE bump):
    * symbol_facts.dfm_event: a .dfm handler binds only to the method of the .dfm ROOT class, or of the nearest
      same-unit ancestor declaring it -- no longer to every same-named method in the unit (TDfmEventBinding.RootClass,
      Doc.SymbolFacts.AnalyzeDfmEvent; INBOX-dfm-event-by-method-name).
    * an attributed routine keeps its kind (constructor) and class-ness; a parameterless implementation header
      binds the parameterless overload (impl lines no longer swapped) (EXT-CTOR).
    * a bare / Self own-field access gets member_accesses.mode (X18); ClassBodyOrphanOwner indexes classes once
      (EXT165-W2). An anonymous method scopes its locals; a class member hides a same-named unit const (X6, X7,
      EXT165-PARSE). arg_count per top-level item, an include after ',' outside uses stays blank, nested includes
      compose (X8, X9, X11, EXT165-PP); DLINC placeholder symbols / refs / literal args are not stored (EXT165-STORE).
    EXT-PIN (2026-12-03) folded all of them into this ONE bump; the guards now hash code only (X16). }
  { 1.65.0 -> 1.67.0 (2026-12-05, the 1.67 extraction block -- EXT168-PIN folds every lane into ONE bump,
    with SCHEMA_VERSION 28 -> 29 and DRAGLINT_RESOLVER_VERSION 1.67.0):
    * call_edges.edge_kind: 'address' for a routine whose address is taken (GitHub #24), NULL = a call
      (EXT168-STORE); the 'no transaction is active' masking in the file commit (EXT168-STORE B).
    * parse rows 3/4/5/7/8 (EXT168-PARSE): .dfm events without the On prefix / dotted / custom names
      (GitHub #22), .dpk 'contains' entries as unit_uses (GitHub #28), noreturn on the implementation
      header of a forward-declared routine, fields of an anonymous record type on a global variable,
      'class abstract'; routine-local inline-record fields and casts to a routine-local type (EXT168-PARSE2).
    * conditional indexing: the define-symbol set + active-code fingerprint per host unit, project_copies,
      the project-copy selection (COND-EXT, COND-SEL); per-compiler library DBs (COND-LIBVER).
    * forward-only resolve streams, param positions, data_flows array DML (STORE2); data_flows ref rows for
      parameter-rooted member chains (EXT-PARAMCHAIN); case-insensitive binding lookups (STORE-CASE). }
  { 1.67.0 -> 1.69.0 (2026-12-13, the 1.69 re-parse block -- EXT169-PIN folds every lane into ONE bump, with
    SCHEMA_VERSION 29 -> 30 and DRAGLINT_RESOLVER_VERSION 1.69.0): G-57 alias facts (alias_slots / events /
    summaries, EXT169-ALIAS); STORE rows DFMOBJ-FIELD, FWREC-2/3 (files.framework, files.form_file_id, .fmx
    store branches), CLASSREF-LIB (classref_args by name), E4W (library-read stream binds writes), INC-QNAME
    (an include's declarations belong to its host; decl/impl halves over two includes are one symbol;
    symbols.impl_file_id), COND-SEL-INACT (file_includes_inactive); PARSE rows INHERITED-EDGE, PARAMCHAIN-LOCAL,
    COND-EXT-ENC, COND-SEL-INACT / PP-INC parse halves, INC-QNAME ParseAsInclude; CFG .dpr-root manifest sections. }
  { 1.69.0 -> 1.70.0 (2026-12-17, INT-170: ONE bump for the 1.70 lanes, with DRAGLINT_RESOLVER_VERSION 1.70.0, no schema change):
    EXT170-A K1 (Nth parameter / enum value by position, child reads ordered start_line, start_col, id), K2 (a System
    built-in is never typed as a same-named type of an unused unit), K3 (hard casts bind only visible types), L-OPAQUE-a2
    (inline vars typed from library results); EXT170-B inferred var / for-in types over whole chains, LinkDfmObjects
    skips a forward class line; LIBSPEED raw SQLite point readers and the conditional seed cache (rows unchanged). }
  { 1.70.0 -> 1.70.1 (2026-12-18, FIXR1, before the 1.70 release; resolver only, no schema change): R1 -- SystemDeclOf
    collapses a System class's forward + full declaration (TObject casts bind again) and a cast binds a type whose unit
    an UNRESOLVED uses entry names ('uses Classes' -> System.Classes.TComponent). }
  { 2.1.0 -> 2.2.0 (2026-12-21, COPYSEL22; the 2.2 merger folds every 2.2 lane into ONE bump): which library units
    cond-select copies into a project index is decided by content only -- a library unit is current when its bytes and
    its includes' bytes match the library's files.sha256 rows (was: any include newer than parsed_at), and the
    selection stamp hashes bytes and the search path, not mtimes. Every project index re-selects its copies once. }
  { 2.2.0 -> 2.3.0 (2026-12-21, INT23D: ONE bump for the 2.3 lanes, with DRAGLINT_RESOLVER_VERSION 2.3.0): G1UNITSRC
    (the unit a source file declares), G3IFDEF (conditional branches the preprocessor parses), G4LIBDECL (library
    declarations), METHCMT (method comments) and METHBODY23 (method bodies) change what the indexer extracts; the
    resolver group (XRES23A-K, XRESHELP23, TSFACTS23, PURITYWIT23, SHA2X23) rides the same re-parse. }
  { 2.3.0 -> 2.4.0 (2026-12-23, INTRES24: ONE bump for the 2.4 lanes, with DRAGLINT_RESOLVER_VERSION 2.4.0): PPUNSET24
    (a .dproj group conditioned on an unset build property is not applied, so its defines stop selecting branches),
    EVENTIDX24 (IndirectCalls.ClassNamed skips a forward-declaration stub: .dfm event bindings of a forward-declared
    class), ISOWRITE24/ISOWRITEIDX24/ISOWRITE25 (Index.Manifest isolation guard, hash-only) and ORACLESPLIT24 (the
    LibraryOracle.Lookup unit, pure move) ride the same re-parse. }
  { 2.4.0 -> 2.5.0 (2026-12-23, INT25: ONE bump for the 2.5 lanes, with DRAGLINT_RESOLVER_VERSION 2.5.0): MISSINGDOCALIAS25
    and CLASSCONSTVIS25 (nested types, class constants and class vars carry their section's visibility), THREADVARFLAG25
    (symbols.directives = 'threadvar'), LIBNONUNIT25 (a walked file that is no compilation unit stores no symbols),
    DOFDEFINES26 + DOFFINGERPRINT25 (.cfg / .dof defines of a .dpr / .dpk without a .dproj select its branches). The
    resolver group below rides the same re-parse. }
  { 2.5.0 -> 2.6.0 (2026-12-24, INT26: ONE bump for the 2.6 lanes, with DRAGLINT_RESOLVER_VERSION 2.6.0; no schema version
    change, symbol_facts.index_facts is an added column): IDXFACTS26 (index facts per routine), ATTRCOL26 (an attributed
    field or property starts at its name or keyword), DECLAREDIF26 (what a project index answers to $IF Declared(X)),
    LINESHIFT26 (a directive over several lines keeps its line ends, so the lines after it count right) and KNOWN26 (parse
    errors at any depth; file writers are file effects). EFFFREE26 and the resolver group below ride the same re-parse. }
    { 2.6.0 -> 2.7.0 (2026-12-25, INT27: ONE bump for the 2.7 lanes, with DRAGLINT_RESOLVER_VERSION 2.7.0; no schema version
      change): EXTR27 (a form saved in binary form, and a form over the size limit only by its pictures, have the rows of their
      text form; a routine value that is a bare statement is a read) and LOCK27 (a file held open by another program is tried
      again, then named). The resolver group below rides the same re-parse. }
  { 2.7.0 -> 2.8.0 (2026-12-25, INT28: ONE bump for the 2.8 lanes, with DRAGLINT_RESOLVER_VERSION 2.8.0): BORDER28 (value_uses:
    what a name is read for), INBOX28 (directives in paren-asterisk form choose the branch) and PURITY28 (a name before < is a
    comparison unless a generic type is proved). The resolver group below rides the same re-parse. }
  { 2.8.0 -> 2.9.0 (2026-12-26, INT29: ONE bump for the 2.9 lanes, with DRAGLINT_RESOLVER_VERSION 2.9.0): the ancestor of an alias of a
    qualified type name, also behind a conditional unit name; the bodies of generic and non-generic classes of one name; values of an
    enumeration that is written in place. The resolver group below rides the same re-parse. }
  { 2.9.0 -> 2.10.0 (2026-12-27, INT30: ONE bump for the 2.10 lanes, with DRAGLINT_RESOLVER_VERSION 2.10.0): names with letters outside
    ASCII are read whole, packed set of, a unit whose last lines stand in an include file, C / C++ include files are left out, two type
    arguments of a Spring4D RegisterType call are a di_bindings row, more read rows in ds_field_accesses (side table ds_field_rejects),
    and an index brought up to date equals one made new. The resolver group below rides the same re-parse. }
  { 2.10.0 -> 2.11.0 (2026-12-28, INT31: ONE bump for the 2.11 lanes, with DRAGLINT_RESOLVER_VERSION 2.11.0; no schema version change,
    files.deep is an added column): files.deep says whether a unit was read with its bodies, so index --deep reads no unit twice, and
    paths and names outside the ANSI code page of the machine are stored as they are. The resolver group below rides the same re-parse. }
  { 2.11.0 -> 2.13.0 (2026-12-29, INT33: ONE bump for the 2.13 lanes, with DRAGLINT_RESOLVER_VERSION 2.13.0; no schema version change):
    names in the condition of an IF or ELSEIF directive are references; Declared() of a value of a scoped enumeration is False;
    for..in over a list of values or a text names no enumerator; found includes are remembered, so a nearer one is noticed. }
  { 2.13.0 -> 2.14.0 (2026-12-30, INDEX315: ONE bump for 2.14; the resolver version and the schema version stay): a unit, program or
    library with a stop text under a condition in its head keeps its symbols; source for Delphi for .NET has no rows in a folder index;
    a list line of a form with #9 or another #nn in it is one string row; conditional defines of a folder index (adef= of the fingerprint). }
  { 2.14.0 -> 2.16.0 (2026-12-31, INDEX316: ONE bump for 2.16, with DRAGLINT_RESOLVER_VERSION 2.16.0; no schema version change): a var
    section in a class or record makes fields, not variables; exports with a parameter list; asm behind a directive without a semicolon;
    an include file that begins with a bare declaration is read in the const, type or var section its host has open there. }
  { 2.16.0 -> 2.20.0 (2027-01-01, INDEX320: ONE bump for 2.20, with DRAGLINT_RESOLVER_VERSION 2.20.0; no schema version change): the
    fields of a record written in place as the element of an array or a file hang under the declaration (constant, variable, field,
    local or type name), as those of a record without an array do since 1.68; they were fields of the unit or of the class. }
  DRAGLINT_EXTRACTOR_VERSION = '2.20.0';
  /// <summary>The identity of what this build DERIVES from parses it already
  /// has -- call_edges, type_ancestors, type_helpers and unit_uses targets.
  /// Deliberately SEPARATE from <see cref="DRAGLINT_EXTRACTOR_VERSION"/>.</summary>
  /// <remarks>
  /// WHY A SECOND STAMP. The extractor version answers "would this build PARSE a
  /// byte sequence differently?", and a bump costs a ~5 hour re-parse of every
  /// index. The resolve pass asks a different question -- "would this build
  /// derive different EDGES from parses it already has?" -- and its remedy is
  /// measured in minutes. One stamp cannot answer both, and measured against
  /// real history it got both wrong in opposite directions:
  /// <para>src\index\DRagLint.Index.CallResolver.pas sits INSIDE the extractor
  /// hash, so 19 resolve-only commits each demanded a full re-parse.</para>
  /// <para>src\storage's resolve writers sit OUTSIDE it: 42 resolve-write
  /// commits, one every 2.2 days, moved nothing and left indexes silently
  /// stale.</para>
  /// The defect is not theoretical. On 2026-08-30 the post-reindex sequence ran
  /// all 31 project sections specifically to pick up an enum-candidate resolve
  /// fix, and the calls resolve executed in THREE of them -- incremental scope
  /// is decided by changed FILES, and a changed resolver is not a changed file.
  /// <para>The surface is scoped BY FUNCTION, in tests\resolver-surface.txt, and
  /// guarded by the DLTester twin DLT.T4cs5.ResolverVersionGuard (area t4cs5; run_resolver_version_guard.ps1 retired 2.2).</para>
  /// </remarks>
  /// <para>1.1.0-alpha -&gt; 1.2.0-alpha (2026-09-09): PickAncestorCandidateByScope
  /// gained rule 0 -- content-identical copies of one declaration collapse to a
  /// single candidate, so an index holding one source tree twice resolves the
  /// ancestor edges it used to decline. Changes DERIVED edges only, never a
  /// parse: remedy is `index --all --resolve-only`, NOT a re-parse.</para>
  /// <para>1.2.0-alpha -&gt; 1.3.0-alpha (2026-09-16): member-access refs that name a
  /// PROPERTY or FIELD now bind (refs.symbol_id), record their mode and accessor
  /// (member_accesses), and a METHOD accessor earns a call_edges row. DERIVED
  /// rows only, no parse change: remedy is `index --all --resolve-only`.</para>
  /// <para>1.3.0-alpha -&gt; 1.4.0-alpha (2026-09-17, extractor batch): ancestor
  /// edges resolve by ARITY before scope rule 0 (FilterCandidatesByArity;
  /// ResolveAncestry, ResolveTypeNameToClass, GetTransitiveAncestors);
  /// NormalizeAncestorName hands back the type arguments. Note: 1.2.0 -&gt; 1.3.0
  /// (bc2e39dc) was never pinned in the baseline; this pin absorbs it.</para>
  /// <para>1.4.0-alpha -&gt; 1.5.0-alpha (2026-09-21, purity v2): a new `purity`
  /// resolve stage writes symbol_facts.effect_free / effect_summary /
  /// effect_witness from call_edges, member_accesses, refs and source text.
  /// DERIVED columns only, no parse change: remedy is `index --all
  /// --resolve-only`. The stage recomputes only while some body row still has
  /// effect_free IS NULL, so a filled database would keep OLD verdicts forever
  /// -- this stamp is the only thing that can force it to think again.
  /// Spec: docs\superpowers\specs\2026-09-15-interprocedural-purity.md</para>
  /// <para>1.5.0-alpha -&gt; 1.5.1-alpha (2026-09-22, purity v2 Task 7 fix round):
  /// the purity stage no longer concatenates symbol_facts.touches into the
  /// witness raw. That column is the two-field wire string
  /// 'resources|transactions' with the separator ALWAYS present, so the stored
  /// witness read 'touches file system|' and reached users through the new
  /// query-name-with-effect rule. TouchesWitness now splits it the way
  /// DRagLint.Doc.Regions renders it. VERDICTS ARE UNCHANGED -- effect_free and
  /// effect_summary are identical; only effect_witness TEXT moves, on every
  /// routine with a non-empty touches fact (316 rows on this repo's own index).
  /// A PATCH bump, not 1.6.0: that number is reserved for C2.3 + the IsStub
  /// unification -- since moved to 1.7.0 by the 2026-09-23 ruling; 1.6.0 is the
  /// enum-value binding. Remedy: `index --all --resolve-only`. It is billed rather
  /// than absorbed because TPurityStage recomputes only while some verdict is
  /// NULL, so a filled database would keep the old witness text forever.</para>
  /// <para>1.5.1-alpha -&gt; 1.6.0-alpha (2026-09-23, enum-value-ref-binding): the
  /// calls stage binds refs.symbol_id for a `read` ref that names an ENUM VALUE
  /// (by name + scope, certain or NULL: R1 visibility, R2 uniqueness, R3
  /// shadowing, R4 no enclosing symbol, rule-0 duplicate collapse) and for a
  /// `member-access` ref
  /// qualified by the enum type or its unit. No call_edges row, no
  /// member_accesses row, no new table. DERIVED rows only, no parse change:
  /// remedy is `index --all --resolve-only`. A MINOR, not a patch: a new class
  /// of derived row, and the 1.6.0 reservation for C2.3 + IsStub moved to 1.7.0
  /// by owner ruling the same day.
  /// Spec: docs\superpowers\specs\2026-09-23-enum-value-ref-binding.md</para>
  /// <para>1.6.0-alpha -&gt; 1.7.0-alpha (2026-09-23, parenless-call binding, D1):
  /// a THIRD calls-stage stream (ResolveParenlessCallRefs -&gt;
  /// TCallResolver.ResolveParenlessRead) writes a call_edges row, and
  /// refs.symbol_id for a certain edge, for a `read` ref that is a PARENLESS
  /// CALL -- a value-returning routine with no required parameters named
  /// without parentheses in an expression (`Assert(NextId &gt; 0)`,
  /// `N := NextId`, a bare `Tick` in its class). Nearest declaration wins; a
  /// shadowing value, a procedure-value site, an argument-taking overload or a
  /// `with` declines, each counted. 1,715 such unbound reads on ORM3 CLIENT at
  /// 1.6.0. DERIVED rows only, no parse change: remedy is `index --all
  /// --resolve-only`. A MINOR: a new class of derived edge. The reservation for
  /// C2.3 + the IsStub unification MOVES from 1.7.0 to 1.8.0-alpha.</para>
  /// <para>1.7.0-alpha -&gt; 1.8.0-alpha (2026-09-23, `with` scope, D14 + D16):
  /// the resolver models `with A, B do` -- a bare name binds to the innermost
  /// target's member first (last-listed entity first), for bare calls, for the
  /// leading identifier of a receiver, and for the enum-value and parenless
  /// passes, which replace 1.7.0's "any `with` in the routine declines" rule.
  /// An untypable target, or one whose ancestry leaves the index, binds
  /// nothing (the enum pass alone keeps its pre-1.8 binding there, counted).
  /// A FOURTH calls-stage stream binds bare `read` refs of a with target's
  /// property/field and of the enclosing class's PROPERTY (D16a:
  /// refs.symbol_id + member_accesses + getter edge). The parenless
  /// procedure-value test reads split argument lists across lines (D16c) and
  /// recognises qualified `TFunc&lt;T&gt;` / Spring `Func&lt;T&gt;` (D16b). The
  /// with spans come from parsing the source in the resolver; no stored parse
  /// changes. DERIVED rows only: remedy is `index --all --resolve-only`. A
  /// MINOR: new classes of derived row, and bindings that MOVE.
  /// The same 1.8.0-alpha also carries resolver batch A, built in parallel
  /// from the same base and merged into this one version: (D12) the purity
  /// stage treats a write to the enclosing function's OWN NAME
  /// (`Greater:= X &gt; Y`) as a result assignment, not a global write: 34
  /// routines on ORM3 CLIENT, and all 4 assert-with-side-effect findings there.
  /// (D13) a FIFTH calls-stage stream (ResolveWriteRefs -&gt;
  /// TCallResolver.ResolveWriteRef) binds refs.symbol_id for a bare `write`
  /// ref -- local, parameter, field, property, class var, unit-level var --
  /// certain or nothing; 32,909 write rows on CLIENT had none. (ENG-16) rung 4b
  /// of ResolveOne binds a UNIT-QUALIFIED free-routine call
  /// (`Pipes.Commands.DispatchCommand(...)`). The reservation for C2.3 + the
  /// IsStub unification MOVES from 1.8.0 to
  /// 1.9.0-alpha.</para>
  /// <para>1.8.0-alpha -&gt; 1.9.0-alpha (2026-09-24, D22): rung 3d of
  /// TCallResolver.ResolveOne binds refs.symbol_id for a `member-access` ref
  /// that names a unit-level VAR or CONST THROUGH ITS UNIT
  /// (`uStyles.SkipRefresh`, read or written -- the extractor emits the write
  /// as a member-access too), the value twin of ENG-16's rung 4b and under
  /// the same gates: the receiver did not type, names exactly one unit, and
  /// nothing nearer (local, parameter, class member, `with` target) claims
  /// its first segment. Recorded like a dotted field access (ruling R15):
  /// refs.symbol_id plus a member_accesses row with its read/write mode, no
  /// accessor and no call_edges row. 4 such unbound sites on ORM3 CLIENT at
  /// 1.8.0, all writes. The same release changes Storage.SQLite.pas
  /// ResolveCallTargets (R13: these bindings get their own `unit-values:`
  /// log line and reconciliation instead of inflating the enum Shape B count
  /// and its WARNING) and gates rung 3c's `Unit.enumValue` branch the same
  /// way (R14: a local or undecidable `with` target spelled like the unit
  /// now DECLINES, counted on the `enum-values:` line). DERIVED rows only, no
  /// parse change: remedy is `index --all --resolve-only`. A MINOR: a new
  /// class of derived row, and bindings that can disappear. The reservation
  /// for C2.3 + the IsStub unification MOVES from 1.9.0 to 1.10.0-alpha.</para>
  /// <para>1.9.0-alpha -&gt; 1.10.0-alpha (2026-09-28, rode the extractor
  /// 1.20.0 re-parse; this paragraph written 2026-09-28 after the fact): an
  /// explicit `Self.X := v` write binds X on the enclosing class chain in
  /// TCallResolver.ResolveWriteRef and skips the with and lexical rungs, so a
  /// same-named local is no longer bound. Bindings that MOVE. The reservation
  /// for C2.3 + the IsStub unification MOVES from 1.10.0 to 1.11.0-alpha.</para>
  /// <para>1.10.0-alpha -&gt; 1.11.0-alpha (2026-09-28, RB-1 + RB-4 + FIX-4):
  /// (RB-1) TypeReceiver's last identifier rung is TypeOfOrdinaryName, so a
  /// call on a field/property of an ANCESTOR class or on a unit-level var
  /// (own unit, or exactly one visible in a used unit's interface) is typed
  /// and binds -- `GDatasetsDef.GetTable(...)` on ORM3 SERVER; the type-name
  /// rung is still last. (RB-4) UnshadowedUnitFile also declines when a
  /// unit-level var/const spelled like the receiver's first segment is
  /// visible, so `uLib.Go` no longer binds to unit uLib's routine when a var
  /// uLib of an unindexed type is nearer. (FIX-3) the purity stage scores a
  /// bound unit-qualified write (`uVars.GFlag := True`, a member-access in
  /// write mode) as a GLOBAL write, as it already scored the bare spelling --
  /// it scored '?' "receiver not classified". (FIX-4) the calls stage's
  /// `enum-shadow-set` line is a WARNING only when the enum stream bound reads
  /// under an empty shadow set. DERIVED rows only, no parse change: remedy is
  /// `index --all --resolve-only`. A MINOR: new bindings, and bindings that
  /// can disappear. The reservation for C2.3 + the IsStub unification MOVES
  /// from 1.11.0 to 1.12.0-alpha.</para>
  /// <para>1.11.0-alpha -&gt; 1.12.0-alpha (2026-10-06, E5 / DEC-19, owner ruled
  /// YES 2026-10-05): TCallResolver.ResolveBareMemberRead binds a BARE read of
  /// a FIELD of the enclosing class or of one of its resolved ancestors
  /// (`if FConnected`, `with tblFtrs do`, the receiver read of `tblFtrs.Post`
  /// where a grand-ancestor declares tblFtrs) -- refs.symbol_id plus a
  /// member_accesses row, mode read, no accessor, no call edge. It declined
  /// 'field' by design since 1.8.0; that reason is gone. Shadowing is
  /// unchanged (with target, then locals/params of the routine and its outer
  /// routines, then the class chain). The class chain is now walked NEAREST
  /// first over ANY member kind (NearestClassMember): a nearer method, class
  /// const/var or nested type hides a farther field ('hidden'), an unresolved
  /// parent ends the walk, and an implemented interface's property -- which
  /// the 1.8.0 bare-property read bound -- is no longer in scope. DERIVED rows only, no parse change:
  /// remedy is `index --all --resolve-only`. A MINOR: a new class of derived
  /// row (~31k reads on ORM3 SERVER, ~21k on CLIENT by the 2026-09-28 decline
  /// counters). The reservation for C2.3 + the IsStub unification MOVES from
  /// 1.12.0 to 1.13.0-alpha.</para>
  /// <para>1.12.1-alpha -&gt; 1.13.0-alpha (2026-10-23, e3d/resolver, rides the
  /// 1.23.0 extractor re-parse): B-28 binds BARE reads of locals / params /
  /// consts / vars to the nearest in-scope declaration (never one declared
  /// after the site; same-name inline vars bind the nearest); N-07 types the
  /// implicit Result receiver from the function's return type (declined
  /// inside an anonymous method of another return type); B-31 binds type_use
  /// refs to the type they name, walking the ancestors' nested types; a
  /// routine-local enum value binds only on its owning routine's chain. A
  /// MINOR: new classes of derived row. The reservation for C2.3 + the IsStub
  /// unification MOVES from 1.13.0 to 1.14.0-alpha.</para>
  /// <para>1.13.0-alpha -&gt; 1.14.0-alpha (2026-10-25, the X batch, rides the 1.24.0
  /// extractor re-parse): X1 binds member chains off array elements and pointer
  /// dereferences (A[0].K, R.Arr[1].K, P^.K, implicit deref); X2 -- owner ruling
  /// 2026-09-16 -- an interface-dispatched call binds the INTERFACE method only, a class
  /// receiver's implemented interfaces answer only when the class chain declares nothing,
  /// and TypeReceiver kind 11 types a function-result receiver; X6 (gap G1) binds a hard
  /// cast TEnum(x) to the enum type (ResolveEnumCastRefs, no call edge). A MINOR: new
  /// classes of derived row. The reservation for C2.3 + the IsStub unification MOVES from
  /// 1.14.0 to 1.15.0-alpha.</para>
  /// <para>1.14.0-alpha -&gt; 1.15.0-alpha (2026-10-26, extract-136, rides the 1.25.0
  /// extractor re-parse): E14 a bare read of a SCOPEDENUMS value declines, and warns
  /// only on a type match (enum-bare-read-scoped); E4 binds a cross-unit implicit-Self
  /// read of an inherited field; T-11 TypeReceiver kind 12 + the receiver_text fallback,
  /// and R5 member access after a paren cast; POLY DispatchResolver writes dispatch_edges
  /// (polymorphic form launches). A MINOR: new classes of derived row. The reservation
  /// for C2.3 + the IsStub unification MOVES from 1.15.0 to 1.16.0-alpha.</para>
  /// <para>1.15.0-alpha -&gt; 1.16.0-alpha (2026-10-28, item 4): receiver_type_text +
  /// external binding of value receivers; guard tests\callresolve\run_receiver_type_text.ps1.</para>
  /// <para>1.16.0-alpha -&gt; 1.17.0-alpha (2026-10-28, INT138, ki-purity): a paren-less read
  /// of a procedural-type variable scores efUnknown in the purity stage (FIX-3 part 2).</para>
  /// <para>1.16.0-alpha -&gt; 1.17.0-alpha (2026-10-28, RB-5 P2 + P3, resolve-only):
  /// DispatchResolver writes `implements` edges for GENERIC interfaces (no longer
  /// skipped), and narrows same-arity overload ties to the implementing method with
  /// the same parameter type list (ORM3 CLIENT: 454 ambiguous implements rows).
  /// Remedy: index --all --resolve-only; guard
  /// tests\callresolve\DLTester DLT.CR.InterfaceDispatchGeneric.</para>
  /// <para>1.17.0-alpha -&gt; 1.18.0-alpha (2026-11-03, 1.42 wave 1, rides the 1.30.0
  /// extractor re-parse): a routine named as a procedure VALUE binds its identity with
  /// no call edge (GAP-CALLERS, guard tests\callresolve\run_proc_value_bind.ps1);
  /// ResolveTypeReadRefs is classified resolve surface (RESOLVER-VERGUARD, D7);
  /// ResolveAncestry never binds a heritage name to a routine-local type of another
  /// routine (YADF FP #3, guard tests\autotest\run_ancestry_routine_local.ps1).</para>
  /// <para>1.18.0-alpha -&gt; 1.19.0-alpha (2026-11-05, 1.43, rides the 1.31.0 extractor
  /// re-parse): `var X := TFoo.Create` types X as TFoo (INLINE-VAR-CTOR-UNTYPED); an inline
  /// var initialized by a call is typed by its result and a nested routine's receiver types
  /// through the outer routine's locals (RECV-UNDECIDABLE slice; guards
  /// tests\callresolve\run_inline_var_ctor_bind.ps1, run_nested_outer_local_bind.ps1); a with
  /// target whose surface leaves the index falls through when the library proves it lacks
  /// the name (WITH-SELF-PROP, guard DLTester DLT.T3s11.WithSelfProp).</para>
  /// <para>1.20.0-alpha -&gt; 1.21.0-alpha (2026-11-07, 1.46): A[i].X by element type
  /// (E-RENAME-ELEMENT-TYPE); the nearest override binds certain (E-BIND-NEAREST-WINS, guards
  /// tests\callresolve\DLTester DLT.CR.BindNearestWins, run_bind_nearest_dcc.ps1); redeclared property
  /// accessors; library globals, unit-qualified routines, the TObject root and class-var fields
  /// (E-RECV-UNDECIDABLE D02/D03/D04/D12); exception types bind.</para>
  /// <para>1.21.0-alpha -&gt; 1.22.0-alpha (2026-11-08, 1.47, rides the 1.34.0 extractor
  /// re-parse): a project class helper on a library type and a library helper on a built-in
  /// type bind (E-RECV-UNDECIDABLE D01/D05, lane B4); calls through an event property or
  /// procedural field bind to the property (refs.external_kind indirect, D10) and dynamic-array
  /// constructors bind to System.@intrinsic.DynArray.Create (intrinsic, D08); dotted calls
  /// in a program's main block bind; property / field write sites bind their setter
  /// (E-USE-EDGES-PHASE2, lane B1); A[i] through a default or indexed property binds to the
  /// element type's member and two same-named types in scope take Delphi's tie-break
  /// (E-RENAME-RESIDUE, lane B5).</para>
  /// <para>1.22.0-alpha -&gt; 1.23.0-alpha (2026-11-09, 1.49, rides the 1.35.0 extractor
  /// re-parse): receiver typing through forward-declared classes, with-scope call heads and
  /// cast rungs, selector chains, IReadOnlyDictionary, Default(T), a .dpr main block and a bare
  /// Free in a no-parent class (lane RB1); the 146 b8 override pair, interface-dispatch
  /// attribution and var / const / enum-value use edges (lane RB2, with 148 PB); a 1-file
  /// incremental with a library store attached runs the scoped calls pass and widens its
  /// derived streams (lane IC); header-recovered uses bind their target files (lane HW).</para>
  /// <para>1.23.0-alpha -&gt; 1.24.0-alpha (2026-11-11, 1.50, rides the 1.36.0 extractor
  /// re-parse): a bare call inside a .dpr routine records no receiver type and a generic
  /// constraint name no longer shadows a type (lane RB-A, X4-r / IMicObject); an exact
  /// class-typed argument narrows same-arity overloads (lane RB-B, System.TypInfo FindPropInfo);
  /// the scoped pass's receiver-side closure gets the DRAGLINT_NO_SCOPED_RECEIVER_CLOSURE hatch
  /// (lane ST, RS2 (6)); the calls stage reads a declaring file's uses once per pass and the
  /// arg-uses pass reads refs once per file, rows identical (lane PF).</para>
  /// <para>1.24.0-alpha -&gt; 1.25.0-alpha (2026-11-11, 1.50, rides the 1.37.0 extractor
  /// re-parse): GetTransitiveAncestors, a resolve-surface reader, runs its query through the
  /// store's prepared-statement cache (lane DF O6F; same SQL, same rows -- a billing bump, the
  /// re-parse re-resolves every DB anyway).</para>
  /// <para>1.25.0-alpha -&gt; 1.26.0-alpha (2026-11-12, 1.50, rides the 1.37.0 extractor
  /// re-parse): a ref to a type, routine, const or var declared in a code include of a used unit binds
  /// to that declaration as a member of the host unit (TCallResolver.BuildIncludeScope over the new
  /// readers GetIncludeHosts / GetIncludeTopLevelSymbols; interface includes are visible to users,
  /// implementation includes are not; lane 152c RINC).</para>
  /// <para>1.26.0-alpha -&gt; 1.27.0-alpha (2026-11-14, 1.51, rides the 1.39.0 extractor
  /// re-parse): purity and effect summaries follow calls into library units (lane LIBFX,
  /// DRAGLINT_LIBRARY_EFFECTS=0 opts out); refs inside a code include bind in each host scope and
  /// are kept only when every host agrees, and a forward type ref binds the completing declaration
  /// (lane INC).</para>
  /// <para>1.27.0-alpha -&gt; 1.28.0-alpha (2026-11-16, 1.51.1, rides the 1.40.0 extractor
  /// re-parse): a ref inside an include shared by several hosts keeps one binding per host in
  /// ref_host_bindings, and an include method body binds its members per host (lane INC2 B10);
  /// reads of library symbols resolve library-first (ResolveLibraryReadRefs), paren-less library
  /// calls and function-result receivers bind (lane RES B02 / B04 / B06).</para>
  /// <para>1.29.0-alpha -&gt; 1.30.0-alpha (2026-11-19, 1.52.1, rides the 1.42.0 extractor
  /// re-parse): the compile-closure walk reuses each unit's scan (closure_cache) and a scoped
  /// resolve pass re-derives only what it moved in the purity stage (lane INCR18, GH #18).</para>
  /// <para>1.30.0-alpha -&gt; 1.31.0-alpha (2026-11-21, 1.52.3, re-resolve only, no extractor
  /// re-parse): var X := L[K] types X through a default indexer declared on an ANCESTOR of L's
  /// type (library TList / TObjectList / TDictionary or an own generic base, at most 8 parents),
  /// so members of X bind (lane EXT-RES-TAILS). Remedy: index --resolve-only per DB.</para>
  /// <para>1.56.0-alpha -&gt; 1.59.0-alpha (2026-11-29, 1.59, rides the 1.59.0 extractor re-parse):
  /// a call with no receiver from the parse nor its line, but a '.' before its name (a chain
  /// continued from an earlier line past the receiver_text cap), is declined instead of bound bare;
  /// the purity stage then takes no Self effect from it (lane RESOLVE).</para>
  /// <para>1.59.0-alpha -&gt; 1.61.0-alpha (2026-11-29, 1.61, rides the 1.61.0 extractor re-parse):
  /// receivers past 512 chars are now parse facts (cap 4096, sentinel '(?)' beyond), so the
  /// resolver no longer persists its one-line scan over an empty fact (lane EXT item 10).</para>
  /// <para>1.61.0-alpha -&gt; 1.63.0-alpha (2026-12-01, 1.63, rides the 1.63.0 extractor re-parse):
  /// designator arguments are typed (X3), an indexed generic element binds (X5), overloads pick by
  /// exact argument types by id (X9) (lane EXT163-RES); member_accesses.mode is read / write /
  /// readwrite / var per reference (TCallResolver.MemberAccessMode, lane EXT163-FACTS X7-1).</para>
  /// <para>1.63.0-alpha -&gt; 1.65.0-alpha (2026-12-03, 1.65, rides the 1.65.0 extractor re-parse):
  /// a subscript on a library-typed value names the library default property, a library pointer
  /// type dereferences implicitly, a library cast followed by subscripts binds (X1-X5, lane
  /// EXT165-RES); PersistGlobalArgWrites and LoadArgCalleeRows joined the hashed surface (EXT-PIN).</para>
  /// <para>1.65.0-alpha -&gt; 1.65.1-alpha (2026-12-04, 1.65, resolve-only): a '(' inside a subscript
  /// (`A[(3 - 1)]`, `IDs[High(IDs)]`) is no longer read as a call / cast head, so the element type,
  /// ref_subscript_types and the following member binding come back (lane SUBFIX-165). Indexes the
  /// 1.65.0 resolver derived re-resolve on their next index run.</para>
  /// <para>1.65.1-alpha -&gt; 1.67.0-alpha (2026-12-05, 1.67, rides the 1.67.0 extractor re-parse;
  /// EXT168-PIN): a routine whose address is taken gets an 'address' call edge, a call through a
  /// procedure-typed slot binds the slot, overloads keep their own local types, an anonymous record's
  /// fields bind (EXT168-RES rows 1/2/6/7); the library oracle is shadowed by project copies
  /// (COND-ORACLE); case-insensitive binding lookups (STORE-CASE); library class-ref types in any case
  /// (TAILS167 R6); the purity stage reads an 'address' edge as no call and a type-bound call ref as a
  /// cast, and the calls-stage log counts address edges apart (EXT168-PIN).</para>
  { 1.67.0 -> 1.69.0 (2026-12-13, EXT169-PIN, riding the 1.69.0 extractor re-parse): RES-A inline-var typing
    (L-OPAQUE (a), FACTS-REF-3, W2-5, HARDCAST-TYPE, PROCVAR-TYPES); RES-B library / copies (149-RB2, 150-RB2-c
    with the Delphi last-unit-wins scope rule, B1018-B-31, COPY-CONF, COPY-PTR, COND-ORACLE-REST); PIN: E4W X3
    (Self. reaches library ancestor members only), CLASSREF-LIB binding (library class by name, library
    callees); PERF-DATAFLOW reverse-postorder sweep. }
  { 1.69.0 -> 1.70.0 (2026-12-17, INT-170, riding the 1.70.0 extractor re-parse): EXT170-A K1/K2/K3/L-OPAQUE-a2,
    EXT170-B chain-typed inline / for-in variables, LIBSPEED AdoptResolvedRows (scopes the calls pass of a seeded run). }
  { 1.70.0 -> 1.70.1 (2026-12-18, FIXR1, riding the 1.70.1 extractor bump): R1 forward + full System declaration is one
    type (SystemDeclOf); VisibleCastType accepts a unit an unresolved uses entry names (UsesNamesUnit). }
  { 2.1.0 -> 2.2.0 (2026-12-21, INT22, ONE bump for the 2.2 resolver group, riding the COPYSEL22 extractor bump):
    R22B X9 pointer deref (inline record after ^, library pointer pointee, second ^ in a library chain); R22C same-result
    overload chain steps, project-helper tails, Low/High/Copy intrinsic results, N44 inline var typing; R22D bare
    inherited First/Last of a library generic list ancestor; R22E X11 simple-type helpers (LibraryOracle.SimpleTypeHelper);
    LSPS7P call_edges.resolved_by + lsp-edges stage; PERF22B fast-row loads (rows identical). }
  { 2.2.0 -> 2.3.0 (2026-12-21, INT23D, ONE bump for the 2.3 resolver group, riding the 2.3.0 extractor bump):
    XRES23A-K (library hard-cast chains, overload picks across used units, helper scope, named pointers, type
    shadowing, for-in literal typing), XRESHELP23 + XRESCHK23 (LibraryOracle helper rows), TSFACTS23 + PURITYWIT23
    (purity stage facts and witnesses), SHA2X23 (SQLite / file-time hashing on the resolve path). }
  { 2.3.0 -> 2.4.0 (2026-12-23, INTRES24, ONE bump for the 2.4 resolver group, riding the 2.4.0 extractor bump):
    EVENTIDX24 (ResolveDeclaredMember binds a forward-declared class's property specifiers to its body), X6NUM24 (an
    own-unit overload set joins only the used-unit routines uses order keeps), LSPCHAINS24 (lsp-edges owner screen),
    PURITYG24 + PURITYG24B + PURITYG24C (unit threadvar memo writes and read-only file / SQL touches are not global writes),
    ORACLESPLIT24 (TLibraryOracleLookup, pure move). }
  { 2.4.0 -> 2.5.0 (2026-12-23, INT25, ONE bump for the 2.5 resolver group, riding the 2.5.0 extractor bump):
    ANCESTORFIELD25 (nested types through enclosing classes and their ancestors), ATTRALIAS25 (attributes through type
    aliases), PROCVALUEEDGE25 (a routine named as a value is an 'address' edge), X6PARENLESS25 and ACCEPTFOLLOW25 (used-unit
    overloads in uses order; an unresolved used unit keeps the ambiguous edge), PURITYRECV25, PURITYNESTED25, PURITYRAISE25,
    PURITYMEMO25 and FPFIX25-6 (effect facts and witnesses). }
  { 2.5.0 -> 2.6.0 (2026-12-24, INT26, ONE bump for the 2.6 resolver group, riding the 2.6.0 extractor bump): ATASSIGN26
    (@G := @X writes G), ADDREDGE26 (address sites; a bare function passed to an overload set follows the compiler), the overload
    pick compares result types instead of texts, PURITYFILEAGE26 and PURITYCACHE26 (FileAge and probe caches), EFFFREE26
    (a write through a pointer, array or cast and asm are effects). }
    { 2.6.0 -> 2.7.0 (2026-12-25, INT27, ONE bump for the 2.7 resolver group, riding the 2.7.0 extractor bump): EXTR27 (fields of
      a generic record or class have the type of the place that uses them; WITH over an alias of a record; what counts as an
      effect: own memory, Inc and SetLength of a local, calls through array elements, absolute locals). }
  { 2.7.0 -> 2.8.0 (2026-12-25, INT28, ONE bump for the 2.8 resolver group, riding the 2.8.0 extractor bump): SILENT28 (an ancestor
    is a type that its unit can see, IUnknown is System.IInterface), CTORCALL28 (calls without parentheses) and PURITY28 (a routine
    is stored as effect-free only when that is proved). }
  { 2.8.0 -> 2.9.0 (2026-12-26, INT29, ONE bump for the 2.9 resolver group, riding the 2.9.0 extractor bump): names that bind to the
    nearest declaration, unit scope names, aliases of library classes as ancestors, generic namesakes, and a read inside with whose
    target has an unknown type stays open. }
  { 2.9.0 -> 2.10.0 (2026-12-27, INT30, ONE bump for the 2.10 resolver group, riding the 2.10.0 extractor bump): inherited library
    members before names of used units, routine-local types, property X; with the type of the ancestor, library values and list values
    from units the file can see, WITH over a library class, aliases in a heritage, class helpers with an overload of another type. }
  { 2.10.0 -> 2.11.0 (2026-12-28, INT31, ONE bump for the 2.11 resolver group, riding the 2.11.0 extractor bump): compiler routines in
    classes with a library ancestor, library types in reads, raise, handle and casts, generic types by their number of parameters,
    escaped names, short library unit names (VCL before FMX), elements of array of const, class references of the library, constant
    tables of routines, and copies of a unit that declare nothing for the platform are passed over. }
  { 2.11.0 -> 2.12.0 (2026-12-28, INT32, ONE bump for the 2.12 resolver group; the extractor stays 2.11.0, no parsed row changes):
    LINKS312: a call of an overloaded routine is linked by the types of its arguments, in the measured order of the compiler; members
    of types declared in generic classes, calls behind a call with overloads, names written with &, helper methods of an ancestor of a
    library class, class methods of TObject on a class reference.
    FORIN312: a step through a string helper of a copied library unit keeps the type arguments of its result, so a for-in over
    `GetString(B).Split(..)` knows its element type again. }
  { 2.12.0 -> 2.13.0 (2026-12-29, INT33, ONE bump for the 2.13 resolver group, riding the 2.13.0 extractor bump): casts to compiler
    types link to System; a strong alias (TSame = type TBase) is another type in the overload choice; for..in over a string, an array
    or a set calls no enumerator; republished properties and members of generic ancestors give their type; unit aliases of a project. }
  { 2.13.0 -> 2.16.0 (2026-12-31, INDEX316, ONE bump for the 2.16 resolver group, riding the 2.16.0 extractor bump): a class constructor
    or destructor is no target of Create or Destroy; members in the main block of a program and in an initialization; with over a
    variable of the library; and the type of a property that is declared again without one is stored from the library, too, behind
    PROP_TYPE_FROM_LIBRARY, so no report writes it later. }
  { 2.16.0 -> 2.20.0 (2027-01-01, INDEX320, ONE bump for the 2.20 resolver group, riding the 2.20.0 extractor bump): members of an
    element of `array[..] of record .. end`, field names in tables of constants, and the overload an exports entry names by its
    parameters. }
  DRAGLINT_RESOLVER_VERSION = '2.20.0';
  /// <summary>Hidden per-project folder holding everything drag-lint keeps for
  /// one Delphi project: its index, its drag-lint-project.json, its reports, and
  /// the ghost-compile journal that first created the folder.</summary>
  DRAG_HOME_DIR = '_D-RAG';

  /// <summary>symbols.directives token of a METHOD-RESOLUTION CLAUSE row
  /// (`procedure IJob.Execute = RunJob;`, METHRES-DISPATCH, 1.40).</summary>
  /// <remarks>Such a row is NOT a class member: its name is the dotted
  /// interface-method name as written (`IJob.Execute`), its signature is
  /// `= RunJob` (the target method's name), and DispatchResolver turns it into
  /// the `implements` edge IJob.Execute -&gt; RunJob instead of joining by name.</remarks>
  RESOLUTION_DIRECTIVE = 'resolution';

  /// <summary>symbols.directives prefix of a DELEGATING property
  /// (`property Job: IJob read FJob implements IJob;`, interface report D2, 1.40).</summary>
  /// <remarks>The full value is `implements IJob` / `implements IA,IB`: the token,
  /// one space, the interface names as written, comma-joined. DispatchResolver
  /// writes one `delegates` dispatch_edges row per name the class lists:
  /// base = the interface, impl = the property.</remarks>
  IMPLEMENTS_DIRECTIVE = 'implements';

  /// <summary>symbols.directives token of an INDEXED (array) property
  /// (`property Items[I: Integer]: TItem read GetItem;`, E-RENAME-RESIDUE, 1.47).</summary>
  /// <remarks>The value is `indexed`, or `indexed default` for the class's default
  /// property (`...; default;`). The signature stays the element type, so `A.Items[0]`
  /// and, through the default property, `A[0]` are typed by it. A delegating property
  /// cannot be indexed, so the two directive forms never meet.</remarks>
  PROPERTY_INDEXED_DIRECTIVE = 'indexed';

  /// <summary>Second token of the default array property's directives
  /// (`indexed default`, see PROPERTY_INDEXED_DIRECTIVE).</summary>
  PROPERTY_DEFAULT_DIRECTIVE = 'default';

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Convert.UsesReconcile.pas) ?, [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas) ?, [drag-lint]declaration (DRagLint.Doc.Facts.pas) ?, [drag-lint]declaration (DRagLint.Index.CallResolver.pas) ?, [drag-lint]declaration (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]declaration (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]declaration (DRagLint.Lint.AncestorNotInProject.pas) ?, [drag-lint]declaration (DRagLint.Lint.DocRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.FixProof.pas) ?, [drag-lint]declaration (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]declaration (DRagLint.LSP.Completion.pas) ?, [drag-lint]declaration (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]declaration (DRagLint.Parser.DFM.pas) ?, [drag-lint]declaration (DRagLint.Parser.Sql.pas) ?, [dclDragLintWizard]declaration (DragLint.Plugin.StructureForm.pas) ?, [drag-lint]declaration (DRagLint.Report.CycleHub.pas) ?,
  /// [drag-lint]declaration (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]declaration (DRagLint.Storage.SQLite.pas) ?, [drag-lint]declaration (DRagLint.V151.EXC.Support.pas) ?, [drag-lint]declaration (DRagLint.V152.DOCPOL.pas) ?, [drag-lint]declaration (DRagLint.V154.EXPR.Decided.pas) ?, [drag-lint]declaration (DRagLint.V210.RecordFacts.pas) ?, [drag-lint]DRagLint.Analysis.SurfaceFingerprint.IsSurfaceKind (DRagLint.Analysis.SurfaceFingerprint.pas) ?, [drag-lint]DRagLint.CLI.Schema.DoSchema.ColumnSemantics (DRagLint.CLI.Schema.pas), [drag-lint]DRagLint.Convert.Apply.FindClassMember (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.PasUseKind (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.ResolveMigrateIn (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.UsesReconcile.TUsesUnitIndex.DeclaringUnits (DRagLint.Convert.UsesReconcile.pas) ?,
  /// [drag-lint]DRagLint.Convert.UsesReconcile.TUsesUnitIndex.ExportSymbol (DRagLint.Convert.UsesReconcile.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Core.Model.CanBeCallTarget (DRagLint.Core.Model.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Core.Model.TSymbolKindHelper.FromText (DRagLint.Core.Model.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMutableGlobalVars (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Doc.Batch.IsDocumentableKind (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Doc.Drift.IsLibTypeKind (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Facts.OwnerTypeLeaf (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Hover.Renderer.KindQualifier (DRagLint.Hover.Renderer.pas) ?, [drag-lint]DRagLint.Index.CallResolver.AnyRunsWithoutArguments (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.IsFloorMember (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.CopyInheritedMember (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.JoinLibraryOverloads (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.JoinLibraryOverloads.TakesNoValue (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryAncestorHasRoutine (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryAncestorMember (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryAncestorValueText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryMemberHides (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.MarkLibraryMemberCall (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NarrowByNumericRanking.MappedKey (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.RefusesNil (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryRead (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.BindBareRead (DRagLint.Index.LibraryOracle.pas), [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.BoundRoutineForms (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Lint.ClassMetrics.IsMethodKind (DRagLint.Lint.ClassMetrics.pas) ?, [drag-lint]DRagLint.Lint.DocRules.IsDocumentableKind (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.IsRoutineKind (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.FixProof.CanRaise (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.Declared (DRagLint.Lint.FixProof.pas) ?,
  /// [drag-lint]DRagLint.Lint.FixProof.FreeTestsNil (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.NilTestIsAssigned (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.ValueType (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.ScanDecls (DRagLint.Lint.IncludeCycleRules.pas), [drag-lint]DRagLint.Lint.InReach.CalleesInReach (DRagLint.Lint.InReach.pas), [drag-lint]DRagLint.Lint.MissingUses.IsMemberKind (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]DRagLint.Lint.MissingUses.IsTopLevelKind (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]DRagLint.Lint.MissingUses.IsTypeKind (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.IsCallableHolderKind (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.IsRoutineKind (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.LSP.Completion.TLspCompletion.MapSymbolKindToLspKind (DRagLint.LSP.Completion.pas) ?,
  /// [drag-lint]DRagLint.LSP.Feature.DocumentSymbol.LspKind (DRagLint.LSP.Feature.DocumentSymbol.pas) ?, [drag-lint]DRagLint.LSP.Feature.ImplDecl.IsTypeKind (DRagLint.LSP.Feature.ImplDecl.pas) ?, [drag-lint]DRagLint.LSP.Feature.SemanticTokens.DeclTokenType (DRagLint.LSP.Feature.SemanticTokens.pas) ?, [drag-lint]DRagLint.LSP.HierarchyUtil.LspKindOf (DRagLint.LSP.HierarchyUtil.pas) ?, [drag-lint]DRagLint.LSP.Server.DedupAndPreferSource.IsSourceKind (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.TryWalkClassOrRecord (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.TryWalkHelper (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.TWalkState.Emit (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.WalkDeclProc (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.DFM.TDfmState.Emit (DRagLint.Parser.DFM.pas) ?, [drag-lint]DRagLint.Parser.DFM.WalkObject (DRagLint.Parser.DFM.pas) ?,
  /// [drag-lint]DRagLint.Parser.Sql.TSqlState.AddSymbol (DRagLint.Parser.Sql.pas) ?, [dclDragLintWizard]DragLint.Plugin.StructureForm.GlyphClassFor (DragLint.Plugin.StructureForm.pas) ?, [dclDragLintWizard]DragLint.Plugin.StructureForm.KindPrefix (DragLint.Plugin.StructureForm.pas) ?, [drag-lint]DRagLint.Query.Implementors.IsRoutineKind (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Refactor.TestStub.IsRoutineKind (DRagLint.Refactor.TestStub.pas) ?, [drag-lint]DRagLint.Refactor.TestStub.IsTypeKind (DRagLint.Refactor.TestStub.pas) ?, [drag-lint]DRagLint.Report.CycleHub.KindName (DRagLint.Report.CycleHub.pas) ?, [drag-lint]DRagLint.Report.CycleHub.TGroupFacts.Create (DRagLint.Report.CycleHub.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.BuildView (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Storage.SQLite.ReadSymbolFromQuery (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TRawStatement.ReadRow (DRagLint.Storage.SQLite.pas),
  /// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindParamAndLocalBriefs (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsByNameOfKinds (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetIncludeTopLevelSymbols (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetTypeCandidates (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetUnitLevelRoutines (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetUnitLevelValueDecls (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveAncestry (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.V151.EXC.Support.TExcRun.CheckMissingLife (DRagLint.V151.EXC.Support.pas) ?, [drag-lint]DRagLint.V151.EXC.Support.TExcRun.LifeAbove (DRagLint.V151.EXC.Support.pas) ?,
  /// [drag-lint]DRagLint.V151.EXC.Support.TExcRun.StoreLifeAbove (DRagLint.V151.EXC.Support.pas) ?, [drag-lint]DRagLint.V151.EXC.Support.TExcRun.StoreLifeFrom (DRagLint.V151.EXC.Support.pas) ?, [drag-lint]DRagLint.V152.DOCPOL.IsDocKind (DRagLint.V152.DOCPOL.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.IsRoutineKind (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]DRagLint.V210.RecordFacts.TTypeFactReader.IsForeignKind (DRagLint.V210.RecordFacts.pas) ?, [drag-lint]DRagLint.V270.DocCref.IsBuiltInMember (DRagLint.V270.DocCref.pas) ?, [drag-lint]DRagLint.V312.StyleProof.TypeOfValue (DRagLint.V312.StyleProof.pas) ?</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSymbolKind = (  // NOTE: DragLint.Plugin.StructureCache deliberately re-declares this; it is a design-time BPL that shells out to the CLI and uses only System.* units, so depending on Core.Model would link the whole engine into the IDE package
    skUnit, skProgram, skPackage, skClass, skInterface, skRecord, skEnum, skEnumValue, skProcedure, skFunction, skMethod, skConstructor, skDestructor,
    skProperty, skField, skVarDecl, skConstDecl, skTypeAlias, skForm, skComponent,
    // v0.40.5 Tier 1: SQL DDL symbols extracted from MS*.SQL files.
    // Stored in the same symbols table so the existing query/hover/refs
    // infrastructure carries them transparently; the kind text
    // ('sql_table', 'sql_column', ...) is the disambiguator.
    skSqlTable, skSqlColumn, skSqlIndex, skSqlTrigger, skSqlGenerator, skSqlProcedure, skSqlView, skSqlException, skSqlDomain, skSqlConstraint,
    // v0.41: unit initialization / finalization sections (no name; one each
    // per unit at most).  Emitted as unit-child markers so the structure view
    // can list them.
    skInitialization, skFinalization,
    // v14 (D5): typed local vars + params, emitted so call-site receivers
    // can be resolved to a concrete type. Populated starting Task 2.
    skLocalVar, skParam,
    // 1.25.0 extractor (E1, spec 2026-10-26-extract-polymorphic-form-launches):
    // `X = class of Y` -- a class REFERENCE. Signature 'class of Y', heritage
    // 'Y' (one ordinal-0 type_ancestors row). Was skTypeAlias with no heritage.
    // Appended LAST so no stored ordinal or array[TSymbolKind] order shifts.
    skClassRef);

  /// <summary>A set of symbol kinds: the filter of ISymbolStore.FindSymbolsByNameOfKinds.</summary>
  TSymbolKindFilter = set of TSymbolKind;

  TSymbolKindHelper = record helper for TSymbolKind
    /// <returns><!-- drag-lint:auto -->string -- Observed: KindText[Self].</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.LintTree.SymbolToJson (DRagLint.Analysis.LintTree.pas), DRagLint.Analysis.PurityStage.TPurityRun.CollectContextSymbols (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.DeclaredTypeOf (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.IsProcTypedTarget (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.ScanFiles (DRagLint.Analysis.PurityStage.pas) (+58 more)</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Core.Model.TSymbolKindHelper.FromText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ToText: string                                          ;
    /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TSymbolKind</returns>
    /// <exception cref="EArgumentException"><!-- drag-lint:auto exc -->Unknown symbol kind: "%s"</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.ReadSymbolFromQuery (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TRawStatement.ReadRow (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindParamAndLocalBriefs (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetIncludeTopLevelSymbols (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetTypeCandidates (DRagLint.Storage.SQLite.pas) (+3 more)</para>
    /// <para>Calls: System.SysUtils.Exception.CreateFmt, System.SysUtils.SameText/2</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Core.Model.TSymbolKindHelper.ToText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FromText(const AText: string): TSymbolKind; static;
  end;

  /// <summary>v11 (M1): the broad category a declared/aliased type resolves to.
  /// Drives the type-aware rule family (float/string-equality, freeandnil-on-
  /// interface, win64-pointer-cast). tcUnknown = could not resolve.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Core.Interfaces.pas), [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas), [drag-lint]declaration (DRagLint.Lint.InReach.pas), [drag-lint]declaration (DRagLint.Storage.SQLite.pas), [drag-lint]declaration (DRagLint.V156.MEMB.Support.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.CatOf (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.LooksLikeClassType (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.TypeTextIsFloat (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.TypeTextIsInterface (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.TypeTextIsPointer (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.TypeTextIsString (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.DropNonStringConcat (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.DropNonStringConcat.ProvenNonString (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.FlowChecks.IsInterfaceType (DRagLint.Diagnostics.FlowChecks.pas), [drag-lint]DRagLint.Diagnostics.FlowChecks.IsManagedType (DRagLint.Diagnostics.FlowChecks.pas), [drag-lint]DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run (DRagLint.Lint.ClassMetrics.pas), [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run.RTC (DRagLint.Lint.ClassMetrics.pas),
  /// [drag-lint]DRagLint.Lint.InReach.CategoryInReach (DRagLint.Lint.InReach.pas), [drag-lint]DRagLint.Lint.InReach.CategoryInReach.CategoryOf (DRagLint.Lint.InReach.pas), [drag-lint]DRagLint.Storage.SQLite.IntrinsicCategory (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveTypeCategory (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveTypeCategoryDepth (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.V156.MEMB.Support.TMembRun.Category (DRagLint.V156.MEMB.Support.pas), [drag-lint]DRagLint.V156.MEMB.Support.TMembRun.Create (DRagLint.V156.MEMB.Support.pas), [drag-lint]DRagLint.V156.MEMB.Support.TMembRun.FreshClass (DRagLint.V156.MEMB.Support.pas), [drag-lint]DRagLint.V270.NilUse.TNilWalk.MemberNeedsObject (DRagLint.V270.NilUse.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTypeCategory = (
    tcUnknown, tcFloat, tcString, tcChar, tcOrdinal, tcBoolean,
    tcInterface, tcClass, tcRecord, tcPointer, tcEnum);

  TTypeCategoryHelper = record helper for TTypeCategory
    /// <returns><!-- drag-lint:auto -->string -- Observed: 'float'; 'string'; 'char';
    /// 'ordinal'; 'boolean'; 'interface'; 'class'; 'record'; 'pointer'; 'enum';
    /// 'unknown'.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas)</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 15 lines (full implementation)</para>
    /// <para>Effect-free (proven)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ToText: string;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Storage.SQLite.pas) ?, DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveCallTargets (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveParenlessCallRefs (DRagLint.Storage.SQLite.pas) (+23 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFileTxToken = record
    FileId: Int64 ;
    Path  : string;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Analysis.LintTree.pas) ?, [drag-lint]declaration (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]declaration (DRagLint.Analysis.SurfaceAdapters.pas) ?, [drag-lint]declaration (DRagLint.Analysis.SurfaceFingerprint.pas) ?, [drag-lint]declaration (DRagLint.CLI.DocExamples.pas) ?, [drag-lint]declaration (DRagLint.CLI.JsonAnswers.pas) ?, [drag-lint]declaration (DRagLint.CLI.Support.pas) ?, [drag-lint]declaration (DRagLint.CLI.Wiring.pas) ?, [drag-lint]declaration (DRagLint.CLI.WriteTarget.pas) ?, [drag-lint]declaration (DRagLint.Convert.Apply.pas) ?, [drag-lint]declaration (DRagLint.Convert.PropCache.pas) ?, [drag-lint]declaration (DRagLint.Convert.PropTree.pas) ?, [drag-lint]declaration (DRagLint.Convert.UsesReconcile.pas) ?, [drag-lint]declaration (DRagLint.Core.DeclText.pas) ?, [drag-lint]declaration (DRagLint.Core.ForwardStub.pas) ?, [drag-lint]declaration (DRagLint.Core.Indexer.pas) ?,
  /// [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas), [drag-lint]declaration (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.LeakProof.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.LifetimeShapeChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.UnassignedProof.pas) ?, [drag-lint]declaration (DRagLint.Doc.BareCalls.pas) ?, [drag-lint]declaration (DRagLint.Doc.CoveredBy.pas) ?, [drag-lint]declaration (DRagLint.Doc.Document.pas) ?, [drag-lint]declaration (DRagLint.Doc.Drift.pas) ?, [drag-lint]declaration (DRagLint.Doc.ExampleCheck.pas) ?, [drag-lint]declaration (DRagLint.Doc.Facts.pas) ?, [drag-lint]declaration (DRagLint.Doc.SharedWiring.pas) ?, [drag-lint]declaration (DRagLint.Doc.SymbolFacts.pas) ?, [drag-lint]declaration (DRagLint.Hover.Renderer.pas) ?,
  /// [drag-lint]declaration (DRagLint.Index.AncestorScope.pas) ?, [drag-lint]declaration (DRagLint.Index.CallResolver.pas) ?, [drag-lint]declaration (DRagLint.Index.CommentFacts.pas) ?, [drag-lint]declaration (DRagLint.Index.DataFlowFacts.pas) ?, [drag-lint]declaration (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]declaration (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]declaration (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]declaration (DRagLint.Lint.ClassMetrics.pas) ?, [drag-lint]declaration (DRagLint.Lint.DeclBody.pas) ?, [drag-lint]declaration (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]declaration (DRagLint.Lint.DocRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.FixProof.pas) ?, [drag-lint]declaration (DRagLint.Lint.IncludeCycleRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.InitSections.pas) ?, [drag-lint]declaration (DRagLint.Lint.InReach.pas) ?,
  /// [drag-lint]declaration (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]declaration (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]declaration (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.SwitchGroups.pas) ?, [drag-lint]declaration (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.ThreadGuard.pas) ?, [drag-lint]declaration (DRagLint.Lint.UsesAudit.pas) ?, [drag-lint]declaration (DRagLint.Lint.UsesCertainty.pas) ?, [drag-lint]declaration (DRagLint.LSP.Completion.pas) ?, [drag-lint]declaration (DRagLint.LSP.Context.pas) ?, [drag-lint]declaration (DRagLint.LSP.Feature.CallHierarchy.pas) ?, [drag-lint]declaration (DRagLint.LSP.Feature.DocumentSymbol.pas) ?, [drag-lint]declaration (DRagLint.LSP.Feature.Rename.pas) ?, [drag-lint]declaration (DRagLint.LSP.HierarchyUtil.pas) ?, [drag-lint]declaration (DRagLint.LSP.Server.pas) ?, [drag-lint]declaration (DRagLint.MCP.Server.pas) ?,
  /// [drag-lint]declaration (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]declaration (DRagLint.Parser.DFM.pas) ?, [drag-lint]declaration (DRagLint.Parser.Sql.pas) ?, [drag-lint]declaration (DRagLint.Query.BorderLinks.pas) ?, [drag-lint]declaration (DRagLint.Query.BorderView.pas) ?, [drag-lint]declaration (DRagLint.Query.Callers.pas) ?, [drag-lint]declaration (DRagLint.Query.CallerSites.pas) ?, [drag-lint]declaration (DRagLint.Query.CallView.pas) ?, [drag-lint]declaration (DRagLint.Query.CopyShadow.pas) ?, [drag-lint]declaration (DRagLint.Query.FileCallers.pas) ?, [drag-lint]declaration (DRagLint.Query.GroupCallers.pas) ?, [drag-lint]declaration (DRagLint.Query.HandlerNotes.pas) ?, [drag-lint]declaration (DRagLint.Query.HappensBefore.Roots.pas) ?, [drag-lint]declaration (DRagLint.Query.HoverModel.pas) ?, [drag-lint]declaration (DRagLint.Query.ImplementorCounts.pas) ?, [drag-lint]declaration (DRagLint.Query.Implementors.pas) ?, [drag-lint]declaration (DRagLint.Query.ProjectNotes.pas) ?,
  /// [drag-lint]declaration (DRagLint.Query.Regions.pas) ?, [drag-lint]declaration (DRagLint.Query.UsageScope.pas) ?, [drag-lint]declaration (DRagLint.Refactor.DeadCode.pas) ?, [drag-lint]declaration (DRagLint.Refactor.Rename.pas) ?, [drag-lint]declaration (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]declaration (DRagLint.Report.ComponentCode.pas) ?, [drag-lint]declaration (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]declaration (DRagLint.Report.CycleHubSurface.pas) ?, [drag-lint]declaration (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]declaration (DRagLint.Report.RoutineHistory.pas) ?, [drag-lint]declaration (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]declaration (DRagLint.Site.OtherSets.pas) ?, [drag-lint]declaration (DRagLint.Storage.SQLite.pas) ?, [drag-lint]declaration (DRagLint.Symbol.Describe.pas) ?, [drag-lint]declaration (DRagLint.V152.APP2.Support.pas) ?, [drag-lint]declaration (DRagLint.V152.ATLB.Support.pas) ?, [drag-lint]declaration (DRagLint.V154.EXPR.Decided.pas) ?,
  /// [drag-lint]declaration (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]declaration (DRagLint.V154.ParamModes.pas) ?, [drag-lint]declaration (DRagLint.V156.MEMB.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.TAINTEXC.pas) ?, [drag-lint]declaration (DRagLint.V169.RcH1.pas) ?, [drag-lint]declaration (DRagLint.V169.RcH2.pas) ?, [drag-lint]declaration (DRagLint.V171.LocalTime.pas) ?, [drag-lint]declaration (DRagLint.V171.RuleRes.pas) ?, [drag-lint]declaration (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]declaration (DRagLint.V210.Ast.pas) ?, [drag-lint]declaration (DRagLint.V210.DroppedFresh.pas) ?, [drag-lint]declaration (DRagLint.V210.EvalOrder.pas) ?, [drag-lint]declaration (DRagLint.V270.ClassChain.pas) ?, [drag-lint]declaration (DRagLint.V270.DocCref.pas) ?, [drag-lint]declaration (DRagLint.V270.NilUse.pas) ?, [drag-lint]declaration (DRagLint.V290.LibraryProof.pas) ?,
  /// [drag-lint]declaration (DRagLint.V290.ThreadReach.pas) ?, [drag-lint]declaration (DRagLint.Wiring.pas) ?, [drag-lint]DRagLint.Analysis.LintTree.ComputeDelta (DRagLint.Analysis.LintTree.pas) ?, [drag-lint]DRagLint.Analysis.LintTree.InterfaceSymbolsOf (DRagLint.Analysis.LintTree.pas) ?, [drag-lint]DRagLint.Analysis.LintTree.NameIsAmbiguous (DRagLint.Analysis.LintTree.pas) ?, [drag-lint]DRagLint.Analysis.LintTree.SymbolToJson (DRagLint.Analysis.LintTree.pas) ?, [drag-lint]DRagLint.Analysis.LintTree.WriteBaselineFile (DRagLint.Analysis.LintTree.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.FillsByIndexOnly (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.AccessorOf (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.AddInheritedUse (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.AddOperatorUses (DRagLint.Analysis.PurityStage.pas) ?,
  /// [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.AddSelfLazyFields (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.ApplyFacts (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.BodyOf (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.BoundCall (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.BuildContexts (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.CalleeSignatures (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.ClassIdOf (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.CollectContextSymbols (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.CollectMemoStatics (DRagLint.Analysis.PurityStage.pas) ?,
  /// [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.CollectSentinelGlobals (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.Create (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.DeclaredTypeOf (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.DeclaringAncestorOfField (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.DefaultPropOf (DRagLint.Analysis.PurityStage.pas), [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.EdgeCall (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.ElementIsFunction.Meaning (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.ImplicitStamp (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.IsEnclosingFrameParam (DRagLint.Analysis.PurityStage.pas) ?,
  /// [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.IsInstanceVar (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.IsOwnImplGlobal (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.IsProcTypedTarget (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.IsResultByName (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.KeepEagerFields (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.LibCallee (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.LibOperatorsOf (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.LocalInfo (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.MemberRef (DRagLint.Analysis.PurityStage.pas) ?,
  /// [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.NamedTypeClass.FromStore (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.NameInfo (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.OperatorsOf (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.ParamInfo (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.ReceiverOf (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.ScanBody (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.SeedOuterLocals (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.SeedVarArguments (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.SymbolById (DRagLint.Analysis.PurityStage.pas),
  /// [drag-lint]DRagLint.Analysis.SurfaceAdapters.CollectInlineBodies (DRagLint.Analysis.SurfaceAdapters.pas) ?, [drag-lint]DRagLint.Analysis.SurfaceAdapters.IsExpansionVisible (DRagLint.Analysis.SurfaceAdapters.pas) ?, [drag-lint]DRagLint.Analysis.SurfaceAdapters.TryFingerprintOfIndex (DRagLint.Analysis.SurfaceAdapters.pas) ?, [drag-lint]DRagLint.Analysis.SurfaceFingerprint.CollectSymbolLines (DRagLint.Analysis.SurfaceFingerprint.pas) ?, [drag-lint]DRagLint.Analysis.SurfaceFingerprint.SurfaceCanonical (DRagLint.Analysis.SurfaceFingerprint.pas) ?, [drag-lint]DRagLint.Analysis.SurfaceFingerprint.SurfaceFingerprint (DRagLint.Analysis.SurfaceFingerprint.pas) ?, [drag-lint]DRagLint.Analysis.SurfaceFingerprint.SymbolLine (DRagLint.Analysis.SurfaceFingerprint.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.DoFindCallees (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.RoutinesOfBareName (DRagLint.CLI.CallGraph.pas) ?,
  /// [drag-lint]DRagLint.CLI.CallGraph.StoreUnitOf (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]DRagLint.CLI.DocExamples.CheckScope (DRagLint.CLI.DocExamples.pas) ?, [drag-lint]DRagLint.CLI.DocExamples.TExampleRun.Check (DRagLint.CLI.DocExamples.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocDrift (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocFactsSelfTest (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocumentStripQName (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoExceptionsSync (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.Flow.Named (DRagLint.CLI.Flow.pas) ?, [drag-lint]DRagLint.CLI.Flow.RoutinesNamed (DRagLint.CLI.Flow.pas) ?, [drag-lint]DRagLint.CLI.Hover.DoHover (DRagLint.CLI.Hover.pas) ?, [drag-lint]DRagLint.CLI.Hover.PickHoverOverload (DRagLint.CLI.Hover.pas) ?, [drag-lint]DRagLint.CLI.Hover.RenderHoverJson (DRagLint.CLI.Hover.pas) ?,
  /// [drag-lint]DRagLint.CLI.Hover.RenderHoverMarkdown (DRagLint.CLI.Hover.pas) ?, [drag-lint]DRagLint.CLI.Hover.RenderHoverPlain (DRagLint.CLI.Hover.pas) ?, [drag-lint]DRagLint.CLI.JsonAnswers.WriteDeadCodeJson (DRagLint.CLI.JsonAnswers.pas) ?, [drag-lint]DRagLint.CLI.LintJobs.TLintWorker.ScanDocs (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoBenchContext (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoContext (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoFindDeadCode (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoHelpersOf (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoOutline (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.OutlineFreshParse (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.WithoutCopySymbols (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.CollectNearHops (DRagLint.CLI.QueryVerbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), [drag-lint]DRagLint.CLI.QueryVerbs.DoQuery.NotePlace (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQuery.PlaceOrderRows (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryFind (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryNameLike (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryRegions (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryUnitUsage (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryUnitUsageProjectWide (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoResolveUses (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoUsages (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoUsages.GroupFor (DRagLint.CLI.QueryVerbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.QueryVerbs.InPathOrder (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.KeepKindAndName (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.LibraryHasUnit (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.PreferFrameworkFirst (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.PrintSymbols (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.QueryFindByDecl (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.ResolveUnitExportSurface (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.SymbolsJsonSource (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.SymbolToJson (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.Repo.HitsOf (DRagLint.CLI.Repo.pas) ?, [drag-lint]DRagLint.CLI.Repo.IndexUnitResolver (DRagLint.CLI.Repo.pas) ?, [drag-lint]DRagLint.CLI.Repo.UnitFileOf (DRagLint.CLI.Repo.pas) ?,
  /// [drag-lint]DRagLint.CLI.RepoEventGlobals.EventGlobalFinder (DRagLint.CLI.RepoEventGlobals.pas) ?, [drag-lint]DRagLint.CLI.RepoEventGlobals.SharedText (DRagLint.CLI.RepoEventGlobals.pas) ?, [drag-lint]DRagLint.CLI.Support.ImplAndClassTags (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.AnyFileMayRunCode (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoUsesFix.AskedForInDirective (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoUsesFix.ForcedInitKnown (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoUsesFix.UnitsDefining (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoUsesFixSweep.UnitsDefining (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.SuggestUnitForSymbol (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.Wiki.DoWiki (DRagLint.CLI.Wiki.pas) ?, [drag-lint]DRagLint.CLI.Wiki.PrintWikiTopic (DRagLint.CLI.Wiki.pas) ?,
  /// [drag-lint]DRagLint.CLI.Wiki.ResolveSeeCode (DRagLint.CLI.Wiki.pas), [drag-lint]DRagLint.CLI.Wiring.DoImpact (DRagLint.CLI.Wiring.pas) ?, [drag-lint]DRagLint.CLI.Wiring.DoSurface (DRagLint.CLI.Wiring.pas) ?, [drag-lint]DRagLint.CLI.Wiring.ResolvedImpactLevels (DRagLint.CLI.Wiring.pas) ?, [drag-lint]DRagLint.CLI.WriteTarget.EnumsNamed (DRagLint.CLI.WriteTarget.pas) ?, [drag-lint]DRagLint.CLI.WriteTarget.NamesakeRefusal (DRagLint.CLI.WriteTarget.pas) ?, [drag-lint]DRagLint.Context.Bundler.OwnerIsClassKind (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.ResolveUniqueName (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.TContextBundler.Build (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Convert.Apply.BoundAccessSites (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.BoundAccessSites.ClassOfRoutine (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.BoundAccessSites.ScopeOf (DRagLint.Convert.Apply.pas),
  /// [drag-lint]DRagLint.Convert.Apply.BuildApplyPlan (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.BuildApplyPlan.PlanFieldRetype (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.BuildApplyPlan.StoreForFile (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.CheckTypeFreshness (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.CollectClassDeclarers (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.CollectPasUses.AddWithSites (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.CollectPasUses.ClassOf (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.DeclaringUnitOf (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindClassMember (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.FindClassMember.Search (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindClassMember.TryIn (DRagLint.Convert.Apply.pas) ?,
  /// [drag-lint]DRagLint.Convert.Apply.FindDescendantUses (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindDescendantUses.AddDfmUses (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindDescendantUses.CollectClassesAndFields (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindDescendantUses.OwnerIsOurs (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.FindDescendantUses.UnshadowedClassId (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindDfmInstanceSymbol (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.FindInheritedCodeUses (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindInheritedCodeUses.Candidate (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindInheritedCodeUses.ClassOf (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindInheritedCodeUses.CollectUnbound (DRagLint.Convert.Apply.pas),
  /// [drag-lint]DRagLint.Convert.Apply.FindInheritedCodeUses.InOwnClassUnshadowed (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindInheritedCodeUses.UnconvertedCandidate (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.GetConstructorNames (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.MigrateIsIdentifier (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.OwnerChainFiles (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.PlanIdentifierMigrates (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.PlanIdentifierMigrates.AddMembers (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.PlanIdentifierMigrates.AddMembers.MapMembersOf (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.PlanIdentifierMigrates.AddRule (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.QualifiedClassIn (DRagLint.Convert.Apply.pas) ?,
  /// [drag-lint]DRagLint.Convert.Apply.ResolveMigrateIn (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.ResolveMigrateTarget (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.TConvertTreeCache.ClassSymbol (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.TConvertTreeCache.RefFactsFor (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.ToTypeHasGenericCreate (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.UnitFileIdIn (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.GlyphVacuum.CountRuntimeRefs (DRagLint.Convert.GlyphVacuum.pas) ?, [drag-lint]DRagLint.Convert.GlyphVacuum.FactsFor (DRagLint.Convert.GlyphVacuum.pas) ?, [drag-lint]DRagLint.Convert.PropCache.TPropMemberCache.Create (DRagLint.Convert.PropCache.pas) ?, [drag-lint]DRagLint.Convert.PropCache.TPropMemberCache.DescendsFrom (DRagLint.Convert.PropCache.pas) ?,
  /// [drag-lint]DRagLint.Convert.PropCache.TPropMemberCache.MembersOf (DRagLint.Convert.PropCache.pas) ?, [drag-lint]DRagLint.Convert.PropCache.TPropMemberCache.MembersOfId (DRagLint.Convert.PropCache.pas) ?, [drag-lint]DRagLint.Convert.PropCache.TPropMemberCache.MembersOfSym (DRagLint.Convert.PropCache.pas) ?, [drag-lint]DRagLint.Convert.PropTree.DeclTypeCacheKey (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.FillBarePropertyTypes (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.FillBarePropertyTypes.RowOn (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.IsForwardDeclClass (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.IsIndistinguishableFromClassRef (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.MemoizeChainBetween (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.ResolvePropertyDeclaredType (DRagLint.Convert.PropTree.pas),
  /// [drag-lint]DRagLint.Convert.PropTree.ScopeSymbolFor (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.BodyOf (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain.ClimbFrom (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain.TryAdd (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ClosureClassIds (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.CollectFields (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.CollectMembers (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.Create (DRagLint.Convert.PropTree.pas) ?,
  /// [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.DeclTextOf (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.IsComponentType (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.PropagateBareType (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveClassByQName (DRagLint.Convert.PropTree.pas), [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveConstVisibilityByProximity (DRagLint.Convert.PropTree.pas), [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveDeclaredPropertyType (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveDeclaredPropertyType.IsRepublication (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveDeclaredPropertyType.Step (DRagLint.Convert.PropTree.pas) ?,
  /// [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveDefaultFor (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveInheritedPropAccess (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveInheritedType (DRagLint.Convert.PropTree.pas), [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveInheritedVisibility (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas), [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers.Add (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveTypeInScope (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveViaBridgedAncestry (DRagLint.Convert.PropTree.pas),
  /// [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveViaBridgedAncestry.Climb (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveViaBridgedAncestry.PropTypeOn (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.UsesReconcile.TReconciler.DecideWatch (DRagLint.Convert.UsesReconcile.pas) ?, [drag-lint]DRagLint.Convert.UsesReconcile.TReconciler.PlanDangling (DRagLint.Convert.UsesReconcile.pas) ?, [drag-lint]DRagLint.Convert.UsesReconcile.TReconciler.Reconcile (DRagLint.Convert.UsesReconcile.pas) ?, [drag-lint]DRagLint.Convert.UsesReconcile.TUsesUnitIndex.AtUnitLevel (DRagLint.Convert.UsesReconcile.pas) ?, [drag-lint]DRagLint.Convert.UsesReconcile.TUsesUnitIndex.DeclaringUnits (DRagLint.Convert.UsesReconcile.pas) ?, [drag-lint]DRagLint.Convert.UsesReconcile.TUsesUnitIndex.ExportNames (DRagLint.Convert.UsesReconcile.pas) ?,
  /// [drag-lint]DRagLint.Convert.UsesReconcile.TUsesUnitIndex.ExportSymbol (DRagLint.Convert.UsesReconcile.pas), [drag-lint]DRagLint.Core.DeclText.TDeclTextReader.TextOf (DRagLint.Core.DeclText.pas) ?, [drag-lint]DRagLint.Core.ForwardStub.FoldForwardStubs (DRagLint.Core.ForwardStub.pas) ?, [drag-lint]DRagLint.Core.ForwardStub.HasChildInSet (DRagLint.Core.ForwardStub.pas) ?, [drag-lint]DRagLint.Core.ForwardStub.PairForwardStubs (DRagLint.Core.ForwardStub.pas) ?, [drag-lint]DRagLint.Core.Indexer.BuildContainingLineMap (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.BuildEnclosingLineMap (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.CountTopLevelNamed (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.IncSymKey (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.IncVariantEnclosingMaps (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.MergeIncVariantParses (DRagLint.Core.Indexer.pas) ?,
  /// [drag-lint]DRagLint.Core.Indexer.PreferBodyRoutine (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.SelfCheckMustWrites (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts.FieldsOfAncestors (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.ExtractFacts (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.ExtractFacts.ExtractMainBlock (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.ExtractFacts.ExtractRoutine (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.ResolveEnclosingSymbolId (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.StoreFile.StoreRoutine (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.StoreFile.StoreSymbols (DRagLint.Core.Indexer.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Core.Model.CrossesGuiFramework (DRagLint.Core.Model.pas),
  /// [drag-lint]DRagLint.Core.Model.IsInlineConst (DRagLint.Core.Model.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Core.Model.TLintFinding.AtSymbol (DRagLint.Core.Model.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.BeginRunMemo (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCriticalSection.IsLockType (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen.IsLent (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped.IsAliasOf (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped.ScopedValuesNamed (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped.TypeOfSym (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped.Visible (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckHardcodedPath.CalleeBody (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMutableGlobalVars.WritesOf (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.CheckExpr (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.IsNestedElsewhere (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUndeclared (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckVirtualInConstructor.AddFromStore (DRagLint.Diagnostics.AstChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.CheckProc.ConsiderEnumRead (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.CheckProc.EntityType (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.HidingRecordSurface (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.HidingRecordSurface.Take (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.OnlyForeignNamesakeHas (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.OnlyForeignNamesakeHas.HasMember (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.RecordSurfaceOf (DRagLint.Diagnostics.AstChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.SurfaceOf.AddMembersFrom (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.SurfaceOf.Harvest (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.SurfaceOf.SeesRecord (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.VisibleEnumValue (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.DropNonStringConcat.AliasContainerTarget (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.TBnRun.BuiltIndexLists.HomeFile (DRagLint.Diagnostics.BoundsNilChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.TBnRun.CalleeSizes.StoreSpec (DRagLint.Diagnostics.BoundsNilChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.TBnRun.RangeCheckedList.InStore (DRagLint.Diagnostics.BoundsNilChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.TBnRun.StoreArgByValue (DRagLint.Diagnostics.BoundsNilChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.TBnRun.StoreArray (DRagLint.Diagnostics.BoundsNilChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.TBnRun.StoreFacts (DRagLint.Diagnostics.BoundsNilChecks.pas), [drag-lint]DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.CollectInterfaceImplNames.ListedInterfaceAsks (DRagLint.Diagnostics.DeadCodeChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.CollectInterfaceImplNames.ListedInterfaceAsks.Asks (DRagLint.Diagnostics.DeadCodeChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.DeclaredOnlyReads (DRagLint.Diagnostics.DeadCodeChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.IsInterfaceMethodName.DeclaredIn (DRagLint.Diagnostics.DeadCodeChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.OnlyCalled (DRagLint.Diagnostics.DeadCodeChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.RunsMethodOfStrings.DeclaredBelowStrings (DRagLint.Diagnostics.DeadCodeChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DeclChecks.TDeclRun.StoreIntfMember (DRagLint.Diagnostics.DeclChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DeclParityChecks.TParityRun.AncestryLeavesIndexes (DRagLint.Diagnostics.DeclParityChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DeclParityChecks.TParityRun.ImplementsInterfaceMember (DRagLint.Diagnostics.DeclParityChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DeclParityChecks.TParityRun.LibVirtOf (DRagLint.Diagnostics.DeclParityChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.EnumOrdinalCast.TEnumOrdinalCastChecker.Check.DeclTextOf (DRagLint.Diagnostics.EnumOrdinalCast.pas) ?, [drag-lint]DRagLint.Diagnostics.EnumOrdinalCast.TEnumOrdinalCastChecker.Check.EnumTypeOfExpr (DRagLint.Diagnostics.EnumOrdinalCast.pas) ?, [drag-lint]DRagLint.Diagnostics.EnumOrdinalCast.TEnumOrdinalCastChecker.Check.SigType (DRagLint.Diagnostics.EnumOrdinalCast.pas) ?, [drag-lint]DRagLint.Diagnostics.EnumOrdinalCast.TEnumOrdinalCastChecker.Check.StoreEnumState (DRagLint.Diagnostics.EnumOrdinalCast.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.ConstructorRegistersSelf (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.ConstructorRegistersSelf.InSource (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.ConstructorTransfersOwnership.NamesClass (DRagLint.Diagnostics.FlowChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.FlowChecks.EveryMethodSets (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.HoldsRecords (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.IsIntrinsicHere (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.LibraryDeclarations (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.LibraryRecordMethod (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.MakeStoreParamMode (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.RecordHelperMethod (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.ReleasesManagedValue (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.ReleasesManagedValue.DeclaredCounted (DRagLint.Diagnostics.FlowChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.FlowChecks.SlStoreMemberKind.Scan (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.StartsAsEmptyArray.HoldsArraysOnly (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.StartsAsEmptyArray.NamedSo (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check (DRagLint.Diagnostics.FlowChecks.pas), [drag-lint]DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.SlLeakingClass (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.SlSwitchedAgain.IsFieldOfVariable (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.TMethodArgModes.HelperMode (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.TMethodArgModes.HelperTargets (DRagLint.Diagnostics.FlowChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.FlowChecks.TMethodArgModes.IsOwnerUnseen (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.TMethodArgModes.IsStaticArrayType (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.TMethodArgModes.MethodMode (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.TMethodArgModes.ScopedDeclaration (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.TMethodArgModes.ScopedDeclaration.Consider (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.TMethodArgModes.SymbolsInSight (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.TMethodArgModes.SymbolsOf (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.TMethodArgModes.TypeIsOneDeclaration (DRagLint.Diagnostics.FlowChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.FlowChecks.TMethodArgModes.UnitRoutineMode (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.TypeIsRefCountedOrValue (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FreedUse.TFreedWalk.IsObject (DRagLint.Diagnostics.FreedUse.pas) ?, [drag-lint]DRagLint.Diagnostics.LeakProof.ClassKey (DRagLint.Diagnostics.LeakProof.pas) ?, [drag-lint]DRagLint.Diagnostics.LeakProof.TObjectCare.Accessor (DRagLint.Diagnostics.LeakProof.pas) ?, [drag-lint]DRagLint.Diagnostics.LeakProof.TObjectCare.BodyKeeps (DRagLint.Diagnostics.LeakProof.pas) ?, [drag-lint]DRagLint.Diagnostics.LeakProof.TObjectCare.ChainFrom (DRagLint.Diagnostics.LeakProof.pas) ?, [drag-lint]DRagLint.Diagnostics.LeakProof.TObjectCare.ChainFrom.Climb (DRagLint.Diagnostics.LeakProof.pas) ?, [drag-lint]DRagLint.Diagnostics.LeakProof.TObjectCare.ChainFrom.Put (DRagLint.Diagnostics.LeakProof.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.LeakProof.TObjectCare.ChainsOf (DRagLint.Diagnostics.LeakProof.pas) ?, [drag-lint]DRagLint.Diagnostics.LeakProof.TObjectCare.ChainsOf.IsMeant (DRagLint.Diagnostics.LeakProof.pas) ?, [drag-lint]DRagLint.Diagnostics.LeakProof.TObjectCare.EndsItself (DRagLint.Diagnostics.LeakProof.pas) ?, [drag-lint]DRagLint.Diagnostics.LeakProof.TObjectCare.HelperHas (DRagLint.Diagnostics.LeakProof.pas) ?, [drag-lint]DRagLint.Diagnostics.LeakProof.TObjectCare.IsReadable (DRagLint.Diagnostics.LeakProof.pas) ?, [drag-lint]DRagLint.Diagnostics.LeakProof.TObjectCare.KeepsIn (DRagLint.Diagnostics.LeakProof.pas) ?, [drag-lint]DRagLint.Diagnostics.LeakProof.TObjectCare.MakerMustFree (DRagLint.Diagnostics.LeakProof.pas) ?, [drag-lint]DRagLint.Diagnostics.LeakProof.TObjectCare.MemberAt (DRagLint.Diagnostics.LeakProof.pas), [drag-lint]DRagLint.Diagnostics.LifetimeShapeChecks.TShapeRun.CheckBoundRefs (DRagLint.Diagnostics.LifetimeShapeChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.LifetimeShapeChecks.TShapeRun.IsCMirrorField (DRagLint.Diagnostics.LifetimeShapeChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ModernizeChecks.CallsRecordMethod (DRagLint.Diagnostics.ModernizeChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ModernizeChecks.ElementIsStaticArray (DRagLint.Diagnostics.ModernizeChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.NamingChecks.InterfaceMethodNames.Walk (DRagLint.Diagnostics.NamingChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.NamingChecks.LibraryKnowsType (DRagLint.Diagnostics.NamingChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.UnassignedProof.UnassignedProved.MayBeOther (DRagLint.Diagnostics.UnassignedProof.pas) ?, [drag-lint]DRagLint.Diagnostics.UnassignedProof.UnassignedProved.MayStartEmpty (DRagLint.Diagnostics.UnassignedProof.pas) ?, [drag-lint]DRagLint.Diagnostics.UnassignedProof.UnassignedProved.MemberIsRead (DRagLint.Diagnostics.UnassignedProof.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.UnassignedProof.UnassignedProved.TypesOf (DRagLint.Diagnostics.UnassignedProof.pas) ?, [drag-lint]DRagLint.Doc.BareCalls.AlignBareLibraryCalls (DRagLint.Doc.BareCalls.pas) ?, [drag-lint]DRagLint.Doc.BareCalls.ReadsUnboundName (DRagLint.Doc.BareCalls.pas) ?, [drag-lint]DRagLint.Doc.Batch.DocFilesDisagreeingWithSource (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Doc.Batch.DocumentOneUnit (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Doc.Batch.IsTrivialAccessor (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Doc.CoveredBy.ComputeCoveredBy (DRagLint.Doc.CoveredBy.pas) ?, [drag-lint]DRagLint.Doc.CoveredBy.initialization (DRagLint.Doc.CoveredBy.pas) ?, [drag-lint]DRagLint.Doc.CoveredBy.IsNested (DRagLint.Doc.CoveredBy.pas) ?, [drag-lint]DRagLint.Doc.CoveredBy.MemoSymbol (DRagLint.Doc.CoveredBy.pas) ?, [drag-lint]DRagLint.Doc.CoveredBy.UnresolvedCallers (DRagLint.Doc.CoveredBy.pas) ?,
  /// [drag-lint]DRagLint.Doc.Document.LoadExistingDocFile (DRagLint.Doc.Document.pas) ?, [drag-lint]DRagLint.Doc.Document.SharesDeclLine (DRagLint.Doc.Document.pas) ?, [drag-lint]DRagLint.Doc.Document.StampAnchor (DRagLint.Doc.Document.pas) ?, [drag-lint]DRagLint.Doc.Document.TDocumenter.BuildFor/10 (DRagLint.Doc.Document.pas) ?, [drag-lint]DRagLint.Doc.Document.TDocumenter.BuildForSymbol (DRagLint.Doc.Document.pas) ?, [drag-lint]DRagLint.Doc.Document.TDocumenter.ExistingDocFor (DRagLint.Doc.Document.pas), [drag-lint]DRagLint.Doc.Document.TDocumenter.ExistingDocForSymbol (DRagLint.Doc.Document.pas) ?, [drag-lint]DRagLint.Doc.Drift.CallbackArgumentRaises (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.CalleeRaisesType (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.DeclaredTypeIdent (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.DirectCalleeRaises (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.EffectiveSignature (DRagLint.Doc.Drift.pas) ?,
  /// [drag-lint]DRagLint.Doc.Drift.HiddenByExemption (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.LibraryCalleeRaisesType (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.LibraryCandidatesRaise (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.LibraryFreeRoutineRaises (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.LibraryMemberRaises (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.LibraryOverrideCandidates (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.LibraryOverrideRaises (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.LibraryPropertyAccessors (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.LibraryRaisedClasses (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.LibraryRoutineRaises (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.MineLibraryRoutine (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.OnlyLibraryCallsDrift (DRagLint.Doc.Drift.pas) ?,
  /// [drag-lint]DRagLint.Doc.Drift.OnlySiblingSeeAlsoDrift (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.RoutineStillCallsLibrary (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.ShapeRefsOf (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.StaleEngineTags (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.SymbolOf (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.TDocDrift.Analyze/3 (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.TRaiseMemo.Create (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.ViaTagStillHolds (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.ExampleCheck.CheckedExamples (DRagLint.Doc.ExampleCheck.pas) ?, [drag-lint]DRagLint.Doc.Facts.DemoteForeignSummary (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.DetectDeprecated (DRagLint.Doc.Facts.pas) ?,
  /// [drag-lint]DRagLint.Doc.Facts.DetectMethodDirectives (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.ForeignReceiverType (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.HarvestInterfaceComment (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.initialization (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.IsExternalCompletionClause (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.LeafNameIsUnambiguous (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.LeafNameNotAmbiguous (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.MemoAllChildSymbols (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.MemoSiblingRoutines (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.MemoSymbolById (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.MemoSymbolsByExactName (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.NamesForeignSymbol (DRagLint.Doc.Facts.pas) ?,
  /// [drag-lint]DRagLint.Doc.Facts.OverloadArityTag (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.OwnerNamesAncestor (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.RaiseNameEntry (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.ReceiverDeclaration (DRagLint.Doc.Facts.pas), [drag-lint]DRagLint.Doc.Facts.RefIsOwnMemberSelfRef (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.ScopeMember (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build.AddArgWriteEchoes (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.MineCalleeRaises (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.MineCalleeRaises.Harvest (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.MineHandlers (DRagLint.Doc.Facts.pas) ?,
  /// [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.MineRaises (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.MineRaisesDetailed (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TFactsRunMemo.Create (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.SharedFacts.CalleeVouchable (DRagLint.Doc.SharedFacts.pas) ?, [drag-lint]DRagLint.Doc.SharedFacts.CallerBodyHidden (DRagLint.Doc.SharedFacts.pas) ?, [drag-lint]DRagLint.Doc.SharedFacts.IsClassEntry (DRagLint.Doc.SharedFacts.pas) ?, [drag-lint]DRagLint.Doc.SharedWiring.ReconcileStoredFacts (DRagLint.Doc.SharedWiring.pas) ?, [drag-lint]DRagLint.Doc.SymbolFacts.AnalyzeDfmEvent (DRagLint.Doc.SymbolFacts.pas) ?, [drag-lint]DRagLint.Doc.SymbolFacts.AnalyzeReadsWrites (DRagLint.Doc.SymbolFacts.pas) ?, [drag-lint]DRagLint.Doc.SymbolFacts.AnalyzeReturnsOwner (DRagLint.Doc.SymbolFacts.pas) ?, [drag-lint]DRagLint.Doc.SymbolFacts.AnalyzeUiAffinity (DRagLint.Doc.SymbolFacts.pas) ?,
  /// [drag-lint]DRagLint.Doc.SymbolFacts.ComputeWiring (DRagLint.Doc.SymbolFacts.pas) ?, [drag-lint]DRagLint.Doc.SymbolFacts.DfmClassStep (DRagLint.Doc.SymbolFacts.pas) ?, [drag-lint]DRagLint.Doc.SymbolFacts.DfmHandlerClass (DRagLint.Doc.SymbolFacts.pas) ?, [drag-lint]DRagLint.Doc.SymbolFacts.IsReferenceTypeName (DRagLint.Doc.SymbolFacts.pas) ?, [drag-lint]DRagLint.Doc.SymbolFacts.IsUiTypeName.ChainReachesUi (DRagLint.Doc.SymbolFacts.pas) ?, [drag-lint]DRagLint.Doc.SymbolFacts.TSymbolFactsAnalyzer.Analyze (DRagLint.Doc.SymbolFacts.pas) ?, [drag-lint]DRagLint.Doc.SymbolFacts.TSymbolFactsScope.Create (DRagLint.Doc.SymbolFacts.pas) ?, [drag-lint]DRagLint.Fix.Expr.OperandSafety (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.TypeSafety (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Stmt.SameSpelledUses (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Store.FixClassNameCompare (DRagLint.Fix.Store.pas),
  /// [drag-lint]DRagLint.Fix.Store.FixEmptyProcedureBody (DRagLint.Fix.Store.pas), [drag-lint]DRagLint.Fix.Store.IsDeletableRoutine (DRagLint.Fix.Store.pas) ?, [drag-lint]DRagLint.Fix.Store.IsInstanceType (DRagLint.Fix.Store.pas) ?, [drag-lint]DRagLint.FormsMap.CaptionForHandler (DRagLint.FormsMap.pas) ?, [drag-lint]DRagLint.FormsMap.FindComponent (DRagLint.FormsMap.pas), [drag-lint]DRagLint.Hover.Renderer.BuildHoverModel (DRagLint.Hover.Renderer.pas) ?, [drag-lint]DRagLint.Hover.Renderer.HoverDocLines (DRagLint.Hover.Renderer.pas) ?, [drag-lint]DRagLint.Hover.Renderer.HoverHeaderName (DRagLint.Hover.Renderer.pas) ?, [drag-lint]DRagLint.Hover.Renderer.RenderHoverJson/2 (DRagLint.Hover.Renderer.pas) ?, [drag-lint]DRagLint.Hover.Renderer.RenderHoverMarkdown (DRagLint.Hover.Renderer.pas) ?, [drag-lint]DRagLint.Hover.Renderer.RenderHoverPlain (DRagLint.Hover.Renderer.pas) ?, [drag-lint]DRagLint.Hover.Renderer.WikiIndicatorLines (DRagLint.Hover.Renderer.pas) ?,
  /// [drag-lint]DRagLint.Index.AncestorScope.TAncestorScope.ByAlias (DRagLint.Index.AncestorScope.pas) ?, [drag-lint]DRagLint.Index.AncestorScope.TAncestorScope.OwnerOf (DRagLint.Index.AncestorScope.pas) ?, [drag-lint]DRagLint.Index.AncestorScope.TAncestorScope.SightOf (DRagLint.Index.AncestorScope.pas) ?, [drag-lint]DRagLint.Index.AncestorScope.TAncestorScope.Visible (DRagLint.Index.AncestorScope.pas) ?, [drag-lint]DRagLint.Index.AncestorScope.TAncestorSite.Create (DRagLint.Index.AncestorScope.pas) ?, [drag-lint]DRagLint.Index.CallResolver.AnyRunsWithoutArguments (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.FitsTypeArgs (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.InsertNearestFirst (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.InstanceText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.IsParenlessCallable (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.KeepArity (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.NamedOf (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.ParseAsInit (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.ParseChainInit (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.ParseForInConstructed (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.ParseForInIdent (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.ParseForInLiteral (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.ParseIndexInit (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.ParseInlineInit (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.PreferCharOverloads (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.PreferStringOverloads (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ActiveHelperAt (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ActiveHelperOf (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ActiveTypeHelper (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AddCrossUnitParenlessOverloads (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AddCrossUnitParenlessOverloads.CallableIn (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AddCrossUnitParenlessOverloads.IsOverload (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain.AddFrom (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AddUsedUnitOverloads (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AddUsedUnitOverloads.IsOverload (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AddVisibleUnitRoutines (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AdoptCopyAnswer (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AreOfInterfaces (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AssignedTypeText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BindProceduralSlot (DRagLint.Index.CallResolver.pas),
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BuildIncludeScope (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BuildIncludeScope.AddCand (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BuildMaps (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.CalleeTakesProcedural (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ChainMemberText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ChainSegmentValue (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ChildrenOf (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ClassBehindReference (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ClassChainParenlessLookup (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.CollectionElementOfText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.CollectMethodsAt (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.CollectMethodsAt.AddLevel (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ConstantFact (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ConstantFact.OfConst (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.CopyArityMismatch (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.CopyDefaultProperty (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.CopyInheritedMember (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType.LiteralElementText (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType.ParenlessElementText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType.StringExprText (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DeclaredResultTypeId (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DeclaredTypeId (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DeclReaches (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DefaultIndexedProperty.OwnDefault (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DerefPointerAlias (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DerefPointerAlias.TargetOf (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DesignatorFact (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DropCopiesBesideOwn (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.EndedWithAnonMethod (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.FileTypesOf (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.FillInstanceMemberType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.FindChildOfKind (DRagLint.Index.CallResolver.pas),
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.FindParenlessCandidates (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.FirstUnresolvedAncestorName (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.FirstUnresolvedAncestorName.BehindAlias (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.FirstUnresolvedAncestorName.LibraryHasType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ForInIntrinsicTarget (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ForInIntrinsicText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.GenericAliasDecl (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.GenericCallStep (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.GenericOwnerOf (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.HelperChainText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.HelperValueAt (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ImplicitRootOf (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.InitBareResultText (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.InitMemberResultText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.InlineInitMemberType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.InsideAnonymousMethod (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.InSystemUnit (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.IntrinsicResultText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.IsAddressTakenProcedure (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.IsMemberProcValue (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.IsOneLineForward (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.IsOwnCharConst (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.IsProceduralTypeText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.IsUnitLevelDecl (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.JoinLibraryOverloads (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.JoinLibraryOverloads.AddIfFits (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.JoinLibraryOverloads.TakesNoValue (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LevelMemberKind (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LexicalParenlessLookup (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LexicalScopeDeclaresValue (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryAncestorInstance (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryMemberHides (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryMemberResultText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryTypeFact (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryTypeHelpedBy (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryTypeInScope (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryTypeLaterInUses (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryUnitHidesName (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LocalCastTypeAt (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LocalDeclNamesOf (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LocalInScopeAt (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LocalScopeCovers/4 (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LocalScopeCovers/5 (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LocalTypeText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupInLexicalScopes (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupMethodAtSite (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType.AddHelperMethods (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType.DeclaredOnChain.Declares (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupTypeName (DRagLint.Index.CallResolver.pas),
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupTypeName.ChildType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupTypeName.DropForwardsAndTwins (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupTypeName.SystemUnitType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupTypeName.UnitQualifiedType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupUnitLevelRoutine (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupUnitQualifiedRoutine (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupUnitQualifiedValue (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.MemberFact (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.MemberFact.Constructs (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.MemberFact.NamesRoutine (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.MemberResultText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.MemberVisibleFrom (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.MergedUnitOverloadPick (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NarrowByArgShapes (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NarrowByExactArgTypes (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NarrowByNumericRanking (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NarrowByNumericRanking.MappedKey (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NarrowByTypeFacts (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NarrowByUsesOrder (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NarrowToNearest (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NarrowToNearest.FitsSite (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NarrowToNearest.Shadowed (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NearestClassMember (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NearestUnitValue (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NestedOnChain (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.OrderCandidates (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.OuterLocalInScopeAt (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.OwnEnumeratedText (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.OwnImplTypeAt (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.OwnInstanceMember (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.OwnTypeIndexedElement (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ParameterFact (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.PickAccessor (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.PickFromMatches (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresBare.AnyReaches (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresInReach (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresTypeAtSite.AnyCounts (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresTypeAtSite.Counts (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresTypeName (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ReadInstance (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.RedeclaredType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ReExportedType (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.RefStaticType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.RefusesNil (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveAccessor (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveAttribute.AttributeClassOf (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveBareMemberRead (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveDeclaredMember (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveEnumValueRead.AnyVisibleIn (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveEnumValueRead.RoutineOnChain (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveIndexAccess (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryRead (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryTypeUse.DeclaredInScope (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveParenlessRead (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameInScope (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol.FullDeclOf (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol.FullDeclOverForward (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol.GlobalFallback (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol.PickShadowingType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveWriteEdge (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.RoutineDeclaresName (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.RoutineFact (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ScopeSymbolAt (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ScopeWriteTarget/7 (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.SeenChildOfKind (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.SeenFrom (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.SharedResultOverload (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.SiteInRoutine (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.SymbolById (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.SystemDeclOf (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TakesResultAsIs (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TargetStaticType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TopLevelTypeInScope (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfCallChain.ChainStep (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfFunctionResult/4 (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfInheritedReceiver (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfMember (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfOrdinaryName (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfRecordFieldPath.InlineRecordOwner (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.ApplySelector (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.DefaultElement (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.LocalConst (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.TypeHead (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.TypeMember (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.TypeUnitQualifiedHead (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore.GenericCastNamesType.OnlyHiddenProjectTypes (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore.KeepArgs (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeSymbolFact (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UnitCastTypeAt (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UnitDeclares (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UnitLevelValueVisible (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UnitNameToFileId (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UnitQualifiedFunctionText (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UnitScopeDeclaresValue (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UnitScopeWriteTarget (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UnitScopeWriteTarget.OthersOnRung (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UsedUnitValueWinner (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UsesOrderKeep (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UsesOrderKeep.IsKept (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UsesOrderKeep.IsOverload (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ValueDeclaredText (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ValueElementTypeText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ValueUseEdge (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.WithAliasTarget (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.WithMemberTypeText (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.WriteScopeOf (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TypedUnitValue (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CommentFacts.ExtractCommentFacts (DRagLint.Index.CommentFacts.pas) ?, [drag-lint]DRagLint.Index.DataFlowFacts.TCollector.Create (DRagLint.Index.DataFlowFacts.pas) ?, [drag-lint]DRagLint.Index.DataFlowFacts.TDataFlowFacts.BuildCallees (DRagLint.Index.DataFlowFacts.pas) ?, [drag-lint]DRagLint.Index.DataFlowFacts.TDataFlowFacts.Collect (DRagLint.Index.DataFlowFacts.pas) ?, [drag-lint]DRagLint.Index.DataFlowFacts.TDataFlowFacts.CollectMainBlock (DRagLint.Index.DataFlowFacts.pas) ?, [drag-lint]DRagLint.Index.DispatchResolver.TDispatchResolver.ResolveLibraryCalleeClassRefArgs.ParamsOf (DRagLint.Index.DispatchResolver.pas) ?, [drag-lint]DRagLint.Index.FieldLineage.BuildLoopRow (DRagLint.Index.FieldLineage.pas) ?,
  /// [drag-lint]DRagLint.Index.FieldLineage.TRoutinePass.LoadFields (DRagLint.Index.FieldLineage.pas) ?, [drag-lint]DRagLint.Index.IncludeUses.ApplyIncludeScopedEnums (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.GenericResultText (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect.Add (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.CopyCand (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.CopyRows (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Create (DRagLint.Index.LibraryOracle.Lookup.pas) ?,
  /// [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember/3 (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.DeclaringMember/4 (DRagLint.Index.LibraryOracle.Lookup.pas), [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.EnumMember (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.ImplicitRootMember (DRagLint.Index.LibraryOracle.Lookup.pas), [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.IsScopedValue (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Kids (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.NoteLocal (DRagLint.Index.LibraryOracle.Lookup.pas) ?,
  /// [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.UnitDeclaresName (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.UnitLevelEnumValue (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.UnitRoutine (DRagLint.Index.LibraryOracle.Lookup.pas), [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.Lookup.WithPlainNames (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.MemberTypeText (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.SelectGenericResult (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.SelectGenericResultEx (DRagLint.Index.LibraryOracle.pas) ?,
  /// [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.AgreedMember (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.AncestorRows (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.BindBare (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.BindBareRead (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.BindHead (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.BoundRoutineForms (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.CandProvesAbsent (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.DefaultProperties (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.DefaultProperty (DRagLint.Index.LibraryOracle.pas),
  /// [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.FindTypeRow (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.GenericMemberTextCore (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.HelperCands (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.HelperMemberWins (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.HelpersDeclare (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.IndexDefaultTarget (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.MemberOf (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.MemberResultText (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.NamesOwnerGeneric (DRagLint.Index.LibraryOracle.pas) ?,
  /// [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.NestedResultText (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.NestedTypeId (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.PickTypeName.Admissible (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.RoutineResultText (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.SimpleTypeHelper (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.StepPending (DRagLint.Index.LibraryOracle.pas), [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.TemplateNamesVisible (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.TypeDeclares (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.PPUnitSource.IsEnumValueOfUnit (DRagLint.Index.PPUnitSource.pas) ?,
  /// [drag-lint]DRagLint.Index.PPUnitSource.SafeByName (DRagLint.Index.PPUnitSource.pas) ?, [drag-lint]DRagLint.Index.PPUnitSource.TPPUnitSourceResolver.AskLibrary (DRagLint.Index.PPUnitSource.pas), [drag-lint]DRagLint.Index.PPUnitSource.TPPUnitSourceResolver.UnitFile (DRagLint.Index.PPUnitSource.pas) ?, [drag-lint]DRagLint.Lint.Autofix.EndsInCall (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run.BuildInventory (DRagLint.Lint.ClassMetrics.pas) ?, [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run.CreatesIt (DRagLint.Lint.ClassMetrics.pas) ?, [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run.HasMetaclass (DRagLint.Lint.ClassMetrics.pas) ?, [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run.ReceiverClass (DRagLint.Lint.ClassMetrics.pas) ?, [drag-lint]DRagLint.Lint.ClassMetrics.TMember.Create (DRagLint.Lint.ClassMetrics.pas) ?, [drag-lint]DRagLint.Lint.DataClump.ContractMandated (DRagLint.Lint.DataClump.pas) ?,
  /// [drag-lint]DRagLint.Lint.DataClump.FreeCarriers (DRagLint.Lint.DataClump.pas) ?, [drag-lint]DRagLint.Lint.DataClump.InterfaceDeclares (DRagLint.Lint.DataClump.pas) ?, [drag-lint]DRagLint.Lint.DataClump.SiteSymbol (DRagLint.Lint.DataClump.pas), [drag-lint]DRagLint.Lint.DataClump.ThinForwarder (DRagLint.Lint.DataClump.pas) ?, [drag-lint]DRagLint.Lint.DataModuleFormGlobal.CollectDataModuleFormGlobal (DRagLint.Lint.DataModuleFormGlobal.pas) ?, [drag-lint]DRagLint.Lint.DataModuleFormGlobal.CollectDataModuleFormGlobal.LoadFormVars (DRagLint.Lint.DataModuleFormGlobal.pas) ?, [drag-lint]DRagLint.Lint.DataModuleFormGlobal.CollectDataModuleFormGlobal.ScanModule (DRagLint.Lint.DataModuleFormGlobal.pas) ?, [drag-lint]DRagLint.Lint.DataModuleFormGlobal.CollectDataModuleFormGlobal.VarVisibleFrom (DRagLint.Lint.DataModuleFormGlobal.pas), [drag-lint]DRagLint.Lint.DeclBody.TDeclBodyReader.BodyOf (DRagLint.Lint.DeclBody.pas) ?,
  /// [drag-lint]DRagLint.Lint.DeclBody.TDeclBodyReader.Load (DRagLint.Lint.DeclBody.pas) ?, [drag-lint]DRagLint.Lint.DeclBody.TDeclBodyReader.PrivateNames (DRagLint.Lint.DeclBody.pas) ?, [drag-lint]DRagLint.Lint.DeclBody.TDeclBodyReader.RoutineTextOf (DRagLint.Lint.DeclBody.pas) ?, [drag-lint]DRagLint.Lint.DeclBody.TDeclBodyReader.TextOf (DRagLint.Lint.DeclBody.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.CollectDfmClassNotComponent.Verdict (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.CollectDfmPropertyNotDeclared (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TClassNode.Create (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClassChains.AddPublished (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.AddHelperPrefixes (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.AddStreamedNames (DRagLint.Lint.DfmLoad.pas) ?,
  /// [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.Candidates (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.ClassBehindAlias (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.ClassBehindAlias.OfOneUnit (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.ClassSeen (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.DefaultOf (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.DefaultOf.InSight (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.DefaultOf.ValueOf (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.EnumShape (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.FillMembers (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.HasAliasBeside (DRagLint.Lint.DfmLoad.pas) ?,
  /// [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.InOtherBranch (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.LinkParents (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.LinkParents.IsMisbound (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.LinkParents.ParentSym (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.NewNode (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.NodeOf (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.PropertyState (DRagLint.Lint.DfmLoad.pas), [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.ResolveIn (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.ShapeOf (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.SourceOf (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.TypeCandidates (DRagLint.Lint.DfmLoad.pas) ?,
  /// [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.TypeOfPath (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.TypeOfProperty (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.UnitIndexed (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DocRules.ClassLooksLikeComponent (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.DocumentedPublicDecls (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.IsAccessorOfDocumentedProperty (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.IsAccessorOfUndocumentedProperty (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.IsDocWriterSurface (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.IsFixtureTestMethod (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.IsPublishedEventHandler (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.PropertyOfAccessor (DRagLint.Lint.DocRules.pas),
  /// [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.DocDriftPart (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.FixEditsForDocDrift (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.FixEditsForMissingDoc (DRagLint.Lint.DocRules.pas), [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.RunDocDrift (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.RunMissingDoc (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.TDocSurface.IsPublicDeclaration (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.TDocSurface.NeedsDoc (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.TDocSurface.RoutineNeedsDoc (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.BodyAssignsOnlyResult (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.CalleeIsAccumulatorFetch (DRagLint.Lint.EffectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.EffectRules.CalleeIsDeliberate (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.CalleeIsFetch (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.CallsUnprovenLibraryRoutine (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.CollectPropertyGetterWithEffect (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.CollectUiAccessInThreadTransitive (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.CollectUiAccessInThreadTransitive.IsThreadExecute (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.CollectUiAccessInThreadTransitive.SymOf (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.EffectIsNear (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.EffectIsNear.HappensAlways (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.FetchBodyOf (DRagLint.Lint.EffectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.EffectRules.FreesOwnLocal (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.IsLazyChainGetter (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.IsLazyInitGetter (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.IsMemoRoutine (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.IsOneLineAccessor (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.MarshalsItself (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.OnlyReadsApplication (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.PurityRoutines (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TLoopInvariantRun.CalleeReadsNoState (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TLoopInvariantRun.ClassifyName (DRagLint.Lint.EffectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.EffectRules.TLoopInvariantRun.Create (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.AssignsMemberOf (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.BodyIsMemo (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.CalleeWritesOnlyMemo (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.CallsAreMemo (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.CallsPlainFieldWriter (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.CollectBodyNodes (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.InsertsInto (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.IsMemoChain (DRagLint.Lint.EffectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.StateCallsAreFills (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.StaysInLocalObject (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.StoresInParamObject (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.WritesOnlyMemo (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.WritesOnlyMemoField (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.UnresolvedCallsAreFree (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.WritesOnlyOwnMemo (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EnumOrdinalPersisted.CollectEnumOrdinalPersisted (DRagLint.Lint.EnumOrdinalPersisted.pas) ?, [drag-lint]DRagLint.Lint.EnumOrdinalPersisted.CollectEnumOrdinalPersisted.DeclTextOf (DRagLint.Lint.EnumOrdinalPersisted.pas) ?,
  /// [drag-lint]DRagLint.Lint.EnumOrdinalPersisted.CollectEnumOrdinalPersisted.Report (DRagLint.Lint.EnumOrdinalPersisted.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.CallCannotRaise (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.IsUnitPrivate (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.NamesNoMember (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.NobodySeesTheGap (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.OpensThroughField (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.PassedByRef (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.RoutineOf (DRagLint.Lint.FixPlace.pas), [drag-lint]DRagLint.Lint.FixPlace.RunsThrough.Compares (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.RunsThrough.FieldFree (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixProof.BaseOf (DRagLint.Lint.FixProof.pas) ?,
  /// [drag-lint]DRagLint.Lint.FixProof.Declared (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.DeclaresFree (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.TProof.Name (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.TProof.Open (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.TProof.Qualifier (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.TProof.RtlFunction (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.TProof.Storage (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.TProof.Subscripts (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.TProof.Symbol (DRagLint.Lint.FixProof.pas), [drag-lint]DRagLint.Lint.FixProof.TProof.UseOf (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.TypesNamed (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixScope.IsRtlName (DRagLint.Lint.FixScope.pas) ?,
  /// [drag-lint]DRagLint.Lint.FixScope.SeesHelper (DRagLint.Lint.FixScope.pas) ?, [drag-lint]DRagLint.Lint.FixScope.StoreHasHelper (DRagLint.Lint.FixScope.pas) ?, [drag-lint]DRagLint.Lint.FixUsesOrder.IsBareName (DRagLint.Lint.FixUsesOrder.pas) ?, [drag-lint]DRagLint.Lint.FixUsesOrder.StoreOfUnit (DRagLint.Lint.FixUsesOrder.pas) ?, [drag-lint]DRagLint.Lint.FixUsesOrder.TReach.RunsCode (DRagLint.Lint.FixUsesOrder.pas) ?, [drag-lint]DRagLint.Lint.FixUsesOrder.TReach.UnitFile (DRagLint.Lint.FixUsesOrder.pas) ?, [drag-lint]DRagLint.Lint.FixUsesOrder.WhyInitOrderMayChange (DRagLint.Lint.FixUsesOrder.pas) ?, [drag-lint]DRagLint.Lint.FixUsesOrder.WhyNameMayChange (DRagLint.Lint.FixUsesOrder.pas) ?, [drag-lint]DRagLint.Lint.FormatSettingsWrites.ShadowedLocally (DRagLint.Lint.FormatSettingsWrites.pas) ?, [drag-lint]DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.ReferencedFrom (DRagLint.Lint.IncludeCycleRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.ScanDecls (DRagLint.Lint.IncludeCycleRules.pas) ?, [drag-lint]DRagLint.Lint.InitSections.BodyFirstLine (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.CollectGlobalNeverFreed (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.CollectHeavyInitialization (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.CollectHeavyInitialization.AccessorOf (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.CollectHeavyInitialization.LibraryTarget (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.CollectHeavyInitialization.LibSymbolsNamed (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.CollectHeavyInitialization.Note (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.CollectHeavyInitialization.NoteLibrary (DRagLint.Lint.InitSections.pas) ?,
  /// [drag-lint]DRagLint.Lint.InitSections.IsProvenClass (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.IsValueUse (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.LibraryBody (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.LibraryHeavy (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.LibraryHeavy.RefsOfLib (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TFreeingCalls.Frees (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TFreeingCalls.FreesAt (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TFreeingCalls.LibraryRoutine (DRagLint.Lint.InitSections.pas), [drag-lint]DRagLint.Lint.InitSections.TInitGraph.BodyText (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TInitGraph.Children (DRagLint.Lint.InitSections.pas) ?,
  /// [drag-lint]DRagLint.Lint.InitSections.TInitGraph.Create (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TInitGraph.Reach (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TInitGraph.RefsOf (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TInitGraph.Symbol (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TOrderWalk.AddFinding (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TOrderWalk.CheckBody (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TOrderWalk.IsVisible (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TOrderWalk.LoadStateOfUnit (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TProcVarIndex.VarOf (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InReach.AncestorsInFile (DRagLint.Lint.InReach.pas) ?,
  /// [drag-lint]DRagLint.Lint.InReach.BareInReach (DRagLint.Lint.InReach.pas) ?, [drag-lint]DRagLint.Lint.InReach.CalleesInReach (DRagLint.Lint.InReach.pas) ?, [drag-lint]DRagLint.Lint.InReach.CategoryInReach (DRagLint.Lint.InReach.pas) ?, [drag-lint]DRagLint.Lint.InReach.CategoryInReach.CategoryOf (DRagLint.Lint.InReach.pas) ?, [drag-lint]DRagLint.Lint.InReach.ClassInReach (DRagLint.Lint.InReach.pas), [drag-lint]DRagLint.Lint.InReach.InReach (DRagLint.Lint.InReach.pas) ?, [drag-lint]DRagLint.Lint.InReach.IsHiddenFrom (DRagLint.Lint.InReach.pas) ?, [drag-lint]DRagLint.Lint.InReach.NamedInReach (DRagLint.Lint.InReach.pas) ?, [drag-lint]DRagLint.Lint.InReach.Seen (DRagLint.Lint.InReach.pas) ?, [drag-lint]DRagLint.Lint.InReach.TStoreMemo.Create (DRagLint.Lint.InReach.pas) ?, [drag-lint]DRagLint.Lint.InReach.TypesMeant (DRagLint.Lint.InReach.pas) ?, [drag-lint]DRagLint.Lint.InReach.TypesNamed (DRagLint.Lint.InReach.pas) ?,
  /// [drag-lint]DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze.CollectOwnNames (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze.DeclaringUnit (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze.HasUnknownAncestor (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze.InfoOf (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze.InheritsFromAny (DRagLint.Lint.MissingUses.pas), [drag-lint]DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze.KnownUnit (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze.OuterRoutine (DRagLint.Lint.MissingUses.pas),
  /// [drag-lint]DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze.ParentOf (DRagLint.Lint.MissingUses.pas), [drag-lint]DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze.RoutineHasWith (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]DRagLint.Lint.MissingUses.TMissingUsesChecker.CyclePath.UnitFid (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.AnyCaseNamed (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.ById (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.ChainDeclares (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.Create (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.DeclaredLocal (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.EnclosingClass (DRagLint.Lint.OpaqueToAnalysis.pas),
  /// [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.FirstOutsideAncestor (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.Judge (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.JudgeBare (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.JudgeDeclaredType (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.JudgeHead (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.JudgeTyped (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.LibNamed (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.Named (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.ProjectType (DRagLint.Lint.OpaqueToAnalysis.pas),
  /// [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.ScopeTypeOf (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.VisibleProjectRoutine (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectAssertWithSideEffect (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectCircularUsesDetailed (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectCircularUsesDetailed.TargetSymbols (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectDfmEventHandlerMissing.RootClassOf (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectDfmPasswordEditUnmasked (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectDiscardedEffectFreeResult.BodyTells (DRagLint.Lint.ProjectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.ProjectRules.CollectDiscardedEffectFreeResult.DispatchesToAct (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectDiscardedEffectFreeResult.HandsPointerOn (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectDiscardedEffectFreeResult.IsEmptyHook (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectDiscardedEffectFreeResult.MayActUnseen (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectDiscardedEffectFreeResult.OtherBuildMayAct (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls.CollectLibraryMasking.LibSameSignature (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls.CollectLibraryMasking.LibUnitsDeclaring (DRagLint.Lint.ProjectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.ProjectRules.CollectEnumHelperSeparateUnits (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectGlobalOnlyUsesEdges (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectGlobalOnlyUsesEdges.ClassifyMember (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectGlobalOnlyUsesEdges.Climb (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectGlobalOnlyUsesEdges.DeclInfo (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectQueryNameWithEffect.IsCacheMemberEdge (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectQueryNameWithEffect.OnlyMemoOrRead (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectRepeatedTypeSwitch (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectUsesGlobalCensus.IsDataModuleClass (DRagLint.Lint.ProjectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.ProjectRules.CollectVirtualNeverOverridden (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectVirtualNeverOverridden.IsOverridden (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.KeepsForeignLayout (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.OnlyCollectsUnits (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.ProjChainMembers (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.ProjUniqueClass (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.ProjUnitNameOf (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TInlineNeeds.Scan (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TInlineNeeds.Scan.AddMembers (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TInlineNeeds.Scan.IsInlineRoutine (DRagLint.Lint.ProjectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.CheckLayering (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.Add (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.CanonUnit.FindIn (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.ExportNamesFor.CollectFrom (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.ExportNamesFor.CollectFrom.AddExport (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.InitDepVerdict (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.InitSectionInfo.InfoIn (DRagLint.Lint.ProjectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.IsOwnUnitOnly (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.IsReferenced (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.RequiredByInterface (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.RequiredByInterface.Declares (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.RequiredByInterface.InLibrary (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.StemsFor (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.UnitHasSideEffectSection.LookIn (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.UnitIsIndexed (DRagLint.Lint.ProjectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.UsesOfUnit (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.UnitDeclaresClassCtorDtor (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.QueryRules.TStoreTypeOracle.IsDynamicArray.Leads (DRagLint.Lint.QueryRules.pas) ?, [drag-lint]DRagLint.Lint.QueryRules.TStoreTypeOracle.IsMetaclass.Answer (DRagLint.Lint.QueryRules.pas) ?, [drag-lint]DRagLint.Lint.QueryRules.TStoreTypeOracle.IsProjectConstant (DRagLint.Lint.QueryRules.pas) ?, [drag-lint]DRagLint.Lint.QueryRules.TStoreTypeOracle.IsRecord.Answer (DRagLint.Lint.QueryRules.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.BodyFills (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.AddCandidate (DRagLint.Lint.ReadNeverAssigned.pas) ?,
  /// [drag-lint]DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.GlobalExempt (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.NamedInLeftOut (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.ParentOf (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.Report (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.SiblingMayWrite (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.Take (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.WriteMayReach (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.SiblingRefWrites (DRagLint.Lint.ReadNeverAssigned.pas) ?,
  /// [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.BoundCallee (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.CallsRecordMethod (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.DeclLine (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.DeclTail (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.HandsOverCharArray (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.IsMade (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.IsPublicHook (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.LearnCallee.Take (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.MayFill (DRagLint.Lint.ReadNeverAssigned.pas) ?,
  /// [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.OpensWith (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.ReadsOverlay (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.RecordOf (DRagLint.Lint.ReadNeverAssigned.pas), [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.TakesText (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.WriteAccessor (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.IsOwnClass (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.CheckArguments (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.ClosureFromStore (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.Create (DRagLint.Lint.RefTypeRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.FactsOfSymbol (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.IsOutOfSight (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.IsUiMember (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.MergeSymbols (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.OwnRefCountClasses (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.ResolveAlias.Resolved (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.RoutineFacts (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.SeesOwnClass (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.SelfType (DRagLint.Lint.RefTypeRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.SymbolOf (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.TypeRows (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.VisibleFacts (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.TTypeFacts.NoteOwnRoot (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.UnitOfRow (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.VisibleUnit (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RttiRules.TRttiScan.IsRecordType (DRagLint.Lint.RttiRules.pas) ?, [drag-lint]DRagLint.Lint.RttiRules.TRttiScan.StoreHeritage (DRagLint.Lint.RttiRules.pas) ?, [drag-lint]DRagLint.Lint.SpeculativeGenerality.TFileMemo.SymbolAt (DRagLint.Lint.SpeculativeGenerality.pas) ?, [drag-lint]DRagLint.Lint.SwitchGroups.TSwitchGroups.Create (DRagLint.Lint.SwitchGroups.pas) ?,
  /// [drag-lint]DRagLint.Lint.SwitchGroups.TSwitchGroups.EnumsOf (DRagLint.Lint.SwitchGroups.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.IsExternalImport (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintReadCache.Create (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.ArgRowsAt (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.AsksDirectory (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.BaseMethods (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.BodyMentions (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.BreaksHandled (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.CallersParam (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.CallersWithin (DRagLint.Lint.TaintRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.CallSummary (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.ChainTailHit (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.ChildNamed (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.Create (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.CredArgOut (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.CredHit (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.CredOnLine (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.CredRow (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.DeclaredTypeOf (DRagLint.Lint.TaintRules.pas), [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.EvalArgOut (DRagLint.Lint.TaintRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.EvalRef (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.EvalRows (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.EvalSink (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.ExistsGuarded (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.FieldPruned (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.FieldSummary (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.FieldTagOf (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.Findings (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.FolderChecked (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.FolderTestsOf (DRagLint.Lint.TaintRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.FreshReceiverSet (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.GlobalSummary (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.GuardFiltered (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.GuardHolds (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.HolderIds (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.HolderIdsOf (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.HostTrusted (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.Implementations (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.InstanceFiltered (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.IsInheritedField (DRagLint.Lint.TaintRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.IsRoutine (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.LibRoutinesNamed (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.LoadInstances (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.Loc (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.LocalWrite (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.MayShareObject (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.MentionsBeyond (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.NameMatches (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.OpensOnlyHostKeys (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.PrefetchFileRows (DRagLint.Lint.TaintRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.ProjectHasRoutine (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.ProvesCharSet (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.QuoteDoubler (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.ReadsNumberField (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.ReadsNumberField.AllAreNumbers (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.Resolve (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.ResolveUncached (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.RestrictsChars (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.Run (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.ShortName (DRagLint.Lint.TaintRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.SinkMatches (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.SlotSummary (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.SourceHit (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.SqlGuardsOf (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.StorageOf (DRagLint.Lint.TaintRules.pas), [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.Sym (DRagLint.Lint.TaintRules.pas), [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.SymbolsNamed (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.TagOwners (DRagLint.Lint.TaintRules.pas), [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.Top (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.UserWritesStatement (DRagLint.Lint.TaintRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.ViaDrops (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.WritersKey (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.WriterSummary (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.WriterTouches (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.ThreadGuard.TThreadGuard.IsPlainArray (DRagLint.Lint.ThreadGuard.pas) ?, [drag-lint]DRagLint.Lint.ThreadGuard.TThreadGuard.IsWindowsCall (DRagLint.Lint.ThreadGuard.pas) ?, [drag-lint]DRagLint.Lint.ThreadGuard.TThreadGuard.QuietForeign (DRagLint.Lint.ThreadGuard.pas) ?, [drag-lint]DRagLint.Lint.ThreadGuard.TThreadGuard.QuietName (DRagLint.Lint.ThreadGuard.pas) ?, [drag-lint]DRagLint.Lint.ThreadGuard.TThreadGuard.QuietRoutine (DRagLint.Lint.ThreadGuard.pas) ?, [drag-lint]DRagLint.Lint.ThreadGuard.TThreadGuard.Watched (DRagLint.Lint.ThreadGuard.pas) ?,
  /// [drag-lint]DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue (DRagLint.Lint.UnusedEnumValue.pas) ?, [drag-lint]DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.BindSetTypes (DRagLint.Lint.UnusedEnumValue.pas) ?, [drag-lint]DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.NameRangeMembers (DRagLint.Lint.UnusedEnumValue.pas) ?, [drag-lint]DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.NotePair (DRagLint.Lint.UnusedEnumValue.pas) ?, [drag-lint]DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.Report (DRagLint.Lint.UnusedEnumValue.pas) ?, [drag-lint]DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.ScanFile (DRagLint.Lint.UnusedEnumValue.pas) ?, [drag-lint]DRagLint.Lint.UnusedEnumValue.IsOrdinalFiller (DRagLint.Lint.UnusedEnumValue.pas) ?, [drag-lint]DRagLint.Lint.UnusedGlobal.CollectUnusedGlobal (DRagLint.Lint.UnusedGlobal.pas) ?, [drag-lint]DRagLint.Lint.UnusedGlobal.CollectUnusedGlobal.IsUsed (DRagLint.Lint.UnusedGlobal.pas) ?,
  /// [drag-lint]DRagLint.Lint.UnusedGlobal.CollectUnusedGlobal.NamedInText (DRagLint.Lint.UnusedGlobal.pas) ?, [drag-lint]DRagLint.Lint.UnusedGlobal.CollectUnusedGlobal.Report (DRagLint.Lint.UnusedGlobal.pas) ?, [drag-lint]DRagLint.Lint.UnusedGlobal.CollectUnusedGlobal.ReportConsts (DRagLint.Lint.UnusedGlobal.pas) ?, [drag-lint]DRagLint.Lint.UsesAudit.KeptPart (DRagLint.Lint.UsesAudit.pas), [drag-lint]DRagLint.Lint.UsesAudit.TUsesAuditor.Create (DRagLint.Lint.UsesAudit.pas) ?, [drag-lint]DRagLint.Lint.UsesAudit.TUsesAuditor.CreditsItsUnit (DRagLint.Lint.UsesAudit.pas) ?, [drag-lint]DRagLint.Lint.UsesAudit.TUsesAuditor.IsExportOfItsUnit (DRagLint.Lint.UsesAudit.pas) ?, [drag-lint]DRagLint.Lint.UsesAudit.TUsesAuditor.SymbolById (DRagLint.Lint.UsesAudit.pas) ?, [drag-lint]DRagLint.Lint.UsesAudit.TUsesAuditor.UnitsDefining (DRagLint.Lint.UsesAudit.pas) ?, [drag-lint]DRagLint.Lint.UsesAudit.TUsesAuditor.UnitsOfRef (DRagLint.Lint.UsesAudit.pas) ?,
  /// [drag-lint]DRagLint.Lint.UsesCertainty.TUsesCertainty.BoundToMember (DRagLint.Lint.UsesCertainty.pas) ?, [drag-lint]DRagLint.Lint.UsesCertainty.TUsesCertainty.ClassifyMovable (DRagLint.Lint.UsesCertainty.pas) ?, [drag-lint]DRagLint.Lint.UsesCertainty.TUsesCertainty.DfmClassesOf (DRagLint.Lint.UsesCertainty.pas) ?, [drag-lint]DRagLint.Lint.UsesCertainty.TUsesCertainty.EffectOf (DRagLint.Lint.UsesCertainty.pas) ?, [drag-lint]DRagLint.Lint.UsesCertainty.TUsesCertainty.HostHasInit (DRagLint.Lint.UsesCertainty.pas) ?, [drag-lint]DRagLint.Lint.UsesCertainty.TUsesCertainty.TLinkGraph.FindUnit.LookUp (DRagLint.Lint.UsesCertainty.pas) ?, [drag-lint]DRagLint.LSP.Completion.EnclosingTypeDescendsFrom (DRagLint.LSP.Completion.pas) ?, [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems/4 (DRagLint.LSP.Completion.pas) ?, [drag-lint]DRagLint.LSP.Completion.TLspCompletion.MakeCompletionItem (DRagLint.LSP.Completion.pas) ?,
  /// [drag-lint]DRagLint.LSP.Feature.CallHierarchy.Incoming (DRagLint.LSP.Feature.CallHierarchy.pas) ?, [drag-lint]DRagLint.LSP.Feature.CallHierarchy.NodeFor (DRagLint.LSP.Feature.CallHierarchy.pas) ?, [drag-lint]DRagLint.LSP.Feature.CallHierarchy.Outgoing (DRagLint.LSP.Feature.CallHierarchy.pas) ?, [drag-lint]DRagLint.LSP.Feature.CallHierarchy.Prepare (DRagLint.LSP.Feature.CallHierarchy.pas) ?, [drag-lint]DRagLint.LSP.Feature.CallHierarchy.TCallNode.Create (DRagLint.LSP.Feature.CallHierarchy.pas) ?, [drag-lint]DRagLint.LSP.Feature.CallHierarchy.TLspCallHierarchyFeature.Handle (DRagLint.LSP.Feature.CallHierarchy.pas) ?, [drag-lint]DRagLint.LSP.Feature.DocumentSymbol.BuildNode (DRagLint.LSP.Feature.DocumentSymbol.pas) ?, [drag-lint]DRagLint.LSP.Feature.DocumentSymbol.NameColumn (DRagLint.LSP.Feature.DocumentSymbol.pas) ?, [drag-lint]DRagLint.LSP.Feature.DocumentSymbol.TLspDocumentSymbolFeature.Handle (DRagLint.LSP.Feature.DocumentSymbol.pas) ?,
  /// [drag-lint]DRagLint.LSP.Feature.DocumentSymbol.Wanted (DRagLint.LSP.Feature.DocumentSymbol.pas) ?, [drag-lint]DRagLint.LSP.Feature.ExecuteCommand.ShowCallers (DRagLint.LSP.Feature.ExecuteCommand.pas) ?, [drag-lint]DRagLint.LSP.Feature.ImplDecl.AddDescendantMethods (DRagLint.LSP.Feature.ImplDecl.pas) ?, [drag-lint]DRagLint.LSP.Feature.ImplDecl.AddInterfaceImplementations (DRagLint.LSP.Feature.ImplDecl.pas) ?, [drag-lint]DRagLint.LSP.Feature.ImplDecl.CollectImplementations (DRagLint.LSP.Feature.ImplDecl.pas) ?, [drag-lint]DRagLint.LSP.Feature.ImplDecl.SymbolUri (DRagLint.LSP.Feature.ImplDecl.pas) ?, [drag-lint]DRagLint.LSP.Feature.ImplDecl.TLspImplDeclFeature.Handle (DRagLint.LSP.Feature.ImplDecl.pas) ?, [drag-lint]DRagLint.LSP.Feature.InlayHint.THintWalker.Lookup (DRagLint.LSP.Feature.InlayHint.pas) ?, [drag-lint]DRagLint.LSP.Feature.SemanticTokens.AddDeclarations (DRagLint.LSP.Feature.SemanticTokens.pas) ?,
  /// [drag-lint]DRagLint.LSP.Feature.TypeDefinition.DeclaredTypeLeaf (DRagLint.LSP.Feature.TypeDefinition.pas) ?, [drag-lint]DRagLint.LSP.Feature.TypeDefinition.LocationOf (DRagLint.LSP.Feature.TypeDefinition.pas) ?, [drag-lint]DRagLint.LSP.Feature.TypeDefinition.TLspTypeDefinitionFeature.Handle (DRagLint.LSP.Feature.TypeDefinition.pas) ?, [drag-lint]DRagLint.LSP.Feature.TypeDefinition.UniqueType (DRagLint.LSP.Feature.TypeDefinition.pas), [drag-lint]DRagLint.LSP.Feature.TypeHierarchy.AddItem (DRagLint.LSP.Feature.TypeHierarchy.pas) ?, [drag-lint]DRagLint.LSP.Feature.TypeHierarchy.IsDirectSubtype (DRagLint.LSP.Feature.TypeHierarchy.pas) ?, [drag-lint]DRagLint.LSP.Feature.TypeHierarchy.Prepare (DRagLint.LSP.Feature.TypeHierarchy.pas) ?, [drag-lint]DRagLint.LSP.Feature.TypeHierarchy.Subtypes (DRagLint.LSP.Feature.TypeHierarchy.pas) ?, [drag-lint]DRagLint.LSP.Feature.TypeHierarchy.Supertypes (DRagLint.LSP.Feature.TypeHierarchy.pas) ?,
  /// [drag-lint]DRagLint.LSP.Feature.TypeHierarchy.TLspTypeHierarchyFeature.Handle (DRagLint.LSP.Feature.TypeHierarchy.pas) ?, [drag-lint]DRagLint.LSP.HierarchyUtil.BuildHierarchyItem (DRagLint.LSP.HierarchyUtil.pas) ?, [drag-lint]DRagLint.LSP.HierarchyUtil.FindItemSymbol (DRagLint.LSP.HierarchyUtil.pas), [drag-lint]DRagLint.LSP.HierarchyUtil.NameCol (DRagLint.LSP.HierarchyUtil.pas) ?, [drag-lint]DRagLint.LSP.Server.CallerNotesOf (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.DeclLineFor (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.DedupAndPreferSource (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.HoverResolvedCallers (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.HoverSetByLines (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.QualifiedKindText (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.AddBoundReferences (DRagLint.LSP.Server.pas) ?,
  /// [drag-lint]DRagLint.LSP.Server.TLSPServer.ComputeDefinition (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.ComputeReferences (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.ComputeWorkspaceSymbols (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.ExceptionFactLines (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas), [drag-lint]DRagLint.LSP.Server.TLSPServer.HandleUsages (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.HandleUsages.GroupFor (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.LocationFromSymbol/1 (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.LocationFromSymbol/2 (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.ResolveSymbolAt (DRagLint.LSP.Server.pas),
  /// [drag-lint]DRagLint.LSP.Server.TLSPServer.SelectDeclaredAt (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.SelectSymbolAt (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLspServerContextAdapter.ResolveSymbolAt (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.MCP.Server.NeighborsText (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.MCP.Server.TMCPServer.DfmCallerSection (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.MCP.Server.TMCPServer.FindCallersText (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.MCP.Server.TMCPServer.FindSymbolsInAll (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.MCP.Server.TMCPServer.FindSymbolsInAll.Add (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.MCP.Server.TMCPServer.FormatSymbols (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.MCP.Server.TMCPServer.FormatSymbolsAsJsonArray (DRagLint.MCP.Server.pas) ?,
  /// [drag-lint]DRagLint.MCP.Server.UsagesText (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.EmitNoReturnExtras (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.FilterConstCandidates (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.FindRoutineSymbolIndex.Names (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.HarvestAttributes (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.HarvestAttributes.IsSameDeclName (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.IsRoutineOwnName (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.MergeImplHeaderNoReturn (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.SameTypeParamCounts (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.SetRoutineImplRange (DRagLint.Parser.Delphi13.pas) ?,
  /// [drag-lint]DRagLint.Parser.Delphi13.SetRoutineImplRange.Waiting (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.StartPastAttributes (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.TV163Collector.Create (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.TWalkState.Create (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.TWalkState.Emit (DRagLint.Parser.Delphi13.pas), [drag-lint]DRagLint.Parser.Delphi13.WalkDeclProc (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.DFM.TDfmState.Create (DRagLint.Parser.DFM.pas) ?, [drag-lint]DRagLint.Parser.DFM.TDfmState.Emit (DRagLint.Parser.DFM.pas), [drag-lint]DRagLint.Parser.Sql.TSqlState.AddSymbol (DRagLint.Parser.Sql.pas), [drag-lint]DRagLint.Parser.Sql.TSqlState.Create (DRagLint.Parser.Sql.pas) ?, [drag-lint]DRagLint.Project.CondSelect.ProjectNamesClear (DRagLint.Project.CondSelect.pas) ?,
  /// [drag-lint]DRagLint.Query.BorderLinks.BorderValuesOf (DRagLint.Query.BorderLinks.pas) ?, [drag-lint]DRagLint.Query.BorderLinks.TBorderReader.ReadSubject (DRagLint.Query.BorderLinks.pas) ?, [drag-lint]DRagLint.Query.BorderView.BorderBranchesOf (DRagLint.Query.BorderView.pas) ?, [drag-lint]DRagLint.Query.BorderView.BorderViewAnswer (DRagLint.Query.BorderView.pas) ?, [drag-lint]DRagLint.Query.Callers.AccessorSymbol (DRagLint.Query.Callers.pas), [drag-lint]DRagLint.Query.Callers.DeclaredAccessors (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.DefaultIndexRefsOf (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.DropRefsThatCannotBeCallers (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.MemberUsersForName (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.MemberUsersForName.AddAccessorRows (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.MemberUsersForName.GatherMember (DRagLint.Query.Callers.pas) ?,
  /// [drag-lint]DRagLint.Query.Callers.MemberUsersForName.GatherProperty (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.ResolvedCallersForName (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.SetterArgWriteEchoes (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.TArgClassifier.Classify (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.TArgClassifier.TargetOf (DRagLint.Query.Callers.pas), [drag-lint]DRagLint.Query.Callers.UsageBucketIn (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.UsageRefsForName (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.WithArgumentUse (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.CallerSites.AddDispatchAndEvents (DRagLint.Query.CallerSites.pas) ?, [drag-lint]DRagLint.Query.CallerSites.CallerSitesOf (DRagLint.Query.CallerSites.pas) ?, [drag-lint]DRagLint.Query.CallPath.ResolveCallPathEndpoint (DRagLint.Query.CallPath.pas) ?,
  /// [drag-lint]DRagLint.Query.CallView.AddForeignCallers (DRagLint.Query.CallView.pas) ?, [drag-lint]DRagLint.Query.CallView.ExternalSubject (DRagLint.Query.CallView.pas), [drag-lint]DRagLint.Query.CallView.FoundSubject (DRagLint.Query.CallView.pas) ?, [drag-lint]DRagLint.Query.CallView.Placed (DRagLint.Query.CallView.pas) ?, [drag-lint]DRagLint.Query.CallView.UsesJson (DRagLint.Query.CallView.pas) ?, [drag-lint]DRagLint.Query.CopyShadow.KeepSymbols (DRagLint.Query.CopyShadow.pas) ?, [drag-lint]DRagLint.Query.CrossImpact.AddDeclarations (DRagLint.Query.CrossImpact.pas) ?, [drag-lint]DRagLint.Query.CrossImpact.AnswerLocalDispatch (DRagLint.Query.CrossImpact.pas) ?, [drag-lint]DRagLint.Query.CrossImpact.AnswerProject (DRagLint.Query.CrossImpact.pas) ?, [drag-lint]DRagLint.Query.CrossImpact.InterfaceNameOf (DRagLint.Query.CrossImpact.pas) ?, [drag-lint]DRagLint.Query.CrossImpact.TargetSymbols (DRagLint.Query.CrossImpact.pas) ?,
  /// [drag-lint]DRagLint.Query.DocCoverage.DocSurface (DRagLint.Query.DocCoverage.pas) ?, [drag-lint]DRagLint.Query.DocCoverage.MakeItem (DRagLint.Query.DocCoverage.pas) ?, [drag-lint]DRagLint.Query.FileCallers.LooseCallsOf (DRagLint.Query.FileCallers.pas) ?, [drag-lint]DRagLint.Query.Flow.Messages.TFlowMessages.MissingName (DRagLint.Query.Flow.Messages.pas) ?, [drag-lint]DRagLint.Query.GroupCallers.TGroupAsker.AddTarget (DRagLint.Query.GroupCallers.pas) ?, [drag-lint]DRagLint.Query.GroupCallers.TGroupAsker.IsWanted (DRagLint.Query.GroupCallers.pas) ?, [drag-lint]DRagLint.Query.GroupCallers.TGroupAsker.SymbolsNamed (DRagLint.Query.GroupCallers.pas) ?, [drag-lint]DRagLint.Query.HandlerNotes.THandlerNotes.NoteFor (DRagLint.Query.HandlerNotes.pas) ?, [drag-lint]DRagLint.Query.HappensBefore.Intra.FindDefProc (DRagLint.Query.HappensBefore.Intra.pas) ?, [drag-lint]DRagLint.Query.HappensBefore.Roots.ReturnsValue (DRagLint.Query.HappensBefore.Roots.pas) ?,
  /// [drag-lint]DRagLint.Query.HappensBefore.Roots.THbEscapeClassifier.DeclaredClassOf (DRagLint.Query.HappensBefore.Roots.pas) ?, [drag-lint]DRagLint.Query.HappensBefore.Roots.THbEscapeClassifier.FileIdOf (DRagLint.Query.HappensBefore.Roots.pas) ?, [drag-lint]DRagLint.Query.HappensBefore.Roots.THbEscapeClassifier.IsCallRefAt (DRagLint.Query.HappensBefore.Roots.pas) ?, [drag-lint]DRagLint.Query.HappensBefore.Roots.THbEscapeClassifier.IsExportedByClause (DRagLint.Query.HappensBefore.Roots.pas) ?, [drag-lint]DRagLint.Query.HappensBefore.Roots.THbEscapeClassifier.LoadAnswers (DRagLint.Query.HappensBefore.Roots.pas) ?, [drag-lint]DRagLint.Query.HappensBefore.Roots.THbEscapeClassifier.MemberClassOf (DRagLint.Query.HappensBefore.Roots.pas) ?, [drag-lint]DRagLint.Query.HappensBefore.Roots.THbEscapeClassifier.ParentClassOf (DRagLint.Query.HappensBefore.Roots.pas), [drag-lint]DRagLint.Query.HappensBefore.Roots.THbEscapeClassifier.ScanCallers (DRagLint.Query.HappensBefore.Roots.pas) ?,
  /// [drag-lint]DRagLint.Query.HoverModel.AssembleHover (DRagLint.Query.HoverModel.pas) ?, [drag-lint]DRagLint.Query.HoverModel.AttachHoverSetBy (DRagLint.Query.HoverModel.pas) ?, [drag-lint]DRagLint.Query.ImplementorCounts.TImplementorCounter.AnswerOf (DRagLint.Query.ImplementorCounts.pas) ?, [drag-lint]DRagLint.Query.ImplementorCounts.TImplementorCounter.Create (DRagLint.Query.ImplementorCounts.pas) ?, [drag-lint]DRagLint.Query.Implementors.AddLibrary (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Query.Implementors.AddSitesOf (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Query.Implementors.AncestorIs (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Query.Implementors.AnswerFor (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Query.Implementors.ClassifyHow (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Query.Implementors.DelegatingPropertyOf (DRagLint.Query.Implementors.pas),
  /// [drag-lint]DRagLint.Query.Implementors.HasInterface (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Query.Implementors.ImplementingClassesOf (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Query.Implementors.ImplementingClassesOfCtx (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Query.Implementors.ImplementingMethodsOf (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Query.Implementors.KindText (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Query.Implementors.OverridesInto (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Query.Implementors.ParentClassOf (DRagLint.Query.Implementors.pas), [drag-lint]DRagLint.Query.Implementors.Reportable (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Query.Implementors.ReportClass (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Query.Implementors.ReportImplementor (DRagLint.Query.Implementors.pas) ?,
  /// [drag-lint]DRagLint.Query.Implementors.ReportInterface (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Query.Implementors.ReportMember (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Query.Implementors.TargetCandidates (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Query.Implementors.TCtx.FilePathOf (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Query.ProjectNotes.FindProjectBuilds (DRagLint.Query.ProjectNotes.pas) ?, [drag-lint]DRagLint.Query.ProjectNotes.NewBuild (DRagLint.Query.ProjectNotes.pas) ?, [drag-lint]DRagLint.Query.ProjectNotes.SymbolInFile (DRagLint.Query.ProjectNotes.pas), [drag-lint]DRagLint.Query.Regions.EnclosingRoutine (DRagLint.Query.Regions.pas) ?, [drag-lint]DRagLint.Query.Regions.SymbolsInRegion (DRagLint.Query.Regions.pas) ?, [drag-lint]DRagLint.Query.UsageScope.BindUsageAt (DRagLint.Query.UsageScope.pas) ?, [drag-lint]DRagLint.Query.UsageScope.BoundUsageRefs (DRagLint.Query.UsageScope.pas) ?,
  /// [drag-lint]DRagLint.Query.UsageScope.DeclBinding (DRagLint.Query.UsageScope.pas) ?, [drag-lint]DRagLint.Refactor.DeadCode.TDeadCodeFinder.Find (DRagLint.Refactor.DeadCode.pas) ?, [drag-lint]DRagLint.Refactor.DeadCode.TDeadCodeFinder.RenderText (DRagLint.Refactor.DeadCode.pas) ?, [drag-lint]DRagLint.Refactor.DocStub.TDocStubGenerator.Generate (DRagLint.Refactor.DocStub.pas) ?, [drag-lint]DRagLint.Refactor.EnumHelper.TEnumHelperRefactoring.Resolve (DRagLint.Refactor.EnumHelper.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.ShadowReason (DRagLint.Refactor.MultiProjectRename.pas), [drag-lint]DRagLint.Refactor.NamingFix.BuildNamingTargets (DRagLint.Refactor.NamingFix.pas) ?, [drag-lint]DRagLint.Refactor.NamingFix.DeclaredInFile (DRagLint.Refactor.NamingFix.pas) ?, [drag-lint]DRagLint.Refactor.NamingFix.LocalFieldPrefixReason.HiddenMember (DRagLint.Refactor.NamingFix.pas) ?, [drag-lint]DRagLint.Refactor.NamingFix.NamingCandidates (DRagLint.Refactor.NamingFix.pas) ?,
  /// [drag-lint]DRagLint.Refactor.NamingFix.ResolveAccessor (DRagLint.Refactor.NamingFix.pas), [drag-lint]DRagLint.Refactor.NamingFix.ResolveSymbolAt (DRagLint.Refactor.NamingFix.pas), [drag-lint]DRagLint.Refactor.Rename.DfmBindingBelongsTo (DRagLint.Refactor.Rename.pas) ?, [drag-lint]DRagLint.Refactor.Rename.DfmRootSymbol (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.Rename.IsDeclaredInRoutine (DRagLint.Refactor.Rename.pas) ?, [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.BinaryDfmReason (DRagLint.Refactor.Rename.pas) ?, [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.Build (DRagLint.Refactor.Rename.pas) ?, [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.ConflictReason (DRagLint.Refactor.Rename.pas) ?, [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.NotFoundHint (DRagLint.Refactor.Rename.pas) ?, [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.SkippedDfmNotes (DRagLint.Refactor.Rename.pas) ?,
  /// [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.UnresolvedCandidateNotes (DRagLint.Refactor.Rename.pas) ?, [drag-lint]DRagLint.Refactor.Rename.UnresolvedCandidates (DRagLint.Refactor.Rename.pas) ?, [drag-lint]DRagLint.Refactor.TestStub.ResolveTarget (DRagLint.Refactor.TestStub.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.TFindUnitRefactoring.Build/8 (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.TSafeDeleteRefactoring.Build (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.UnitDirectives.HiddenInInterface (DRagLint.Refactor.UnitDirectives.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.BuildClosure (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.BuildClosure.AddHelpers (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.BuildClosure.AddHelpers.Offer (DRagLint.Refactor.Unwith.pas) ?,
  /// [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.BuildClosure.AddMember (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.BuildClosure.AddMembersOf (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.BuildClosure.FindLibClass (DRagLint.Refactor.Unwith.pas), [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.BuildClosure.VisibilityProblem (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.BuildClosure.Visit (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.CastType (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.CheckTargetStable.BackingField (DRagLint.Refactor.Unwith.pas), [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.FieldWriter (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.TypeHasConditional (DRagLint.Refactor.Unwith.pas) ?,
  /// [drag-lint]DRagLint.Report.CodeLists.TCodeListReader.AddVarParam (DRagLint.Report.CodeLists.pas) ?, [drag-lint]DRagLint.Report.ComponentCode.IsUnitLevel (DRagLint.Report.ComponentCode.pas) ?, [drag-lint]DRagLint.Report.ComponentCode.TCodeReader.ClassSymbol (DRagLint.Report.ComponentCode.pas), [drag-lint]DRagLint.Report.ComponentCode.TCodeReader.Create (DRagLint.Report.ComponentCode.pas) ?, [drag-lint]DRagLint.Report.ComponentCode.TCodeReader.SymbolOf (DRagLint.Report.ComponentCode.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.AncestorImplementingIInterface (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.CallRefusal (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.DeclaredVisibility (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.EnclosingTypeOf (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.FinalStateSeen (DRagLint.Report.CycleEdge.pas) ?,
  /// [drag-lint]DRagLint.Report.CycleEdge.NameIsTheRoutine (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.PlanRoutineInversion (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.PointerHider (DRagLint.Report.CycleEdge.pas), [drag-lint]DRagLint.Report.CycleEdge.ShadowRefusal (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.SignatureMayWrite (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.SignatureRefusal (DRagLint.Report.CycleEdge.pas), [drag-lint]DRagLint.Report.CycleEdge.SignatureTypes (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TEdgeComposer.ClassesOfRef (DRagLint.Report.CycleEdge.pas), [drag-lint]DRagLint.Report.CycleEdge.TEdgeComposer.CollectClasses (DRagLint.Report.CycleEdge.pas), [drag-lint]DRagLint.Report.CycleEdge.TEdgeComposer.HoldsMember (DRagLint.Report.CycleEdge.pas) ?,
  /// [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.AddLeafUse (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.AddNestedLeafUse (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.CarriedMethodOf (DRagLint.Report.CycleEdge.pas), [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.CheckMembers (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.CheckMethod (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.CheckMethods (DRagLint.Report.CycleEdge.pas), [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.CheckTypeDecls (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.Create (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.GetterReusable (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.HardCastWhat (DRagLint.Report.CycleEdge.pas) ?,
  /// [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.IndexedPropertyOk (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.InheritedWhy (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.IsCallOnNamedInterface (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.LocalDeclOf (DRagLint.Report.CycleEdge.pas), [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.LocalUseWhy (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.MemberOf (DRagLint.Report.CycleEdge.pas), [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.MemberShapeWhy (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.ReceiverType (DRagLint.Report.CycleEdge.pas), [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.RefRefusal (DRagLint.Report.CycleEdge.pas), [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.Stored (DRagLint.Report.CycleEdge.pas) ?,
  /// [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.BindBare (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.Child (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.Create (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.Finish (DRagLint.Report.CycleEdge.pas), [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.IsLocal (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.Sym (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.TakeBareRef (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.TakeCastMembers (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.TakeClassMemberAccess (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.TakeReceiverRef (DRagLint.Report.CycleEdge.pas) ?,
  /// [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.TargetKeys (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.TopLevel (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TTypeIndex.FindFrom (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleHubSurface.THubSurfacePlanner.AncestorMember (DRagLint.Report.CycleHubSurface.pas), [drag-lint]DRagLint.Report.CycleHubSurface.THubSurfacePlanner.CollectKeepers (DRagLint.Report.CycleHubSurface.pas) ?, [drag-lint]DRagLint.Report.CycleHubSurface.THubSurfacePlanner.Create (DRagLint.Report.CycleHubSurface.pas) ?, [drag-lint]DRagLint.Report.CycleHubSurface.THubSurfacePlanner.FindHubSymbols (DRagLint.Report.CycleHubSurface.pas), [drag-lint]DRagLint.Report.CycleHubSurface.THubSurfacePlanner.IsWithoutInterfaces (DRagLint.Report.CycleHubSurface.pas) ?, [drag-lint]DRagLint.Report.CycleHubSurface.THubSurfacePlanner.MemberOf (DRagLint.Report.CycleHubSurface.pas) ?,
  /// [drag-lint]DRagLint.Report.CycleHubSurface.THubSurfacePlanner.ProjectAncestorMember (DRagLint.Report.CycleHubSurface.pas), [drag-lint]DRagLint.Report.CycleHubSurface.THubSurfacePlanner.ReleaseFrees (DRagLint.Report.CycleHubSurface.pas) ?, [drag-lint]DRagLint.Report.CycleHubSurface.THubSurfacePlanner.RoutineOf (DRagLint.Report.CycleHubSurface.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.CycleSymbolsByExactName (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.CycleSymbolsByFile (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.DeclarationText (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.RefCountedNote (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.RoutineAt (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.AddCompanions (DRagLint.Report.CyclePlan.pas) ?,
  /// [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.AncestorRefusal (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.ApplyIncludeRefusals (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.BaseCut (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.BindName (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.BodyRanges (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.BuildBase (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.CachedChildByName (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.CachedSymbolById (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.Classify (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.Create (DRagLint.Report.CyclePlan.pas) ?,
  /// [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.CtorTypeWhy (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.FieldSiteRefusal (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.FindCtor (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.GetSym (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.IncludeDeclSite (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.IncludeDeclWhy (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.InheritedVisibility (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.IsDeclOnly (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.IsLocalName (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.IsMovedFor (DRagLint.Report.CyclePlan.pas) ?,
  /// [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.LexicalUseOf (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.MetaclassTypeUnit (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.NextAncestor (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.NotePulledBy (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.ObjSlotRefusal (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.OwnerOf (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.ParamBodyRefusal (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.ProbeInversionMoves (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.ProvedUnneeded (DRagLint.Report.CyclePlan.pas) ?,
  /// [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.PullMembers (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.PullMembers.FieldNamed (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.PullMembers.Pull (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.PullMembers.PullAccessors (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.QualifiedGlobals (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.SettleIfaceName (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.SettleInversionNames (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.TakeCtor (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.TryAdd (DRagLint.Report.CyclePlan.pas) ?,
  /// [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.UsedMemberNames (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCycleReadMemo.Create (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCycleReadMemo.SymbolsByExactName (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCycleReadMemo.SymbolsByFile (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.OutEffect.EffectOfName (DRagLint.Report.OutEffect.pas) ?, [drag-lint]DRagLint.Report.OutEffect.EffectOfRecord (DRagLint.Report.OutEffect.pas) ?, [drag-lint]DRagLint.Report.RCallTree.BuildForwardCallTree.Expand (DRagLint.Report.RCallTree.pas) ?, [drag-lint]DRagLint.Report.RCallTree.BuildReverseCallTree.Expand (DRagLint.Report.RCallTree.pas) ?, [drag-lint]DRagLint.Report.RoutineHistory.HoverHistoryLines (DRagLint.Report.RoutineHistory.pas) ?, [drag-lint]DRagLint.Resolver.TypeAt.BindFromIndexedRef (DRagLint.Resolver.TypeAt.pas) ?,
  /// [drag-lint]DRagLint.Resolver.TypeAt.DefaultPropertyOf (DRagLint.Resolver.TypeAt.pas), [drag-lint]DRagLint.Resolver.TypeAt.EnclosingType (DRagLint.Resolver.TypeAt.pas), [drag-lint]DRagLint.Resolver.TypeAt.FindGenericBaseAnywhere (DRagLint.Resolver.TypeAt.pas), [drag-lint]DRagLint.Resolver.TypeAt.FindMemberAcrossStores (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]DRagLint.Resolver.TypeAt.FindReceiverType (DRagLint.Resolver.TypeAt.pas), [drag-lint]DRagLint.Resolver.TypeAt.FindReceiverType.TypeOfMember (DRagLint.Resolver.TypeAt.pas), [drag-lint]DRagLint.Resolver.TypeAt.FindTypeByText (DRagLint.Resolver.TypeAt.pas), [drag-lint]DRagLint.Resolver.TypeAt.FindTypeWithMembers (DRagLint.Resolver.TypeAt.pas), [drag-lint]DRagLint.Resolver.TypeAt.FindTypeWithMembersAnywhere (DRagLint.Resolver.TypeAt.pas), [drag-lint]DRagLint.Resolver.TypeAt.HasSeveralArities (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]DRagLint.Resolver.TypeAt.IsUnitLevelName (DRagLint.Resolver.TypeAt.pas) ?,
  /// [drag-lint]DRagLint.Resolver.TypeAt.ResolveBareName (DRagLint.Resolver.TypeAt.pas), [drag-lint]DRagLint.Resolver.TypeAt.ResolveBareName.Take (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]DRagLint.Resolver.TypeAt.ResolveMemberOnType (DRagLint.Resolver.TypeAt.pas), [drag-lint]DRagLint.Resolver.TypeAt.RoutineScopeChain (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]DRagLint.Resolver.TypeAt.SharedQNameReason (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]DRagLint.Resolver.TypeAt.SymbolsBoundAt (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]DRagLint.Resolver.TypeAt.SymbolsNamedAt (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]DRagLint.Resolver.TypeAt.TTypeAtResolver.CollectMembers (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]DRagLint.Resolver.TypeAt.TTypeAtResolver.CollectMembers.AddUnique (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]DRagLint.Resolver.TypeAt.TTypeAtResolver.Resolve/4 (DRagLint.Resolver.TypeAt.pas),
  /// [drag-lint]DRagLint.Resolver.TypeAt.TTypeAtResolver.ResolveMemberScope (DRagLint.Resolver.TypeAt.pas), [drag-lint]DRagLint.Resolver.TypeAt.TTypeAtResolver.ResolveRenameTarget (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]DRagLint.Resolver.TypeAt.VisibleFromScope (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]DRagLint.Site.OtherSets.IsUnit (DRagLint.Site.OtherSets.pas) ?, [drag-lint]DRagLint.Site.OtherSets.TSiteOtherSets.Create (DRagLint.Site.OtherSets.pas) ?, [drag-lint]DRagLint.Site.OtherSets.TSiteOtherSets.FindLibraryUnit (DRagLint.Site.OtherSets.pas), [drag-lint]DRagLint.Site.OtherSets.TSiteOtherSets.HelpUrl (DRagLint.Site.OtherSets.pas) ?, [drag-lint]DRagLint.Site.OtherSets.TSiteOtherSets.LibraryHas (DRagLint.Site.OtherSets.pas) ?, [drag-lint]DRagLint.Site.OtherSets.TSiteOtherSets.QualifiedUrl (DRagLint.Site.OtherSets.pas) ?, [drag-lint]DRagLint.Site.OtherSets.TSiteOtherSets.ScopedUrl (DRagLint.Site.OtherSets.pas) ?,
  /// [drag-lint]DRagLint.Site.OtherSets.TSiteOtherSets.UnitUrl (DRagLint.Site.OtherSets.pas) ?, [drag-lint]DRagLint.Storage.SQLite.FilterCandidatesByArity (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.PickAncestorCandidateByScope (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.PickAncestorCandidateByScope.CollapseIdenticalCopies (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.PreferArity (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.ReadSymbolFromQuery (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.SymbolBoundDigest (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.SymbolPosDigest (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TRawStatement.ReadRow (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TRawStatement.SymbolRows (DRagLint.Storage.SQLite.pas) ?,
  /// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.BeginPassReadMemo (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.BindAliasAncestors (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.BindSymbolParams (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.Create (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindAllChildSymbols (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindByDocContains (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindByDocTag (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindByName (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindByNameLike (DRagLint.Storage.SQLite.pas) ?,
  /// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindChildSymbolByName (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindChildSymbols (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindContainingSymbol (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindEnclosingRoutineByImpl (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindEventHandlersForForm (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindParamAndLocalBriefs (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindPropertyFillCandidates (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolByExactNameAnywhere (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsByExactName (DRagLint.Storage.SQLite.pas) ?,
  /// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsByFile (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsByKind (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsByNameAnyCase (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsByNameOfKinds (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsByNameOfKinds.AnyCaseRows (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsByNameOfKinds.ExactRows (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsByNameOfKinds.Filtered (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsByPrefix (DRagLint.Storage.SQLite.pas) ?,
  /// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsByQualifiedName (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsFuzzy (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsWithFacts (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsWithNoCallers (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindUndocumented (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FoldStubs (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetClassSurface (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetIncludeTopLevelSymbols (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetSymbolById (DRagLint.Storage.SQLite.pas),
  /// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetSymbolSlice (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetTransitiveAncestors (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetTypeCandidates (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetUnitLevelRoutines (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetUnitLevelValueDecls (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.KeepNameAnswers (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.LateAncestor (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ListDocumentedSymbols (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.PassSymbolById (DRagLint.Storage.SQLite.pas) ?,
  /// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.PickTypeByName (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.PickTypeByName.IsStub (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.PickTypeByName.PickCandidate (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.RawSymbolRows (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ReadByName (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ReadByName.CollectAnyCase (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ReadByName.KeepQualifiedSuffix (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.RebuildInitDeps.DeclaredUnit (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveAncestry (DRagLint.Storage.SQLite.pas),
  /// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveHelpers (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveTypeCategoryDepth (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveTypeNameToClass (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveTypeSymbolId (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.TypeCandidateIds (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.UpsertSymbol (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSymbolClaimMap.NewKey (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSymbolClaimMap.NoteEmitted (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.WithoutForwardRows (DRagLint.Storage.SQLite.pas) ?,
  /// [drag-lint]DRagLint.Symbol.Describe.DescribeDeclaredType (DRagLint.Symbol.Describe.pas) ?, [drag-lint]DRagLint.Symbol.Describe.DescribeTypeKind (DRagLint.Symbol.Describe.pas) ?, [drag-lint]DRagLint.Symbol.Describe.EnumMembersPreview (DRagLint.Symbol.Describe.pas) ?, [drag-lint]DRagLint.V151.CMP.TCmpRun.OwnsRefCount (DRagLint.V151.CMP.pas) ?, [drag-lint]DRagLint.V151.DFMA.Support.ClassChain.FromStore (DRagLint.V151.DFMA.Support.pas) ?, [drag-lint]DRagLint.V151.DFMA.Support.IsProjectClass (DRagLint.V151.DFMA.Support.pas) ?, [drag-lint]DRagLint.V151.DFMA.Support.UniqueClass (DRagLint.V151.DFMA.Support.pas), [drag-lint]DRagLint.V151.DFMA.UnitOfModule (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.EXC.Support.TExcRun.StoreLifeAbove.Declares (DRagLint.V151.EXC.Support.pas) ?, [drag-lint]DRagLint.V151.EXC.Support.TExcRun.StoreLifeAbove.NoneIsCreate (DRagLint.V151.EXC.Support.pas) ?, [drag-lint]DRagLint.V151.EXC.Support.TExcRun.StoreLifeFrom (DRagLint.V151.EXC.Support.pas) ?,
  /// [drag-lint]DRagLint.V151.EXC.Support.TExcRun.StoreMember (DRagLint.V151.EXC.Support.pas) ?, [drag-lint]DRagLint.V151.MEM.Support.TMemRun.CanHoldPointer (DRagLint.V151.MEM.Support.pas) ?, [drag-lint]DRagLint.V151.MEM.Support.TMemRun.CheckRoutineLeaks.WrapsIntoResult (DRagLint.V151.MEM.Support.pas) ?, [drag-lint]DRagLint.V151.MEM.Support.TMemRun.ManagedFieldsOf (DRagLint.V151.MEM.Support.pas) ?, [drag-lint]DRagLint.V151.MEM.Support.TMemRun.ManagedPathsOf.TypeOfField (DRagLint.V151.MEM.Support.pas) ?, [drag-lint]DRagLint.V151.MEM.Support.TMemRun.StoreTypeManaged (DRagLint.V151.MEM.Support.pas) ?, [drag-lint]DRagLint.V151.MEM.Support.TMemRun.StoreTypeManaged.Verdict (DRagLint.V151.MEM.Support.pas) ?, [drag-lint]DRagLint.V151.OO.MayBeOneInterface (DRagLint.V151.OO.pas) ?, [drag-lint]DRagLint.V151.OO.MayBeOneInterface.MethodsOf (DRagLint.V151.OO.pas) ?, [drag-lint]DRagLint.V151.OO.TV151OORules.CheckProject (DRagLint.V151.OO.pas) ?,
  /// [drag-lint]DRagLint.V151.TYP.Support.TTypScan.ParamIsInterfaceInAll (DRagLint.V151.TYP.Support.pas) ?, [drag-lint]DRagLint.V151.TYP.Support.TTypScan.TypeKind (DRagLint.V151.TYP.Support.pas) ?, [drag-lint]DRagLint.V152.APP2.Support.BodyShowsDialog (DRagLint.V152.APP2.Support.pas) ?, [drag-lint]DRagLint.V152.APP2.Support.CollectSeeds (DRagLint.V152.APP2.Support.pas) ?, [drag-lint]DRagLint.V152.APP2.Support.IsServiceMethod (DRagLint.V152.APP2.Support.pas) ?, [drag-lint]DRagLint.V152.APP2.Support.TReachMemo.EntryAt (DRagLint.V152.APP2.Support.pas) ?, [drag-lint]DRagLint.V152.APP2.Support.TReachMemo.FindBuilds (DRagLint.V152.APP2.Support.pas) ?, [drag-lint]DRagLint.V152.APP2.Support.TReachMemo.OwnerClassOf (DRagLint.V152.APP2.Support.pas) ?, [drag-lint]DRagLint.V152.ATLB.Support.AncestorName (DRagLint.V152.ATLB.Support.pas) ?, [drag-lint]DRagLint.V152.ATLB.Support.CollectInterface (DRagLint.V152.ATLB.Support.pas) ?,
  /// [drag-lint]DRagLint.V152.ATLB.Support.FindClassType (DRagLint.V152.ATLB.Support.pas) ?, [drag-lint]DRagLint.V152.ATLB.Support.FindType (DRagLint.V152.ATLB.Support.pas), [drag-lint]DRagLint.V152.ATLB.Support.HasExemptDirective (DRagLint.V152.ATLB.Support.pas) ?, [drag-lint]DRagLint.V152.ATLB.Support.InterfaceNamesOf (DRagLint.V152.ATLB.Support.pas) ?, [drag-lint]DRagLint.V152.ATLB.Support.IsStrictDescendant (DRagLint.V152.ATLB.Support.pas) ?, [drag-lint]DRagLint.V152.ATLB.Support.MemberNamesOf (DRagLint.V152.ATLB.Support.pas) ?, [drag-lint]DRagLint.V152.ATLB.Support.TDebugDisplayCheck.Check (DRagLint.V152.ATLB.Support.pas) ?, [drag-lint]DRagLint.V152.ATLB.Support.TightTarget (DRagLint.V152.ATLB.Support.pas), [drag-lint]DRagLint.V152.ATLB.Support.TMemberPrivacy.Find (DRagLint.V152.ATLB.Support.pas) ?, [drag-lint]DRagLint.V152.ATLB.Support.TMemberPrivacy.FindTighter (DRagLint.V152.ATLB.Support.pas) ?, [drag-lint]DRagLint.V152.ATLB.Support.UniqueType (DRagLint.V152.ATLB.Support.pas),
  /// [drag-lint]DRagLint.V152.ATLB.Support.UsedOutsideOwnClass (DRagLint.V152.ATLB.Support.pas) ?, [drag-lint]DRagLint.V152.DOCPOL.MakeFinding (DRagLint.V152.DOCPOL.pas) ?, [drag-lint]DRagLint.V152.DOCPOL.TV152DOCPOLRules.CheckFile (DRagLint.V152.DOCPOL.pas) ?, [drag-lint]DRagLint.V152.PROJ2.Support.FindUnitsUsedByNoUnit (DRagLint.V152.PROJ2.Support.pas) ?, [drag-lint]DRagLint.V152.PROJ2.Support.FindUnlistedClosureOutsideRoots (DRagLint.V152.PROJ2.Support.pas) ?, [drag-lint]DRagLint.V152.PROJ2.Support.RegistersInContainer (DRagLint.V152.PROJ2.Support.pas) ?, [drag-lint]DRagLint.V152.PROJ2.Support.SiblingFormPath (DRagLint.V152.PROJ2.Support.pas) ?, [drag-lint]DRagLint.V152.UNCONN.Support.FormFieldId (DRagLint.V152.UNCONN.Support.pas) ?, [drag-lint]DRagLint.V152.UNCONN.Support.UcControlsReferenced (DRagLint.V152.UNCONN.Support.pas) ?, [drag-lint]DRagLint.V154.EXPR.Decided.TReader.MayBeCall (DRagLint.V154.EXPR.Decided.pas) ?,
  /// [drag-lint]DRagLint.V154.EXPR.Decided.TReader.Meant (DRagLint.V154.EXPR.Decided.pas) ?, [drag-lint]DRagLint.V154.EXPR.Decided.TReader.StoreSays (DRagLint.V154.EXPR.Decided.pas) ?, [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.CheckConstant (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.CheckVarParam (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.ClassLike (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.HasEnumLabels.IsEnumValue (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.HeirHasInterfaces (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.IndexedNeverReturns (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.InSight (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.ManagedAlias (DRagLint.V154.FLOW.Support.pas) ?,
  /// [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.ManagedName (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.MemberOnlyRead (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.MethodFixed (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.RecordType (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.RoutineSymbol (DRagLint.V154.FLOW.Support.pas), [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.SignatureFixed (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]DRagLint.V154.ParamModes.V154RoutineParams (DRagLint.V154.ParamModes.pas) ?, [drag-lint]DRagLint.V156.FACTA.Support.TNoReturnFacts.DeclOnlyNoReturn (DRagLint.V156.FACTA.Support.pas) ?, [drag-lint]DRagLint.V156.FACTA.Support.TNoReturnFacts.ImplHeaderNoReturn (DRagLint.V156.FACTA.Support.pas) ?, [drag-lint]DRagLint.V156.FACTA.Support.TNoReturnFacts.LibraryNeverReturns (DRagLint.V156.FACTA.Support.pas) ?,
  /// [drag-lint]DRagLint.V156.FACTA.Support.TNoReturnFacts.NameNeverReturns (DRagLint.V156.FACTA.Support.pas) ?, [drag-lint]DRagLint.V156.FACTA.Support.TNoReturnRun.CompilerKnowsDirective (DRagLint.V156.FACTA.Support.pas) ?, [drag-lint]DRagLint.V156.FACTA.Support.TNoReturnRun.IsDeclaredNoReturn (DRagLint.V156.FACTA.Support.pas) ?, [drag-lint]DRagLint.V156.FACTA.Support.TNoReturnRun.MayBeMarked (DRagLint.V156.FACTA.Support.pas) ?, [drag-lint]DRagLint.V156.MEMA.Support.TMemaRun.StoreKind (DRagLint.V156.MEMA.Support.pas) ?, [drag-lint]DRagLint.V156.MEMB.Support.TMembRun.Callee (DRagLint.V156.MEMB.Support.pas), [drag-lint]DRagLint.V156.MEMB.Support.TMembRun.CalleeOnlyReads (DRagLint.V156.MEMB.Support.pas) ?, [drag-lint]DRagLint.V156.MEMB.Support.TMembRun.CheckCall (DRagLint.V156.MEMB.Support.pas) ?, [drag-lint]DRagLint.V156.MEMB.Support.TMembRun.CheckFresh (DRagLint.V156.MEMB.Support.pas) ?, [drag-lint]DRagLint.V156.MEMB.Support.TMembRun.CountsItself (DRagLint.V156.MEMB.Support.pas) ?,
  /// [drag-lint]DRagLint.V156.OOA1.Support.CheckAmbiguousUnitReference (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.HasMemberNamed (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.IsBenignGroup (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.TNarrowScan.SourceIsPlainValue (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.TypeWidth (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.UnitLevelDecls (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]DRagLint.V156.OOB1.Support.IsPrivateField (DRagLint.V156.OOB1.Support.pas) ?, [drag-lint]DRagLint.V156.OOB1.Support.TOOB1Checks.FieldsCouldBeLocal (DRagLint.V156.OOB1.Support.pas) ?, [drag-lint]DRagLint.V156.TAINTEXC.TExcRun.AddHit (DRagLint.V156.TAINTEXC.pas) ?, [drag-lint]DRagLint.V156.TAINTEXC.TExcRun.CollectHits (DRagLint.V156.TAINTEXC.pas),
  /// [drag-lint]DRagLint.V164.NOUI.Support.TNoUiPath.Run (DRagLint.V164.NOUI.Support.pas), [drag-lint]DRagLint.V165.EnumRules.TEnumRulesScan.IsKnownEnum (DRagLint.V165.EnumRules.pas) ?, [drag-lint]DRagLint.V165.RCD.CreateHandlers (DRagLint.V165.RCD.pas) ?, [drag-lint]DRagLint.V166.VariantPunning.TVrpRun.ReadCandidates (DRagLint.V166.VariantPunning.pas) ?, [drag-lint]DRagLint.V167.RCF3.UnitExports (DRagLint.V167.RCF3.pas) ?, [drag-lint]DRagLint.V167.RCG4.TGuardRun.HasSymbol (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V169.RcH1.TRcH1Scope.Create (DRagLint.V169.RcH1.pas) ?, [drag-lint]DRagLint.V169.RcH2.TRcH2Locals.Create (DRagLint.V169.RcH2.pas) ?, [drag-lint]DRagLint.V171.LocalTime.TLocalTimeScan.BareNowIsClock (DRagLint.V171.LocalTime.pas) ?, [drag-lint]DRagLint.V171.LocalTime.TLocalTimeScan.CollectFields (DRagLint.V171.LocalTime.pas) ?, [drag-lint]DRagLint.V171.LocalTime.TLocalTimeScan.Create (DRagLint.V171.LocalTime.pas) ?,
  /// [drag-lint]DRagLint.V171.RuleRes.TResScan.Create (DRagLint.V171.RuleRes.pas) ?, [drag-lint]DRagLint.V171.RuleRes.TResScan.GatherFields (DRagLint.V171.RuleRes.pas) ?, [drag-lint]DRagLint.V171.RuleRes.TResScan.OnlyClassesNamed.Ask (DRagLint.V171.RuleRes.pas) ?, [drag-lint]DRagLint.V171.RuleRes.TResScan.ParamReplaced (DRagLint.V171.RuleRes.pas) ?, [drag-lint]DRagLint.V171.RuleRes.TResScan.SeesUnitOf (DRagLint.V171.RuleRes.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2AllocRun.FieldType (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.CallersOf (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.CheckedBefore (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.CollectActions (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.HasCheckAttribute (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.OpenPath (DRagLint.V200.RuleSec2.pas) ?,
  /// [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.RefsOf (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.Run (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V210.Ast.TV210Unit.Create (DRagLint.V210.Ast.pas) ?, [drag-lint]DRagLint.V210.Ast.TV210Unit.LoadSymbols (DRagLint.V210.Ast.pas) ?, [drag-lint]DRagLint.V210.Ast.TV210Unit.Target (DRagLint.V210.Ast.pas), [drag-lint]DRagLint.V210.Ast.V210Implementation (DRagLint.V210.Ast.pas) ?, [drag-lint]DRagLint.V210.BugShape.Support.TBugShapeUnit.IsConstantName (DRagLint.V210.BugShape.Support.pas) ?, [drag-lint]DRagLint.V210.DefaultArgument.CalledRoutine (DRagLint.V210.DefaultArgument.pas), [drag-lint]DRagLint.V210.DefaultArgument.CheckDefaultArgument (DRagLint.V210.DefaultArgument.pas) ?, [drag-lint]DRagLint.V210.DroppedFresh.TFreshScan.BuildsForCaller (DRagLint.V210.DroppedFresh.pas) ?, [drag-lint]DRagLint.V210.DroppedFresh.TFreshScan.HandsOn (DRagLint.V210.DroppedFresh.pas) ?,
  /// [drag-lint]DRagLint.V210.DroppedFresh.TFreshScan.KeepsIt (DRagLint.V210.DroppedFresh.pas) ?, [drag-lint]DRagLint.V210.DroppedFresh.TFreshScan.Run (DRagLint.V210.DroppedFresh.pas) ?, [drag-lint]DRagLint.V210.EmptyMessage.IsPlainInIndex (DRagLint.V210.EmptyMessage.pas) ?, [drag-lint]DRagLint.V210.EqualsRules.HasOwnEquals (DRagLint.V210.EqualsRules.pas) ?, [drag-lint]DRagLint.V210.EvalOrder.FilledOnce (DRagLint.V210.EvalOrder.pas) ?, [drag-lint]DRagLint.V210.EvalOrder.IsIndexedAccessor (DRagLint.V210.EvalOrder.pas) ?, [drag-lint]DRagLint.V210.EvalOrder.TOrderScan.CallEffect (DRagLint.V210.EvalOrder.pas) ?, [drag-lint]DRagLint.V210.EvalOrder.TOrderScan.OfCall (DRagLint.V210.EvalOrder.pas) ?, [drag-lint]DRagLint.V210.EvalOrder.TOrderScan.OfIdent (DRagLint.V210.EvalOrder.pas) ?, [drag-lint]DRagLint.V210.EvalOrder.TOrderScan.PartOf (DRagLint.V210.EvalOrder.pas) ?, [drag-lint]DRagLint.V210.HResult.IsHResult (DRagLint.V210.HResult.pas) ?,
  /// [drag-lint]DRagLint.V210.LastError.TWalk.IsApi (DRagLint.V210.LastError.pas) ?, [drag-lint]DRagLint.V210.LastError.TWalk.MayReplace (DRagLint.V210.LastError.pas) ?, [drag-lint]DRagLint.V210.LockRules.TLockScan.CheckCopy (DRagLint.V210.LockRules.pas) ?, [drag-lint]DRagLint.V210.LockRules.TLockScan.DeclaredElsewhere (DRagLint.V210.LockRules.pas) ?, [drag-lint]DRagLint.V210.LockRules.TLockScan.FindLockType (DRagLint.V210.LockRules.pas) ?, [drag-lint]DRagLint.V210.LockRules.TLockScan.Proven.Holds (DRagLint.V210.LockRules.pas) ?, [drag-lint]DRagLint.V210.NumFacts.TNumUnit.HiddenByProject (DRagLint.V210.NumFacts.pas) ?, [drag-lint]DRagLint.V210.RecordFacts.TTypeFactReader.FindType (DRagLint.V210.RecordFacts.pas) ?, [drag-lint]DRagLint.V210.RecordFacts.TTypeFactReader.IsForeignKind (DRagLint.V210.RecordFacts.pas) ?, [drag-lint]DRagLint.V210.RegexInLoop.Unchanging (DRagLint.V210.RegexInLoop.pas) ?, [drag-lint]DRagLint.V210.RootDelete.RootOfCall (DRagLint.V210.RootDelete.pas) ?,
  /// [drag-lint]DRagLint.V210.ThreadRules.TThreadChecks.HasOwnRoutine (DRagLint.V210.ThreadRules.pas) ?, [drag-lint]DRagLint.V210.ThreadRules.TThreadChecks.IsCoClass (DRagLint.V210.ThreadRules.pas) ?, [drag-lint]DRagLint.V220.TypedRules2.EnumIn (DRagLint.V220.TypedRules2.pas) ?, [drag-lint]DRagLint.V260.IdAlias.TAliasBase.StoredTarget (DRagLint.V260.IdAlias.pas) ?, [drag-lint]DRagLint.V270.ClassChain.ChainClass (DRagLint.V270.ClassChain.pas) ?, [drag-lint]DRagLint.V270.ClassChain.IsStub (DRagLint.V270.ClassChain.pas) ?, [drag-lint]DRagLint.V270.ClassChain.TClassChain.AddAncestors (DRagLint.V270.ClassChain.pas) ?, [drag-lint]DRagLint.V270.ClassChain.TClassChain.Ancestors (DRagLint.V270.ClassChain.pas) ?, [drag-lint]DRagLint.V270.ClassChain.TClassChain.Classes (DRagLint.V270.ClassChain.pas) ?, [drag-lint]DRagLint.V270.ClassChain.TClassChain.InLibrary (DRagLint.V270.ClassChain.pas), [drag-lint]DRagLint.V270.ClassChain.TClassChain.Member (DRagLint.V270.ClassChain.pas) ?,
  /// [drag-lint]DRagLint.V270.ClassChain.TClassChain.TypeSymbol (DRagLint.V270.ClassChain.pas) ?, [drag-lint]DRagLint.V270.ConstValue.TConstReader.NamedValue (DRagLint.V270.ConstValue.pas) ?, [drag-lint]DRagLint.V270.ConstValue.TConstReader.ValueOfName (DRagLint.V270.ConstValue.pas) ?, [drag-lint]DRagLint.V270.DocCref.CheckDocCref (DRagLint.V270.DocCref.pas) ?, [drag-lint]DRagLint.V270.DocCref.IsNamed (DRagLint.V270.DocCref.pas) ?, [drag-lint]DRagLint.V270.DocCref.MakeFinding (DRagLint.V270.DocCref.pas) ?, [drag-lint]DRagLint.V270.DocCref.TCrefCheck.Declares (DRagLint.V270.DocCref.pas) ?, [drag-lint]DRagLint.V270.DocCref.TCrefCheck.LibraryTypeDeclares (DRagLint.V270.DocCref.pas) ?, [drag-lint]DRagLint.V270.DocCref.TCrefCheck.MemberAnswer (DRagLint.V270.DocCref.pas) ?, [drag-lint]DRagLint.V270.DocCref.TCrefCheck.Suggestion (DRagLint.V270.DocCref.pas) ?, [drag-lint]DRagLint.V270.LightIndex.FindUnitVariable (DRagLint.V270.LightIndex.pas) ?,
  /// [drag-lint]DRagLint.V270.LiveCode.TLiveCode.ConstantOf (DRagLint.V270.LiveCode.pas) ?, [drag-lint]DRagLint.V270.MemberHides.CheckBody (DRagLint.V270.MemberHides.pas) ?, [drag-lint]DRagLint.V270.MemberHides.CheckMemberHides (DRagLint.V270.MemberHides.pas), [drag-lint]DRagLint.V270.MemberHides.HiddenBy (DRagLint.V270.MemberHides.pas), [drag-lint]DRagLint.V270.MemberHides.ImplementsInterface (DRagLint.V270.MemberHides.pas) ?, [drag-lint]DRagLint.V270.MemberHides.IsInterposer (DRagLint.V270.MemberHides.pas) ?, [drag-lint]DRagLint.V270.MemberHides.IsTypedView (DRagLint.V270.MemberHides.pas) ?, [drag-lint]DRagLint.V270.MemberHides.IsVisible (DRagLint.V270.MemberHides.pas) ?, [drag-lint]DRagLint.V270.MemberHides.LibraryInterfaceHas (DRagLint.V270.MemberHides.pas) ?, [drag-lint]DRagLint.V270.MemberHides.OwnClass (DRagLint.V270.MemberHides.pas), [drag-lint]DRagLint.V270.MemberHides.SignatureType (DRagLint.V270.MemberHides.pas) ?,
  /// [drag-lint]DRagLint.V270.NilUse.TNilWalk.MemberNeedsObject (DRagLint.V270.NilUse.pas) ?, [drag-lint]DRagLint.V270.NilUse.TNilWalk.TestsSelf (DRagLint.V270.NilUse.pas) ?, [drag-lint]DRagLint.V270.OverrideDefault.TOverrideScan.AncestorsOf (DRagLint.V270.OverrideDefault.pas) ?, [drag-lint]DRagLint.V270.Support.Aliases (DRagLint.V270.Support.pas) ?, [drag-lint]DRagLint.V270.Support.ClassOrUnknown (DRagLint.V270.Support.pas) ?, [drag-lint]DRagLint.V270.Support.Holds (DRagLint.V270.Support.pas) ?, [drag-lint]DRagLint.V270.UiWait.TUiWaitRun.ConstantOf (DRagLint.V270.UiWait.pas) ?, [drag-lint]DRagLint.V280.DroppedRtl.MessageFor (DRagLint.V280.DroppedRtl.pas) ?, [drag-lint]DRagLint.V280.DroppedRtl.OnlyReturnsDate (DRagLint.V280.DroppedRtl.pas) ?, [drag-lint]DRagLint.V280.FontRules.ConstantFiles (DRagLint.V280.FontRules.pas) ?, [drag-lint]DRagLint.V290.HandOver.OtherFiles (DRagLint.V290.HandOver.pas) ?, [drag-lint]DRagLint.V290.LibraryProof.BodyCode (DRagLint.V290.LibraryProof.pas) ?,
  /// [drag-lint]DRagLint.V290.LibraryProof.IsProjectName (DRagLint.V290.LibraryProof.pas) ?, [drag-lint]DRagLint.V290.LibraryProof.IsProvenLibraryFunction (DRagLint.V290.LibraryProof.pas), [drag-lint]DRagLint.V290.LibraryProof.IsProvenLibraryFunction.InScope (DRagLint.V290.LibraryProof.pas) ?, [drag-lint]DRagLint.V290.LibraryProof.MayBeInherited (DRagLint.V290.LibraryProof.pas) ?, [drag-lint]DRagLint.V290.LibraryProof.OnlyReturns (DRagLint.V290.LibraryProof.pas) ?, [drag-lint]DRagLint.V290.LibraryProof.UnitOf (DRagLint.V290.LibraryProof.pas) ?, [drag-lint]DRagLint.V290.LocalOutParam.CheckVarCouldBeOut (DRagLint.V290.LocalOutParam.pas) ?, [drag-lint]DRagLint.V290.NewaCalls.IsOfSystem (DRagLint.V290.NewaCalls.pas) ?, [drag-lint]DRagLint.V290.NewaCalls.TKnownCalls.IsStandIn (DRagLint.V290.NewaCalls.pas) ?, [drag-lint]DRagLint.V290.NewaCalls.TKnownCalls.RepeatsLibraryParameter (DRagLint.V290.NewaCalls.pas) ?,
  /// [drag-lint]DRagLint.V290.NewbComment.TCommentReader.IsOpenQuestion (DRagLint.V290.NewbComment.pas) ?, [drag-lint]DRagLint.V290.ThreadReach.TThreadCodeReach.Chain (DRagLint.V290.ThreadReach.pas) ?, [drag-lint]DRagLint.V290.ThreadReach.TThreadCodeReach.Create (DRagLint.V290.ThreadReach.pas) ?, [drag-lint]DRagLint.V290.ThreadReach.TThreadCodeReach.IsMember (DRagLint.V290.ThreadReach.pas) ?, [drag-lint]DRagLint.V290.ThreadReach.TThreadCodeReach.MemberOf (DRagLint.V290.ThreadReach.pas), [drag-lint]DRagLint.V311.CallFacts.SystemCallName (DRagLint.V311.CallFacts.pas) ?, [drag-lint]DRagLint.V312.KeepsAlive.KeepsAliveAt (DRagLint.V312.KeepsAlive.pas) ?, [drag-lint]DRagLint.V312.KeepsAlive.KeepsAliveAt.Declared (DRagLint.V312.KeepsAlive.pas) ?, [drag-lint]DRagLint.V312.StyleProof.CanOwn (DRagLint.V312.StyleProof.pas) ?, [drag-lint]DRagLint.V312.StyleProof.HelperTakesOver (DRagLint.V312.StyleProof.pas) ?, [drag-lint]DRagLint.V312.StyleProof.IsDefaultArray (DRagLint.V312.StyleProof.pas) ?,
  /// [drag-lint]DRagLint.V312.StyleProof.NearestIn (DRagLint.V312.StyleProof.pas) ?, [drag-lint]DRagLint.V312.StyleProof.NearestOf (DRagLint.V312.StyleProof.pas) ?, [drag-lint]DRagLint.V312.StyleProof.OwnDefault (DRagLint.V312.StyleProof.pas) ?, [drag-lint]DRagLint.V312.StyleProof.PointerNamed (DRagLint.V312.StyleProof.pas) ?, [drag-lint]DRagLint.V312.StyleProof.RtlCallIsBoolean (DRagLint.V312.StyleProof.pas) ?, [drag-lint]DRagLint.V312.StyleProof.TypeOfValue (DRagLint.V312.StyleProof.pas) ?, [drag-lint]DRagLint.V312.StyleProof.WantedAt (DRagLint.V312.StyleProof.pas) ?, [drag-lint]DRagLint.Wiring.WalkResolvedImpact (DRagLint.Wiring.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.Analysis.LintTree, [drag-lint]DRagLint.Analysis.PurityStage, [drag-lint]DRagLint.Analysis.SurfaceAdapters, [drag-lint]DRagLint.Analysis.SurfaceFingerprint, [drag-lint]DRagLint.CLI.CallGraph, [drag-lint]DRagLint.CLI.DocExamples, [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.CLI.Flow, [drag-lint]DRagLint.CLI.Hover, [drag-lint]DRagLint.CLI.JsonAnswers, [drag-lint]DRagLint.CLI.LintJobs, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.QueryVerbs, [drag-lint]DRagLint.CLI.Repo, [drag-lint]DRagLint.CLI.RepoEventGlobals, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.CLI.UsesVerbs, [drag-lint]DRagLint.CLI.Wiki, [drag-lint]DRagLint.CLI.Wiring, [drag-lint]DRagLint.CLI.WriteTarget, [drag-lint]DRagLint.Context.Bundler, [drag-lint]DRagLint.Convert.Apply, [drag-lint]DRagLint.Convert.GlyphVacuum, [drag-lint]DRagLint.Convert.PropCache, [drag-lint]DRagLint.Convert.PropTree, [drag-lint]DRagLint.Convert.UsesReconcile,
  /// [drag-lint]DRagLint.Core.DeclText, [drag-lint]DRagLint.Core.ForwardStub, [drag-lint]DRagLint.Core.Indexer, [drag-lint]DRagLint.Core.Interfaces, [dclDragLintWizard,drag-lint]DRagLint.Core.Model, [drag-lint]DRagLint.Diagnostics.AstChecks, [drag-lint]DRagLint.Diagnostics.BoundsNilChecks, [drag-lint]DRagLint.Diagnostics.DeadCodeChecks, [drag-lint]DRagLint.Diagnostics.DeclChecks, [drag-lint]DRagLint.Diagnostics.DeclParityChecks, [drag-lint]DRagLint.Diagnostics.EnumOrdinalCast, [drag-lint]DRagLint.Diagnostics.FlowChecks, [drag-lint]DRagLint.Diagnostics.FreedUse, [drag-lint]DRagLint.Diagnostics.LeakProof, [drag-lint]DRagLint.Diagnostics.LifetimeShapeChecks, [drag-lint]DRagLint.Diagnostics.ModernizeChecks, [drag-lint]DRagLint.Diagnostics.NamingChecks, [drag-lint]DRagLint.Diagnostics.UnassignedProof, [drag-lint]DRagLint.Doc.BareCalls, [drag-lint]DRagLint.Doc.Batch, [drag-lint]DRagLint.Doc.CoveredBy, [drag-lint]DRagLint.Doc.Document, [drag-lint]DRagLint.Doc.Drift,
  /// [drag-lint]DRagLint.Doc.ExampleCheck, [drag-lint]DRagLint.Doc.Facts, [drag-lint]DRagLint.Doc.SharedFacts, [drag-lint]DRagLint.Doc.SharedWiring, [drag-lint]DRagLint.Doc.SymbolFacts, [drag-lint]DRagLint.Fix.Expr, [drag-lint]DRagLint.Fix.Stmt, [drag-lint]DRagLint.Fix.Store, [drag-lint]DRagLint.FormsMap, [drag-lint]DRagLint.Hover.Renderer, [drag-lint]DRagLint.Index.AncestorScope, [drag-lint]DRagLint.Index.CallResolver, [drag-lint]DRagLint.Index.CommentFacts, [drag-lint]DRagLint.Index.DataFlowFacts, [drag-lint]DRagLint.Index.DispatchResolver, [drag-lint]DRagLint.Index.FieldLineage, [drag-lint]DRagLint.Index.IncludeUses, [drag-lint]DRagLint.Index.LibraryOracle, [drag-lint]DRagLint.Index.LibraryOracle.Lookup, [drag-lint]DRagLint.Index.PPUnitSource, [drag-lint]DRagLint.Lint.Autofix, [drag-lint]DRagLint.Lint.ClassMetrics, [drag-lint]DRagLint.Lint.DataClump, [drag-lint]DRagLint.Lint.DataModuleFormGlobal, [drag-lint]DRagLint.Lint.DeclBody, [drag-lint]DRagLint.Lint.DfmLoad,
  /// [drag-lint]DRagLint.Lint.DocRules, [drag-lint]DRagLint.Lint.EffectRules, [drag-lint]DRagLint.Lint.EnumOrdinalPersisted, [drag-lint]DRagLint.Lint.FixPlace, [drag-lint]DRagLint.Lint.FixProof, [drag-lint]DRagLint.Lint.FixScope, [drag-lint]DRagLint.Lint.FixUsesOrder, [drag-lint]DRagLint.Lint.FormatSettingsWrites, [drag-lint]DRagLint.Lint.IncludeCycleRules, [drag-lint]DRagLint.Lint.InitSections, [drag-lint]DRagLint.Lint.InReach, [drag-lint]DRagLint.Lint.MissingUses, [drag-lint]DRagLint.Lint.OpaqueToAnalysis, [drag-lint]DRagLint.Lint.ProjectRules, [drag-lint]DRagLint.Lint.QueryRules, [drag-lint]DRagLint.Lint.ReadNeverAssigned, [drag-lint]DRagLint.Lint.RefTypeRules, [drag-lint]DRagLint.Lint.RttiRules, [drag-lint]DRagLint.Lint.SpeculativeGenerality, [drag-lint]DRagLint.Lint.SwitchGroups, [drag-lint]DRagLint.Lint.TaintRules, [drag-lint]DRagLint.Lint.ThreadGuard, [drag-lint]DRagLint.Lint.UnusedEnumValue, [drag-lint]DRagLint.Lint.UnusedGlobal, [drag-lint]DRagLint.Lint.UsesAudit,
  /// [drag-lint]DRagLint.Lint.UsesCertainty, [drag-lint]DRagLint.LSP.Completion, [drag-lint]DRagLint.LSP.Context, [drag-lint]DRagLint.LSP.Feature.CallHierarchy, [drag-lint]DRagLint.LSP.Feature.DocumentSymbol, [drag-lint]DRagLint.LSP.Feature.ExecuteCommand, [drag-lint]DRagLint.LSP.Feature.ImplDecl, [drag-lint]DRagLint.LSP.Feature.InlayHint, [drag-lint]DRagLint.LSP.Feature.Rename, [drag-lint]DRagLint.LSP.Feature.SemanticTokens, [drag-lint]DRagLint.LSP.Feature.TypeDefinition, [drag-lint]DRagLint.LSP.Feature.TypeHierarchy, [drag-lint]DRagLint.LSP.HierarchyUtil, [drag-lint]DRagLint.LSP.Server, [drag-lint]DRagLint.MCP.Server, [drag-lint]DRagLint.Parser.Delphi13, [drag-lint]DRagLint.Parser.DFM, [drag-lint]DRagLint.Parser.Sql, [drag-lint]DRagLint.Project.CondSelect, [drag-lint]DRagLint.Query.BorderLinks, [drag-lint]DRagLint.Query.BorderView, [drag-lint]DRagLint.Query.Callers, [drag-lint]DRagLint.Query.CallerSites, [drag-lint]DRagLint.Query.CallPath, [drag-lint]DRagLint.Query.CallView,
  /// [drag-lint]DRagLint.Query.CopyShadow, [drag-lint]DRagLint.Query.CrossImpact, [drag-lint]DRagLint.Query.DocCoverage, [drag-lint]DRagLint.Query.FileCallers, [drag-lint]DRagLint.Query.Flow.Messages, [drag-lint]DRagLint.Query.GroupCallers, [drag-lint]DRagLint.Query.HandlerNotes, [drag-lint]DRagLint.Query.HappensBefore.Intra, [drag-lint]DRagLint.Query.HappensBefore.Roots, [drag-lint]DRagLint.Query.HoverModel, [drag-lint]DRagLint.Query.ImplementorCounts, [drag-lint]DRagLint.Query.Implementors, [drag-lint]DRagLint.Query.ProjectNotes, [drag-lint]DRagLint.Query.Regions, [drag-lint]DRagLint.Query.UsageScope, [drag-lint]DRagLint.Refactor.DeadCode, [drag-lint]DRagLint.Refactor.DocStub, [drag-lint]DRagLint.Refactor.EnumHelper, [drag-lint]DRagLint.Refactor.MultiProjectRename, [drag-lint]DRagLint.Refactor.NamingFix, [drag-lint]DRagLint.Refactor.Rename, [drag-lint]DRagLint.Refactor.TestStub, [drag-lint]DRagLint.Refactor.TextEdit, [drag-lint]DRagLint.Refactor.UnitDirectives,
  /// [drag-lint]DRagLint.Refactor.Unwith, [drag-lint]DRagLint.Report.CodeLists, [drag-lint]DRagLint.Report.ComponentCode, [drag-lint]DRagLint.Report.CycleEdge, [drag-lint]DRagLint.Report.CycleHubSurface, [drag-lint]DRagLint.Report.CyclePlan, [drag-lint]DRagLint.Report.OutEffect, [drag-lint]DRagLint.Report.RCallTree, [drag-lint]DRagLint.Report.RoutineHistory, [drag-lint]DRagLint.Resolver.TypeAt, [drag-lint]DRagLint.Site.OtherSets, [drag-lint]DRagLint.Storage.SQLite, [drag-lint]DRagLint.Symbol.Describe, [drag-lint]DRagLint.V151.CMP, [drag-lint]DRagLint.V151.DFMA, [drag-lint]DRagLint.V151.DFMA.Support, [drag-lint]DRagLint.V151.EXC.Support, [drag-lint]DRagLint.V151.MEM.Support, [drag-lint]DRagLint.V151.OO, [drag-lint]DRagLint.V151.TYP.Support, [drag-lint]DRagLint.V152.APP2.Support, [drag-lint]DRagLint.V152.ATLB.Support, [drag-lint]DRagLint.V152.DOCPOL, [drag-lint]DRagLint.V152.PROJ2.Support, [drag-lint]DRagLint.V152.UNCONN.Support, [drag-lint]DRagLint.V154.EXPR.Decided,
  /// [drag-lint]DRagLint.V154.FLOW.Support, [drag-lint]DRagLint.V154.ParamModes, [drag-lint]DRagLint.V156.FACTA.Support, [drag-lint]DRagLint.V156.MEMA.Support, [drag-lint]DRagLint.V156.MEMB.Support, [drag-lint]DRagLint.V156.OOA1.Support, [drag-lint]DRagLint.V156.OOB1.Support, [drag-lint]DRagLint.V156.TAINTEXC, [drag-lint]DRagLint.V164.NOUI.Support, [drag-lint]DRagLint.V165.EnumRules, [drag-lint]DRagLint.V165.RCD, [drag-lint]DRagLint.V166.VariantPunning, [drag-lint]DRagLint.V167.RCF3, [drag-lint]DRagLint.V167.RCG4, [drag-lint]DRagLint.V169.RcH1, [drag-lint]DRagLint.V169.RcH2, [drag-lint]DRagLint.V171.LocalTime, [drag-lint]DRagLint.V171.RuleRes, [drag-lint]DRagLint.V200.RuleSec2, [drag-lint]DRagLint.V210.Ast, [drag-lint]DRagLint.V210.BugShape.Support, [drag-lint]DRagLint.V210.DefaultArgument, [drag-lint]DRagLint.V210.DroppedFresh, [drag-lint]DRagLint.V210.EmptyMessage, [drag-lint]DRagLint.V210.EqualsRules, [drag-lint]DRagLint.V210.EvalOrder, [drag-lint]DRagLint.V210.HResult,
  /// [drag-lint]DRagLint.V210.LastError, [drag-lint]DRagLint.V210.LockRules, [drag-lint]DRagLint.V210.NumFacts, [drag-lint]DRagLint.V210.RecordFacts, [drag-lint]DRagLint.V210.RegexInLoop, [drag-lint]DRagLint.V210.RootDelete, [drag-lint]DRagLint.V210.ThreadRules, [drag-lint]DRagLint.V220.TypedRules2, [drag-lint]DRagLint.V260.IdAlias, [drag-lint]DRagLint.V270.ClassChain, [drag-lint]DRagLint.V270.ConstValue, [drag-lint]DRagLint.V270.DocCref, [drag-lint]DRagLint.V270.LightIndex, [drag-lint]DRagLint.V270.LiveCode, [drag-lint]DRagLint.V270.MemberHides, [drag-lint]DRagLint.V270.NilUse, [drag-lint]DRagLint.V270.OverrideDefault, [drag-lint]DRagLint.V270.Support, [drag-lint]DRagLint.V270.UiWait, [drag-lint]DRagLint.V280.DroppedRtl, [drag-lint]DRagLint.V280.FontRules, [drag-lint]DRagLint.V290.HandOver, [drag-lint]DRagLint.V290.LibraryProof, [drag-lint]DRagLint.V290.LocalOutParam, [drag-lint]DRagLint.V290.NewaCalls, [drag-lint]DRagLint.V290.NewbComment, [drag-lint]DRagLint.V290.ThreadReach,
  /// [drag-lint]DRagLint.V311.CallFacts, [drag-lint]DRagLint.V312.KeepsAlive, [drag-lint]DRagLint.V312.StyleProof, [drag-lint]DRagLint.Wiring, [drag-lint]ELowLevel</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSymbol = record
    Id           : Int64      ;
    FileId       : Int64      ;
    ParentId     : Int64      ;
    Kind         : TSymbolKind;
    Name         : string     ;
    QualifiedName: string     ;
    Signature    : string     ;
    Modifiers    : string     ;
    Section      : string     ; // 'interface' | 'implementation' | '' (usable-from-other-units)
    // v17 (proptree assignability engine, Task 6/R1): a PROPERTY's read/write
    // accessor shape, derived from the declProp getter/setter grammar fields --
    // 'ro' (read only), 'rw' (read+write), 'wo' (write only), or '' for a bare
    // redeclaration (`property Color;`) that inherits the ancestor's accessors.
    // ALWAYS '' for non-property symbols (fields/consts/methods/types). proptree
    // wires is_writable = (prop_access <> 'ro'); an empty value defaults writable
    // (back-compat + inheritance-resolved up-tree). Stored NULL when '' (see
    // UpsertSymbol) so an un-re-indexed pre-v17 DB reads back '' unchanged.
    PropAccess   : string     ;
    // v11 (M1): raw ancestor list text for class/interface symbols, e.g.
    // 'TBar, IBaz'. Empty for non-class/interface or no ancestors. The
    // resolve pass normalizes names + links them cross-unit (type_ancestors).
    Heritage     : string     ;
    // v12 (M1): True when this method is virtually dispatched (virtual/dynamic/
    // override). False for non-methods / static methods. Backs cross-unit
    // virtual-method-in-constructor.
    IsVirtual    : Boolean     ;
    // v15: True when this class/record symbol is a `record helper for T` /
    // `class helper for T` declaration (grammar node `declHelper`, distinct
    // from `declClass`). When True, Heritage carries the helper's TARGET type
    // name (e.g. 'TColor'), not an ancestor list (helpers have no ancestors).
    // The resolve pass (ResolveHelpers) reads this to populate type_helpers.
    IsHelper     : Boolean     ;
    /// <summary>True when this routine was declared with the `class` keyword:
    /// class constructor / destructor / procedure / function / operator.
    /// False for an instance routine and for every non-routine symbol.</summary>
    /// <remarks>Stored as symbols.is_class_method (1.40, CLASSCTOR-KIND). A class
    /// constructor / destructor carries Kind skConstructor / skDestructor; the
    /// other class routines stay skMethod (run_ctor_dtor_kind_guard case C). So
    /// "class constructor" is Kind = skConstructor AND IsClassMethod. A row
    /// written before the column existed reads back False until re-parsed.</remarks>
    IsClassMethod: Boolean     ;
    // v22 (PLAN-routine-directives-in-index.md): EVERY routine directive --
    // virtual dynamic override abstract overload reintroduce final static
    // assembler export inline deprecated platform experimental message stdcall
    // cdecl pascal register safecall winapi varargs -- plus `external`, in
    // canonical lowercase, DECLARATION order, space-joined. '' when the routine
    // carries none; '' for every non-routine symbol, with ONE exception: an
    // skEnum declared while the $SCOPEDENUMS switch is ON carries
    // 'scopedenums' (X4, INBOX-new-rules A3) -- its values are reachable only
    // as TEnum.Value; rule enum-bare-read-scoped reads it. 2.5: a unit
    // variable of a `threadvar` block carries VAR_DIRECTIVE_THREADVAR.
    //
    // A NEW COLUMN RATHER THAN MORE WORDS IN Modifiers, and the reason is not
    // taste: four consumers equality-match Trim(Modifiers) as THE visibility
    // word or use Modifiers = '' as "not a method" -- LSP.Server,
    // LSP.Completion, Convert.PropTree and CLI's IsValidTarget, which tests
    // `Vis in ('published','public')`. Appending tokens there would silently
    // drop members from proptree rather than fail loudly.
    //
    // The READ side maps NULL to '', so '' alone cannot distinguish "no
    // directives" from "row written by a pre-v22 index" -- a consumer that
    // needs that difference must read the DB's schema version.
    Directives   : string     ;
    // v22: True when a visibility keyword was actually WRITTEN for the member's
    // section; False for the unlabelled leading section of a class or record.
    // The distinction matters because under $M+ -- every TPersistent descendant
    // -- that unlabelled section is PUBLISHED, while Modifiers says 'public'
    // for both. Meaningless for non-members, where it is True. NULL on a
    // pre-v22 row reads back as True: the conservative direction, since
    // claiming "the keyword was written" invents nothing, whereas defaulting to
    // False would invent published members across every old index.
    VisExplicit  : Boolean    ;
    /// <summary>v23: the generic parameter list AS WRITTEN, without the angle
    /// brackets and including constraints ('T', 'K, V', 'I: IMicObject',
    /// 'T: class'). '' for a non-generic symbol. Name is always the BARE
    /// identifier; see DisplayName for the assembled form.</summary>
    GenericParams: string     ;
    StartLine    : Integer    ;
    StartCol     : Integer    ;
    EndLine      : Integer    ;
    EndCol       : Integer    ;
    // v9: the routine's implementation BODY span (header..final 'end'), so
    // "which routine contains line N" / context bundles don't need a text-scan.
    // 0 when the symbol has no body (types, fields, consts, abstract/interface
    // methods). StartLine/EndLine stay the DECLARATION range.
    ImplStartLine: Integer;
    ImplEndLine  : Integer;
    /// <summary>1.69 INC-QNAME readers (symbols.impl_file_id): the file ImplStartLine / ImplEndLine
    /// count in when it is not FileId -- a body in an implementation include paired with its interface
    /// declaration. 0 = FileId. Read by every reader that slices a body (BodyFileId).</summary>
    ImplFileId   : Int64;
    /// <summary>C2.5 (forward-stub design, 2026-09-17): when a by-name lookup
    /// folded a forward declaration (`TFoo = class;`) into THIS row -- the real
    /// declaration further down the same unit -- this is the stub's start line.
    /// 0 when no stub was folded. TRANSIENT: set only by the readers that fold
    /// (FindSymbolsByExactName / FindSymbolsByQualifiedName) and never written
    /// to the database; ReadSymbolFromQuery leaves it 0.</summary>
    ForwardLine  : Integer;
    /// <summary>The human-visible name: Name, or Name&lt;GenericParams&gt; for a
    /// generic. Renderers print this; nothing matches on it.</summary>
    /// <returns><!-- drag-lint:auto -->string -- Observed: if GenericParams &lt;&gt; ''
    /// then Name + '&lt;' + GenericParams + '&gt;'.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), DRagLint.CLI.QueryVerbs.PrintSymbols (DRagLint.CLI.QueryVerbs.pas)</para>
    /// <para>Reads: GenericParams, Name</para>
    /// <para>Effect-free (proven)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DisplayName: string;
  end; // record

  /// <summary>v(ADP2 T1): index-time ANALYSIS facts about one symbol -- as
  /// opposed to symbol_docs' hand/generated DOC-COMMENT text, these are
  /// derived purely from static analysis: field read/write sets, return
  /// ownership, cyclomatic complexity, body size, the DFM event handler it is
  /// wired to, SQL tables it touches, and covering test qnames. Persisted 1:1
  /// in the symbol_facts table (symbol_id is the PRIMARY KEY / FK to
  /// symbols(id) ON DELETE CASCADE). Task 1 only plumbs storage -- every
  /// analyzer that POPULATES these fields lands in a later Phase 2 task.
  /// CSV-typed fields (ReadsFields/WritesFields/SqlReads/SqlWrites/CoveredBy)
  /// use DRagLint.Doc.SymbolFacts' SymbolFactsCsvJoin/Split helpers.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]declaration (DRagLint.Core.Indexer.pas) ?, [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [drag-lint]declaration (DRagLint.Doc.SymbolFacts.pas) ?, [drag-lint]declaration (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]declaration (DRagLint.Storage.SQLite.pas) ?, [drag-lint]declaration (DRagLint.V210.Ast.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.ApplyFacts (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.Create (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.DetermineScope (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.LibCallee (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.ScanRoutine (DRagLint.Analysis.PurityStage.pas) ?,
  /// [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.StoredSummary (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocFactsSelfTest (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.ApplyUiAffinity (DRagLint.Core.Indexer.pas), [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.SymbolFacts.CompleteSymbolFacts (DRagLint.Doc.SymbolFacts.pas) ?, [drag-lint]DRagLint.Doc.SymbolFacts.TSymbolFactsAnalyzer.Analyze (DRagLint.Doc.SymbolFacts.pas), [drag-lint]DRagLint.Lint.EffectRules.CollectEffectFreeInLoopInvariant (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.CollectPropertyGetterWithEffect (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.CollectSideEffectInShortCircuit (DRagLint.Lint.EffectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.EffectRules.EffectIsNear (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.EffectIsNear.Reaches (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.IsLazyChainGetter (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.PurityAllFacts (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TLoopInvariantRun.ClassifyName (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TLoopInvariantRun.Create (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TLoopInvariantRun.SymbolFacts (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.CallsPlainFieldWriter (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.Create (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.IsMemoChain (DRagLint.Lint.EffectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.StoresInParamObject (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.WritesOnlyMemo (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.WritesOnlyMemoField (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.WritesOnlyOwnMemo (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.InitSections.CollectHeavyInitialization.FactCategories (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.LibraryHeavy (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectAssertWithSideEffect (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectDiscardedEffectFreeResult (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectDiscardedEffectFreeResult.MayActUnseen (DRagLint.Lint.ProjectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.ProjectRules.CollectDiscardedEffectFreeResult.OverrideMayAct (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectQueryNameWithEffect (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectQueryNameWithEffect.OnlyMemoOrRead (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Storage.SQLite.ReadSymbolFactsFromQuery (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TRawStatement.FactRows (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetAllSymbolFacts (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetSymbolFacts (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.PutSymbolFacts (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.V152.APP2.Support.CollectSeeds (DRagLint.V152.APP2.Support.pas) ?,
  /// [drag-lint]DRagLint.V154.ParamModes.V154RoutineParams (DRagLint.V154.ParamModes.pas), [drag-lint]DRagLint.V210.Ast.TV210Unit.Create (DRagLint.V210.Ast.pas) ?, [drag-lint]DRagLint.V210.Ast.TV210Unit.Facts (DRagLint.V210.Ast.pas) ?, [drag-lint]DRagLint.V210.EvalOrder.TOrderScan.CallEffect (DRagLint.V210.EvalOrder.pas) ?, [drag-lint]DRagLint.V210.LastError.TWalk.MayReplace (DRagLint.V210.LastError.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.Analysis.PurityStage, [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.Core.Indexer, [drag-lint]DRagLint.Core.Interfaces, [drag-lint]DRagLint.Doc.Facts, [drag-lint]DRagLint.Doc.SymbolFacts, [drag-lint]DRagLint.Lint.EffectRules, [drag-lint]DRagLint.Lint.InitSections, [drag-lint]DRagLint.Lint.ProjectRules, [drag-lint]DRagLint.Storage.SQLite, [drag-lint]DRagLint.V152.APP2.Support, [drag-lint]DRagLint.V154.ParamModes, [drag-lint]DRagLint.V210.Ast, [drag-lint]DRagLint.V210.EvalOrder, [drag-lint]DRagLint.V210.LastError</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSymbolFacts = record
    SymbolId    : Int64  ;
    ReadsFields : string ;   // CSV of field names read
    WritesFields: string ;   // CSV of field names written
    ReturnsOwner: string ;   // '', 'new', 'borrowed', 'self'
    Cyclomatic  : Integer;   // 0 = not computed
    BodyLoc     : Integer;
    DfmEvent    : string ;   // 'Button1.OnClick' or ''
    SqlReads    : string ;   // CSV of tables read
    SqlWrites   : string ;   // CSV of tables written
    CoveredBy   : string ;   // CSV of test qnames (capped)
    /// <summary>v19 (ADP3 T11): var/out parameters the routine writes to,
    /// display-ready, e.g. 'pReason (out), pList (var)'. '' when none.</summary>
    MutatesParams: string;
    /// <summary>v19 (ADP3 T12): VCL/DevExpress controls or Application/Screen
    /// the routine touches, display-ready, e.g. 'cxGrid1, Application'. ''
    /// when none -- POSITIVE FINDINGS ONLY, never a thread-safety claim.</summary>
    UiAffinity   : string;
    /// <summary>v19 (ADP3 T13): CATEGORIES of external resource touched, plus
    /// transaction verbs, e.g. 'file system, registry|starts, commits'. The
    /// pipe separates the resource list from the transaction list; either side
    /// may be empty. '' when neither.</summary>
    Touches      : string;
    /// <summary>v19 (ADP3 T14): DI/ORM wiring joined from di_bindings /
    /// orm_links / fb_relations, e.g. 'di:IFolderService (singleton)' or
    /// 'ds:qryFolders -&gt; FOLDERS (ID, NAME)'. '' when none.</summary>
    Wiring       : string;
    /// <summary>1.56 B5 (lane EXT-C1): what the routine writes on EVERY path that returns normally,
    /// comma separated, in first-write order: `Result`, a var / out parameter by name, an own field by
    /// name. '' = none proven, or the routine was not analysed. Column symbol_facts.must_writes.</summary>
    MustWrites   : string;
    /// <summary>2.6: what the routine promises about array indexes and array sizes (format:
    /// DRagLint.Index.IndexFacts). '' = nothing proven, or the routine was not analysed. Column
    /// symbol_facts.index_facts.</summary>
    IndexFacts   : string;
    /// <summary>False when no symbol_facts row exists for SymbolId -- the
    /// renderer's cue to omit every derived doc-comment line entirely.</summary>
    Present     : Boolean;
    /// <summary>v23 (spec F1), TRANSIENT -- never stored; PutSymbolFacts does
    /// not read it. The UNCAPPED own-class fields READ (display spelling, body
    /// order). Empty for a free routine.</summary>
    OwnReads  : TArray<string>;
    /// <summary>v23 (spec F1), TRANSIENT -- never stored. The UNCAPPED
    /// own-class fields WRITTEN (display spelling, body order). Empty for a
    /// free routine.</summary>
    OwnWrites : TArray<string>;
    /// <summary>v23 (spec F1), TRANSIENT -- never stored. The UNCLASSIFIED bare
    /// identifiers READ (not a local, param, Result or own field), as written,
    /// that the facts-inherited post-pass matches against ancestor fields.</summary>
    HeldReads : TArray<string>;
    /// <summary>v23 (spec F1), TRANSIENT -- never stored. The UNCLASSIFIED bare
    /// identifiers WRITTEN (not a local, param, Result or own field), as
    /// written, that the facts-inherited post-pass matches against ancestor
    /// fields.</summary>
    HeldWrites: TArray<string>;
    /// <summary>Purity v2 (spec 2026-09-15 section 9.2): the interprocedural
    /// verdict written by the `purity` resolve stage, NEVER by PutSymbolFacts.
    /// -1 = not computed (column NULL: pre-stage index, or the row was just
    /// rewritten by a per-file reindex); 0 = not proven; 1 = proven effect-free.</summary>
    EffectFree   : Integer;
    /// <summary>The machine-readable effect summary: comma-joined components
    /// 'g' (writes global/unit state, resource, SQL), 'h' (frees storage it did
    /// not allocate), 's' (writes its own Self's fields), 'p&lt;k&gt;' (writes through
    /// parameter k, 0-based) and '?' (a callee or member could not be bound).
    /// '' = writes nothing outside itself. NULL reads back ''.</summary>
    EffectSummary: string;
    /// <summary>The FIRST blocker, display-ready and TRANSLATED through the call
    /// site, e.g. 'writes through SetLength(#0 = FBuffer, a field)' or
    /// 'calls SubString (unbound; receiver S)'. '' when proven.</summary>
    EffectWitness: string;
  end; // record

  /// <summary>One purity verdict to persist -- the row the `purity` resolve
  /// stage hands ISymbolStore.PutEffectFacts for a routine that has a
  /// symbol_facts row.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), declaration (DRagLint.Storage.SQLite.pas), DRagLint.Analysis.PurityStage.TPurityRun.WriteVerdicts (DRagLint.Analysis.PurityStage.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.PutEffectFacts (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.Analysis.PurityStage, DRagLint.Core.Interfaces, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEffectFactRow = record
    SymbolId  : Int64  ;
    /// <summary>0 or 1; the stage never writes -1.</summary>
    EffectFree: Integer;
    Summary   : string ;
    Witness   : string ;
  end;

  /// <summary>v11 (M1): one resolved ancestor edge of a class/interface --
  /// either a direct heritage entry (type_ancestors row) or, in a transitive
  /// closure, a reachable ancestor. Name is the normalized ancestor type name;
  /// Kind is 'class'|'interface'|'?' ('?' when unresolved). Resolved is True
  /// when the ancestor was linked to a defining symbol (SymbolId/FileId set).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [drag-lint]declaration (DRagLint.Doc.Facts.pas) ?, [drag-lint]declaration (DRagLint.Index.CallResolver.pas) ?, [drag-lint]declaration (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]declaration (DRagLint.Lint.ClassMetrics.pas) ?, [drag-lint]declaration (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]declaration (DRagLint.Query.ImplementorCounts.pas) ?, [drag-lint]declaration (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.AccessorOf (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.AncestorsOf (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.Create (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.DefaultPropOf (DRagLint.Analysis.PurityStage.pas) ?,
  /// [drag-lint]DRagLint.Charts.Q.Hierarchy.AncestorsOf (DRagLint.Charts.Q.Hierarchy.pas) ?, [drag-lint]DRagLint.Charts.Q.Hierarchy.Emit (DRagLint.Charts.Q.Hierarchy.pas) ?, [drag-lint]DRagLint.Convert.Apply.BoundAccessSites.ScopeOf (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindClassMember.Search (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindDescendantUses.DescendsFromRoot (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindInheritedCodeUses (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.OwnerChainFiles (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.PropTree.FillBarePropertyTypes (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.FillBarePropertyTypes.CanBridge (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.MemoizeChainBetween (DRagLint.Convert.PropTree.pas) ?,
  /// [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain.ClimbFrom (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ClosureClassIds (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.IsComponentType (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveDefaultFor (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveInheritedPropAccess (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveInheritedType (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveInheritedVisibility (DRagLint.Convert.PropTree.pas) ?, [drag-lint]DRagLint.Convert.PropTree.TPropMemberResolver.ResolveViaBridgedAncestry.Climb (DRagLint.Convert.PropTree.pas) ?,
  /// [drag-lint]DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts.FieldsOfAncestors (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.IsNestedElsewhere (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckVirtualInConstructor.AddFromStore (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.OnlyForeignNamesakeHas.HasMember (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.SurfaceOf.Harvest (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.CollectInterfaceImplNames.ListedInterfaceAsks.Asks (DRagLint.Diagnostics.DeadCodeChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DeclChecks.TDeclRun.StoreIntfMember (DRagLint.Diagnostics.DeclChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.DeclParityChecks.TParityRun.ImplementsInterfaceMember (DRagLint.Diagnostics.DeclParityChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DeclParityChecks.TParityRun.LibVirtOf (DRagLint.Diagnostics.DeclParityChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.ConstructedThreadFreesItself (DRagLint.Diagnostics.FlowChecks.pas), [drag-lint]DRagLint.Diagnostics.FlowChecks.ConstructorRegistersSelf (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.TMethodArgModes.ScopedDeclaration (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.LeakProof.TObjectCare.ChainFrom.Climb (DRagLint.Diagnostics.LeakProof.pas) ?, [drag-lint]DRagLint.Doc.Facts.MemoTransitiveAncestors (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TFactsRunMemo.Create (DRagLint.Doc.Facts.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AddMethodsOnTypeChain (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AncestorsOf (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ChainDeclaresName (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ChainHasHelper (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ClassChainParenlessLookup (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ClimbTo (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.CollectMethodsAt (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.CollectMethodsAt.AddHelper (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DefaultIndexedProperty (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.EnclosingClassChainDeclares (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.FirstUnresolvedAncestorName (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.FirstUnresolvedAncestorName.BehindAlias (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.HelperMemberKind (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ImplicitRootOf (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.InitBareResultText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.IsDataField (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.IsImplementedInterface (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryAncestorInstance (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryProvesAbsent (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupMemberOnType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType.DeclaredOnChain (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupTypeName (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.MemberLevelOf (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.MemberVisibleFrom (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NearestClassMember (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NestedOnChain (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.OwnInstanceMember (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.OwnTypeIndexedElement (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.RedeclaredType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveAccessor (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveEnumValueRead (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveIndexAccess (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.SurfaceComplete (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TakesResultAsIs (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeDistance (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeDistance.FromLibrary (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.DefaultElement (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ValueDeclaredText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.WriteScopeOf (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Ancestors (DRagLint.Index.LibraryOracle.Lookup.pas) ?,
  /// [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Collect (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.Create (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.ImplicitRootMember (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.VisitLinks (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.AncestorRows (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.CandProvesAbsent (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.GenericMemberTextCore (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run.Ancestors (DRagLint.Lint.ClassMetrics.pas) ?,
  /// [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run.ComputeAllFanIn (DRagLint.Lint.ClassMetrics.pas) ?, [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run.ComputeCBO (DRagLint.Lint.ClassMetrics.pas) ?, [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run.ParentAmong (DRagLint.Lint.ClassMetrics.pas) ?, [drag-lint]DRagLint.Lint.ClassMetrics.TRunCaches.Create (DRagLint.Lint.ClassMetrics.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.LinkParents (DRagLint.Lint.DfmLoad.pas), [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.LinkParents.ParentSym (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DocRules.ClassLooksLikeComponent (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.FixProof.DeclaresFree (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.InReach.AncestorsInFile (DRagLint.Lint.InReach.pas) ?, [drag-lint]DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze.HasUnknownAncestor (DRagLint.Lint.MissingUses.pas) ?,
  /// [drag-lint]DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze.InheritsFromAny.AddAncestors (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectGlobalOnlyUsesEdges.Climb (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectUsesGlobalCensus.IsDataModuleClass (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectVirtualNeverOverridden.MayDescend (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.ProjChainMembers (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TInlineNeeds.Load.AncestorStems (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.RequiredByInterface (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.RequiredByInterface.InLibrary (DRagLint.Lint.ProjectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.ClosureFromStore (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintReadCache.Create (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.AncestorsOf (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.BaseMethods (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.DeclaredTypeOf (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.FieldSummary (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.HolderIdsOf (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.IsInheritedField (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.LSP.Completion.EnclosingTypeDescendsFrom (DRagLint.LSP.Completion.pas) ?, [drag-lint]DRagLint.LSP.Feature.TypeHierarchy.IsDirectSubtype (DRagLint.LSP.Feature.TypeHierarchy.pas) ?,
  /// [drag-lint]DRagLint.LSP.Feature.TypeHierarchy.Supertypes (DRagLint.LSP.Feature.TypeHierarchy.pas) ?, [drag-lint]DRagLint.Query.ImplementorCounts.TImplementorCounter.AncestorsOf (DRagLint.Query.ImplementorCounts.pas) ?, [drag-lint]DRagLint.Query.ImplementorCounts.TImplementorCounter.Create (DRagLint.Query.ImplementorCounts.pas) ?, [drag-lint]DRagLint.Query.ImplementorCounts.TImplementorCounter.HasInterface (DRagLint.Query.ImplementorCounts.pas) ?, [drag-lint]DRagLint.Query.ImplementorCounts.TImplementorCounter.ParentOf (DRagLint.Query.ImplementorCounts.pas) ?, [drag-lint]DRagLint.Query.Implementors.AncestorIs (DRagLint.Query.Implementors.pas) ?, [drag-lint]DRagLint.Refactor.Rename.ClassDescendsFrom (DRagLint.Refactor.Rename.pas) ?, [drag-lint]DRagLint.Refactor.Rename.DfmBindingBelongsTo (DRagLint.Refactor.Rename.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.BuildClosure.Visit (DRagLint.Refactor.Unwith.pas) ?,
  /// [drag-lint]DRagLint.Resolver.TypeAt.DefaultPropertyOf (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]DRagLint.Resolver.TypeAt.FindMemberAcrossStores (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]DRagLint.Resolver.TypeAt.ResolveMemberOnType (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]DRagLint.Resolver.TypeAt.TTypeAtResolver.CollectMembers (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.BeginAncestorBulk (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.BindAliasAncestors (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetTransitiveAncestors (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetVirtualMethodsIncludingAncestors (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ImplementsInterface (DRagLint.Storage.SQLite.pas) ?,
  /// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.IsDescendantOf (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.LateAncestor (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.UnresolvedAncestorNames (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.V151.EXC.Support.TExcRun.StoreLifeAbove (DRagLint.V151.EXC.Support.pas) ?, [drag-lint]DRagLint.V151.EXC.Support.TExcRun.StoreMember (DRagLint.V151.EXC.Support.pas) ?, [drag-lint]DRagLint.V151.OO.DescribesComInterface (DRagLint.V151.OO.pas) ?, [drag-lint]DRagLint.V156.FACTA.Support.TNoReturnRun.HasInterfaces (DRagLint.V156.FACTA.Support.pas) ?, [drag-lint]DRagLint.V156.MEMB.Support.TMembRun.CountsItself (DRagLint.V156.MEMB.Support.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.CallersOf (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V210.EmptyMessage.IsPlainInIndex (DRagLint.V210.EmptyMessage.pas) ?,
  /// [drag-lint]DRagLint.V210.ExceptionFormat.FromIndex (DRagLint.V210.ExceptionFormat.pas) ?, [drag-lint]DRagLint.V270.ClassChain.TClassChain.AddAncestors (DRagLint.V270.ClassChain.pas) ?, [drag-lint]DRagLint.V270.DocCref.TCrefCheck.Declares (DRagLint.V270.DocCref.pas) ?, [drag-lint]DRagLint.V270.MemberHides.ImplementsInterface (DRagLint.V270.MemberHides.pas) ?, [drag-lint]DRagLint.V270.MemberHides.LibraryInterfaceHas (DRagLint.V270.MemberHides.pas) ?, [drag-lint]DRagLint.V312.StyleProof.CanOwn (DRagLint.V312.StyleProof.pas) ?, [drag-lint]DRagLint.V312.StyleProof.NearestIn (DRagLint.V312.StyleProof.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.Analysis.PurityStage, [drag-lint]DRagLint.Charts.Q.Hierarchy, [drag-lint]DRagLint.Convert.Apply, [drag-lint]DRagLint.Convert.PropTree, [drag-lint]DRagLint.Core.Indexer, [drag-lint]DRagLint.Core.Interfaces, [drag-lint]DRagLint.Diagnostics.AstChecks, [drag-lint]DRagLint.Diagnostics.DeadCodeChecks, [drag-lint]DRagLint.Diagnostics.DeclChecks, [drag-lint]DRagLint.Diagnostics.DeclParityChecks, [drag-lint]DRagLint.Diagnostics.FlowChecks, [drag-lint]DRagLint.Diagnostics.LeakProof, [drag-lint]DRagLint.Doc.Facts, [drag-lint]DRagLint.Index.CallResolver, [drag-lint]DRagLint.Index.LibraryOracle, [drag-lint]DRagLint.Index.LibraryOracle.Lookup, [drag-lint]DRagLint.Lint.ClassMetrics, [drag-lint]DRagLint.Lint.DfmLoad, [drag-lint]DRagLint.Lint.DocRules, [drag-lint]DRagLint.Lint.FixProof, [drag-lint]DRagLint.Lint.InReach, [drag-lint]DRagLint.Lint.MissingUses, [drag-lint]DRagLint.Lint.ProjectRules, [drag-lint]DRagLint.Lint.RefTypeRules,
  /// [drag-lint]DRagLint.Lint.TaintRules, [drag-lint]DRagLint.LSP.Completion, [drag-lint]DRagLint.LSP.Feature.TypeHierarchy, [drag-lint]DRagLint.Query.ImplementorCounts, [drag-lint]DRagLint.Query.Implementors, [drag-lint]DRagLint.Refactor.Rename, [drag-lint]DRagLint.Refactor.Unwith, [drag-lint]DRagLint.Resolver.TypeAt, [drag-lint]DRagLint.Storage.SQLite, [drag-lint]DRagLint.V151.EXC.Support, [drag-lint]DRagLint.V151.OO, [drag-lint]DRagLint.V156.FACTA.Support, [drag-lint]DRagLint.V156.MEMB.Support, [drag-lint]DRagLint.V200.RuleSec2, [drag-lint]DRagLint.V210.EmptyMessage, [drag-lint]DRagLint.V210.ExceptionFormat, [drag-lint]DRagLint.V270.ClassChain, [drag-lint]DRagLint.V270.DocCref, [drag-lint]DRagLint.V270.MemberHides, [drag-lint]DRagLint.V312.StyleProof</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TTypeAncestor = record
    Name    : string ;
    Kind    : string ;
    Resolved: Boolean;
    SymbolId: Int64  ;
    FileId  : Int64  ;
    Ordinal : Integer; // position in the declaring type's heritage list (direct edges)
    /// <summary>v1.13: the name of the class a late-resolved TYPE ALIAS edge
    /// actually landed on, when that differs from <c>Name</c>; '' otherwise.
    /// <c>Name</c> always stays the ancestor name as WRITTEN in the heritage
    /// list.</summary>
    /// <remarks>One ancestor, two names -- never a second ROW and never an
    /// overwritten <c>Name</c>; GetTransitiveAncestors' assignment site states
    /// why both of those break a consumer. Match with MatchesName, never with
    /// <c>SameText(A.Name, X)</c>. Pinned by
    /// tests\autotest\run_ancestors_alias_target_name.ps1.</remarks>
    ResolvedName: string;
    /// <summary>v23: the instantiation's argument list as written on the edge
    /// ('T', 'TFoo', 'string, TBar'); '' when the ancestor was named without
    /// arguments. Arity = GenericArity(TypeArgs) when non-empty.</summary>
    TypeArgs: string;
    /// <summary>True when AName names this ancestor -- either as WRITTEN in the
    /// heritage list (<c>Name</c>) or as the class a type alias resolved to
    /// (<c>ResolvedName</c>). The by-name ancestry test; use it instead of
    /// <c>SameText(A.Name, X)</c>, which misses every alias target.</summary>
    /// <param name="AName">Candidate ancestor name; compared case-insensitively.
    /// An empty AName never matches.</param>
    /// <returns>True when AName equals Name or ResolvedName.</returns>
    /// <remarks>
    /// Pure; no side effects.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.IsComponentType (DRagLint.Convert.PropTree.pas), DRagLint.Doc.CoveredBy.TIndexTests.IsFixture (DRagLint.Doc.CoveredBy.pas), DRagLint.Index.CallResolver.TCallResolver.TakesResultAsIs (DRagLint.Index.CallResolver.pas), DRagLint.Lint.ProjectRules.CollectUsesGlobalCensus.IsDataModuleClass (DRagLint.Lint.ProjectRules.pas), DRagLint.LSP.Completion.EnclosingTypeDescendsFrom (DRagLint.LSP.Completion.pas) (+6 more)</para>
    /// <para>Calls: System.SysUtils.SameText/2</para>
    /// <para>Reads: Name, ResolvedName</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MatchesName(const AName: string): Boolean;
  end;

  /// <summary>v15: one helper-target edge -- a `record helper for T` /
  /// `class helper for T` declaration linked to its target type T. Captured
  /// first-class so the enum-helper generator's create-only-if-missing guard
  /// and the enum-helper-separate-units lint rule never string-parse heritage.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [drag-lint]declaration (DRagLint.Index.CallResolver.pas) ?, [drag-lint]declaration (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoHelpersOf (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.RecordHelperMethod (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Index.CallResolver.ProjectHelperHides (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ActiveHelperAt (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ActiveHelperOf (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ActiveTypeHelper (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.CollectMethodsAt.AddHelper (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.HelperEdgesOf (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryTypeHelpedBy (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupMethodOnType.AddHelperMethods (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NamedHelperEdges (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.HelperCands (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.TLibraryOracle.HelpersDeclare (DRagLint.Index.LibraryOracle.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectEnumHelperSeparateUnits (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Refactor.EnumHelper.TEnumHelperRefactoring.Resolve (DRagLint.Refactor.EnumHelper.pas) ?,
  /// [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.BuildClosure.AddHelpers (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.BuildClosure.AddHelpers.Offer (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]DRagLint.Storage.SQLite.ReadHelperEdges (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.BeginPassReadMemo (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindHelpersOfType (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindHelpersOfTypeSymbol (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.V270.ClassChain.TClassChain.HelperHas (DRagLint.V270.ClassChain.pas) ?, [drag-lint]DRagLint.V290.NewbComment.TCommentReader.IsOpenQuestion (DRagLint.V290.NewbComment.pas) ?, [drag-lint]DRagLint.V312.StyleProof.HelperTakesOver (DRagLint.V312.StyleProof.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Core.Interfaces, [drag-lint]DRagLint.Diagnostics.FlowChecks, [drag-lint]DRagLint.Index.CallResolver, [drag-lint]DRagLint.Index.LibraryOracle, [drag-lint]DRagLint.Lint.ProjectRules, [drag-lint]DRagLint.Refactor.EnumHelper, [drag-lint]DRagLint.Refactor.Unwith, [drag-lint]DRagLint.Storage.SQLite, [drag-lint]DRagLint.V270.ClassChain, [drag-lint]DRagLint.V290.NewbComment, [drag-lint]DRagLint.V312.StyleProof</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  THelperEdge = record
    HelperSymbolId: Int64 ;
    TargetName    : string;
    TargetSymbolId: Int64 ;
    TargetFileId  : Int64 ;
    HelperKind    : string; // 'record' | 'class'
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [drag-lint]declaration (DRagLint.Doc.Drift.pas) ?, [drag-lint]declaration (DRagLint.Index.CallResolver.pas) ?, [drag-lint]declaration (DRagLint.Index.CallSites.pas) ?, [drag-lint]declaration (DRagLint.Lint.ClassMetrics.pas) ?, [drag-lint]declaration (DRagLint.Lint.InitSections.pas) ?, [drag-lint]declaration (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]declaration (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]declaration (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]declaration (DRagLint.Lint.SharedScope.pas) ?, [drag-lint]declaration (DRagLint.Lint.SpeculativeGenerality.pas) ?, [drag-lint]declaration (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.UnusedEnumValue.pas) ?, [drag-lint]declaration (DRagLint.Lint.UsesAudit.pas) ?, [drag-lint]declaration (DRagLint.Lint.UsesCertainty.pas) ?,
  /// [drag-lint]declaration (DRagLint.LSP.Server.pas) ?, [drag-lint]declaration (DRagLint.MCP.Server.pas) ?, [drag-lint]declaration (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]declaration (DRagLint.Parser.DFM.pas) ?, [drag-lint]declaration (DRagLint.Parser.Sql.pas) ?, [drag-lint]declaration (DRagLint.Query.Callers.pas) ?, [drag-lint]declaration (DRagLint.Query.CopyShadow.pas) ?, [drag-lint]declaration (DRagLint.Query.UsageScope.pas) ?, [drag-lint]declaration (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]declaration (DRagLint.Report.ComponentCode.pas) ?, [drag-lint]declaration (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]declaration (DRagLint.Report.CycleHub.pas) ?, [drag-lint]declaration (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]declaration (DRagLint.Storage.SQLite.pas) ?, [drag-lint]declaration (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]declaration (DRagLint.Wiring.pas) ?, [drag-lint]DRagLint.Analysis.LintTree.CollectNameJoinFindings (DRagLint.Analysis.LintTree.pas) ?,
  /// [drag-lint]DRagLint.Analysis.LintTree.CollectRoutineFindings (DRagLint.Analysis.LintTree.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.IsFileAttributeWriter (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.IsPlainWordCall (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.OpensForReading (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.AddOperatorUses (DRagLint.Analysis.PurityStage.pas), [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.AddSelfLazyFields (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.AddVarFieldWrites (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.AppendsPlainText (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.BoundCall (DRagLint.Analysis.PurityStage.pas) ?,
  /// [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.CalleeSignatures (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.CallRef (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.CallsIntrinsic (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.CollectEscapes (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.CollectMemoStatics (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.CollectSentinelGlobals (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.DeclaredTypeOf (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.EdgeCall (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.EnclosingCall (DRagLint.Analysis.PurityStage.pas) ?,
  /// [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.GlobalDropped (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.IsAppendChain (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.IsBound (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.IsImplicitProcCall (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.IsInheritedLibraryCall (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.IsMemoFillCall (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.IsOwnBuilderUse (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.IsOwnBuilderUse.IsRealClass (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.IsOwnImplGlobal (DRagLint.Analysis.PurityStage.pas) ?,
  /// [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.IsPlainAtom (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.LazyMemberWrite (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.LibraryCall (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.LibTargetOf (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.MayBeUnknownCall (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.MemberRef (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.NonLocalWrite (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.PrecededByInherited (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.ScanFiles (DRagLint.Analysis.PurityStage.pas) ?,
  /// [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.ScanRoutine (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.SeedVarArguments (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.SubscriptRef (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.UnfollowedForInSite (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Charts.FieldEvents.CallsOfEventCode (DRagLint.Charts.FieldEvents.pas) ?, [drag-lint]DRagLint.Charts.Q.WhoCalls.CollapseRefsAtSameSite (DRagLint.Charts.Q.WhoCalls.pas) ?, [drag-lint]DRagLint.Charts.Q.WhoCalls.DropRefsThatCannotBeCallers (DRagLint.Charts.Q.WhoCalls.pas) ?, [drag-lint]DRagLint.Charts.Q.WhoCalls.EmitTree (DRagLint.Charts.Q.WhoCalls.pas) ?, [drag-lint]DRagLint.Charts.Q.Wiring.Emit (DRagLint.Charts.Q.Wiring.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.DoFindCallees (DRagLint.CLI.CallGraph.pas) ?,
  /// [drag-lint]DRagLint.CLI.CallGraph.EmitExternalCallees (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoDumpRefs (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.AppendReferencesJson (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryTypeUsage (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryUnitUsage (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryUnitUsageProjectWide (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoUsages (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoUsages.GroupFor (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoUsesFix (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoUsesFixSweep (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.Wiring.DoWiring (DRagLint.CLI.Wiring.pas) ?,
  /// [drag-lint]DRagLint.Context.Bundler.CallersOfTarget (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.CallersOfTarget.TokenKey (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.CollectLibraryCalls (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.DistinctCallSites (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.LabelledExternalTarget (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.OracleTarget (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.TContextBundler.Build (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Convert.Apply.BoundAccessSites (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.BoundAccessSites.SiteIsBound (DRagLint.Convert.Apply.pas), [drag-lint]DRagLint.Convert.Apply.CollectPasUses.AddWithSites (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindConstructionSites (DRagLint.Convert.Apply.pas) ?,
  /// [drag-lint]DRagLint.Convert.Apply.FindDescendantUses.CollectCodeUses (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindInheritedCodeUses (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindInheritedCodeUses.CollectUnbound (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindMemberAccessSites (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.UnresolvedValueCastSites (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.GlyphVacuum.CountRuntimeRefs (DRagLint.Convert.GlyphVacuum.pas) ?, [drag-lint]DRagLint.Convert.UsesReconcile.TReconciler.CollectNames (DRagLint.Convert.UsesReconcile.pas) ?, [drag-lint]DRagLint.Core.Indexer.IncRefKey (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.MergeIncVariantParses (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.ExtractFacts.ExtractRefs (DRagLint.Core.Indexer.pas) ?,
  /// [drag-lint]DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped.AtTypeUse (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped.AtUnitHead (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped.RefEnd (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped.SiteTargetType (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMutableGlobalVars (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMutableGlobalVars.EnclosingIsSection (DRagLint.Diagnostics.AstChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMutableGlobalVars.SoleWriterRoutine (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMutableGlobalVars.WritesOf (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMutableGlobalVars.WrittenOnlyInInitialization (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.CheckProc.ConsiderEnumRead (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.RefAt (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.OnlyCalled (DRagLint.Diagnostics.DeadCodeChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.EnumOrdinalCast.TEnumOrdinalCastChecker.Check (DRagLint.Diagnostics.EnumOrdinalCast.pas) ?, [drag-lint]DRagLint.Diagnostics.EnumOrdinalCast.TEnumOrdinalCastChecker.Check.EnumCastTarget (DRagLint.Diagnostics.EnumOrdinalCast.pas) ?, [drag-lint]DRagLint.Diagnostics.EnumOrdinalCast.TEnumOrdinalCastChecker.Check.EnumTypeOfExpr (DRagLint.Diagnostics.EnumOrdinalCast.pas) ?, [drag-lint]DRagLint.Diagnostics.EnumOrdinalCast.TEnumOrdinalCastChecker.Check.RefAt (DRagLint.Diagnostics.EnumOrdinalCast.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Doc.BareCalls.ReadsUnboundName (DRagLint.Doc.BareCalls.pas) ?, [drag-lint]DRagLint.Doc.Drift.CallbackArgumentRaises (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.CallbackArgumentRaises.RunsAParameter (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.LibraryCallRaises (DRagLint.Doc.Drift.pas) ?,
  /// [drag-lint]DRagLint.Doc.Drift.LibraryShapeRaises (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.RoutineStillCallsLibrary (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.ShapeRefsOf (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.ShapeRefsOfFile (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.TRaiseMemo.Create (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.UnresolvedCallsOf (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.ViaTagStillHolds (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Facts.AddUsedInUnits (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.KnownOsRaiser (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.RefIsOwnMemberSelfRef (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Fix.Stmt.SameSpelledUses (DRagLint.Fix.Stmt.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.EndsValueAt (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.ParenlessIsReceiver (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AcrossHosts (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ActiveHelperAt (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ActiveHelperOf (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ActiveTypeHelper (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AddCrossUnitParenlessOverloads (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AdoptCopyAnswer (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AssignedSlotType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AssignedTypeText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BareCallInNearScopes (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BareReadSite (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BindBareIntrinsic (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BindCompilerName (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BindLibraryTypeName (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BindProceduralSlot (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.CalleeTakesProcedural (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ChainDeclaredText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ChainEnumeratedText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ChainLibraryText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ChainValueType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.CollectMethodsAt (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.CopyInheritedMember (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType.GenericTailElement (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType.LiteralElementText (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType.OracleTailText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType.ParenlessElementText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType.ReceiverChainText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType.SelectorChainText (DRagLint.Index.CallResolver.pas),
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType.StringExprText (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.FillInstanceMemberType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.FindParenlessCandidates (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ForInIntrinsicTarget (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.GenericCallStep (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.HelperChainText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.HelperMemberKind (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.HelperValueAt (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.HostsOfRef (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.InitBareResultText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.InitMemberResultText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.InitResultText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.InlineInitCallType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.InlineInitHeadIsValue (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.InsideAnonymousMethod (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.IntrinsicResultText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.IsAddressTakenProcedure (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.IsMemberProcValue (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.JoinLibraryOverloads (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.KeepStoredExternal (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LayerVerdict (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LevelMemberKind (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LexicalParenlessLookup (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LexicalScopeDeclaresValue (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryAncestorHasRoutine (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryAncestorMember (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryAncestorValueText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryFunctionResultText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryHidesBareCall (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryMemberHides (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryMemberResultText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryNamesCastType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryTypeInScope (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LocalCastTypeAt (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LocalInScopeAt (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupLibraryTypeHelper (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupMethodAtSite (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupTypeName (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupTypeName.DropForwardsAndTwins (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupTypeName.SiteGenericAt (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupUnitQualifiedRoutine (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LookupUnitQualifiedValue (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.MarkLibraryMemberCall (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.MemberAccessMode (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.MemberLevelOf (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.MemberVisibleFrom (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.MergedUnitOverloadPick (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.MultiHostRef (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NameNearerThanUnit (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NamesUsedUnit (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.NearestUnitValue (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.OuterLocalInScopeAt (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ParenlessIsProcValue (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresBare (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresInReach (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ProjectDeclaresTypeAtSite (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.QualifiedValueTarget (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.RefElementType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.RefStaticType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.RefSubscriptType (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveAttribute (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveBareMemberRead (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveBareValueRead (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveDeclaredMember (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveEnumCast (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveEnumValueRead (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveExceptionType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveIndexAccess (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryRead (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryTypeUse (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveOneWithReason (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveParenlessRead (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveTypeRead (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveTypeUse (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveWriteEdge (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveWriteRef (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResultTypeAt (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.RoutineDeclaresName (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ScopeSymbolAt (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ScopeWriteTarget/7 (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.SiteInRoutine (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.SiteTypeByUses (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.SiteUsesInOrder (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfCallChain (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfFunctionResult/2 (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfFunctionResult/4 (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfGenericChain (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfInheritedReceiver (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfOrdinaryName (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfReceiverTail (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfRecordFieldPath (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeOfSelectorChain.TypeUnitQualifiedHead (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeReceiver/2 (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeReceiver/3 (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeReceiverCore.GenericCastNamesType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeReceiverThroughWith/3 (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.TypeReceiverThroughWith/4 (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UnitCastTypeAt (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UnitQualifiedFunctionText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UnitScopeWriteTarget (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UnshadowedUnitFile (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UsedUnitValueWinner (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ValueDeclaredText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ValueElementTypeText (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ValueUseEdge (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.VisibleCastType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.WithChainStep (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.WithEntityType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.WithHeadUndecided (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.WithLayerLibraryMember (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.WithLibraryStep (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.WithMayOwn (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.WithReceiverType (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.WithScopeAt/6 (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.WithScopeAt/7 (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallSites.LibraryCallsWithoutParentheses (DRagLint.Index.CallSites.pas), [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run.ComputeFeatureEnvy (DRagLint.Lint.ClassMetrics.pas) ?, [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run.GetRefs (DRagLint.Lint.ClassMetrics.pas) ?,
  /// [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run.SpotKey (DRagLint.Lint.ClassMetrics.pas) ?, [drag-lint]DRagLint.Lint.DataModuleFormGlobal.CollectDataModuleFormGlobal.ScanModule (DRagLint.Lint.DataModuleFormGlobal.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.IsValueAlias (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.CallsUnprovenLibraryRoutine (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.FreesOwnLocal (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.IsLibraryReadCall (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.IsProvenFreeCall (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.IsRegexMatchCall (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.StateCallsAreFills (DRagLint.Lint.EffectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.EnumOrdinalPersisted.CollectEnumOrdinalPersisted.ScanFile (DRagLint.Lint.EnumOrdinalPersisted.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.RoutineOf (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixProof.Declared (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.TProof.Symbol (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.RefKeysOfFile (DRagLint.Lint.IncludeCycleRules.pas) ?, [drag-lint]DRagLint.Lint.InitSections.CollectHeavyInitialization (DRagLint.Lint.InitSections.pas), [drag-lint]DRagLint.Lint.InitSections.CollectHeavyInitialization.AccessorOf (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.CollectHeavyInitialization.LibraryTarget (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.CollectHeavyInitialization.Note (DRagLint.Lint.InitSections.pas) ?,
  /// [drag-lint]DRagLint.Lint.InitSections.CollectHeavyInitialization.NoteLibrary (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.CollectHeavyInitialization.NoteVia (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.HasMemberTwin (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.HeavyCategoryOfRef (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.IsAssignedMember (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.IsValueUse (DRagLint.Lint.InitSections.pas), [drag-lint]DRagLint.Lint.InitSections.LibraryHeavy (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.LibraryHeavy.RefsOfLib (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.ShadowsBareFileRoutine (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TFreeingCalls.FreesAt (DRagLint.Lint.InitSections.pas) ?,
  /// [drag-lint]DRagLint.Lint.InitSections.TFreeingCalls.LibraryRoutine (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TInitGraph.Create (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TInitGraph.EdgesOf (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TInitGraph.LoadRefsOfFile (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TInitGraph.Reach (DRagLint.Lint.InitSections.pas), [drag-lint]DRagLint.Lint.InitSections.TInitGraph.RefsOf (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TOrderWalk.AddFinding (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TOrderWalk.CheckBody (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TOrderWalk.MentionKey (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TProcVarIndex.LoadTargets (DRagLint.Lint.InitSections.pas) ?,
  /// [drag-lint]DRagLint.Lint.InitSections.TProcVarIndex.VarOf (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.Judge (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.JudgeBare (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.JudgeHead (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.JudgeTyped (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.TOpaqueScan.VisibleProjectRoutine (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectCircularUsesDetailed.CouplingLines (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectQueryNameWithEffect.IsCacheMemberEdge (DRagLint.Lint.ProjectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.ProjectRules.KeepsForeignLayout (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TInlineNeeds.Load (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.InitSectionInfo.InfoIn (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.IsOwnUnitOnly (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.NoteUnboundWrite (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.Queue (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.Take (DRagLint.Lint.ReadNeverAssigned.pas) ?,
  /// [drag-lint]DRagLint.Lint.ReadNeverAssigned.SiblingRefWrites (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.CallsRecordMethod (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.Classify (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.HandsOverCharArray (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.IsMade (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.MayFill (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.OpensWith (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.ReadNeverAssigned.TCollector.ReadsOverlay (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]DRagLint.Lint.SharedScope.TSiblingRefsByName.Create (DRagLint.Lint.SharedScope.pas) ?,
  /// [drag-lint]DRagLint.Lint.SharedScope.TSiblingRefsByName.Load (DRagLint.Lint.SharedScope.pas) ?, [drag-lint]DRagLint.Lint.SharedScope.TSiblingRefsByName.Load.AddRow (DRagLint.Lint.SharedScope.pas) ?, [drag-lint]DRagLint.Lint.SharedScope.TSiblingRefsByName.RefsNaming (DRagLint.Lint.SharedScope.pas) ?, [drag-lint]DRagLint.Lint.SpeculativeGenerality.IsContainerResolved (DRagLint.Lint.SpeculativeGenerality.pas) ?, [drag-lint]DRagLint.Lint.SpeculativeGenerality.IsHeld (DRagLint.Lint.SpeculativeGenerality.pas) ?, [drag-lint]DRagLint.Lint.SpeculativeGenerality.TFileMemo.ReferencesTo (DRagLint.Lint.SpeculativeGenerality.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintReadCache.Create (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.ExternalTargetOf (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.ReceiverTypeOf (DRagLint.Lint.TaintRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.RefsAt (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.ResolveUncached (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.SinkRow (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.StorageOf (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.ThreadGuard.TThreadGuard.IsPlainArray (DRagLint.Lint.ThreadGuard.pas) ?, [drag-lint]DRagLint.Lint.ThreadGuard.TThreadGuard.QuietName (DRagLint.Lint.ThreadGuard.pas) ?, [drag-lint]DRagLint.Lint.ThreadGuard.TThreadGuard.Watched (DRagLint.Lint.ThreadGuard.pas) ?, [drag-lint]DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.NotePair (DRagLint.Lint.UnusedEnumValue.pas) ?, [drag-lint]DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.ScanFile (DRagLint.Lint.UnusedEnumValue.pas),
  /// [drag-lint]DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.UnboundValue (DRagLint.Lint.UnusedEnumValue.pas) ?, [drag-lint]DRagLint.Lint.UnusedEnumValue.EnumeratorCalls (DRagLint.Lint.UnusedEnumValue.pas) ?, [drag-lint]DRagLint.Lint.UnusedEnumValue.InSpan (DRagLint.Lint.UnusedEnumValue.pas) ?, [drag-lint]DRagLint.Lint.UnusedEnumValue.IsIteratedType (DRagLint.Lint.UnusedEnumValue.pas) ?, [drag-lint]DRagLint.Lint.UnusedGlobal.TSiblingRefIndex.NamedElsewhere (DRagLint.Lint.UnusedGlobal.pas) ?, [drag-lint]DRagLint.Lint.UsesAudit.TUsesAuditor.Audit (DRagLint.Lint.UsesAudit.pas) ?, [drag-lint]DRagLint.Lint.UsesAudit.TUsesAuditor.UnitsCredited (DRagLint.Lint.UsesAudit.pas) ?, [drag-lint]DRagLint.Lint.UsesAudit.TUsesAuditor.UnitsOfRef (DRagLint.Lint.UsesAudit.pas) ?, [drag-lint]DRagLint.Lint.UsesCertainty.IsRegistrationRef (DRagLint.Lint.UsesCertainty.pas) ?, [drag-lint]DRagLint.Lint.UsesCertainty.TUsesCertainty.BoundToMember (DRagLint.Lint.UsesCertainty.pas) ?,
  /// [drag-lint]DRagLint.Lint.UsesCertainty.TUsesCertainty.ClassifyMovable (DRagLint.Lint.UsesCertainty.pas) ?, [drag-lint]DRagLint.Lint.UsesCertainty.TUsesCertainty.EffectOf (DRagLint.Lint.UsesCertainty.pas) ?, [drag-lint]DRagLint.LSP.Feature.CallHierarchy.Outgoing (DRagLint.LSP.Feature.CallHierarchy.pas) ?, [drag-lint]DRagLint.LSP.Feature.ExecuteCommand.ShowCallers (DRagLint.LSP.Feature.ExecuteCommand.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.AddBoundReferences (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.ComputeReferences (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.HandleUsages (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.HandleUsages.GroupFor (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.LocationFromRef/1 (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.LocationFromRef/2 (DRagLint.LSP.Server.pas) ?,
  /// [drag-lint]DRagLint.MCP.Server.TMCPServer.FindCallersText (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.MCP.Server.TMCPServer.FormatReferences (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.MCP.Server.TMCPServer.FormatReferencesWithContext (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.MCP.Server.UsagesText (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.EmitCallLiteralArgs (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.EmitIndexAccessRef (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.TWalkState.Create (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.TWalkState.EmitRef (DRagLint.Parser.Delphi13.pas), [drag-lint]DRagLint.Parser.DFM.TDfmState.Create (DRagLint.Parser.DFM.pas) ?, [drag-lint]DRagLint.Parser.DFM.TDfmState.EmitRef (DRagLint.Parser.DFM.pas), [drag-lint]DRagLint.Parser.Sql.TSqlState.AddRef (DRagLint.Parser.Sql.pas),
  /// [drag-lint]DRagLint.Parser.Sql.TSqlState.Create (DRagLint.Parser.Sql.pas) ?, [drag-lint]DRagLint.Query.Callers.CallRefsOnly (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.CollapseRefsAtSameSite (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.DefaultIndexRefsOf (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.DropMemberAccessUnderCall (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.DropRefsThatCannotBeCallers (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.NameCallersForName (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.TArgClassifier.Create (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.TArgClassifier.IsWriteThrough (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.TArgClassifier.RefsNamed (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.TArgClassifier.TargetOf (DRagLint.Query.Callers.pas) ?,
  /// [drag-lint]DRagLint.Query.Callers.UnboundUsersForName (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.UsageBucketIn (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.UsageBucketOf (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.UsageRefsForName (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.WithArgumentUse (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.CopyShadow.KeepRefs (DRagLint.Query.CopyShadow.pas) ?, [drag-lint]DRagLint.Query.HappensBefore.Roots.THbEscapeClassifier.IsCallRefAt (DRagLint.Query.HappensBefore.Roots.pas) ?, [drag-lint]DRagLint.Query.HappensBefore.Roots.THbEscapeClassifier.IsExportedByClause (DRagLint.Query.HappensBefore.Roots.pas) ?, [drag-lint]DRagLint.Query.UsageScope.BindUsageAt (DRagLint.Query.UsageScope.pas) ?, [drag-lint]DRagLint.Query.UsageScope.BoundUsageRefs (DRagLint.Query.UsageScope.pas) ?,
  /// [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.Build (DRagLint.Refactor.Rename.pas) ?, [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.UnresolvedCandidateNotes (DRagLint.Refactor.Rename.pas) ?, [drag-lint]DRagLint.Refactor.Rename.UnresolvedCandidates (DRagLint.Refactor.Rename.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.TSafeDeleteRefactoring.Build (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.ArgumentUse (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.FieldWriter (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]DRagLint.Report.ComponentCode.TCodeReader.ReadTargets (DRagLint.Report.ComponentCode.pas) ?, [drag-lint]DRagLint.Report.ComponentCode.TCodeReader.ReadUnits (DRagLint.Report.ComponentCode.pas) ?, [drag-lint]DRagLint.Report.ComponentCode.TCodeReader.ReadUses (DRagLint.Report.ComponentCode.pas) ?, [drag-lint]DRagLint.Report.ComponentCode.TCodeReader.TargetOf (DRagLint.Report.ComponentCode.pas) ?,
  /// [drag-lint]DRagLint.Report.CycleEdge.BuildEdgeSurfaces (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.RefsAt (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.BareBodyRefs (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.CarryChainMember (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.CarryUse (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.CheckCastChainMembers (DRagLint.Report.CycleEdge.pas), [drag-lint]DRagLint.Report.CycleEdge.TMemberPlan.FirstCarry (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.AddRef (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.BindBare (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.CollectRefs (DRagLint.Report.CycleEdge.pas) ?,
  /// [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.Create (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.IsCall (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.IsLocal (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.TakeBareRef (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.TakeCastMembers (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.TakeClassMemberAccess (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.TakeMemberAccess (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.TakeReceiverRef (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.TargetKeys (DRagLint.Report.CycleEdge.pas) ?,
  /// [drag-lint]DRagLint.Report.CycleHub.TGroupFacts.Create (DRagLint.Report.CycleHub.pas) ?, [drag-lint]DRagLint.Report.CycleHub.TGroupFacts.TargetUnit (DRagLint.Report.CycleHub.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.CycleRefsFromFile (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.CachedRefsFromFile (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.IsLocalName (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.Resolve (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCycleReadMemo.Create (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCycleReadMemo.RefsFromFile (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Resolver.TypeAt.BindFromIndexedRef (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]DRagLint.Resolver.TypeAt.TTypeAtResolver.Resolve/4 (DRagLint.Resolver.TypeAt.pas),
  /// [drag-lint]DRagLint.Resolver.TypeAt.TTypeAtResolver.ResolveRenameTarget (DRagLint.Resolver.TypeAt.pas), [drag-lint]DRagLint.Storage.SQLite.RawReferenceAt (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.RawUnplacedCalls (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TRawStatement.RefRows (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TRawStatement.UnplacedCallRows (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.BindRefStream (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindCallersByName (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindCallersByNameWithContext (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindDiResolveSites (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindDiUnresolved (DRagLint.Storage.SQLite.pas),
  /// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindEventHandlersForForm (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindReferenceAt (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindReferencesTo (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindRefsNamingInFiles (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetReferencesFromFile (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetUnresolvedCallsFromSymbol (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveCallTargets (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveCallTargets.HasCallBeside (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveEnumValueRefs (DRagLint.Storage.SQLite.pas),
  /// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveLibraryReadRefs (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveLibraryTypeUseRefs (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveMemberReadRefs (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveParenlessCallRefs (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveRefTypes (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveValueReadRefs (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveWriteRefs (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ScopeMainBlock (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.UpsertReference (DRagLint.Storage.SQLite.pas) ?,
  /// [drag-lint]DRagLint.V152.ATLB.Support.GatherTightRefs (DRagLint.V152.ATLB.Support.pas) ?, [drag-lint]DRagLint.V152.ATLB.Support.TMemberPrivacy.Find (DRagLint.V152.ATLB.Support.pas) ?, [drag-lint]DRagLint.V152.ATLB.Support.UsedOutsideOwnClass (DRagLint.V152.ATLB.Support.pas) ?, [drag-lint]DRagLint.V152.PROJ2.Support.FindUnitsUsedByNoUnit (DRagLint.V152.PROJ2.Support.pas) ?, [drag-lint]DRagLint.V152.PROJ2.Support.RegistersInContainer (DRagLint.V152.PROJ2.Support.pas) ?, [drag-lint]DRagLint.V152.UNCONN.Support.RefsReachField (DRagLint.V152.UNCONN.Support.pas) ?, [drag-lint]DRagLint.V156.G32.Support.TG32Checks.Check (DRagLint.V156.G32.Support.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.CheckAmbiguousUnitReference (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.MakeFinding (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.MemberAccessPositions (DRagLint.V156.OOA1.Support.pas) ?,
  /// [drag-lint]DRagLint.V156.OOA1.Support.PositionKey (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.TNarrowScan.IsContainerCount (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.TNarrowScan.SourceIsPlainValue (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]DRagLint.V156.OOB1.Support.AddressTaken (DRagLint.V156.OOB1.Support.pas) ?, [drag-lint]DRagLint.V156.OOB1.Support.EndsGivenUp (DRagLint.V156.OOB1.Support.pas) ?, [drag-lint]DRagLint.V156.OOB1.Support.TOOB1Checks.FieldsCouldBeLocal (DRagLint.V156.OOB1.Support.pas) ?, [drag-lint]DRagLint.V156.OOB1.Support.UseOf (DRagLint.V156.OOB1.Support.pas) ?, [drag-lint]DRagLint.V171.RuleRes.TResScan.TargetOf (DRagLint.V171.RuleRes.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.CheckedBefore (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.ChecksInside (DRagLint.V200.RuleSec2.pas) ?,
  /// [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.IsCheckRef (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.OpenPath (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.RefsOf (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V210.DefaultArgument.CalledRoutine (DRagLint.V210.DefaultArgument.pas) ?, [drag-lint]DRagLint.V270.CallPaths.TCallPaths.HasUnknownName (DRagLint.V270.CallPaths.pas) ?, [drag-lint]DRagLint.V280.FontRules.ProjectChecks (DRagLint.V280.FontRules.pas) ?, [drag-lint]DRagLint.V290.HandOver.OtherFiles (DRagLint.V290.HandOver.pas) ?, [drag-lint]DRagLint.V312.StyleProof.WantedAt (DRagLint.V312.StyleProof.pas) ?, [drag-lint]DRagLint.Wiring.BuildWiringJson (DRagLint.Wiring.pas) ?, [drag-lint]DRagLint.Wiring.DropForeignFormBindings (DRagLint.Wiring.pas) ?, [drag-lint]DRagLint.Wiring.FormEventHandlers (DRagLint.Wiring.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.Analysis.LintTree, [drag-lint]DRagLint.Analysis.PurityStage, [drag-lint]DRagLint.Charts.FieldEvents, [drag-lint]DRagLint.Charts.Q.WhoCalls, [drag-lint]DRagLint.Charts.Q.Wiring, [drag-lint]DRagLint.CLI.CallGraph, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.QueryVerbs, [drag-lint]DRagLint.CLI.UsesVerbs, [drag-lint]DRagLint.CLI.Wiring, [drag-lint]DRagLint.Context.Bundler, [drag-lint]DRagLint.Convert.Apply, [drag-lint]DRagLint.Convert.GlyphVacuum, [drag-lint]DRagLint.Convert.UsesReconcile, [drag-lint]DRagLint.Core.Indexer, [drag-lint]DRagLint.Core.Interfaces, [drag-lint]DRagLint.Diagnostics.AstChecks, [drag-lint]DRagLint.Diagnostics.DeadCodeChecks, [drag-lint]DRagLint.Diagnostics.EnumOrdinalCast, [drag-lint]DRagLint.Diagnostics.FlowChecks, [drag-lint]DRagLint.Doc.BareCalls, [drag-lint]DRagLint.Doc.Drift, [drag-lint]DRagLint.Doc.Facts, [drag-lint]DRagLint.Fix.Stmt, [drag-lint]DRagLint.Index.CallResolver,
  /// [drag-lint]DRagLint.Index.CallSites, [drag-lint]DRagLint.Lint.ClassMetrics, [drag-lint]DRagLint.Lint.DataModuleFormGlobal, [drag-lint]DRagLint.Lint.DfmLoad, [drag-lint]DRagLint.Lint.EffectRules, [drag-lint]DRagLint.Lint.EnumOrdinalPersisted, [drag-lint]DRagLint.Lint.FixPlace, [drag-lint]DRagLint.Lint.FixProof, [drag-lint]DRagLint.Lint.IncludeCycleRules, [drag-lint]DRagLint.Lint.InitSections, [drag-lint]DRagLint.Lint.MissingUses, [drag-lint]DRagLint.Lint.OpaqueToAnalysis, [drag-lint]DRagLint.Lint.ProjectRules, [drag-lint]DRagLint.Lint.ReadNeverAssigned, [drag-lint]DRagLint.Lint.SharedScope, [drag-lint]DRagLint.Lint.SpeculativeGenerality, [drag-lint]DRagLint.Lint.TaintRules, [drag-lint]DRagLint.Lint.ThreadGuard, [drag-lint]DRagLint.Lint.UnusedEnumValue, [drag-lint]DRagLint.Lint.UnusedGlobal, [drag-lint]DRagLint.Lint.UsesAudit, [drag-lint]DRagLint.Lint.UsesCertainty, [drag-lint]DRagLint.LSP.Feature.CallHierarchy, [drag-lint]DRagLint.LSP.Feature.ExecuteCommand,
  /// [drag-lint]DRagLint.LSP.Server, [drag-lint]DRagLint.MCP.Server, [drag-lint]DRagLint.Parser.Delphi13, [drag-lint]DRagLint.Parser.DFM, [drag-lint]DRagLint.Parser.Sql, [drag-lint]DRagLint.Query.Callers, [drag-lint]DRagLint.Query.CopyShadow, [drag-lint]DRagLint.Query.HappensBefore.Roots, [drag-lint]DRagLint.Query.UsageScope, [drag-lint]DRagLint.Refactor.Rename, [drag-lint]DRagLint.Refactor.TextEdit, [drag-lint]DRagLint.Refactor.Unwith, [drag-lint]DRagLint.Report.ComponentCode, [drag-lint]DRagLint.Report.CycleEdge, [drag-lint]DRagLint.Report.CycleHub, [drag-lint]DRagLint.Report.CyclePlan, [drag-lint]DRagLint.Resolver.TypeAt, [drag-lint]DRagLint.Storage.SQLite, [drag-lint]DRagLint.V152.ATLB.Support, [drag-lint]DRagLint.V152.PROJ2.Support, [drag-lint]DRagLint.V152.UNCONN.Support, [drag-lint]DRagLint.V156.G32.Support, [drag-lint]DRagLint.V156.OOA1.Support, [drag-lint]DRagLint.V156.OOB1.Support, [drag-lint]DRagLint.V171.RuleRes, [drag-lint]DRagLint.V200.RuleSec2,
  /// [drag-lint]DRagLint.V210.DefaultArgument, [drag-lint]DRagLint.V270.CallPaths, [drag-lint]DRagLint.V280.FontRules, [drag-lint]DRagLint.V290.HandOver, [drag-lint]DRagLint.V312.StyleProof, [drag-lint]DRagLint.Wiring</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReference = record
    Id         : Int64  ;
    SymbolId   : Int64  ;
    FileId     : Int64  ;
    Kind       : string ;
    NameText   : string ;
    StartLine  : Integer;
    StartCol   : Integer;
    EndLine    : Integer;
    EndCol     : Integer;
    ContextText: string ; // v0.17: surrounding source lines (find-callers --context N)
    // v13 (v0.82): DB id of the innermost routine whose impl body contains this
    // ref's StartLine; 0 when the ref is not inside any routine body. Set by the
    // indexer (per-file attribution) and read back by the ref-reading store
    // methods (NULL -> 0). Distinct from SymbolId (the ref's target slot).
    EnclosingSymbolId: Int64;
    // v(2026-08-16): the text before the dot at this ref's site -- 'Self' for
    // `Self.Run`, 'B' for `B.Run`, '' for a bare `Run` or for a routine passed
    // by name. The refs table has carried receiver_text since v20; TReference
    // simply never surfaced it, and that gap is not cosmetic: it is the only
    // thing distinguishing a QUALIFIED member access from a BARE pass, which is
    // what find-callers --resolved needs to report a callback reach without
    // mislabelling `Self.Run` as one. Populated by the ref-reading store
    // methods; '' when the column is absent (pre-v20 DB) or NULL.
    ReceiverText: string;
    // 2026-10-19 (wave 3 lane G): member_accesses.mode for this ref -- 'read' |
    // 'write' when the resolver bound a qualified field/property access
    // (`AJob.Streaming`, `LJob.Streaming := True`; refs.kind 'member-access'
    // carries no direction of its own). '' when there is no member_accesses
    // row. Filled by FindCallersByName only; `usages` buckets on it.
    // 1.63 X6-1: on WRITE, UpsertReference stores it in refs.access_mode (one of
    // REF_ACCESS_*; '' -> NULL) -- the parser fills it for 'member-access' refs.
    AccessMode: string;
    // item 4 (untypable receivers): refs.receiver_type_text and refs.external_target of the
    // call ref, filled by GetUnresolvedCallsFromSymbol only ('' when NULL or absent column).
    ReceiverTypeText: string;
    ExternalTarget  : string;
    /// <summary>refs.external_kind (wave 147, owner ruling 2026-11-08): '' for a routine target,
    /// EXTERNAL_KIND_INDIRECT for a call through an event property / procedural field (the
    /// target is the PROPERTY), EXTERNAL_KIND_INTRINSIC for a compiler intrinsic (the target is
    /// the synthetic INTRINSIC_DYNARRAY_CREATE). Filled where ExternalTarget is.</summary>
    ExternalKind    : string;
    /// <summary>How the site was bound (XERJ item 3, derived at read time, never stored):
    /// RESOLUTION_EXACT | RESOLUTION_AMBIGUOUS | RESOLUTION_EXTERNAL | RESOLUTION_NAME_ONLY.
    /// Filled by FindCallersByName only (so also by FindCallersByNameWithContext); '' elsewhere.</summary>
    /// <remarks>exact = a certain call_edges row or a resolver-bound refs.symbol_id; ambiguous = an
    /// ambiguous call_edges row; external = refs.external_target is set; name-only = none of
    /// those, the row matched by NAME alone.</remarks>
    Resolution: string;
    /// <summary>2.2 LSPS7P: call_edges.resolved_by of the site's edge -- '' for a DL edge or no edge,
    /// RESOLVED_BY_LSP when the edge was bound from a DelphiLSP type fact.</summary>
    /// <remarks>Filled by FindCallersByName (so also FindCallersByNameWithContext) when the column exists.</remarks>
    ResolvedBy: string;
    /// <summary>2.6 ADDREDGE26: call_edges.edge_kind of the site's edge -- '' for a call, an index without the column or no
    /// edge, CALL_EDGE_KIND_ADDRESS when the site takes the routine's address (`P:= Proc`, `@Proc`) and does not call it.</summary>
    /// <remarks>Filled where ResolvedBy is.</remarks>
    EdgeKind: string;
  end;

  /// <summary>v14 (D5): one resolved call-site edge, written by the
  /// ResolveCallTargets pass and read back by the Called-from / find-callees
  /// queries. Stored Confidence is ALWAYS 'certain' or 'ambiguous' (the two
  /// values the resolver writes to call_edges.confidence).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [drag-lint]declaration (DRagLint.Core.Model.pas) ?, [drag-lint]declaration (DRagLint.Doc.Drift.pas) ?, [drag-lint]declaration (DRagLint.Doc.Facts.pas) ?, [drag-lint]declaration (DRagLint.Index.CallResolver.pas) ?, [drag-lint]declaration (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.InitSections.pas) ?, [drag-lint]declaration (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]declaration (DRagLint.Query.Callers.pas) ?, [drag-lint]declaration (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]declaration (DRagLint.Report.CycleHubSurface.pas) ?, [drag-lint]declaration (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]declaration (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.CalleeSignatures (DRagLint.Analysis.PurityStage.pas) ?,
  /// [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.CallRef (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.Create (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.DeclaredTypeOf (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.EdgeCall (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.IsBound (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.LoadBindings (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.MemberRef (DRagLint.Analysis.PurityStage.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.CalleeSteps (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.DoDumpCallEdges (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.DoFindCallees (DRagLint.CLI.CallGraph.pas) ?,
  /// [drag-lint]DRagLint.CLI.PathConditions.ConditionsOnPath (DRagLint.CLI.PathConditions.pas) ?, [drag-lint]DRagLint.Core.Model.CallEdgesOnly (DRagLint.Core.Model.pas) ?, [drag-lint]DRagLint.Doc.Drift.CallbackArgumentRaises (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.CallEdgesOf (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.CalleeRaisesType (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.DirectCalleeRaises (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.MineLibraryRoutine (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.TRaiseMemo.Create (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.ViaTagStillHolds (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.MineCalleeRaises (DRagLint.Doc.Facts.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AcrossHostsCall (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.AdoptCopyAnswer (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BareCallInNearScopes (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BindBareIntrinsic (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BindCompilerName (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BindLibraryTypeName (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BindProceduralSlot (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.CopyDefaultProperty (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.JoinLibraryOverloads (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.KeepStoredExternal (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.MarkLibraryMemberCall (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveBareMemberRead (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveDeclaredMember (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveIndexAccess (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveOneWithReason (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveParenlessRead (DRagLint.Index.CallResolver.pas),
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveWriteEdge (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ValueUseEdge (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.AddStreamedNames (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.CallsPlainFieldWriter (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.StaysInLocalObject (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.WritesOnlyMemo (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.InitSections.IsValueUse (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TInitGraph.Create (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TInitGraph.EdgesOf (DRagLint.Lint.InitSections.pas) ?,
  /// [drag-lint]DRagLint.Lint.ProjectRules.CollectDiscardedEffectFreeResult.DispatchesToAct (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectQueryNameWithEffect.IsCacheMemberEdge (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintReadCache.Create (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.EdgesOf (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.MemberOf (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.ResolveUncached (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.LSP.Feature.CallHierarchy.Outgoing (DRagLint.LSP.Feature.CallHierarchy.pas) ?, [drag-lint]DRagLint.Query.Callers.TArgClassifier.Create (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.TArgClassifier.EdgesOf (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.TArgClassifier.TargetOf (DRagLint.Query.Callers.pas) ?,
  /// [drag-lint]DRagLint.Query.CallPath.FindShortestCallPath (DRagLint.Query.CallPath.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.TakeMemberAccess (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CycleEdge.TSurfaceBuilder.TargetKeys (DRagLint.Report.CycleEdge.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.MemberAccessOf (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.ObjSlotRefusal (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.ParamBodyRefusal (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.RCallTree.BuildForwardCallTree.Expand (DRagLint.Report.RCallTree.pas) ?, [drag-lint]DRagLint.Storage.SQLite.RawCallEdges (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TRawStatement.EdgeRows (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.DumpAllCallEdges (DRagLint.Storage.SQLite.pas),
  /// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.DumpAllMemberAccesses (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.DumpCallEdgesInFiles (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.DumpMemberAccessesInFiles (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetCallEdgesFromSymbol (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveCallTargets (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveEnumValueRefs (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveMemberReadRefs (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveParenlessCallRefs (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveValueReadRefs (DRagLint.Storage.SQLite.pas) ?,
  /// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveWriteRefs (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.UpsertCallEdge (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.WriteMemberAccess (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.CalleesOf (DRagLint.V156.TAINTEXC.Support.pas) ?, [drag-lint]DRagLint.V171.RuleRes.TResScan.TargetOf (DRagLint.V171.RuleRes.pas) ?, [drag-lint]DRagLint.V290.LibraryProof.OnlyReturns (DRagLint.V290.LibraryProof.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.Analysis.PurityStage, [drag-lint]DRagLint.CLI.CallGraph, [drag-lint]DRagLint.CLI.PathConditions, [drag-lint]DRagLint.Core.Interfaces, [drag-lint]DRagLint.Core.Model, [drag-lint]DRagLint.Doc.Drift, [drag-lint]DRagLint.Doc.Facts, [drag-lint]DRagLint.Index.CallResolver, [drag-lint]DRagLint.Lint.DfmLoad, [drag-lint]DRagLint.Lint.EffectRules, [drag-lint]DRagLint.Lint.InitSections, [drag-lint]DRagLint.Lint.ProjectRules, [drag-lint]DRagLint.Lint.TaintRules, [drag-lint]DRagLint.LSP.Feature.CallHierarchy, [drag-lint]DRagLint.Query.Callers, [drag-lint]DRagLint.Query.CallPath, [drag-lint]DRagLint.Report.CycleEdge, [drag-lint]DRagLint.Report.CycleHubSurface, [drag-lint]DRagLint.Report.CyclePlan, [drag-lint]DRagLint.Report.RCallTree, [drag-lint]DRagLint.Storage.SQLite, [drag-lint]DRagLint.V156.TAINTEXC.Support, [drag-lint]DRagLint.V171.RuleRes, [drag-lint]DRagLint.V290.LibraryProof</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCallEdge = record
    RefId               : Int64 ;
    TargetSymbolId      : Int64 ;
    ReceiverTypeSymbolId: Int64 ;
    Confidence          : string;
    // v20: the call-site RECEIVER TEXT, verbatim as written left of the dot.
    // '' for a bare call AND for `inherited M` (neither has a dot before the
    // name); 'Self'; a bare type or variable name; the FULL dotted chain for a
    // qualified call ('System.JSON.TJSONArray'); or a cast expression, which
    // TryParseCastTarget reduces.
    //
    // Carried on the EDGE record but persisted for EVERY call ref, resolved or
    // not -- the unresolved ones are precisely the ones that need it, because
    // they are what the leaf-name caller bucket draws from. TargetSymbolId = 0
    // does not mean "no receiver to record".
    ReceiverText        : string;
    // item 4 (spec s.4.1), persisted as refs.receiver_type_text: NULL = never resolved by a
    // 1.16 engine (property left unset by the engine means not computed); '' = bare call or a
    // receiver untypable even by name; '<TypeText>' = declared type, leaf-normalised (unit
    // qualifier and generic args stripped, '^' kept); '<TypeText>.<seg>...' = typed up to
    // TypeText with the pending chain segments following; a type-name receiver = the type.
    ReceiverTypeText    : string;
    // v21: the qualified NAME of a target in ANOTHER index (RTL/VCL/DevExpress/
    // Spring), set only when TargetSymbolId = 0. A ref never carries both: a
    // local edge always wins, and cross-DB resolution runs last.
    ExternalTarget      : string;
    // wave 147 (owner ruling 2026-11-08), persisted as refs.external_kind: '' = a routine,
    // EXTERNAL_KIND_INDIRECT = an event property / procedural field (run-time target),
    // EXTERNAL_KIND_INTRINSIC = a compiler intrinsic with a synthetic target name.
    ExternalKind        : string;
    // v(2026-08-16): True when the receiver could NOT be derived from source
    // matching the index -- the file was edited since it was indexed, or could
    // not be read. It means "unknown", NEVER "no receiver", and the persistence
    // step must leave the stored receiver_text alone rather than write ''.
    // Defaults False so Default(TCallEdge) keeps the old meaning (known).
    // See TCallResolver.LinesOf and INBOX-whole-db-resolve-degrades-a-stale-index.
    ReceiverUnknown     : Boolean;
    { 2026-09-16 (property-refs-resolve): a member-access ref that named a
      PROPERTY or FIELD rather than a routine. TargetSymbolId is then the
      MEMBER's id and these three describe the access: MemberMode is 'read' or
      'write' (E3: := after the name, past any indexer, is a write);
      AccessorSymbolId is the getter/setter the mode resolves to -- a METHOD
      (AccessorKind 'method'), which earns a call_edges row, or the backing
      FIELD (AccessorKind 'field'), which earns a member_accesses row only --
      or 0 when the declaration names none this resolver could find. '' /
      0 on every routine edge, so Default(TCallEdge) keeps its old meaning.
      Since resolver 1.9.0-alpha (D22, ruling R15) a UNIT-LEVEL var or const
      named through its unit (`uStyles.SkipRefresh`, rung 3d) carries a
      MemberMode too, with AccessorSymbolId 0: a member_accesses row, no call
      edge. }
    MemberMode          : string;
    AccessorSymbolId    : Int64 ;
    AccessorKind        : string;
    { 2026-09-23 (enum-value-ref-binding): True when TargetSymbolId is an ENUM
      VALUE reached through a qualified member-access (TEnum.value / Unit.value).
      The store then writes refs.symbol_id ONLY -- no call_edges row
      (CanBeCallTarget stays routine-only), no member_accesses row (there is no
      mode/accessor to record). Default False so Default(TCallEdge) keeps its
      meaning. }
    ValueOnly           : Boolean;
    /// <summary>1.68 EXT168-STORE (GitHub #24, contract row GH24ADDR): the kind of the edge,
    /// persisted as call_edges.edge_kind by ISymbolStore.UpsertCallEdge. '' = a CALL (stored
    /// NULL, the meaning of every row an engine before 1.68 wrote); CALL_EDGE_KIND_ADDRESS = the
    /// site takes the routine's ADDRESS (`R.OnPage := HandlePage`, `R.Attach(HandlePage)`) and
    /// does not call it.</summary>
    /// <remarks>Set by the resolver; the store writes it verbatim and does not judge it. An
    /// address edge earns refs.symbol_id exactly as a call edge does (certain only). Default ''
    /// so Default(TCallEdge) keeps its meaning. Ignored when ValueOnly is True (no edge).</remarks>
    EdgeKind            : string;
  end;

  /// <summary>One dispatch_edges row seen from either end (RB-5 P1).</summary>
  /// <remarks>
  /// OtherId is the symbol at the far end: the BASE (interface or
  /// virtual method) when asked from an implementor, the IMPLEMENTOR/overrider
  /// when asked from a base. Kind is 'implements' | 'override'; Confidence is
  /// 'certain' | 'ambiguous'. Read-only view; the resolver owns the rows.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, DRagLint.CLI.Wiring.DoImpact (DRagLint.CLI.Wiring.pas) ?, DRagLint.Doc.FromBase.BasesOf (DRagLint.Doc.FromBase.pas) ?, DRagLint.Doc.FromBase.ShownDoc (DRagLint.Doc.FromBase.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindDispatchLinks (DRagLint.Storage.SQLite.pas) (+10 more)</para>
  /// <para>Used in units: DRagLint.CLI.Wiring, DRagLint.Core.Interfaces, DRagLint.Doc.FromBase, DRagLint.Lint.ProjectRules, DRagLint.Query.Implementors, DRagLint.Storage.SQLite, DRagLint.V152.APP2.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDispatchLink = record
    OtherId    : Int64 ;
    OtherQName : string;
    Kind       : string;
    Confidence : string;
  end;
  /// <summary>v14 (D5): one resolved uses-scope edge -- file AFileId can see
  /// (has in its uses graph, directly) the unit whose file is ATargetFileId.
  /// Bulk-read by TCallResolver to build its per-file in-scope set, mirroring
  /// ResolveAncestry's FileScope map. Both ids are always &gt; 0 (the reader
  /// filters out unresolved uses rows).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), declaration (DRagLint.Storage.SQLite.pas), DRagLint.Index.CallResolver.TCallResolver.BuildMaps (DRagLint.Index.CallResolver.pas), DRagLint.V152.PROJ2.Support.FindUnitsUsedByNoUnit (DRagLint.V152.PROJ2.Support.pas), DRagLint.V152.PROJ2.Support.FindUnlistedClosureOutsideRoots (DRagLint.V152.PROJ2.Support.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Index.CallResolver, DRagLint.Storage.SQLite, DRagLint.V152.PROJ2.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFileScopeEdge = record
    FileId      : Int64;
    TargetFileId: Int64;
  end;

  /// <summary>One unit that would have to be recompiled because it reaches,
  /// directly or transitively, the unit whose interface changed.</summary>
  /// <remarks>
  /// There is no DEPTH field, and that is a measurement rather than an
  /// omission. unit_uses legitimately contains CYCLES -- Delphi allows a
  /// circular reference through the implementation section, and this repo
  /// ships a `circular-uses` rule because of it. The recursive CTE terminates
  /// only because UNION dedupes on the file id alone; carrying a depth column
  /// makes (fid, depth) the dedupe key, so a 2-cycle emits (A,0) (B,1) (A,2)
  /// (B,3) ... forever. MEASURED 2026-09-10 on this repository's own index,
  /// which has 2 such cycles: the fid-only closure is 78 rows in 1.8 ms, while
  /// the depth-carrying form ARTIFICIALLY CAPPED at 200 already returns 4,124
  /// rows -- 53x -- and is non-terminating without the cap. IsDirect carries
  /// the only distinction the fan-out actually needs.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.LintTree.pas), DRagLint.Analysis.LintTree.BuildFindings (DRagLint.Analysis.LintTree.pas), DRagLint.Analysis.LintTree.CollectNameJoinFindings (DRagLint.Analysis.LintTree.pas), DRagLint.Analysis.LintTree.CollectUnchecked (DRagLint.Analysis.LintTree.pas), DRagLint.Analysis.LintTree.CompileDependents (DRagLint.Analysis.LintTree.pas) (+4 more)</para>
  /// <para>Used in units: DRagLint.Analysis.LintTree, DRagLint.Core.Interfaces, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDependentFile = record
    /// <summary>files.id of the dependent.</summary>
    FileId  : Int64;
    /// <summary>Absolute path as the index stores it.</summary>
    Path    : string;
    /// <summary>True when it names the changed unit in its OWN uses clause.</summary>
    IsDirect: Boolean;
  end;

  /// <summary>v14 (D5): a RENDERING value for one resolved (or best-effort
  /// unresolved) caller of a target symbol. Confidence is 'certain' |
  /// 'ambiguous' | 'unverified' -- the last for the no-call_edges-row '?'
  /// bucket surfaced by FindUnresolvedNameCallers. Renderer: 'certain' ->
  /// plain; 'ambiguous'/'unverified' -> append ' ?'.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas), [drag-lint]declaration (DRagLint.Doc.CoveredBy.pas) ?, [drag-lint]declaration (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]declaration (DRagLint.Query.Callers.pas) ?, [drag-lint]declaration (DRagLint.Query.HappensBefore.Roots.pas) ?, [drag-lint]declaration (DRagLint.Site.Model.pas) ?, [drag-lint]declaration (DRagLint.Storage.SQLite.pas) ?, [drag-lint]declaration (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.CallerSteps (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.DoAmbiguousCalls (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]DRagLint.Core.Model.ResolvedCallsOnly (DRagLint.Core.Model.pas) ?, [drag-lint]DRagLint.Doc.CoveredBy.initialization (DRagLint.Doc.CoveredBy.pas) ?, [drag-lint]DRagLint.Doc.CoveredBy.MemoResolvedCallers (DRagLint.Doc.CoveredBy.pas) ?,
  /// [drag-lint]DRagLint.Doc.Facts.ForeignReceiverType (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build.AddUseRows (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build.SkipForeignReceiver (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build.ToFactRef (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.AcceptCallSite (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.CollectUiAccessInThreadTransitive (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.EffectRules.CollectUiAccessInThreadTransitive.CallersOf (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintReadCache.Create (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.CallersParam (DRagLint.Lint.TaintRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.CallersWithin (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.ResolvedCallersOf (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.LSP.Feature.CallHierarchy.Incoming (DRagLint.LSP.Feature.CallHierarchy.pas) ?, [drag-lint]DRagLint.Query.Callers.MemberUsersForName.AddRows (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.RowOfCaller (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.SetterArgWriteEchoes (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.TArgClassifier.AccessOf (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.TArgClassifier.Classify (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.TArgClassifier.IsIntrinsicWrite (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.TArgClassifier.IsWriteThrough (DRagLint.Query.Callers.pas) ?,
  /// [drag-lint]DRagLint.Query.Callers.TArgClassifier.TargetOf (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.TUseDirections.ChangeModesOf (DRagLint.Query.Callers.pas), [drag-lint]DRagLint.Query.Callers.TUseDirections.ModesOf (DRagLint.Query.Callers.pas) ?, [drag-lint]DRagLint.Query.Callers.WithArgumentUse (DRagLint.Query.Callers.pas), [drag-lint]DRagLint.Query.HappensBefore.Roots.THbEscapeClassifier.IsCallRefAt (DRagLint.Query.HappensBefore.Roots.pas) ?, [drag-lint]DRagLint.Query.HappensBefore.Roots.THbEscapeClassifier.ScanCallers (DRagLint.Query.HappensBefore.Roots.pas) ?, [drag-lint]DRagLint.Report.RCallTree.BuildReverseCallTree.Expand (DRagLint.Report.RCallTree.pas) ?, [drag-lint]DRagLint.Site.Model.ResolvedCallersCached (DRagLint.Site.Model.pas) ?, [drag-lint]DRagLint.Storage.SQLite.RawCallers (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.RawNameCallers (DRagLint.Storage.SQLite.pas) ?,
  /// [drag-lint]DRagLint.Storage.SQLite.TRawStatement.CallerRows (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TRawStatement.NameCallerRows (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindResolvedCallers (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindUnresolvedNameCallers (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetAmbiguousCalls (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.MarkForeignTypedCallers (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.V152.APP2.Support.TReachMemo.SitesOf (DRagLint.V152.APP2.Support.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.IsCall (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.CallersOf (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.OpenPath (DRagLint.V200.RuleSec2.pas) ?,
  /// [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.Run (DRagLint.V200.RuleSec2.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.CallGraph, [drag-lint]DRagLint.Core.Interfaces, [drag-lint]DRagLint.Core.Model, [drag-lint]DRagLint.Doc.CoveredBy, [drag-lint]DRagLint.Doc.Facts, [drag-lint]DRagLint.Lint.EffectRules, [drag-lint]DRagLint.Lint.TaintRules, [drag-lint]DRagLint.LSP.Feature.CallHierarchy, [drag-lint]DRagLint.Query.Callers, [drag-lint]DRagLint.Query.HappensBefore.Roots, [drag-lint]DRagLint.Report.RCallTree, [drag-lint]DRagLint.Site.Model, [drag-lint]DRagLint.Storage.SQLite, [drag-lint]DRagLint.V152.APP2.Support, [drag-lint]DRagLint.V200.RuleSec2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TResolvedCaller = record
    EnclosingSymbolId: Int64 ;
    EnclosingQName   : string;
    /// <summary>How the site uses the target, by FindResolvedCallers arm:
    /// '' for a routine call (call_edges row); 'read' | 'write' for a
    /// member_accesses row (member_accesses.mode) -- a PROPERTY or FIELD access
    /// (2026-09-16) or, since resolver 1.9.0-alpha (R15), a unit-qualified
    /// var/const (Unit.Var; a const is always 'read'); 'read' for a bound
    /// usage read (enum value, bare or qualified -- owner ruling R7); 'write'
    /// for a bound bare write (D13 binding, reported since D31). Rendered as a
    /// trailing mode key / bracket so routine rows are byte-identical to
    /// what they were.</summary>
    Mode             : string;
    Location         : string; // filename only (unchanged; existing consumers rely on this)
    /// <summary>The same file, fully qualified.</summary>
    /// <remarks>Location is deliberately filename-only and must stay that way --
    /// the CLI's JSON is compared across machines, and an absolute path there
    /// would make every golden machine-specific. But a filename cannot be
    /// OPENED, and the hover popup both navigates to these rows and (since
    /// 2026-08-19) renders the source line at them, so the full path has to
    /// travel alongside rather than replace it.</remarks>
    FullPath         : string;
    /// <summary>1-based line of the call site in the caller's file; 0 when unknown.
    /// Added for reverse-calltree; other consumers may ignore it.</summary>
    CallSiteLine     : Integer;
    /// <summary>1-based column of the site's first character (refs.start_col); 0
    /// when unknown. Filled by FindResolvedCallers only; `usages --rw` reads it to
    /// tell an argument from the rest of a line.</summary>
    CallSiteCol      : Integer;
    Confidence       : string;
    /// <summary>The call site's receiver text as extracted -- `LModule` in
    /// `LModule.TransferFile(...)`, '' for an unqualified call.</summary>
    /// <remarks>An empty value means two very different things depending on the
    /// TARGET. For a free routine it is simply correct: an unqualified call to a
    /// routine in scope has no receiver, and counting those as a defect is what
    /// inflated "3,882 untypable receivers" out of a real handful. For a METHOD
    /// it means the receiver was not captured, so nothing here proves the call
    /// reached THIS method rather than a same-named one -- which is how a DPP
    /// test came to be listed as covering eight different TransferFile symbols.
    /// ComputeCoveredBy reads it to mark such a coverage fact unverified rather
    /// than dropping it (owner ruling 2026-09-03) or asserting it.
    /// Filled by FindUnresolvedNameCallers; the resolved bucket does not need it
    /// -- a call_edges row IS the proof, so those callers are verified whatever
    /// this holds.</remarks>
    ReceiverText     : string;
    /// <summary>150-RS2 (2): the persisted ARGUMENT use of a member_accesses 'read' row --
    /// 'var-arg' (the whole argument of a var parameter of a resolved call) or 'out-arg' (of an
    /// out parameter), stored by the calls pass in member_accesses.accessor_kind; '' otherwise.
    /// Filled by FindResolvedCallers' member_accesses arm only.</summary>
    ArgUse           : string;
    /// <summary>1.68 READ168 (GitHub #24): call_edges.edge_kind of the row -- '' for a call (and on
    /// every non-call_edges arm), CALL_EDGE_KIND_ADDRESS when the site takes the target's ADDRESS
    /// (`R.OnPage := HandlePage`) instead of calling it.</summary>
    /// <remarks>Filled by FindResolvedCallers' call_edges arm; '' on an index written before 1.68
    /// (no edge_kind column). A consumer that means "calls" skips a non-empty value.</remarks>
    EdgeKind         : string;
    /// <summary>2.2 LSPS7P: call_edges.resolved_by -- '' for a DL edge (and on every non-call_edges arm),
    /// RESOLVED_BY_LSP for an edge bound from a DelphiLSP type fact.</summary>
    ResolvedBy       : string;
  end;

  /// <summary>One property access that ran a METHOD accessor (getter or
  /// setter): the echo row of a member_accesses row whose accessor is that
  /// routine (spec 2026-09-14-use-edges-design.md sec 8.1 bullet 2).</summary>
  /// <remarks>
  /// Filled by ISymbolStore.FindAccessorEchoUses only. Caller is the
  /// accessing site exactly as FindResolvedCallers reports it (Mode 'read' |
  /// 'write', Confidence 'certain'), so Doc.Facts folds it with the same
  /// Display|Location key. The ids are meaningful only in the store that
  /// produced the row.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [drag-lint]declaration (DRagLint.Query.Callers.pas) ?, [drag-lint]declaration (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build.AddEchoRows (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Query.Callers.SetterArgWriteEchoes (DRagLint.Query.Callers.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindAccessorEchoUses (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Doc.Facts, DRagLint.Query.Callers, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TAccessorEchoUse = record
    /// <summary>symbols.id of the property that was accessed.</summary>
    MemberSymbolId: Int64          ;
    /// <summary>The property's own name (last segment), e.g. 'Value'.</summary>
    MemberName    : string         ;
    /// <summary>The accessing site.</summary>
    Caller        : TResolvedCaller;
  end;

const
  /// <summary>Prefix of TResolvedCaller.Confidence on a name-bucket candidate
  /// whose refs.receiver_type_text names a project class or record unrelated to
  /// the target's owner; the type name follows the prefix.</summary>
  /// <remarks>Set only by ISymbolStore.FindUnresolvedNameCallers when it is
  /// given an owner type. The store MARKS rather than drops such a candidate so
  /// that the doc-facts builder skips it through the same C14 gate that reports
  /// every skipped edge on stderr; a candidate dropped inside the store would
  /// vanish unreported.</remarks>
  CALLER_CONFIDENCE_FOREIGN_TYPED = 'foreign-typed:';

type
  /// <summary>2026-09-23 (enum-value-ref-binding): one enum_value declaration as
  /// the enum-value resolve stream sees it (ISymbolStore.GetEnumValueSymbols).
  /// OwnerTypeId is the class/record/interface that DECLARES the enum when the
  /// enum is nested inside a type, and 0 for a unit-level enum.</summary>
  /// <remarks>
  /// Deliberately NOT a TSymbol. The enum-value pass keys on the facts this
  /// record carries and no others -- identity, declaring file, the parent enum,
  /// the declaring type (for the nested-enum visibility rule), the value's own
  /// section (R1), the name pair rule 0 groups on, and the span rule 0 compares.
  /// Carrying a full TSymbol would invite a later rung to consult a field
  /// (Signature, Heritage, Modifiers) that the bulk SQL does not select and
  /// which would therefore read back empty rather than absent.
  ///
  /// Section is the VALUE's own section, measured identical to its parent enum's
  /// on both reference corpora; R1 uses it directly rather than re-deriving it
  /// from EnumId, so a future extractor change that lets the two differ makes the
  /// value's own section win, which is the correct reading.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.BuildMaps (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetEnumValueSymbols (DRagLint.Storage.SQLite.pas) (+13 more)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Index.CallResolver, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumValueDecl = record
    /// <summary>symbols.id of the enum_value itself -- what lands in
    /// refs.symbol_id when the ref binds.</summary>
    Id           : Int64;
    /// <summary>Declaring file; the left-hand side of every R1 visibility test.</summary>
    FileId       : Int64;
    /// <summary>symbols.id of the parent enum TYPE (the value's parent_id).</summary>
    EnumId       : Int64;
    /// <summary>symbols.id of the class/record/interface declaring the parent
    /// enum, or 0 when the enum is declared at unit level. Non-zero means the
    /// bare form is only reachable from inside that type or a descendant.</summary>
    OwnerTypeId  : Int64;
    /// <summary>symbols.id of the ROUTINE declaring the parent enum in its own
    /// `type` section (W5-ext N-04), or 0. Non-zero means the value is visible
    /// only from that routine and the routines nested in it, and there it is
    /// nearer than any unit-level value of the same name.</summary>
    OwnerRoutineId: Int64;
    /// <summary>The bare identifier as written; matched case-insensitively.</summary>
    Name         : string;
    /// <summary>Fully qualified name; rule 0's grouping key (lowercased).</summary>
    QualifiedName: string;
    /// <summary>'interface' | 'implementation' | ''; R1's cross-unit gate.</summary>
    Section      : string;
    /// <summary>Declaration span start; half of rule 0's identity test.</summary>
    StartLine    : Integer;
    /// <summary>Declaration span end; the other half.</summary>
    EndLine      : Integer;
    /// <summary>E14: True when the parent enum TYPE carries the X4 fact
    /// symbols.directives = 'scopedenums'. Such a value never enters the
    /// enclosing scope, so it is no candidate for a BARE name (nor for a
    /// Unit.Value one) and shadows nothing; only TEnum.Value reaches it.</summary>
    Scoped       : Boolean;
  end;

  /// <summary>2026-09-23 (enum-value-ref-binding): per-run counters of the
  /// enum-value pass, printed on the calls stage's ResolveLog line and recorded
  /// by the corpus measurement.</summary>
  /// <remarks>
  /// Every DECLINE is counted by reason, and that is the point of the record
  /// rather than a nicety: the pass answers `certain` or nothing, so a ref that
  /// does not bind leaves no trace anywhere else. Without these counters an
  /// over-strict rule and a correctly-empty corpus look identical from outside.
  /// Bound counts BOTH shapes (the bare read and rung 3c's qualified hit).
  /// DupGroupsCollapsed / CollapseDecisive make owner ruling 4's rule-0 collapse
  /// auditable after the fact: how many duplicate groups were folded, and in how
  /// many of those the fold is what turned an ambiguous set into a binding.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas)</para>
  /// <para>Used in units: DRagLint.Index.CallResolver</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumResolveStats = record
    /// <summary>Refs bound, both shapes.</summary>
    Bound             : Int64;
    /// <summary>Declined: no candidate visible under R1.</summary>
    NotVisible        : Int64;
    /// <summary>Declined: two or more visible candidates survived rule 0 (R2).</summary>
    Ambiguous         : Int64;
    /// <summary>Declined: a nearer or same-scope same-named symbol (R3 a/b/c).</summary>
    Shadowed          : Int64;
    /// <summary>Duplicate groups folded to one representative by rule 0.</summary>
    DupGroupsCollapsed: Int64;
    /// <summary>Of those, the folds that turned &gt;1 candidate into exactly 1.</summary>
    CollapseDecisive  : Int64;
    /// <summary>1.8.0: declined because an enclosing `with` target declares the
    /// name -- the read names that member (R7), not the enum value.</summary>
    WithMember        : Int64;
    /// <summary>1.8.0: NOT a decline. Bound although an enclosing `with` target
    /// could not be typed and so might declare the name; the residual that
    /// enum-read-inside-with reports.</summary>
    WithUndecided     : Int64;
    /// <summary>E14: declined because every candidate of the bare name is a
    /// value of a SCOPEDENUMS enum, which the bare form cannot reach.</summary>
    Scoped            : Int64;
  end;

  /// <summary>v8: one Spring4D DI registration (interface implemented by impl,
  /// with lifetime). Endpoint names are verbatim, including nested generics.
  /// FileId is filled by the store from the file transaction token.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Charts.Q.Wiring.DistinctLifetimes (DRagLint.Charts.Q.Wiring.pas) ?, DRagLint.Charts.Q.Wiring.Emit (DRagLint.Charts.Q.Wiring.pas) ?, DRagLint.Parser.Delphi13.TryEmitSpringDI (DRagLint.Parser.Delphi13.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindDiBindingsForImpl (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindImplementationsOf (DRagLint.Storage.SQLite.pas) (+9 more)</para>
  /// <para>Used in units: DRagLint.Charts.Q.Wiring, DRagLint.CLI.Wiring, DRagLint.Core.Interfaces, DRagLint.Doc.SymbolFacts, DRagLint.Parser.Delphi13, DRagLint.Storage.SQLite, DRagLint.V152.PROJ2.Support, DRagLint.Wiring</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDiBindingRow = record
    Id           : Int64  ;
    FileId       : Int64  ;
    InterfaceName: string ;
    ImplName     : string ;
    Lifetime     : string ;
    StartLine    : Integer;
    StartCol     : Integer;
    EndLine      : Integer;
    EndCol       : Integer;
  end;

  /// <summary>149 EX2 (F4, schema v24): one include directive the preprocessor
  /// RESOLVED and followed while indexing a host file -- a row of the
  /// file_includes table.</summary>
  /// <remarks>
  /// Only active, resolved includes are recorded (the preprocessor reports no
  /// site for an inactive or unresolvable one). HostLine / HostCol are 1-based
  /// and name the directive's opening brace in the file that WRITES it: the
  /// host itself at Depth 0, the including .inc at Depth 1 and deeper (its path
  /// is the nearest earlier row with Depth - 1). Section is the host section a
  /// Depth-0 directive sits in ('interface' | 'implementation' | 'program' |
  /// 'package'), '' for a nested one. InUses is True when a Depth-0 directive
  /// stands in a uses list (`uses <$I x.inc>` (an include directive as the entry list)), whose entries the indexer then
  /// takes from the include. Rows keep source order.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [drag-lint]declaration (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]declaration (DRagLint.Lint.IncludeCycleRules.pas) ?, [drag-lint]declaration (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DropUsesFragmentParseErrors (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.Index.IncludeUses.BuildFileIncludeRows (DRagLint.Index.IncludeUses.pas), [drag-lint]DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.AlsoIncludedBy (DRagLint.Lint.IncludeCycleRules.pas) ?, [drag-lint]DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.AnchorOf (DRagLint.Lint.IncludeCycleRules.pas) ?, [drag-lint]DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.Create (DRagLint.Lint.IncludeCycleRules.pas) ?, [drag-lint]DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.IncludeFileIds (DRagLint.Lint.IncludeCycleRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.ScanDecls (DRagLint.Lint.IncludeCycleRules.pas) ?, [drag-lint]DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.ScanUses (DRagLint.Lint.IncludeCycleRules.pas) ?, [drag-lint]DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.SitesOf (DRagLint.Lint.IncludeCycleRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.ExportNamesFor.CollectFrom (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetIncludeSites (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.PutFileFacts (DRagLint.Storage.SQLite.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.Core.Interfaces, [drag-lint]DRagLint.Index.IncludeUses, [drag-lint]DRagLint.Lint.IncludeCycleRules, [drag-lint]DRagLint.Lint.ProjectRules, [drag-lint]DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFileIncludeRow = record
    IncPath : string ;
    HostLine: Integer;
    HostCol : Integer;
    Depth   : Integer;
    Section : string ;
    InUses  : Boolean;
  end;

  /// <summary>152c RINC: one (include file, host unit) pair of the index -- an .inc that a
  /// unit includes AS CODE (file_includes.in_uses = 0), at any depth.</summary>
  /// <remarks>
  /// The include's declarations belong to the host unit: TCallResolver lets a ref bind to a
  /// top-level symbol of IncFileId as if the host declared it, visible to the units that use
  /// the host when Section is 'interface'. Section is the host section of the depth-0 directive
  /// that brings the include in ('interface' | 'implementation' | 'program' | 'package').
  /// HostUnitId is the host's unit / program / package symbol (0 when the host has none).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.AcrossHosts (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge (DRagLint.Index.CallResolver.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetIncludeHosts (DRagLint.Storage.SQLite.pas) (+12 more)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Index.CallResolver, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TIncludeHostRow = record
    IncFileId : Int64 ;
    HostFileId: Int64 ;
    HostUnitId: Int64 ;
    Section   : string;
  end;

  /// <summary>149 EX2 (F5, schema v24): one `object` / `inherited` / `inline`
  /// block of a text .dfm -- a row of the dfm_objects table.</summary>
  /// <remarks>
  /// Name and ClassName are the very strings the DFM parser emits the block's
  /// skForm / skComponent symbol with (contract with lane DF, ledger
  /// 2026-11-09), so dfm_objects.name joins symbols.name byte-exactly.
  /// ParentName is the enclosing block's Name ('' for the root). ObjKind is the
  /// lowercased keyword. Depth is 0 for the root. SymbolIdx is the index of the
  /// block's symbol in TParseResult.Symbols; the store maps it to symbols.id.
  /// Lines and columns are 1-based (columns in UTF-8 bytes, as for symbols).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, DRagLint.Parser.DFM.EmitDfmObject (DRagLint.Parser.DFM.pas), DRagLint.Report.Components.TFormFileReader.ReadBlocks (DRagLint.Report.Components.pas), DRagLint.Report.Components.TFormFileReader.ReadMissed (DRagLint.Report.Components.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetDfmObjects (DRagLint.Storage.SQLite.pas) (+27 more)</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Core.Interfaces, DRagLint.FieldRepo.DfmRead, DRagLint.FormsMap, DRagLint.Lint.DfmLoad, DRagLint.Parser.DFM, DRagLint.Parser.DFMProps, DRagLint.Report.Components, DRagLint.Report.Fonts, DRagLint.Report.FormSource, DRagLint.Report.FormTree, DRagLint.Storage.SQLite, DRagLint.V154.SCHEMA.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmObjectRow = record
    Name      : string ;
    ClassName : string ;
    ParentName: string ;
    ObjKind   : string ;
    Depth     : Integer;
    SymbolIdx : Integer;
    StartLine : Integer;
    StartCol  : Integer;
    EndLine   : Integer;
    EndCol    : Integer;
  end;

  /// <summary>150 Y2 (schema v24, additive): one node of a text .dfm's navigation
  /// tree -- an `object` / `inherited` / `inline` block or a collection `item` --
  /// a row of the dfm_nav_nodes table.</summary>
  /// <remarks>
  /// Produced by DRagLint.Parser.DfmNav.ScanDfmNav, the one line scanner shared by
  /// the indexer and forms-csv / menu-tree's text fallback, so a stored tree and a
  /// re-read one are the same rows. Parent is the Ordinal of the enclosing node,
  /// -1 for a top-level block. Line is the 1-based line of the block's header.
  /// CompClass is '' for an item; CollProp is the collection property an item
  /// belongs to ('' for a block). Not the same table as dfm_objects (tree-sitter,
  /// blocks only, joined to symbols): this one keeps items and the scanner's view.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.FormsMap.Dfm.pas) ?, DRagLint.FormsMap.Dfm.TFormDfmTree.LoadFromIndexOrFile (DRagLint.FormsMap.Dfm.pas) ?, DRagLint.FormsMap.Dfm.TFormDfmTree.LoadFromRows (DRagLint.FormsMap.Dfm.pas) ?, DRagLint.Parser.DfmNav.ScanDfmNav (DRagLint.Parser.DfmNav.pas) (+6 more)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.FormsMap.Dfm, DRagLint.Parser.DfmNav, DRagLint.Report.Components, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmNavNodeRow = record
    Ordinal  : Integer;
    Parent   : Integer;
    Line     : Integer;
    Name     : string ;
    CompClass: string ;
    IsItem   : Boolean;
    CollProp : string ;
  end;

  /// <summary>150 Y2 (schema v24, additive): one navigation property of a
  /// dfm_nav_nodes node -- a row of the dfm_nav_props table.</summary>
  /// <remarks>
  /// Only the properties forms-csv / menu-tree read are kept (DfmNav.IsDfmNavProp:
  /// Caption, Action, Item, ItemName, ToolbarName, BeginGroup, IsMainMenu,
  /// OldName and every event, i.e. a name whose last dotted segment starts with
  /// "On"). Value is the scanner's value: a string decoded ('' doubled quotes,
  /// #nnn codes, '+' continuation lines joined), anything else the raw text of
  /// its first line. Node is the owning node's Ordinal; rows keep .dfm order.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), declaration (DRagLint.FormsMap.Dfm.pas), DRagLint.FormsMap.Dfm.TFormDfmTree.LoadFromIndexOrFile (DRagLint.FormsMap.Dfm.pas), DRagLint.FormsMap.Dfm.TFormDfmTree.LoadFromLines (DRagLint.FormsMap.Dfm.pas), DRagLint.FormsMap.Dfm.TFormDfmTree.LoadFromRows (DRagLint.FormsMap.Dfm.pas) (+6 more)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.FormsMap.Dfm, DRagLint.Parser.DfmNav, DRagLint.Report.Components, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmNavPropRow = record
    Node : Integer;
    Name : string ;
    Value: string ;
  end;

  /// <summary>149 EX2 (F6, schema v24): one BRANCH of a conditional-compilation
  /// region of a file, with the state it had under the index's define profile
  /// -- a row of the pp_regions table.</summary>
  /// <remarks>
  /// A region is one IFDEF / IFNDEF / IF / IFOPT ... ENDIF / IFEND block of the
  /// file itself (never inside an include). Region numbers the blocks in source
  /// order from 0; Branch is 0 for the opening directive and counts each ELSEIF
  /// / ELSE after it. Parent is the Region of the enclosing block, -1 at top
  /// level; Nesting is 0 at top level. Directive is lowercase ('ifdef',
  /// 'ifndef', 'if', 'ifopt', 'elseif', 'else'); Condition its argument text
  /// ('' for else). StartLine is the branch directive's line, EndLine the line
  /// of the directive that closes the branch (the next branch or the ENDIF),
  /// the file's last line when the region is never closed. Active is True when
  /// the branch's text was kept for the parse.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Core.Model.pas) ?, DRagLint.Analysis.PurityStage.BlankInactiveLines (DRagLint.Analysis.PurityStage.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetIncludeRegionVariants (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetPpRegions (DRagLint.Storage.SQLite.pas) (+23 more)</para>
  /// <para>Used in units: DRagLint.Analysis.PurityStage, DRagLint.Core.Interfaces, DRagLint.Core.Model, DRagLint.Doc.SharedFacts, DRagLint.Lint.DirectiveNames, DRagLint.Lint.UsesCertainty, DRagLint.LSP.Feature.InactiveRegions, DRagLint.Query.ProjectNotes, DRagLint.Report.CyclePlan, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPpRegionRow = record
    Region   : Integer;
    Branch   : Integer;
    Parent   : Integer;
    Nesting  : Integer;
    Directive: string ;
    Condition: string ;
    StartLine: Integer;
    EndLine  : Integer;
    Active   : Boolean;
  end;

  /// <summary>1.69 PP-INC: one branch of a conditional region INSIDE an include file, as one host
  /// unit's preprocess evaluated it (the host's defines as they stood at the {$I}).</summary>
  /// <remarks>
  /// IncPath is the resolved include path; Entry the 0-based ordinal of that include directive
  /// among the host run's include directives (one .inc entered twice keeps two answers). Region
  /// is the branch exactly as TPpRegionRow describes it, its lines counted in the INCLUDE file,
  /// its Region / Parent numbered per entry from 0. Written by ISymbolStore.PutIncludeRegions.
  /// </remarks>
  TPpIncRegionRow = record
    IncPath: string      ;
    Entry  : Integer     ;
    Region : TPpRegionRow;
  end;

  /// <summary>1.69 PP-INC: one distinct answer for the conditional branches of an include file --
  /// the branch rows and every host unit whose preprocess produced exactly those rows.</summary>
  /// <remarks>
  /// The store keeps one variant per (include, identical branch rows), not one per host: hosts
  /// that enter the include under the same effective defines share it. Hosts are the host files'
  /// stored paths, sorted; Regions the branch rows ordered by region, branch. Read by
  /// ISymbolStore.GetIncludeRegionVariants.
  /// </remarks>
  TPpIncVariant = record
    Hosts  : TArray<string>      ;
    Regions: TArray<TPpRegionRow>;
  end;

  /// <summary>150 PP (schema v24): one conditional-compilation DIRECTIVE of a
  /// file -- a $DEFINE / $UNDEF, an IFDEF / IFNDEF / IF / ELSEIF test or an
  /// $I / $INCLUDE -- as the directive lexer sees the file's own text, every
  /// branch included. A row of the pp_directives table.</summary>
  /// <remarks>
  /// The rows are the lint scan's input (DRagLint.Lint.IfdefUndefined):
  /// Directive is the lexer's directive word as written lowercase
  /// ('define', 'undef', 'ifdef', 'ifndef', 'if', 'elseif', 'i', 'include'),
  /// Args its argument text, Symbol the leading identifier of Args for
  /// define / undef / ifdef / ifndef ('' otherwise). Line and Col are
  /// 1-based (Col counted in UTF-8 bytes from the line start, the lint's
  /// DirectiveCol); Offset is the 0-based character offset of the opening
  /// brace in the decoded text. Region / Branch name the innermost
  /// pp_regions branch the directive sits in (-1 / -1 at top level, or when
  /// the file was indexed without the preprocessor). Ordinal is source order.
  /// A file whose text has none of these directives has no rows.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Lint.IfdefUndefined.pas) ?, DRagLint.Core.Indexer.BuildPpDirectiveRows (DRagLint.Core.Indexer.pas), DRagLint.Lint.IfdefUndefined.ScanSource (DRagLint.Lint.IfdefUndefined.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetPpDirectives (DRagLint.Storage.SQLite.pas) (+5 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Lint.IfdefUndefined, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPpDirectiveRow = record
    Ordinal  : Integer;
    Directive: string ;
    Args     : string ;
    Symbol   : string ;
    Line     : Integer;
    Col      : Integer;
    Offset   : Integer;
    Region   : Integer;
    Branch   : Integer;
  end;

  /// <summary>1.67 COND-EXT (SPEC-COND-INDEX 1.1): one symbol of a host unit's
  /// conditional header -- a row of the file_conditionals table.</summary>
  /// <remarks>
  /// Symbol is lowercased ('$d' style for an IFOPT switch test). Roles ORs
  /// 1 tested, 2 defined, 4 undefined, 8 seen only via an include
  /// (DRagLint.Preprocess.PP_COND_*). The set covers the unit's own text and
  /// every include it reaches, active and inactive branches, so it does not
  /// depend on the profile the unit was indexed with.
  /// </remarks>
  TFileConditionalRow = record
    Symbol: string ;
    Roles : Integer;
  end;

  /// <summary>1.67 COND-EXT (SPEC-COND-INDEX 1.3): a row of project_copies -- a
  /// library unit a PROJECT index holds with the project's own defines.</summary>
  /// <remarks>
  /// Written by the project-copy stage (COND-SEL), never by the indexer's parse.
  /// FileId is files.id in the project DB (filled on read; a writer gives Path,
  /// the absolute path the library DB holds too). LibraryDb is the library DB the
  /// unit was compared with, LibraryFp that unit's file_build.active_fp there,
  /// Symbols the ';'-joined define names that made the difference, CopiedAtUnix
  /// when the copy was selected.
  /// </remarks>
  TProjectCopyRow = record
    FileId      : Int64  ;
    Path        : string ;
    LibraryDb   : string ;
    LibraryFp   : string ;
    Symbols     : string ;
    CopiedAtUnix: Int64  ;
  end;

  /// <summary>151 ST (schema v25, additive): one property assignment of a text
  /// .dfm -- a row of the dfm_properties table.</summary>
  /// <remarks>
  /// Produced by DRagLint.Parser.DFMProps.ExtractDfmPropertyRows (lane Y2).
  /// ObjectOrdinal is the index of the owning block in the same file's
  /// TParseResult.DfmObjects (= dfm_objects.ordinal), -1 when no block encloses
  /// it. Parent is the array index of the enclosing property row (a collection
  /// item or a nested list), -1 at object level; Depth is 0 at object level.
  /// Name is the property name as written (dotted kept). ValueText is a string
  /// value DECODED (doubled quotes, #nnn codes, '+' continuations joined), any
  /// other value its source text. ValueKind is one of 'string', 'integer',
  /// 'float', 'ident', 'set', 'list', 'collection', 'item', 'binary', 'other';
  /// a list / collection / item / binary row has ValueText '' (the content is in
  /// the child rows: list elements Name '', collection items Name 'item'). Lines and
  /// columns are 1-based (columns in UTF-8 bytes, as for dfm_objects). The store
  /// writes the array index as the row's ordinal. Spec:
  /// docs\superpowers\specs\2026-11-11-dfm-props-and-comment-facts.md.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.FormsMap.pas) ?, DRagLint.FormsMap.DfmPropsCanonical (DRagLint.FormsMap.pas) ?, DRagLint.Parser.DFM.DfmPropRow (DRagLint.Parser.DFM.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetDfmProperties (DRagLint.Storage.SQLite.pas) (+35 more)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.FieldRepo.DfmRead, DRagLint.FieldRepo.Handlers, DRagLint.FormsMap, DRagLint.Lint.DfmLoad, DRagLint.Parser.DFM, DRagLint.Parser.DFMProps, DRagLint.Query.Flow.Forms, DRagLint.Report.Components, DRagLint.Report.Fonts (+7 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmPropertyRow = record
    ObjectOrdinal: Integer;
    Parent       : Integer;
    Depth        : Integer;
    Name         : string ;
    ValueText    : string ;
    ValueKind    : string ;
    StartLine    : Integer;
    StartCol     : Integer;
    EndLine      : Integer;
    EndCol       : Integer;
  end;

  /// <summary>151 ST (schema v25, additive): one comment of a source file -- a
  /// row of the comment_facts table.</summary>
  /// <remarks>
  /// Produced by DRagLint.Index.CommentFacts.ExtractCommentFacts (lane W1).
  /// StartOffset / EndOffset are 0-based character offsets into the decoded text
  /// the producer was given, EndOffset exclusive. Line / EndLine are 1-based; Col
  /// is 1-based in UTF-8 bytes from the line start. Kind is the opener: '//',
  /// '///', '{' or '(*'; Text is the comment as written, delimiters included.
  /// A directive ({$..} / (*$..*)) is NOT a comment and has no row. AnchorKind is
  /// 'end-of-line', 'statement', 'block', 'next-declaration' or '' (undecided).
  /// AnchorSymbolIdx indexes TParseResult.Symbols (-1 = none) and is mapped to
  /// comment_facts.anchor_symbol_id by the store; a row READ back has
  /// AnchorSymbolIdx -1 and AnchorSymbolId the stored id (0 = NULL).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Index.CommentFacts.pas) ?, declaration (DRagLint.Storage.SQLite.pas) ?, DRagLint.Index.CommentFacts.ExtractCommentFacts (DRagLint.Index.CommentFacts.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetCommentFacts (DRagLint.Storage.SQLite.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Index.CommentFacts, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCommentFactRow = record
    StartOffset    : Integer;
    EndOffset      : Integer;
    Line           : Integer;
    Col            : Integer;
    EndLine        : Integer;
    Kind           : string ;
    Text           : string ;
    AnchorKind     : string ;
    AnchorSymbolIdx: Integer;
    AnchorSymbolId : Int64  ;
  end;

  /// <summary>1.52 BK-EXTRA (B09, owner ruling 2026-11-18): one custom attribute
  /// applied to a declaration -- a row of the attributes table.</summary>
  /// <remarks>
  /// Produced by the Delphi parser (HarvestAttributes) for every attribute of every
  /// `[...]` list, deep scan or not. Name is the attribute as written (`Weak`,
  /// `System.Weak`, `ComponentPlatforms`); ArgText is the text between the
  /// parentheses, '' for a bare attribute. Line / Col are 1-based, of the name.
  /// SymbolIdx indexes TParseResult.Symbols (-1 = no symbol: a local variable, an
  /// unnamed declaration) and is mapped to attributes.symbol_id by the store. A
  /// declaration that names several symbols (`[Weak] A, B: TObject`) gives one row
  /// per symbol.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, DRagLint.Lint.ClassMetrics.TClassMetrics.Run.ComputeFeatureEnvy (DRagLint.Lint.ClassMetrics.pas) ?, DRagLint.Lint.ClassMetrics.TClassMetrics.Run.IsTestFixtureClass (DRagLint.Lint.ClassMetrics.pas) ?, DRagLint.Parser.Delphi13.HarvestAttributes.AddList (DRagLint.Parser.Delphi13.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetAttributes (DRagLint.Storage.SQLite.pas) (+11 more)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Lint.ClassMetrics, DRagLint.Lint.DocRules, DRagLint.Lint.ProjectRules, DRagLint.Parser.Delphi13, DRagLint.Storage.SQLite, DRagLint.V152.ATLB.Support, DRagLint.V152.PROJ2.Support, DRagLint.V156.OOB1.Support, DRagLint.V200.RuleSec2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TAttributeRow = record
    SymbolIdx: Integer;
    SymbolId : Int64  ; { 1.52 BK-ATTRRULES: set by ISymbolStore.GetAttributes (0 = NULL); unused on the write side }
    Name     : string ;
    ArgText  : string ;
    Line     : Integer;
    Col      : Integer;
  end;

  /// <summary>v(ADP3 T14): one ORM dataset link -- a Delphi symbol tied by the
  /// orm-link pass to a Firebird relation, with that relation's leading columns
  /// in declaration order. Backs the doc/hover 'Dataset: qryFolders -&gt;
  /// FOLDERS (ID, NAME)' line.</summary>
  /// <remarks>
  /// Columns is CAPPED by the reader, not by the renderer, so the row
  /// is display-ready in the same sense reads_fields is: the store decides how
  /// many columns are worth carrying, and every consumer shows the same set.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Storage.SQLite.pas) ?, DRagLint.Doc.SymbolFacts.ComputeWiring.AddDatasetLinks (DRagLint.Doc.SymbolFacts.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindOrmDatasetLinks (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Doc.SymbolFacts, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmDatasetLink = record
    RelationName: string        ;
    Columns     : TArray<string>;
  end;

  /// <summary>One indexed string-literal occurrence (a message, caption, or
  /// exception text). SymbolId is the enclosing routine/component, resolved by
  /// the indexer post-parse (0 in parser output). Text is the DECODED logical
  /// string (escapes/`#nn`/continuations resolved); never empty.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Doc.SymbolFacts.EmitSqlJoinSeg (DRagLint.Doc.SymbolFacts.pas), DRagLint.Doc.SymbolFacts.HarvestNameRefArgs.Visit (DRagLint.Doc.SymbolFacts.pas), DRagLint.Parser.Delphi13.HarvestStringLiterals.Visit (DRagLint.Parser.Delphi13.pas), DRagLint.Parser.DFM.WalkObject (DRagLint.Parser.DFM.pas), DRagLint.Parser.DFM.WalkProperty (DRagLint.Parser.DFM.pas) (+40 more)</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Diagnostics.DeadCodeChecks, DRagLint.Diagnostics.NamingChecks, DRagLint.Doc.SymbolFacts, DRagLint.Lint.DfmLoad, DRagLint.Lint.DocRules, DRagLint.Lint.ProjectRules, DRagLint.Parser.Delphi13 (+6 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TStringLiteral = record
    Id       : Int64  ;
    FileId   : Int64  ;
    /// <summary>Enclosing symbol; 0 until indexer resolves it.</summary>
    SymbolId : Int64  ;
    /// <summary>Source language: 'pas' | 'dfm' | 'sql'.</summary>
    Source   : string ;
    /// <summary>Literal kind: 'literal'|'const'|'resourcestring'|'format'|'dfm-prop'|'sql-exception'|'comment'|'doc'|'sql-joined'
    /// (1.67: the joined text of a multi-statement / concatenated SQL build, see HarvestJoinedSqlTexts).</summary>
    Kind     : string ;
    /// <summary>Const name / DFM property / exception name; '' if n/a.</summary>
    OwnerName: string ;
    Text     : string ;
    StartLine: Integer;
    StartCol : Integer;
    EndLine  : Integer;
    EndCol   : Integer;
  end;

  /// <summary>One symbol in a call-graph neighbourhood returned by
  /// ISymbolStore.FindSymbolsWithinHops: its qualified name and the fewest hops
  /// that reach it from the seed (0 = the seed itself).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), declaration (DRagLint.Storage.SQLite.pas), DRagLint.CLI.QueryVerbs.CollectNearHops (DRagLint.CLI.QueryVerbs.pas), DRagLint.MCP.Server.NeighborsText (DRagLint.MCP.Server.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsWithinHops (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.CLI.QueryVerbs, DRagLint.Core.Interfaces, DRagLint.MCP.Server, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSymbolHop = record
    QualifiedName: string ;
    Hop          : Integer;
  end;

  /// <summary>A text-search hit returned by ISymbolStore.SearchText: a
  /// TStringLiteral enriched with the file path and enclosing qualified name.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [drag-lint]declaration (DRagLint.FieldRepo.FibReaders.pas) ?, [drag-lint]declaration (DRagLint.Query.PlaceRows.pas) ?, [drag-lint]declaration (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.ApplyNearFilter (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryText (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.RepoFib.SearchFibHits (DRagLint.CLI.RepoFib.pas) ?, [drag-lint]DRagLint.FieldRepo.FibReaders.AddHit (DRagLint.FieldRepo.FibReaders.pas) ?, [drag-lint]DRagLint.FieldRepo.FibReaders.ClassifyFibHit (DRagLint.FieldRepo.FibReaders.pas) ?, [drag-lint]DRagLint.FieldRepo.FibReaders.GroupFibReaders (DRagLint.FieldRepo.FibReaders.pas) ?, [drag-lint]DRagLint.FieldRepo.FibReaders.RoutineOf (DRagLint.FieldRepo.FibReaders.pas) ?, [drag-lint]DRagLint.Query.PlaceRows.RepoTextRows (DRagLint.Query.PlaceRows.pas),
  /// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.SearchText (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.SearchText.ExpandNameRefs (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.SearchText.ExpandNameRefs.BareName (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.SearchText.ReadRows (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.V152.PROJ2.Support.ClassNamedElsewhere (DRagLint.V152.PROJ2.Support.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.QueryVerbs, [drag-lint]DRagLint.CLI.RepoFib, [drag-lint]DRagLint.Core.Interfaces, [drag-lint]DRagLint.FieldRepo.FibReaders, [drag-lint]DRagLint.Query.PlaceRows, [drag-lint]DRagLint.Storage.SQLite, [drag-lint]DRagLint.V152.PROJ2.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TStringLitMatch = record
    FilePath      : string ;
    Source        : string ;
    Kind          : string ;
    OwnerName     : string ;
    Text          : string ;
    EnclosingQName: string ;
    StartLine     : Integer;
    StartCol      : Integer;
    EndLine       : Integer;
    EndCol        : Integer;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), declaration (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.UpsertChunk (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TChunk = record
    Id       : Int64  ;
    FileId   : Int64  ;
    SymbolId : Int64  ;
    Kind     : string ;
    StartLine: Integer;
    EndLine  : Integer;
    Text     : string ;
  end;

  /// <summary>What a rule's sidecar "fix" key asks the autofix to do with a
  /// finding's span (see TLintFinding.FixKind).</summary>
  /// <remarks>
  /// lfkNone: no sidecar fix. lfkReplace: replace the span with
  /// TLintFinding.FixText. lfkDeleteSpan: delete the span. lfkDeleteStatement:
  /// delete the span plus a trailing ';', and the whole line when nothing else is
  /// left on it.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Core.Model.pas), [drag-lint]declaration (DRagLint.Lint.QueryRules.pas), [drag-lint]DRagLint.Lint.ScanShard.GetFinding (DRagLint.Lint.ScanShard.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLintFixKind = (lfkNone, lfkReplace, lfkDeleteSpan, lfkDeleteStatement);

{ ---- data_flows (taint wave T0, 2026-10-27; plan docs\superpowers\plans\
  2026-10-27-taint-interprocedural-plan.md section 2) ------------------------
  The TEXT values of data_flows.dst_kind / src_kind. These constants ARE the
  contract between the extractor (T1, DRagLint.Index.DataFlowFacts) and the
  linter (T2, DRagLint.Lint.TaintRules): write and compare these, never a
  literal typed from memory. }
const
  /// <summary>dst_kind: argument dst_index (0-based) of a call; dst_line/dst_col = the call ref's position.</summary>
  DF_DST_ARG      = 'arg';
  /// <summary>dst_kind: RHS of an assignment to a member of something that is not a local, param or field
  /// (`Q.SQL.Text := S`: dst_name 'Text', dst_receiver 'Q.SQL'); dst_line/dst_col = the member-write ref's position.</summary>
  DF_DST_WRITE    = 'write';
  /// <summary>dst_kind: the routine's Result (`Result := e`, `Exit(e)`, `FuncName := e`); position = first such site.</summary>
  DF_DST_RESULT   = 'result';
  /// <summary>dst_kind: a field of the owning class or an ancestor (dst_name = field name as written); position = the write site.</summary>
  DF_DST_FIELD    = 'field';
  /// <summary>dst_kind: a unit-level variable (dst_name = its name as written); position = the write site.</summary>
  /// <remarks>1.52 EXTGAPS2 (HB3): the calls pass also writes one for a unit variable passed as the whole
  /// argument of a var / out parameter of a resolved project routine: src_kind DF_SRC_ARGOUT (src_index =
  /// the argument, src_line / src_col = the call ref, src_name = the callee), position = the argument's read
  /// ref, dst_index = the argument position (the extractor's own 'global' rows keep -1).</remarks>
  DF_DST_GLOBAL   = 'global';
  /// <summary>dst_kind: a var/out parameter of THIS routine, dst_index = its 0-based declared position (Self excluded).</summary>
  DF_DST_OUTPARAM = 'outparam';
  /// <summary>src_kind: a declared parameter, src_index = 0-based declared position (Self excluded).</summary>
  DF_SRC_PARAM    = 'param';
  /// <summary>src_kind: a call whose RESULT feeds the value, or a read of a member/variable that is not a
  /// local/param/field/global of this routine (`Edit1.Text`, `ParamStr(1)`); src_line/src_col = that ref's position.</summary>
  DF_SRC_REF      = 'ref';
  /// <summary>src_kind: a field of the owning class or an ancestor, src_name = its name as written.</summary>
  DF_SRC_FIELD    = 'field';
  /// <summary>src_kind: a unit-level variable of this unit, src_name = its name as written.</summary>
  DF_SRC_GLOBAL   = 'global';
  /// <summary>src_kind: a local or param passed as a plain variable argument at position src_index of an EARLIER
  /// call (src_line/src_col = that call ref's position; src_name = the callee name as written).</summary>
  DF_SRC_ARGOUT   = 'argout';
  /// <summary>Per-routine row cap (a generated huge routine keeps the DF_ROW_CAP rows first by source position and writes a Writeln note).</summary>
  DF_ROW_CAP      = 4000;

type
  /// <summary>One data_flows row: "a value of SRC can reach DST inside routine SymbolId on at least one CFG
  /// path". No row = not proven. Emitted by TDataFlowFacts.Collect (extractor), written by
  /// ISymbolStore.PutDataFlows, read back by the GetDataFlows* readers.</summary>
  /// <remarks>
  /// Column-for-column image of the data_flows table (DDL in TSQLiteSymbolStore.Migrate).
  /// Kinds are the DF_DST_* / DF_SRC_* constants. Positions (DstLine/DstCol, SrcLine/SrcCol) are
  /// EXACTLY the start_line/start_col the refs table stores for the ref at that site, so
  /// `data_flows d JOIN refs r ON r.file_id = d.file_id AND r.start_line = d.dst_line AND
  /// r.start_col = d.dst_col` finds the call / member-write ref of every 'arg' / 'write' row (and, with
  /// src_line/src_col, the feeding ref of every 'ref' / 'argout' row). Unused integers are -1 (indices)
  /// or 0 (positions); unused strings are ''. FileId is IGNORED by PutDataFlows (the file tx token
  /// supplies it) and filled by the readers. Literals, constants and nil emit no row; a numeric /
  /// Boolean / date-time value emits a VALUE row (ValClass &lt;&gt; ''); an unknown type DOES emit (silence
  /// costs recall, a wrong drop costs trust).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Core.Indexer.StoreSelfCheckHook (DRagLint.Core.Indexer.pas), DRagLint.Index.DataFlowFacts.TCollector.AddRow (DRagLint.Index.DataFlowFacts.pas), DRagLint.Index.FieldLineage.TRoutinePass.AddFlow (DRagLint.Index.FieldLineage.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ReadDataFlowRows (DRagLint.Storage.SQLite.pas), DRagLint.V156.TAINTEXC.Support.TTaintExcJoin.CtorArgRow (DRagLint.V156.TAINTEXC.Support.pas) (+82 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Index.AliasFacts, DRagLint.Index.DataFlowFacts, DRagLint.Index.FieldLineage, DRagLint.Lint.TaintRules, DRagLint.Storage.SQLite, DRagLint.V156.TAINTEXC, DRagLint.V156.TAINTEXC.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDataFlowRow = record
    /// <summary>files.id of the routine's file (set by the readers; ignored on write).</summary>
    FileId     : Int64  ;
    /// <summary>symbols.id of the enclosing routine (FK, ON DELETE CASCADE: a per-file reindex drops the rows).</summary>
    SymbolId   : Int64  ;
    /// <summary>symbols.id of the routine's owning class, or 0 (field rows resolve against it).</summary>
    OwnerId    : Int64  ;
    /// <summary>One of the DF_DST_* constants.</summary>
    DstKind    : string ;
    /// <summary>'arg'/'write': the call / member-write ref's start_line; 'field'/'global': the write site;
    /// 'result'/'outparam': the (first) assigning site.</summary>
    DstLine    : Integer;
    /// <summary>Column companion of DstLine (same base as refs.start_col).</summary>
    DstCol     : Integer;
    /// <summary>'arg': 0-based argument position; 'outparam': 0-based declared parameter position; a 'global'
    /// row the calls pass derived from a var / out argument: that argument's position (1.63 FOLD-FLOW F11: also a
    /// 'field' row from a var / out argument F or Self.F, and a qualified U.G argument); else -1.</summary>
    DstIndex   : Integer;
    /// <summary>Callee / member / field / global leaf name as written; '' for 'result' and 'outparam' (the
    /// parameter name for 'outparam').</summary>
    DstName    : string ;
    /// <summary>Text before the dot at an 'arg'/'write' site ('Q.SQL' for `Q.SQL.Text := S`); '' when bare.</summary>
    DstReceiver: string ;
    /// <summary>One of the DF_SRC_* constants.</summary>
    SrcKind    : string ;
    /// <summary>'param': 0-based declared position (Self excluded); 'argout': the argument position; else -1.</summary>
    SrcIndex   : Integer;
    /// <summary>'ref': the feeding ref's start_line; 'argout': the earlier call ref's start_line; 'field' (1.63 FOLD-FLOW
    /// F1): the field read's start_line (bare F or Self.F; through a local: the read, not the use) -- an index
    /// written before 1.63 has 0 there; else 0.</summary>
    SrcLine    : Integer;
    /// <summary>Column companion of SrcLine; 0 when SrcLine is 0.</summary>
    SrcCol     : Integer;
    /// <summary>Leaf name of the feeding ref / field / global / parameter / callee (as written).</summary>
    SrcName    : string ;
    /// <summary>False = the source appears in the destination expression itself; True = it reached the
    /// destination through state (a local, a container, a record member of a local).</summary>
    ViaLocal   : Boolean;
    /// <summary>True = the reaching path passed a branch/loop join with a differing state, or the routine
    /// took the flow-insensitive fallback. Explainability only: never used to drop a row.</summary>
    Cond       : Boolean;
    /// <summary>1.56 B3: the value class of the flowing value, one of the DF_VAL_* constants: the class the
    /// value had where it FIRST became a scalar (a later IntToStr does not change it).
    /// THE TWO ROW SETS (REV-1 #7): '' marks exactly the pre-1.56 row set -- every row written before 1.56
    /// and, since EXT-B1F, the legacy twin that a numeric flow from a typed field / unit variable / function
    /// result still keeps beside its classed row (so '' does NOT mean "not numeric"). A classed row is a
    /// VALUE row: a numeric flow may therefore appear twice, once per set, and a reader that walks both sets
    /// sees it twice, and sees flows 1.55 never wrote (a write from a scalar parameter). Which set a reader
    /// takes: taint (RowsOf, and the GetFieldWriters / GetGlobalWriters loops of TTaintWalker) and
    /// happens-before (CollectArguments) take ValClass = '' ONLY (the 1.55 contract: a value is no taint
    /// carrier and no argument read); Charts.Q.ValueFlow reads the classed rows and names the set in every
    /// count; field lineage (TUnitReader.LoadFlows) reads BOTH sets on purpose -- a write from a scalar
    /// parameter / unit variable / call result is a lineage "unknown" reason, which only the classed row
    /// carries -- and counts a twin once, because every lineage sink (inputs by field key, reasons, via
    /// texts) is a set. Column data_flows.val_class; absent on an index not migrated by a 1.56 writer
    /// (reads '').</summary>
    ValClass   : string ;
  end;

{ ---- 1.56 store seam (lane EXT-S, S1; plan docs\superpowers\plans\2026-11-27-v156-plan.md) ----
  The TEXT values and row records of every fact the 1.56 extractor bump adds. The EXT-* lanes
  write and compare THESE constants, never a literal typed from memory. Tables: DDL in
  DRagLint.Storage.Schema (SCHEMA_DDL_V156*), created by TSQLiteSymbolStore.Migrate, ADDITIVE and
  probed (ISymbolStore.HasV156Facts / HasIndirectEdges / HasConceptTables). Positions are 1-based
  lines and the refs table's column base, as in data_flows. }
const
  /// <summary>B14-2 dst_kind: a write to a dataset field that has no DF_DST_WRITE row (by-name receiver,
  /// receiver rooted in a local / parameter / class field / unit variable, inside `with`). dst_name = the
  /// field name ('' when not a literal), dst_receiver = the dataset text (shape accessor: the field
  /// text), dst_index = TDsFieldAccessRow.RootIndex; position = the ds_field_accesses row's line / col.</summary>
  DF_DST_DSFIELD  = 'dsfield';
  /// <summary>B14-3 src_kind: a read of a dataset field; src_line / src_col = the ds_field_accesses row's
  /// position, src_name = the field name, src_index = TDsFieldAccessRow.RootIndex. Emitted IN ADDITION
  /// to the row the extractor emits today for the same read.</summary>
  DF_SRC_DSFIELD  = 'dsfield';
  /// <summary>B4 dst_kind: a value reaches a raised exception (a constructor argument of `raise
  /// E.Create(..)`, or a re-raised object). dst_name = the exception class as written ('' for a bare
  /// `raise`), dst_index = the constructor argument position (-1 = the object itself); position = the
  /// `raise` statement.</summary>
  DF_DST_RAISE    = 'raise';
  /// <summary>B4 src_kind: the exception object of a handler (`on E: T do`, or the implicit object of a
  /// bare `except`). src_name = the handled class as written ('' = any), src_line / src_col = the `on`
  /// clause (bare except: the `except` keyword).</summary>
  DF_SRC_EXCEPT   = 'except';
  /// <summary>B3 val_class: an integer-typed value (Integer, Int64, Cardinal, Byte, subranges of them).</summary>
  DF_VAL_INT      = 'int';
  /// <summary>B3 val_class: a floating-point value (Double, Extended, Single, Real).</summary>
  DF_VAL_FLOAT    = 'float';
  /// <summary>B3 val_class: Currency (also BCD / DECFLOAT wrappers when the type is known).</summary>
  DF_VAL_CURRENCY = 'currency';
  /// <summary>B3 val_class: TDateTime, TDate or TTime.</summary>
  DF_VAL_DATETIME = 'datetime';
  /// <summary>B3 val_class: Boolean and its sized variants.</summary>
  DF_VAL_BOOL     = 'bool';
  /// <summary>B3 val_class: an enumeration, a set, a Char or another ordinal that is not an integer.
  /// Reserved -- not emitted in 1.56 (enum / Char typed values are pre-1.56 rows and keep '').</summary>
  DF_VAL_ORD      = 'ord';  // dl:ok unused-global@66b2 -- REVIEWED LINTFIX-B 2026-11-27: reserved val_class value of the data_flows contract; documented, not emitted in 1.56
  /// <summary>B3 val_class: Variant / OleVariant (a dataset `Value`, `FieldValues[..]`).
  /// Reserved -- not emitted in 1.56 (Variant typed values are pre-1.56 rows and keep '').</summary>
  DF_VAL_VARIANT  = 'variant';  // dl:ok unused-global@27ac -- REVIEWED LINTFIX-B 2026-11-27: reserved val_class value of the data_flows contract; documented, not emitted in 1.56

  /// <summary>ds_field_accesses.mode: the field value is read.</summary>
  DSFA_MODE_READ      = 'read';
  /// <summary>ds_field_accesses.mode: the field value is written.</summary>
  DSFA_MODE_WRITE     = 'write';
  /// <summary>ds_field_accesses.shape: `D.FieldByName(..)` + accessor.</summary>
  DSFA_SHAPE_BYNAME   = 'byname';
  /// <summary>ds_field_accesses.shape: `D.FindField(..)` + accessor.</summary>
  DSFA_SHAPE_FIND     = 'find';
  /// <summary>ds_field_accesses.shape: `D.FieldValues[..]`.</summary>
  DSFA_SHAPE_VALUES   = 'values';
  /// <summary>ds_field_accesses.shape: `D[..]` (default indexed property with one string argument).</summary>
  DSFA_SHAPE_DEFAULT  = 'default';
  /// <summary>ds_field_accesses.shape: `D.Fields[i]` + accessor.</summary>
  DSFA_SHAPE_INDEX    = 'index';
  /// <summary>ds_field_accesses.shape: `X.AsY` / `X.Value` / `X.NewValue` / `X.Clear` / `X.Assign(e)` where X
  /// is none of the other shapes (a persistent field component, a field object held in a variable).</summary>
  DSFA_SHAPE_ACCESSOR = 'accessor';
  /// <summary>ds_field_accesses.name_kind: the field name is a string literal (field_name holds it).</summary>
  DSFA_NAME_LITERAL   = 'literal';
  /// <summary>ds_field_accesses.name_kind: a named constant (name_text holds the identifier).</summary>
  DSFA_NAME_CONST     = 'const';
  /// <summary>ds_field_accesses.name_kind: any other expression (name_text holds it, cut at DSFA_NAME_TEXT_MAX).</summary>
  DSFA_NAME_EXPR      = 'expr';
  /// <summary>ds_field_accesses.name_kind: shape index -- name_text is the index expression.</summary>
  DSFA_NAME_INDEX     = 'index';
  /// <summary>ds_field_accesses.name_kind: shape accessor -- the field is named by its component / variable (field_text).</summary>
  DSFA_NAME_COMPONENT = 'component';
  /// <summary>ds_field_accesses.root_kind: the leftmost identifier is a parameter (root_index = its position).</summary>
  DSFA_ROOT_PARAM     = 'param';
  /// <summary>ds_field_accesses.root_kind: a local variable.</summary>
  DSFA_ROOT_LOCAL     = 'local';
  /// <summary>ds_field_accesses.root_kind: a field of the owning class.</summary>
  DSFA_ROOT_FIELD     = 'field';
  /// <summary>ds_field_accesses.root_kind: a unit-level variable.</summary>
  DSFA_ROOT_GLOBAL    = 'global';
  /// <summary>ds_field_accesses.root_kind: an unqualified access inside a `with` body (root_name '').</summary>
  DSFA_ROOT_WITH      = 'with';
  /// <summary>ds_field_accesses.root_kind: anything else (a form component, a call result).</summary>
  DSFA_ROOT_OTHER     = 'other';
  /// <summary>Longest name_text stored; a longer argument is cut.</summary>
  DSFA_NAME_TEXT_MAX  = 120;

  /// <summary>loop_facts.kind: `while .. do`.</summary>
  LOOP_KIND_WHILE  = 'while';
  /// <summary>loop_facts.kind: `repeat .. until`.</summary>
  LOOP_KIND_REPEAT = 'repeat';
  /// <summary>loop_facts.kind: `for i := a to / downto b do`.</summary>
  LOOP_KIND_FOR    = 'for';
  /// <summary>loop_facts.kind: `for x in c do`.</summary>
  LOOP_KIND_FOR_IN = 'for-in';

  /// <summary>symbol_extras.noreturn (B1): the routine may return.</summary>
  NORETURN_NONE      = 0;
  /// <summary>symbol_extras.noreturn (B1): the declaration carries the `noreturn` directive.</summary>
  NORETURN_DIRECTIVE = 1;
  /// <summary>symbol_extras.noreturn (B1): no directive, but the routine is one the compiler treats as
  /// never returning (System.Halt, RunError, SysUtils.Abort ...): the library-DB fact.</summary>
  NORETURN_KNOWN     = 2;
  /// <summary>symbol_extras.param_mode (B8): a by-value parameter.</summary>
  PARAM_MODE_VALUE    = '';
  /// <summary>symbol_extras.param_mode (B8): `const`.</summary>
  PARAM_MODE_CONST    = 'const';
  /// <summary>symbol_extras.param_mode (B8): `var`.</summary>
  PARAM_MODE_VAR      = 'var';
  /// <summary>symbol_extras.param_mode (B8): `out`.</summary>
  PARAM_MODE_OUT      = 'out';
  /// <summary>symbol_extras.param_mode (B8): `[Ref] const` / `constref`.</summary>
  PARAM_MODE_CONSTREF = 'constref';

  /// <summary>call_literal_args.lit_kind: a string literal (value = the decoded text).</summary>
  CLA_KIND_STRING = 'string';
  /// <summary>call_literal_args.lit_kind: a numeric literal (value = the text as written).</summary>
  CLA_KIND_NUMBER = 'number';
  /// <summary>call_literal_args.lit_kind: a named constant or enum member (value = the identifier as written).</summary>
  /// <remarks>Only an identifier / dotted-identifier argument whose root name THIS file declares as a
  /// constant, an enum member or an enum type (`TKind.kB`), and as nothing else. Every other
  /// identifier argument the parser keeps is CLA_KIND_IDENT.</remarks>
  CLA_KIND_CONST  = 'const';
  /// <summary>call_literal_args.lit_kind: an identifier the file does not declare (value = the identifier as written).</summary>
  /// <remarks>An identifier / dotted-identifier argument whose root name this file declares neither as
  /// a constant (that is CLA_KIND_CONST) nor as parameter, local, variable, field, property, component
  /// or routine (those get no row), and that is not Self / Result: `Application`, an inherited field,
  /// a global or a constant of another unit. Not known to be a constant: a reader that needs to know
  /// resolves it through the read ref at (lit_line, lit_col).</remarks>
  CLA_KIND_IDENT  = 'ident';
  /// <summary>Longest call_literal_args.value stored; a longer literal is cut.</summary>
  CLA_VALUE_MAX   = 400;
  /// <summary>1.69 STORE-REQ (R2): callees whose array-constructor argument is a CLASS LIST; each element
  /// `[TA, B.TB]` gets its own call_literal_args row (same arg_index, lit_line / lit_col on the element).</summary>
  CLA_CLASS_LIST_CALLEES: array[0..1] of string = ('RegisterClasses', 'UnRegisterClasses');

  /// <summary>string_exprs.shape (1.63 X6-2): a `+` chain with at least one string literal operand.</summary>
  SE_SHAPE_CONCAT = 'concat';
  /// <summary>string_exprs.shape: a Format( / FormatSQL( call with a literal / file-local constant format.</summary>
  SE_SHAPE_FORMAT = 'format';
  /// <summary>string_exprs.part_kind: a string literal (part_text decoded).</summary>
  SE_PART_LIT     = 'lit';
  /// <summary>string_exprs.part_kind: a constant declared in this file.</summary>
  SE_PART_CONST   = 'const';
  /// <summary>string_exprs.part_kind: another identifier (local, field, global).</summary>
  SE_PART_IDENT   = 'ident';
  /// <summary>string_exprs.part_kind: a parameter of the enclosing routine (param_index set).</summary>
  SE_PART_PARAM   = 'param';
  /// <summary>string_exprs.part_kind: a call result.</summary>
  SE_PART_CALL    = 'call';
  /// <summary>string_exprs.part_kind: any other expression, and the tail past SE_MAX_PARTS (a doubt).</summary>
  SE_PART_EXPR    = 'expr';
  /// <summary>Most string_exprs parts of one expression; more become one SE_PART_EXPR tail.</summary>
  SE_MAX_PARTS    = 64;

  /// <summary>refs.access_mode (1.63 X6-1, contract 0.4): the member is read.</summary>
  REF_ACCESS_READ      = 'read';
  /// <summary>refs.access_mode: assignment target (incl. `with X do Y :=`).</summary>
  REF_ACCESS_WRITE     = 'write';
  /// <summary>refs.access_mode: read and written (Inc / Dec first argument, compound).</summary>
  REF_ACCESS_READWRITE = 'readwrite';
  /// <summary>refs.access_mode: var / out argument of a call (callee unknown at parse time: a doubt).</summary>
  REF_ACCESS_VAR       = 'var';
  /// <summary>refs.access_mode: address taken (`@X.Y`).</summary>
  REF_ACCESS_ADDR      = 'addr';
  /// <summary>refs.access_mode: the parser could not decide.</summary>
  REF_ACCESS_UNKNOWN   = '?';

  /// <summary>indirect_edges.kind: a call through a method-pointer / procedural variable, field or
  /// parameter (`FCallback(X)`), bound by an assignment the pass found.</summary>
  IE_KIND_METHOD_POINTER = 'method-pointer';
  /// <summary>indirect_edges.kind: an event property assigned in code (`Btn.OnClick := Handler`).</summary>
  IE_KIND_EVENT          = 'event';
  /// <summary>indirect_edges.kind: an event bound in a .dfm (`OnClick = BtnClick`).</summary>
  IE_KIND_DFM_EVENT      = 'dfm-event';
  /// <summary>indirect_edges.kind: an anonymous method or a routine passed as an argument and called by the callee.</summary>
  IE_KIND_CALLBACK_ARG   = 'callback-arg';
  /// <summary>indirect_edges.confidence: target and site both resolved to symbols.</summary>
  IE_CONF_RESOLVED = 'resolved';
  /// <summary>indirect_edges.confidence: matched by member name only (several candidates may exist).</summary>
  IE_CONF_BY_NAME  = 'by-name';

type
  /// <summary>One ds_field_accesses row (B14-1, spec 2026-11-27-derived-field-lineage-design.md section
  /// 4.3): one syntactic access to a dataset field, read or write. Emitted per routine by lane EXT-B3
  /// (DRagLint.Index.FieldLineage) into TExtFileFacts.DsFieldAccesses; written by ISymbolStore.PutExtFacts.</summary>
  /// <remarks>
  /// Strings use the DSFA_* constants; an unused string is '', an unused position 0. Ordinal is
  /// assigned by the store on write (the row's index in the file's array) and filled by the readers.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Core.Indexer.SelfCheckRoutineReaders (DRagLint.Core.Indexer.pas) ?, DRagLint.Core.Indexer.SelfCheckSig/1 (DRagLint.Core.Indexer.pas) ?, DRagLint.Core.Indexer.StoreSelfCheckHook (DRagLint.Core.Indexer.pas), DRagLint.Index.FieldLineage.TRoutinePass.EmitAccess (DRagLint.Index.FieldLineage.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetDsFieldAccesses (DRagLint.Storage.SQLite.pas) (+12 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Core.Model, DRagLint.Index.FieldLineage, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDsFieldAccessRow = record
    /// <summary>files.id; ignored on write (the file tx token supplies it), filled by the readers.</summary>
    FileId      : Int64  ;
    /// <summary>symbols.id of the enclosing routine (the program symbol for a main block).</summary>
    SymbolId    : Int64  ;
    /// <summary>0-based order within the file; set by the store.</summary>
    Ordinal     : Integer;
    /// <summary>DSFA_MODE_READ / DSFA_MODE_WRITE.</summary>
    Mode        : string ;
    /// <summary>Position of the LEAF ref of the access (the accessor, or FieldValues / `[` when there is
    /// none): the same position data_flows uses for this site.</summary>
    Line        : Integer;
    /// <summary>Column companion of Line.</summary>
    Col         : Integer;
    /// <summary>One of DSFA_SHAPE_*.</summary>
    Shape       : string ;
    /// <summary>Text before .FieldByName / .FieldValues / `[` as written; '' for shape accessor and inside with.</summary>
    DatasetText : string ;
    /// <summary>Shape accessor: the receiver of the accessor ('tblMTOTAL'); else ''.</summary>
    FieldText   : string ;
    /// <summary>The literal field name, unquoted; '' when not a literal.</summary>
    FieldName   : string ;
    /// <summary>One of DSFA_NAME_*.</summary>
    NameKind    : string ;
    /// <summary>The argument as written when NameKind is const / expr / index (max DSFA_NAME_TEXT_MAX); else ''.</summary>
    NameText    : string ;
    /// <summary>'AsFloat', 'Value', 'Clear', 'Assign' ...; '' when none.</summary>
    Accessor    : string ;
    /// <summary>One of DSFA_ROOT_*: storage of the leftmost identifier.</summary>
    RootKind    : string ;
    /// <summary>That identifier as written; '' for DSFA_ROOT_WITH.</summary>
    RootName    : string ;
    /// <summary>DSFA_ROOT_PARAM: 0-based declared position (Self excluded); else -1.</summary>
    RootIndex   : Integer;
    /// <summary>'' outside with; else the with expressions, innermost first, '|' separated.</summary>
    WithCtx     : string ;
    /// <summary>A write by `:=`: start of the right-hand side; else 0.</summary>
    RhsStartLine: Integer;
    /// <summary>Column companion of RhsStartLine.</summary>
    RhsStartCol : Integer;
    /// <summary>A write by `:=`: end of the right-hand side; else 0.</summary>
    RhsEndLine  : Integer;
    /// <summary>Column companion of RhsEndLine.</summary>
    RhsEndCol   : Integer;
    /// <summary>Start of the statement holding the access.</summary>
    StmtLine    : Integer;
    /// <summary>Column companion of StmtLine.</summary>
    StmtCol     : Integer;
  end;

  /// <summary>One loop_facts row (B14-5): the range of one loop statement and of its condition.</summary>
  /// <remarks>
  /// Parent is the INDEX of the enclosing loop of the same routine in the file's
  /// TExtFileFacts.LoopFacts array (= its ordinal), -1 = none. Ordinal is set by the store.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Core.Indexer.SelfCheckSig/1 (DRagLint.Core.Indexer.pas) ?, DRagLint.Core.Indexer.StoreSelfCheckHook (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.VerifyStoreSelfCheck (DRagLint.Core.Indexer.pas) ?, DRagLint.Index.FieldLineage.BuildLoopRow (DRagLint.Index.FieldLineage.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetLoopFacts (DRagLint.Storage.SQLite.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Core.Model, DRagLint.Index.FieldLineage, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLoopFactRow = record
    /// <summary>files.id; ignored on write, filled by the readers.</summary>
    FileId       : Int64  ;
    /// <summary>symbols.id of the enclosing routine.</summary>
    SymbolId     : Int64  ;
    /// <summary>0-based order within the file; set by the store.</summary>
    Ordinal      : Integer;
    /// <summary>Ordinal of the enclosing loop of the same routine, -1 = none.</summary>
    Parent       : Integer;
    /// <summary>One of LOOP_KIND_*.</summary>
    Kind         : string ;
    /// <summary>Whole statement: start line.</summary>
    StartLine    : Integer;
    /// <summary>Whole statement: start column.</summary>
    StartCol     : Integer;
    /// <summary>Whole statement: end line.</summary>
    EndLine      : Integer;
    /// <summary>Whole statement: end column.</summary>
    EndCol       : Integer;
    /// <summary>while: the condition; repeat: the until condition; for: from after `for` to before `do`;
    /// for-in: the collection expression. Start line.</summary>
    CondStartLine: Integer;
    /// <summary>Condition range: start column.</summary>
    CondStartCol : Integer;
    /// <summary>Condition range: end line.</summary>
    CondEndLine  : Integer;
    /// <summary>Condition range: end column.</summary>
    CondEndCol   : Integer;
  end;

  /// <summary>One symbol_extras row: the per-symbol facts of B1 (noreturn), B2 (variant part) and B8
  /// (parameter mode). Emitted by the Delphi parser (lane EXT-A1) into TParseResult.SymbolExtras.</summary>
  /// <remarks>
  /// SPARSE: a symbol with no row reads as Default: may return, not in a variant part, by
  /// value, position unknown. SymbolIdx indexes TParseResult.Symbols on the write side (the store maps
  /// it to symbols.id); readers fill SymbolId and leave SymbolIdx -1.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Core.Indexer.SelfCheckSig/1 (DRagLint.Core.Indexer.pas) ?, DRagLint.Core.Indexer.StoreSelfCheckHook (DRagLint.Core.Indexer.pas), DRagLint.Parser.Delphi13.TWalkState.AddExtra (DRagLint.Parser.Delphi13.pas), DRagLint.Storage.SQLite.ReadSymbolExtraRow (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetSymbolExtra (DRagLint.Storage.SQLite.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Core.Model, DRagLint.Parser.Delphi13, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSymbolExtraRow = record
    /// <summary>Write side: index into TParseResult.Symbols. Readers: -1.</summary>
    SymbolIdx  : Integer;
    /// <summary>Readers: symbols.id. Unused on the write side.</summary>
    SymbolId   : Int64  ;
    /// <summary>B1, routines: NORETURN_NONE / NORETURN_DIRECTIVE / NORETURN_KNOWN.</summary>
    NoReturn   : Integer;
    /// <summary>B2, record fields: 0 = not in a variant part; else the 1-based ordinal of the variant
    /// BRANCH holding the field, counted in source order over the whole record (nested parts included),
    /// so two fields with different non-zero values may overlap in memory.</summary>
    VariantPart: Integer;
    /// <summary>B2, record fields: True for the tag field of a variant part (`case Tag: T of`).</summary>
    VariantTag : Boolean;
    /// <summary>B8, parameters: one of PARAM_MODE_*.</summary>
    ParamMode  : string ;
    /// <summary>B8, parameters: 0-based declared position (Self excluded); -1 = not a parameter / unknown.</summary>
    ParamIndex : Integer;
    /// <summary>1.63 F8 (G-39), record fields: where the field's storage sits inside the record that owns
    /// its symbol, outermost first, '/'-joined. A NUMBER step is a variant branch (numbered as VariantPart
    /// numbers it, over the record scope holding the branch); a NAME step is the field whose ANONYMOUS
    /// record type holds this one. '' when no step is a branch (stored as NULL).</summary>
    /// <remarks>Two fields of one record overlap in memory iff their paths first differ at two NUMBER
    /// steps; one path a prefix of the other = containment; a differing NAME step = disjoint storage.
    /// Invariant: VariantPart &gt; 0 iff the last step is a number, which then equals VariantPart.
    /// A field inside an anonymous record inside a branch has a row with VariantPart 0 and a path.
    /// Old DB: a row written before 1.63 reads '' with VariantPart &gt; 0 -- a reader then knows only
    /// VariantPart (MAY overlap on distinct values).</remarks>
    VariantPath: string ;
  end;

  /// <summary>One call_literal_args row (SPEC-SEARCH C-1): "this literal is argument ArgIndex of that
  /// call". The call is named by the position of its ref (refs.start_line / start_col), so a reader
  /// joins refs by (file_id, call_line, call_col).</summary>
  /// <remarks>
  /// Emitted by the Delphi parser into TParseResult.CallLiteralArgs or by a routine-facts hook
  /// into TExtFileFacts.CallLiteralArgs. SymbolId is resolved by the indexer (0 = no enclosing routine)
  /// when the producer leaves it 0. A subscript (`DS.FieldValues['X']`) is stored with CallLine /
  /// CallCol = the index-access ref, CLA_KIND_STRING, CLA_KIND_CONST and CLA_KIND_IDENT only. An include parsed in
  /// several define contexts stores the union of its contexts' rows (one row per call position /
  /// argument / literal).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Core.Indexer.SelfCheckSig/1 (DRagLint.Core.Indexer.pas) ?, DRagLint.Core.Indexer.StoreSelfCheckHook (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.VerifyStoreSelfCheck (DRagLint.Core.Indexer.pas) ?, DRagLint.Parser.Delphi13.EmitCallLiteralArgs.AddRow (DRagLint.Parser.Delphi13.pas), DRagLint.Storage.SQLite.ReadCallLiteralArgRows (DRagLint.Storage.SQLite.pas) (+12 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Core.Model, DRagLint.Lint.DfmLoad, DRagLint.Parser.Delphi13, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCallLiteralArgRow = record
    /// <summary>files.id; ignored on write, filled by the readers.</summary>
    FileId      : Int64  ;
    /// <summary>symbols.id of the enclosing routine; 0 = none / not resolved yet.</summary>
    SymbolId    : Int64  ;
    /// <summary>0-based order within the file; set by the store.</summary>
    Ordinal     : Integer;
    /// <summary>Line of the call ref (refs.start_line).</summary>
    CallLine    : Integer;
    /// <summary>Column of the call ref (refs.start_col).</summary>
    CallCol     : Integer;
    /// <summary>Leaf name of the callee as written ('FieldByName').</summary>
    CalleeName  : string ;
    /// <summary>Text before the dot at the call site; '' when bare.</summary>
    ReceiverText: string ;
    /// <summary>0-based argument position.</summary>
    ArgIndex    : Integer;
    /// <summary>Number of arguments of the call.</summary>
    ArgCount    : Integer;
    /// <summary>Line of the literal.</summary>
    LitLine     : Integer;
    /// <summary>Column of the literal.</summary>
    LitCol      : Integer;
    /// <summary>One of CLA_KIND_*.</summary>
    LitKind     : string ;
    /// <summary>The decoded literal (string), or the text as written (number / const); cut at CLA_VALUE_MAX.</summary>
    Value       : string ;
  end;

  /// <summary>One string_exprs row (1.63 X6-2, contract C1): PART PartIndex of the string
  /// concatenation / Format call number Ordinal of the file.</summary>
  /// <remarks>
  /// Key (file, Ordinal, PartIndex); the PRODUCER sets Ordinal (0-based expression number in
  /// the file) and PartIndex (0-based, in source order), the store writes them as given. Line / Col =
  /// the expression start; every part of one expression repeats them. SymbolId 0 is stored NULL.
  /// PartText is cut at CLA_VALUE_MAX; at most SE_MAX_PARTS parts, the rest is one SE_PART_EXPR tail
  /// (a doubt).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Core.Model.pas) ?, declaration (DRagLint.Parser.Delphi13.pas) ?, DRagLint.Core.Indexer.MergeIncVariantV163Facts (DRagLint.Core.Indexer.pas) ?, DRagLint.Parser.Delphi13.TV163Collector.AddPart (DRagLint.Parser.Delphi13.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Core.Model, DRagLint.Parser.Delphi13, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TStringExprPartRow = record
    /// <summary>files.id; ignored on write, filled by the readers.</summary>
    FileId     : Int64  ;
    /// <summary>symbols.id of the enclosing routine; 0 = none (unit level).</summary>
    SymbolId   : Int64  ;
    /// <summary>0-based expression number within the file.</summary>
    Ordinal    : Integer;
    /// <summary>0-based part number within the expression.</summary>
    PartIndex  : Integer;
    /// <summary>Line of the expression start.</summary>
    Line       : Integer;
    /// <summary>Column of the expression start.</summary>
    Col        : Integer;
    /// <summary>SE_SHAPE_CONCAT or SE_SHAPE_FORMAT.</summary>
    Shape      : string ;
    /// <summary>Line of the part.</summary>
    PartLine   : Integer;
    /// <summary>Column of the part.</summary>
    PartCol    : Integer;
    /// <summary>One of SE_PART_*.</summary>
    PartKind   : string ;
    /// <summary>The decoded literal, or the normalised text as written.</summary>
    PartText   : string ;
    /// <summary>Index of the enclosing routine's parameter for SE_PART_PARAM, else -1.</summary>
    ParamIndex : Integer;
    /// <summary>Format: position in the open-array argument; -1 for the format string and for concat parts.</summary>
    FmtArgIndex: Integer;
  end;

  /// <summary>One member_string_writes row (1.63 X6-3, contract C1): "the member TargetText is
  /// assigned a string here".</summary>
  /// <remarks>
  /// Ordinal = the row's index in TExtFileFacts.MemberStringWrites (set by the store).
  /// Value is the folded text when every part is a literal or a constant declared in THIS file
  /// (Complete = 1), else '' with Complete = 0 (a doubt). ExprOrdinal = string_exprs ordinal of the
  /// right side, -1 when it is one literal / constant. SymbolId 0 is stored NULL.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Core.Model.pas) ?, declaration (DRagLint.Parser.Delphi13.pas) ?, DRagLint.Core.Indexer.MergeIncVariantV163Facts (DRagLint.Core.Indexer.pas) ?, DRagLint.Parser.Delphi13.TV163Collector.VisitAssignment (DRagLint.Parser.Delphi13.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Core.Model, DRagLint.Parser.Delphi13, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TMemberStringWriteRow = record
    /// <summary>files.id; ignored on write, filled by the readers.</summary>
    FileId      : Int64  ;
    /// <summary>symbols.id of the enclosing routine; 0 = none.</summary>
    SymbolId    : Int64  ;
    /// <summary>0-based order within the file; set by the store.</summary>
    Ordinal     : Integer;
    /// <summary>Line of the assignment target start.</summary>
    Line        : Integer;
    /// <summary>Column of the assignment target start.</summary>
    Col         : Integer;
    /// <summary>Normalised left side ('qry.SQL.Text').</summary>
    TargetText  : string ;
    /// <summary>Last segment of the left side ('Text').</summary>
    NameText    : string ;
    /// <summary>Text before the last dot of the left side ('qry.SQL'); '' when bare.</summary>
    ReceiverText: string ;
    /// <summary>The folded value; '' when not foldable here. Cut at CLA_VALUE_MAX.</summary>
    Value       : string ;
    /// <summary>1 = Value is the whole right side; 0 = not foldable at parse time.</summary>
    Complete    : Integer;
    /// <summary>string_exprs.ordinal of the right side; -1 = none.</summary>
    ExprOrdinal : Integer;
  end;

  /// <summary>One call_arg_counts row (1.63 X6-5, contract 0.3): the argument count of the call ref
  /// at (CallLine, CallCol).</summary>
  /// <remarks>
  /// Key (file, CallLine, CallCol); a second row at the same position replaces the first.
  /// `Q.Open;` -> 0 / HasParens 0, `Q.Open()` -> 0 / 1. No row (pre-1.63 DB) = count unknown.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Core.Model.pas) ?, declaration (DRagLint.Parser.Delphi13.pas) ?, DRagLint.Core.Indexer.MergeIncVariantV163Facts (DRagLint.Core.Indexer.pas) ?, DRagLint.Parser.Delphi13.TWalkState.AddArgCount (DRagLint.Parser.Delphi13.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Core.Model, DRagLint.Parser.Delphi13, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCallArgCountRow = record
    /// <summary>files.id; ignored on write, filled by the readers.</summary>
    FileId   : Int64  ;
    /// <summary>Line of the call ref (refs.start_line).</summary>
    CallLine : Integer;
    /// <summary>Column of the call ref (refs.start_col).</summary>
    CallCol  : Integer;
    /// <summary>Number of arguments.</summary>
    ArgCount : Integer;
    /// <summary>1 when the call is written with parentheses.</summary>
    HasParens: Integer;
  end;

  /// <summary>What a name is read for: value_uses.use_kind.</summary>
  /// <remarks>Stored as the ordinal: add at the end, never reorder.</remarks>
  TValueUse = (
    /// <summary>Not stored; no row.</summary>
    vuNone = 0,
    /// <summary>Argument of a call; the site is the called name.</summary>
    vuArgument = 1,
    /// <summary>The same, and an anonymous method is another argument of that call: a handler is registered.</summary>
    vuHandlerArgument = 2,
    /// <summary>Right side of an assignment; the site is the name that receives it.</summary>
    vuAssigned = 3,
    /// <summary>Label of a case; no site.</summary>
    vuCaseLabel = 4,
    /// <summary>First value of a range in a case label or in the set after `in`.</summary>
    vuRangeFirst = 5,
    /// <summary>Last value of that range; the next row after its vuRangeFirst.</summary>
    vuRangeLast = 6,
    /// <summary>Compared with = or &lt;&gt;, or an element of the set after `in`; the site is the operator.</summary>
    vuCompared = 7,
    /// <summary>Index of an array or a default property; the site is the indexed name.</summary>
    vuIndex = 8,
    /// <summary>Argument of an attribute; the site is the name of the declaration that carries it.</summary>
    vuAttribute = 9,
    /// <summary>Field of a record constant; the site is the start of the record.</summary>
    vuTable = 10);

  /// <summary>One value_uses row: what the name at (Line, Col) is read for.</summary>
  /// <remarks>Key (file, Line, Col), the position of the reference of that name. Names are not resolved: locals have rows too.</remarks>
  TValueUseRow = record
    /// <summary>1-based line of the name.</summary>
    Line: Integer;
    /// <summary>1-based character column.</summary>
    Col: Integer;
    /// <summary>What for.</summary>
    Use: TValueUse;
    /// <summary>1-based line of the site, see TValueUse; 0 = none.</summary>
    SiteLine: Integer;
    /// <summary>1-based character column of the site; 0 = none.</summary>
    SiteCol: Integer;
  end;

  /// <summary>One indirect_edges row (B5, lane EXT-C2): "the call site / event CAN run TargetId".
  /// A DERIVED whole-table fact: the indirect pass returns every row, ISymbolStore.ReplaceIndirectEdges
  /// replaces the table.</summary>
  /// <remarks>
  /// RefId 0 = no call ref (a .dfm event the framework fires); CallerId 0 = no calling routine
  /// in this index. BindFileId / BindLine / BindCol = where the target was bound (the assignment, or the
  /// .dfm property line), 0 when unknown.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, DRagLint.Core.Indexer.StoreSelfCheckIndirect (DRagLint.Core.Indexer.pas), DRagLint.Core.Interfaces.TIndexPassHooks.CollectIndirectEdges (DRagLint.Core.Interfaces.pas) ?, DRagLint.Index.IndirectCalls.TIndirectCallResolver.AddEdge (DRagLint.Index.IndirectCalls.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetIndirectEdges (DRagLint.Storage.SQLite.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Index.IndirectCalls, DRagLint.Storage.SQLite, DRagLint.V200.RuleSec2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TIndirectEdgeRow = record
    /// <summary>refs.id of the indirect call site; 0 = none.</summary>
    RefId     : Int64  ;
    /// <summary>symbols.id of the routine holding the call site; 0 = none.</summary>
    CallerId  : Int64  ;
    /// <summary>symbols.id of the routine that may run.</summary>
    TargetId  : Int64  ;
    /// <summary>One of IE_KIND_*.</summary>
    Kind      : string ;
    /// <summary>The variable / field / event called through, as written ('FOnChange', 'Button1.OnClick').</summary>
    ViaText   : string ;
    /// <summary>files.id of the binding site; 0 = unknown.</summary>
    BindFileId: Int64  ;
    /// <summary>Line of the binding site; 0 = unknown.</summary>
    BindLine  : Integer;
    /// <summary>Column of the binding site; 0 = unknown.</summary>
    BindCol   : Integer;
    /// <summary>IE_CONF_RESOLVED / IE_CONF_BY_NAME.</summary>
    Confidence: string ;
  end;

  /// <summary>One alias_slots row (1.69 G-57, lane EXT169-ALIAS design D1): a place inside one
  /// routine that can hold a class or interface reference, and the may-alias set it belongs to.</summary>
  /// <remarks>
  /// Produced by DRagLint.Index.AliasFacts (routine-facts hook 'alias-facts'), written by
  /// ISymbolStore.PutExtFacts in the file transaction. Slot kinds, ref kinds: ALIAS_SLOT_* /
  /// ALIAS_REF_* in DRagLint.Index.AliasFacts. A set never spans routines (SetNo is local to SymbolId).
  /// </remarks>
  TAliasSlotRow = record
    /// <summary>symbols.id of the enclosing routine (must be &gt; 0 to be written).</summary>
    SymbolId : Int64  ;
    /// <summary>1..n inside the routine, order of first appearance.</summary>
    SetNo    : Integer;
    /// <summary>local / param / result / self / field / global / member / alloc / callres.</summary>
    SlotKind : string ;
    /// <summary>As written; alloc = class name, callres = callee leaf name, member = 'X.F'.</summary>
    SlotName : string ;
    /// <summary>param: 0-based declared position (Self excluded); else -1.</summary>
    SlotIndex: Integer;
    /// <summary>symbols.id of the local / param / field / global; 0 = unknown (stored NULL).</summary>
    SlotSym  : Int64  ;
    /// <summary>obj / intf / other, from the declared type text (the reader decides refcounting).</summary>
    RefKind  : string ;
    /// <summary>Declared type as written (alloc: the class name).</summary>
    TypeText : string ;
    /// <summary>Site line (alloc / callres / member) or declaration line.</summary>
    Line     : Integer;
    /// <summary>Column of Line.</summary>
    Col      : Integer;
  end;

  /// <summary>One alias_events row (1.69 G-57): something that happens to a may-alias set at a
  /// position -- to_intf, free, intf_nil, arg, recv, store_field, store_global, return.</summary>
  /// <remarks>
  /// arg / recv / free sit on the callee / member name (the refs and call_edges join position);
  /// to_intf, intf_nil, store_* and return sit on the assignment target. Written by
  /// ISymbolStore.PutExtFacts.
  /// </remarks>
  TAliasEventRow = record
    /// <summary>symbols.id of the enclosing routine (must be &gt; 0 to be written).</summary>
    SymbolId: Int64  ;
    /// <summary>The set (TAliasSlotRow.SetNo of the same routine).</summary>
    SetNo   : Integer;
    /// <summary>One of the ALIAS_EV_* kinds.</summary>
    EvKind  : string ;
    /// <summary>obj / intf / other: the handle the event goes through.</summary>
    ViaKind : string ;
    /// <summary>Line of the event (refs join key).</summary>
    Line    : Integer;
    /// <summary>Column of the event (refs join key).</summary>
    Col     : Integer;
    /// <summary>arg / recv / free: callee or member name; store_*: the stored-into name; else ''.</summary>
    Callee  : string ;
    /// <summary>arg: 0-based argument position; else -1.</summary>
    ArgIndex: Integer;
    /// <summary>True inside a branch / loop / except (explainability only).</summary>
    Cond    : Boolean;
  end;

  /// <summary>One alias_summaries row (1.69 G-57): what a routine does to a parameter / Self /
  /// Result -- frees, stores_intf, stores_obj, returns.</summary>
  /// <remarks>
  /// Depth 0 rows are parse-time facts (the routine's own body; PutExtFacts writes them per file).
  /// Depth &gt; 0 rows belong to the alias-summaries resolve stage (lane design D4), which writes them
  /// with no ordinal, so PutExtFacts never trims them. Target: 'field:F', 'global:G', 'result',
  /// 'param:j' or ''.
  /// </remarks>
  TAliasSummaryRow = record
    /// <summary>symbols.id of the routine the summary describes (must be &gt; 0 to be written).</summary>
    SymbolId   : Int64  ;
    /// <summary>param / self / result.</summary>
    SlotKind   : string ;
    /// <summary>param position; else -1.</summary>
    SlotIndex  : Integer;
    /// <summary>One of the ALIAS_EFF_* effects.</summary>
    Effect     : string ;
    /// <summary>Where the reference goes; '' when nowhere in particular.</summary>
    Target     : string ;
    /// <summary>0 = the routine's own body; k = through k call levels.</summary>
    Depth      : Integer;
    /// <summary>True when the effect is conditional.</summary>
    Cond       : Boolean;
    /// <summary>First callee on the path when Depth &gt; 0; 0 = none (stored NULL).</summary>
    ViaSymbolId: Int64  ;
  end;

  /// <summary>Every 1.56 / 1.63 / 1.69 per-file fact of one file, written in one call by
  /// ISymbolStore.PutExtFacts (which REPLACES the file's rows in all ten tables, also when an array is
  /// empty).</summary>
  /// <remarks>
  /// Filled by the indexer: SymbolExtras and CallLiteralArgs start from the parser's
  /// TParseResult arrays; the routine-facts hooks (TIndexer.RegisterRoutineFactsHook) append to any of
  /// the four. A hook appends (`A:= A + [Row]`), never reorders: an array index is the row's ordinal and
  /// TLoopFactRow.Parent refers to it.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Indexer.pas), declaration (DRagLint.Core.Interfaces.pas), DRagLint.Core.Indexer.StoreSelfCheckHook (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.RunRoutineFactsHooks (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.VerifyStoreSelfCheck (DRagLint.Core.Indexer.pas) (+6 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Index.AliasFacts, DRagLint.Index.FieldLineage, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TExtFileFacts = record
    /// <summary>symbol_extras rows (B1, B2, B8).</summary>
    SymbolExtras   : TArray<TSymbolExtraRow>   ;
    /// <summary>ds_field_accesses rows (B14-1).</summary>
    DsFieldAccesses: TArray<TDsFieldAccessRow> ;
    /// <summary>loop_facts rows (B14-5).</summary>
    LoopFacts      : TArray<TLoopFactRow>      ;
    /// <summary>call_literal_args rows (C-1).</summary>
    CallLiteralArgs: TArray<TCallLiteralArgRow>;
    /// <summary>1.63 string_exprs rows (X6-2); the producer sets Ordinal / PartIndex.</summary>
    StringExprs       : TArray<TStringExprPartRow>   ;
    /// <summary>1.63 member_string_writes rows (X6-3).</summary>
    MemberStringWrites: TArray<TMemberStringWriteRow>;
    /// <summary>1.63 call_arg_counts rows (X6-5).</summary>
    CallArgCounts     : TArray<TCallArgCountRow>     ;
    /// <summary>2.8 value_uses rows.</summary>
    ValueUses         : TArray<TValueUseRow>         ;
    /// <summary>1.69 alias_slots rows (G-57); appended by the 'alias-facts' hook.</summary>
    AliasSlots        : TArray<TAliasSlotRow>        ;
    /// <summary>1.69 alias_events rows (G-57).</summary>
    AliasEvents       : TArray<TAliasEventRow>       ;
    /// <summary>1.69 alias_summaries rows of depth 0 (G-57).</summary>
    AliasSummaries    : TArray<TAliasSummaryRow>     ;
  end;
  /// <summary>One hop of a finding's path (taint: source -> hops -> sink), serialised as an element of
  /// the `path` array in `lint --format json` and as a SARIF threadFlow location.</summary>
  /// <remarks>
  /// Empty for every rule that does not produce a path. Hop 0 is the SOURCE; the last hop is the
  /// SINK (the finding's own position).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas), [drag-lint]declaration (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.TaintPathToJson (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.Lint.ScanShard.GetLocations (DRagLint.Lint.ScanShard.pas) ?, [drag-lint]DRagLint.Lint.ScanShard.PutFinding (DRagLint.Lint.ScanShard.pas) ?, [drag-lint]DRagLint.Lint.ScanShard.PutLocations (DRagLint.Lint.ScanShard.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.CallersParam (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.CallSummary (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.CredFindings (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.CrossesInstances (DRagLint.Lint.TaintRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.FieldSummary (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.Findings (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.GlobalSummary (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.InstanceFiltered (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.Loc (DRagLint.Lint.TaintRules.pas), [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.MayShareObject (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.MergeHop (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.UserWritesStatement (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.WriterTouches (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.V156.TAINTEXC.HandlerFinding (DRagLint.V156.TAINTEXC.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.Core.Model, [drag-lint]DRagLint.Lint.ScanShard, [drag-lint]DRagLint.Lint.TaintRules, [drag-lint]DRagLint.V156.TAINTEXC</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLintLocation = record
    /// <summary>Absolute file path of the hop.</summary>
    FilePath: string ;
    /// <summary>1-based line of the hop.</summary>
    Line    : Integer;
    /// <summary>Column of the hop (refs base); 0 when unknown.</summary>
    Col     : Integer;
    /// <summary>Qualified name of the routine the hop is in; '' when none.</summary>
    Routine : string ;
    /// <summary>Short hop description ('source ParamStr', 'param 0 of TDal.Run', 'via field TFoo.FSql',
    /// 'sink ExecSQL'); free text for humans, not parsed.</summary>
    Note    : string ;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.ChangedSince.pas) ?, [drag-lint]declaration (DRagLint.CLI.DocExamples.pas) ?, [drag-lint]declaration (DRagLint.CLI.EdgeMode.pas) ?, [drag-lint]declaration (DRagLint.CLI.IndexRules.pas) ?, [drag-lint]declaration (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]declaration (DRagLint.CLI.LintRun.pas) ?, [drag-lint]declaration (DRagLint.CLI.OldPrograms.pas) ?, [drag-lint]declaration (DRagLint.CLI.Support.pas) ?, [drag-lint]declaration (DRagLint.CLI.TeamExport.pas) ?, [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas) ?, [drag-lint]declaration (DRagLint.Core.Notices.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.BoundsNilChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.CloneChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.ConcurrencyChecks.pas) ?,
  /// [drag-lint]declaration (DRagLint.Diagnostics.ControlFlowChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.DeadCodeChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.DeclChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.DeclParityChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.DisallowedChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.EnumOrdinalCast.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.ExceptionThreadChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.ExprChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.FreedUse.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.LifetimeShapeChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.ModernizeChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.NamingChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.OncePerCause.pas) ?,
  /// [drag-lint]declaration (DRagLint.Diagnostics.OwnershipChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.ParityExtChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.PpChecks.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.SizeChecks.pas) ?, [drag-lint]declaration (DRagLint.Doc.ExampleCheck.pas) ?, [drag-lint]declaration (DRagLint.Fix.Expr.pas) ?, [drag-lint]declaration (DRagLint.Fix.ProjectWide.pas) ?, [drag-lint]declaration (DRagLint.Fix.Stmt.pas) ?, [drag-lint]declaration (DRagLint.Fix.Templates.pas) ?, [drag-lint]declaration (DRagLint.Fix.V312.Style.pas) ?, [drag-lint]declaration (DRagLint.Lint.AncestorNotInProject.pas) ?, [drag-lint]declaration (DRagLint.Lint.Autofix.pas) ?, [drag-lint]declaration (DRagLint.Lint.Baseline.pas) ?, [drag-lint]declaration (DRagLint.Lint.ClassMetrics.pas) ?, [drag-lint]declaration (DRagLint.Lint.CommentBlock.pas) ?, [drag-lint]declaration (DRagLint.Lint.DataClump.pas) ?,
  /// [drag-lint]declaration (DRagLint.Lint.DataModuleFormGlobal.pas) ?, [drag-lint]declaration (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]declaration (DRagLint.Lint.DocRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.EffectRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.EnumOrdinalPersisted.pas) ?, [drag-lint]declaration (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]declaration (DRagLint.Lint.FixPlaceNotes.pas) ?, [drag-lint]declaration (DRagLint.Lint.FixProof.pas) ?, [drag-lint]declaration (DRagLint.Lint.FixTier.pas) ?, [drag-lint]declaration (DRagLint.Lint.FixUsesOrder.pas) ?, [drag-lint]declaration (DRagLint.Lint.FormatSettingsWrites.pas) ?, [drag-lint]declaration (DRagLint.Lint.HouseStyle.pas) ?, [drag-lint]declaration (DRagLint.Lint.IfdefUndefined.pas) ?, [drag-lint]declaration (DRagLint.Lint.IncludeCycleRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.IndexRule.pas) ?, [drag-lint]declaration (DRagLint.Lint.IndexRuleRun.pas) ?,
  /// [drag-lint]declaration (DRagLint.Lint.InitSections.pas) ?, [drag-lint]declaration (DRagLint.Lint.Linter.pas) ?, [drag-lint]declaration (DRagLint.Lint.LookupSourceFiltered.pas) ?, [drag-lint]declaration (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]declaration (DRagLint.Lint.OpaqueToAnalysis.pas) ?, [drag-lint]declaration (DRagLint.Lint.ParamTooWide.pas) ?, [drag-lint]declaration (DRagLint.Lint.PlatformDivergent.pas) ?, [drag-lint]declaration (DRagLint.Lint.ProjectChecks.pas) ?, [drag-lint]declaration (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.QueryRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.ReadNeverAssigned.pas) ?, [drag-lint]declaration (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.RepairTime.pas) ?, [drag-lint]declaration (DRagLint.Lint.RttiRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.RuleCache.pas) ?, [drag-lint]declaration (DRagLint.Lint.RuleGuard.pas) ?,
  /// [drag-lint]declaration (DRagLint.Lint.ScanShard.pas) ?, [drag-lint]declaration (DRagLint.Lint.SchemaRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.SpeculativeGenerality.pas) ?, [drag-lint]declaration (DRagLint.Lint.Supersede.pas) ?, [drag-lint]declaration (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]declaration (DRagLint.Lint.UnusedEnumValue.pas) ?, [drag-lint]declaration (DRagLint.Lint.UnusedGlobal.pas) ?, [drag-lint]declaration (DRagLint.Lint.UsesCertainty.pas) ?, [drag-lint]declaration (DRagLint.LSP.UsesOnSave.pas) ?, [drag-lint]declaration (DRagLint.MCP.CliTools.pas) ?, [drag-lint]declaration (DRagLint.MCP.Server.pas) ?, [drag-lint]declaration (DRagLint.Output.ExitCode.pas) ?, [drag-lint]declaration (DRagLint.Output.Sarif.pas) ?, [drag-lint]declaration (DRagLint.Query.ScmFind.pas) ?, [drag-lint]declaration (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]declaration (DRagLint.Refactor.NamingFix.pas) ?, [drag-lint]declaration (DRagLint.V151.Api.pas) ?,
  /// [drag-lint]declaration (DRagLint.V151.APP.pas) ?, [drag-lint]declaration (DRagLint.V151.APP.Support.pas) ?, [drag-lint]declaration (DRagLint.V151.CMP.pas) ?, [drag-lint]declaration (DRagLint.V151.CMP.Support.pas) ?, [drag-lint]declaration (DRagLint.V151.DFMA.pas) ?, [drag-lint]declaration (DRagLint.V151.DFMA.Support.pas) ?, [drag-lint]declaration (DRagLint.V151.DFMB.pas) ?, [drag-lint]declaration (DRagLint.V151.DFMB.Support.pas) ?, [drag-lint]declaration (DRagLint.V151.Dispatch.pas) ?, [drag-lint]declaration (DRagLint.V151.DS.pas) ?, [drag-lint]declaration (DRagLint.V151.DS.Support.pas) ?, [drag-lint]declaration (DRagLint.V151.EXC.pas) ?, [drag-lint]declaration (DRagLint.V151.EXC.Support.pas) ?, [drag-lint]declaration (DRagLint.V151.MEM.pas) ?, [drag-lint]declaration (DRagLint.V151.MEM.Support.pas) ?, [drag-lint]declaration (DRagLint.V151.OO.pas) ?, [drag-lint]declaration (DRagLint.V151.OO.Support.pas) ?, [drag-lint]declaration (DRagLint.V151.RTLCOLL.pas) ?,
  /// [drag-lint]declaration (DRagLint.V151.RTLSTR.pas) ?, [drag-lint]declaration (DRagLint.V151.STY.pas) ?, [drag-lint]declaration (DRagLint.V151.THRA.pas) ?, [drag-lint]declaration (DRagLint.V151.THRA.Support.pas) ?, [drag-lint]declaration (DRagLint.V151.THRB.pas) ?, [drag-lint]declaration (DRagLint.V151.THRB.Support.pas) ?, [drag-lint]declaration (DRagLint.V151.TXT.pas) ?, [drag-lint]declaration (DRagLint.V151.TXT.Support.pas) ?, [drag-lint]declaration (DRagLint.V151.TYP.pas) ?, [drag-lint]declaration (DRagLint.V151.TYP.Support.pas) ?, [drag-lint]declaration (DRagLint.V152.APP2.pas) ?, [drag-lint]declaration (DRagLint.V152.APP2.Support.pas) ?, [drag-lint]declaration (DRagLint.V152.ATLA.pas) ?, [drag-lint]declaration (DRagLint.V152.ATLA.Support.pas) ?, [drag-lint]declaration (DRagLint.V152.ATLB.pas) ?, [drag-lint]declaration (DRagLint.V152.ATLB.Support.pas) ?, [drag-lint]declaration (DRagLint.V152.DEFAULTS.pas) ?, [drag-lint]declaration (DRagLint.V152.DOCPOL.pas) ?,
  /// [drag-lint]declaration (DRagLint.V152.FPS.pas) ?, [drag-lint]declaration (DRagLint.V152.PROJ2.pas) ?, [drag-lint]declaration (DRagLint.V152.PROJ2.Support.pas) ?, [drag-lint]declaration (DRagLint.V152.PTW.pas) ?, [drag-lint]declaration (DRagLint.V152.RTTI5.pas) ?, [drag-lint]declaration (DRagLint.V152.UNCONN.pas) ?, [drag-lint]declaration (DRagLint.V152.XCONST.pas) ?, [drag-lint]declaration (DRagLint.V154.DFM.pas) ?, [drag-lint]declaration (DRagLint.V154.EXPR.Decided.pas) ?, [drag-lint]declaration (DRagLint.V154.EXPR.pas) ?, [drag-lint]declaration (DRagLint.V154.EXPR.Support.pas) ?, [drag-lint]declaration (DRagLint.V154.FLOW.pas) ?, [drag-lint]declaration (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]declaration (DRagLint.V154.SCHEMA.pas) ?, [drag-lint]declaration (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]declaration (DRagLint.V154.SQL.pas) ?, [drag-lint]declaration (DRagLint.V154.SQL.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.DFMR.pas) ?,
  /// [drag-lint]declaration (DRagLint.V156.FACTA.pas) ?, [drag-lint]declaration (DRagLint.V156.FACTA.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.G32.pas) ?, [drag-lint]declaration (DRagLint.V156.G32.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.MEMA.pas) ?, [drag-lint]declaration (DRagLint.V156.MEMA.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.MEMB.pas) ?, [drag-lint]declaration (DRagLint.V156.MEMB.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.OOA1.pas) ?, [drag-lint]declaration (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.OOA2.pas) ?, [drag-lint]declaration (DRagLint.V156.OOA2.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.OOB1.pas) ?, [drag-lint]declaration (DRagLint.V156.OOB1.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.OOB2.pas) ?, [drag-lint]declaration (DRagLint.V156.OOB2.Support.pas) ?, [drag-lint]declaration (DRagLint.V156.TAINTEXC.pas) ?, [drag-lint]declaration (DRagLint.V156.THR.pas) ?,
  /// [drag-lint]declaration (DRagLint.V156.THR.Support.pas) ?, [drag-lint]declaration (DRagLint.V163.SMELL.pas) ?, [drag-lint]declaration (DRagLint.V163.SMELL.Support.pas) ?, [drag-lint]declaration (DRagLint.V164.DI.Project.pas) ?, [drag-lint]declaration (DRagLint.V164.EnumCand.pas) ?, [drag-lint]declaration (DRagLint.V164.NOUI.pas) ?, [drag-lint]declaration (DRagLint.V164.NOUI.Support.pas) ?, [drag-lint]declaration (DRagLint.V164.REPO.Dfm.pas) ?, [drag-lint]declaration (DRagLint.V164.REPO.Lookup.pas) ?, [drag-lint]declaration (DRagLint.V164.Sonar.pas) ?, [drag-lint]declaration (DRagLint.V165.DivZeroFlow.pas) ?, [drag-lint]declaration (DRagLint.V165.EnumRules.pas) ?, [drag-lint]declaration (DRagLint.V165.RCA.pas) ?, [drag-lint]declaration (DRagLint.V165.RCB.pas) ?, [drag-lint]declaration (DRagLint.V165.RCC.pas) ?, [drag-lint]declaration (DRagLint.V165.RCD.pas) ?, [drag-lint]declaration (DRagLint.V165.REPO.Ext.pas) ?, [drag-lint]declaration (DRagLint.V165.REPO.Ext2.pas) ?,
  /// [drag-lint]declaration (DRagLint.V165.Sonar2.pas) ?, [drag-lint]declaration (DRagLint.V166.R4.pas) ?, [drag-lint]declaration (DRagLint.V166.RCE.Support.pas) ?, [drag-lint]declaration (DRagLint.V166.RCE1.pas) ?, [drag-lint]declaration (DRagLint.V166.RCE2.pas) ?, [drag-lint]declaration (DRagLint.V166.VariantPunning.pas) ?, [drag-lint]declaration (DRagLint.V167.DataModule.pas) ?, [drag-lint]declaration (DRagLint.V167.RCF1.pas) ?, [drag-lint]declaration (DRagLint.V167.RCF2.pas) ?, [drag-lint]declaration (DRagLint.V167.RCF3.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG1.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG2.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG3.pas) ?, [drag-lint]declaration (DRagLint.V167.RCG4.pas) ?, [drag-lint]declaration (DRagLint.V168.SCA.pas) ?, [drag-lint]declaration (DRagLint.V169.AliasRules.pas) ?, [drag-lint]declaration (DRagLint.V169.ConstStr.pas) ?, [drag-lint]declaration (DRagLint.V169.RcH1.pas) ?,
  /// [drag-lint]declaration (DRagLint.V169.RcH2.pas) ?, [drag-lint]declaration (DRagLint.V169.Sonar4.pas) ?, [drag-lint]declaration (DRagLint.V171.LocalTime.pas) ?, [drag-lint]declaration (DRagLint.V171.RuleRes.pas) ?, [drag-lint]declaration (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]declaration (DRagLint.V200.SqlRules.pas) ?, [drag-lint]declaration (DRagLint.V210.ArgumentName.pas) ?, [drag-lint]declaration (DRagLint.V210.Ast.pas) ?, [drag-lint]declaration (DRagLint.V210.BooleanEval.pas) ?, [drag-lint]declaration (DRagLint.V210.BugShape.Support.pas) ?, [drag-lint]declaration (DRagLint.V210.BugShapes.pas) ?, [drag-lint]declaration (DRagLint.V210.CharRange.pas) ?, [drag-lint]declaration (DRagLint.V210.CursorRestore.pas) ?, [drag-lint]declaration (DRagLint.V210.DanglingElse.pas) ?, [drag-lint]declaration (DRagLint.V210.DataShapes.pas) ?, [drag-lint]declaration (DRagLint.V210.DocDeprecated.pas) ?, [drag-lint]declaration (DRagLint.V210.DroppedFresh.pas) ?,
  /// [drag-lint]declaration (DRagLint.V210.DuplicateKey.pas) ?, [drag-lint]declaration (DRagLint.V210.EmptyMessage.pas) ?, [drag-lint]declaration (DRagLint.V210.EpsilonNoAbs.pas) ?, [drag-lint]declaration (DRagLint.V210.EqualsRules.pas) ?, [drag-lint]declaration (DRagLint.V210.EvalOrder.pas) ?, [drag-lint]declaration (DRagLint.V210.ExceptionFlow.pas) ?, [drag-lint]declaration (DRagLint.V210.HidesRtl.pas) ?, [drag-lint]declaration (DRagLint.V210.HResult.pas) ?, [drag-lint]declaration (DRagLint.V210.KeyRules.pas) ?, [drag-lint]declaration (DRagLint.V210.LastError.pas) ?, [drag-lint]declaration (DRagLint.V210.LockRules.pas) ?, [drag-lint]declaration (DRagLint.V210.LoopJumps.pas) ?, [drag-lint]declaration (DRagLint.V210.MinMaxConst.pas) ?, [drag-lint]declaration (DRagLint.V210.Modern.pas) ?, [drag-lint]declaration (DRagLint.V210.Modern.Support.pas) ?, [drag-lint]declaration (DRagLint.V210.NestedComment.pas) ?, [drag-lint]declaration (DRagLint.V210.NilCheckOther.pas) ?,
  /// [drag-lint]declaration (DRagLint.V210.NotImplemented.pas) ?, [drag-lint]declaration (DRagLint.V210.NumRules.pas) ?, [drag-lint]declaration (DRagLint.V210.OnlyReraises.pas) ?, [drag-lint]declaration (DRagLint.V210.OperandTwice.pas) ?, [drag-lint]declaration (DRagLint.V210.OwningCopy.pas) ?, [drag-lint]declaration (DRagLint.V210.PCharCompare.pas) ?, [drag-lint]declaration (DRagLint.V210.ReadOnlyWrite.pas) ?, [drag-lint]declaration (DRagLint.V210.RecordBytes.pas) ?, [drag-lint]declaration (DRagLint.V210.RegexInLoop.pas) ?, [drag-lint]declaration (DRagLint.V210.RepeatedWord.pas) ?, [drag-lint]declaration (DRagLint.V210.ReplaceNoEffect.pas) ?, [drag-lint]declaration (DRagLint.V210.RootDelete.pas) ?, [drag-lint]declaration (DRagLint.V210.SchemaRules.pas) ?, [drag-lint]declaration (DRagLint.V210.SecretFiles.pas) ?, [drag-lint]declaration (DRagLint.V210.SelfNil.pas) ?, [drag-lint]declaration (DRagLint.V210.ThreadRules.pas) ?, [drag-lint]declaration (DRagLint.V220.TypedRules2.pas) ?,
  /// [drag-lint]declaration (DRagLint.V230.LabelFocus.pas) ?, [drag-lint]declaration (DRagLint.V230.NilNoLeave.pas) ?, [drag-lint]declaration (DRagLint.V260.BareReraise.pas) ?, [drag-lint]declaration (DRagLint.V260.CreateProcQuote.pas) ?, [drag-lint]declaration (DRagLint.V260.EqualsOverload.pas) ?, [drag-lint]declaration (DRagLint.V260.IdAlias.pas) ?, [drag-lint]declaration (DRagLint.V260.LockOnSelf.pas) ?, [drag-lint]declaration (DRagLint.V270.BareFree.pas) ?, [drag-lint]declaration (DRagLint.V270.DocCref.pas) ?, [drag-lint]declaration (DRagLint.V270.FieldNeverRead.pas) ?, [drag-lint]declaration (DRagLint.V270.MainDeadlock.pas) ?, [drag-lint]declaration (DRagLint.V270.MemberHides.pas) ?, [drag-lint]declaration (DRagLint.V270.NilUse.pas) ?, [drag-lint]declaration (DRagLint.V270.OverrideDefault.pas) ?, [drag-lint]declaration (DRagLint.V270.PathRules.pas) ?, [drag-lint]declaration (DRagLint.V270.PropertyFields.pas) ?, [drag-lint]declaration (DRagLint.V270.ResetMisses.pas) ?,
  /// [drag-lint]declaration (DRagLint.V270.Support.pas) ?, [drag-lint]declaration (DRagLint.V270.TxDialog.pas) ?, [drag-lint]declaration (DRagLint.V270.UiWait.pas) ?, [drag-lint]declaration (DRagLint.V280.DroppedRtl.pas) ?, [drag-lint]declaration (DRagLint.V280.FontFiles.pas) ?, [drag-lint]declaration (DRagLint.V280.FontRules.pas) ?, [drag-lint]declaration (DRagLint.V280.StartValue.pas) ?, [drag-lint]declaration (DRagLint.V290.DprForms.pas) ?, [drag-lint]declaration (DRagLint.V290.LocalHides.pas) ?, [drag-lint]declaration (DRagLint.V290.LocalOutParam.pas) ?, [drag-lint]declaration (DRagLint.V290.LocalOwnUnit.pas) ?, [drag-lint]declaration (DRagLint.V290.LocalRules.pas) ?, [drag-lint]declaration (DRagLint.V290.LocalShapes.pas) ?, [drag-lint]declaration (DRagLint.V290.LocalWarnOff.pas) ?, [drag-lint]declaration (DRagLint.V290.NewaActiveData.pas) ?, [drag-lint]declaration (DRagLint.V290.NewaRules.pas) ?, [drag-lint]declaration (DRagLint.V290.NewaSameValue.pas) ?,
  /// [drag-lint]declaration (DRagLint.V290.NewaUnusedResult.pas) ?, [drag-lint]declaration (DRagLint.V290.NewbComment.pas) ?, [drag-lint]declaration (DRagLint.V290.NewbLockIo.pas) ?, [drag-lint]declaration (DRagLint.V290.NewbRules.pas) ?, [drag-lint]declaration (DRagLint.V290.NewbUiIo.pas) ?, [drag-lint]declaration (DRagLint.V290.OtherShapes.pas) ?, [drag-lint]declaration (DRagLint.V290.ProofCallback.pas) ?, [drag-lint]declaration (DRagLint.V290.ProofCtorOrder.pas) ?, [drag-lint]declaration (DRagLint.V290.ProofDataset.pas) ?, [drag-lint]declaration (DRagLint.V290.ProofRules.pas) ?, [drag-lint]declaration (DRagLint.V290.ProofShapes.pas) ?, [drag-lint]declaration (DRagLint.V290.SilentShapes.pas) ?, [drag-lint]declaration (DRagLint.V290.TickCount.pas) ?, [drag-lint]declaration (DRagLint.V300.CodePageText.pas) ?, [drag-lint]declaration (DRagLint.V300.DatasetReenter.pas) ?, [drag-lint]declaration (DRagLint.V300.FormComment.pas) ?, [drag-lint]declaration (DRagLint.V300.OwnFaults.pas) ?,
  /// [drag-lint]declaration (DRagLint.V300.QueuedWindow.pas) ?, [drag-lint]declaration (DRagLint.V300.RecordResult.pas) ?, [drag-lint]declaration (DRagLint.V300.RegexPerCall.pas) ?, [drag-lint]declaration (DRagLint.V300.StyleCode.pas) ?, [drag-lint]declaration (DRagLint.V300.VisualCut.pas) ?, [drag-lint]declaration (DRagLint.V300.VisualIdeas.pas) ?, [drag-lint]declaration (DRagLint.V300.VisualOutside.pas) ?, [drag-lint]declaration (DRagLint.V300.VisualOverlap.pas) ?, [drag-lint]declaration (DRagLint.V311.AssignGaps.pas) ?, [drag-lint]declaration (DRagLint.V311.ClassMembers.pas) ?, [drag-lint]declaration (DRagLint.V311.DatasetFields.pas) ?, [drag-lint]declaration (DRagLint.V311.FaultRules.pas) ?, [drag-lint]declaration (DRagLint.V311.FileAndRegistry.pas) ?, [drag-lint]declaration (DRagLint.V311.MessageRules.pas) ?, [drag-lint]declaration (DRagLint.V311.OwnedProperty.pas) ?, [drag-lint]declaration (DRagLint.V311.ProcessHandles.pas) ?,
  /// [drag-lint]declaration (DRagLint.V311.ResultTests.pas) ?, [drag-lint]declaration (DRagLint.V311.ScanRules.pas) ?, [drag-lint]declaration (DRagLint.V311.SelfCopy.pas) ?, [drag-lint]declaration (DRagLint.V311.SilentEvent.pas) ?, [drag-lint]declaration (DRagLint.V311.StyleRule.pas) ?, [drag-lint]declaration (DRagLint.V311.SwappedArguments.pas) ?, [drag-lint]declaration (DRagLint.V311.SystemCalls.pas) ?, [drag-lint]declaration (DRagLint.V311.UiRules.pas) ?, [drag-lint]declaration (DRagLint.V311.UiRulesB.pas) ?, [drag-lint]declaration (DRagLint.V311.WordingRules.pas) ?, [drag-lint]declaration (DRagLint.V312.FontSizeRules.pas) ?, [drag-lint]declaration (DRagLint.V312.StyleProof.pas) ?, [drag-lint]declaration (DRagLint.V312.TypedSql.pas) ?, [drag-lint]declaration (V164.DI.Ast.pas) ?, [drag-lint]DRagLint.CLI.ChangedSince.KeepFindingsChangedSince (DRagLint.CLI.ChangedSince.pas) ?, [drag-lint]DRagLint.CLI.ChangedSince.TNestedRepo.Keeps (DRagLint.CLI.ChangedSince.pas) ?,
  /// [drag-lint]DRagLint.CLI.DocExamples.DocExampleFindings (DRagLint.CLI.DocExamples.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.NoFindingReason (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.EdgeMode.CollectDlFindings (DRagLint.CLI.EdgeMode.pas) ?, [drag-lint]DRagLint.CLI.EdgeMode.LintFindingKey (DRagLint.CLI.EdgeMode.pas) ?, [drag-lint]DRagLint.CLI.EdgeMode.MarkLspFindings (DRagLint.CLI.EdgeMode.pas) ?, [drag-lint]DRagLint.CLI.IndexRules.IndexRuleFindings (DRagLint.CLI.IndexRules.pas) ?, [drag-lint]DRagLint.CLI.IndexRules.PrintCheckJson (DRagLint.CLI.IndexRules.pas) ?, [drag-lint]DRagLint.CLI.IndexRules.PrintCheckText (DRagLint.CLI.IndexRules.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.LintJobs.ScanInProcesses (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]DRagLint.CLI.LintJobs.TakeOver (DRagLint.CLI.LintJobs.pas) ?,
  /// [drag-lint]DRagLint.CLI.LintJobs.TakeOverDocs (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]DRagLint.CLI.LintJobs.TakeOverPhase (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]DRagLint.CLI.LintJobs.TLintWorker.Closed (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]DRagLint.CLI.LintJobs.TLintWorker.DoPhases (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]DRagLint.CLI.LintJobs.TLintWorker.PhaseFindings (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]DRagLint.CLI.LintJobs.TLintWorker.StartScan (DRagLint.CLI.LintJobs.pas) ?, [drag-lint]DRagLint.CLI.LintRun.AddRenameJson (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ApplyLineMarkers.EmitHint (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.AskedFor (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.BuildExceptionRewriteEdits (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.CircularUsesForFile (DRagLint.CLI.LintRun.pas),
  /// [drag-lint]DRagLint.CLI.LintRun.CircularUsesForFile.CycleReviewedAt (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.CycleMemberFindings (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DoLintProject (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DropUnitExcludedFindings (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.DropUsesFragmentParseErrors (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.EmitFixDiff (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.FinalizeAndOutput.HandOverRun (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FindingsInFile (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FindingsTextEmitter (DRagLint.CLI.LintRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.LintRun.FixEditedKeys (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FixPossibleCommand (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FixTierSummaryLine (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FormFindingsOfUnit (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.LayeringFindings (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.MarkHeldFixes (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.NamingFixIdentifier (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.NamingFixReadBareInWith (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.NamingFixReferencedByBinaryForm (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.NamingFixReferencedByUnindexedForm (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.PartialFindingsJson (DRagLint.CLI.LintRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.LintRun.PlanMultiOwnerNaming (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.PreviewAddTierNotes (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ProjectRuleFindings (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ReconcileUnusedUnitsWithBuffer (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ResolveFixTiers (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ReviewedCycleMemberFindings (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.RunTaintRules (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ScanAdd (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ScopeWalkFindingsToClosure (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.SupersedingRule (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.TaintFindings (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.UnfixedReason (DRagLint.CLI.LintRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.LintRun.UnitNotInLibraryFindings (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.WholeGraphProvider (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.OldPrograms.CountStyle (DRagLint.CLI.OldPrograms.pas) ?, [drag-lint]DRagLint.CLI.OldPrograms.ManyFindingsAdvice (DRagLint.CLI.OldPrograms.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoCheckAst (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestUnusedLocals (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.Support.RoutineMetricFindings (DRagLint.CLI.Support.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Core.Model.TLintFinding.AtSymbol (DRagLint.Core.Model.pas), [drag-lint]DRagLint.Core.Notices.NoticeRowOfFinding (DRagLint.Core.Notices.pas) ?, [drag-lint]DRagLint.Core.Notices.PartitionNotices (DRagLint.Core.Notices.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.BuildUnusedLocalFixEdits (DRagLint.Diagnostics.AstChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.Check (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit.CheckList (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCognitiveComplexity.Visit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCognitiveComplexity/1 (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCognitiveComplexity/2 (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckControlFlowInFinally (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckControlFlowInFinally.SearchFinally (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCriticalSection (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCriticalSection.VisitProcs (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCyclomaticComplexity.Visit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCyclomaticComplexity/1 (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCyclomaticComplexity/2 (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen.VisitProcs (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFireDacSqlMismatch (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFireDacSqlMismatch.WalkBody (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFormatCall (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFormatCall.CheckSpecValid (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFormatCall.Visit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckGlobalFormVars (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckGlobalFormVars.CheckGlobalVarDecls (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckHardcodedPath (DRagLint.Diagnostics.AstChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckHardcodedPath.ReportAt (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckHardcodedPath.ReportOrphanLiterals (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckInterfaceCycles (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckInterfaceCycles.Report (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckLoopAtMostOnce (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckLoopAtMostOnce.Visit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMissingInherited (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMissingInherited.CheckProc (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMutableGlobalVars (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMutableGlobalVars.CheckGlobalVarDecls (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckPathTraversal (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckPathTraversal.Visit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckRaiseInFinally (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckRaiseInFinally.SearchForRaise (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckRoutineMetrics (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckRoutineMetrics.CheckProc.Emit (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSeparateQueryFromModifier (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSeparateQueryFromModifier.VisitProc (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckShellExec (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckShellExec.Visit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckStatGatedDestructive (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckStatGatedDestructive.Emit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSwallowedExcept (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSwallowedExcept.Visit (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors.Visit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTooManyExitPoints.Visit (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTooManyExitPoints/1 (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTooManyExitPoints/2 (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.AddCapped (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.CheckExpr (DRagLint.Diagnostics.AstChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.VisitDualHandle (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUiThread (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUiThread.Flag (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnbalancedBeginEnd (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUndeclared (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnprotectedFree (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnprotectedFree.WalkBody (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnusedLocals (DRagLint.Diagnostics.AstChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnusedLocals.CheckProc (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUseAfterFree (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckVirtualInConstructor (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckVirtualInConstructor.FlagCalls (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.CheckProc.Consider (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.CheckProc.ConsiderEnumRead (DRagLint.Diagnostics.AstChecks.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.CheckProc.NoteMoreHidden (DRagLint.Diagnostics.AstChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.DropNonStringConcat (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.FixCopyPasteAssignment (DRagLint.Diagnostics.BoundsNilChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.FixIndexPossiblyOutOfRange (DRagLint.Diagnostics.BoundsNilChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.TBnRun.Create (DRagLint.Diagnostics.BoundsNilChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.TBnRun.EmitAt (DRagLint.Diagnostics.BoundsNilChecks.pas), [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.TBnRun.Run (DRagLint.Diagnostics.BoundsNilChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.BoundsNilChecks.TBoundsNilChecker.Check (DRagLint.Diagnostics.BoundsNilChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.CloneChecks.RunEngine (DRagLint.Diagnostics.CloneChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.CloneChecks.RunEngine.EmitPair (DRagLint.Diagnostics.CloneChecks.pas),
  /// [drag-lint]DRagLint.Diagnostics.CloneChecks.TCloneChecker.Check (DRagLint.Diagnostics.CloneChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.CloneChecks.TCloneChecker.CheckProject (DRagLint.Diagnostics.CloneChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ConcurrencyChecks.TConcurrencyChecker.Check (DRagLint.Diagnostics.ConcurrencyChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ConcurrencyChecks.TConcurrencyChecker.Check.EmitAt (DRagLint.Diagnostics.ConcurrencyChecks.pas), [drag-lint]DRagLint.Diagnostics.ControlFlowChecks.TCfRun.Create (DRagLint.Diagnostics.ControlFlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ControlFlowChecks.TCfRun.EmitAt (DRagLint.Diagnostics.ControlFlowChecks.pas), [drag-lint]DRagLint.Diagnostics.ControlFlowChecks.TCfRun.Run (DRagLint.Diagnostics.ControlFlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ControlFlowChecks.TControlFlowChecker.Check (DRagLint.Diagnostics.ControlFlowChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.DeadCodeChecks.AddLongLineFindings (DRagLint.Diagnostics.DeadCodeChecks.pas), [drag-lint]DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check (DRagLint.Diagnostics.DeadCodeChecks.pas), [drag-lint]DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.EmitAt (DRagLint.Diagnostics.DeadCodeChecks.pas), [drag-lint]DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.Visit (DRagLint.Diagnostics.DeadCodeChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DeclChecks.TDeclChecker.Check (DRagLint.Diagnostics.DeclChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DeclChecks.TDeclRun.Create (DRagLint.Diagnostics.DeclChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DeclChecks.TDeclRun.EmitAt (DRagLint.Diagnostics.DeclChecks.pas), [drag-lint]DRagLint.Diagnostics.DeclChecks.TDeclRun.Run (DRagLint.Diagnostics.DeclChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DeclParityChecks.TDeclParityChecker.Check (DRagLint.Diagnostics.DeclParityChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.DeclParityChecks.TParityRun.Create (DRagLint.Diagnostics.DeclParityChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DeclParityChecks.TParityRun.EmitSpan (DRagLint.Diagnostics.DeclParityChecks.pas), [drag-lint]DRagLint.Diagnostics.DeclParityChecks.TParityRun.Run (DRagLint.Diagnostics.DeclParityChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DisallowedChecks.MakeFinding (DRagLint.Diagnostics.DisallowedChecks.pas), [drag-lint]DRagLint.Diagnostics.DisallowedChecks.ScanKind (DRagLint.Diagnostics.DisallowedChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.DisallowedChecks.TDisallowedChecker.Check (DRagLint.Diagnostics.DisallowedChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.EnumOrdinalCast.TEnumOrdinalCastChecker.Check (DRagLint.Diagnostics.EnumOrdinalCast.pas) ?, [drag-lint]DRagLint.Diagnostics.EnumOrdinalCast.TEnumOrdinalCastChecker.Check.EmitAt (DRagLint.Diagnostics.EnumOrdinalCast.pas),
  /// [drag-lint]DRagLint.Diagnostics.ExceptionThreadChecks.TExceptionThreadChecker.Check (DRagLint.Diagnostics.ExceptionThreadChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ExceptionThreadChecks.TExceptionThreadChecker.Check.Emit (DRagLint.Diagnostics.ExceptionThreadChecks.pas), [drag-lint]DRagLint.Diagnostics.ExprChecks.TExprChecker.Check (DRagLint.Diagnostics.ExprChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ExprChecks.TExprChecker.Check.EmitAt (DRagLint.Diagnostics.ExprChecks.pas), [drag-lint]DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.Emit (DRagLint.Diagnostics.FlowChecks.pas), [drag-lint]DRagLint.Diagnostics.FreedUse.CheckFreedUses (DRagLint.Diagnostics.FreedUse.pas) ?, [drag-lint]DRagLint.Diagnostics.FreedUse.TFreedWalk.Create (DRagLint.Diagnostics.FreedUse.pas) ?, [drag-lint]DRagLint.Diagnostics.FreedUse.TFreedWalk.Tell (DRagLint.Diagnostics.FreedUse.pas),
  /// [drag-lint]DRagLint.Diagnostics.LifetimeShapeChecks.TLifetimeShapeChecker.Check (DRagLint.Diagnostics.LifetimeShapeChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.LifetimeShapeChecks.TShapeRun.CheckBoundRefs (DRagLint.Diagnostics.LifetimeShapeChecks.pas), [drag-lint]DRagLint.Diagnostics.LifetimeShapeChecks.TShapeRun.Create (DRagLint.Diagnostics.LifetimeShapeChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.LifetimeShapeChecks.TShapeRun.Emit (DRagLint.Diagnostics.LifetimeShapeChecks.pas), [drag-lint]DRagLint.Diagnostics.LifetimeShapeChecks.TShapeRun.Findings (DRagLint.Diagnostics.LifetimeShapeChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ModernizeChecks.TModernizeChecker.Check (DRagLint.Diagnostics.ModernizeChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ModernizeChecks.TModernizeChecker.Check.CheckFor (DRagLint.Diagnostics.ModernizeChecks.pas), [drag-lint]DRagLint.Diagnostics.NamingChecks.ConfusableFindings (DRagLint.Diagnostics.NamingChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.NamingChecks.TNamingChecker.Check (DRagLint.Diagnostics.NamingChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.NamingChecks.TNamingChecker.Check.EmitAt (DRagLint.Diagnostics.NamingChecks.pas), [drag-lint]DRagLint.Diagnostics.NamingChecks.TNamingChecker.Check.NoteDecl (DRagLint.Diagnostics.NamingChecks.pas), [drag-lint]DRagLint.Diagnostics.NamingChecks.TNamingChecker.Check.Visit (DRagLint.Diagnostics.NamingChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.OncePerCause.ForReading (DRagLint.Diagnostics.OncePerCause.pas) ?, [drag-lint]DRagLint.Diagnostics.OncePerCause.OncePerCause (DRagLint.Diagnostics.OncePerCause.pas) ?, [drag-lint]DRagLint.Diagnostics.OwnershipChecks.FixBeginEndPair (DRagLint.Diagnostics.OwnershipChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.OwnershipChecks.FixFieldDestructor (DRagLint.Diagnostics.OwnershipChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.OwnershipChecks.FixMismatchedAlloc (DRagLint.Diagnostics.OwnershipChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.OwnershipChecks.TOwnershipChecker.Check (DRagLint.Diagnostics.OwnershipChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.OwnershipChecks.TOwnershipScan.Create (DRagLint.Diagnostics.OwnershipChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.OwnershipChecks.TOwnershipScan.Emit (DRagLint.Diagnostics.OwnershipChecks.pas), [drag-lint]DRagLint.Diagnostics.OwnershipChecks.TOwnershipScan.Run (DRagLint.Diagnostics.OwnershipChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ParityExtChecks.FixEmptyThen (DRagLint.Diagnostics.ParityExtChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ParityExtChecks.FixIdenticalBlockBranches (DRagLint.Diagnostics.ParityExtChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ParityExtChecks.FixIdenticalBranches (DRagLint.Diagnostics.ParityExtChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ParityExtChecks.ReplaceEdit (DRagLint.Diagnostics.ParityExtChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.ParityExtChecks.TParityExtChecker.Check (DRagLint.Diagnostics.ParityExtChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ParityExtChecks.TParityRun.Create (DRagLint.Diagnostics.ParityExtChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.ParityExtChecks.TParityRun.Emit (DRagLint.Diagnostics.ParityExtChecks.pas), [drag-lint]DRagLint.Diagnostics.ParityExtChecks.TParityRun.Findings (DRagLint.Diagnostics.ParityExtChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.PpChecks.TPpChecker.Check (DRagLint.Diagnostics.PpChecks.pas), [drag-lint]DRagLint.Diagnostics.SizeChecks.TSizeChecker.Check (DRagLint.Diagnostics.SizeChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.SizeChecks.TSizeChecker.Check.EmitAt (DRagLint.Diagnostics.SizeChecks.pas), [drag-lint]DRagLint.Doc.ExampleCheck.MakeFinding (DRagLint.Doc.ExampleCheck.pas), [drag-lint]DRagLint.Fix.Decl.DcClassPrefixEdit (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.DcLocateBody (DRagLint.Fix.Decl.pas) ?,
  /// [drag-lint]DRagLint.Fix.Decl.DcNewEdit (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.DcRemoveInline (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.FixDestructorWithoutOverride (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.FixInheritedBare (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.FixInlineOnLargeRoutine (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.FixMethodCouldBeStatic (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.FixMissingConstParam (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.FixMissingInheritedCtor (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.FixMissingInheritedDtor (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.Decl.FixPublicField (DRagLint.Fix.Decl.pas) ?, [drag-lint]DRagLint.Fix.DeclParity.FixNeedlessExit (DRagLint.Fix.DeclParity.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixCaseSameBranches (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixDeprecatedRtl (DRagLint.Fix.Expr.pas) ?,
  /// [drag-lint]DRagLint.Fix.Expr.FixDoubleDictionary (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixEmptyFinally (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixEnumBareRead (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixFireDacMismatch (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixFloatEqualityFile (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixFormatNotFormatted (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixFreeAndNilInterface (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixGetTickCount (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixIfThenBothBranches (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixIfThenToIfExpr (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixLengthZero (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixLocaleConversion (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixMixedCaseHex (DRagLint.Fix.Expr.pas) ?,
  /// [drag-lint]DRagLint.Fix.Expr.FixNonminimalBool (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixSharedMarkerLegacy (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixUnreadableLiteral (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixUnsafeTypecast (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixUselessFormat (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FixWin64Cast (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.FloatEqualityEdit (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.IfExprArmsCompile (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.IsArrayOperand (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.LineOf (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.OperandSafety (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.SpanText (DRagLint.Fix.Expr.pas) ?, [drag-lint]DRagLint.Fix.Expr.TTickGroup.Create (DRagLint.Fix.Expr.pas) ?,
  /// [drag-lint]DRagLint.Fix.Hygiene.DropTrailingComment (DRagLint.Fix.Hygiene.pas) ?, [drag-lint]DRagLint.Fix.Hygiene.FixCommentedOutCode (DRagLint.Fix.Hygiene.pas) ?, [drag-lint]DRagLint.Fix.Hygiene.FixDocParamNotInSignature (DRagLint.Fix.Hygiene.pas) ?, [drag-lint]DRagLint.Fix.Hygiene.FixLineTooLong (DRagLint.Fix.Hygiene.pas) ?, [drag-lint]DRagLint.Fix.Hygiene.FixMisleadingIndentation (DRagLint.Fix.Hygiene.pas) ?, [drag-lint]DRagLint.Fix.Hygiene.FixMultipleStatementsPerLine (DRagLint.Fix.Hygiene.pas) ?, [drag-lint]DRagLint.Fix.Hygiene.FixPlaceholderHash (DRagLint.Fix.Hygiene.pas) ?, [drag-lint]DRagLint.Fix.Hygiene.FixUnusedMarker (DRagLint.Fix.Hygiene.pas) ?, [drag-lint]DRagLint.Fix.Hygiene.NewEdit (DRagLint.Fix.Hygiene.pas) ?, [drag-lint]DRagLint.Fix.ProjectWide.FixPasswordEdit (DRagLint.Fix.ProjectWide.pas) ?, [drag-lint]DRagLint.Fix.ProjectWide.FixUsesMovable (DRagLint.Fix.ProjectWide.pas) ?,
  /// [drag-lint]DRagLint.Fix.ProjectWide.FixUsesMovable.Moves (DRagLint.Fix.ProjectWide.pas) ?, [drag-lint]DRagLint.Fix.ProjectWide.FixVirtualDirective (DRagLint.Fix.ProjectWide.pas) ?, [drag-lint]DRagLint.Fix.ProjectWide.RemoveUsesEntry (DRagLint.Fix.ProjectWide.pas) ?, [drag-lint]DRagLint.Fix.ProjectWide.WithCharColumns (DRagLint.Fix.ProjectWide.pas) ?, [drag-lint]DRagLint.Fix.Shape.FixConstructorCallOnInstance (DRagLint.Fix.Shape.pas) ?, [drag-lint]DRagLint.Fix.Shape.FixInterfaceWithoutGuid (DRagLint.Fix.Shape.pas) ?, [drag-lint]DRagLint.Fix.Stmt.DeadAssignment (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixBareExcept (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixCaseFewBranches (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixCodeAfterExit (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixCreateInsideTry (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixCriticalSection (DRagLint.Fix.Stmt.pas) ?,
  /// [drag-lint]DRagLint.Fix.Stmt.FixDatasetOpen (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixDuplicateHandler (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixElseAfterExit (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixExceptionNotRaised (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixFieldByNameInLoop (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixIdenticalAssignmentBranches (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixIdentifierCase (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixIndexLoopToForIn (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixIsAlwaysTrue (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixOverwriteBeforeRead (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixRedundantContinueExit (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixRepeatedElseIf (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixSwapWithoutTemp (DRagLint.Fix.Stmt.pas) ?,
  /// [drag-lint]DRagLint.Fix.Stmt.FixUnprotectedFree (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixUnusedGlobal (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.FixWriteOnlyLocals (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Stmt.UnusedLocalAt (DRagLint.Fix.Stmt.pas), [drag-lint]DRagLint.Fix.Stmt.WriteOnlyEdits (DRagLint.Fix.Stmt.pas) ?, [drag-lint]DRagLint.Fix.Store.FixClassNameCompare (DRagLint.Fix.Store.pas) ?, [drag-lint]DRagLint.Fix.Store.FixDiscardedEffectFree (DRagLint.Fix.Store.pas) ?, [drag-lint]DRagLint.Fix.Store.FixDocOrphanBlock (DRagLint.Fix.Store.pas) ?, [drag-lint]DRagLint.Fix.Store.FixEmptyProcedureBody (DRagLint.Fix.Store.pas) ?, [drag-lint]DRagLint.Fix.Store.FixUnusedPrivateMember (DRagLint.Fix.Store.pas) ?, [drag-lint]DRagLint.Fix.Store.FixUnusedPublicSymbol (DRagLint.Fix.Store.pas) ?, [drag-lint]DRagLint.Fix.Store.FixUnusedUnits (DRagLint.Fix.Store.pas) ?, [drag-lint]DRagLint.Fix.Store.FixUnusedUnits.Stays (DRagLint.Fix.Store.pas) ?,
  /// [drag-lint]DRagLint.Fix.Templates.BuildSidecarFixEdits (DRagLint.Fix.Templates.pas) ?, [drag-lint]DRagLint.Fix.Templates.FixCollapsibleIf (DRagLint.Fix.Templates.pas) ?, [drag-lint]DRagLint.Fix.Templates.SpanText (DRagLint.Fix.Templates.pas) ?, [drag-lint]DRagLint.Fix.V151.Legacy.FixLocalShadowsField (DRagLint.Fix.V151.Legacy.pas) ?, [drag-lint]DRagLint.Fix.V151.Legacy.FixWith (DRagLint.Fix.V151.Legacy.pas) ?, [drag-lint]DRagLint.Fix.V151.Legacy.WithLineOf (DRagLint.Fix.V151.Legacy.pas) ?, [drag-lint]DRagLint.Fix.V151.TYP.FixDtorNilSafe (DRagLint.Fix.V151.TYP.pas) ?, [drag-lint]DRagLint.Fix.V151.TYP.FixFreeWithoutNil (DRagLint.Fix.V151.TYP.pas) ?, [drag-lint]DRagLint.Fix.V152.PTW.FixParamTooWide (DRagLint.Fix.V152.PTW.pas) ?, [drag-lint]DRagLint.Fix.V152.XCONST.FixExtractConst (DRagLint.Fix.V152.XCONST.pas) ?, [drag-lint]DRagLint.Fix.V165.RCA.FixLoopVarTooNarrow (DRagLint.Fix.V165.RCA.pas) ?, [drag-lint]DRagLint.Fix.V165.RCD.FixSetFocusInFormCreate (DRagLint.Fix.V165.RCD.pas) ?,
  /// [drag-lint]DRagLint.Fix.V166.AFA.FixInheritedWithoutAncestor (DRagLint.Fix.V166.AFA.pas) ?, [drag-lint]DRagLint.Fix.V166.AFA.FixMissingBeginEnd (DRagLint.Fix.V166.AFA.pas) ?, [drag-lint]DRagLint.Fix.V166.AFA.FixRedundantBeginEnd (DRagLint.Fix.V166.AFA.pas) ?, [drag-lint]DRagLint.Fix.V166.AFA.FixRedundantFieldInit (DRagLint.Fix.V166.AFA.pas) ?, [drag-lint]DRagLint.Fix.V166.AFA.NewEdit (DRagLint.Fix.V166.AFA.pas) ?, [drag-lint]DRagLint.Fix.V166.AFB.DeleteEdit (DRagLint.Fix.V166.AFB.pas) ?, [drag-lint]DRagLint.Fix.V166.AFB.FixLoopOffByOne (DRagLint.Fix.V166.AFB.pas) ?, [drag-lint]DRagLint.Fix.V166.AFB.FixMissingBeginUpdate (DRagLint.Fix.V166.AFB.pas) ?, [drag-lint]DRagLint.Fix.V166.AFB.FixMissingInherited (DRagLint.Fix.V166.AFB.pas) ?, [drag-lint]DRagLint.Fix.V166.AFB.FixPosArgumentsSwapped (DRagLint.Fix.V166.AFB.pas) ?, [drag-lint]DRagLint.Fix.V166.AFB.FixStreamPosition (DRagLint.Fix.V166.AFB.pas) ?, [drag-lint]DRagLint.Fix.V166.AFB.FixTrivialAccessor (DRagLint.Fix.V166.AFB.pas) ?,
  /// [drag-lint]DRagLint.Fix.V166.AFB.FixUnneededForward (DRagLint.Fix.V166.AFB.pas) ?, [drag-lint]DRagLint.Fix.V166.AFB.NewEdit (DRagLint.Fix.V166.AFB.pas) ?, [drag-lint]DRagLint.Fix.V166.AFB.ReplaceSpanEdit (DRagLint.Fix.V166.AFB.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF1.FixExplicitTObject (DRagLint.Fix.V167.RCF1.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF1.FixFreeThenNil (DRagLint.Fix.V167.RCF1.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF1.FixPascalStyleResult (DRagLint.Fix.V167.RCF1.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF1.NewEdit (DRagLint.Fix.V167.RCF1.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF1.ReceiverIsVariable (DRagLint.Fix.V167.RCF1.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF2.FixSemicolon (DRagLint.Fix.V167.RCF2.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF2.FixTabs (DRagLint.Fix.V167.RCF2.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF2.FixTrailing (DRagLint.Fix.V167.RCF2.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF2.LineEdit (DRagLint.Fix.V167.RCF2.pas) ?,
  /// [drag-lint]DRagLint.Fix.V167.RCF3.DeleteLine (DRagLint.Fix.V167.RCF3.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF3.FixConsecutiveSection (DRagLint.Fix.V167.RCF3.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF3.FixEmptySection (DRagLint.Fix.V167.RCF3.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF3.FixLegacyInitialization (DRagLint.Fix.V167.RCF3.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF3.FixUsesNotAlphabetical (DRagLint.Fix.V167.RCF3.pas) ?, [drag-lint]DRagLint.Fix.V167.RCF3.NewEdit (DRagLint.Fix.V167.RCF3.pas) ?, [drag-lint]DRagLint.Fix.V168.SCA.FixParamNameMismatch (DRagLint.Fix.V168.SCA.pas) ?, [drag-lint]DRagLint.Fix.V210.Modern.FixRule (DRagLint.Fix.V210.Modern.pas) ?, [drag-lint]DRagLint.Fix.V210.Modern.HitAt (DRagLint.Fix.V210.Modern.pas) ?, [drag-lint]DRagLint.Fix.V210.Modern.RegisterRule (DRagLint.Fix.V210.Modern.pas) ?, [drag-lint]DRagLint.Fix.V312.Style.FixDefaultProperty (DRagLint.Fix.V312.Style.pas) ?,
  /// [drag-lint]DRagLint.Fix.V312.Style.FixNegatedConditions (DRagLint.Fix.V312.Style.pas) ?, [drag-lint]DRagLint.Lint.AncestorNotInProject.CollectAncestorNotInProject (DRagLint.Lint.AncestorNotInProject.pas), [drag-lint]DRagLint.Lint.Autofix.BuildAutofixEdits (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.BuildAutofixEdits.AddReplaceEdit (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.BuildAutofixEdits.ColumnsHold (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.BuildAutofixEdits.NamesGo (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.BuildBufferFixEdits (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.DeleteStatement (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.FixOwnerKey (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.HasFixRefusal (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.NameOfFinding (DRagLint.Lint.Autofix.pas) ?,
  /// [drag-lint]DRagLint.Lint.Autofix.NoteFixRefused (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.OtherBuildNeeds (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.RefuseFix (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.TakesNameAway (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Autofix.WaitsForNextPass (DRagLint.Lint.Autofix.pas) ?, [drag-lint]DRagLint.Lint.Baseline.TBaseline.Filter (DRagLint.Lint.Baseline.pas) ?, [drag-lint]DRagLint.Lint.Baseline.TBaseline.Fingerprint (DRagLint.Lint.Baseline.pas) ?, [drag-lint]DRagLint.Lint.Baseline.TBaseline.FingerprintsOf (DRagLint.Lint.Baseline.pas) ?, [drag-lint]DRagLint.Lint.Baseline.TBaseline.FingerprintsWith (DRagLint.Lint.Baseline.pas) ?, [drag-lint]DRagLint.Lint.Baseline.TBaseline.KeptIndexes/3 (DRagLint.Lint.Baseline.pas) ?, [drag-lint]DRagLint.Lint.Baseline.TBaseline.KeptIndexes/5 (DRagLint.Lint.Baseline.pas) ?,
  /// [drag-lint]DRagLint.Lint.Baseline.TBaseline.LineTextsOf (DRagLint.Lint.Baseline.pas) ?, [drag-lint]DRagLint.Lint.Baseline.TBaseline.PortableFingerprintsOf (DRagLint.Lint.Baseline.pas) ?, [drag-lint]DRagLint.Lint.Baseline.TBaseline.PortableWith (DRagLint.Lint.Baseline.pas) ?, [drag-lint]DRagLint.Lint.Baseline.TBaseline.Write (DRagLint.Lint.Baseline.pas) ?, [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run (DRagLint.Lint.ClassMetrics.pas) ?, [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run.ComputeFeatureEnvy (DRagLint.Lint.ClassMetrics.pas), [drag-lint]DRagLint.Lint.ClassMetrics.TClassMetrics.Run.Emit (DRagLint.Lint.ClassMetrics.pas), [drag-lint]DRagLint.Lint.CommentBlock.IsParkedCodeBlock (DRagLint.Lint.CommentBlock.pas) ?, [drag-lint]DRagLint.Lint.CommentBlock.WhyBlockIsKept (DRagLint.Lint.CommentBlock.pas) ?, [drag-lint]DRagLint.Lint.DataClump.CollectDataClump (DRagLint.Lint.DataClump.pas),
  /// [drag-lint]DRagLint.Lint.DataModuleFormGlobal.CollectDataModuleFormGlobal (DRagLint.Lint.DataModuleFormGlobal.pas) ?, [drag-lint]DRagLint.Lint.DataModuleFormGlobal.CollectDataModuleFormGlobal.ScanModule (DRagLint.Lint.DataModuleFormGlobal.pas), [drag-lint]DRagLint.Lint.DfmLoad.CollectDfmClassNotComponent (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.CollectDfmInvalidPropertyValue (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.CollectDfmPropertyNotDeclared (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.DfmLoad.DfmFinding (DRagLint.Lint.DfmLoad.pas), [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.DocDriftPart (DRagLint.Lint.DocRules.pas), [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.FixEditsForDocDrift (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.FixEditsForMissingDoc (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.RunDocDrift (DRagLint.Lint.DocRules.pas),
  /// [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.RunMissingDoc (DRagLint.Lint.DocRules.pas), [drag-lint]DRagLint.Lint.EffectRules.CollectEffectFreeInLoopInvariant (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.CollectPropertyGetterWithEffect (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.CollectSideEffectInShortCircuit (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.CollectUiAccessInThreadTransitive (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EnumOrdinalPersisted.CollectEnumOrdinalPersisted (DRagLint.Lint.EnumOrdinalPersisted.pas) ?, [drag-lint]DRagLint.Lint.EnumOrdinalPersisted.CollectEnumOrdinalPersisted.Report (DRagLint.Lint.EnumOrdinalPersisted.pas), [drag-lint]DRagLint.Lint.FixPlace.ArgumentStaysUnchanged (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.CallCannotRaise (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.CreateMayMove (DRagLint.Lint.FixPlace.pas) ?,
  /// [drag-lint]DRagLint.Lint.FixPlace.ForInReadsTheSame (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.FreeIsAlwaysReached (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.HandlerCatchesTheSame (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.NobodySeesTheGap (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.ObjectIsNeverNeeded (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.PairCannotBreak (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.StatementsFrom (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.WhyNotProved (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlace.WhyPossible (DRagLint.Lint.FixPlace.pas) ?, [drag-lint]DRagLint.Lint.FixPlaceNotes.TNotWritten.Add (DRagLint.Lint.FixPlaceNotes.pas) ?, [drag-lint]DRagLint.Lint.FixPlaceNotes.TNotWritten.Count (DRagLint.Lint.FixPlaceNotes.pas) ?,
  /// [drag-lint]DRagLint.Lint.FixProof.ArmsKeepValue (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.CallPartsRunNoCode (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.CollapsedIfStopsEarly (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.ConditionIsTheValue (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.DeadStoresCannotRaise (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.FreeTestsNil (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.Keeps (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.NilTestIsAssigned (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.NodeOfFinding (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.NoVariantCompared (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.RangeIsPlainWhole (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.ResultMayDiffer (DRagLint.Lint.FixProof.pas) ?,
  /// [drag-lint]DRagLint.Lint.FixProof.SelfAssignmentIsPlain (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.SpanNode (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.TryGetValueKeepsMeaning (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixProof.WhyResultMayDiffer (DRagLint.Lint.FixProof.pas) ?, [drag-lint]DRagLint.Lint.FixTier.FixTierKey (DRagLint.Lint.FixTier.pas) ?, [drag-lint]DRagLint.Lint.FixTier.IfThenGuardNote (DRagLint.Lint.FixTier.pas) ?, [drag-lint]DRagLint.Lint.FixTier.OrderByFixPrecedence (DRagLint.Lint.FixTier.pas) ?, [drag-lint]DRagLint.Lint.FixTier.ReasonForUnfixed (DRagLint.Lint.FixTier.pas) ?, [drag-lint]DRagLint.Lint.FixTier.TFixNets.IsAttributed (DRagLint.Lint.FixTier.pas) ?, [drag-lint]DRagLint.Lint.FixTier.TFixNets.NameAt (DRagLint.Lint.FixTier.pas) ?, [drag-lint]DRagLint.Lint.FixTier.TFixNets.PreReason (DRagLint.Lint.FixTier.pas) ?, [drag-lint]DRagLint.Lint.FixTier.UnexplainedLines (DRagLint.Lint.FixTier.pas) ?,
  /// [drag-lint]DRagLint.Lint.FixUsesOrder.MayGoToo (DRagLint.Lint.FixUsesOrder.pas) ?, [drag-lint]DRagLint.Lint.FixUsesOrder.SetFixUsesOrderRun (DRagLint.Lint.FixUsesOrder.pas) ?, [drag-lint]DRagLint.Lint.FixUsesOrder.WhyInitOrderMayChange (DRagLint.Lint.FixUsesOrder.pas) ?, [drag-lint]DRagLint.Lint.FormatSettingsWrites.CollectFormatSettingsNonAssignWrites (DRagLint.Lint.FormatSettingsWrites.pas), [drag-lint]DRagLint.Lint.HouseStyle.THouseStyleFilter.Drops (DRagLint.Lint.HouseStyle.pas) ?, [drag-lint]DRagLint.Lint.IfdefUndefined.TIfdefUndefinedCheck.CheckFiles (DRagLint.Lint.IfdefUndefined.pas), [drag-lint]DRagLint.Lint.IncludeCycleRules.CollectCycleEdgeInInclude (DRagLint.Lint.IncludeCycleRules.pas) ?, [drag-lint]DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.Create (DRagLint.Lint.IncludeCycleRules.pas) ?, [drag-lint]DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.Emit (DRagLint.Lint.IncludeCycleRules.pas),
  /// [drag-lint]DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.Run (DRagLint.Lint.IncludeCycleRules.pas) ?, [drag-lint]DRagLint.Lint.IndexRule.TIndexRuleRun.Answer (DRagLint.Lint.IndexRule.pas) ?, [drag-lint]DRagLint.Lint.IndexRule.TIndexRuleRun.Create (DRagLint.Lint.IndexRule.pas) ?, [drag-lint]DRagLint.Lint.IndexRule.TIndexRuleRun.Findings (DRagLint.Lint.IndexRule.pas) ?, [drag-lint]DRagLint.Lint.IndexRuleRun.TIndexRuleRunner.Query (DRagLint.Lint.IndexRuleRun.pas), [drag-lint]DRagLint.Lint.InitSections.CollectFinalizationAfterDependency (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.CollectGlobalNeverFreed (DRagLint.Lint.InitSections.pas), [drag-lint]DRagLint.Lint.InitSections.CollectHeavyInitialization (DRagLint.Lint.InitSections.pas), [drag-lint]DRagLint.Lint.InitSections.CollectInitOrderHazard (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.RunOrderWalk (DRagLint.Lint.InitSections.pas) ?,
  /// [drag-lint]DRagLint.Lint.InitSections.TOrderWalk.AddFinding (DRagLint.Lint.InitSections.pas), [drag-lint]DRagLint.Lint.InitSections.TOrderWalk.Create (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TOrderWalk.Run (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.Linter.CheckDfmCredentials (DRagLint.Lint.Linter.pas) ?, [drag-lint]DRagLint.Lint.Linter.CheckDfmCredentials.Report (DRagLint.Lint.Linter.pas), [drag-lint]DRagLint.Lint.Linter.CollectDfmParseErrors (DRagLint.Lint.Linter.pas) ?, [drag-lint]DRagLint.Lint.Linter.CollectDfmParseErrors.Visit (DRagLint.Lint.Linter.pas), [drag-lint]DRagLint.Lint.Linter.DfmCredentialFindings (DRagLint.Lint.Linter.pas) ?, [drag-lint]DRagLint.Lint.Linter.EmitFieldByNameLoopFinding (DRagLint.Lint.Linter.pas), [drag-lint]DRagLint.Lint.Linter.TLinter.CheckFileImpl (DRagLint.Lint.Linter.pas), [drag-lint]DRagLint.Lint.Linter.TLinter.EnrichExceptionFindings (DRagLint.Lint.Linter.pas) ?,
  /// [drag-lint]DRagLint.Lint.Linter.TLinter.LintFile (DRagLint.Lint.Linter.pas) ?, [drag-lint]DRagLint.Lint.Linter.TLinter.LintFolder (DRagLint.Lint.Linter.pas) ?, [drag-lint]DRagLint.Lint.Linter.WalkForFieldByNameInLoop (DRagLint.Lint.Linter.pas) ?, [drag-lint]DRagLint.Lint.LookupSourceFiltered.CollectForm (DRagLint.Lint.LookupSourceFiltered.pas) ?, [drag-lint]DRagLint.Lint.LookupSourceFiltered.CollectLookupSourceFiltered (DRagLint.Lint.LookupSourceFiltered.pas) ?, [drag-lint]DRagLint.Lint.LookupSourceFiltered.FindingOf (DRagLint.Lint.LookupSourceFiltered.pas), [drag-lint]DRagLint.Lint.MissingUses.FixMissingUses (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]DRagLint.Lint.MissingUses.TMissingUsesChecker.Analyze.BuildFinding (DRagLint.Lint.MissingUses.pas), [drag-lint]DRagLint.Lint.MissingUses.TMissingUsesChecker.Check (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]DRagLint.Lint.OpaqueToAnalysis.CollectOpaqueToAnalysis (DRagLint.Lint.OpaqueToAnalysis.pas),
  /// [drag-lint]DRagLint.Lint.ParamTooWide.CollectParamTooWide (DRagLint.Lint.ParamTooWide.pas), [drag-lint]DRagLint.Lint.PlatformDivergent.MakeFinding (DRagLint.Lint.PlatformDivergent.pas), [drag-lint]DRagLint.Lint.PlatformDivergent.TPlatformDivergentCheck.CheckFiles (DRagLint.Lint.PlatformDivergent.pas) ?, [drag-lint]DRagLint.Lint.ProjectChecks.TProjectChecks.CheckNonUsesLinks (DRagLint.Lint.ProjectChecks.pas) ?, [drag-lint]DRagLint.Lint.ProjectChecks.TProjectChecks.CheckNonUsesLinks.Report (DRagLint.Lint.ProjectChecks.pas), [drag-lint]DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUnitsInDpr (DRagLint.Lint.ProjectChecks.pas), [drag-lint]DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUsedUnitResolvable (DRagLint.Lint.ProjectChecks.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectAssertWithSideEffect (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectCircularUses (DRagLint.Lint.ProjectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.ProjectRules.CollectCircularUsesDetailed.StrongConnect (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectCycleEdgeInIncludeRule (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectCycleParticipants (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectDependentProjectNotRecompiled (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectDfmEventHandlerMissing (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectDfmPasswordEditUnmasked (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectDiscardedEffectFreeResult (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls.CollectLibraryMasking (DRagLint.Lint.ProjectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls.CollectLibraryMasking.ReportName (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectDuplicateUnits (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectEnumHelperSeparateUnits (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectGlobalOnlyUsesEdges (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectQueryNameWithEffect (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectRepeatedTypeSwitch (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectUsesGlobalCensus (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectUsesMovableToImplementation (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectVirtualNeverOverridden (DRagLint.Lint.ProjectRules.pas),
  /// [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.CheckLayering (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.CollectWholeGraphRule (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.Add (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.WholeGraph (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.QueryRules.TQueryBatch.Run (DRagLint.Lint.QueryRules.pas) ?, [drag-lint]DRagLint.Lint.QueryRules.TQueryRule.AttachFix (DRagLint.Lint.QueryRules.pas) ?, [drag-lint]DRagLint.Lint.QueryRules.TQueryRule.Run (DRagLint.Lint.QueryRules.pas), [drag-lint]DRagLint.Lint.QueryRules.TQueryRule.TakeMatch (DRagLint.Lint.QueryRules.pas), [drag-lint]DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned (DRagLint.Lint.ReadNeverAssigned.pas) ?,
  /// [drag-lint]DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.Report (DRagLint.Lint.ReadNeverAssigned.pas), [drag-lint]DRagLint.Lint.RefTypeRules.CollectRefTypeRules (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.Create (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.Emit (DRagLint.Lint.RefTypeRules.pas), [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.EmitThreadFinding (DRagLint.Lint.RefTypeRules.pas), [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.Findings (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.RepairTime.RepairTimeSummaryLine (DRagLint.Lint.RepairTime.pas) ?, [drag-lint]DRagLint.Lint.RepairTime.TotalRepairMinutes (DRagLint.Lint.RepairTime.pas) ?, [drag-lint]DRagLint.Lint.RttiRules.CollectRttiUnavailable (DRagLint.Lint.RttiRules.pas) ?, [drag-lint]DRagLint.Lint.RttiRules.TRttiScan.Add (DRagLint.Lint.RttiRules.pas),
  /// [drag-lint]DRagLint.Lint.RuleCache.FindingFromJson (DRagLint.Lint.RuleCache.pas), [drag-lint]DRagLint.Lint.RuleCache.FindingToJson (DRagLint.Lint.RuleCache.pas) ?, [drag-lint]DRagLint.Lint.RuleCache.TRuleCache.Save (DRagLint.Lint.RuleCache.pas) ?, [drag-lint]DRagLint.Lint.RuleCache.TRuleCacheEntry.FindingsFor (DRagLint.Lint.RuleCache.pas) ?, [drag-lint]DRagLint.Lint.RuleGuard.RuleSkipFindings (DRagLint.Lint.RuleGuard.pas), [drag-lint]DRagLint.Lint.RuleGuard.TRuleGuard.Call (DRagLint.Lint.RuleGuard.pas) ?, [drag-lint]DRagLint.Lint.ScanShard.GetFinding (DRagLint.Lint.ScanShard.pas), [drag-lint]DRagLint.Lint.ScanShard.PutFinding (DRagLint.Lint.ScanShard.pas) ?, [drag-lint]DRagLint.Lint.ScanShard.TShardWriter.PutRow (DRagLint.Lint.ScanShard.pas) ?, [drag-lint]DRagLint.Lint.SchemaRules.RunLocalNaming (DRagLint.Lint.SchemaRules.pas) ?, [drag-lint]DRagLint.Lint.SchemaRules.TSchemaScan.AddFinding (DRagLint.Lint.SchemaRules.pas),
  /// [drag-lint]DRagLint.Lint.SchemaRules.TSchemaScan.Create (DRagLint.Lint.SchemaRules.pas) ?, [drag-lint]DRagLint.Lint.SchemaRules.TSchemaScan.Run (DRagLint.Lint.SchemaRules.pas) ?, [drag-lint]DRagLint.Lint.SchemaRules.TSchemaScan.RunLocals (DRagLint.Lint.SchemaRules.pas) ?, [drag-lint]DRagLint.Lint.SpeculativeGenerality.CollectSpeculativeGenerality (DRagLint.Lint.SpeculativeGenerality.pas), [drag-lint]DRagLint.Lint.SpeculativeGenerality.DropHeirsInCompanions (DRagLint.Lint.SpeculativeGenerality.pas) ?, [drag-lint]DRagLint.Lint.SpeculativeGenerality.DropHeirsInCompanions.HasOtherHeir (DRagLint.Lint.SpeculativeGenerality.pas) ?, [drag-lint]DRagLint.Lint.Supersede.DropSupersededTwins (DRagLint.Lint.Supersede.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.MergeExcFindings (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintRules.Check/5 (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintRules.Check/6 (DRagLint.Lint.TaintRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.CredFindings (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.Findings (DRagLint.Lint.TaintRules.pas), [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.Run (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue (DRagLint.Lint.UnusedEnumValue.pas), [drag-lint]DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.Report (DRagLint.Lint.UnusedEnumValue.pas), [drag-lint]DRagLint.Lint.UnusedGlobal.CollectUnusedGlobal (DRagLint.Lint.UnusedGlobal.pas), [drag-lint]DRagLint.Lint.UnusedGlobal.CollectUnusedGlobal.Report (DRagLint.Lint.UnusedGlobal.pas), [drag-lint]DRagLint.Lint.UnusedGlobal.CollectUnusedGlobal.ReportConsts (DRagLint.Lint.UnusedGlobal.pas), [drag-lint]DRagLint.Lint.UsesCertainty.TUsesCertainty.AddUnused (DRagLint.Lint.UsesCertainty.pas) ?, [drag-lint]DRagLint.Lint.UsesCertainty.TUsesCertainty.ClassifyMovable (DRagLint.Lint.UsesCertainty.pas) ?,
  /// [drag-lint]DRagLint.Lint.UsesCertainty.TUsesCertainty.ClassifyUnused (DRagLint.Lint.UsesCertainty.pas) ?, [drag-lint]DRagLint.Lint.UsesCertainty.TUsesCertainty.KeyOf (DRagLint.Lint.UsesCertainty.pas) ?, [drag-lint]DRagLint.LSP.Completion.FixableFindingOf (DRagLint.LSP.Completion.pas), [drag-lint]DRagLint.LSP.Completion.MarkerReviews (DRagLint.LSP.Completion.pas) ?, [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas) ?, [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildFixActions (DRagLint.LSP.Completion.pas) ?, [drag-lint]DRagLint.LSP.Completion.VerifiedMarkerHash (DRagLint.LSP.Completion.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.BuildRemoveUnusedSourceAction (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.LSP.UsesOnSave.TUsesOnSave.DiagnosticOfFinding (DRagLint.LSP.UsesOnSave.pas) ?, [drag-lint]DRagLint.LSP.UsesOnSave.TUsesOnSave.FindingOfDiagnostic (DRagLint.LSP.UsesOnSave.pas),
  /// [drag-lint]DRagLint.LSP.UsesOnSave.TUsesOnSave.RemoveUnusedEntries (DRagLint.LSP.UsesOnSave.pas) ?, [drag-lint]DRagLint.LSP.UsesOnSave.TUsesOnSave.RemoveUnusedQuickfixes (DRagLint.LSP.UsesOnSave.pas) ?, [drag-lint]DRagLint.LSP.UsesOnSave.TUsesOnSave.UnusedFindingsFromLintJson (DRagLint.LSP.UsesOnSave.pas), [drag-lint]DRagLint.MCP.CliTools.RunLintTool (DRagLint.MCP.CliTools.pas), [drag-lint]DRagLint.MCP.Server.TMCPServer.FormatFindings (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.MCP.Server.TMCPServer.LintFindings (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.Output.ExitCode.ExitCodeFor (DRagLint.Output.ExitCode.pas) ?, [drag-lint]DRagLint.Output.Sarif.TSarifWriter.BuildResult (DRagLint.Output.Sarif.pas) ?, [drag-lint]DRagLint.Output.Sarif.TSarifWriter.ToJson/2 (DRagLint.Output.Sarif.pas) ?, [drag-lint]DRagLint.Output.Sarif.TSarifWriter.ToJson/4 (DRagLint.Output.Sarif.pas) ?, [drag-lint]DRagLint.Query.ScmFind.LiesIn (DRagLint.Query.ScmFind.pas) ?,
  /// [drag-lint]DRagLint.Query.ScmFind.SamePlace (DRagLint.Query.ScmFind.pas) ?, [drag-lint]DRagLint.Query.ScmFind.TScmRun.PlacesIn (DRagLint.Query.ScmFind.pas) ?, [drag-lint]DRagLint.Query.ScmFind.TScmRun.SearchFile (DRagLint.Query.ScmFind.pas) ?, [drag-lint]DRagLint.Refactor.LazyInit.PlanSection (DRagLint.Refactor.LazyInit.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.FindingKey (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.IdentifierAt (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.OpenOwners (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.PlanMultiProjectRename (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.UnplannedTarget (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]DRagLint.Refactor.NamingFix.BuildNamingFixEdits (DRagLint.Refactor.NamingFix.pas) ?,
  /// [drag-lint]DRagLint.Refactor.NamingFix.BuildNamingTargets (DRagLint.Refactor.NamingFix.pas) ?, [drag-lint]DRagLint.Refactor.NamingFix.BuildTargetEdits (DRagLint.Refactor.NamingFix.pas) ?, [drag-lint]DRagLint.Refactor.NamingFix.FreeCandidates (DRagLint.Refactor.NamingFix.pas) ?, [drag-lint]DRagLint.Refactor.NamingFix.NamingCandidates (DRagLint.Refactor.NamingFix.pas) ?, [drag-lint]DRagLint.Refactor.NamingFix.ResolveAccessor (DRagLint.Refactor.NamingFix.pas) ?, [drag-lint]DRagLint.Report.CodeLists.TCodeListReader.ReadVarParams (DRagLint.Report.CodeLists.pas) ?, [drag-lint]DRagLint.V151.Api.V151Narrow (DRagLint.V151.Api.pas) ?, [drag-lint]DRagLint.V151.APP.Support.MakeFinding (DRagLint.V151.APP.Support.pas), [drag-lint]DRagLint.V151.APP.Support.TAppChecks.AsmWithoutWin64Variant (DRagLint.V151.APP.Support.pas) ?, [drag-lint]DRagLint.V151.APP.Support.TAppChecks.ContractUnitDeclaresClass (DRagLint.V151.APP.Support.pas) ?,
  /// [drag-lint]DRagLint.V151.APP.Support.TAppChecks.DunitxTestWithoutAssert (DRagLint.V151.APP.Support.pas) ?, [drag-lint]DRagLint.V151.APP.Support.TAppChecks.TlsVerificationDisabled (DRagLint.V151.APP.Support.pas) ?, [drag-lint]DRagLint.V151.APP.Support.TAppChecks.UiCallInConsoleOrService (DRagLint.V151.APP.Support.pas) ?, [drag-lint]DRagLint.V151.APP.Support.TAppChecks.WeakCipher (DRagLint.V151.APP.Support.pas) ?, [drag-lint]DRagLint.V151.APP.Support.TAppChecks.WritelnInGuiApp (DRagLint.V151.APP.Support.pas) ?, [drag-lint]DRagLint.V151.APP.TV151APPRules.CheckDfm (DRagLint.V151.APP.pas) ?, [drag-lint]DRagLint.V151.APP.TV151APPRules.CheckFile (DRagLint.V151.APP.pas) ?, [drag-lint]DRagLint.V151.APP.TV151APPRules.CheckProject (DRagLint.V151.APP.pas) ?, [drag-lint]DRagLint.V151.APP.TV151APPRules.CheckRawBytes (DRagLint.V151.APP.pas) ?, [drag-lint]DRagLint.V151.CMP.Support.CmpFinding (DRagLint.V151.CMP.Support.pas), [drag-lint]DRagLint.V151.CMP.TCmpRun.Create (DRagLint.V151.CMP.pas) ?,
  /// [drag-lint]DRagLint.V151.CMP.TCmpRun.Emit (DRagLint.V151.CMP.pas) ?, [drag-lint]DRagLint.V151.CMP.TCmpRun.Run (DRagLint.V151.CMP.pas) ?, [drag-lint]DRagLint.V151.CMP.TV151CMPRules.CheckDfm (DRagLint.V151.CMP.pas) ?, [drag-lint]DRagLint.V151.CMP.TV151CMPRules.CheckFile (DRagLint.V151.CMP.pas) ?, [drag-lint]DRagLint.V151.CMP.TV151CMPRules.CheckProject (DRagLint.V151.CMP.pas) ?, [drag-lint]DRagLint.V151.CMP.TV151CMPRules.CheckRawBytes (DRagLint.V151.CMP.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckAccessBeforeCreate (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckAutocreateAndManual (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckDfmReferenceUnits (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckFieldsWithoutObject (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckFieldTypes (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckFmxResource (DRagLint.V151.DFMA.pas) ?,
  /// [drag-lint]DRagLint.V151.DFMA.CheckForeignFormAccess (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckHandlerWithoutInherited (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckObjectsWithoutField (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckResourceMissing (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.CheckSelfFree (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.Support.MakeFinding (DRagLint.V151.DFMA.Support.pas), [drag-lint]DRagLint.V151.DFMA.TV151DFMARules.CheckDfm (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.TV151DFMARules.CheckFile (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.TV151DFMARules.CheckProject (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMA.TV151DFMARules.CheckRawBytes (DRagLint.V151.DFMA.pas) ?, [drag-lint]DRagLint.V151.DFMB.Support.NewFinding (DRagLint.V151.DFMB.Support.pas),
  /// [drag-lint]DRagLint.V151.DFMB.Support.TDfmBChecker.Run (DRagLint.V151.DFMB.Support.pas) ?, [drag-lint]DRagLint.V151.DFMB.TV151DFMBRules.CheckDfm (DRagLint.V151.DFMB.pas) ?, [drag-lint]DRagLint.V151.DFMB.TV151DFMBRules.CheckFile (DRagLint.V151.DFMB.pas) ?, [drag-lint]DRagLint.V151.DFMB.TV151DFMBRules.CheckProject (DRagLint.V151.DFMB.pas) ?, [drag-lint]DRagLint.V151.DFMB.TV151DFMBRules.CheckRawBytes (DRagLint.V151.DFMB.pas) ?, [drag-lint]DRagLint.V151.Dispatch.Budgeted (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.Dispatch.CloseBudget (DRagLint.V151.Dispatch.pas), [drag-lint]DRagLint.V151.Dispatch.NoBytesCheck (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.Dispatch.NoFileCheck (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.Dispatch.NoProjectCheck (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.Dispatch.RetryLane (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.Dispatch.TV151Dispatch.CheckDfm (DRagLint.V151.Dispatch.pas) ?,
  /// [drag-lint]DRagLint.V151.Dispatch.TV151Dispatch.CheckFile (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.Dispatch.TV151Dispatch.CheckProject (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.Dispatch.TV151Dispatch.CheckRawBytes (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.Dispatch.TV151Dispatch.RuleByRule (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.V151.DS.Support.DsCheckFile (DRagLint.V151.DS.Support.pas) ?, [drag-lint]DRagLint.V151.DS.Support.TDsAnalysis.Create (DRagLint.V151.DS.Support.pas) ?, [drag-lint]DRagLint.V151.DS.Support.TDsAnalysis.Emit (DRagLint.V151.DS.Support.pas), [drag-lint]DRagLint.V151.DS.Support.TDsAnalysis.Run (DRagLint.V151.DS.Support.pas) ?, [drag-lint]DRagLint.V151.DS.TV151DSRules.CheckDfm (DRagLint.V151.DS.pas) ?, [drag-lint]DRagLint.V151.DS.TV151DSRules.CheckFile (DRagLint.V151.DS.pas) ?, [drag-lint]DRagLint.V151.DS.TV151DSRules.CheckProject (DRagLint.V151.DS.pas) ?,
  /// [drag-lint]DRagLint.V151.DS.TV151DSRules.CheckRawBytes (DRagLint.V151.DS.pas) ?, [drag-lint]DRagLint.V151.EXC.Support.TExcRun.CheckMissingLife (DRagLint.V151.EXC.Support.pas) ?, [drag-lint]DRagLint.V151.EXC.Support.TExcRun.Create (DRagLint.V151.EXC.Support.pas) ?, [drag-lint]DRagLint.V151.EXC.Support.TExcRun.EmitAt (DRagLint.V151.EXC.Support.pas), [drag-lint]DRagLint.V151.EXC.Support.TExcRun.Run (DRagLint.V151.EXC.Support.pas) ?, [drag-lint]DRagLint.V151.EXC.TV151EXCRules.CheckDfm (DRagLint.V151.EXC.pas) ?, [drag-lint]DRagLint.V151.EXC.TV151EXCRules.CheckFile (DRagLint.V151.EXC.pas) ?, [drag-lint]DRagLint.V151.EXC.TV151EXCRules.CheckProject (DRagLint.V151.EXC.pas) ?, [drag-lint]DRagLint.V151.EXC.TV151EXCRules.CheckRawBytes (DRagLint.V151.EXC.pas) ?, [drag-lint]DRagLint.V151.MEM.Support.TMemRun.Create (DRagLint.V151.MEM.Support.pas) ?, [drag-lint]DRagLint.V151.MEM.Support.TMemRun.EmitAt (DRagLint.V151.MEM.Support.pas),
  /// [drag-lint]DRagLint.V151.MEM.Support.TMemRun.Run (DRagLint.V151.MEM.Support.pas) ?, [drag-lint]DRagLint.V151.MEM.TV151MEMRules.CheckDfm (DRagLint.V151.MEM.pas) ?, [drag-lint]DRagLint.V151.MEM.TV151MEMRules.CheckFile (DRagLint.V151.MEM.pas) ?, [drag-lint]DRagLint.V151.MEM.TV151MEMRules.CheckProject (DRagLint.V151.MEM.pas) ?, [drag-lint]DRagLint.V151.MEM.TV151MEMRules.CheckRawBytes (DRagLint.V151.MEM.pas) ?, [drag-lint]DRagLint.V151.OO.Support.OOCheckFile (DRagLint.V151.OO.Support.pas) ?, [drag-lint]DRagLint.V151.OO.Support.TOOScan.Add (DRagLint.V151.OO.Support.pas), [drag-lint]DRagLint.V151.OO.Support.TOOScan.Create (DRagLint.V151.OO.Support.pas) ?, [drag-lint]DRagLint.V151.OO.Support.TOOScan.Run (DRagLint.V151.OO.Support.pas) ?, [drag-lint]DRagLint.V151.OO.TV151OORules.CheckDfm (DRagLint.V151.OO.pas) ?, [drag-lint]DRagLint.V151.OO.TV151OORules.CheckFile (DRagLint.V151.OO.pas) ?, [drag-lint]DRagLint.V151.OO.TV151OORules.CheckProject (DRagLint.V151.OO.pas),
  /// [drag-lint]DRagLint.V151.OO.TV151OORules.CheckRawBytes (DRagLint.V151.OO.pas) ?, [drag-lint]DRagLint.V151.RTLCOLL.AddHits (DRagLint.V151.RTLCOLL.pas), [drag-lint]DRagLint.V151.RTLCOLL.CheckTicks (DRagLint.V151.RTLCOLL.pas) ?, [drag-lint]DRagLint.V151.RTLCOLL.TV151RTLCOLLRules.CheckDfm (DRagLint.V151.RTLCOLL.pas) ?, [drag-lint]DRagLint.V151.RTLCOLL.TV151RTLCOLLRules.CheckFile (DRagLint.V151.RTLCOLL.pas) ?, [drag-lint]DRagLint.V151.RTLCOLL.TV151RTLCOLLRules.CheckProject (DRagLint.V151.RTLCOLL.pas), [drag-lint]DRagLint.V151.RTLCOLL.TV151RTLCOLLRules.CheckRawBytes (DRagLint.V151.RTLCOLL.pas) ?, [drag-lint]DRagLint.V151.RTLSTR.TV151RTLSTRRules.CheckDfm (DRagLint.V151.RTLSTR.pas) ?, [drag-lint]DRagLint.V151.RTLSTR.TV151RTLSTRRules.CheckFile (DRagLint.V151.RTLSTR.pas) ?, [drag-lint]DRagLint.V151.RTLSTR.TV151RTLSTRRules.CheckProject (DRagLint.V151.RTLSTR.pas) ?, [drag-lint]DRagLint.V151.RTLSTR.TV151RTLSTRRules.CheckRawBytes (DRagLint.V151.RTLSTR.pas) ?,
  /// [drag-lint]DRagLint.V151.STY.TV151STYRules.CheckDfm (DRagLint.V151.STY.pas) ?, [drag-lint]DRagLint.V151.STY.TV151STYRules.CheckFile (DRagLint.V151.STY.pas), [drag-lint]DRagLint.V151.STY.TV151STYRules.CheckProject (DRagLint.V151.STY.pas) ?, [drag-lint]DRagLint.V151.STY.TV151STYRules.CheckRawBytes (DRagLint.V151.STY.pas) ?, [drag-lint]DRagLint.V151.THRA.Support.ThrCheckAnonymousNotStarted (DRagLint.V151.THRA.Support.pas) ?, [drag-lint]DRagLint.V151.THRA.Support.ThrCheckFreeAndNilOnFreeOnTerminate (DRagLint.V151.THRA.Support.pas) ?, [drag-lint]DRagLint.V151.THRA.Support.ThrCheckLoopWithoutTerminated (DRagLint.V151.THRA.Support.pas) ?, [drag-lint]DRagLint.V151.THRA.Support.ThrCheckQueueNilInPackage (DRagLint.V151.THRA.Support.pas) ?, [drag-lint]DRagLint.V151.THRA.Support.ThrCheckSynchronizeInDestructor (DRagLint.V151.THRA.Support.pas) ?, [drag-lint]DRagLint.V151.THRA.Support.ThrCheckThreadvarManaged (DRagLint.V151.THRA.Support.pas) ?,
  /// [drag-lint]DRagLint.V151.THRA.Support.ThrCheckUseAfterFreeOnTerminate (DRagLint.V151.THRA.Support.pas) ?, [drag-lint]DRagLint.V151.THRA.Support.ThrFinding (DRagLint.V151.THRA.Support.pas), [drag-lint]DRagLint.V151.THRA.TV151THRARules.CheckDfm (DRagLint.V151.THRA.pas) ?, [drag-lint]DRagLint.V151.THRA.TV151THRARules.CheckFile (DRagLint.V151.THRA.pas) ?, [drag-lint]DRagLint.V151.THRA.TV151THRARules.CheckProject (DRagLint.V151.THRA.pas) ?, [drag-lint]DRagLint.V151.THRA.TV151THRARules.CheckRawBytes (DRagLint.V151.THRA.pas) ?, [drag-lint]DRagLint.V151.THRB.Support.TThrbFile.Create (DRagLint.V151.THRB.Support.pas) ?, [drag-lint]DRagLint.V151.THRB.Support.TThrbFile.Emit (DRagLint.V151.THRB.Support.pas), [drag-lint]DRagLint.V151.THRB.Support.TThrbFile.Findings (DRagLint.V151.THRB.Support.pas) ?, [drag-lint]DRagLint.V151.THRB.TV151THRBRules.CheckDfm (DRagLint.V151.THRB.pas) ?, [drag-lint]DRagLint.V151.THRB.TV151THRBRules.CheckFile (DRagLint.V151.THRB.pas) ?,
  /// [drag-lint]DRagLint.V151.THRB.TV151THRBRules.CheckProject (DRagLint.V151.THRB.pas) ?, [drag-lint]DRagLint.V151.THRB.TV151THRBRules.CheckRawBytes (DRagLint.V151.THRB.pas) ?, [drag-lint]DRagLint.V151.TXT.Support.FlushStatement (DRagLint.V151.TXT.Support.pas) ?, [drag-lint]DRagLint.V151.TXT.Support.MakeFinding (DRagLint.V151.TXT.Support.pas), [drag-lint]DRagLint.V151.TXT.Support.TxtCheckHeader (DRagLint.V151.TXT.Support.pas) ?, [drag-lint]DRagLint.V151.TXT.Support.TxtScanChars (DRagLint.V151.TXT.Support.pas) ?, [drag-lint]DRagLint.V151.TXT.Support.TxtScanText (DRagLint.V151.TXT.Support.pas) ?, [drag-lint]DRagLint.V151.TXT.TV151TXTRules.CheckDfm (DRagLint.V151.TXT.pas) ?, [drag-lint]DRagLint.V151.TXT.TV151TXTRules.CheckFile (DRagLint.V151.TXT.pas) ?, [drag-lint]DRagLint.V151.TXT.TV151TXTRules.CheckProject (DRagLint.V151.TXT.pas) ?, [drag-lint]DRagLint.V151.TXT.TV151TXTRules.CheckRawBytes (DRagLint.V151.TXT.pas) ?,
  /// [drag-lint]DRagLint.V151.TYP.Support.TTypScan.Create (DRagLint.V151.TYP.Support.pas) ?, [drag-lint]DRagLint.V151.TYP.Support.TTypScan.Emit (DRagLint.V151.TYP.Support.pas), [drag-lint]DRagLint.V151.TYP.Support.TTypScan.Run (DRagLint.V151.TYP.Support.pas) ?, [drag-lint]DRagLint.V151.TYP.Support.TypCheckFile (DRagLint.V151.TYP.Support.pas) ?, [drag-lint]DRagLint.V151.TYP.TV151TYPRules.CheckDfm (DRagLint.V151.TYP.pas) ?, [drag-lint]DRagLint.V151.TYP.TV151TYPRules.CheckFile (DRagLint.V151.TYP.pas) ?, [drag-lint]DRagLint.V151.TYP.TV151TYPRules.CheckProject (DRagLint.V151.TYP.pas) ?, [drag-lint]DRagLint.V151.TYP.TV151TYPRules.CheckRawBytes (DRagLint.V151.TYP.pas) ?, [drag-lint]DRagLint.V152.APP2.Support.TApp2CrossUnit.Run (DRagLint.V152.APP2.Support.pas) ?, [drag-lint]DRagLint.V152.APP2.Support.WalkReach (DRagLint.V152.APP2.Support.pas) ?, [drag-lint]DRagLint.V152.APP2.Support.WalkReach.Report (DRagLint.V152.APP2.Support.pas),
  /// [drag-lint]DRagLint.V152.APP2.TV152APP2Rules.CheckDfm (DRagLint.V152.APP2.pas) ?, [drag-lint]DRagLint.V152.APP2.TV152APP2Rules.CheckFile (DRagLint.V152.APP2.pas) ?, [drag-lint]DRagLint.V152.APP2.TV152APP2Rules.CheckProject (DRagLint.V152.APP2.pas) ?, [drag-lint]DRagLint.V152.APP2.TV152APP2Rules.CheckRawBytes (DRagLint.V152.APP2.pas) ?, [drag-lint]DRagLint.V152.ATLA.Support.CheckDeclNames (DRagLint.V152.ATLA.Support.pas) ?, [drag-lint]DRagLint.V152.ATLA.Support.CheckUnitAgainst (DRagLint.V152.ATLA.Support.pas) ?, [drag-lint]DRagLint.V152.ATLA.Support.MakeFinding (DRagLint.V152.ATLA.Support.pas), [drag-lint]DRagLint.V152.ATLA.Support.TAtlaChecks.ContractClasses (DRagLint.V152.ATLA.Support.pas) ?, [drag-lint]DRagLint.V152.ATLA.Support.TAtlaChecks.ImplicitImports (DRagLint.V152.ATLA.Support.pas) ?, [drag-lint]DRagLint.V152.ATLA.Support.TAtlaChecks.ReservedIdentifiers (DRagLint.V152.ATLA.Support.pas) ?, [drag-lint]DRagLint.V152.ATLA.TV152ATLARules.CheckDfm (DRagLint.V152.ATLA.pas) ?,
  /// [drag-lint]DRagLint.V152.ATLA.TV152ATLARules.CheckFile (DRagLint.V152.ATLA.pas) ?, [drag-lint]DRagLint.V152.ATLA.TV152ATLARules.CheckProject (DRagLint.V152.ATLA.pas) ?, [drag-lint]DRagLint.V152.ATLA.TV152ATLARules.CheckRawBytes (DRagLint.V152.ATLA.pas) ?, [drag-lint]DRagLint.V152.ATLB.Support.TDebugDisplayCheck.Check (DRagLint.V152.ATLB.Support.pas), [drag-lint]DRagLint.V152.ATLB.Support.TMemberPrivacy.Find (DRagLint.V152.ATLB.Support.pas), [drag-lint]DRagLint.V152.ATLB.Support.TMemberPrivacy.FindTighter (DRagLint.V152.ATLB.Support.pas), [drag-lint]DRagLint.V152.ATLB.TV152ATLBRules.CheckDfm (DRagLint.V152.ATLB.pas) ?, [drag-lint]DRagLint.V152.ATLB.TV152ATLBRules.CheckFile (DRagLint.V152.ATLB.pas) ?, [drag-lint]DRagLint.V152.ATLB.TV152ATLBRules.CheckProject (DRagLint.V152.ATLB.pas) ?, [drag-lint]DRagLint.V152.ATLB.TV152ATLBRules.CheckRawBytes (DRagLint.V152.ATLB.pas) ?, [drag-lint]DRagLint.V152.DEFAULTS.TV152DEFAULTSRules.CheckDfm (DRagLint.V152.DEFAULTS.pas) ?,
  /// [drag-lint]DRagLint.V152.DEFAULTS.TV152DEFAULTSRules.CheckFile (DRagLint.V152.DEFAULTS.pas) ?, [drag-lint]DRagLint.V152.DEFAULTS.TV152DEFAULTSRules.CheckProject (DRagLint.V152.DEFAULTS.pas) ?, [drag-lint]DRagLint.V152.DEFAULTS.TV152DEFAULTSRules.CheckRawBytes (DRagLint.V152.DEFAULTS.pas) ?, [drag-lint]DRagLint.V152.DOCPOL.MakeFinding (DRagLint.V152.DOCPOL.pas), [drag-lint]DRagLint.V152.DOCPOL.TV152DOCPOLRules.CheckDfm (DRagLint.V152.DOCPOL.pas) ?, [drag-lint]DRagLint.V152.DOCPOL.TV152DOCPOLRules.CheckFile (DRagLint.V152.DOCPOL.pas) ?, [drag-lint]DRagLint.V152.DOCPOL.TV152DOCPOLRules.CheckProject (DRagLint.V152.DOCPOL.pas) ?, [drag-lint]DRagLint.V152.DOCPOL.TV152DOCPOLRules.CheckRawBytes (DRagLint.V152.DOCPOL.pas) ?, [drag-lint]DRagLint.V152.FPS.TV152FPSRules.CheckDfm (DRagLint.V152.FPS.pas) ?, [drag-lint]DRagLint.V152.FPS.TV152FPSRules.CheckFile (DRagLint.V152.FPS.pas) ?, [drag-lint]DRagLint.V152.FPS.TV152FPSRules.CheckProject (DRagLint.V152.FPS.pas) ?,
  /// [drag-lint]DRagLint.V152.FPS.TV152FPSRules.CheckRawBytes (DRagLint.V152.FPS.pas) ?, [drag-lint]DRagLint.V152.PROJ2.Support.FindUnitsUsedByNoUnit (DRagLint.V152.PROJ2.Support.pas) ?, [drag-lint]DRagLint.V152.PROJ2.Support.FindUnlistedClosureOutsideRoots (DRagLint.V152.PROJ2.Support.pas) ?, [drag-lint]DRagLint.V152.PROJ2.Support.MakeFinding (DRagLint.V152.PROJ2.Support.pas), [drag-lint]DRagLint.V152.PROJ2.TV152PROJ2Rules.CheckDfm (DRagLint.V152.PROJ2.pas) ?, [drag-lint]DRagLint.V152.PROJ2.TV152PROJ2Rules.CheckFile (DRagLint.V152.PROJ2.pas) ?, [drag-lint]DRagLint.V152.PROJ2.TV152PROJ2Rules.CheckProject (DRagLint.V152.PROJ2.pas) ?, [drag-lint]DRagLint.V152.PROJ2.TV152PROJ2Rules.CheckRawBytes (DRagLint.V152.PROJ2.pas) ?, [drag-lint]DRagLint.V152.PTW.TV152PTWRules.CheckDfm (DRagLint.V152.PTW.pas) ?, [drag-lint]DRagLint.V152.PTW.TV152PTWRules.CheckFile (DRagLint.V152.PTW.pas) ?, [drag-lint]DRagLint.V152.PTW.TV152PTWRules.CheckProject (DRagLint.V152.PTW.pas) ?,
  /// [drag-lint]DRagLint.V152.PTW.TV152PTWRules.CheckRawBytes (DRagLint.V152.PTW.pas) ?, [drag-lint]DRagLint.V152.RTTI5.TV152RTTI5Rules.CheckDfm (DRagLint.V152.RTTI5.pas) ?, [drag-lint]DRagLint.V152.RTTI5.TV152RTTI5Rules.CheckFile (DRagLint.V152.RTTI5.pas), [drag-lint]DRagLint.V152.RTTI5.TV152RTTI5Rules.CheckProject (DRagLint.V152.RTTI5.pas) ?, [drag-lint]DRagLint.V152.RTTI5.TV152RTTI5Rules.CheckRawBytes (DRagLint.V152.RTTI5.pas) ?, [drag-lint]DRagLint.V152.UNCONN.CheckHanging (DRagLint.V152.UNCONN.pas) ?, [drag-lint]DRagLint.V152.UNCONN.CheckUnconnected (DRagLint.V152.UNCONN.pas) ?, [drag-lint]DRagLint.V152.UNCONN.TV152UNCONNRules.CheckDfm (DRagLint.V152.UNCONN.pas) ?, [drag-lint]DRagLint.V152.UNCONN.TV152UNCONNRules.CheckFile (DRagLint.V152.UNCONN.pas) ?, [drag-lint]DRagLint.V152.UNCONN.TV152UNCONNRules.CheckProject (DRagLint.V152.UNCONN.pas) ?, [drag-lint]DRagLint.V152.UNCONN.TV152UNCONNRules.CheckRawBytes (DRagLint.V152.UNCONN.pas) ?,
  /// [drag-lint]DRagLint.V152.XCONST.TV152XCONSTRules.CheckDfm (DRagLint.V152.XCONST.pas) ?, [drag-lint]DRagLint.V152.XCONST.TV152XCONSTRules.CheckFile (DRagLint.V152.XCONST.pas), [drag-lint]DRagLint.V152.XCONST.TV152XCONSTRules.CheckProject (DRagLint.V152.XCONST.pas) ?, [drag-lint]DRagLint.V152.XCONST.TV152XCONSTRules.CheckRawBytes (DRagLint.V152.XCONST.pas) ?, [drag-lint]DRagLint.V154.DFM.TFormRun.Add (DRagLint.V154.DFM.pas), [drag-lint]DRagLint.V154.DFM.TV154DFMRules.CheckDfm (DRagLint.V154.DFM.pas) ?, [drag-lint]DRagLint.V154.DFM.TV154DFMRules.CheckFile (DRagLint.V154.DFM.pas) ?, [drag-lint]DRagLint.V154.DFM.TV154DFMRules.CheckProject (DRagLint.V154.DFM.pas) ?, [drag-lint]DRagLint.V154.DFM.TV154DFMRules.CheckRawBytes (DRagLint.V154.DFM.pas) ?, [drag-lint]DRagLint.V154.EXPR.Decided.CheckDecidedConditions (DRagLint.V154.EXPR.Decided.pas) ?, [drag-lint]DRagLint.V154.EXPR.Decided.TDecidedWalk.Create (DRagLint.V154.EXPR.Decided.pas) ?,
  /// [drag-lint]DRagLint.V154.EXPR.Support.CheckBooleanPrecedence (DRagLint.V154.EXPR.Support.pas) ?, [drag-lint]DRagLint.V154.EXPR.Support.CheckContradictions (DRagLint.V154.EXPR.Support.pas) ?, [drag-lint]DRagLint.V154.EXPR.Support.CheckDuplicates (DRagLint.V154.EXPR.Support.pas) ?, [drag-lint]DRagLint.V154.EXPR.Support.CheckFunctionNameReads (DRagLint.V154.EXPR.Support.pas) ?, [drag-lint]DRagLint.V154.EXPR.Support.CheckHomoglyphs (DRagLint.V154.EXPR.Support.pas) ?, [drag-lint]DRagLint.V154.EXPR.Support.CheckLogicalChains (DRagLint.V154.EXPR.Support.pas) ?, [drag-lint]DRagLint.V154.EXPR.Support.CheckWarningsRestored (DRagLint.V154.EXPR.Support.pas) ?, [drag-lint]DRagLint.V154.EXPR.Support.NewFinding (DRagLint.V154.EXPR.Support.pas), [drag-lint]DRagLint.V154.EXPR.Support.NodeFinding (DRagLint.V154.EXPR.Support.pas) ?, [drag-lint]DRagLint.V154.EXPR.Support.SwitchLeftOff (DRagLint.V154.EXPR.Support.pas) ?,
  /// [drag-lint]DRagLint.V154.EXPR.TV154EXPRRules.CheckDfm (DRagLint.V154.EXPR.pas) ?, [drag-lint]DRagLint.V154.EXPR.TV154EXPRRules.CheckFile (DRagLint.V154.EXPR.pas) ?, [drag-lint]DRagLint.V154.EXPR.TV154EXPRRules.CheckProject (DRagLint.V154.EXPR.pas) ?, [drag-lint]DRagLint.V154.EXPR.TV154EXPRRules.CheckRawBytes (DRagLint.V154.EXPR.pas) ?, [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.Create (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.Emit (DRagLint.V154.FLOW.Support.pas), [drag-lint]DRagLint.V154.FLOW.Support.TFlowRun.Findings (DRagLint.V154.FLOW.Support.pas) ?, [drag-lint]DRagLint.V154.FLOW.TV154FLOWRules.CheckDfm (DRagLint.V154.FLOW.pas) ?, [drag-lint]DRagLint.V154.FLOW.TV154FLOWRules.CheckFile (DRagLint.V154.FLOW.pas) ?, [drag-lint]DRagLint.V154.FLOW.TV154FLOWRules.CheckProject (DRagLint.V154.FLOW.pas) ?, [drag-lint]DRagLint.V154.FLOW.TV154FLOWRules.CheckRawBytes (DRagLint.V154.FLOW.pas) ?,
  /// [drag-lint]DRagLint.V154.SCHEMA.Support.CheckFieldUse (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.CheckForm (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.CheckFormField (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.CheckSiteName (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.CheckSiteNull (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.CheckSitePrecision (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.CheckSites (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.CheckSiteType (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.CheckTypedSites (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.CheckUnit (DRagLint.V154.SCHEMA.Support.pas) ?,
  /// [drag-lint]DRagLint.V154.SCHEMA.Support.CheckUse (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.FindingAt (DRagLint.V154.SCHEMA.Support.pas), [drag-lint]DRagLint.V154.SCHEMA.Support.MissingInSql (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.NullFinding (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.PrecisionFinding (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.TypeFinding (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.UnknownInSql (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.TV154SCHEMARules.CheckDfm (DRagLint.V154.SCHEMA.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.TV154SCHEMARules.CheckFile (DRagLint.V154.SCHEMA.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.TV154SCHEMARules.CheckProject (DRagLint.V154.SCHEMA.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.TV154SCHEMARules.CheckRawBytes (DRagLint.V154.SCHEMA.pas) ?,
  /// [drag-lint]DRagLint.V154.SQL.Support.CallsInLoop (DRagLint.V154.SQL.Support.pas) ?, [drag-lint]DRagLint.V154.SQL.Support.CheckParamByNameInLoop (DRagLint.V154.SQL.Support.pas) ?, [drag-lint]DRagLint.V154.SQL.Support.CheckQueryInLoop (DRagLint.V154.SQL.Support.pas) ?, [drag-lint]DRagLint.V154.SQL.Support.CheckSqlParams (DRagLint.V154.SQL.Support.pas) ?, [drag-lint]DRagLint.V154.SQL.Support.NewFinding (DRagLint.V154.SQL.Support.pas), [drag-lint]DRagLint.V154.SQL.TV154SQLRules.CheckDfm (DRagLint.V154.SQL.pas) ?, [drag-lint]DRagLint.V154.SQL.TV154SQLRules.CheckFile (DRagLint.V154.SQL.pas) ?, [drag-lint]DRagLint.V154.SQL.TV154SQLRules.CheckProject (DRagLint.V154.SQL.pas) ?, [drag-lint]DRagLint.V154.SQL.TV154SQLRules.CheckRawBytes (DRagLint.V154.SQL.pas) ?, [drag-lint]DRagLint.V156.DFMR.AddFinding (DRagLint.V156.DFMR.pas), [drag-lint]DRagLint.V156.DFMR.TV156DFMRRules.CheckDfm (DRagLint.V156.DFMR.pas) ?, [drag-lint]DRagLint.V156.DFMR.TV156DFMRRules.CheckFile (DRagLint.V156.DFMR.pas) ?,
  /// [drag-lint]DRagLint.V156.DFMR.TV156DFMRRules.CheckProject (DRagLint.V156.DFMR.pas) ?, [drag-lint]DRagLint.V156.DFMR.TV156DFMRRules.CheckRawBytes (DRagLint.V156.DFMR.pas) ?, [drag-lint]DRagLint.V156.FACTA.Support.TNoReturnRun.Create (DRagLint.V156.FACTA.Support.pas) ?, [drag-lint]DRagLint.V156.FACTA.Support.TNoReturnRun.Emit (DRagLint.V156.FACTA.Support.pas), [drag-lint]DRagLint.V156.FACTA.Support.TNoReturnRun.Findings (DRagLint.V156.FACTA.Support.pas) ?, [drag-lint]DRagLint.V156.FACTA.TV156FACTARules.CheckDfm (DRagLint.V156.FACTA.pas) ?, [drag-lint]DRagLint.V156.FACTA.TV156FACTARules.CheckFile (DRagLint.V156.FACTA.pas) ?, [drag-lint]DRagLint.V156.FACTA.TV156FACTARules.CheckProject (DRagLint.V156.FACTA.pas) ?, [drag-lint]DRagLint.V156.FACTA.TV156FACTARules.CheckRawBytes (DRagLint.V156.FACTA.pas) ?, [drag-lint]DRagLint.V156.G32.Support.TG32Checks.Check (DRagLint.V156.G32.Support.pas), [drag-lint]DRagLint.V156.G32.TV156G32Rules.CheckDfm (DRagLint.V156.G32.pas) ?,
  /// [drag-lint]DRagLint.V156.G32.TV156G32Rules.CheckFile (DRagLint.V156.G32.pas) ?, [drag-lint]DRagLint.V156.G32.TV156G32Rules.CheckProject (DRagLint.V156.G32.pas) ?, [drag-lint]DRagLint.V156.G32.TV156G32Rules.CheckRawBytes (DRagLint.V156.G32.pas) ?, [drag-lint]DRagLint.V156.MEMA.Support.TMemaRun.Create (DRagLint.V156.MEMA.Support.pas) ?, [drag-lint]DRagLint.V156.MEMA.Support.TMemaRun.Emit (DRagLint.V156.MEMA.Support.pas), [drag-lint]DRagLint.V156.MEMA.Support.TMemaRun.Run (DRagLint.V156.MEMA.Support.pas) ?, [drag-lint]DRagLint.V156.MEMA.TV156MEMARules.CheckDfm (DRagLint.V156.MEMA.pas) ?, [drag-lint]DRagLint.V156.MEMA.TV156MEMARules.CheckFile (DRagLint.V156.MEMA.pas) ?, [drag-lint]DRagLint.V156.MEMA.TV156MEMARules.CheckProject (DRagLint.V156.MEMA.pas) ?, [drag-lint]DRagLint.V156.MEMA.TV156MEMARules.CheckRawBytes (DRagLint.V156.MEMA.pas) ?, [drag-lint]DRagLint.V156.MEMB.Support.TMembRun.Create (DRagLint.V156.MEMB.Support.pas) ?,
  /// [drag-lint]DRagLint.V156.MEMB.Support.TMembRun.Emit (DRagLint.V156.MEMB.Support.pas), [drag-lint]DRagLint.V156.MEMB.Support.TMembRun.Findings (DRagLint.V156.MEMB.Support.pas) ?, [drag-lint]DRagLint.V156.MEMB.TV156MEMBRules.CheckDfm (DRagLint.V156.MEMB.pas) ?, [drag-lint]DRagLint.V156.MEMB.TV156MEMBRules.CheckFile (DRagLint.V156.MEMB.pas) ?, [drag-lint]DRagLint.V156.MEMB.TV156MEMBRules.CheckProject (DRagLint.V156.MEMB.pas) ?, [drag-lint]DRagLint.V156.MEMB.TV156MEMBRules.CheckRawBytes (DRagLint.V156.MEMB.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.CheckAmbiguousUnitReference (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.CheckAssignmentNarrows (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.MakeFinding (DRagLint.V156.OOA1.Support.pas), [drag-lint]DRagLint.V156.OOA1.Support.TNarrowScan.CheckAssign (DRagLint.V156.OOA1.Support.pas), [drag-lint]DRagLint.V156.OOA1.Support.TNarrowScan.Create (DRagLint.V156.OOA1.Support.pas) ?,
  /// [drag-lint]DRagLint.V156.OOA1.Support.TNarrowScan.Run (DRagLint.V156.OOA1.Support.pas) ?, [drag-lint]DRagLint.V156.OOA1.TV156OOA1Rules.CheckDfm (DRagLint.V156.OOA1.pas) ?, [drag-lint]DRagLint.V156.OOA1.TV156OOA1Rules.CheckFile (DRagLint.V156.OOA1.pas) ?, [drag-lint]DRagLint.V156.OOA1.TV156OOA1Rules.CheckProject (DRagLint.V156.OOA1.pas) ?, [drag-lint]DRagLint.V156.OOA1.TV156OOA1Rules.CheckRawBytes (DRagLint.V156.OOA1.pas) ?, [drag-lint]DRagLint.V156.OOA2.Support.CheckAbstractNotOverridden (DRagLint.V156.OOA2.Support.pas) ?, [drag-lint]DRagLint.V156.OOA2.Support.CheckHandlerNeverRaised (DRagLint.V156.OOA2.Support.pas) ?, [drag-lint]DRagLint.V156.OOA2.Support.NewFinding (DRagLint.V156.OOA2.Support.pas), [drag-lint]DRagLint.V156.OOA2.TV156OOA2Rules.CheckDfm (DRagLint.V156.OOA2.pas) ?, [drag-lint]DRagLint.V156.OOA2.TV156OOA2Rules.CheckFile (DRagLint.V156.OOA2.pas) ?, [drag-lint]DRagLint.V156.OOA2.TV156OOA2Rules.CheckProject (DRagLint.V156.OOA2.pas) ?,
  /// [drag-lint]DRagLint.V156.OOA2.TV156OOA2Rules.CheckRawBytes (DRagLint.V156.OOA2.pas) ?, [drag-lint]DRagLint.V156.OOB1.Support.TOOB1Checks.FieldsCouldBeLocal (DRagLint.V156.OOB1.Support.pas), [drag-lint]DRagLint.V156.OOB1.Support.TOOB1Checks.RepeatedLiterals (DRagLint.V156.OOB1.Support.pas), [drag-lint]DRagLint.V156.OOB1.TV156OOB1Rules.CheckDfm (DRagLint.V156.OOB1.pas) ?, [drag-lint]DRagLint.V156.OOB1.TV156OOB1Rules.CheckFile (DRagLint.V156.OOB1.pas) ?, [drag-lint]DRagLint.V156.OOB1.TV156OOB1Rules.CheckProject (DRagLint.V156.OOB1.pas) ?, [drag-lint]DRagLint.V156.OOB1.TV156OOB1Rules.CheckRawBytes (DRagLint.V156.OOB1.pas) ?, [drag-lint]DRagLint.V156.OOB2.Support.MakeFinding (DRagLint.V156.OOB2.Support.pas), [drag-lint]DRagLint.V156.OOB2.Support.TOob2Dunitx.Check (DRagLint.V156.OOB2.Support.pas) ?, [drag-lint]DRagLint.V156.OOB2.Support.TOob2Variant.Check (DRagLint.V156.OOB2.Support.pas) ?, [drag-lint]DRagLint.V156.OOB2.Support.TOob2VariantRun.Create (DRagLint.V156.OOB2.Support.pas) ?,
  /// [drag-lint]DRagLint.V156.OOB2.Support.TOob2VariantRun.Run (DRagLint.V156.OOB2.Support.pas) ?, [drag-lint]DRagLint.V156.OOB2.TV156OOB2Rules.CheckDfm (DRagLint.V156.OOB2.pas) ?, [drag-lint]DRagLint.V156.OOB2.TV156OOB2Rules.CheckFile (DRagLint.V156.OOB2.pas) ?, [drag-lint]DRagLint.V156.OOB2.TV156OOB2Rules.CheckProject (DRagLint.V156.OOB2.pas) ?, [drag-lint]DRagLint.V156.OOB2.TV156OOB2Rules.CheckRawBytes (DRagLint.V156.OOB2.pas) ?, [drag-lint]DRagLint.V156.TAINTEXC.Better (DRagLint.V156.TAINTEXC.pas) ?, [drag-lint]DRagLint.V156.TAINTEXC.HandlerFinding (DRagLint.V156.TAINTEXC.pas), [drag-lint]DRagLint.V156.TAINTEXC.TExcRun.Execute (DRagLint.V156.TAINTEXC.pas) ?, [drag-lint]DRagLint.V156.TAINTEXC.TV156TaintExc.Check (DRagLint.V156.TAINTEXC.pas) ?, [drag-lint]DRagLint.V156.THR.Support.LockOrderInversions (DRagLint.V156.THR.Support.pas) ?, [drag-lint]DRagLint.V156.THR.Support.TLockOrderRun.Run (DRagLint.V156.THR.Support.pas),
  /// [drag-lint]DRagLint.V156.THR.TV156THRRules.CheckDfm (DRagLint.V156.THR.pas) ?, [drag-lint]DRagLint.V156.THR.TV156THRRules.CheckFile (DRagLint.V156.THR.pas) ?, [drag-lint]DRagLint.V156.THR.TV156THRRules.CheckProject (DRagLint.V156.THR.pas) ?, [drag-lint]DRagLint.V156.THR.TV156THRRules.CheckRawBytes (DRagLint.V156.THR.pas) ?, [drag-lint]DRagLint.V163.SMELL.Support.TSmellChecks.Check (DRagLint.V163.SMELL.Support.pas) ?, [drag-lint]DRagLint.V163.SMELL.Support.TSmellRun.Create (DRagLint.V163.SMELL.Support.pas) ?, [drag-lint]DRagLint.V163.SMELL.Support.TSmellRun.Run (DRagLint.V163.SMELL.Support.pas) ?, [drag-lint]DRagLint.V163.SMELL.TV163SmellRules.CheckDfm (DRagLint.V163.SMELL.pas) ?, [drag-lint]DRagLint.V163.SMELL.TV163SmellRules.CheckFile (DRagLint.V163.SMELL.pas) ?, [drag-lint]DRagLint.V163.SMELL.TV163SmellRules.CheckProject (DRagLint.V163.SMELL.pas) ?, [drag-lint]DRagLint.V163.SMELL.TV163SmellRules.CheckRawBytes (DRagLint.V163.SMELL.pas) ?,
  /// [drag-lint]DRagLint.V164.DI.Project.MakeFinding (DRagLint.V164.DI.Project.pas), [drag-lint]DRagLint.V164.DI.Project.TDiProject.CheckBuildMissing (DRagLint.V164.DI.Project.pas) ?, [drag-lint]DRagLint.V164.DI.Project.TDiProject.CheckCaptive (DRagLint.V164.DI.Project.pas) ?, [drag-lint]DRagLint.V164.DI.Project.TDiProject.CheckDuplicates (DRagLint.V164.DI.Project.pas) ?, [drag-lint]DRagLint.V164.DI.Project.TDiProject.CheckHotHandler (DRagLint.V164.DI.Project.pas) ?, [drag-lint]DRagLint.V164.DI.Project.TDiProject.CheckImplements (DRagLint.V164.DI.Project.pas) ?, [drag-lint]DRagLint.V164.DI.Project.TDiProject.CheckPerThreadInTask (DRagLint.V164.DI.Project.pas) ?, [drag-lint]DRagLint.V164.DI.Project.TDiProject.CheckRegisteredNeverResolved (DRagLint.V164.DI.Project.pas) ?, [drag-lint]DRagLint.V164.DI.Project.TDiProject.CheckUnreachable (DRagLint.V164.DI.Project.pas) ?, [drag-lint]DRagLint.V164.DI.Project.TDiProject.CheckUnregistered (DRagLint.V164.DI.Project.pas) ?,
  /// [drag-lint]DRagLint.V164.DI.Project.TV164DIProjectRules.CheckDfm (DRagLint.V164.DI.Project.pas) ?, [drag-lint]DRagLint.V164.DI.Project.TV164DIProjectRules.CheckFile (DRagLint.V164.DI.Project.pas) ?, [drag-lint]DRagLint.V164.DI.Project.TV164DIProjectRules.CheckProject (DRagLint.V164.DI.Project.pas) ?, [drag-lint]DRagLint.V164.DI.Project.TV164DIProjectRules.CheckRawBytes (DRagLint.V164.DI.Project.pas) ?, [drag-lint]DRagLint.V164.EnumCand.TV164EnumCandRules.CheckDfm (DRagLint.V164.EnumCand.pas) ?, [drag-lint]DRagLint.V164.EnumCand.TV164EnumCandRules.CheckFile (DRagLint.V164.EnumCand.pas), [drag-lint]DRagLint.V164.EnumCand.TV164EnumCandRules.CheckProject (DRagLint.V164.EnumCand.pas) ?, [drag-lint]DRagLint.V164.EnumCand.TV164EnumCandRules.CheckRawBytes (DRagLint.V164.EnumCand.pas) ?, [drag-lint]DRagLint.V164.NOUI.Support.TNoUiPath.Run (DRagLint.V164.NOUI.Support.pas), [drag-lint]DRagLint.V164.NOUI.TV164NoUiRules.CheckDfm (DRagLint.V164.NOUI.pas) ?,
  /// [drag-lint]DRagLint.V164.NOUI.TV164NoUiRules.CheckFile (DRagLint.V164.NOUI.pas) ?, [drag-lint]DRagLint.V164.NOUI.TV164NoUiRules.CheckProject (DRagLint.V164.NOUI.pas) ?, [drag-lint]DRagLint.V164.NOUI.TV164NoUiRules.CheckRawBytes (DRagLint.V164.NOUI.pas) ?, [drag-lint]DRagLint.V164.REPO.Dfm.RepoDfmFindings (DRagLint.V164.REPO.Dfm.pas) ?, [drag-lint]DRagLint.V164.REPO.Dfm.Report (DRagLint.V164.REPO.Dfm.pas), [drag-lint]DRagLint.V164.REPO.Dfm.TV164REPODfmRules.CheckProject (DRagLint.V164.REPO.Dfm.pas) ?, [drag-lint]DRagLint.V164.REPO.Lookup.CheckDatasetMissing (DRagLint.V164.REPO.Lookup.pas) ?, [drag-lint]DRagLint.V164.REPO.Lookup.CheckKeyDrift (DRagLint.V164.REPO.Lookup.pas) ?, [drag-lint]DRagLint.V164.REPO.Lookup.CheckProp (DRagLint.V164.REPO.Lookup.pas) ?, [drag-lint]DRagLint.V164.REPO.Lookup.MakeFinding (DRagLint.V164.REPO.Lookup.pas), [drag-lint]DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckDfm (DRagLint.V164.REPO.Lookup.pas) ?,
  /// [drag-lint]DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckFile (DRagLint.V164.REPO.Lookup.pas) ?, [drag-lint]DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckProject (DRagLint.V164.REPO.Lookup.pas) ?, [drag-lint]DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckRawBytes (DRagLint.V164.REPO.Lookup.pas) ?, [drag-lint]DRagLint.V164.Sonar.TSonarChecks.Check (DRagLint.V164.Sonar.pas) ?, [drag-lint]DRagLint.V164.Sonar.TSonarRun.Create (DRagLint.V164.Sonar.pas) ?, [drag-lint]DRagLint.V164.Sonar.TSonarRun.Run (DRagLint.V164.Sonar.pas) ?, [drag-lint]DRagLint.V164.Sonar.TV164SonarRules.CheckDfm (DRagLint.V164.Sonar.pas) ?, [drag-lint]DRagLint.V164.Sonar.TV164SonarRules.CheckFile (DRagLint.V164.Sonar.pas) ?, [drag-lint]DRagLint.V164.Sonar.TV164SonarRules.CheckProject (DRagLint.V164.Sonar.pas) ?, [drag-lint]DRagLint.V164.Sonar.TV164SonarRules.CheckRawBytes (DRagLint.V164.Sonar.pas) ?, [drag-lint]DRagLint.V165.DivZeroFlow.CheckRoutine (DRagLint.V165.DivZeroFlow.pas) ?,
  /// [drag-lint]DRagLint.V165.DivZeroFlow.ScanDivisions (DRagLint.V165.DivZeroFlow.pas) ?, [drag-lint]DRagLint.V165.DivZeroFlow.TDivZeroFlowChecks.Check (DRagLint.V165.DivZeroFlow.pas) ?, [drag-lint]DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckDfm (DRagLint.V165.DivZeroFlow.pas) ?, [drag-lint]DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckFile (DRagLint.V165.DivZeroFlow.pas) ?, [drag-lint]DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckProject (DRagLint.V165.DivZeroFlow.pas) ?, [drag-lint]DRagLint.V165.DivZeroFlow.TV165DivZeroFlowRules.CheckRawBytes (DRagLint.V165.DivZeroFlow.pas) ?, [drag-lint]DRagLint.V165.EnumRules.TEnumRulesScan.Create (DRagLint.V165.EnumRules.pas) ?, [drag-lint]DRagLint.V165.EnumRules.TEnumRulesScan.Emit (DRagLint.V165.EnumRules.pas), [drag-lint]DRagLint.V165.EnumRules.TEnumRulesScan.Run (DRagLint.V165.EnumRules.pas) ?, [drag-lint]DRagLint.V165.EnumRules.TV165EnumRules.CheckDfm (DRagLint.V165.EnumRules.pas) ?,
  /// [drag-lint]DRagLint.V165.EnumRules.TV165EnumRules.CheckFile (DRagLint.V165.EnumRules.pas) ?, [drag-lint]DRagLint.V165.EnumRules.TV165EnumRules.CheckProject (DRagLint.V165.EnumRules.pas) ?, [drag-lint]DRagLint.V165.EnumRules.TV165EnumRules.CheckRawBytes (DRagLint.V165.EnumRules.pas) ?, [drag-lint]DRagLint.V165.RCA.TRcaChecks.Check (DRagLint.V165.RCA.pas) ?, [drag-lint]DRagLint.V165.RCA.TRcaRun.Create (DRagLint.V165.RCA.pas) ?, [drag-lint]DRagLint.V165.RCA.TRcaRun.Report (DRagLint.V165.RCA.pas), [drag-lint]DRagLint.V165.RCA.TRcaRun.Run (DRagLint.V165.RCA.pas) ?, [drag-lint]DRagLint.V165.RCA.TV165RCARules.CheckDfm (DRagLint.V165.RCA.pas) ?, [drag-lint]DRagLint.V165.RCA.TV165RCARules.CheckFile (DRagLint.V165.RCA.pas) ?, [drag-lint]DRagLint.V165.RCA.TV165RCARules.CheckProject (DRagLint.V165.RCA.pas) ?, [drag-lint]DRagLint.V165.RCA.TV165RCARules.CheckRawBytes (DRagLint.V165.RCA.pas) ?, [drag-lint]DRagLint.V165.RCB.TRcbChecks.Check (DRagLint.V165.RCB.pas) ?,
  /// [drag-lint]DRagLint.V165.RCB.TRcbRun.Create (DRagLint.V165.RCB.pas) ?, [drag-lint]DRagLint.V165.RCB.TRcbRun.Run (DRagLint.V165.RCB.pas) ?, [drag-lint]DRagLint.V165.RCB.TV165RCBRules.CheckDfm (DRagLint.V165.RCB.pas) ?, [drag-lint]DRagLint.V165.RCB.TV165RCBRules.CheckFile (DRagLint.V165.RCB.pas) ?, [drag-lint]DRagLint.V165.RCB.TV165RCBRules.CheckRawBytes (DRagLint.V165.RCB.pas) ?, [drag-lint]DRagLint.V165.RCC.TRccChecks.Check (DRagLint.V165.RCC.pas) ?, [drag-lint]DRagLint.V165.RCC.TRccRun.Create (DRagLint.V165.RCC.pas) ?, [drag-lint]DRagLint.V165.RCC.TRccRun.Report (DRagLint.V165.RCC.pas), [drag-lint]DRagLint.V165.RCC.TRccRun.ReportHeader (DRagLint.V165.RCC.pas), [drag-lint]DRagLint.V165.RCC.TRccRun.Run (DRagLint.V165.RCC.pas) ?, [drag-lint]DRagLint.V165.RCC.TV165RCCRules.CheckDfm (DRagLint.V165.RCC.pas) ?, [drag-lint]DRagLint.V165.RCC.TV165RCCRules.CheckFile (DRagLint.V165.RCC.pas) ?, [drag-lint]DRagLint.V165.RCC.TV165RCCRules.CheckProject (DRagLint.V165.RCC.pas) ?,
  /// [drag-lint]DRagLint.V165.RCC.TV165RCCRules.CheckRawBytes (DRagLint.V165.RCC.pas) ?, [drag-lint]DRagLint.V165.RCD.TRcdChecks.CheckLoopIndex (DRagLint.V165.RCD.pas) ?, [drag-lint]DRagLint.V165.RCD.TRcdChecks.CheckSetFocus (DRagLint.V165.RCD.pas) ?, [drag-lint]DRagLint.V165.RCD.TRcdRun.Create (DRagLint.V165.RCD.pas) ?, [drag-lint]DRagLint.V165.RCD.TRcdRun.Report (DRagLint.V165.RCD.pas), [drag-lint]DRagLint.V165.RCD.TRcdRun.RunLoopIndex (DRagLint.V165.RCD.pas) ?, [drag-lint]DRagLint.V165.RCD.TRcdRun.RunSetFocus (DRagLint.V165.RCD.pas) ?, [drag-lint]DRagLint.V165.RCD.TV165RCDRules.CheckDfm (DRagLint.V165.RCD.pas) ?, [drag-lint]DRagLint.V165.RCD.TV165RCDRules.CheckFile (DRagLint.V165.RCD.pas) ?, [drag-lint]DRagLint.V165.RCD.TV165RCDRules.CheckProject (DRagLint.V165.RCD.pas) ?, [drag-lint]DRagLint.V165.RCD.TV165RCDRules.CheckRawBytes (DRagLint.V165.RCD.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext.CheckDerivedEditable (DRagLint.V165.REPO.Ext.pas) ?,
  /// [drag-lint]DRagLint.V165.REPO.Ext.CheckHandlers (DRagLint.V165.REPO.Ext.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext.MakeFinding (DRagLint.V165.REPO.Ext.pas), [drag-lint]DRagLint.V165.REPO.Ext.ReportOrphans (DRagLint.V165.REPO.Ext.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckDfm (DRagLint.V165.REPO.Ext.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckFile (DRagLint.V165.REPO.Ext.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckProject (DRagLint.V165.REPO.Ext.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckRawBytes (DRagLint.V165.REPO.Ext.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext2.MakeFinding (DRagLint.V165.REPO.Ext2.pas), [drag-lint]DRagLint.V165.REPO.Ext2.RepoFinding (DRagLint.V165.REPO.Ext2.pas), [drag-lint]DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckDfm (DRagLint.V165.REPO.Ext2.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckFile (DRagLint.V165.REPO.Ext2.pas) ?,
  /// [drag-lint]DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckProject (DRagLint.V165.REPO.Ext2.pas) ?, [drag-lint]DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckRawBytes (DRagLint.V165.REPO.Ext2.pas) ?, [drag-lint]DRagLint.V165.Sonar2.TSonar2Checks.Check (DRagLint.V165.Sonar2.pas) ?, [drag-lint]DRagLint.V165.Sonar2.TSonar2Checks.Check.Walk (DRagLint.V165.Sonar2.pas) ?, [drag-lint]DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckDfm (DRagLint.V165.Sonar2.pas) ?, [drag-lint]DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckFile (DRagLint.V165.Sonar2.pas) ?, [drag-lint]DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckProject (DRagLint.V165.Sonar2.pas) ?, [drag-lint]DRagLint.V165.Sonar2.TV165Sonar2Rules.CheckRawBytes (DRagLint.V165.Sonar2.pas) ?, [drag-lint]DRagLint.V166.R4.MakeFinding (DRagLint.V166.R4.pas), [drag-lint]DRagLint.V166.R4.TR4Checks.CookieWithoutSecure (DRagLint.V166.R4.pas) ?, [drag-lint]DRagLint.V166.R4.TR4Checks.FixedCipherIv (DRagLint.V166.R4.pas) ?,
  /// [drag-lint]DRagLint.V166.R4.TR4Checks.NegatedWithElse (DRagLint.V166.R4.pas) ?, [drag-lint]DRagLint.V166.R4.TR4Checks.NestedTry (DRagLint.V166.R4.pas) ?, [drag-lint]DRagLint.V166.R4.TR4Checks.RsaKeyTooShort (DRagLint.V166.R4.pas) ?, [drag-lint]DRagLint.V166.R4.TR4Checks.UnusedLabels (DRagLint.V166.R4.pas) ?, [drag-lint]DRagLint.V166.R4.TV166R4Rules.CheckDfm (DRagLint.V166.R4.pas) ?, [drag-lint]DRagLint.V166.R4.TV166R4Rules.CheckFile (DRagLint.V166.R4.pas) ?, [drag-lint]DRagLint.V166.R4.TV166R4Rules.CheckProject (DRagLint.V166.R4.pas) ?, [drag-lint]DRagLint.V166.R4.TV166R4Rules.CheckRawBytes (DRagLint.V166.R4.pas) ?, [drag-lint]DRagLint.V166.RCE.Support.RceFinding (DRagLint.V166.RCE.Support.pas), [drag-lint]DRagLint.V166.RCE1.TRce1Checks.Check (DRagLint.V166.RCE1.pas) ?, [drag-lint]DRagLint.V166.RCE1.TRce1Run.Create (DRagLint.V166.RCE1.pas) ?, [drag-lint]DRagLint.V166.RCE1.TRce1Run.Run (DRagLint.V166.RCE1.pas) ?,
  /// [drag-lint]DRagLint.V166.RCE1.TV166RCE1Rules.CheckDfm (DRagLint.V166.RCE1.pas) ?, [drag-lint]DRagLint.V166.RCE1.TV166RCE1Rules.CheckFile (DRagLint.V166.RCE1.pas) ?, [drag-lint]DRagLint.V166.RCE1.TV166RCE1Rules.CheckProject (DRagLint.V166.RCE1.pas) ?, [drag-lint]DRagLint.V166.RCE1.TV166RCE1Rules.CheckRawBytes (DRagLint.V166.RCE1.pas) ?, [drag-lint]DRagLint.V166.RCE2.TRce2Checks.Check (DRagLint.V166.RCE2.pas) ?, [drag-lint]DRagLint.V166.RCE2.TRce2Run.Create (DRagLint.V166.RCE2.pas) ?, [drag-lint]DRagLint.V166.RCE2.TRce2Run.Run (DRagLint.V166.RCE2.pas) ?, [drag-lint]DRagLint.V166.RCE2.TV166RCE2Rules.CheckDfm (DRagLint.V166.RCE2.pas) ?, [drag-lint]DRagLint.V166.RCE2.TV166RCE2Rules.CheckFile (DRagLint.V166.RCE2.pas) ?, [drag-lint]DRagLint.V166.RCE2.TV166RCE2Rules.CheckProject (DRagLint.V166.RCE2.pas) ?, [drag-lint]DRagLint.V166.RCE2.TV166RCE2Rules.CheckRawBytes (DRagLint.V166.RCE2.pas) ?,
  /// [drag-lint]DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckDfm (DRagLint.V166.VariantPunning.pas) ?, [drag-lint]DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckFile (DRagLint.V166.VariantPunning.pas) ?, [drag-lint]DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckProject (DRagLint.V166.VariantPunning.pas) ?, [drag-lint]DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckRawBytes (DRagLint.V166.VariantPunning.pas) ?, [drag-lint]DRagLint.V166.VariantPunning.TVrpRun.Create (DRagLint.V166.VariantPunning.pas) ?, [drag-lint]DRagLint.V166.VariantPunning.TVrpRun.Emit (DRagLint.V166.VariantPunning.pas), [drag-lint]DRagLint.V166.VariantPunning.TVrpRun.Findings (DRagLint.V166.VariantPunning.pas) ?, [drag-lint]DRagLint.V167.DataModule.CheckShared (DRagLint.V167.DataModule.pas) ?, [drag-lint]DRagLint.V167.DataModule.CheckTooLarge (DRagLint.V167.DataModule.pas) ?, [drag-lint]DRagLint.V167.DataModule.CheckUiUnits (DRagLint.V167.DataModule.pas) ?,
  /// [drag-lint]DRagLint.V167.DataModule.CheckUnused (DRagLint.V167.DataModule.pas) ?, [drag-lint]DRagLint.V167.DataModule.CoveredUnits (DRagLint.V167.DataModule.pas) ?, [drag-lint]DRagLint.V167.DataModule.DataModuleFindings (DRagLint.V167.DataModule.pas) ?, [drag-lint]DRagLint.V167.DataModule.NewFinding (DRagLint.V167.DataModule.pas), [drag-lint]DRagLint.V167.DataModule.TV167DataModuleRules.CheckProject (DRagLint.V167.DataModule.pas) ?, [drag-lint]DRagLint.V167.RCF1.TRcf1Checks.Check (DRagLint.V167.RCF1.pas) ?, [drag-lint]DRagLint.V167.RCF1.TRcf1Run.Create (DRagLint.V167.RCF1.pas) ?, [drag-lint]DRagLint.V167.RCF1.TRcf1Run.Run (DRagLint.V167.RCF1.pas) ?, [drag-lint]DRagLint.V167.RCF1.TV167RCF1Rules.CheckDfm (DRagLint.V167.RCF1.pas) ?, [drag-lint]DRagLint.V167.RCF1.TV167RCF1Rules.CheckFile (DRagLint.V167.RCF1.pas) ?, [drag-lint]DRagLint.V167.RCF1.TV167RCF1Rules.CheckProject (DRagLint.V167.RCF1.pas) ?,
  /// [drag-lint]DRagLint.V167.RCF1.TV167RCF1Rules.CheckRawBytes (DRagLint.V167.RCF1.pas) ?, [drag-lint]DRagLint.V167.RCF2.Finding (DRagLint.V167.RCF2.pas), [drag-lint]DRagLint.V167.RCF2.TRcf2Checks.Semicolons (DRagLint.V167.RCF2.pas) ?, [drag-lint]DRagLint.V167.RCF2.TRcf2Checks.TextLines (DRagLint.V167.RCF2.pas) ?, [drag-lint]DRagLint.V167.RCF2.TSemiRun.Create (DRagLint.V167.RCF2.pas) ?, [drag-lint]DRagLint.V167.RCF2.TSemiRun.Run (DRagLint.V167.RCF2.pas) ?, [drag-lint]DRagLint.V167.RCF2.TV167RCF2Rules.CheckDfm (DRagLint.V167.RCF2.pas) ?, [drag-lint]DRagLint.V167.RCF2.TV167RCF2Rules.CheckFile (DRagLint.V167.RCF2.pas) ?, [drag-lint]DRagLint.V167.RCF2.TV167RCF2Rules.CheckProject (DRagLint.V167.RCF2.pas) ?, [drag-lint]DRagLint.V167.RCF2.TV167RCF2Rules.CheckRawBytes (DRagLint.V167.RCF2.pas) ?, [drag-lint]DRagLint.V167.RCF3.TRcf3Checks.ConsecutiveSections (DRagLint.V167.RCF3.pas) ?, [drag-lint]DRagLint.V167.RCF3.TRcf3Checks.EmptySections (DRagLint.V167.RCF3.pas) ?,
  /// [drag-lint]DRagLint.V167.RCF3.TRcf3Checks.UsesNotAlphabetical (DRagLint.V167.RCF3.pas) ?, [drag-lint]DRagLint.V167.RCF3.TV167RCF3Rules.CheckDfm (DRagLint.V167.RCF3.pas) ?, [drag-lint]DRagLint.V167.RCF3.TV167RCF3Rules.CheckFile (DRagLint.V167.RCF3.pas) ?, [drag-lint]DRagLint.V167.RCF3.TV167RCF3Rules.CheckProject (DRagLint.V167.RCF3.pas) ?, [drag-lint]DRagLint.V167.RCF3.TV167RCF3Rules.CheckRawBytes (DRagLint.V167.RCF3.pas) ?, [drag-lint]DRagLint.V167.RCG1.TRcg1Checks.ClassTooLarge (DRagLint.V167.RCG1.pas) ?, [drag-lint]DRagLint.V167.RCG1.TRcg1Checks.RoutineNesting (DRagLint.V167.RCG1.pas) ?, [drag-lint]DRagLint.V167.RCG1.TV167RCG1Rules.CheckDfm (DRagLint.V167.RCG1.pas) ?, [drag-lint]DRagLint.V167.RCG1.TV167RCG1Rules.CheckFile (DRagLint.V167.RCG1.pas) ?, [drag-lint]DRagLint.V167.RCG1.TV167RCG1Rules.CheckProject (DRagLint.V167.RCG1.pas) ?, [drag-lint]DRagLint.V167.RCG1.TV167RCG1Rules.CheckRawBytes (DRagLint.V167.RCG1.pas) ?,
  /// [drag-lint]DRagLint.V167.RCG2.TRcg2Checks.CaseWithoutElse (DRagLint.V167.RCG2.pas) ?, [drag-lint]DRagLint.V167.RCG2.TRcg2Checks.DirectiveNotRestored (DRagLint.V167.RCG2.pas) ?, [drag-lint]DRagLint.V167.RCG2.TRcg2Checks.ReportLeaksInRelease (DRagLint.V167.RCG2.pas) ?, [drag-lint]DRagLint.V167.RCG2.TV167RCG2Rules.CheckDfm (DRagLint.V167.RCG2.pas) ?, [drag-lint]DRagLint.V167.RCG2.TV167RCG2Rules.CheckFile (DRagLint.V167.RCG2.pas) ?, [drag-lint]DRagLint.V167.RCG2.TV167RCG2Rules.CheckProject (DRagLint.V167.RCG2.pas) ?, [drag-lint]DRagLint.V167.RCG2.TV167RCG2Rules.CheckRawBytes (DRagLint.V167.RCG2.pas) ?, [drag-lint]DRagLint.V167.RCG3.TRcg3Checks.ExpectedWithoutFail (DRagLint.V167.RCG3.pas) ?, [drag-lint]DRagLint.V167.RCG3.TRcg3Checks.InlineCaptured (DRagLint.V167.RCG3.pas) ?, [drag-lint]DRagLint.V167.RCG3.TRcg3Checks.MonitorWait (DRagLint.V167.RCG3.pas) ?, [drag-lint]DRagLint.V167.RCG3.TRcg3Checks.RaiseInHash (DRagLint.V167.RCG3.pas) ?,
  /// [drag-lint]DRagLint.V167.RCG3.TV167RCG3Rules.CheckDfm (DRagLint.V167.RCG3.pas) ?, [drag-lint]DRagLint.V167.RCG3.TV167RCG3Rules.CheckFile (DRagLint.V167.RCG3.pas) ?, [drag-lint]DRagLint.V167.RCG3.TV167RCG3Rules.CheckProject (DRagLint.V167.RCG3.pas) ?, [drag-lint]DRagLint.V167.RCG3.TV167RCG3Rules.CheckRawBytes (DRagLint.V167.RCG3.pas) ?, [drag-lint]DRagLint.V167.RCG4.CheckRootInput (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V167.RCG4.NewFinding (DRagLint.V167.RCG4.pas), [drag-lint]DRagLint.V167.RCG4.TDefaultPropRun.Run (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V167.RCG4.TGuardRun.Run (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V167.RCG4.TUnusedRun.CheckForm (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V167.RCG4.TUnusedRun.Run (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V167.RCG4.TV167RCG4Rules.CheckDfm (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V167.RCG4.TV167RCG4Rules.CheckFile (DRagLint.V167.RCG4.pas) ?,
  /// [drag-lint]DRagLint.V167.RCG4.TV167RCG4Rules.CheckProject (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V167.RCG4.TV167RCG4Rules.CheckRawBytes (DRagLint.V167.RCG4.pas) ?, [drag-lint]DRagLint.V168.SCA.CheckNonAscii (DRagLint.V168.SCA.pas) ?, [drag-lint]DRagLint.V168.SCA.CheckUtf8WithoutBom (DRagLint.V168.SCA.pas) ?, [drag-lint]DRagLint.V168.SCA.NewFinding (DRagLint.V168.SCA.pas), [drag-lint]DRagLint.V168.SCA.TScaRun.Create (DRagLint.V168.SCA.pas) ?, [drag-lint]DRagLint.V168.SCA.TScaRun.Run (DRagLint.V168.SCA.pas) ?, [drag-lint]DRagLint.V168.SCA.TV168SCARules.CheckDfm (DRagLint.V168.SCA.pas) ?, [drag-lint]DRagLint.V168.SCA.TV168SCARules.CheckFile (DRagLint.V168.SCA.pas) ?, [drag-lint]DRagLint.V168.SCA.TV168SCARules.CheckProject (DRagLint.V168.SCA.pas) ?, [drag-lint]DRagLint.V168.SCA.TV168SCARules.CheckRawBytes (DRagLint.V168.SCA.pas) ?, [drag-lint]DRagLint.V169.AliasRules.NewFinding (DRagLint.V169.AliasRules.pas),
  /// [drag-lint]DRagLint.V169.AliasRules.TAliasRun.Decide (DRagLint.V169.AliasRules.pas) ?, [drag-lint]DRagLint.V169.AliasRules.TAliasRun.Execute (DRagLint.V169.AliasRules.pas) ?, [drag-lint]DRagLint.V169.AliasRules.TV169AliasRules.CheckFile (DRagLint.V169.AliasRules.pas) ?, [drag-lint]DRagLint.V169.AliasRules.TV169AliasRules.CheckProject (DRagLint.V169.AliasRules.pas) ?, [drag-lint]DRagLint.V169.ConstStr.TConstStrChecks.Mutations (DRagLint.V169.ConstStr.pas) ?, [drag-lint]DRagLint.V169.ConstStr.TScan.Create (DRagLint.V169.ConstStr.pas) ?, [drag-lint]DRagLint.V169.ConstStr.TScan.Findings (DRagLint.V169.ConstStr.pas) ?, [drag-lint]DRagLint.V169.ConstStr.TV169ConstStrRules.CheckDfm (DRagLint.V169.ConstStr.pas) ?, [drag-lint]DRagLint.V169.ConstStr.TV169ConstStrRules.CheckFile (DRagLint.V169.ConstStr.pas) ?, [drag-lint]DRagLint.V169.ConstStr.TV169ConstStrRules.CheckProject (DRagLint.V169.ConstStr.pas) ?,
  /// [drag-lint]DRagLint.V169.ConstStr.TV169ConstStrRules.CheckRawBytes (DRagLint.V169.ConstStr.pas) ?, [drag-lint]DRagLint.V169.RcH1.TRcH1Checks.ImplicitAnsi (DRagLint.V169.RcH1.pas) ?, [drag-lint]DRagLint.V169.RcH1.TRcH1Checks.InconsistentLock (DRagLint.V169.RcH1.pas) ?, [drag-lint]DRagLint.V169.RcH1.TV169RcH1Rules.CheckDfm (DRagLint.V169.RcH1.pas) ?, [drag-lint]DRagLint.V169.RcH1.TV169RcH1Rules.CheckFile (DRagLint.V169.RcH1.pas) ?, [drag-lint]DRagLint.V169.RcH1.TV169RcH1Rules.CheckProject (DRagLint.V169.RcH1.pas) ?, [drag-lint]DRagLint.V169.RcH1.TV169RcH1Rules.CheckRawBytes (DRagLint.V169.RcH1.pas) ?, [drag-lint]DRagLint.V169.RcH2.TRcH2Checks.SetLengthRead (DRagLint.V169.RcH2.pas) ?, [drag-lint]DRagLint.V169.RcH2.TRcH2Checks.ThreadGlobals (DRagLint.V169.RcH2.pas) ?, [drag-lint]DRagLint.V169.RcH2.TV169RcH2Rules.CheckDfm (DRagLint.V169.RcH2.pas) ?, [drag-lint]DRagLint.V169.RcH2.TV169RcH2Rules.CheckFile (DRagLint.V169.RcH2.pas) ?,
  /// [drag-lint]DRagLint.V169.RcH2.TV169RcH2Rules.CheckProject (DRagLint.V169.RcH2.pas) ?, [drag-lint]DRagLint.V169.RcH2.TV169RcH2Rules.CheckRawBytes (DRagLint.V169.RcH2.pas) ?, [drag-lint]DRagLint.V169.Sonar4.TSonar4Checks.ScanConfigFile (DRagLint.V169.Sonar4.pas) ?, [drag-lint]DRagLint.V169.Sonar4.TSonar4Checks.ScanConfigText (DRagLint.V169.Sonar4.pas), [drag-lint]DRagLint.V169.Sonar4.TSonar4Checks.ScanEach (DRagLint.V169.Sonar4.pas) ?, [drag-lint]DRagLint.V169.Sonar4.TSonar4Checks.SentNotHandled (DRagLint.V169.Sonar4.pas), [drag-lint]DRagLint.V169.Sonar4.TV169Sonar4Rules.CheckProject (DRagLint.V169.Sonar4.pas) ?, [drag-lint]DRagLint.V171.LocalTime.TLocalTimeCheck.Check (DRagLint.V171.LocalTime.pas) ?, [drag-lint]DRagLint.V171.LocalTime.TLocalTimeScan.Create (DRagLint.V171.LocalTime.pas) ?, [drag-lint]DRagLint.V171.LocalTime.TLocalTimeScan.Run (DRagLint.V171.LocalTime.pas) ?, [drag-lint]DRagLint.V171.RuleRes.TResScan.Create (DRagLint.V171.RuleRes.pas) ?,
  /// [drag-lint]DRagLint.V171.RuleRes.TV171RuleResRules.CheckFile (DRagLint.V171.RuleRes.pas) ?, [drag-lint]DRagLint.V171.RuleRes.TV171RuleResRules.CheckProject (DRagLint.V171.RuleRes.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2AccessChecks.PipeDefault (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2AccessChecks.WorldDacl (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2AccessChecks.WorldDacl.Finding (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2AllocRun.Create (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2RoleCheck.Run (DRagLint.V200.RuleSec2.pas), [drag-lint]DRagLint.V200.RuleSec2.TSec2SizeChecks.AllocSize (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TSec2SizeChecks.Decompress (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.RuleSec2.TV200RuleSec2Rules.CheckFile (DRagLint.V200.RuleSec2.pas) ?,
  /// [drag-lint]DRagLint.V200.RuleSec2.TV200RuleSec2Rules.CheckProject (DRagLint.V200.RuleSec2.pas) ?, [drag-lint]DRagLint.V200.SqlRules.CheckTexts (DRagLint.V200.SqlRules.pas) ?, [drag-lint]DRagLint.V200.SqlRules.TFindingList.Add (DRagLint.V200.SqlRules.pas), [drag-lint]DRagLint.V200.SqlRules.TFindingList.Create (DRagLint.V200.SqlRules.pas) ?, [drag-lint]DRagLint.V200.SqlRules.TFindingList.ToArray (DRagLint.V200.SqlRules.pas) ?, [drag-lint]DRagLint.V200.SqlRules.TV200SqlRules.CheckDfm (DRagLint.V200.SqlRules.pas) ?, [drag-lint]DRagLint.V200.SqlRules.TV200SqlRules.CheckFile (DRagLint.V200.SqlRules.pas) ?, [drag-lint]DRagLint.V200.SqlRules.TV200SqlRules.CheckProject (DRagLint.V200.SqlRules.pas) ?, [drag-lint]DRagLint.V200.SqlRules.TV200SqlRules.CheckSqlFile (DRagLint.V200.SqlRules.pas) ?, [drag-lint]DRagLint.V200.SqlRules.Wanted (DRagLint.V200.SqlRules.pas) ?, [drag-lint]DRagLint.V210.ArgumentName.CheckArgumentName (DRagLint.V210.ArgumentName.pas) ?,
  /// [drag-lint]DRagLint.V210.Ast.TV210Unit.Finding (DRagLint.V210.Ast.pas) ?, [drag-lint]DRagLint.V210.Ast.V210Run (DRagLint.V210.Ast.pas) ?, [drag-lint]DRagLint.V210.BooleanEval.CheckBooleanEval (DRagLint.V210.BooleanEval.pas) ?, [drag-lint]DRagLint.V210.BugShape.Support.TBugShapeUnit.Finding (DRagLint.V210.BugShape.Support.pas) ?, [drag-lint]DRagLint.V210.BugShapes.TV210BugShapeRules.CheckFile (DRagLint.V210.BugShapes.pas) ?, [drag-lint]DRagLint.V210.BugShapes.TV210BugShapeRules.CheckProject (DRagLint.V210.BugShapes.pas) ?, [drag-lint]DRagLint.V210.CharRange.CheckCharRange (DRagLint.V210.CharRange.pas) ?, [drag-lint]DRagLint.V210.CursorRestore.CheckCursorRestore (DRagLint.V210.CursorRestore.pas) ?, [drag-lint]DRagLint.V210.DanglingElse.CheckDanglingElse (DRagLint.V210.DanglingElse.pas) ?, [drag-lint]DRagLint.V210.DataShapes.TV210DataShapeRules.CheckFile (DRagLint.V210.DataShapes.pas) ?,
  /// [drag-lint]DRagLint.V210.DataShapes.TV210DataShapeRules.CheckProject (DRagLint.V210.DataShapes.pas) ?, [drag-lint]DRagLint.V210.DocDeprecated.CheckDocDeprecated (DRagLint.V210.DocDeprecated.pas) ?, [drag-lint]DRagLint.V210.DroppedFresh.Scan (DRagLint.V210.DroppedFresh.pas) ?, [drag-lint]DRagLint.V210.DroppedFresh.TFreshScan.Run (DRagLint.V210.DroppedFresh.pas) ?, [drag-lint]DRagLint.V210.DroppedFresh.TV210DroppedFresh.CheckFile (DRagLint.V210.DroppedFresh.pas) ?, [drag-lint]DRagLint.V210.DuplicateKey.CheckDuplicateKey (DRagLint.V210.DuplicateKey.pas) ?, [drag-lint]DRagLint.V210.DuplicateKey.TListScan.Run (DRagLint.V210.DuplicateKey.pas) ?, [drag-lint]DRagLint.V210.EmptyMessage.CheckEmptyMessage (DRagLint.V210.EmptyMessage.pas) ?, [drag-lint]DRagLint.V210.EpsilonNoAbs.CheckEpsilonNoAbs (DRagLint.V210.EpsilonNoAbs.pas) ?, [drag-lint]DRagLint.V210.EqualsRules.CheckEqualsConstant (DRagLint.V210.EqualsRules.pas) ?,
  /// [drag-lint]DRagLint.V210.EqualsRules.CheckEqualsNoNil (DRagLint.V210.EqualsRules.pas) ?, [drag-lint]DRagLint.V210.EqualsRules.CheckEqualsUnrelated (DRagLint.V210.EqualsRules.pas) ?, [drag-lint]DRagLint.V210.EvalOrder.Scan (DRagLint.V210.EvalOrder.pas) ?, [drag-lint]DRagLint.V210.EvalOrder.TOrderScan.Report (DRagLint.V210.EvalOrder.pas) ?, [drag-lint]DRagLint.V210.EvalOrder.TV210EvalOrder.CheckFile (DRagLint.V210.EvalOrder.pas) ?, [drag-lint]DRagLint.V210.ExceptionFlow.CheckConversion (DRagLint.V210.ExceptionFlow.pas) ?, [drag-lint]DRagLint.V210.ExceptionFlow.CheckExceptionFlow (DRagLint.V210.ExceptionFlow.pas) ?, [drag-lint]DRagLint.V210.ExceptionFlow.CheckRaise (DRagLint.V210.ExceptionFlow.pas) ?, [drag-lint]DRagLint.V210.HidesRtl.AddNames (DRagLint.V210.HidesRtl.pas) ?, [drag-lint]DRagLint.V210.HidesRtl.CheckHidesRtl (DRagLint.V210.HidesRtl.pas) ?, [drag-lint]DRagLint.V210.HidesRtl.Walk (DRagLint.V210.HidesRtl.pas) ?,
  /// [drag-lint]DRagLint.V210.HResult.CheckCall (DRagLint.V210.HResult.pas) ?, [drag-lint]DRagLint.V210.HResult.CheckCompare (DRagLint.V210.HResult.pas) ?, [drag-lint]DRagLint.V210.HResult.Scan (DRagLint.V210.HResult.pas) ?, [drag-lint]DRagLint.V210.HResult.TV210HResult.CheckFile (DRagLint.V210.HResult.pas) ?, [drag-lint]DRagLint.V210.KeyRules.CheckMutableKey (DRagLint.V210.KeyRules.pas) ?, [drag-lint]DRagLint.V210.KeyRules.CheckRecordKey (DRagLint.V210.KeyRules.pas) ?, [drag-lint]DRagLint.V210.KeyRules.CheckSites (DRagLint.V210.KeyRules.pas) ?, [drag-lint]DRagLint.V210.LastError.Scan (DRagLint.V210.LastError.pas) ?, [drag-lint]DRagLint.V210.LastError.TV210LastError.CheckFile (DRagLint.V210.LastError.pas) ?, [drag-lint]DRagLint.V210.LockRules.TLockScan.Create (DRagLint.V210.LockRules.pas) ?, [drag-lint]DRagLint.V210.LockRules.TLockScan.Run (DRagLint.V210.LockRules.pas) ?, [drag-lint]DRagLint.V210.LockRules.TV210LockRules.CheckFile (DRagLint.V210.LockRules.pas) ?,
  /// [drag-lint]DRagLint.V210.LoopJumps.CheckLoopJumps (DRagLint.V210.LoopJumps.pas) ?, [drag-lint]DRagLint.V210.MinMaxConst.CheckMinMaxConst (DRagLint.V210.MinMaxConst.pas) ?, [drag-lint]DRagLint.V210.Modern.TV210ModernRules.CheckFile (DRagLint.V210.Modern.pas) ?, [drag-lint]DRagLint.V210.Modern.TV210ModernRules.CheckProject (DRagLint.V210.Modern.pas) ?, [drag-lint]DRagLint.V210.NestedComment.CheckNestedComment (DRagLint.V210.NestedComment.pas) ?, [drag-lint]DRagLint.V210.NilCheckOther.CheckNilCheckOther (DRagLint.V210.NilCheckOther.pas) ?, [drag-lint]DRagLint.V210.NotImplemented.Scan (DRagLint.V210.NotImplemented.pas) ?, [drag-lint]DRagLint.V210.NotImplemented.TV210NotImplemented.CheckFile (DRagLint.V210.NotImplemented.pas) ?, [drag-lint]DRagLint.V210.NumRules.TNumScan.CheckWithLocals (DRagLint.V210.NumRules.pas) ?, [drag-lint]DRagLint.V210.NumRules.TNumScan.Create (DRagLint.V210.NumRules.pas) ?, [drag-lint]DRagLint.V210.NumRules.TNumScan.Run (DRagLint.V210.NumRules.pas) ?,
  /// [drag-lint]DRagLint.V210.NumRules.TV210NumRules.CheckFile (DRagLint.V210.NumRules.pas) ?, [drag-lint]DRagLint.V210.OnlyReraises.CheckOnlyReraises (DRagLint.V210.OnlyReraises.pas) ?, [drag-lint]DRagLint.V210.OperandTwice.CheckOperandTwice (DRagLint.V210.OperandTwice.pas) ?, [drag-lint]DRagLint.V210.OwningCopy.CheckOwningCopy (DRagLint.V210.OwningCopy.pas) ?, [drag-lint]DRagLint.V210.PCharCompare.CheckPCharCompare (DRagLint.V210.PCharCompare.pas) ?, [drag-lint]DRagLint.V210.ReadOnlyWrite.CheckReadOnlyWrite (DRagLint.V210.ReadOnlyWrite.pas) ?, [drag-lint]DRagLint.V210.RecordBytes.CheckRawRecordWrite (DRagLint.V210.RecordBytes.pas) ?, [drag-lint]DRagLint.V210.RegexInLoop.Scan (DRagLint.V210.RegexInLoop.pas) ?, [drag-lint]DRagLint.V210.RegexInLoop.TV210RegexInLoop.CheckFile (DRagLint.V210.RegexInLoop.pas) ?, [drag-lint]DRagLint.V210.RepeatedWord.CheckRepeatedWord (DRagLint.V210.RepeatedWord.pas) ?,
  /// [drag-lint]DRagLint.V210.ReplaceNoEffect.CheckReplaceNoEffect (DRagLint.V210.ReplaceNoEffect.pas) ?, [drag-lint]DRagLint.V210.RootDelete.Scan (DRagLint.V210.RootDelete.pas) ?, [drag-lint]DRagLint.V210.RootDelete.TV210RootDelete.CheckFile (DRagLint.V210.RootDelete.pas) ?, [drag-lint]DRagLint.V210.SchemaRules.CheckScripts (DRagLint.V210.SchemaRules.pas) ?, [drag-lint]DRagLint.V210.SchemaRules.CheckTexts (DRagLint.V210.SchemaRules.pas) ?, [drag-lint]DRagLint.V210.SchemaRules.TFileTexts.Check (DRagLint.V210.SchemaRules.pas) ?, [drag-lint]DRagLint.V210.SchemaRules.TFileTexts.Convert (DRagLint.V210.SchemaRules.pas), [drag-lint]DRagLint.V210.SchemaRules.TV210SchemaRules.CheckDfm (DRagLint.V210.SchemaRules.pas) ?, [drag-lint]DRagLint.V210.SchemaRules.TV210SchemaRules.CheckFile (DRagLint.V210.SchemaRules.pas) ?, [drag-lint]DRagLint.V210.SchemaRules.TV210SchemaRules.CheckProject (DRagLint.V210.SchemaRules.pas) ?,
  /// [drag-lint]DRagLint.V210.SchemaRules.TV210SchemaRules.CheckSqlFile (DRagLint.V210.SchemaRules.pas) ?, [drag-lint]DRagLint.V210.SchemaRules.Wanted (DRagLint.V210.SchemaRules.pas) ?, [drag-lint]DRagLint.V210.SecretFiles.TSecretFileChecks.CheckSource (DRagLint.V210.SecretFiles.pas) ?, [drag-lint]DRagLint.V210.SecretFiles.TSecretFileChecks.ScanConfigFile (DRagLint.V210.SecretFiles.pas) ?, [drag-lint]DRagLint.V210.SecretFiles.TSecretFileChecks.ScanConfigText (DRagLint.V210.SecretFiles.pas), [drag-lint]DRagLint.V210.SecretFiles.TV210SecretFilesRules.CheckDfm (DRagLint.V210.SecretFiles.pas) ?, [drag-lint]DRagLint.V210.SecretFiles.TV210SecretFilesRules.CheckFile (DRagLint.V210.SecretFiles.pas) ?, [drag-lint]DRagLint.V210.SecretFiles.TV210SecretFilesRules.CheckProject (DRagLint.V210.SecretFiles.pas) ?, [drag-lint]DRagLint.V210.SecretFiles.TV210SecretFilesRules.CheckRawBytes (DRagLint.V210.SecretFiles.pas) ?, [drag-lint]DRagLint.V210.SelfNil.CheckSelfNil (DRagLint.V210.SelfNil.pas) ?,
  /// [drag-lint]DRagLint.V210.ThreadRules.TThreadChecks.Create (DRagLint.V210.ThreadRules.pas) ?, [drag-lint]DRagLint.V210.ThreadRules.TThreadChecks.Findings (DRagLint.V210.ThreadRules.pas) ?, [drag-lint]DRagLint.V210.ThreadRules.TV210ThreadRules.CheckFile (DRagLint.V210.ThreadRules.pas) ?, [drag-lint]DRagLint.V220.TypedRules2.CheckEnumSite (DRagLint.V220.TypedRules2.pas) ?, [drag-lint]DRagLint.V220.TypedRules2.CheckParamKind (DRagLint.V220.TypedRules2.pas) ?, [drag-lint]DRagLint.V220.TypedRules2.CheckParamValues (DRagLint.V220.TypedRules2.pas) ?, [drag-lint]DRagLint.V220.TypedRules2.Finding (DRagLint.V220.TypedRules2.pas), [drag-lint]DRagLint.V220.TypedRules2.TV220TypedRules2.CheckDfm (DRagLint.V220.TypedRules2.pas) ?, [drag-lint]DRagLint.V220.TypedRules2.TV220TypedRules2.CheckFile (DRagLint.V220.TypedRules2.pas) ?, [drag-lint]DRagLint.V220.TypedRules2.TV220TypedRules2.CheckProject (DRagLint.V220.TypedRules2.pas) ?,
  /// [drag-lint]DRagLint.V220.TypedRules2.TV220TypedRules2.CheckRawBytes (DRagLint.V220.TypedRules2.pas) ?, [drag-lint]DRagLint.V230.LabelFocus.TV230LabelFocusRules.CheckDfm (DRagLint.V230.LabelFocus.pas), [drag-lint]DRagLint.V230.NilNoLeave.CheckNilNoLeave (DRagLint.V230.NilNoLeave.pas) ?, [drag-lint]DRagLint.V260.BareReraise.CheckBareReraise (DRagLint.V260.BareReraise.pas) ?, [drag-lint]DRagLint.V260.CreateProcQuote.CheckCreateProcessUnquoted (DRagLint.V260.CreateProcQuote.pas) ?, [drag-lint]DRagLint.V260.EqualsOverload.CheckEqualsOverload (DRagLint.V260.EqualsOverload.pas) ?, [drag-lint]DRagLint.V260.IdAlias.CheckTypeAlias (DRagLint.V260.IdAlias.pas) ?, [drag-lint]DRagLint.V260.LockOnSelf.CheckLockOnShared (DRagLint.V260.LockOnSelf.pas) ?, [drag-lint]DRagLint.V270.BareFree.CheckBareFree (DRagLint.V270.BareFree.pas) ?, [drag-lint]DRagLint.V270.DocCref.CheckDocCref (DRagLint.V270.DocCref.pas) ?, [drag-lint]DRagLint.V270.DocCref.MakeFinding (DRagLint.V270.DocCref.pas),
  /// [drag-lint]DRagLint.V270.FieldNeverRead.CollectFieldWrittenNeverRead (DRagLint.V270.FieldNeverRead.pas) ?, [drag-lint]DRagLint.V270.FieldNeverRead.FindingOf (DRagLint.V270.FieldNeverRead.pas), [drag-lint]DRagLint.V270.MainDeadlock.MainThreadDeadlocks (DRagLint.V270.MainDeadlock.pas) ?, [drag-lint]DRagLint.V270.MainDeadlock.TDeadlockRun.Finding (DRagLint.V270.MainDeadlock.pas), [drag-lint]DRagLint.V270.MainDeadlock.TDeadlockRun.Run (DRagLint.V270.MainDeadlock.pas) ?, [drag-lint]DRagLint.V270.MemberHides.CheckBody (DRagLint.V270.MemberHides.pas) ?, [drag-lint]DRagLint.V270.MemberHides.CheckMemberHides (DRagLint.V270.MemberHides.pas) ?, [drag-lint]DRagLint.V270.NilUse.CheckNilUse (DRagLint.V270.NilUse.pas) ?, [drag-lint]DRagLint.V270.OverrideDefault.CollectOverrideChangesDefault (DRagLint.V270.OverrideDefault.pas) ?, [drag-lint]DRagLint.V270.OverrideDefault.TOverrideScan.Judge (DRagLint.V270.OverrideDefault.pas),
  /// [drag-lint]DRagLint.V270.PathRules.TV270PathRules.CheckProject (DRagLint.V270.PathRules.pas) ?, [drag-lint]DRagLint.V270.PropertyFields.CheckPropertyFields (DRagLint.V270.PropertyFields.pas) ?, [drag-lint]DRagLint.V270.ResetMisses.CollectResetMissesField (DRagLint.V270.ResetMisses.pas), [drag-lint]DRagLint.V270.Support.NotRunFinding (DRagLint.V270.Support.pas), [drag-lint]DRagLint.V270.TxDialog.DialogsInsideTransactions (DRagLint.V270.TxDialog.pas) ?, [drag-lint]DRagLint.V270.TxDialog.TTxRun.Run (DRagLint.V270.TxDialog.pas), [drag-lint]DRagLint.V270.UiWait.TUiWaitRun.Run (DRagLint.V270.UiWait.pas) ?, [drag-lint]DRagLint.V270.UiWait.TUiWaitRun.Search (DRagLint.V270.UiWait.pas), [drag-lint]DRagLint.V270.UiWait.UiHandlersThatWait (DRagLint.V270.UiWait.pas) ?, [drag-lint]DRagLint.V280.DroppedRtl.CheckDroppedRtl (DRagLint.V280.DroppedRtl.pas) ?, [drag-lint]DRagLint.V280.FontFiles.CheckCompiledScripts (DRagLint.V280.FontFiles.pas) ?,
  /// [drag-lint]DRagLint.V280.FontFiles.CheckDirective (DRagLint.V280.FontFiles.pas) ?, [drag-lint]DRagLint.V280.FontFiles.CheckLines (DRagLint.V280.FontFiles.pas) ?, [drag-lint]DRagLint.V280.FontFiles.CheckLoads (DRagLint.V280.FontFiles.pas) ?, [drag-lint]DRagLint.V280.FontFiles.CheckScriptOfResources (DRagLint.V280.FontFiles.pas) ?, [drag-lint]DRagLint.V280.FontFiles.TShipped.Finding (DRagLint.V280.FontFiles.pas), [drag-lint]DRagLint.V280.FontFiles.TV280FontFileRules.CheckFile (DRagLint.V280.FontFiles.pas) ?, [drag-lint]DRagLint.V280.FontFiles.TV280FontFileRules.CheckProject (DRagLint.V280.FontFiles.pas) ?, [drag-lint]DRagLint.V280.FontRules.FindingAt (DRagLint.V280.FontRules.pas), [drag-lint]DRagLint.V280.FontRules.TV280FontRules.CheckFile (DRagLint.V280.FontRules.pas) ?, [drag-lint]DRagLint.V280.StartValue.CheckStartValue (DRagLint.V280.StartValue.pas) ?, [drag-lint]DRagLint.V280.StartValue.CheckStatement (DRagLint.V280.StartValue.pas),
  /// [drag-lint]DRagLint.V290.DprForms.TV290DprForms.CheckFile (DRagLint.V290.DprForms.pas) ?, [drag-lint]DRagLint.V290.DprForms.TV290DprForms.CheckFile.At (DRagLint.V290.DprForms.pas), [drag-lint]DRagLint.V290.LocalHides.CheckHidesUnitName (DRagLint.V290.LocalHides.pas), [drag-lint]DRagLint.V290.LocalOutParam.CheckVarCouldBeOut (DRagLint.V290.LocalOutParam.pas), [drag-lint]DRagLint.V290.LocalOwnUnit.CheckUsedOnlyHere (DRagLint.V290.LocalOwnUnit.pas) ?, [drag-lint]DRagLint.V290.LocalOwnUnit.FindingOf (DRagLint.V290.LocalOwnUnit.pas), [drag-lint]DRagLint.V290.LocalOwnUnit.KeptBySiblings (DRagLint.V290.LocalOwnUnit.pas) ?, [drag-lint]DRagLint.V290.LocalRules.TV290LocalRules.CheckFile (DRagLint.V290.LocalRules.pas) ?, [drag-lint]DRagLint.V290.LocalRules.TV290LocalRules.CheckProject (DRagLint.V290.LocalRules.pas) ?, [drag-lint]DRagLint.V290.LocalShapes.CheckCallTwice (DRagLint.V290.LocalShapes.pas) ?,
  /// [drag-lint]DRagLint.V290.LocalShapes.CheckInlineTooLate (DRagLint.V290.LocalShapes.pas) ?, [drag-lint]DRagLint.V290.LocalShapes.CheckMixedAndOr (DRagLint.V290.LocalShapes.pas) ?, [drag-lint]DRagLint.V290.LocalWarnOff.CheckWarnLeftOff (DRagLint.V290.LocalWarnOff.pas), [drag-lint]DRagLint.V290.NewaActiveData.CheckActiveData (DRagLint.V290.NewaActiveData.pas) ?, [drag-lint]DRagLint.V290.NewaActiveData.FindingOf (DRagLint.V290.NewaActiveData.pas), [drag-lint]DRagLint.V290.NewaRules.TV290NewaRules.CheckDfm (DRagLint.V290.NewaRules.pas) ?, [drag-lint]DRagLint.V290.NewaRules.TV290NewaRules.CheckProject (DRagLint.V290.NewaRules.pas) ?, [drag-lint]DRagLint.V290.NewaSameValue.CheckSameValues (DRagLint.V290.NewaSameValue.pas) ?, [drag-lint]DRagLint.V290.NewaSameValue.FindingOf (DRagLint.V290.NewaSameValue.pas), [drag-lint]DRagLint.V290.NewaUnusedResult.CheckUnusedResults (DRagLint.V290.NewaUnusedResult.pas) ?,
  /// [drag-lint]DRagLint.V290.NewaUnusedResult.FindingOf (DRagLint.V290.NewaUnusedResult.pas), [drag-lint]DRagLint.V290.NewbComment.CheckCommentMembers (DRagLint.V290.NewbComment.pas), [drag-lint]DRagLint.V290.NewbLockIo.IoUnderLock (DRagLint.V290.NewbLockIo.pas) ?, [drag-lint]DRagLint.V290.NewbLockIo.TLockIoRun.Report (DRagLint.V290.NewbLockIo.pas), [drag-lint]DRagLint.V290.NewbLockIo.TLockIoRun.Run (DRagLint.V290.NewbLockIo.pas) ?, [drag-lint]DRagLint.V290.NewbRules.TV290NewbRules.CheckFile (DRagLint.V290.NewbRules.pas) ?, [drag-lint]DRagLint.V290.NewbRules.TV290NewbRules.CheckProject (DRagLint.V290.NewbRules.pas) ?, [drag-lint]DRagLint.V290.NewbUiIo.IoInFrequentEvents (DRagLint.V290.NewbUiIo.pas) ?, [drag-lint]DRagLint.V290.NewbUiIo.TUiIoRun.Look (DRagLint.V290.NewbUiIo.pas), [drag-lint]DRagLint.V290.NewbUiIo.TUiIoRun.Run (DRagLint.V290.NewbUiIo.pas) ?, [drag-lint]DRagLint.V290.OtherShapes.CheckFreedBeforeRaise (DRagLint.V290.OtherShapes.pas) ?,
  /// [drag-lint]DRagLint.V290.OtherShapes.CheckPlainExit (DRagLint.V290.OtherShapes.pas) ?, [drag-lint]DRagLint.V290.OtherShapes.TV290OtherShapes.CheckFile (DRagLint.V290.OtherShapes.pas) ?, [drag-lint]DRagLint.V290.ProofCallback.CallbacksThatRaise (DRagLint.V290.ProofCallback.pas) ?, [drag-lint]DRagLint.V290.ProofCallback.TCallbackRun.Run (DRagLint.V290.ProofCallback.pas) ?, [drag-lint]DRagLint.V290.ProofCallback.TCallbackRun.Search (DRagLint.V290.ProofCallback.pas), [drag-lint]DRagLint.V290.ProofCtorOrder.OverridesThatReadTooEarly (DRagLint.V290.ProofCtorOrder.pas) ?, [drag-lint]DRagLint.V290.ProofCtorOrder.TCtorOrderRun.Create (DRagLint.V290.ProofCtorOrder.pas) ?, [drag-lint]DRagLint.V290.ProofCtorOrder.TCtorOrderRun.ReportReads (DRagLint.V290.ProofCtorOrder.pas), [drag-lint]DRagLint.V290.ProofCtorOrder.TCtorOrderRun.Run (DRagLint.V290.ProofCtorOrder.pas) ?, [drag-lint]DRagLint.V290.ProofDataset.DatasetLoopsOnScreen (DRagLint.V290.ProofDataset.pas) ?,
  /// [drag-lint]DRagLint.V290.ProofDataset.TDatasetLoopRun.Create (DRagLint.V290.ProofDataset.pas) ?, [drag-lint]DRagLint.V290.ProofDataset.TDatasetLoopRun.ReadLoops (DRagLint.V290.ProofDataset.pas), [drag-lint]DRagLint.V290.ProofDataset.TDatasetLoopRun.Run (DRagLint.V290.ProofDataset.pas) ?, [drag-lint]DRagLint.V290.ProofRules.TV290ProofRules.CheckFile (DRagLint.V290.ProofRules.pas) ?, [drag-lint]DRagLint.V290.ProofRules.TV290ProofRules.CheckProject (DRagLint.V290.ProofRules.pas) ?, [drag-lint]DRagLint.V290.ProofShapes.CheckEmptyAtStart (DRagLint.V290.ProofShapes.pas) ?, [drag-lint]DRagLint.V290.ProofShapes.CheckNestedOnly (DRagLint.V290.ProofShapes.pas) ?, [drag-lint]DRagLint.V290.ProofShapes.CheckNoResultType (DRagLint.V290.ProofShapes.pas) ?, [drag-lint]DRagLint.V290.SilentShapes.CheckLateCreate (DRagLint.V290.SilentShapes.pas) ?, [drag-lint]DRagLint.V290.SilentShapes.CheckNamedMask (DRagLint.V290.SilentShapes.pas) ?,
  /// [drag-lint]DRagLint.V290.SilentShapes.CheckNativeResult (DRagLint.V290.SilentShapes.pas) ?, [drag-lint]DRagLint.V290.SilentShapes.CheckNumberAsAddress (DRagLint.V290.SilentShapes.pas) ?, [drag-lint]DRagLint.V290.SilentShapes.CheckPosLocal (DRagLint.V290.SilentShapes.pas) ?, [drag-lint]DRagLint.V290.SilentShapes.CheckWhileCount (DRagLint.V290.SilentShapes.pas) ?, [drag-lint]DRagLint.V290.SilentShapes.TV290SilentShapes.CheckFile (DRagLint.V290.SilentShapes.pas) ?, [drag-lint]DRagLint.V290.TickCount.CheckTickCount (DRagLint.V290.TickCount.pas) ?, [drag-lint]DRagLint.V290.TickCount.TTickScan.Create (DRagLint.V290.TickCount.pas) ?, [drag-lint]DRagLint.V290.TickCount.TTickScan.Run (DRagLint.V290.TickCount.pas) ?, [drag-lint]DRagLint.V300.CodePageText.CodePageLiterals (DRagLint.V300.CodePageText.pas), [drag-lint]DRagLint.V300.DatasetReenter.DatasetEventsThatReenter (DRagLint.V300.DatasetReenter.pas) ?,
  /// [drag-lint]DRagLint.V300.DatasetReenter.TReenterRun.Look (DRagLint.V300.DatasetReenter.pas), [drag-lint]DRagLint.V300.DatasetReenter.TReenterRun.Run (DRagLint.V300.DatasetReenter.pas) ?, [drag-lint]DRagLint.V300.FormComment.FormComments (DRagLint.V300.FormComment.pas), [drag-lint]DRagLint.V300.OwnFaults.TV300OwnFaultRules.CheckProject (DRagLint.V300.OwnFaults.pas) ?, [drag-lint]DRagLint.V300.OwnFaults.TV300OwnFaultRules.CheckRawBytes (DRagLint.V300.OwnFaults.pas) ?, [drag-lint]DRagLint.V300.QueuedWindow.TQueuedWindowRun.Run (DRagLint.V300.QueuedWindow.pas), [drag-lint]DRagLint.V300.QueuedWindow.WindowsInQueuedCode (DRagLint.V300.QueuedWindow.pas) ?, [drag-lint]DRagLint.V300.RecordResult.RecordResultsNotSet (DRagLint.V300.RecordResult.pas) ?, [drag-lint]DRagLint.V300.RecordResult.TRecordResultRun.Look (DRagLint.V300.RecordResult.pas) ?, [drag-lint]DRagLint.V300.RecordResult.TRecordResultRun.Report (DRagLint.V300.RecordResult.pas),
  /// [drag-lint]DRagLint.V300.RecordResult.TRecordResultRun.Run (DRagLint.V300.RecordResult.pas) ?, [drag-lint]DRagLint.V300.RegexPerCall.FindingOf (DRagLint.V300.RegexPerCall.pas), [drag-lint]DRagLint.V300.RegexPerCall.RegexesCompiledPerCall (DRagLint.V300.RegexPerCall.pas) ?, [drag-lint]DRagLint.V300.StyleCode.Scan (DRagLint.V300.StyleCode.pas) ?, [drag-lint]DRagLint.V300.StyleCode.TCodeCheck.CheckControls (DRagLint.V300.StyleCode.pas), [drag-lint]DRagLint.V300.StyleCode.TCodeCheck.Create (DRagLint.V300.StyleCode.pas) ?, [drag-lint]DRagLint.V300.StyleCode.TV300StyleCodeRules.CheckFile (DRagLint.V300.StyleCode.pas) ?, [drag-lint]DRagLint.V300.VisualCut.TProjectCheck.CheckForm (DRagLint.V300.VisualCut.pas), [drag-lint]DRagLint.V300.VisualCut.TProjectCheck.Create (DRagLint.V300.VisualCut.pas) ?, [drag-lint]DRagLint.V300.VisualCut.TProjectCheck.Run (DRagLint.V300.VisualCut.pas) ?, [drag-lint]DRagLint.V300.VisualCut.TV300VisualCutRules.CheckProject (DRagLint.V300.VisualCut.pas) ?,
  /// [drag-lint]DRagLint.V300.VisualIdeas.TCheck.Add (DRagLint.V300.VisualIdeas.pas), [drag-lint]DRagLint.V300.VisualIdeas.TCheck.Create (DRagLint.V300.VisualIdeas.pas) ?, [drag-lint]DRagLint.V300.VisualIdeas.TCheck.Run (DRagLint.V300.VisualIdeas.pas) ?, [drag-lint]DRagLint.V300.VisualIdeas.TV300VisualIdeasRules.CheckProject (DRagLint.V300.VisualIdeas.pas) ?, [drag-lint]DRagLint.V300.VisualOutside.TOutsideCheck.Run (DRagLint.V300.VisualOutside.pas), [drag-lint]DRagLint.V300.VisualOutside.TV300VisualOutsideRules.CheckProject (DRagLint.V300.VisualOutside.pas) ?, [drag-lint]DRagLint.V300.VisualOverlap.TCheck.Add (DRagLint.V300.VisualOverlap.pas), [drag-lint]DRagLint.V300.VisualOverlap.TCheck.Run (DRagLint.V300.VisualOverlap.pas) ?, [drag-lint]DRagLint.V300.VisualOverlap.TV300VisualOverlapRules.CheckProject (DRagLint.V300.VisualOverlap.pas) ?, [drag-lint]DRagLint.V311.AssignGaps.AssignsThatMissProperty (DRagLint.V311.AssignGaps.pas) ?,
  /// [drag-lint]DRagLint.V311.AssignGaps.TGapRun.Look (DRagLint.V311.AssignGaps.pas) ?, [drag-lint]DRagLint.V311.AssignGaps.TGapRun.Run (DRagLint.V311.AssignGaps.pas) ?, [drag-lint]DRagLint.V311.ClassMembers.TClassMembers.Finding (DRagLint.V311.ClassMembers.pas), [drag-lint]DRagLint.V311.DatasetFields.TFieldRun.Add (DRagLint.V311.DatasetFields.pas), [drag-lint]DRagLint.V311.DatasetFields.TFieldRun.Create (DRagLint.V311.DatasetFields.pas) ?, [drag-lint]DRagLint.V311.DatasetFields.TFieldRun.Run (DRagLint.V311.DatasetFields.pas) ?, [drag-lint]DRagLint.V311.DatasetFields.UnknownFieldFindings (DRagLint.V311.DatasetFields.pas) ?, [drag-lint]DRagLint.V311.FaultRules.TFaultCheck.Add (DRagLint.V311.FaultRules.pas), [drag-lint]DRagLint.V311.FaultRules.TFaultCheck.Create (DRagLint.V311.FaultRules.pas) ?, [drag-lint]DRagLint.V311.FaultRules.TFaultCheck.Run (DRagLint.V311.FaultRules.pas) ?, [drag-lint]DRagLint.V311.FaultRules.TV311FaultRules.CheckProject (DRagLint.V311.FaultRules.pas) ?,
  /// [drag-lint]DRagLint.V311.FileAndRegistry.CheckUse (DRagLint.V311.FileAndRegistry.pas) ?, [drag-lint]DRagLint.V311.FileAndRegistry.ScanReadLocksFile (DRagLint.V311.FileAndRegistry.pas) ?, [drag-lint]DRagLint.V311.FileAndRegistry.ScanRegistryRead (DRagLint.V311.FileAndRegistry.pas) ?, [drag-lint]DRagLint.V311.MessageRules.TMessageCheck.Create (DRagLint.V311.MessageRules.pas) ?, [drag-lint]DRagLint.V311.MessageRules.TMessageCheck.Report (DRagLint.V311.MessageRules.pas), [drag-lint]DRagLint.V311.MessageRules.TMessageCheck.Run (DRagLint.V311.MessageRules.pas) ?, [drag-lint]DRagLint.V311.MessageRules.TV311MessageRules.CheckProject (DRagLint.V311.MessageRules.pas) ?, [drag-lint]DRagLint.V311.OwnedProperty.PropertiesThatReplaceOwned (DRagLint.V311.OwnedProperty.pas) ?, [drag-lint]DRagLint.V311.OwnedProperty.TOwnedRun.Create (DRagLint.V311.OwnedProperty.pas) ?, [drag-lint]DRagLint.V311.OwnedProperty.TOwnedRun.IsReported (DRagLint.V311.OwnedProperty.pas) ?,
  /// [drag-lint]DRagLint.V311.OwnedProperty.TOwnedRun.Run (DRagLint.V311.OwnedProperty.pas) ?, [drag-lint]DRagLint.V311.ProcessHandles.ScanProcessHandles (DRagLint.V311.ProcessHandles.pas) ?, [drag-lint]DRagLint.V311.ResultTests.ScanCountTests (DRagLint.V311.ResultTests.pas) ?, [drag-lint]DRagLint.V311.ResultTests.ScanHandleTests (DRagLint.V311.ResultTests.pas) ?, [drag-lint]DRagLint.V311.ResultTests.ScanIndexTests (DRagLint.V311.ResultTests.pas) ?, [drag-lint]DRagLint.V311.ResultTests.ScanKeyStates (DRagLint.V311.ResultTests.pas) ?, [drag-lint]DRagLint.V311.ScanRules.TV311ScanRules.CheckProject (DRagLint.V311.ScanRules.pas) ?, [drag-lint]DRagLint.V311.SelfCopy.CopiesToItself (DRagLint.V311.SelfCopy.pas) ?, [drag-lint]DRagLint.V311.SelfCopy.TSelfRun.Run (DRagLint.V311.SelfCopy.pas) ?, [drag-lint]DRagLint.V311.SilentEvent.EventsNeverFired (DRagLint.V311.SilentEvent.pas) ?, [drag-lint]DRagLint.V311.SilentEvent.TSilentRun.Run (DRagLint.V311.SilentEvent.pas) ?,
  /// [drag-lint]DRagLint.V311.StyleRule.TStyleRule.Findings (DRagLint.V311.StyleRule.pas), [drag-lint]DRagLint.V311.SwappedArguments.ArgumentsInSwappedOrder (DRagLint.V311.SwappedArguments.pas) ?, [drag-lint]DRagLint.V311.SystemCalls.TV311SystemCallRules.CheckFile (DRagLint.V311.SystemCalls.pas) ?, [drag-lint]DRagLint.V311.UiRules.TUiCheck.Add (DRagLint.V311.UiRules.pas), [drag-lint]DRagLint.V311.UiRules.TUiCheck.Create (DRagLint.V311.UiRules.pas) ?, [drag-lint]DRagLint.V311.UiRules.TUiCheck.Run (DRagLint.V311.UiRules.pas) ?, [drag-lint]DRagLint.V311.UiRules.TV311UiRules.CheckProject (DRagLint.V311.UiRules.pas) ?, [drag-lint]DRagLint.V311.UiRulesB.TUiCheckB.Add (DRagLint.V311.UiRulesB.pas), [drag-lint]DRagLint.V311.UiRulesB.TUiCheckB.Create (DRagLint.V311.UiRulesB.pas) ?, [drag-lint]DRagLint.V311.UiRulesB.TUiCheckB.Run (DRagLint.V311.UiRulesB.pas) ?, [drag-lint]DRagLint.V311.UiRulesB.TV311UiRulesB.CheckProject (DRagLint.V311.UiRulesB.pas) ?,
  /// [drag-lint]DRagLint.V311.WordingRules.TV311WordingRules.CheckProject (DRagLint.V311.WordingRules.pas) ?, [drag-lint]DRagLint.V311.WordingRules.TWordingCheck.Create (DRagLint.V311.WordingRules.pas) ?, [drag-lint]DRagLint.V311.WordingRules.TWordingCheck.Report (DRagLint.V311.WordingRules.pas), [drag-lint]DRagLint.V311.WordingRules.TWordingCheck.Run (DRagLint.V311.WordingRules.pas) ?, [drag-lint]DRagLint.V312.FontSizeRules.TCheck.Add (DRagLint.V312.FontSizeRules.pas), [drag-lint]DRagLint.V312.FontSizeRules.TCheck.Create (DRagLint.V312.FontSizeRules.pas) ?, [drag-lint]DRagLint.V312.FontSizeRules.TCheck.Run (DRagLint.V312.FontSizeRules.pas) ?, [drag-lint]DRagLint.V312.FontSizeRules.TV312FontSizeRules.CheckProject (DRagLint.V312.FontSizeRules.pas) ?, [drag-lint]DRagLint.V312.StyleProof.DefaultIndexVerdict (DRagLint.V312.StyleProof.pas) ?, [drag-lint]DRagLint.V312.StyleProof.NegationIsBoolean (DRagLint.V312.StyleProof.pas) ?,
  /// [drag-lint]DRagLint.V312.TypedSql.TTypedSqlCheck.Create (DRagLint.V312.TypedSql.pas) ?, [drag-lint]DRagLint.V312.TypedSql.TTypedSqlCheck.Report (DRagLint.V312.TypedSql.pas), [drag-lint]DRagLint.V312.TypedSql.TTypedSqlCheck.Run (DRagLint.V312.TypedSql.pas) ?, [drag-lint]DRagLint.V312.TypedSql.TV312TypedSqlRules.CheckFile (DRagLint.V312.TypedSql.pas) ?, [drag-lint]V164.DI.Ast.TDiAstChecks.Check (V164.DI.Ast.pas) ?, [drag-lint]V164.DI.Ast.TDiBuildOrder.Create (V164.DI.Ast.pas) ?, [drag-lint]V164.DI.Ast.TDiBuildOrder.Run (V164.DI.Ast.pas) ?, [drag-lint]V164.DI.Ast.TDiRun.Create (V164.DI.Ast.pas) ?, [drag-lint]V164.DI.Ast.TDiRun.Run (V164.DI.Ast.pas) ?, [drag-lint]V164.DI.Ast.TV164DiAstRules.CheckDfm (V164.DI.Ast.pas) ?, [drag-lint]V164.DI.Ast.TV164DiAstRules.CheckFile (V164.DI.Ast.pas) ?, [drag-lint]V164.DI.Ast.TV164DiAstRules.CheckProject (V164.DI.Ast.pas) ?, [drag-lint]V164.DI.Ast.TV164DiAstRules.CheckRawBytes (V164.DI.Ast.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.ChangedSince, [drag-lint]DRagLint.CLI.DocExamples, [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.CLI.EdgeMode, [drag-lint]DRagLint.CLI.IndexRules, [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.LintJobs, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.OldPrograms, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.CLI.TeamExport, [drag-lint]DRagLint.Core.Interfaces, [dclDragLintWizard,drag-lint]DRagLint.Core.Model, [drag-lint]DRagLint.Core.Notices, [drag-lint]DRagLint.Diagnostics.AstChecks, [drag-lint]DRagLint.Diagnostics.BoundsNilChecks, [drag-lint]DRagLint.Diagnostics.CloneChecks, [drag-lint]DRagLint.Diagnostics.ConcurrencyChecks, [drag-lint]DRagLint.Diagnostics.ControlFlowChecks, [drag-lint]DRagLint.Diagnostics.DeadCodeChecks, [drag-lint]DRagLint.Diagnostics.DeclChecks, [drag-lint]DRagLint.Diagnostics.DeclParityChecks, [drag-lint]DRagLint.Diagnostics.DisallowedChecks,
  /// [drag-lint]DRagLint.Diagnostics.EnumOrdinalCast, [drag-lint]DRagLint.Diagnostics.ExceptionThreadChecks, [drag-lint]DRagLint.Diagnostics.ExprChecks, [drag-lint]DRagLint.Diagnostics.FlowChecks, [drag-lint]DRagLint.Diagnostics.FreedUse, [drag-lint]DRagLint.Diagnostics.LifetimeShapeChecks, [drag-lint]DRagLint.Diagnostics.ModernizeChecks, [drag-lint]DRagLint.Diagnostics.NamingChecks, [drag-lint]DRagLint.Diagnostics.OncePerCause, [drag-lint]DRagLint.Diagnostics.OwnershipChecks, [drag-lint]DRagLint.Diagnostics.ParityExtChecks, [drag-lint]DRagLint.Diagnostics.PpChecks, [drag-lint]DRagLint.Diagnostics.SizeChecks, [drag-lint]DRagLint.Doc.ExampleCheck, [drag-lint]DRagLint.Fix.Decl, [drag-lint]DRagLint.Fix.DeclParity, [drag-lint]DRagLint.Fix.Expr, [drag-lint]DRagLint.Fix.Hygiene, [drag-lint]DRagLint.Fix.ProjectWide, [drag-lint]DRagLint.Fix.Shape, [drag-lint]DRagLint.Fix.Stmt, [drag-lint]DRagLint.Fix.Store, [drag-lint]DRagLint.Fix.Templates, [drag-lint]DRagLint.Fix.V151.Legacy,
  /// [drag-lint]DRagLint.Fix.V151.TYP, [drag-lint]DRagLint.Fix.V152.PTW, [drag-lint]DRagLint.Fix.V152.XCONST, [drag-lint]DRagLint.Fix.V165.RCA, [drag-lint]DRagLint.Fix.V165.RCD, [drag-lint]DRagLint.Fix.V166.AFA, [drag-lint]DRagLint.Fix.V166.AFB, [drag-lint]DRagLint.Fix.V167.RCF1, [drag-lint]DRagLint.Fix.V167.RCF2, [drag-lint]DRagLint.Fix.V167.RCF3, [drag-lint]DRagLint.Fix.V168.SCA, [drag-lint]DRagLint.Fix.V210.Modern, [drag-lint]DRagLint.Fix.V312.Style, [drag-lint]DRagLint.Lint.AncestorNotInProject, [drag-lint]DRagLint.Lint.Autofix, [drag-lint]DRagLint.Lint.Baseline, [drag-lint]DRagLint.Lint.ClassMetrics, [drag-lint]DRagLint.Lint.CommentBlock, [drag-lint]DRagLint.Lint.DataClump, [drag-lint]DRagLint.Lint.DataModuleFormGlobal, [drag-lint]DRagLint.Lint.DfmLoad, [drag-lint]DRagLint.Lint.DocRules, [drag-lint]DRagLint.Lint.EffectRules, [drag-lint]DRagLint.Lint.EnumOrdinalPersisted, [drag-lint]DRagLint.Lint.FixPlace, [drag-lint]DRagLint.Lint.FixPlaceNotes, [drag-lint]DRagLint.Lint.FixProof,
  /// [drag-lint]DRagLint.Lint.FixTier, [drag-lint]DRagLint.Lint.FixUsesOrder, [drag-lint]DRagLint.Lint.FormatSettingsWrites, [drag-lint]DRagLint.Lint.HouseStyle, [drag-lint]DRagLint.Lint.IfdefUndefined, [drag-lint]DRagLint.Lint.IncludeCycleRules, [drag-lint]DRagLint.Lint.IndexRule, [drag-lint]DRagLint.Lint.IndexRuleRun, [drag-lint]DRagLint.Lint.InitSections, [drag-lint]DRagLint.Lint.Linter, [drag-lint]DRagLint.Lint.LookupSourceFiltered, [drag-lint]DRagLint.Lint.MissingUses, [drag-lint]DRagLint.Lint.OpaqueToAnalysis, [drag-lint]DRagLint.Lint.ParamTooWide, [drag-lint]DRagLint.Lint.PlatformDivergent, [drag-lint]DRagLint.Lint.ProjectChecks, [drag-lint]DRagLint.Lint.ProjectRules, [drag-lint]DRagLint.Lint.QueryRules, [drag-lint]DRagLint.Lint.ReadNeverAssigned, [drag-lint]DRagLint.Lint.RefTypeRules, [drag-lint]DRagLint.Lint.RepairTime, [drag-lint]DRagLint.Lint.RttiRules, [drag-lint]DRagLint.Lint.RuleCache, [drag-lint]DRagLint.Lint.RuleGuard, [drag-lint]DRagLint.Lint.ScanShard,
  /// [drag-lint]DRagLint.Lint.SchemaRules, [drag-lint]DRagLint.Lint.SpeculativeGenerality, [drag-lint]DRagLint.Lint.Supersede, [drag-lint]DRagLint.Lint.TaintRules, [drag-lint]DRagLint.Lint.UnusedEnumValue, [drag-lint]DRagLint.Lint.UnusedGlobal, [drag-lint]DRagLint.Lint.UsesCertainty, [drag-lint]DRagLint.LSP.Completion, [drag-lint]DRagLint.LSP.Server, [drag-lint]DRagLint.LSP.UsesOnSave, [drag-lint]DRagLint.MCP.CliTools, [drag-lint]DRagLint.MCP.Server, [drag-lint]DRagLint.Output.ExitCode, [drag-lint]DRagLint.Output.Sarif, [drag-lint]DRagLint.Query.ScmFind, [drag-lint]DRagLint.Refactor.LazyInit, [drag-lint]DRagLint.Refactor.MultiProjectRename, [drag-lint]DRagLint.Refactor.NamingFix, [drag-lint]DRagLint.Report.CodeLists, [drag-lint]DRagLint.V151.Api, [drag-lint]DRagLint.V151.APP, [drag-lint]DRagLint.V151.APP.Support, [drag-lint]DRagLint.V151.CMP, [drag-lint]DRagLint.V151.CMP.Support, [drag-lint]DRagLint.V151.DFMA, [drag-lint]DRagLint.V151.DFMA.Support, [drag-lint]DRagLint.V151.DFMB,
  /// [drag-lint]DRagLint.V151.DFMB.Support, [drag-lint]DRagLint.V151.Dispatch, [drag-lint]DRagLint.V151.DS, [drag-lint]DRagLint.V151.DS.Support, [drag-lint]DRagLint.V151.EXC, [drag-lint]DRagLint.V151.EXC.Support, [drag-lint]DRagLint.V151.MEM, [drag-lint]DRagLint.V151.MEM.Support, [drag-lint]DRagLint.V151.OO, [drag-lint]DRagLint.V151.OO.Support, [drag-lint]DRagLint.V151.RTLCOLL, [drag-lint]DRagLint.V151.RTLSTR, [drag-lint]DRagLint.V151.STY, [drag-lint]DRagLint.V151.THRA, [drag-lint]DRagLint.V151.THRA.Support, [drag-lint]DRagLint.V151.THRB, [drag-lint]DRagLint.V151.THRB.Support, [drag-lint]DRagLint.V151.TXT, [drag-lint]DRagLint.V151.TXT.Support, [drag-lint]DRagLint.V151.TYP, [drag-lint]DRagLint.V151.TYP.Support, [drag-lint]DRagLint.V152.APP2, [drag-lint]DRagLint.V152.APP2.Support, [drag-lint]DRagLint.V152.ATLA, [drag-lint]DRagLint.V152.ATLA.Support, [drag-lint]DRagLint.V152.ATLB, [drag-lint]DRagLint.V152.ATLB.Support, [drag-lint]DRagLint.V152.DEFAULTS, [drag-lint]DRagLint.V152.DOCPOL,
  /// [drag-lint]DRagLint.V152.FPS, [drag-lint]DRagLint.V152.PROJ2, [drag-lint]DRagLint.V152.PROJ2.Support, [drag-lint]DRagLint.V152.PTW, [drag-lint]DRagLint.V152.RTTI5, [drag-lint]DRagLint.V152.UNCONN, [drag-lint]DRagLint.V152.XCONST, [drag-lint]DRagLint.V154.DFM, [drag-lint]DRagLint.V154.EXPR, [drag-lint]DRagLint.V154.EXPR.Decided, [drag-lint]DRagLint.V154.EXPR.Support, [drag-lint]DRagLint.V154.FLOW, [drag-lint]DRagLint.V154.FLOW.Support, [drag-lint]DRagLint.V154.SCHEMA, [drag-lint]DRagLint.V154.SCHEMA.Support, [drag-lint]DRagLint.V154.SQL, [drag-lint]DRagLint.V154.SQL.Support, [drag-lint]DRagLint.V156.DFMR, [drag-lint]DRagLint.V156.FACTA, [drag-lint]DRagLint.V156.FACTA.Support, [drag-lint]DRagLint.V156.G32, [drag-lint]DRagLint.V156.G32.Support, [drag-lint]DRagLint.V156.MEMA, [drag-lint]DRagLint.V156.MEMA.Support, [drag-lint]DRagLint.V156.MEMB, [drag-lint]DRagLint.V156.MEMB.Support, [drag-lint]DRagLint.V156.OOA1, [drag-lint]DRagLint.V156.OOA1.Support, [drag-lint]DRagLint.V156.OOA2,
  /// [drag-lint]DRagLint.V156.OOA2.Support, [drag-lint]DRagLint.V156.OOB1, [drag-lint]DRagLint.V156.OOB1.Support, [drag-lint]DRagLint.V156.OOB2, [drag-lint]DRagLint.V156.OOB2.Support, [drag-lint]DRagLint.V156.TAINTEXC, [drag-lint]DRagLint.V156.THR, [drag-lint]DRagLint.V156.THR.Support, [drag-lint]DRagLint.V163.SMELL, [drag-lint]DRagLint.V163.SMELL.Support, [drag-lint]DRagLint.V164.DI.Project, [drag-lint]DRagLint.V164.EnumCand, [drag-lint]DRagLint.V164.NOUI, [drag-lint]DRagLint.V164.NOUI.Support, [drag-lint]DRagLint.V164.REPO.Dfm, [drag-lint]DRagLint.V164.REPO.Lookup, [drag-lint]DRagLint.V164.Sonar, [drag-lint]DRagLint.V165.DivZeroFlow, [drag-lint]DRagLint.V165.EnumRules, [drag-lint]DRagLint.V165.RCA, [drag-lint]DRagLint.V165.RCB, [drag-lint]DRagLint.V165.RCC, [drag-lint]DRagLint.V165.RCD, [drag-lint]DRagLint.V165.REPO.Ext, [drag-lint]DRagLint.V165.REPO.Ext2, [drag-lint]DRagLint.V165.Sonar2, [drag-lint]DRagLint.V166.R4, [drag-lint]DRagLint.V166.RCE.Support,
  /// [drag-lint]DRagLint.V166.RCE1, [drag-lint]DRagLint.V166.RCE2, [drag-lint]DRagLint.V166.VariantPunning, [drag-lint]DRagLint.V167.DataModule, [drag-lint]DRagLint.V167.RCF1, [drag-lint]DRagLint.V167.RCF2, [drag-lint]DRagLint.V167.RCF3, [drag-lint]DRagLint.V167.RCG1, [drag-lint]DRagLint.V167.RCG2, [drag-lint]DRagLint.V167.RCG3, [drag-lint]DRagLint.V167.RCG4, [drag-lint]DRagLint.V168.SCA, [drag-lint]DRagLint.V169.AliasRules, [drag-lint]DRagLint.V169.ConstStr, [drag-lint]DRagLint.V169.RcH1, [drag-lint]DRagLint.V169.RcH2, [drag-lint]DRagLint.V169.Sonar4, [drag-lint]DRagLint.V171.LocalTime, [drag-lint]DRagLint.V171.RuleRes, [drag-lint]DRagLint.V200.RuleSec2, [drag-lint]DRagLint.V200.SqlRules, [drag-lint]DRagLint.V210.ArgumentName, [drag-lint]DRagLint.V210.Ast, [drag-lint]DRagLint.V210.BooleanEval, [drag-lint]DRagLint.V210.BugShape.Support, [drag-lint]DRagLint.V210.BugShapes, [drag-lint]DRagLint.V210.CharRange, [drag-lint]DRagLint.V210.CursorRestore, [drag-lint]DRagLint.V210.DanglingElse,
  /// [drag-lint]DRagLint.V210.DataShapes, [drag-lint]DRagLint.V210.DocDeprecated, [drag-lint]DRagLint.V210.DroppedFresh, [drag-lint]DRagLint.V210.DuplicateKey, [drag-lint]DRagLint.V210.EmptyMessage, [drag-lint]DRagLint.V210.EpsilonNoAbs, [drag-lint]DRagLint.V210.EqualsRules, [drag-lint]DRagLint.V210.EvalOrder, [drag-lint]DRagLint.V210.ExceptionFlow, [drag-lint]DRagLint.V210.HidesRtl, [drag-lint]DRagLint.V210.HResult, [drag-lint]DRagLint.V210.KeyRules, [drag-lint]DRagLint.V210.LastError, [drag-lint]DRagLint.V210.LockRules, [drag-lint]DRagLint.V210.LoopJumps, [drag-lint]DRagLint.V210.MinMaxConst, [drag-lint]DRagLint.V210.Modern, [drag-lint]DRagLint.V210.Modern.Support, [drag-lint]DRagLint.V210.NestedComment, [drag-lint]DRagLint.V210.NilCheckOther, [drag-lint]DRagLint.V210.NotImplemented, [drag-lint]DRagLint.V210.NumRules, [drag-lint]DRagLint.V210.OnlyReraises, [drag-lint]DRagLint.V210.OperandTwice, [drag-lint]DRagLint.V210.OwningCopy, [drag-lint]DRagLint.V210.PCharCompare,
  /// [drag-lint]DRagLint.V210.ReadOnlyWrite, [drag-lint]DRagLint.V210.RecordBytes, [drag-lint]DRagLint.V210.RegexInLoop, [drag-lint]DRagLint.V210.RepeatedWord, [drag-lint]DRagLint.V210.ReplaceNoEffect, [drag-lint]DRagLint.V210.RootDelete, [drag-lint]DRagLint.V210.SchemaRules, [drag-lint]DRagLint.V210.SecretFiles, [drag-lint]DRagLint.V210.SelfNil, [drag-lint]DRagLint.V210.ThreadRules, [drag-lint]DRagLint.V220.TypedRules2, [drag-lint]DRagLint.V230.LabelFocus, [drag-lint]DRagLint.V230.NilNoLeave, [drag-lint]DRagLint.V260.BareReraise, [drag-lint]DRagLint.V260.CreateProcQuote, [drag-lint]DRagLint.V260.EqualsOverload, [drag-lint]DRagLint.V260.IdAlias, [drag-lint]DRagLint.V260.LockOnSelf, [drag-lint]DRagLint.V270.BareFree, [drag-lint]DRagLint.V270.DocCref, [drag-lint]DRagLint.V270.FieldNeverRead, [drag-lint]DRagLint.V270.MainDeadlock, [drag-lint]DRagLint.V270.MemberHides, [drag-lint]DRagLint.V270.NilUse, [drag-lint]DRagLint.V270.OverrideDefault, [drag-lint]DRagLint.V270.PathRules,
  /// [drag-lint]DRagLint.V270.PropertyFields, [drag-lint]DRagLint.V270.ResetMisses, [drag-lint]DRagLint.V270.Support, [drag-lint]DRagLint.V270.TxDialog, [drag-lint]DRagLint.V270.UiWait, [drag-lint]DRagLint.V280.DroppedRtl, [drag-lint]DRagLint.V280.FontFiles, [drag-lint]DRagLint.V280.FontRules, [drag-lint]DRagLint.V280.StartValue, [drag-lint]DRagLint.V290.DprForms, [drag-lint]DRagLint.V290.LocalHides, [drag-lint]DRagLint.V290.LocalOutParam, [drag-lint]DRagLint.V290.LocalOwnUnit, [drag-lint]DRagLint.V290.LocalRules, [drag-lint]DRagLint.V290.LocalShapes, [drag-lint]DRagLint.V290.LocalWarnOff, [drag-lint]DRagLint.V290.NewaActiveData, [drag-lint]DRagLint.V290.NewaRules, [drag-lint]DRagLint.V290.NewaSameValue, [drag-lint]DRagLint.V290.NewaUnusedResult, [drag-lint]DRagLint.V290.NewbComment, [drag-lint]DRagLint.V290.NewbLockIo, [drag-lint]DRagLint.V290.NewbRules, [drag-lint]DRagLint.V290.NewbUiIo, [drag-lint]DRagLint.V290.OtherShapes, [drag-lint]DRagLint.V290.ProofCallback,
  /// [drag-lint]DRagLint.V290.ProofCtorOrder, [drag-lint]DRagLint.V290.ProofDataset, [drag-lint]DRagLint.V290.ProofRules, [drag-lint]DRagLint.V290.ProofShapes, [drag-lint]DRagLint.V290.SilentShapes, [drag-lint]DRagLint.V290.TickCount, [drag-lint]DRagLint.V300.CodePageText, [drag-lint]DRagLint.V300.DatasetReenter, [drag-lint]DRagLint.V300.FormComment, [drag-lint]DRagLint.V300.OwnFaults, [drag-lint]DRagLint.V300.QueuedWindow, [drag-lint]DRagLint.V300.RecordResult, [drag-lint]DRagLint.V300.RegexPerCall, [drag-lint]DRagLint.V300.StyleCode, [drag-lint]DRagLint.V300.VisualCut, [drag-lint]DRagLint.V300.VisualIdeas, [drag-lint]DRagLint.V300.VisualOutside, [drag-lint]DRagLint.V300.VisualOverlap, [drag-lint]DRagLint.V311.AssignGaps, [drag-lint]DRagLint.V311.ClassMembers, [drag-lint]DRagLint.V311.DatasetFields, [drag-lint]DRagLint.V311.FaultRules, [drag-lint]DRagLint.V311.FileAndRegistry, [drag-lint]DRagLint.V311.MessageRules, [drag-lint]DRagLint.V311.OwnedProperty,
  /// [drag-lint]DRagLint.V311.ProcessHandles, [drag-lint]DRagLint.V311.ResultTests, [drag-lint]DRagLint.V311.ScanRules, [drag-lint]DRagLint.V311.SelfCopy, [drag-lint]DRagLint.V311.SilentEvent, [drag-lint]DRagLint.V311.StyleRule, [drag-lint]DRagLint.V311.SwappedArguments, [drag-lint]DRagLint.V311.SystemCalls, [drag-lint]DRagLint.V311.UiRules, [drag-lint]DRagLint.V311.UiRulesB, [drag-lint]DRagLint.V311.WordingRules, [drag-lint]DRagLint.V312.FontSizeRules, [drag-lint]DRagLint.V312.StyleProof, [drag-lint]DRagLint.V312.TypedSql, [drag-lint]V164.DI.Ast</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLintFinding = record
    Id       : Int64  ;
    RuleId   : string ;
    FileId   : Int64  ;
    FilePath : string ;
    StartLine: Integer;
    StartCol : Integer;
    EndLine  : Integer;
    EndCol   : Integer;
    Severity : string ;
    Message  : string ;
    { Short name of the declaration this finding is anchored to, when the rule
      knows it ('' otherwise -- most rules anchor to a position, not a symbol).
      Exists so a fixer can re-resolve the SAME declaration later instead of
      trusting (file, line) to identify it: a line number is not an identity, and
      a finding produced against an index that has since gone stale points at a
      line whose content has moved on. Set it in any rule whose findings feed a
      fixer. }
    SymbolName: string;
    { The MEASURED VALUE behind a whole-routine metric finding -- 6 for "has 6
      Exit statements", 31 for a cyclomatic complexity of 31 -- and 0 for every
      rule that is not one of those (see ROUTINE_METRIC_RULES).

      It exists because a `dl:ok` review on such a rule could not go stale. The
      marker's hash covers ONE LINE, the routine's declaration, while the rule's
      subject is the whole routine: allow a 6-exit routine, add a seventh Exit
      inside the body, and `lint` reports nothing at all -- not the finding, and
      not a stale marker either. The review said "6 exits here is fine" and was
      silently answering for 7.

      Feeding the metric into the hash INPUT makes the marker stale exactly when
      the number moves, and not on every edit to the body -- which a body-span
      hash would do, flagging a renamed local across all 58 markers in this
      class. The marker grammar is untouched; only what the four hex digits are
      computed from changes. }
    Metric: Integer;
    { The OTHER site of a two-site finding -- today only duplicate-code, whose
      pair is anchored at the lexicographically greater (file, line) and whose
      partner is RelatedFile:RelatedLine. '' / 0 for every other rule (zeroed by
      Default). A `dl:ok` marker on EITHER site suppresses the finding and counts
      as used (ApplyLineMarkers, D30 2026-09-24): `lint <file>` and `lint-all`
      pick different partners for the same tokens, so a marker bound to one
      anchor was "unused" in the other scope. Not serialised to --json or LSP. }
    RelatedFile: string;
    RelatedLine: Integer;
    { The TYPE-SCOPE anchor (lane ENUMRULES, 2026-10-28): the declaration line of
      the type the finding is ABOUT -- today the enum type of an unused-enum-value
      or enum-ordinal-cast finding. A `dl:ok <rule-id>` marker on ScopeFile:
      ScopeLine reviews EVERY finding of that rule for that type, wherever the
      finding sits (owner rule: one marker on the type silences its filler values
      and its casts). Verified against the window hash of the scope line, and
      accounted there so review-marker-unused does not call it dead.
      '' / 0 for every rule without a type scope (zeroed by Default). }
    ScopeFile: string;
    ScopeLine: Integer;
    { The COMMAND that fixes this finding when the fix is a verb, not `lint --fix` -- today only
      the per-file circular-uses finding of `lint <file>` (E18 T15b):
      `cycles --fix --project "<X.dproj>" --db "<db>" --unit <stem>`. '' for every other finding.
      Serialised to `--format json` as `fix_hint` only when set; never to the rule cache. }
    FixHint: string;
    { A SIDECAR fix (autofix wave A0, 2026-10-27): what the rule's .json "fix" key
      asked for at THIS match, already expanded -- every capture placeholder replaced by the
      capture's raw source text. lfkNone (Default) for every finding whose rule has
      no sidecar fix. It applies to the finding's own span (StartLine:StartCol ..
      EndLine:EndCol = the warn capture). Read only by DRagLint.Lint.Autofix;
      never serialised (--json, LSP, rule cache). }
    FixKind: TLintFixKind;
    { lfkReplace: the replacement text for the span (may contain line breaks);
      '' for the delete kinds. }
    FixText: string;
    { A unit the fix needs in the implementation uses clause ('' = none), e.g.
      System.Math for a SameValue rewrite; added once per file when missing. }
    FixUses: string;
    { 2.4 DLAUTOFIX24: why a rule that HAS a fix attached none at THIS site -- a possible_reason code of
      DRagLint.Lint.FixTier (e.g. nan-semantics: manual-min-max over Double operands). '' when the rule
      did not say (zeroed by Default). Read only by the --fix tier step; never serialised to the rule cache. }
    NoFixReason: string;

    { taint wave T0 (2026-10-27): the source -> hops -> sink path of a taint finding (hop 0 = source,
      last = sink). Empty for every other rule (zeroed by Default). Serialised to `--format json` as
      `path` only when non-empty (T2) and to SARIF codeFlows (T3); never to the rule cache. }
    Path: TArray<TLintLocation>;
    { TAINTDEDUP (1.52): a taint rule reports ONE finding per sink site (file, line, col, rule); when
      more than one distinct path reaches it, Paths holds them ALL, shortest first (Paths[0] = Path),
      each source-first and sink-last. Empty when there is one path (Path says it). Serialised to
      `--format json` as `paths` only when it holds 2+ paths; never to the rule cache. }
    Paths: TArray<TArray<TLintLocation>>;
    { 2.2 LSPLINT: 'lsp' when the finding exists only because of a call edge bound from a DelphiLSP fact (the same
      run with DL edges alone has no finding of this rule at this position); '' otherwise (zeroed by Default).
      Serialised to `--format json` as `via` only when set, and shown as ` [lsp]` on a text line; never to the
      rule cache. }
    Via: string;
    { 2.4 UNUSEDUNIT24 (owner ruling O-FP4): the category of an unused-unit-in-uses or
      uses-movable-to-implementation finding -- 'certain' (its fixer may apply it), 'possible' (the message names
      the reason codes; never auto-fixed), '' for every rule without categories (zeroed by Default). A fixer of
      those two rules acts on 'certain' only, so '' fails closed. Serialised to `--format json` as `certainty`
      only when set; neither rule is in the rule cache. }
    Certainty: string;

    /// <summary>A finding positioned on a symbol's declaration name.</summary>
    /// <param name="pRuleId">Rule id the finding reports under.</param>
    /// <param name="pFilePath">Path of the file declaring pSym (the store resolves it from FileId).</param>
    /// <param name="pSym">The symbol; its FileId, StartLine and Name anchor the finding.</param>
    /// <param name="pSeverity">Severity string ('hint', 'warning', ...).</param>
    /// <returns>A finding on pSym's start line, spanning its name; the column is pSym.StartCol, or 1
    /// when the index holds none. Message and every other field stay at their Default values.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.EnumOrdinalPersisted.CollectEnumOrdinalPersisted.Report (DRagLint.Lint.EnumOrdinalPersisted.pas), DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.Report (DRagLint.Lint.UnusedEnumValue.pas), DRagLint.Lint.UnusedGlobal.CollectUnusedGlobal.Report (DRagLint.Lint.UnusedGlobal.pas), DRagLint.Lint.UnusedGlobal.CollectUnusedGlobal.ReportConsts (DRagLint.Lint.UnusedGlobal.pas)</para>
    /// <para>Calls: Default</para>
    /// <para>Returns: Default(TLintFinding)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Model.TLintFinding.SortByLocation"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function AtSymbol(const pRuleId, pFilePath: string; const pSym: TSymbol;
      const pSeverity: string): TLintFinding; static;
    /// <summary>Sorts findings by file path (case-insensitive), then start line, then start column.</summary>
    /// <param name="pList">The list to sort in place; must not be nil.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.DataClump.CollectDataClump (DRagLint.Lint.DataClump.pas), DRagLint.Lint.SpeculativeGenerality.CollectSpeculativeGenerality (DRagLint.Lint.SpeculativeGenerality.pas), DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue (DRagLint.Lint.UnusedEnumValue.pas), DRagLint.Lint.UnusedGlobal.CollectUnusedGlobal (DRagLint.Lint.UnusedGlobal.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Sort/1, System.SysUtils.CompareText/2</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.Generics.Collections.TList.Sort"/>
    /// <seealso cref="System.SysUtils.CompareText"/>
    /// <seealso cref="DRagLint.Core.Model.TLintFinding.AtSymbol"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure SortByLocation(const pList: TList<TLintFinding>); static;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas), [drag-lint]DRagLint.Core.Indexer.FindDocRegionAbove (DRagLint.Core.Indexer.pas), [drag-lint]DRagLint.Core.Indexer.TIndexer.ExtractFacts.LinkDoc (DRagLint.Core.Indexer.pas), [drag-lint]DRagLint.Doc.Document.FindDocRegionAbove (DRagLint.Doc.Document.pas), [drag-lint]DRagLint.Doc.Document.TDocumenter.BuildForSymbol (DRagLint.Doc.Document.pas), [drag-lint]DRagLint.Doc.Document.TDocumenter.ExistingDocForSymbol (DRagLint.Doc.Document.pas), [drag-lint]DRagLint.Parser.DocComments.TDocCommentScanner.Scan (DRagLint.Parser.DocComments.pas), [drag-lint]DRagLint.Parser.DocComments.TDocCommentScanner.Scan.StartLineComment (DRagLint.Parser.DocComments.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocCommentKind = ( dckTripleSlash, dckDoubleSlashOne, dckTripleSlashOne, dckPasDocCurly, dckPasDocParen, dckLooseLine, dckLooseBlock );

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Model.pas), DRagLint.Core.Model.DocFormatToStr (DRagLint.Core.Model.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocFormat = (dfXmlDoc, dfPasDoc, dfOneline, dfLoose);

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Indexer.pas) ?, DRagLint.Core.Indexer.FindDocRegionAbove (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.ExtractFacts.LinkDoc (DRagLint.Core.Indexer.pas) ?, DRagLint.Doc.Document.FindDocRegionAbove (DRagLint.Doc.Document.pas), DRagLint.Doc.Document.NarrowToTrailingDocBlock (DRagLint.Doc.Document.pas) ? (+10 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Doc.Document, DRagLint.Parser.DocComments</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocCommentRegion = record
    StartLine: Integer        ;
    EndLine  : Integer        ;
    StartCol : Integer        ;
    Kind     : TDocCommentKind;
    RawText  : string         ;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.Model.ParamsToJson (DRagLint.Core.Model.pas), [drag-lint]DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.Parser.DocComments.TDocCommentParser.ParsePasDoc (DRagLint.Parser.DocComments.pas), [drag-lint]DRagLint.Parser.DocComments.TDocCommentParser.ParsePasDoc.FlushTag (DRagLint.Parser.DocComments.pas), [drag-lint]DRagLint.Parser.DocComments.TDocCommentParser.ParseXmlDoc (DRagLint.Parser.DocComments.pas)</para>
  /// <para>Used in units: DRagLint.Core.Model, DRagLint.Doc.Drift, DRagLint.Parser.DocComments</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocParam = record
    Name: string;
    Desc: string;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.Model.ExceptionsToJson (DRagLint.Core.Model.pas), [drag-lint]DRagLint.Doc.Drift.StaleEngineTags (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.Doc.Drift.StaleEngineTags.DescOf (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.Parser.DocComments.TDocCommentParser.ParsePasDoc (DRagLint.Parser.DocComments.pas), [drag-lint]DRagLint.Parser.DocComments.TDocCommentParser.ParsePasDoc.FlushTag (DRagLint.Parser.DocComments.pas), [drag-lint]DRagLint.Parser.DocComments.TDocCommentParser.ParseXmlDoc (DRagLint.Parser.DocComments.pas)</para>
  /// <para>Used in units: DRagLint.Core.Model, DRagLint.Doc.Drift, DRagLint.Parser.DocComments</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocException = record
    TypeName: string;
    Desc    : string;
  end;

  // v0.40.4: captured from `uses` clauses to support circular-dep detection,
  // move-down (interface->implementation) suggestions, and unused-unit
  // analysis in graphing + lint utilities.
  /// <summary><!-- drag-lint:auto sum -->v0.40.4: captured from `uses` clauses to support
  /// circular-dep detection, move-down (interface-&gt;implementation) suggestions, and
  /// unused-unit analysis in graphing + lint utilities.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas), [drag-lint]declaration (DRagLint.Lint.UsesAudit.pas) ?, [drag-lint]declaration (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]declaration (DRagLint.Query.UsesPath.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.DoUsesPath (DRagLint.CLI.CallGraph.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Core.Model.StrToUnitUseSection (DRagLint.Core.Model.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.Model.UnitUseSectionToStr (DRagLint.Core.Model.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol.PickShadowingType (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.IncludeUses.HostSection (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]DRagLint.Lint.InitSections.OrderDependsOnConfig (DRagLint.Lint.InitSections.pas), [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.UsesRank (DRagLint.Lint.TaintRules.pas) ?,
  /// [drag-lint]DRagLint.Parser.Delphi13.TWalkState.EmitUnitUse (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.WalkSection (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.WalkUsesClause (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.PickUsesAnchor (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.TFindUnitRefactoring.Build/8 (DRagLint.Refactor.TextEdit.pas) ?</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUnitUseSection = (
    uusInterface, // `interface uses ...`
    uusImplementation, // `implementation uses ...`
    uusProgram, // top-level uses in a .dpr
    uusPackage // top-level uses in a .dpk
  );

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Analysis.LintTree.pas) ?, [drag-lint]declaration (DRagLint.Analysis.SurfaceFingerprint.pas) ?, [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas), [drag-lint]declaration (DRagLint.Index.CallResolver.pas) ?, [drag-lint]declaration (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]declaration (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]declaration (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]declaration (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]declaration (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Analysis.LintTree.InterfaceUsesOf (DRagLint.Analysis.LintTree.pas) ?, [drag-lint]DRagLint.Analysis.SurfaceAdapters.TryFingerprintOfIndex (DRagLint.Analysis.SurfaceAdapters.pas) ?, [drag-lint]DRagLint.Analysis.SurfaceFingerprint.InterfaceUsesLine (DRagLint.Analysis.SurfaceFingerprint.pas) ?,
  /// [drag-lint]DRagLint.Analysis.SurfaceFingerprint.SurfaceCanonical (DRagLint.Analysis.SurfaceFingerprint.pas) ?, [drag-lint]DRagLint.Analysis.SurfaceFingerprint.SurfaceFingerprint (DRagLint.Analysis.SurfaceFingerprint.pas) ?, [drag-lint]DRagLint.CLI.CallGraph.EmitExternalCallees (DRagLint.CLI.CallGraph.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoDumpParseUses (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryUnitUsageProjectWide (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoResolveUses (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoUsesFix (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoUsesFixSweep (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.SuggestUnitForSymbol (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.Context.Bundler.OracleTarget (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Convert.Apply.BookChosenUnits (DRagLint.Convert.Apply.pas) ?,
  /// [drag-lint]DRagLint.Convert.Apply.BookChosenUnits.UsesUnit (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.BuildApplyPlan.UsedOnlyInImplementation (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.FindDescendantUses.OwnerIsOurs (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.TConvertTreeCache.ScopedClass (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Convert.Apply.UsesTiedDeclarers (DRagLint.Convert.Apply.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.ExtractParse (DRagLint.Core.Indexer.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Core.Model.IncludeUsesRefusal (DRagLint.Core.Model.pas), [drag-lint]DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped (DRagLint.Diagnostics.AstChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.LibraryDeclarations (DRagLint.Diagnostics.FlowChecks.pas) ?, [drag-lint]DRagLint.Diagnostics.FlowChecks.TMethodArgModes.UnitRank (DRagLint.Diagnostics.FlowChecks.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.LeakProof.UnitIsSeen (DRagLint.Diagnostics.LeakProof.pas) ?, [drag-lint]DRagLint.Index.CallResolver.ProjectHelperHides (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.BindExternally (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.FileUsesUnits (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.LibraryTypeLaterInUses (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol.PickShadowingType (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.SiteUsesInOrder (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UsesNamesUnit (DRagLint.Index.CallResolver.pas) ?,
  /// [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UsesOrderPick (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UsesSlotsOf (DRagLint.Index.CallResolver.pas) ?, [drag-lint]DRagLint.Index.IncludeUses.DropIncludePlaceholders (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]DRagLint.Index.IncludeUses.ExtractIncludeUses/4 (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]DRagLint.Index.IncludeUses.ExtractIncludeUses/5 (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.LibraryUses (DRagLint.Index.LibraryOracle.Lookup.pas) ?, [drag-lint]DRagLint.Index.UsesRecoverWrite.HeaderRow (DRagLint.Index.UsesRecoverWrite.pas), [drag-lint]DRagLint.Lint.DfmLoad.TDfmClasses.UnitsOf (DRagLint.Lint.DfmLoad.pas) ?, [drag-lint]DRagLint.Lint.FixScope.HelperMayHaveFree (DRagLint.Lint.FixScope.pas) ?, [drag-lint]DRagLint.Lint.FixScope.IsRtlName (DRagLint.Lint.FixScope.pas) ?,
  /// [drag-lint]DRagLint.Lint.FixUsesOrder.MayGoToo (DRagLint.Lint.FixUsesOrder.pas) ?, [drag-lint]DRagLint.Lint.FixUsesOrder.TReach.Walk (DRagLint.Lint.FixUsesOrder.pas) ?, [drag-lint]DRagLint.Lint.FixUsesOrder.WhyInitOrderMayChange (DRagLint.Lint.FixUsesOrder.pas), [drag-lint]DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.ScanUses (DRagLint.Lint.IncludeCycleRules.pas) ?, [drag-lint]DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.UsesNamesOf (DRagLint.Lint.IncludeCycleRules.pas) ?, [drag-lint]DRagLint.Lint.InitSections.TInitGraph.UsesOfFile (DRagLint.Lint.InitSections.pas) ?, [drag-lint]DRagLint.Lint.InReach.UsesOf (DRagLint.Lint.InReach.pas) ?, [drag-lint]DRagLint.Lint.MissingUses.TMissingUsesChecker.CyclePath (DRagLint.Lint.MissingUses.pas) ?, [drag-lint]DRagLint.Lint.PackagedUnits.TPackagedUnits.Load (DRagLint.Lint.PackagedUnits.pas) ?, [drag-lint]DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUsedUnitResolvable (DRagLint.Lint.ProjectChecks.pas) ?,
  /// [drag-lint]DRagLint.Lint.ProjectRules.CollectCircularUsesDetailed (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls.CollectLibraryMasking.UsesOf (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectUsesGlobalCensus (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.CollectUsesGlobalCensus.UsesCached (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.OnlyCollectsUnits (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.ProjAnchorAtUsesIn (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TInlineNeeds.Proves (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.CheckLayering (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas) ?,
  /// [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.ReachWithout (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run.UsesOfUnit (DRagLint.Lint.ProjectRules.pas) ?, [drag-lint]DRagLint.Lint.RefTypeRules.TRefTypeScan.LoadFileScope (DRagLint.Lint.RefTypeRules.pas) ?, [drag-lint]DRagLint.Lint.TaintRules.TTaintWalker.UsesRank (DRagLint.Lint.TaintRules.pas) ?, [drag-lint]DRagLint.Lint.UsesAudit.TUsesAuditor.Audit (DRagLint.Lint.UsesAudit.pas) ?, [drag-lint]DRagLint.Lint.UsesCertainty.TUsesCertainty.TLinkGraph.EnsureRoots (DRagLint.Lint.UsesCertainty.pas) ?, [drag-lint]DRagLint.Lint.UsesCertainty.TUsesCertainty.TLinkGraph.UsesOf (DRagLint.Lint.UsesCertainty.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.TWalkState.Create (DRagLint.Parser.Delphi13.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.TWalkState.EmitUnitUse (DRagLint.Parser.Delphi13.pas), [drag-lint]DRagLint.Query.UsesPath.FindShortestUsesPath (DRagLint.Query.UsesPath.pas) ?,
  /// [drag-lint]DRagLint.Refactor.EnumHelper.TEnumHelperRefactoring.Build (DRagLint.Refactor.EnumHelper.pas), [drag-lint]DRagLint.Refactor.EnumHelper.UsesContainsTypInfo (DRagLint.Refactor.EnumHelper.pas) ?, [drag-lint]DRagLint.Refactor.TextEdit.PickUsesAnchor (DRagLint.Refactor.TextEdit.pas), [drag-lint]DRagLint.Refactor.TextEdit.TFindUnitRefactoring.Build/8 (DRagLint.Refactor.TextEdit.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.BuildClosure.FindLibClass (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.TAnalyzer.Run (DRagLint.Refactor.Unwith.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.BuildCycleGraph (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.BuildClauseEdit (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.DecideOne (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.DecideUnseenIntfEntry (DRagLint.Report.CyclePlan.pas) ?,
  /// [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.EntryText (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.SectionEntries (DRagLint.Report.CyclePlan.pas) ?, [drag-lint]DRagLint.Report.UntangleCatalog.InterfaceUses (DRagLint.Report.UntangleCatalog.pas) ?, [drag-lint]DRagLint.Report.UntangleCatalog.UsedMember (DRagLint.Report.UntangleCatalog.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindUsersOfUnit (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetUnitUsesForFile (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ReplaceHeaderUnits (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.UpsertUnitUse (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.V156.OOA1.Support.CheckAmbiguousUnitReference (DRagLint.V156.OOA1.Support.pas) ?,
  /// [drag-lint]DRagLint.V270.ClassChain.TClassChain.InLibrary (DRagLint.V270.ClassChain.pas) ?, [drag-lint]DRagLint.V270.DocCref.TCrefCheck.UsedUnitIsMissing (DRagLint.V270.DocCref.pas) ?, [drag-lint]DRagLint.V290.LibraryProof.IsProvenLibraryFunction (DRagLint.V290.LibraryProof.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.Analysis.LintTree, [drag-lint]DRagLint.Analysis.SurfaceAdapters, [drag-lint]DRagLint.Analysis.SurfaceFingerprint, [drag-lint]DRagLint.CLI.CallGraph, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.QueryVerbs, [drag-lint]DRagLint.CLI.UsesVerbs, [drag-lint]DRagLint.Context.Bundler, [drag-lint]DRagLint.Convert.Apply, [drag-lint]DRagLint.Core.Indexer, [drag-lint]DRagLint.Core.Interfaces, [dclDragLintWizard,drag-lint]DRagLint.Core.Model, [drag-lint]DRagLint.Diagnostics.AstChecks, [drag-lint]DRagLint.Diagnostics.FlowChecks, [drag-lint]DRagLint.Diagnostics.LeakProof, [drag-lint]DRagLint.Index.CallResolver, [drag-lint]DRagLint.Index.IncludeUses, [drag-lint]DRagLint.Index.LibraryOracle.Lookup, [drag-lint]DRagLint.Index.UsesRecoverWrite, [drag-lint]DRagLint.Lint.DfmLoad, [drag-lint]DRagLint.Lint.FixScope, [drag-lint]DRagLint.Lint.FixUsesOrder, [drag-lint]DRagLint.Lint.IncludeCycleRules, [drag-lint]DRagLint.Lint.InitSections,
  /// [drag-lint]DRagLint.Lint.InReach, [drag-lint]DRagLint.Lint.MissingUses, [drag-lint]DRagLint.Lint.PackagedUnits, [drag-lint]DRagLint.Lint.ProjectChecks, [drag-lint]DRagLint.Lint.ProjectRules, [drag-lint]DRagLint.Lint.RefTypeRules, [drag-lint]DRagLint.Lint.TaintRules, [drag-lint]DRagLint.Lint.UsesAudit, [drag-lint]DRagLint.Lint.UsesCertainty, [drag-lint]DRagLint.Parser.Delphi13, [drag-lint]DRagLint.Query.UsesPath, [drag-lint]DRagLint.Refactor.EnumHelper, [drag-lint]DRagLint.Refactor.TextEdit, [drag-lint]DRagLint.Refactor.Unwith, [drag-lint]DRagLint.Report.CyclePlan, [drag-lint]DRagLint.Report.UntangleCatalog, [drag-lint]DRagLint.Storage.SQLite, [drag-lint]DRagLint.V156.OOA1.Support, [drag-lint]DRagLint.V270.ClassChain, [drag-lint]DRagLint.V270.DocCref, [drag-lint]DRagLint.V290.LibraryProof</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUnitUse = record
    FileId   : Int64          ; // owning file (set by indexer post-parse; -1 in parser output)
    UnitName : string         ; // verbatim, with dots: 'System.SysUtils'
    Section  : TUnitUseSection;
    InPath   : string         ; // text inside `in '<path>'`; empty when absent
    StartLine: Integer        ; // 1-based
    StartCol : Integer        ;
    EndLine  : Integer        ;
    EndCol   : Integer        ;
    // N-06: an entry written inside a {$I} include. OriginPath is the absolute
    // .inc path ('' = the unit's own text) and IncludeLine the 1-based line of
    // the {$I} directive in the HOST (0 = inline). For such a row StartLine..
    // EndCol are coordinates INSIDE the .inc, never in the host.
    OriginPath : string       ;
    IncludeLine: Integer      ;
    /// <summary>N-06: True when this entry came from a {$I} include, so its
    /// coordinates are in OriginPath, not in the owning file.</summary>
    /// <returns>True iff OriginPath is non-empty.</returns>
    /// <remarks>
    /// Every uses EDITOR must check this before using StartLine /
    /// StartCol / EndLine / EndCol as host-file coordinates.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: [drag-lint]DRagLint.CLI.UsesVerbs.DoUsesFix (DRagLint.CLI.UsesVerbs.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.Model.TUnitUse.HostCol (DRagLint.Core.Model.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.Model.TUnitUse.HostLine (DRagLint.Core.Model.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.Model.TUnitUse.IncludeSuffix (DRagLint.Core.Model.pas), [drag-lint]DRagLint.Index.CallResolver.TCallResolver.UsesSlotsOf (DRagLint.Index.CallResolver.pas), [drag-lint]DRagLint.Lint.InitSections.OrderDependsOnConfig (DRagLint.Lint.InitSections.pas), [drag-lint]DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUsedUnitResolvable (DRagLint.Lint.ProjectChecks.pas), [drag-lint]DRagLint.Lint.UsesAudit.TUsesAuditor.Audit (DRagLint.Lint.UsesAudit.pas), [drag-lint]DRagLint.Refactor.EnumHelper.TEnumHelperRefactoring.Build (DRagLint.Refactor.EnumHelper.pas), [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.IncludeUseReason (DRagLint.Refactor.Rename.pas),
    /// [drag-lint]DRagLint.Refactor.TextEdit.PickUsesAnchor (DRagLint.Refactor.TextEdit.pas), [drag-lint]DRagLint.Refactor.TextEdit.TFindUnitRefactoring.Build/8 (DRagLint.Refactor.TextEdit.pas), [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.BuildClauseEdit (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.DecideUnseenIntfEntry (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.EntryText (DRagLint.Report.CyclePlan.pas), [drag-lint]DRagLint.Report.CyclePlan.TCyclePlanner.RewriteQualifiedIn (DRagLint.Report.CyclePlan.pas)</para>
    /// <para>Returns: OriginPath &lt;&gt; ''</para>
    /// <para>Reads: OriginPath</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Core.Model.TUnitUse.HostCol"/>
    /// <seealso cref="DRagLint.Core.Model.TUnitUse.HostLine"/>
    /// <seealso cref="DRagLint.Core.Model.TUnitUse.IncludeSuffix"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FromInclude: Boolean;
    /// <summary>N-06: the line a finding about this entry belongs on, in the
    /// OWNING file: IncludeLine for an include row, else StartLine.</summary>
    /// <returns>A 1-based host line.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.CircularUsesForFile (DRagLint.CLI.LintRun.pas), DRagLint.CLI.QueryVerbs.DoQueryUnitUsageProjectWide (DRagLint.CLI.QueryVerbs.pas), DRagLint.Lint.InitSections.TInitGraph.UsesOfFile (DRagLint.Lint.InitSections.pas), DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUsedUnitResolvable (DRagLint.Lint.ProjectChecks.pas), DRagLint.Lint.ProjectRules.CollectCircularUsesDetailed.CycleUsesLine (DRagLint.Lint.ProjectRules.pas) (+7 more)</para>
    /// <para>Calls: DRagLint.Core.Model.TUnitUse.FromInclude</para>
    /// <para>Returns: if FromInclude then IncludeLine</para>
    /// <para>Reads: IncludeLine, StartLine</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Core.Model.TUnitUse.FromInclude"/>
    /// <seealso cref="DRagLint.Core.Model.TUnitUse.HostCol"/>
    /// <seealso cref="DRagLint.Core.Model.TUnitUse.IncludeSuffix"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HostLine: Integer;
    /// <summary>N-06: the matching column: 1 for an include row (the column of
    /// the directive is not stored), else StartCol.</summary>
    /// <returns>A 1-based host column.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.InitSections.TInitGraph.UsesOfFile (DRagLint.Lint.InitSections.pas), DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUsedUnitResolvable (DRagLint.Lint.ProjectChecks.pas), DRagLint.Lint.ProjectRules.ProjAnchorAtUsesIn (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.TProjectLintRules.CheckLayering (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas) (+1 more)</para>
    /// <para>Calls: DRagLint.Core.Model.TUnitUse.FromInclude</para>
    /// <para>Returns: if FromInclude then 1</para>
    /// <para>Reads: StartCol</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Core.Model.TUnitUse.FromInclude"/>
    /// <seealso cref="DRagLint.Core.Model.TUnitUse.HostLine"/>
    /// <seealso cref="DRagLint.Core.Model.TUnitUse.IncludeSuffix"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HostCol: Integer;
    /// <summary>N-06: the lint message suffix naming where an include row's
    /// entry really is: ' (in include Name.inc, line N)'; '' for an inline row.</summary>
    /// <returns>The suffix, with its leading space, or ''.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUsedUnitResolvable (DRagLint.Lint.ProjectChecks.pas), DRagLint.Lint.ProjectRules.TProjectLintRules.CheckLayering (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.UsesAudit.TUsesAuditor.Audit (DRagLint.Lint.UsesAudit.pas)</para>
    /// <para>Calls: DRagLint.Core.Model.TUnitUse.FromInclude, System.SysUtils.ExtractFileName, System.SysUtils.Format/2</para>
    /// <para>Returns: if FromInclude then Format(' (in include %s, line %d)', [ExtractFileName(OriginPath), StartLine])</para>
    /// <para>Reads: OriginPath, StartLine</para>
    /// <seealso cref="DRagLint.Core.Model.TUnitUse.FromInclude"/>
    /// <seealso cref="System.SysUtils.ExtractFileName"/>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="DRagLint.Core.Model.TUnitUse.HostCol"/>
    /// <seealso cref="DRagLint.Core.Model.TUnitUse.HostLine"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IncludeSuffix: string;
  end;

  // One 'global-only' uses edge: ReaderFileId depends on DeclFileId for
  // NOTHING but the named interface-section global variable(s), so RELOCATING
  // them deletes the edge. Produced by
  // ISymbolStore.FindGlobalOnlyUsesEdges; consumed by global-only-uses-edge.
  // GlobalNames arrives comma-separated and in UNSPECIFIED order (SQLite's
  // GROUP_CONCAT gives no ordering guarantee) -- the rule sorts before it
  // renders, because an unstable message is an unstable diff.
  //
  // AllInterfaceTyped is TRUE only when EVERY carrying global's declared type
  // resolves, in this index, to a symbol of kind 'interface'. It is the sole
  // licence to say "inject" (owner ruling 2026-08-30): an interface can be
  // registered and resolved, a Boolean cannot. It is deliberately ALL and not
  // ANY -- injecting the interface half of a mixed edge leaves the other
  // global carrying it, so the edge survives and the advice would be false.
  // One uses edge weighed by how many of the target's globals the reader
  // actually touches -- the coupling census. Sibling of TGlobalOnlyEdge and
  // deliberately NOT the same question: that one asks whether the edge can be
  // DELETED, this one asks how heavy it is, and makes no only-link claim.
  //
  // Counts are REFERENCED names, not everything B exports. What B exports is a
  // property of B alone -- the same number on every edge into B -- so it cannot
  // rank edges or justify acknowledging one over another, which is the owner's
  // stated purpose ("must go together when separated for a test").
  //
  // Names arrive comma-separated and UNORDERED (GROUP_CONCAT gives no ordering
  // guarantee); the rule sorts before rendering, because an unstable message is
  // an unstable diff.
  /// <summary><!-- drag-lint:auto sum -->One 'global-only' uses edge: ReaderFileId
  /// depends on DeclFileId for NOTHING but the named interface-section global
  /// variable(s), so RELOCATING them deletes the edge. Produced by
  /// ISymbolStore.FindGlobalOnlyUsesEdges; consumed by global-only-uses-edge. GlobalNames
  /// arrives comma-separated and in UNSPECIFIED order (SQLite's GROUP_CONCAT gives no
  /// ordering guarantee) -- the rule sorts before it renders, because an unstable message
  /// is an unstable diff.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto -->AllInterfaceTyped is TRUE only when EVERY carrying global's declared
  /// type resolves, in this index, to a symbol of kind 'interface'. It is the sole licence to say
  /// "inject" (owner ruling 2026-08-30): an interface can be registered and resolved, a Boolean
  /// cannot. It is deliberately ALL and not ANY -- injecting the interface half of a mixed edge
  /// leaves the other global carrying it, so the edge survives and the advice would be false. One
  /// uses edge weighed by how many of the target's globals the reader actually touches -- the
  /// coupling census. Sibling of TGlobalOnlyEdge and deliberately NOT the same question: that one
  /// asks whether the edge can be DELETED, this one asks how heavy it is, and makes no only-link
  /// claim.
  ///
  /// Counts are REFERENCED names, not everything B exports. What B exports is a property of B alone
  /// -- the same number on every edge into B -- so it cannot rank edges or justify acknowledging
  /// one over another, which is the owner's stated purpose ("must go together when separated for a
  /// test").
  ///
  /// Names arrive comma-separated and UNORDERED (GROUP_CONCAT gives no ordering guarantee); the
  /// rule sorts before rendering, because an unstable message is an unstable diff.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), declaration (DRagLint.Storage.SQLite.pas), DRagLint.Lint.ProjectRules.CollectUsesGlobalCensus (DRagLint.Lint.ProjectRules.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindUsesGlobalCensus (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Lint.ProjectRules, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesCensusEdge = record
    ReaderFileId: Int64  ;
    DeclFileId  : Int64  ;
    VarCount    : Integer;
    ConstCount  : Integer;
    VarNames    : string ;
    ConstNames  : string ;
    { WHAT THE USED UNIT CONTAINS, added 2026-08-31 on the owner's request, as
      against the four fields above -- which say what the READER draws. The
      earlier note here argued a total "cannot rank edges or justify
      acknowledging one over another", and that is still true: it is the same
      number on every edge into B. But ranking was never the only question. The
      owner's is "consolidate, inject, or leave as is", and "you use 7 of
      BASICS's 143" decides that where either number alone does not.
      DeclDfmObjects is the .dfm object count -- NOT part of DeclVarTotal, since
      DFM components are published fields of the form CLASS, not unit-level
      globals. }
    DeclVarTotal  : Integer;
    DeclConstTotal: Integer;
    DeclDfmObjects: Integer;
    { The DFM root object's class, '' when the used unit has no .dfm. The rule
      skips a unit that HAS one unless this class descends from TDataModule --
      owner ruling: a form you open from a button cannot be injected without
      fighting RAD, so reporting it is noise, while a datamodule usually can be.
      Measured on ORM3 CLIENT: 61 DFM roots, exactly 2 datamodules -- and
      uStyles is one of them, so the canonical 26-finding case survives the
      exclusion while ~43 plain-form edges go quiet. }
    DeclDfmRootClass: string;
    { True: the reader also takes a type, a routine or an enumeration value of the unit (2.11), so its constants alone are not
      what binds the two. }
    TakesMore: Boolean;
  end;

  // One DECLARING SITE of a name that is declared at interface unit level in
  // two or more indexed units. Rows arrive one per SITE, ordered by
  // (lower(name), lower(path), start_line), so the rule groups them in Delphi:
  // the whole result set is 22 rows on ORM3 and grouping in SQL would buy
  // nothing but a GROUP_CONCAT whose order is not guaranteed.
  //
  // Signature carries the DECLARATION TEXT INCLUDING THE INITIALIZER
  // ('Integer = 15', a whole TColor array), which is what makes the
  // identical-vs-differing verdict a query-time read rather than a re-parse.
  // Compare it NORMALIZED -- lowercased, whitespace runs collapsed: raw
  // comparison calls ORM3's tbltdistrcount a difference on 'integer' versus
  // 'Integer', and a case difference is not a semantic one.
  /// <summary><!-- drag-lint:auto sum -->One DECLARING SITE of a name that is declared at
  /// interface unit level in two or more indexed units. Rows arrive one per SITE, ordered
  /// by (lower(name), lower(path), start_line), so the rule groups them in Delphi: the
  /// whole result set is 22 rows on ORM3 and grouping in SQL would buy nothing but a
  /// GROUP_CONCAT whose order is not guaranteed.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto -->Signature carries the DECLARATION TEXT INCLUDING THE INITIALIZER
  /// ('Integer = 15', a whole TColor array), which is what makes the identical-vs-differing verdict
  /// a query-time read rather than a re-parse. Compare it NORMALIZED -- lowercased, whitespace runs
  /// collapsed: raw comparison calls ORM3's tbltdistrcount a difference on 'integer' versus
  /// 'Integer', and a case difference is not a semantic one.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), declaration (DRagLint.Lint.DeclBody.pas), DRagLint.Lint.DeclBody.TDeclBodyReader.BodyOf (DRagLint.Lint.DeclBody.pas), DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls.CompareSites (DRagLint.Lint.ProjectRules.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Lint.DeclBody, DRagLint.Lint.ProjectRules, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDuplicateDeclSite = record
    Name     : string ;
    Kind     : string ; // 'const' | 'var'
    FileId   : Int64  ;
    StartLine: Integer;
    StartCol : Integer;
    Signature: string ;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), declaration (DRagLint.Storage.SQLite.pas), DRagLint.Lint.ProjectRules.CollectGlobalOnlyUsesEdges (DRagLint.Lint.ProjectRules.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindGlobalOnlyUsesEdges (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindGlobalOnlyUsesEdges.HasSecondLink (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Lint.ProjectRules, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGlobalOnlyEdge = record
    ReaderFileId    : Int64  ;
    DeclFileId      : Int64  ;
    GlobalNames     : string ;
    GlobalCount     : Integer;
    AllInterfaceTyped: Boolean;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Core.Indexer.pas) ?, [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas), [drag-lint]declaration (DRagLint.Doc.Document.pas) ?, [drag-lint]declaration (DRagLint.Doc.Drift.pas) ?, [drag-lint]declaration (DRagLint.Doc.FromBase.pas) ?, [drag-lint]declaration (DRagLint.Doc.Regions.pas) ?, [drag-lint]declaration (DRagLint.Hover.Renderer.pas) ?, [drag-lint]declaration (DRagLint.MCP.Server.pas) ?, [drag-lint]declaration (DRagLint.Parser.DocComments.pas) ?, [drag-lint]declaration (DRagLint.Resolver.TypeAt.pas) ?, [drag-lint]declaration (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.DoDocDrift (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.Hover.DoHover (DRagLint.CLI.Hover.pas) ?, [drag-lint]DRagLint.CLI.Hover.RenderHoverJson (DRagLint.CLI.Hover.pas) ?, [drag-lint]DRagLint.CLI.Hover.RenderHoverMarkdown (DRagLint.CLI.Hover.pas) ?,
  /// [drag-lint]DRagLint.CLI.Hover.RenderHoverPlain (DRagLint.CLI.Hover.pas) ?, [drag-lint]DRagLint.Doc.Document.TDocumenter.BuildForSymbol (DRagLint.Doc.Document.pas), [drag-lint]DRagLint.Doc.Document.TDocumenter.ExistingDocFor (DRagLint.Doc.Document.pas), [drag-lint]DRagLint.Doc.Document.TDocumenter.ExistingDocForSymbol (DRagLint.Doc.Document.pas), [drag-lint]DRagLint.Doc.Drift.StaleEngineTags (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.TDocDrift.Analyze/3 (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas) ?, [drag-lint]DRagLint.Doc.FromBase.HoverDoc (DRagLint.Doc.FromBase.pas) ?, [drag-lint]DRagLint.Doc.FromBase.Merge (DRagLint.Doc.FromBase.pas) ?, [drag-lint]DRagLint.Doc.FromBase.ShownDoc (DRagLint.Doc.FromBase.pas) ?, [drag-lint]DRagLint.Doc.Regions.TDocBlockScanner.BuildStandaloneFor (DRagLint.Doc.Regions.pas) ?, [drag-lint]DRagLint.Doc.Regions.TDocCommentMerger.MergeComment (DRagLint.Doc.Regions.pas) ?,
  /// [drag-lint]DRagLint.Doc.Regions.TDocRegions.MergeComment (DRagLint.Doc.Regions.pas) ?, [drag-lint]DRagLint.Hover.Renderer.BuildHoverModel (DRagLint.Hover.Renderer.pas) ?, [drag-lint]DRagLint.Hover.Renderer.HoverDocLines (DRagLint.Hover.Renderer.pas) ?, [drag-lint]DRagLint.Hover.Renderer.RenderHoverJson/2 (DRagLint.Hover.Renderer.pas) ?, [drag-lint]DRagLint.Hover.Renderer.RenderHoverMarkdown (DRagLint.Hover.Renderer.pas) ?, [drag-lint]DRagLint.Hover.Renderer.RenderHoverPlain (DRagLint.Hover.Renderer.pas) ?, [drag-lint]DRagLint.Hover.Renderer.WikiIndicatorLines (DRagLint.Hover.Renderer.pas) ?, [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.DocDriftPart (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.Lint.DocRules.TDocLintRules.FixEditsForDocDrift (DRagLint.Lint.DocRules.pas) ?, [drag-lint]DRagLint.LSP.Completion.TLspCompletion.MakeCompletionItem (DRagLint.LSP.Completion.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas) ?,
  /// [drag-lint]DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas), [drag-lint]DRagLint.MCP.Server.TMCPServer.FormatDocAsJson (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.Parser.DocComments.HasAnyRecognizedTag (DRagLint.Parser.DocComments.pas) ?, [drag-lint]DRagLint.Parser.DocComments.TDocCommentParser.Dispatch (DRagLint.Parser.DocComments.pas), [drag-lint]DRagLint.Parser.DocComments.TDocCommentParser.ParseLoose (DRagLint.Parser.DocComments.pas), [drag-lint]DRagLint.Parser.DocComments.TDocCommentParser.ParseOneline (DRagLint.Parser.DocComments.pas), [drag-lint]DRagLint.Parser.DocComments.TDocCommentParser.ParsePasDoc (DRagLint.Parser.DocComments.pas), [drag-lint]DRagLint.Parser.DocComments.TDocCommentParser.ParseXmlDoc (DRagLint.Parser.DocComments.pas), [drag-lint]DRagLint.Query.HoverModel.AssembleHover (DRagLint.Query.HoverModel.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetSymbolDoc (DRagLint.Storage.SQLite.pas),
  /// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.UpsertSymbolDoc (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.V270.DocCref.CheckDocCref (DRagLint.V270.DocCref.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.CLI.Hover, [drag-lint]DRagLint.Core.Indexer, [drag-lint]DRagLint.Core.Interfaces, [dclDragLintWizard,drag-lint]DRagLint.Core.Model, [drag-lint]DRagLint.Doc.Document, [drag-lint]DRagLint.Doc.Drift, [drag-lint]DRagLint.Doc.FromBase, [drag-lint]DRagLint.Doc.Regions, [drag-lint]DRagLint.Hover.Renderer, [drag-lint]DRagLint.Lint.DocRules, [drag-lint]DRagLint.LSP.Completion, [drag-lint]DRagLint.LSP.Server, [drag-lint]DRagLint.MCP.Server, [drag-lint]DRagLint.Parser.DocComments, [drag-lint]DRagLint.Query.HoverModel, [drag-lint]DRagLint.Resolver.TypeAt, [drag-lint]DRagLint.Storage.SQLite, [drag-lint]DRagLint.V270.DocCref</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TParsedDoc = record
    Format     : TDocFormat           ;
    RawBlock   : string               ;
    Summary    : string               ;
    Remarks    : string               ;
    ReturnsText: string               ;
    Params     : TArray<TDocParam>    ;
    Exceptions : TArray<TDocException>;
    ExampleText: string               ;
    SeeAlso    : TArray<string>       ;
    SinceText  : string               ;
    Deprecated : Boolean              ;
    StartLine  : Integer              ;
    EndLine    : Integer              ;
    HasContent : Boolean              ;
    // v(ADP3 T3): per-tag PRESENCE, independent of content. Summary/ReturnsText
    // parse to '' BOTH when the tag is genuinely absent AND when a human wrote
    // an explicitly empty tag (<summary></summary> / <returns></returns>) --
    // MergeComment's omit-when-empty repair logic needs to tell those two
    // apart (a human's deliberate blank slot is preserved verbatim; a truly
    // absent tag is filled from the harvest/mined facts, or left absent).
    // True whenever the parser matched the tag literally (dfXmlDoc), or found
    // any non-empty content for it (dfPasDoc/dfOneline, which have no
    // "explicitly empty tag" concept of their own). Params need no such flag:
    // a param's PRESENCE is already the fact that its TDocParam entry exists
    // in Params (by name), empty Desc or not.
    HasSummaryTag: Boolean;
    HasReturnsTag: Boolean;
    // v(ADP3 T3b review, Important/Minor 1): same PRESENCE-vs-content distinction
    // as HasSummaryTag/HasReturnsTag, for <example> -- ExampleText <> '' cannot
    // tell "no <example> tag" apart from a human's deliberate, empty
    // <example></example>, so MergeComment's omit-when-empty repair logic
    // needs this flag to preserve the latter instead of silently dropping it.
    HasExampleTag: Boolean;
    // v(ADP3 T3b review round 3, NEW IMPORTANT): same PRESENCE-vs-content
    // distinction as HasSummaryTag/HasReturnsTag/HasExampleTag, for <since>.
    // SinceText <> '' could not tell "no <since> tag" apart from a human's
    // deliberate, empty <since></since>, AND (the actual reported bug) it
    // meant MergeComment's repair path had no way to gate <since>'s PRESENCE
    // from a stripped ("is this genuinely standalone, not nested inside
    // <exception>/<example>/<deprecated>") view without ALSO reading its
    // CONTENT from that same stripped view -- which silently deleted
    // legitimately-nested content, and in one shape (<since><deprecated>...
    // </deprecated></since>) deleted the ENTIRE hand-written comment, because
    // both <since> and <deprecated> independently stripped each other out of
    // existence. See TDocRegions.MergeComment's own remarks for the fix.
    HasSinceTag: Boolean;
    // v(ADP3 T3b review round 3, STRUCTURAL 1): same PRESENCE-vs-content
    // distinction, for <remarks> -- added so MergeComment's remarks-prose
    // emission can also gate on a stripped ("genuinely standalone") view
    // instead of reading AExisting.Remarks unconditionally, which is exactly
    // what let a <remarks> nested inside <example>/<exception>/<deprecated>
    // become the engine's real remarks prose (with the facts fence wrongly
    // attaching to it) -- reported reproduction, see MergeComment's own
    // remarks. Remarks <> '' was ALREADY relied upon elsewhere (e.g.
    // HasAnyRecognizedTag in DRagLint.Parser.DocComments.pas) as a stand-in
    // for this exact flag, in the absence of one -- this field replaces that
    // stand-in with a real presence signal wherever it matters.
    HasRemarksTag: Boolean;
    // v(ADP3 T3b review, Important 2): the message text from a hand-written
    // <deprecated>message</deprecated> tag; '' for a bare <deprecated/> (or
    // <deprecated />), and '' when the tag is absent (test Deprecated itself
    // for presence, same as before -- this field only ever HOLDS a payload,
    // it does not replace the presence signal). Populated by ParseXmlDoc only
    // (dfXmlDoc); ParsePasDoc's own @deprecated has never captured a trailing
    // message either, before or after this change -- that is a separate,
    // pre-existing PasDoc gap, out of this task's scope.
    DeprecatedText: string;
    // v(ADP3 T3b review, Critical 1 fix): parallel to SeeAlso (same length,
    // same index correspondence) -- True when that entry's SOURCE tag was
    // bare '<see cref="X"/>', False when it was '<seealso cref="X"/>'. RxSee's
    // own (?:see|seealso) alternation conflates both spellings into ONE
    // SeeAlso array (correct for every OTHER consumer -- hover, the index --
    // which legitimately wants every related-symbol mention regardless of
    // which spelling the author used); MergeComment's repair path is the ONE
    // consumer that must round-trip the author's ORIGINAL tag spelling
    // verbatim (a <see> is an inline cross-reference, a <seealso> is a
    // separate top-level entry -- they render differently, so silently
    // rewriting one as the other is a fabrication as well as a destruction).
    // ParsePasDoc's own @see has no bare-<see>-vs-<seealso> distinction to
    // make (PasDoc has one @see tag, not two), so it always reports False
    // (rendered as <seealso>, matching this field's pre-existing behaviour).
    SeeAlsoIsInline: TArray<Boolean>;
    // Raw JSON strings from storage (populated by GetSymbolDoc for renderers).
    // FillChar zeroes these; empty means not stored or not retrieved.
    ParamsJsonRaw    : string;
    ExceptionsJsonRaw: string;
    SeeAlsoJsonRaw   : string;
  end; // record

  // v0.16 Task 13: .drag-lint.json "docs" section config.
  // CaptureLooseComments: when False (default), loose // and {..} regions
  //   preceding a symbol are ignored by FindDocRegionAbove.
  // ImplPrecedence: reserved for future use; 'interface' is the only
  //   behavior in v0.16.
  // AllowBlankLineGap: number of blank lines permitted between a doc region
  //   and the following symbol declaration. Default 1.
  /// <summary><!-- drag-lint:auto sum -->v0.16 Task 13: .drag-lint.json "docs" section
  /// config. CaptureLooseComments: when False (default), loose // and {..} regions
  /// preceding a symbol are ignored by FindDocRegionAbove. ImplPrecedence: reserved for
  /// future use; 'interface' is the only behavior in v0.16. AllowBlankLineGap: number of
  /// blank lines permitted between a doc region and the following symbol declaration.
  /// Default 1.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.Common.pas) ?, [drag-lint]declaration (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]declaration (DRagLint.Core.Indexer.pas) ?, [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas), [drag-lint]DRagLint.CLI.IndexRun.AddPeerFiles (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.BuildPlanItem (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestRecreate (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.OutlineFreshParse (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.Core.Indexer.TIndexer.Create/3 (DRagLint.Core.Indexer.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Core.Model.DefaultDocConfig (DRagLint.Core.Model.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.Common, [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Core.Indexer, [drag-lint]DRagLint.Core.Model</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocConfig = record
    CaptureLooseComments: Boolean;
    ImplPrecedence      : string ;
    AllowBlankLineGap   : Integer;
  end;

  /// <summary>How the 'Catches:' doc fact (the exceptions a routine HANDLES,
  /// INBOX-report-exceptions-raised-and-handled gap 3) is rendered: which
  /// routines count as "showing a dialog", and how many entries the line
  /// may carry. Parsed from the manifest's docs block (docs.dialog_routines,
  /// docs.max_handles) and threaded to every renderer -- document, doc-drift,
  /// hover, LSP -- so the writer and the checker cannot disagree.</summary>
  /// <remarks>
  /// DialogRoutines is matched on the LAST dotted segment, case-insensitively,
  /// so a configured 'Application.MessageBox' and a bare 'MessageBox' both hit
  /// a call written either way. That looseness is deliberate: the fact carries
  /// the routine that matched as its witness, so a false hit is visible.
  /// An EMPTY list is the feature's off switch (no 'dialog:' disposition is
  /// ever emitted) -- the escape hatch for a project whose error dialog is a
  /// method on a singleton. A zeroed record is therefore "dialogs off, cap at
  /// the default", not "invalid"; construct with Defaults for the built-in set.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas) ?, [drag-lint]declaration (DRagLint.Doc.Batch.pas) ?, [drag-lint]declaration (DRagLint.Doc.Document.pas) ?, [drag-lint]declaration (DRagLint.Doc.Facts.pas) ?, [dclDragLintWizard,drag-lint]declaration (DRagLint.Index.Manifest.pas) ?, [drag-lint]DRagLint.Doc.Document.TDocumenter.BuildFor/10 (DRagLint.Doc.Document.pas) ?, [drag-lint]DRagLint.Doc.Document.TDocumenter.BuildFor/2 (DRagLint.Doc.Document.pas), [drag-lint]DRagLint.Doc.Document.TDocumenter.BuildForSymbol (DRagLint.Doc.Document.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.RenderCatches (DRagLint.Doc.Facts.pas) ?, [drag-lint]DRagLint.Doc.Facts.TDocFactsRenderOptions.Defaults (DRagLint.Doc.Facts.pas), [drag-lint]DRagLint.Doc.Facts.TDocFactsRenderOptions.Make (DRagLint.Doc.Facts.pas) ?,
  /// [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.LoadDocHandlesOptions (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TDocSettings.Defaults (DRagLint.Index.Manifest.pas)</para>
  /// <para>Used in units: DRagLint.Core.Model, DRagLint.Doc.Batch, DRagLint.Doc.Document, DRagLint.Doc.Facts, DRagLint.Index.Manifest</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocHandlesOptions = record
    /// <summary>Routine names whose call in a handler body makes the
    /// disposition 'dialog: name'. Empty = never.</summary>
    DialogRoutines: TArray<string>;
    /// <summary>Cap on rendered entries; overflow is a visible '(+N more)'.
    /// 0 or negative = the default (8).</summary>
    MaxHandles    : Integer;
    /// <summary>The built-in dialog set (ShowMessage, MessageDlg,
    /// Application.MessageBox, Application.HandleException) and a cap of 8.</summary>
    /// <returns>A fully populated record.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Document.TDocumenter.BuildFor/2 (DRagLint.Doc.Document.pas), DRagLint.Doc.Facts.TDocFactsRenderOptions.Defaults (DRagLint.Doc.Facts.pas), DRagLint.Index.Manifest.LoadDocHandlesOptions (DRagLint.Index.Manifest.pas), DRagLint.Index.Manifest.TDocSettings.Defaults (DRagLint.Index.Manifest.pas)</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Defaults: TDocHandlesOptions; static;
  end;

const
  /// <summary>Default cap on 'Catches:' entries; see TDocHandlesOptions.MaxHandles.</summary>
  DOC_HANDLES_DEFAULT_CAP = 8;

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.Wiring.pas) ?, [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas), [drag-lint]declaration (DRagLint.MCP.Server.pas) ?, [drag-lint]declaration (DRagLint.Query.CrossImpact.pas) ?, [drag-lint]declaration (DRagLint.Storage.SQLite.pas) ?, [drag-lint]declaration (DRagLint.Wiring.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.DoUsages (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.Wiring.DoImpact (DRagLint.CLI.Wiring.pas) ?, [drag-lint]DRagLint.CLI.Wiring.ResolvedImpactLevels (DRagLint.CLI.Wiring.pas) ?, [drag-lint]DRagLint.Context.Bundler.TContextBundler.RenderJson (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.TContextBundler.RenderMarkdown (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.LSP.Server.TLSPServer.HandleUsages (DRagLint.LSP.Server.pas) ?,
  /// [drag-lint]DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.MCP.Server.TMCPServer.FormatImpactAsJson (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.Site.Model.SiteImpactLevels (DRagLint.Site.Model.pas), [drag-lint]DRagLint.Site.Model.TSiteLoader.ReadCallers (DRagLint.Site.Model.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindTransitiveCallers (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Wiring.ImpactLevelsForQName (DRagLint.Wiring.pas) ?, [drag-lint]DRagLint.Wiring.WalkResolvedImpact (DRagLint.Wiring.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.QueryVerbs, [drag-lint]DRagLint.CLI.Wiring, [drag-lint]DRagLint.Context.Bundler, [drag-lint]DRagLint.Core.Interfaces, [drag-lint]DRagLint.Core.Model, [drag-lint]DRagLint.LSP.Server, [drag-lint]DRagLint.MCP.Server, [drag-lint]DRagLint.Query.CrossImpact, [drag-lint]DRagLint.Site.Model, [drag-lint]DRagLint.Storage.SQLite, [drag-lint]DRagLint.Wiring</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TImpactLevel = record
    Depth      : Integer       ;
    CallerCount: Integer       ;
    UnitCount  : Integer       ;
    Categories : TArray<string>;
    /// <summary>2.2 LSPS7P: how many of CallerCount this depth reaches through lsp edges ONLY (edges bound from a
    /// DelphiLSP type fact; a caller a DL edge also reaches is not counted); 0 with --dl-only and on an index without facts. Text adds [lsp: N], JSON lsp_callers, when set.</summary>
    LspCallerCount: Integer;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas), [drag-lint]declaration (DRagLint.MCP.Server.pas) ?, [drag-lint]declaration (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.CLI.Wiring.DoSurface (DRagLint.CLI.Wiring.pas) ?, [drag-lint]DRagLint.Context.Bundler.DropCappedMemberDocs (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.StripCommentOnlyLines (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.StripDfmFields (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.TContextBundler.Build (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.TContextBundler.RenderJson (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.TContextBundler.RenderMarkdown (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.TContextBundler.RenderRaw (DRagLint.Context.Bundler.pas) ?,
  /// [drag-lint]DRagLint.MCP.Server.TMCPServer.FormatSurfaceAsJson (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetClassSurface (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.CLI.Wiring, DRagLint.Context.Bundler, DRagLint.Core.Interfaces, DRagLint.Core.Model, DRagLint.MCP.Server, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSurfaceLine = record
    Kind     : string ;
    Text     : string ;
    StartLine: Integer;
    EndLine  : Integer;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas), [drag-lint]declaration (DRagLint.MCP.Server.pas) ?, [drag-lint]declaration (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSlice (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.Context.Bundler.CapTypeBodies (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.OmittedMethodCount (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.TContextBundler.Build (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.TContextBundler.RenderJson (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.TContextBundler.RenderMarkdown (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.MCP.Server.TMCPServer.FormatSliceAsJson (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetSymbolSlice (DRagLint.Storage.SQLite.pas),
  /// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetSymbolSlice.StaleAnchorChunk (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Context.Bundler, [drag-lint]DRagLint.Core.Interfaces, [drag-lint]DRagLint.Core.Model, [drag-lint]DRagLint.MCP.Server, [drag-lint]DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSliceChunk = record
    Kind     : string ;
    Text     : string ;
    StartLine: Integer;
    EndLine  : Integer;
  end;

  /// <summary>One concept topic parsed out of one symbol's doc comment.</summary>
  /// <remarks>
  /// A record, not a class: topics are produced in small arrays, read
  /// once and discarded, and every consumer so far wants value semantics.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas), [drag-lint]declaration (DRagLint.Doc.Wiki.pas) ?, [drag-lint]DRagLint.CLI.Wiki.CollectWikiTopics (DRagLint.CLI.Wiki.pas) ?, [drag-lint]DRagLint.CLI.Wiki.DoWiki (DRagLint.CLI.Wiki.pas) ?, [drag-lint]DRagLint.CLI.Wiki.PrintWikiTopic (DRagLint.CLI.Wiki.pas) ?, [drag-lint]DRagLint.CLI.Wiki.WikiTopicToJson (DRagLint.CLI.Wiki.pas) ?, [drag-lint]DRagLint.Context.Bundler.TContextBundler.Build.MatchWikiTopics (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.TContextBundler.RenderJson (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.TContextBundler.RenderMarkdown (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Doc.Wiki.TWikiParser.MatchScore (DRagLint.Doc.Wiki.pas) ?, [drag-lint]DRagLint.Doc.Wiki.TWikiParser.ParseRawBlock (DRagLint.Doc.Wiki.pas) ?, [drag-lint]DRagLint.Doc.Wiki.TWikiParser.StripTopics (DRagLint.Doc.Wiki.pas) ?,
  /// [drag-lint]DRagLint.Doc.Wiki.TWikiParser.Walk (DRagLint.Doc.Wiki.pas), [drag-lint]DRagLint.Doc.Wiki.TWikiParser.Walk.StartTopic (DRagLint.Doc.Wiki.pas), [drag-lint]DRagLint.Hover.Renderer.WikiIndicatorLines (DRagLint.Hover.Renderer.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.Wiki, DRagLint.Context.Bundler, DRagLint.Core.Model, DRagLint.Doc.Wiki, DRagLint.Hover.Renderer</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TWikiTopic = record
    /// <summary>The human name from the header line, verbatim after trimming.
    /// Empty means a malformed `dl:wiki` line with no name -- kept rather than
    /// dropped so `wiki --check` can REPORT it. A silently ignored header is
    /// indistinguishable from a topic nobody wrote.</summary>
    Name      : string        ;
    Aliases   : TArray<string>;
    /// <summary>Bare or qualified identifiers naming the other participants of
    /// a multi-symbol concept. Unresolved here; `wiki --check` resolves them.</summary>
    SeeCode   : TArray<string>;
    /// <summary>The prose, lines joined with the platform line break. XML-only
    /// lines and anything between the engine's AUTO_BEGIN/AUTO_END fences are
    /// excluded.</summary>
    Body      : string        ;
    /// <summary>The symbol whose doc comment carried the topic. This is the
    /// IMPLICIT SeeCode entry -- the block's own location is a code location,
    /// so a single-owner topic needs no SeeCode line at all.</summary>
    OwnerQName: string        ;
    OwnerKind : string        ;
    FilePath  : string        ;
    /// <summary>1-based file line of the `dl:wiki` header itself, not of the
    /// comment. This is what the hover indicator navigates to (ruling R3).</summary>
    HeaderLine: Integer       ;
    /// <summary>Which index answered. Printed when the same alias resolves in
    /// more than one database, so the reader can tell them apart.</summary>
    DbPath    : string        ;
  end;

  /// <summary>One symbol_docs row whose raw_block carries a `dl:wiki` marker,
  /// joined to everything the wiki parser needs to place it.</summary>
  /// <remarks>
  /// Declared HERE rather than in DRagLint.Doc.Wiki so that
  /// DRagLint.Storage.SQLite can return it without src\storage acquiring a
  /// dependency on src\doc. This record adds no table and no column -- it is a
  /// projection of columns that already exist -- so neither
  /// DRAGLINT_EXTRACTOR_VERSION nor SCHEMA_VERSION moves for it.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Storage.SQLite.pas) ?, DRagLint.CLI.Wiki.CollectWikiTopics (DRagLint.CLI.Wiki.pas) ?, DRagLint.Context.Bundler.TContextBundler.Build.MatchWikiTopics (DRagLint.Context.Bundler.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindWikiDocBlocks (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.CLI.Wiki, DRagLint.Context.Bundler, DRagLint.Core.Interfaces, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TWikiDocRow = record
    SymbolId : Int64  ;
    QName    : string ;
    Kind     : string ;
    FilePath : string ;
    /// <summary>symbol_docs.start_line: the 1-based file line of the comment's
    /// FIRST line, which is the base the wiki header's own line is offset
    /// from.</summary>
    StartLine: Integer;
    RawBlock : string ;
  end;

  /// <summary>One indexed file's identity for a FRESHNESS comparison: the path
  /// exactly as stored, and the mtime recorded when that file was parsed.</summary>
  /// <remarks>
  /// Exists so a freshness sweep costs ONE query instead of two per file.
  /// GetAllFileIds + GetFilePath + GetFileMTime is the same information at
  /// 2N round trips, which is fine for a hundred-file project index and not
  /// fine for a library index of several thousand -- and a check that gets
  /// skipped because it is slow protects nothing.
  /// A projection of columns that already exist: no table, no column, so
  /// neither DRAGLINT_EXTRACTOR_VERSION nor SCHEMA_VERSION moves for it.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Core.Interfaces.pas), [drag-lint]declaration (DRagLint.Index.Freshness.pas), [drag-lint]declaration (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.CLI.CodeList.HasUnit (DRagLint.CLI.CodeList.pas), [drag-lint]DRagLint.CLI.ConvertApply.ReindexPreview (DRagLint.CLI.ConvertApply.pas), [drag-lint]DRagLint.CLI.OtherVerbs.NamesakeOf (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.QueryVerbs.DoQueryRegions (DRagLint.CLI.QueryVerbs.pas), [drag-lint]DRagLint.CLI.QueryVerbs.StampsHoldFolder (DRagLint.CLI.QueryVerbs.pas), [drag-lint]DRagLint.CLI.RenewHint.ProjectFilesOfStore (DRagLint.CLI.RenewHint.pas), [drag-lint]DRagLint.CLI.ScmFind.FilesOfIndexes (DRagLint.CLI.ScmFind.pas), [drag-lint]DRagLint.Index.Freshness.ChangedFilePaths (DRagLint.Index.Freshness.pas), [drag-lint]DRagLint.Index.Freshness.ProbeIndexFreshness (DRagLint.Index.Freshness.pas), [drag-lint]DRagLint.Index.Freshness.SizeDiffers (DRagLint.Index.Freshness.pas),
  /// [drag-lint]DRagLint.Index.Freshness.StampState (DRagLint.Index.Freshness.pas), [drag-lint]DRagLint.Index.Freshness.SweepStampStates (DRagLint.Index.Freshness.pas), [drag-lint]DRagLint.Index.PPUnitSource.TPPUnitSourceResolver.LoadLibraryUnits (DRagLint.Index.PPUnitSource.pas), [drag-lint]DRagLint.Query.SyntaxCountVerb.FilesOfIndex (DRagLint.Query.SyntaxCountVerb.pas), [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.IncludeUseReason (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetAllFileStamps (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.CodeList, [drag-lint]DRagLint.CLI.ConvertApply, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.QueryVerbs, [drag-lint]DRagLint.CLI.RenewHint, [drag-lint]DRagLint.CLI.ScmFind, [drag-lint]DRagLint.Core.Interfaces, [drag-lint]DRagLint.Index.Freshness, [drag-lint]DRagLint.Index.PPUnitSource, [drag-lint]DRagLint.Query.SyntaxCountVerb, [drag-lint]DRagLint.Refactor.Rename, [drag-lint]DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFileStamp = record
    /// <summary>Path in the canonical stored form (see NormalizeStoredPath).</summary>
    Path     : string;
    /// <summary>files.mtime_unix as recorded at parse time.</summary>
    MTimeUnix: Int64 ;
    /// <summary>files.size in bytes as recorded at index time; 0 when the row holds none (NULL) or the file was
    /// empty. 0 is never compared (DRagLint.Index.Freshness.SweepStampStates).</summary>
    Size     : Int64 ;
  end;

  // v0.18: resolved caller entry for a context bundle (FilePath pre-resolved
  // from FileId so renderers don't need a store callback).
  /// <summary><!-- drag-lint:auto sum -->v0.18: resolved caller entry for a context
  /// bundle (FilePath pre-resolved from FileId so renderers don't need a store callback).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoContext (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.Context.Bundler.TContextBundler.Build (DRagLint.Context.Bundler.pas), [drag-lint]DRagLint.Context.Bundler.TContextBundler.RenderJson (DRagLint.Context.Bundler.pas) ?, [drag-lint]DRagLint.Context.Bundler.TContextBundler.RenderMarkdown (DRagLint.Context.Bundler.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Context.Bundler, [drag-lint]DRagLint.Core.Model</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TBundleCaller = record
    FilePath   : string ;
    Line       : Integer;
    Col        : Integer;
    ContextText: string ;
    /// <summary>XERJ item 3: derived resolution kind of this caller site (RESOLUTION_*).</summary>
    Resolution : string ;
    /// <summary>Qualified name of the interface method this site reaches the
    /// bundle's target THROUGH (RB-5 P1); empty for a direct caller.</summary>
    Via        : string ;
    /// <summary>2.2 LSPS7P: RESOLVED_BY_LSP when the site's edge was bound from a DelphiLSP type fact; '' otherwise.</summary>
    ResolvedBy : string ;
  end;

  /// <summary>Sites reaching a bundle target through one interface method.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Core.Model.pas), [drag-lint]DRagLint.Context.Bundler.TContextBundler.Build (DRagLint.Context.Bundler.pas)</para>
  /// <para>Used in units: DRagLint.Context.Bundler, DRagLint.Core.Model</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TBundleViaTotal = record
    Via  : string ;
    Count: Integer;
  end;

  // v0.26: compiler diagnostic finding (from dcc64 or msbuild output).
  /// <summary><!-- drag-lint:auto sum -->v0.26: compiler diagnostic finding (from dcc64
  /// or msbuild output).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Analysis.LintTree.pas) ?, [drag-lint]declaration (DRagLint.CLI.Support.pas) ?, [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.CompileCheck.pas) ?, [drag-lint]declaration (DRagLint.Doc.ExampleCheck.pas) ?, [drag-lint]declaration (DRagLint.Refactor.CompileGate.pas) ?, [drag-lint]declaration (DRagLint.Storage.SQLite.pas) ?, [drag-lint]DRagLint.Analysis.LintTree.CompileDependents (DRagLint.Analysis.LintTree.pas) ?, [drag-lint]DRagLint.CLI.DocExamples.TExampleRun.Create (DRagLint.CLI.DocExamples.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.RefreshProjectFindingsCore (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.GateErrorFiles (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LooseFix.ErrorOf (DRagLint.CLI.LooseFix.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoCompileCheck (DRagLint.CLI.OtherVerbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.OtherVerbs.DoLintTree (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoTestStoreFreshness (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.Support.DropCompileCascade (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.NormalizeFindings (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.RestoreLongDirs (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoCheckUnit (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoGhostCheck (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoUsesFix.TryEdit (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.ErrorSignatures (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.Diagnostics.CompileCheck.TCompileChecker.ExposeUnparsedFailure (DRagLint.Diagnostics.CompileCheck.pas), [drag-lint]DRagLint.Diagnostics.CompileCheck.TCompileChecker.InsertFindings (DRagLint.Diagnostics.CompileCheck.pas) ?,
  /// [drag-lint]DRagLint.Diagnostics.CompileCheck.TCompileChecker.ParseLine (DRagLint.Diagnostics.CompileCheck.pas), [drag-lint]DRagLint.Diagnostics.CompileCheck.TCompileChecker.Run (DRagLint.Diagnostics.CompileCheck.pas) ?, [drag-lint]DRagLint.Diagnostics.CompileCheck.TCompileChecker.RunCommand (DRagLint.Diagnostics.CompileCheck.pas) ?, [drag-lint]DRagLint.Doc.ExampleCheck.BlamedItem (DRagLint.Doc.ExampleCheck.pas) ?, [drag-lint]DRagLint.Doc.ExampleCheck.CheckExamplesOfUnit (DRagLint.Doc.ExampleCheck.pas) ?, [drag-lint]DRagLint.Doc.ExampleCheck.FirstError (DRagLint.Doc.ExampleCheck.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas) ?, [drag-lint]DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas) ?, [drag-lint]DRagLint.Refactor.CompileGate.DccMessages (DRagLint.Refactor.CompileGate.pas) ?, [drag-lint]DRagLint.Refactor.CompileGate.GateMessageReport.Build (DRagLint.Refactor.CompileGate.pas) ?,
  /// [drag-lint]DRagLint.Refactor.CompileGate.GateMessageReport.Shown (DRagLint.Refactor.CompileGate.pas) ?, [drag-lint]DRagLint.Refactor.CompileGate.IsWarningOrHint (DRagLint.Refactor.CompileGate.pas) ?, [drag-lint]DRagLint.Refactor.CompileGate.MessageMatchKey (DRagLint.Refactor.CompileGate.pas) ?, [drag-lint]DRagLint.Refactor.CompileGate.NewCompilerMessages (DRagLint.Refactor.CompileGate.pas) ?, [drag-lint]DRagLint.Refactor.CompileGate.WithoutProofMessages (DRagLint.Refactor.CompileGate.pas) ?, [drag-lint]DRagLint.Refactor.GateBaselineCache.StoreGateBaseline (DRagLint.Refactor.GateBaselineCache.pas) ?, [drag-lint]DRagLint.Refactor.GateBaselineCache.TryLoadGateBaseline (DRagLint.Refactor.GateBaselineCache.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindCompilerFindingsForFile (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.InsertCompilerFinding (DRagLint.Storage.SQLite.pas) ?,
  /// [drag-lint]DRagLint.V156.OOA1.Support.TNarrowScan.Run (DRagLint.V156.OOA1.Support.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.Analysis.LintTree, [drag-lint]DRagLint.CLI.DocExamples, [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.LooseFix, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.CLI.UsesVerbs, [drag-lint]DRagLint.Core.Interfaces, [drag-lint]DRagLint.Diagnostics.CompileCheck, [drag-lint]DRagLint.Doc.ExampleCheck, [drag-lint]DRagLint.LSP.Completion, [drag-lint]DRagLint.MCP.Server, [drag-lint]DRagLint.Refactor.CompileGate, [drag-lint]DRagLint.Refactor.GateBaselineCache, [drag-lint]DRagLint.Storage.SQLite, [drag-lint]DRagLint.V156.OOA1.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCompilerFinding = record
    FileId  : Int64  ;
    RawPath : string ;
    Code    : string ; // e.g. 'W1002'
    Severity: string ; // 'Error' | 'Warning' | 'Hint' | 'Information'
    LineNo  : Integer;
    ColNo   : Integer;
    Message : string ;
  end;

  // v0.18: context bundle -- minimum AI-ready slice for a symbol.
  /// <summary><!-- drag-lint:auto sum -->v0.18: context bundle -- minimum AI-ready slice
  /// for a symbol.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Context.Bundler.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoBenchContext (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoContext (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.Context.Bundler.CapTypeBodies (DRagLint.Context.Bundler.pas), [drag-lint]DRagLint.Context.Bundler.OmittedMethodCount (DRagLint.Context.Bundler.pas), [drag-lint]DRagLint.Context.Bundler.TContextBundler.Build (DRagLint.Context.Bundler.pas), [drag-lint]DRagLint.Context.Bundler.TContextBundler.RenderJson (DRagLint.Context.Bundler.pas), [drag-lint]DRagLint.Context.Bundler.TContextBundler.RenderMarkdown (DRagLint.Context.Bundler.pas), [drag-lint]DRagLint.Context.Bundler.TContextBundler.RenderRaw (DRagLint.Context.Bundler.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Context.Bundler</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TContextBundle = record
    Task         : string               ;
    Verb         : string               ;
    QName        : string               ;
    GeneratedAt  : TDateTime            ;
    TokenEstimate: Integer              ;
    Doc          : TParsedDoc           ;
    HasDoc       : Boolean              ;
    ClassSurface : TArray<TSurfaceLine> ;
    ImplSlice    : TArray<TSliceChunk>  ;
    Callers      : TArray<TBundleCaller>;
    { RB-5 P1: sites that reach the target only through an interface method it
      implements (dispatch_edges 'implements'); Via names that method. Rendered
      as its own section, never mixed into Callers. }
    ViaCallers   : TArray<TBundleCaller>;
    { Sites reaching the target through each interface method, BEFORE the
      AMaxCallers cut, as 'Via=count' pairs in ViaCallers order of first
      appearance; the cut list above may show fewer. }
    ViaTotals    : TArray<TBundleViaTotal>;
    ImpactSummary: TArray<TImpactLevel> ;
    { dl:wiki concept topics whose NAME OR ALIAS the task phrase matched.
      Capped at two on purpose: a bundle exists to be small, and a third
      loosely-matching concept note costs more tokens than it repays. }
    WikiTopics   : TArray<TWikiTopic>   ;
    { True only when the qualified name actually resolved to a symbol.
      A caller CANNOT infer this from QName: Build stamps QName with what
      was asked for before it looks anything up, so the pre-existing
      `Bundle.QName = ''` not-found test was DEAD -- a nonexistent symbol
      rendered an empty bundle and exited 0, which is precisely the silent
      empty answer the bare-name fallback was added to stop. }
    Resolved     : Boolean              ;
    { Item 4 / plan C3: calls in the target's body whose refs.external_target is
      set (a project indexed with --library-db). 0 = no such call, and then the
      markdown line and the json key are both OMITTED. }
    LibraryCallCount: Integer           ;
    { Up to three external targets, most frequent first (ties: first seen). }
    LibraryCallTop  : TArray<string>    ;
    { RSV-R2: where the count came from -- 'stored' (refs.external_target only) or
      'oracle' (at least one call was bound at query time by --library-db). '' when
      LibraryCallCount = 0. Carried in the json as library_calls.via. }
    LibraryCallVia  : string            ;
    { XERJ item 2: every capped list says so. TotalCallers is the number of
      distinct call sites BEFORE the --max-callers cut (Length(Callers) is the
      truncated count); CallerCap is the cap that was applied. Omitted callers =
      TotalCallers - Length(Callers). }
    TotalCallers    : Integer           ;
    CallerCap       : Integer           ;
    { CTX-TYPECAP (1.41): a TYPE target's method bodies are capped at BodyCap
      estimated tokens (docs\superpowers\specs\2026-11-03-ctx-typecap-design.md).
      BodyCap = 0 means the cap did NOT engage (uncapped, or the bodies fit), and
      then OmittedBodies is empty. OmittedBodies[i].Text is the omitted body's
      header line (or the class declaration marker), StartLine/EndLine its range;
      BodyFile is the unit they live in. The totals cover impl-method chunks only. }
    BodyCap         : Integer             ;
    BodiesTotal     : Integer             ;
    BodyTokensTotal : Integer             ;
    BodyTokensShown : Integer             ;
    BodyFile        : string              ;
    OmittedBodies   : TArray<TSliceChunk> ;
    OmittedTokens   : TArray<Integer>     ;  { parallel to OmittedBodies }
  end;

const
  /// <summary>CTX-TYPECAP default body budget, in estimated tokens, for a TYPE
  /// target's method bodies (owner ruling 2026-11-01). `context --max-body-tokens 0`
  /// lifts it.</summary>
  CONTEXT_BODY_TOKEN_CAP = 20000;

/// <summary>The one-line "N omitted by cap" note every capped list prints (XERJ item 2).</summary>
/// <param name="AOmitted">How many rows the cap hid (or, with AAtLeast, the minimum known to be hidden).</param>
/// <param name="ACap">The cap that was applied.</param>
/// <param name="AAtLeast">True when only a lower bound is known (the reader fetched cap + 1 rows).</param>
/// <param name="AFlag">The flag that raises the cap, e.g. '--limit'.</param>
/// <param name="ARerun">The value to pass to AFlag to see the hidden rows.</param>
/// <returns>`-- N omitted by cap C; rerun with FLAG V` ("at least N" when AAtLeast).</returns>
/// <remarks>
/// Pure. The note never changes a verb's exit code; it only reports.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Common.ReportCap (DRagLint.CLI.Common.pas), DRagLint.Context.Bundler.TContextBundler.RenderMarkdown (DRagLint.Context.Bundler.pas)</para>
/// <para>Calls: System.SysUtils.Format/2</para>
/// <para>Returns: Format('-- %s%d omitted by cap %d; rerun with %s %d', [if AAtLeast then 'at least ' else '', AOmitted, ACap, AFlag, ARerun])</para>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CapOmittedNote(AOmitted, ACap: Integer; AAtLeast: Boolean; const AFlag: string; ARerun: Integer): string;

/// <param name="AFormat"><!-- drag-lint:auto type -->TDocFormat</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: 'xmldoc'; 'pasdoc'; 'oneline';
/// 'loose'; 'unknown'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Hover.Renderer.RenderHoverJson/2 (DRagLint.Hover.Renderer.pas), DRagLint.MCP.Server.TMCPServer.FormatDocAsJson (DRagLint.MCP.Server.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.UpsertSymbolDoc.BindDoc (DRagLint.Storage.SQLite.pas)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DocFormatToStr     (AFormat : TDocFormat     ): string;
/// <param name="ASection"><!-- drag-lint:auto type -->TUnitUseSection</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: 'interface'; 'implementation';
/// 'program'; 'package'; 'unknown'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.OtherVerbs.DoDumpParseUses (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.QueryVerbs.DoQueryUnitUsageProjectWide (DRagLint.CLI.QueryVerbs.pas), DRagLint.Index.IncludeUses.BuildFileIncludeRows (DRagLint.Index.IncludeUses.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ReplaceHeaderUnits (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.UpsertUnitUse (DRagLint.Storage.SQLite.pas)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UnitUseSectionToStr(ASection: TUnitUseSection): string;
/// <param name="AStr"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->TUnitUseSection -- Observed: uusInterface;
/// uusImplementation; uusProgram; uusPackage.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindUsersOfUnit (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetUnitUsesForFile (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Pure</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function StrToUnitUseSection(const AStr: string): TUnitUseSection          ;
/// <summary>The one JSON string escaper: the text between the quotes of a JSON string for S.</summary>
/// <param name="S">The raw text.</param>
/// <param name="AAsciiOnly">False: quote, backslash and control characters are escaped (\b \t \n \r short forms,
/// \uXXXX else), other characters pass through. True: quote and backslash, and every character outside #32..#126
/// as \uXXXX, so the text is plain 7-bit ASCII (the settings file).</param>
/// <returns>The escaped text, without surrounding quotes.</returns>
/// <remarks>Pure.</remarks>
function JsonEscape(const S: string; AAsciiOnly: Boolean = False): string;  // dl:ok default-parameter@4605 -- REVIEWED 2026-12-24 MCPCLI27: the default keeps every caller's output
/// <param name="AParams"><!-- drag-lint:auto type -->const TArray&lt;TDocParam &gt;</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: '[' + string.Join(',', Parts) +
/// ']'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.UpsertSymbolDoc.BindDoc (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: DRagLint.Core.Model.JsonEscape, System.SysUtils.Format/2, System.SysUtils.TStringHelper.Join/2</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.Model.JsonEscape"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.TStringHelper.Join"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParamsToJson    (const AParams    : TArray<TDocParam    >): string;
/// <param name="AExceptions"><!-- drag-lint:auto type -->const TArray&lt;TDocException&gt;</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: '[' + string.Join(',', Parts) +
/// ']'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.UpsertSymbolDoc.BindDoc (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: DRagLint.Core.Model.JsonEscape, System.SysUtils.Format/2, System.SysUtils.TStringHelper.Join/2</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.Model.JsonEscape"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.TStringHelper.Join"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExceptionsToJson(const AExceptions: TArray<TDocException>): string;
/// <param name="ASeeAlso"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: '[' + string.Join(',', Parts) +
/// ']'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.UpsertSymbolDoc.BindDoc (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: DRagLint.Core.Model.JsonEscape, System.SysUtils.Format/2, System.SysUtils.TStringHelper.Join/2</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.Model.JsonEscape"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.TStringHelper.Join"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SeeAlsoToJson(const ASeeAlso: TArray<string>): string             ;

/// <returns><!-- drag-lint:auto type -->TDocConfig</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ParseArgs (DRagLint.CLI.pas), DRagLint.Core.Indexer.TIndexer.Create/2 (DRagLint.Core.Indexer.pas)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DefaultDocConfig: TDocConfig;

{ v(ADP3 T3j review round 1): THE doc-region/declaration attribution predicate.
  ONE declaration, read by all THREE places that decide whether a doc comment
  belongs to a given declaration:

    * DRagLint.Core.Indexer.FindDocRegionAbove   (index-time capture)
    * DRagLint.Doc.Document.FindDocRegionAbove   (the `document --apply` write path)
    * DRagLint.Doc.Strip.StripSymbolRegion       (the `document --strip` remove path)

  It lives HERE, in the lowest layer (this unit's own uses clause is
  System.SysUtils alone), because all three already depend on Core.Model and
  none of them can depend on each other -- Doc.Strip is deliberately
  index-free, and Doc.Document keeps its own copy of the region scan
  specifically so it does not pull in Indexer.

  WHY A SHARED PREDICATE AND NOT THREE CAREFUL COPIES. The Phase 3 T3j defect
  (register S1) was exactly this drift: Doc.Strip copied FindDocRegionAbove's
  WINDOW, claimed in a comment to tolerate "the same gap", and silently omitted
  its GUARD -- so `--strip` deleted a doc block belonging to a different
  symbol. Three copies with a comment asserting they agree is what failed; a
  single declaration both sides read makes that drift structurally impossible. }

const
  /// <summary>Intervening lines tolerated between a doc region's end and its
  /// declaration. Read by TDocumenter's two FindDocRegionAbove call sites and by
  /// TDocStripper.StripSymbolRegion (both branches), and DefaultDocConfig.
  /// AllowBlankLineGap defaults to it -- so the APPLY and STRIP paths cannot
  /// drift apart by way of a stray literal. Changing it moves both together.
  /// <para>ONE DELIBERATE EXCEPTION: index-time capture
  /// (DRagLint.Core.Indexer) passes FDocConfig.AllowBlankLineGap instead, which
  /// is user-settable from JSON, so that path honours the user's configured
  /// value rather than this constant. It merely DEFAULTS to it, via
  /// DefaultDocConfig.</para></summary>
  /// <remarks>v(ADP3 T3j review round 2, Important 2): this DocInsight
  /// previously asserted the no-drift invariant while three of the four sites
  /// still passed a literal 1 -- only StripSymbolRegion actually read the
  /// constant, so raising it to 2 would have widened `--strip` alone and
  /// silently reintroduced the apply/strip asymmetry the comment claimed to
  /// prevent. Fixed by changing the CODE to match the claim, not the claim to
  /// match the code: a comment describing a guard the code does not perform is
  /// the documented root cause of register S1 (see the block comment on
  /// DocRegionFitsDecl below).</remarks>
  DOC_ALLOW_GAP = 1;

/// <summary>True when a doc-comment region ending at 1-based line AEndLine is
/// close enough to a declaration at 1-based ADeclLine to be attributed to it:
/// the region must end within AAllowGap lines above the declaration.</summary>
/// <param name="AEndLine">1-based last line of the candidate doc region.</param>
/// <param name="ADeclLine">1-based declaration line the region might belong to.</param>
/// <param name="AAllowGap">Tolerated intervening lines; 1 everywhere today.</param>
/// <returns>True when AEndLine is in [ADeclLine - 1 - AAllowGap, ADeclLine - 1].</returns>
/// <remarks>
/// Proximity only. It says nothing about WHAT occupies the gap -- pair
/// it with NoDeclarationInGap (or use DocRegionFitsDecl, which is both).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.Indexer.FindDocRegionAbove (DRagLint.Core.Indexer.pas), DRagLint.Core.Model.DocRegionFitsDecl (DRagLint.Core.Model.pas), DRagLint.Doc.Document.FindDocRegionAbove (DRagLint.Doc.Document.pas), DRagLint.Doc.Strip.TDocStripper.StripSymbolRegion (DRagLint.Doc.Strip.pas), DRagLint.Index.CommentFacts.ExtractCommentFacts.DeclBelow (DRagLint.Index.CommentFacts.pas)</para>
/// <para>Calls: System.Math.InRange/3</para>
/// <para>Returns: InRange(AEndLine, ADeclLine - 1 - AAllowGap, ADeclLine - 1)</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.Math.InRange"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DocRegionInGapWindow(AEndLine, ADeclLine, AAllowGap: Integer): Boolean;

/// <summary>True when NO other declaration starts strictly between a doc
/// region's end line and ADeclLine -- i.e. the region is not separated from
/// ADeclLine by some other declaration that owns it instead.</summary>
/// <param name="AEndLine">1-based last line of the candidate doc region.</param>
/// <param name="ADeclLine">1-based declaration line the region might belong to.</param>
/// <param name="ASymStartLines">Every symbol's 1-based StartLine in the same
/// file, INCLUDING ADeclLine's own, sorted ASCENDING. The ascending order is
/// load-bearing: the scan stops at the first entry >= ADeclLine, which both
/// bounds the cost on symbol-heavy files and is what excludes ADeclLine's own
/// entry from consideration. An EMPTY array means "no symbol table available"
/// and the check is vacuously True -- a caller without one must add its own
/// safeguard (see DRagLint.Doc.Strip.StripSymbolRegion's blank-line fallback).</param>
/// <returns>True when the gap contains no other declaration.</returns>
/// <remarks>
/// Blank lines are never symbol start lines, so a region separated
/// from its declaration by blank lines alone always passes. This is the guard
/// added by adp2-docregion-fix, and it is deliberately about DECLARATIONS
/// rather than blankness: an ordinary comment in the gap is tolerated on
/// purpose, because the doc comment above it still belongs to ADeclLine.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.Indexer.FindDocRegionAbove (DRagLint.Core.Indexer.pas), DRagLint.Core.Model.DocRegionFitsDecl (DRagLint.Core.Model.pas), DRagLint.Doc.Document.FindDocRegionAbove (DRagLint.Doc.Document.pas)</para>
/// <para>Returns: True</para>
/// <para>Pure</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NoDeclarationInGap(AEndLine, ADeclLine: Integer;
  const ASymStartLines: TArray<Integer>): Boolean;

/// <summary>The full attribution test: DocRegionInGapWindow AND
/// NoDeclarationInGap. Use this unless you need the two halves apart.</summary>
/// <param name="AEndLine">1-based last line of the candidate doc region.</param>
/// <param name="ADeclLine">1-based declaration line the region might belong to.</param>
/// <param name="AAllowGap">Tolerated intervening lines; 1 everywhere today.</param>
/// <param name="ASymStartLines">See NoDeclarationInGap -- sorted ascending, and
/// an empty array makes the declaration half vacuous.</param>
/// <returns>True when the region should be attributed to ADeclLine.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.Strip.TDocStripper.StripSymbolRegion (DRagLint.Doc.Strip.pas)</para>
/// <para>Calls: DRagLint.Core.Model.DocRegionInGapWindow, DRagLint.Core.Model.NoDeclarationInGap</para>
/// <para>Returns: DocRegionInGapWindow(AEndLine, ADeclLine, AAllowGap)</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.Model.DocRegionInGapWindow"/>
/// <seealso cref="DRagLint.Core.Model.NoDeclarationInGap"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DocRegionFitsDecl(AEndLine, ADeclLine, AAllowGap: Integer;
  const ASymStartLines: TArray<Integer>): Boolean;

{ v(ADP3 T3i): THE CALL-SITE REF-KIND UNIVERSE. ONE declaration, read by the
  pass that WRITES resolved call edges and by both queries that read the
  UNRESOLVED complement of those edges.

  THIS LIST IS THE SINGLE SOURCE FOR WHO READS THE DECLARATION (round 4). Any
  other comment or test header that needs the readership points HERE and states
  no count of its own -- the count grew from three sites to six during review
  round 2, and a copy elsewhere would have been left asserting three.
  SIX SITES, NINE READ POINTS:

    * DRagLint.Parser.Delphi13                        (emits the kind; x3)
    * TSQLiteSymbolStore.ResolveCallTargets           (writes call_edges)
    * TSQLiteSymbolStore.FindUnresolvedNameCallers    (reads the complement)
    * TSQLiteSymbolStore.GetAmbiguousCalls            (reads the complement)
    * DRagLint.Lint.ClassMetrics (x2)                 (RFC / feature-envy)
    * DRagLint.FormsMap.FindFormViaHook               (proc-var hook call sites)

  WHY IT HAS TO BE ONE DECLARATION -- register item E1, the defect this fixes.
  ResolveCallTargets resolves ONLY kind='call' refs, so a ref of any other kind
  can never own a call_edges row. Both readers defined "unresolved" as "names a
  known routine AND has no certain call_edges row" WITHOUT restating the kind
  restriction, so their complement was taken against a WIDER universe than the
  writer's: every non-call ref that happens to carry a routine's name fell into
  the unresolved bucket. After 9d7e641 (member-access on typed receivers) that
  became systematic -- a dotted call emits BOTH a 'call' ref and a co-located
  'member-access' ref at the identical span, so EVERY resolved call was also
  reported as unverified. Symptoms: `ambiguous-calls` listed resolved sites and
  returned 4 rows for 3 sites; `document`'s Called-from listed a caller that
  provably calls a DIFFERENT same-named method. type_use refs leaked the same
  way, which is why a CLASS acquired a "Called from:" line built from mere type
  mentions -- a fact "Used in units:" already carries properly.

  The complement is only meaningful against the writer's own universe, so the
  universe is declared once here and every side reads it. This is the T3j/S1
  lesson applied: a single declaration both sides read removes the drift channel.

  EXACTLY WHAT IS PROVEN, and it is deliberately not phrased as "impossible"
  (T3i review round 2). Renaming REF_KIND_CALL and rebuilding leaves GREEN:
  run_ambiguous_calls, run_calledfrom_resolved, run_callsite_kind_universe,
  run_resolve_targets, run_doc_no_self_caller and run_store_tests -- i.e. the
  parser, the writer, both complement readers and BOTH ClassMetrics filters are
  demonstrated to move in lockstep (run_store_tests was independently shown to
  cover those filters: pointing them at a different literal reddens feature-envy
  and high-response).

  FormsMap.FindFormViaHook is covered too (T3i review round 3 -- an earlier
  revision of this comment claimed the opposite and was WRONG). Killing the hook
  route at the DATA level -- re-kinding the single 'call' ref to ThingHook that
  the query depends on -- turns run_formsmap's v4 navigation cell from
  "frmRoot4 -> 'Plan' -> frmHooked4" into "(no path from MAIN)", which its
  regex at :88 does not match, so the runner goes RED. The query is that route's
  only data source and the direct fan-in is designed to dead-end, so the check
  discriminates exactly as its name says.

  Why the earlier claim was wrong is worth keeping: the mutation that "proved"
  it was applied to a Win64 build, while DLTester DLT.T3s6.Formsmap (and DLTester DLT.T3s11.Wiring)
  default to src\cli\Win32\Debug\drag-lint.exe, which no Win64 build refreshes.
  The mutated code was never executed. An under-claim is safer than an
  over-claim but it is not free -- as written it would have sent a later
  implementer to build a fixture for a non-problem. Verify a negative result
  reached the binary under test before recording it.

  DISCLOSED CONSEQUENCE -- CLOSED 2026-08-10 (v20b), but kept in full because the
  SHAPE of the fix is the point; see the closing note at the end of this block. A
  paren-less dotted invocation in EXPRESSION position -- `N:= Obj.Func;`,
  `T:= TThing.Create;` -- emits no 'call' ref at all, only 'member-access'.
  Such a site is therefore outside this universe, and it was already invisible
  to every other call-graph surface (Calls:, find-callers --resolved,
  call-path, call-tree) because ResolveCallTargets never walked it either. It
  leaked into exactly one bucket by accident, and unreliably: the same kind
  covers ordinary property and event access, so the leak carried far more
  noise than signal. Making those sites first-class means EMITTING a call ref
  for them, which changes what is INDEXED and fixes every surface at once.
  Name-based discovery (`query find-callers`, FindCallersByName) is kind-blind
  and still finds them. Pinned by tests/callresolve/run_callsite_kind_universe.ps1.

  HOW IT WAS CLOSED (v20b), and why NOT by the route named just above. Emitting a
  second 'call' ref for those sites would place a co-located TWIN beside the one a
  PARENTHESISED dotted call already emits, double-counting every such caller.
  Instead ResolveCallTargets widens only ITS OWN query to
  `kind = 'call' OR kind = 'member-access'`, while CallSiteRefKindSql -- the
  COMPLEMENT universe the unresolved-site queries read -- is left exactly as it
  was. Widening BOTH is precisely register item E1 above: every resolved call
  would be reported as unverified again.

  Two guards keep the widening honest, both in ResolveCallTargets:
    * a member-access ref earns an edge only when its target is a ROUTINE kind --
      ordinary property/field/event access shares this kind and must not become a
      fake call site; and
    * a member-access ref co-located with a real 'call' ref is skipped, so a
      parenthesised call still yields exactly one edge.

  run_callsite_kind_universe.ps1's ParenlessExpr assertion FLIPPED from EXCLUDES
  to INCLUDES, and its ambiguous-calls and ReadsProperty/CallsFire checks are the
  regression fence for the two guards.

  2.8 CTORCALL28: a reader that asks WHICH ROUTINES A SITE RUNS must therefore not
  test for kind 'call' alone. CallSiteSql in DRagLint.Index.CallSites is the test:
  a 'call' row, or a 'member-access' / 'read' row that owns a call edge or has
  external_kind 'parenless-call' (a routine of the library, which has no edge). }

const
  /// <summary>The refs.kind value that denotes a CALL SITE, and thereby the
  /// universe ResolveCallTargets resolves and both unresolved-call queries take
  /// their complement against. Read it instead of writing the literal, so the
  /// writer and the readers can never disagree about what a call site is.
  /// <para>Other kinds ('read', 'write', 'type_use', 'member-access',
  /// 'event-binding', ...) are usage references. They are never resolved to a
  /// call target, so they must never be counted as unresolved calls either --
  /// see the block comment above.</para></summary>
  REF_KIND_CALL = 'call';

  /// <summary>Exception facts written at extraction (spec
  /// 2026-10-26-extract-raise-handle-facts). Each is an ADDED row: the read /
  /// type_use / call rows at the same site are kept. None is resolved to a
  /// call target. RAISE: `raise T.Create*(..)`, name = T, receiver = its
  /// qualifier. RAISE_EXPR: any other `raise X` (root identifier).
  /// RERAISE: bare `raise;`. HANDLE: `on [E:] T do`, name = T.
  /// HANDLE_ALL: an `except` with no handler (name 'except') and the `else`
  /// after handlers (name 'else').</summary>
  /// <remarks>Emitted only by a deep (usage-ref) parse, like 'read'. Spec
  /// 2026-11-06-raise-handle-type-facts: on RERAISE, and on a RAISE_EXPR naming the
  /// handler variable, receiver_text is the TYPE of the nearest enclosing `on .. do`
  /// ('' under a bare except, an else, or outside a handler). RAISE and HANDLE get
  /// symbol_id from the resolver when the DB holds the type.</remarks>
  REF_KIND_RAISE      = 'raise';
  /// <summary>See REF_KIND_RAISE.</summary>
  REF_KIND_RAISE_EXPR = 'raise-expr';
  /// <summary>See REF_KIND_RAISE.</summary>
  REF_KIND_RERAISE    = 'reraise';
  /// <summary>See REF_KIND_RAISE.</summary>
  REF_KIND_HANDLE     = 'handle';
  /// <summary>See REF_KIND_RAISE.</summary>
  REF_KIND_HANDLE_ALL = 'handle-all';
  /// <summary>1.52 EXTP: a receiver a member write goes THROUGH (`edtF1.DataBinding.DataField := X` gives
  /// edtF1 and DataBinding one such ref each; the written member and a leading Self get none). The resolver
  /// binds it to the symbol of the read / member-access ref on the same token; usages counts it as a write.</summary>
  REF_KIND_WRITE_THROUGH = 'write-through';
  /// <summary>2.16: how symbols.signature begins for `property Font;` when a class of the LIBRARY gives it the type; behind it
  /// stands the type as the library writes it. A type from an ancestor in the same index is stored as `: T`, one blank.</summary>
  PROP_TYPE_FROM_LIBRARY = ':  ';
  /// <summary>E-IS-NEVER-TRUE: symbols.directives of a class declared `class sealed`; '' on any
  /// other class. A sealed class has no descendants, so what it does not implement nobody below it
  /// can, the fact is-never-true stands on.</summary>
  CLASS_DIRECTIVE_SEALED = 'sealed';
  /// <summary>2.5 THREADVARFLAG25: symbols.directives of a unit variable (skVarDecl) declared in a `threadvar`
  /// block -- one copy per thread; '' on a variable of a plain `var` block.</summary>
  /// <remarks>Taken from the parse tree (the declVars node's kThreadvar keyword), so a threadvar keyword in the
  /// active branch of a conditional block counts and one in a comment or an inactive branch does not. Read by the
  /// purity stage's memo-cache exemption (TPurityRun.CollectMemoStatics). Pinned by DLTester
  /// DLT.V250threadvarflag25.Flag.</remarks>
  VAR_DIRECTIVE_THREADVAR = 'threadvar';
  /// <summary>E-PARSER-NOREFS: a name a property's `read` / `write` / `stored` specifier gives,
  /// receiver_text = the owning type's qualified name.</summary>
  /// <remarks>Binds refs.symbol_id only: no call edge and no member_accesses row, because a declaration
  /// reads and writes nothing. Emitted only by a deep (usage-ref) parse. Pinned by
  /// tests\autotest\run_parser_norefs.ps1.</remarks>
  REF_KIND_PROP_SPEC = 'property-spec';
  /// <summary>E-PARSER-NOREFS: a field name in a record constant, `(Alpha: 1)`. receiver_text = the record's
  /// path from the constant's declared type: `TBox.Corner`, with `[]` per array level, `TPairs[]`.</summary>
  /// <remarks>Binds refs.symbol_id or refs.external_target only, like REF_KIND_PROP_SPEC.
  /// Emitted only by a deep (usage-ref) parse.</remarks>
  REF_KIND_REC_FIELD = 'record-field';
  /// <summary>symbols.modifiers token of a constant declared by a statement in a routine body
  /// (`const C = F(X);`).</summary>
  /// <remarks>1.71. Its value may be computed at run time and its scope is the enclosing block, from the
  /// declaration on; its parent is the routine, as for an inline var. Test it with IsInlineConst.</remarks>
  CONST_MOD_INLINE = 'inline';
  /// <summary>1.52 EXTGAPS2 (HB6): one entry of an `exports` clause (`exports Foo, U.Bar name 'b';`): the
  /// routine is named, not called. name_text = the routine's last name segment, receiver_text = its
  /// qualifier ('' when bare).</summary>
  /// <remarks>The resolver binds refs.symbol_id like a bare call (ValueOnly): NO call_edges row, so
  /// find-callers --resolved, the call graph and call-path do not list an exports entry as a caller, and
  /// the unresolved-call complement (CallSiteRefKindSql) never counts one. Kind-blind readers (usages,
  /// rename, the unused-symbol rules, find-deadcode) still see the bound ref, so an exported routine is
  /// never dead; check-init roots read it as the 'exported' escape class. Was REF_KIND_CALL with a
  /// certain call edge (150 X1) until 1.52. Emitted only by a deep (usage-ref) parse. Pinned by
  /// DLTester DLT.T2e1.ExportsClauseRefs and run_extgaps2_extraction.ps1.</remarks>
  REF_KIND_EXPORT = 'export';
  /// <summary>1.61 EXT item 10: refs.receiver_text of a receiver longer than the parser's 4096-char
  /// cap. A receiver IS there (so it is never '', which means "bare name"), but its text was not kept.</summary>
  /// <remarks>Not valid Delphi, so no reader can type it or match it against a name: the resolver
  /// declines, lint rules treat it as qualified. A reader that takes "a receiver is recorded" as
  /// proof of an anchored match must test for it (Doc.SymbolFacts EdgeVerified). Pinned by
  /// tests\callresolve\run_receiver_text_long.ps1 (R4).</remarks>
  REF_RECEIVER_TOO_LONG = '(?)';
  /// <summary>E-RENAME-RESIDUE (1.52, lane RENFACT): one subscript `X[...]`, name_text REF_NAME_INDEX_ACCESS,
  /// receiver_text = the subscripted expression (`Bag`, `Shelf.Bag`, `Rack[0]`), span = the bracket group.</summary>
  /// <remarks>The resolver binds it to the DEFAULT array property the subscript reaches -- `Bag[0]` is
  /// TBag.Items without the name -- with a member_accesses row (read / write + accessor), so usages,
  /// find-callers of the accessor and unused-public-symbol see the implicit site. An array, a string, a
  /// library type and an indexed property's own index leave it unbound. Its name never matches an
  /// identifier, so rename never edits one. Emitted only by a deep (usage-ref) parse. Pinned by
  /// DLTester DLT.T170n.V152Renfact.</remarks>
  REF_KIND_INDEX_ACCESS = 'index-access';
  /// <summary>The name_text of every REF_KIND_INDEX_ACCESS ref: not an identifier, by design.</summary>
  REF_NAME_INDEX_ACCESS = '[]';

  /// <summary>The four values of the derived resolution key on caller / callee rows
  /// (XERJ item 3); see TReference.Resolution.</summary>
  RESOLUTION_EXACT     = 'exact';
  /// <summary>See RESOLUTION_EXACT.</summary>
  RESOLUTION_AMBIGUOUS = 'ambiguous';
  /// <summary>See RESOLUTION_EXACT.</summary>
  RESOLUTION_EXTERNAL  = 'external';
  /// <summary>See RESOLUTION_EXACT.</summary>
  RESOLUTION_NAME_ONLY = 'name-only';

  /// <summary>2.2 LSPS7P: call_edges.resolved_by of an edge bound from a DelphiLSP type fact. A DL edge
  /// leaves the column NULL (read back as '').</summary>
  RESOLVED_BY_LSP = 'lsp';
  /// <summary>The text-output tag of a row whose edge is RESOLVED_BY_LSP (leading blank included).</summary>
  LSP_EDGE_TAG = ' [lsp]';

  /// <summary>refs.external_kind of a call through an event property or procedural field:
  /// external_target names the PROPERTY / field; the routine behind it is chosen at run time,
  /// so it is never a routine edge (owner ruling 2026-11-08, E-RECV-UNDECIDABLE D10).</summary>
  EXTERNAL_KIND_INDIRECT  = 'indirect';
  /// <summary>refs.external_kind of a compiler intrinsic call (`TBytes.Create(1, 2)`):
  /// external_target is a synthetic built-in name that no index declares (D08).</summary>
  EXTERNAL_KIND_INTRINSIC = 'intrinsic';
  /// <summary>refs.external_kind of a member-access that is a NAMESPACE SEGMENT of a dotted unit name
  /// (`Lib` in `X2.Lib.Strs.F`, `AnsiStrings` in `System.AnsiStrings.StrComp`): no member of anything.
  /// external_target is the dotted name up to and including the segment -- a unit or a namespace prefix
  /// of one the file's uses clause names (2.2 X3).</summary>
  EXTERNAL_KIND_NAMESPACE = 'namespace';
  /// <summary>refs.external_kind of a ref that names a LIBRARY type (1.67 EXT-CATCH TYU-1): a `type_use`, and since 2.11 a `read`
  /// (`TStringList.Create`), a `raise` / `handle` and a `call` that is a hard cast (`TRect(R)`). external_target names
  /// the type.</summary>
  EXTERNAL_KIND_TYPE      = 'type';
  /// <summary>The synthetic built-in target prefix of a compiler intrinsic written with the `System.`
  /// qualifier (`System.Length`, `System.FillChar`): followed by the intrinsic's name. A NAME, never a
  /// symbol row -- the compiler declares these routines nowhere (2.2 X4).</summary>
  INTRINSIC_SYSTEM_PREFIX = 'System.@intrinsic.';
  /// <summary>The synthetic built-in target of a dynamic-array constructor call. A NAME, never
  /// a symbol row: dead-code / unused-symbol rules see no declaration to judge, and the `@`
  /// keeps it from matching any real qualified name.</summary>
  INTRINSIC_DYNARRAY_CREATE = 'System.@intrinsic.DynArray.Create';
  /// <summary>call_edges.edge_kind (TCallEdge.EdgeKind) of a site that takes a routine's ADDRESS
  /// -- a method-pointer assignment or argument -- instead of calling it (GitHub #24, 1.68
  /// EXT168-GH24ADDR). A call is stored as NULL (TCallEdge.EdgeKind '').</summary>
  /// <remarks>A reader that means "calls" (fan-out, recursion, call-path with --calls-only)
  /// filters `edge_kind IS NULL`; a reader that means "reaches" (dead-code reachability) keeps
  /// both. An index written before 1.68 has no edge_kind column: probe it, every row is a
  /// call.</remarks>
  CALL_EDGE_KIND_ADDRESS = 'address';
  /// <summary>Caller-row `mode` of a site bound to an EVENT property (external_kind
  /// 'indirect'): the site fires whatever handler is assigned at run time.</summary>
  CALLER_MODE_EVENT    = 'event';
  /// <summary>Caller-row `mode` of a site bound to a compiler intrinsic (external_kind
  /// 'intrinsic'): no user routine is called.</summary>
  CALLER_MODE_BUILT_IN = 'built-in';

  /// <summary>1.61 EXT item 11: the member a `for X in L do` calls first, on the iterable L.
  /// The parser emits it as a REF_KIND_CALL spanned on L (see IsForInImplicitSite).</summary>
  FORIN_GET_ENUMERATOR = 'GetEnumerator';
  /// <summary>See FORIN_GET_ENUMERATOR: the REF_KIND_CALL on the enumerator each pass.</summary>
  FORIN_MOVE_NEXT      = 'MoveNext';
  /// <summary>See FORIN_GET_ENUMERATOR: the 'member-access' on the enumerator each pass.</summary>
  FORIN_CURRENT        = 'Current';
  /// <summary>The receiver_text of the MoveNext / Current refs of a for-in is the iterable's
  /// text followed by this: the enumerator GetEnumerator returned.</summary>
  FORIN_ENUMERATOR_SUFFIX = '.GetEnumerator()';
  /// <summary>Synthetic built-in targets of the three for-in members when the iterable is an
  /// array, a string or a set: the compiler enumerates those itself and no index declares a
  /// GetEnumerator for them. Bound with EXTERNAL_KIND_INTRINSIC, like INTRINSIC_DYNARRAY_CREATE.</summary>
  INTRINSIC_FORIN_GET_ENUMERATOR = 'System.@intrinsic.ForIn.GetEnumerator';
  /// <summary>See INTRINSIC_FORIN_GET_ENUMERATOR.</summary>
  INTRINSIC_FORIN_MOVE_NEXT      = 'System.@intrinsic.ForIn.MoveNext';
  /// <summary>See INTRINSIC_FORIN_GET_ENUMERATOR.</summary>
  INTRINSIC_FORIN_CURRENT        = 'System.@intrinsic.ForIn.Current';

/// <summary>1.61 EXT item 11: is this ref one of the three implicit for-in member uses the
/// parser emits on a `for X in L do` (GetEnumerator / MoveNext / Current)?</summary>
/// <param name="ANameText">refs.name_text.</param>
/// <param name="ALineText">The decoded source line the ref starts on.</param>
/// <param name="ACol">refs.start_col, a 1-based character column of ALineText.</param>
/// <returns>True when ANameText is one of the three FORIN_* names and the text at ACol does
/// NOT begin with it as a whole word -- the span holds the iterable, which is the for-in marker.</returns>
/// <remarks>
/// An explicit `L.GetEnumerator` is spanned on its own name and answers False.
/// Case-insensitive, like Delphi. Pure. Pinned by tests\callresolve\DLTester DLT.CR.ForinEnumeratorRefs.
/// TEXT ONLY: an iterable whose first word IS the member's name (`for X in Current do`) reads as
/// explicit here. Callers that hold the ref's receiver_text use the overload that takes it.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.Model.IsForInImplicitSite/4 (DRagLint.Core.Model.pas)</para>
/// <para>Calls: Copy, System.SysUtils.CharInSet/2, System.SysUtils.SameText/2</para>
/// <para>Returns: not SameText(Copy(ALineText, ACol, Length(ANameText)), ANameText)</para>
/// <para>Overload 1 of 2</para>
/// <para>Directives: overload</para>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsForInImplicitSite(const ANameText, ALineText: string; ACol: Integer): Boolean; overload;

/// <summary>1.61 EXTFIX (E6 c): IsForInImplicitSite with the ref's receiver_text, so an iterable
/// literally named Current / MoveNext / GetEnumerator is still told apart from an explicit use.</summary>
/// <param name="ANameText">refs.name_text.</param>
/// <param name="AReceiverText">refs.receiver_text ('' for NULL).</param>
/// <param name="ALineText">The decoded source line the ref starts on.</param>
/// <param name="ACol">refs.start_col, a 1-based character column of ALineText.</param>
/// <returns>True when the text-only overload answers True; or, when the text at ACol is the name itself as a
/// whole word, when the receiver has the shape the parser gives an implied for-in member spanned on an iterable
/// that starts with that word -- GetEnumerator: the receiver begins with the word; MoveNext / Current: it also
/// ends with FORIN_ENUMERATOR_SUFFIX -- and the word is not a member after a '.'.</returns>
/// <remarks>
/// The iterable's own read (receiver ''), an explicit `E.Current` (receiver `E`) and an explicit
/// `L.GetEnumerator().Current` (after a '.') answer False. A REF_RECEIVER_TOO_LONG receiver answers as the
/// text-only overload does. Case-insensitive. Pure. Pinned by tests\autotest\run_forin_site.ps1 (unit) and
/// tests\callresolve\DLTester DLT.CR.ForinNamedIterable (index / rename).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.PurityStage.UnfollowedForInSite (DRagLint.Analysis.PurityStage.pas), DRagLint.Index.CallResolver.TCallResolver.ForInIntrinsicTarget (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas), DRagLint.Refactor.Rename.TRenameRefactoring.Build (DRagLint.Refactor.Rename.pas), DRagLint.Refactor.RenameProof.TProver.CheckForInSites (DRagLint.Refactor.RenameProof.pas) (+1 more)</para>
/// <para>Calls: CharInSet, Copy, DRagLint.Core.Model.IsForInImplicitSite.AfterDot, DRagLint.Core.Model.IsForInImplicitSite.StartsWithWord, DRagLint.Core.Model.IsForInImplicitSite/3, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.EndsWith/2</para>
/// <para>Returns: IsForInImplicitSite(ANameText, ALineText, ACol); StartsWithWord(Iterable, ANameText) and not AfterDot</para>
/// <para>Overload 2 of 2</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 30 lines (full implementation)</para>
/// <para>Directives: overload</para>
/// <seealso cref="DRagLint.Core.Model.IsForInImplicitSite"/>
/// <seealso cref="DRagLint.Core.Model.IsForInImplicitSite.AfterDot"/>
/// <seealso cref="DRagLint.Core.Model.IsForInImplicitSite.StartsWithWord"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.TStringHelper.EndsWith"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsForInImplicitSite(const ANameText, AReceiverText, ALineText: string; ACol: Integer): Boolean; overload;

/// <summary>1.69 EXT169-PARSE INHERITED-EDGE: True when a ref is the call row of a BARE `inherited;` -- receiver_text
/// `inherited`, spanned on the keyword, the target's name implied (it is the enclosing method's).</summary>
/// <param name="ANameText">refs.name_text (the enclosing method's name).</param>
/// <param name="AReceiverText">refs.receiver_text ('' for NULL).</param>
/// <param name="ALineText">The ref's source line, decoded.</param>
/// <param name="ACol">refs.start_col, 1-based character column.</param>
/// <returns>True only when the word `inherited` starts at ACol and ANameText does not follow it on the line; an
/// explicit `inherited Name` and a ref whose line changed on disk answer False.</returns>
/// <remarks>
/// No token of the name sits at such a site: rename edits nothing there (bare `inherited` keeps naming the
/// renamed override group) and never calls it stale; purity follows it through its own bare-inherited scan.
/// Guard: DLTester t3s4 (override-of-library rename), t4e7 (NrTypes p4), t4fs15 (20-control).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.CallRef (DRagLint.Analysis.PurityStage.pas), DRagLint.Refactor.Rename.TRenameRefactoring.Build (DRagLint.Refactor.Rename.pas)</para>
/// <para>Calls: Copy, DRagLint.Core.Model.IsBareInheritedSite.WordAt, System.SysUtils.CharInSet/2, System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(AReceiverText, CInherited) and WordAt(CInherited, ACol); (ANameText = '') or not WordAt(ANameText, P)</para>
/// <seealso cref="DRagLint.Core.Model.IsBareInheritedSite.WordAt"/>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsBareInheritedSite(const ANameText, AReceiverText, ALineText: string; ACol: Integer): Boolean;

/// <summary>1.61 EXT.2 task B: do two recorded receiver texts name the same receiver?</summary>
/// <param name="A">One refs.receiver_text.</param>
/// <param name="B">The other.</param>
/// <returns>True when they are equal ignoring case and NEITHER is REF_RECEIVER_TOO_LONG: two
/// receivers too long to keep are two unknown texts, never a match.</returns>
/// <remarks>
/// '' equals '' (two bare names), as plain equality had it. Pure. Pinned by
/// tests\ReceiverMatchTests.dpr (tests\autotest\run_receiver_match.ps1).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Trace.Walk.TRoutineWalk.ClassifyOps (DRagLint.Charts.Trace.Walk.pas), DRagLint.Charts.Trace.Walk.TTraceWalker.WriteStatementStop (DRagLint.Charts.Trace.Walk.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(A, B) and (A &lt;&gt; REF_RECEIVER_TOO_LONG)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SameKnownReceiver(const A, B: string): Boolean;

/// <summary>The SQL predicate selecting call-site refs, for the queries that
/// build their WHERE clause as text.</summary>
/// <param name="ARefAlias">Table alias (or table name) the predicate should
/// qualify, e.g. 'r' for 'FROM refs r'.</param>
/// <returns>A fragment of the form '&lt;alias&gt;.kind = ''call'''.</returns>
/// <exception cref="EArgumentException">Raised when ARefAlias is blank. An
/// empty alias would silently yield '.kind = ''call''', which is not valid SQL
/// and would surface as an opaque prepare failure far from the mistake.</exception>
/// <remarks>
/// Emits the value of REF_KIND_CALL, so the SQL sites and the Pascal
/// sites share one declaration. Returns a bare predicate with no AND/WHERE, so
/// the caller controls where it is spliced.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FormsMap.FindFormViaHook (DRagLint.FormsMap.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.CallEdgesNeedRebuild (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindUnresolvedNameCallers (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetAmbiguousCalls (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveCallTargets (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: System.SysUtils.Exception.Create/1, System.SysUtils.QuotedStr, System.SysUtils.Trim</para>
/// <para>Returns: ARefAlias + '.kind = ' + QuotedStr(REF_KIND_CALL)</para>
/// <para>Pure</para>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <seealso cref="System.SysUtils.QuotedStr"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CallSiteRefKindSql(const ARefAlias: string): string;

/// <summary>Can a symbol of this kind ever be the TARGET of a call? True for
/// exactly the five ROUTINE kinds.</summary>
/// <param name="AKind">The symbol's kind.</param>
/// <returns>True for skProcedure/skFunction/skMethod/skConstructor/skDestructor.</returns>
/// <remarks>
/// THE SINGLE SOURCE for this question. Do not write the five kinds out
/// again anywhere, and do not describe the complement by listing kinds -- the
/// exempt set is the WHOLE complement, and a comment that enumerates it is
/// wrong the moment a kind is added. That is not hypothetical: T3i's review
/// found two comments describing the complement as "class, interface, record,
/// enum or type alias", a boundary drawn from one caller's coverage rather than
/// from the semantics, which is the same mistake that had already silently
/// deleted the Called-from fact for skEnum and skTypeAlias.
/// It holds because TCallResolver only ever writes a routine into
/// call_edges.target_symbol_id, so for any other kind "names a known routine but
/// has no certain call edge" is not evidence of an unresolved call -- it is
/// evidence the question does not apply.
/// v(ADP3 T3k, Group 2c item 1): MOVED HERE from DRagLint.Doc.Facts'
/// implementation section, where it could not be shared. T3i left this open
/// deliberately -- collapsing the duplicate needed a code change and that round
/// was comments-only -- and named DRagLint.Doc.SymbolFacts' ComputeCoveredBy as
/// the one remaining literal copy of the same five kinds asking the same
/// question. Core.Model rather than Doc.Facts because Doc.Facts already uses
/// Doc.SymbolFacts (in its implementation section), so exporting from there
/// would have made the dependency mutual and pointed the lower-level unit at
/// the higher one. Core.Model owns TSymbolKind, has no uses clause of its own,
/// and is already where this phase put its other shared declarations
/// (REF_KIND_CALL, DocRegionFitsDecl, DOC_ALLOW_GAP) for the same reason: a
/// single declaration read by both sides makes the drift structurally
/// impossible.
/// NOT to be confused with the type-like gate that gives a class/interface/
/// record its "Used in units:" line. Those are two questions and two
/// declarations on purpose -- sharing one set would ADD a brand-new
/// "Used in units:" line to every enum and alias. See Doc.Facts' own comment at
/// that gate.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CallGraph.RoutinesOfBareName (DRagLint.CLI.CallGraph.pas), DRagLint.Diagnostics.FlowChecks.EveryMethodSets (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.LibraryRecordMethod (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.RecordHelperMethod (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check (DRagLint.Diagnostics.FlowChecks.pas) (+12 more)</para>
/// <para>Returns: AKind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor]</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CanBeCallTarget(AKind: TSymbolKind): Boolean;

/// <summary>2.2 EXTRNREAD: whether a refs.external_kind marks an external_target that is NOT a library routine
/// or member the library DB declares: EXTERNAL_KIND_INTRINSIC (a synthetic `System.@intrinsic.Name`, no declaration
/// anywhere) or EXTERNAL_KIND_NAMESPACE (a unit / namespace prefix, no member of anything).</summary>
/// <param name="AKind">refs.external_kind as stored ('' / NULL for a routine target).</param>
/// <returns>True for 'intrinsic' and 'namespace', compared case-insensitively; False for '' and every other kind.</returns>
/// <remarks>Pure. A reader that treats external_target as a library routine (a callers list, a library-symbol
/// count, a library lookup) asks this first. Keep ExternalRoutineOnlySql in step.</remarks>
function ExternalKindIsNoRoutine(const AKind: string): Boolean;  // dl:ok unused-public-symbol@ebf7 -- REVIEWED 2026-12-21 LZ23-5: public so the DLTester white-box tests can call it; the index covers drag-lint.dproj only, not the test project

/// <summary>2.2 EXTRNREAD: the SQL predicate a reader that means "a library routine or member" adds over the refs
/// alias ARefAlias -- `(<alias>.external_kind IS NULL OR <alias>.external_kind NOT IN ('intrinsic', 'namespace'))`.</summary>
/// <param name="ARefAlias">The refs table alias, no dot.</param>
/// <returns>The parenthesised predicate; its two kinds are the ones ExternalKindIsNoRoutine answers True for.</returns>
/// <remarks>Pure. Needs a DB with refs.external_kind (every index since wave 147).</remarks>
function ExternalRoutineOnlySql(const ARefAlias: string): string;

const
  /// <summary>2.1 N29: names a doc or hover line shows of a routine's SQL table list before ' (+N more)'.</summary>
  SQL_TABLE_DISPLAY_CAP = 8;

/// <summary>2.1 N29: the display form of a stored SQL table list (TSymbolFacts.SqlReads / SqlWrites). The index stores
/// every table, ', '-separated; a doc, hover or purity line shows the first SQL_TABLE_DISPLAY_CAP of them and
/// ' (+N more)'.</summary>
/// <param name="ACsv">The stored list, names separated by ', '; '' for none.</param>
/// <returns>ACsv itself when it names at most SQL_TABLE_DISPLAY_CAP tables, else the first ones and ' (+N more)'.</returns>
/// <remarks>Pure. A table name never holds a comma, so splitting on ', ' (the stored separator) is exact.</remarks>
function SqlTablesDisplay(const ACsv: string): string;

/// <summary>1.68 READ168 (GitHub #24): the SQL predicate a reader that means "calls" adds over
/// the call_edges alias AAlias -- `(<alias>.edge_kind IS NULL)` -- so a site that only takes a
/// routine's ADDRESS (edge_kind CALL_EDGE_KIND_ADDRESS) is not counted as a call.</summary>
/// <param name="AAlias">The call_edges table alias in the reader's SQL (e.g. 'ce').</param>
/// <param name="AHasEdgeKind">True when call_edges has the edge_kind column; probe it once per
/// connection with CallEdgeKindExists (DRagLint.Storage.SQLite).</param>
/// <returns>A parenthesised predicate, safe after AND; '(1 = 1)' when AHasEdgeKind is False (an
/// index written before 1.68 holds calls only).</returns>
function CallsOnlyEdgeSql(const AAlias: string; AHasEdgeKind: Boolean): string;

/// <summary>1.68 READ168 (GitHub #24): AEdges without the ADDRESS edges (EdgeKind <> '') -- the
/// outgoing CALLS of a routine, for a reader that means "calls" (recursion, raises, taint, init
/// order, "Calls:" facts).</summary>
/// <param name="AEdges">Rows of ISymbolStore.GetCallEdgesFromSymbol.</param>
/// <param name="AApply">False returns AEdges unchanged (a verb's --calls-only switch, passed through).</param>
/// <returns>The call rows, in their original order (a new array; AEdges is not changed).</returns>
function CallEdgesOnly(const AEdges: TArray<TCallEdge>; AApply: Boolean = True): TArray<TCallEdge>;

/// <summary>1.68 READ168 (GitHub #24): ACallers without the ADDRESS rows (EdgeKind <> '') -- the
/// sites that CALL the target, for a reader that means "calls" ("Called from:", effect / taint /
/// assert rules).</summary>
/// <param name="ACallers">Rows of ISymbolStore.FindResolvedCallers.</param>
/// <param name="AApply">False returns ACallers unchanged (a verb's --calls-only switch, passed through).</param>
/// <returns>The other rows, in their original order (member / bound-usage rows are kept).</returns>
function ResolvedCallsOnly(const ACallers: TArray<TResolvedCaller>; AApply: Boolean = True): TArray<TResolvedCaller>;
/// <summary>The System-unit declaration of a Delphi COMPILER INTRINSIC, for
/// display; '' when AName is not a recognized intrinsic.</summary>
/// <param name="AName">A called identifier as written at the call site.
/// Matched case-insensitively.</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: 'function System.Assigned(var P):
/// Boolean'; 'function System.Length(const S): Integer'; 'procedure System.SetLength(var
/// S; NewLength: Integer)'; 'procedure System.Inc(var X [; N: Integer])'; 'procedure
/// System.Dec(var X [; N: Integer])'; 'function System.Ord(X): Integer'; 'function
/// System.Chr(B: Byte): AnsiChar'; 'function System.High(X): &lt;ordinal&gt;'; 'function
/// System.Low(X): &lt;ordinal&gt;'; 'function System.SizeOf(X): Integer'; 'function
/// System.TypeInfo(X): Pointer'; 'function System.Succ(X): &lt;ordinal&gt;'; 'function
/// System.Pred(X): &lt;ordinal&gt;'; 'function System.Trunc(X: Extended): Int64';
/// 'function System.Round(X: Extended): Int64'; 'function System.Frac(X: Extended):
/// Extended'; 'function System.Abs(X): &lt;numeric&gt;'; 'function System.Sqr(X):
/// &lt;numeric&gt;'; 'function System.Sqrt(X: Extended): Extended'; 'procedure
/// System.Exit [(Result)]'.</returns>
/// <remarks>
/// The set is deliberately RESTRICTED to names virtually never chosen
/// for a user-defined routine, which is why Copy / Insert / Delete / Pos are
/// absent despite being intrinsics: a real method of that name must not be
/// mislabeled. Widening this list is not a free improvement -- every added name
/// is a name some project may legitimately declare.
/// Lives HERE, in the shared base unit, so the hover renderer and the
/// documentation facts builder share ONE list. It was previously private to
/// DRagLint.LSP.Server, and a second copy in the doc layer would have been a
/// second answer to one question -- exactly the drift channel this repo keeps
/// closing.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.Model.IsCompilerIntrinsic (DRagLint.Core.Model.pas), DRagLint.Diagnostics.FlowChecks.MakeStoreParamMode (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TUndeclaredHere.Ask (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.LSP.Server.FillIntrinsicHover (DRagLint.LSP.Server.pas), DRagLint.Resolver.TypeAt.ResolveBareName (DRagLint.Resolver.TypeAt.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Complexity: 25 (cyclomatic, outer body), 27 lines (full implementation)</para>
/// <para>Pure</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IntrinsicSignature(const AName: string): string;

/// <summary>Splits 'TBox&lt;T: class&gt;' into ABare='TBox', AParams='T: class'.
/// Splits on the FIRST '&lt;' and the LAST '&gt;', so nested arguments
/// ('TDictionary&lt;string, TList&lt;T&gt;&gt;') stay intact. Whitespace is trimmed
/// on both parts.</summary>
/// <param name="AText"><!-- drag-lint:auto type -->const string</param>
/// <param name="ABare"><!-- drag-lint:auto type -->out string</param>
/// <param name="AParams"><!-- drag-lint:auto type -->out string</param>
/// <returns>True when AText carried a parameter list; False (ABare=Trim(AText),
/// AParams='') otherwise.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [dclDragLintWizard,drag-lint]DRagLint.Core.Model.StripGenericSegments.FlushSegment (DRagLint.Core.Model.pas), [drag-lint]DRagLint.Parser.Delphi13.ClassBodyOrphanOwner (DRagLint.Parser.Delphi13.pas), [drag-lint]DRagLint.Parser.Delphi13.SameTypeParamCounts (DRagLint.Parser.Delphi13.pas), [drag-lint]DRagLint.Parser.Delphi13.TryWalkClassOrRecord (DRagLint.Parser.Delphi13.pas), [drag-lint]DRagLint.Parser.Delphi13.TryWalkInterface (DRagLint.Parser.Delphi13.pas), [drag-lint]DRagLint.Parser.Delphi13.TryWalkOtherTypeDecl (DRagLint.Parser.Delphi13.pas), [drag-lint]DRagLint.Parser.Delphi13.TryWalkProcType (DRagLint.Parser.Delphi13.pas), [drag-lint]DRagLint.Parser.Delphi13.WalkDeclProc (DRagLint.Parser.Delphi13.pas), [drag-lint]DRagLint.Storage.SQLite.NormalizeAncestorName/2 (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsByQualifiedName (DRagLint.Storage.SQLite.pas),
/// [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ReadByName (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: Copy, Pos, System.SysUtils.Trim</para>
/// <para>Returns: False; True</para>
/// <para>Mutates: ABare (out), AParams (out)</para>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SplitGenericName(const AText: string; out ABare, AParams: string): Boolean;

/// <summary>Number of type PARAMETERS a parameter list declares, or of type
/// ARGUMENTS an argument list carries. Rule: split the text on top-level ';'
/// into constrained groups; in each group count the top-level commas BEFORE
/// the group's first top-level ':' (the whole group when it has no ':') plus
/// one; sum the groups. Constraint commas are therefore NOT parameters:
/// 'T: class, constructor' = 1 and 'S: IUnknown; I: IUnknown' = 2. Plain lists
/// count as before: 'K, V' = 2, 'T' = 1, '' = 0, 'TList&lt;A, B&gt;' = 1. An
/// argument list never carries ':' or ';', so it is top-level commas + 1
/// ('string, TList&lt;T&gt;' = 2). Commas nested inside &lt;...&gt; do not
/// count. Constraints have no parenthesised form, so only '&lt;'/'&gt;' track
/// depth.</summary>
/// <param name="AParamsOrArgs"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->Integer -- Observed: 0.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Diagnostics.LeakProof.TObjectCare.ChainsOf (DRagLint.Diagnostics.LeakProof.pas), DRagLint.Diagnostics.LeakProof.TObjectCare.ChainsOf.IsMeant (DRagLint.Diagnostics.LeakProof.pas), DRagLint.Resolver.TypeAt.FindGenericBaseAnywhere (DRagLint.Resolver.TypeAt.pas), DRagLint.Resolver.TypeAt.FindTypeWithMembers (DRagLint.Resolver.TypeAt.pas), DRagLint.Resolver.TypeAt.HasSeveralArities (DRagLint.Resolver.TypeAt.pas) (+5 more)</para>
/// <para>Calls: Copy, DRagLint.Core.Model.GenericArity.CloseGroup, Trim</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 31 lines (full implementation)</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="DRagLint.Core.Model.GenericArity.CloseGroup"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GenericArity(const AParamsOrArgs: string): Integer;

/// <summary>The last '.'-separated segment of a dotted name, counting only
/// dots at angle-bracket depth 0, so 'TFoo&lt;T&gt;.Bar&lt;U&gt;' -&gt; 'Bar&lt;U&gt;'
/// and 'TFoo&lt;Some.Unit.TBase&gt;.Bar' -&gt; 'Bar'. The segment keeps its own
/// '&lt;...&gt;' list; SplitGenericName takes it apart.</summary>
/// <param name="AName"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: Copy(AName, Start, MaxInt).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Parser.Delphi13.WalkDeclProc (DRagLint.Parser.Delphi13.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsByQualifiedName (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ReadByName (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: Copy</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LastTopLevelSegment(const AName: string): string;

/// <summary>Every '.'-separated segment (dots at angle-bracket depth 0 only)
/// with its own '&lt;...&gt;' list removed, dots kept, so an impl header
/// 'TFoo&lt;T&gt;.Bar&lt;U&gt;' -&gt; 'TFoo.Bar' and a query input
/// 'Unit.TList&lt;T&gt;.Add' -&gt; 'Unit.TList.Add'. Symbols are stored under
/// BARE names since schema v23, so any dotted name compared against
/// qualified_name must pass through this first.</summary>
/// <param name="AName"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: ''.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Context.Bundler.ResolveUniqueName (DRagLint.Context.Bundler.pas), DRagLint.Parser.Delphi13.TV163Collector.GatherClasses (DRagLint.Parser.Delphi13.pas), DRagLint.Parser.Delphi13.TV163Collector.GatherMembers (DRagLint.Parser.Delphi13.pas), DRagLint.Parser.Delphi13.TV163Collector.PushClassScope (DRagLint.Parser.Delphi13.pas), DRagLint.Parser.Delphi13.Walk (DRagLint.Parser.Delphi13.pas) (+2 more)</para>
/// <para>Calls: Copy, DRagLint.Core.Model.StripGenericSegments.FlushSegment, SplitGenericName</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.Model.StripGenericSegments.FlushSegment"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function StripGenericSegments(const AName: string): string;

/// <summary>True when AName is a Delphi compiler intrinsic -- a built-in the
/// compiler recognizes by name and compiles inline, which is therefore never a
/// symbol in any index.</summary>
/// <param name="AName"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->Boolean -- Observed: IntrinsicSignature(AName)
/// &lt;&gt; ''.</returns>
/// <remarks>
/// Callers use this to keep intrinsics out of derived facts. It is
/// SAFE to drop a bare call to one of these from a "Calls:" list even though a
/// project could declare a routine of the same name: a real project routine
/// resolves through call_edges and is rendered QUALIFIED from the resolved
/// set, so only the unresolved bare-name fallback is filtered here. Since the
/// unit-level rung landed, a bare call to a project routine resolves across a
/// uses edge as well, which narrows that gap further.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas), DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ResolveSymbolAt (DRagLint.LSP.Server.pas), DRagLint.Resolver.TypeAt.IsSystemName (DRagLint.Resolver.TypeAt.pas)</para>
/// <para>Calls: DRagLint.Core.Model.IntrinsicSignature</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.Model.IntrinsicSignature"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsCompilerIntrinsic(const AName: string): Boolean;

/// <summary>Unit-qualified prefix of a qualified symbol name
/// ('Vcl.Controls.TWinControl' -&gt; 'Vcl.Controls'); '' when the name carries no
/// dotted prefix at all.</summary>
/// <param name="AQName"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: ''; Copy(AQName, 1, P - 1).</returns>
/// <remarks>
/// Known limitation: splits on the LAST dot, so a NESTED type
/// ('Vcl.Controls.TOuter.TInner') yields 'Vcl.Controls.TOuter' rather than the
/// declaring unit. Harmless for the leading-namespace question
/// (UnitFrameworkPrefix still returns 'Vcl'); it does mean a nested type's
/// declaring "unit" never matches a plain unit name in a uses set.
/// Lives HERE, in the shared base unit, so the query-time resolver
/// (DRagLint.Storage.SQLite) and the proptree ancestor climb
/// (DRagLint.Convert.PropTree) share ONE definition of "which unit declares
/// this" instead of each hand-rolling its own.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.QueryVerbs.PreferFrameworkFirst (DRagLint.CLI.QueryVerbs.pas), DRagLint.Core.Model.CrossesGuiFramework (DRagLint.Core.Model.pas), DRagLint.Storage.SQLite.PickAncestorCandidateByScope (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FrameworkAnchorForFile (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: Copy, System.SysUtils.LastDelimiter</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.SysUtils.LastDelimiter"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DeclaringUnitOfQName(const AQName: string): string;

/// <summary>The leading NAMESPACE SEGMENT of a dotted unit name -- the
/// substring before the FIRST '.' ('Vcl.Controls' -&gt; 'Vcl'; 'Vcl.StdCtrls'
/// -&gt; 'Vcl'; 'FMX.Controls.Win' -&gt; 'FMX'; 'Winapi.Windows' -&gt;
/// 'Winapi').</summary>
/// <param name="AUnitName"><!-- drag-lint:auto type -->const string</param>
/// <returns>The segment, or '' when AUnitName carries no dot at all.</returns>
/// <remarks>
/// An UNDOTTED unit name -- a hermetic-test unit ('VclKit') or real
/// third-party code ('cxButtons', 'Abcbtn') -- has NO namespace segment, and
/// must never be treated as sharing one with a dotted name like 'Vcl.Controls'.
/// Returning '' is what makes BOTH sides skip it rather than substring-match:
/// the SELECT side (PickAncestorCandidateByScope rule 3, which needs a unique
/// same-segment candidate) and the REFUSE side (the proptree climb's
/// cross-GUI-framework guard, CrossesGuiFramework, which refuses only when BOTH
/// segments are GUI frameworks -- see IsGuiFrameworkPrefix -- and differ). This
/// is the single definition of that notion; do not re-derive it.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [drag-lint]DRagLint.CLI.QueryVerbs.PreferFrameworkFirst (DRagLint.CLI.QueryVerbs.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.Model.CrossesGuiFramework (DRagLint.Core.Model.pas), [drag-lint]DRagLint.Storage.SQLite.PickAncestorCandidateByScope (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.PickAncestorCandidateByScope.WeakHitFrameworkUnconfirmed (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FrameworkAnchorForFile (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.LinkFormFiles (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.PickTypeByName.PickCandidate (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveUnitUseTargets (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: Copy, Pos</para>
/// <para>Returns: ''; Copy(AUnitName, 1, P - 1)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UnitFrameworkPrefix(const AUnitName: string): string;

/// <summary>True when ANamespaceSegment is one of Delphi's two MUTUALLY
/// EXCLUSIVE GUI framework namespaces -- 'Vcl' or 'FMX' (case-insensitive
/// compare; '' is never one).</summary>
/// <param name="ANamespaceSegment">A LEADING namespace segment as returned by
/// UnitFrameworkPrefix -- not a whole unit name. 'Vcl.Graphics' is NOT a GUI
/// framework prefix; 'Vcl' is.</param>
/// <returns><!-- drag-lint:auto -->Boolean -- Observed: SameText(ANamespaceSegment,
/// 'Vcl') or SameText(ANamespaceSegment, 'FMX').</returns>
/// <remarks>
/// A Delphi class surface is either VCL or FireMonkey; the two are
/// parallel, never interchangeable, and a type from one is never a valid
/// stand-in for a same-named type from the other. Everything else a GUI unit
/// legitimately reaches -- 'System.*', 'Winapi.*', 'Data.*', 'Soap.*', a
/// project's own namespace, an undotted legacy unit -- is SHARED ground, not a
/// competing framework, and is deliberately NOT listed here.
/// The pair is named explicitly rather than derived, because "which namespaces
/// are mutually exclusive" is a fact about Delphi's two GUI frameworks, not
/// something the shape of a unit name can tell you. This is the ONLY place in
/// src/ that names them: the REFUSE side (DRagLint.Convert.PropTree's
/// CrossesGuiFramework, design criterion 5) and the SELECT side
/// (DRagLint.Storage.SQLite's ancestry-derived framework anchor and its
/// last-segment `uses` guard) both call in here rather than each carrying a
/// literal. NOT a general "same namespace?" test -- it answers only "is this
/// segment one of the two conflicting GUI frameworks?".
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [drag-lint]DRagLint.CLI.QueryVerbs.PreferFrameworkFirst (DRagLint.CLI.QueryVerbs.pas), [dclDragLintWizard,drag-lint]DRagLint.Core.Model.CrossesGuiFramework (DRagLint.Core.Model.pas), [drag-lint]DRagLint.Storage.SQLite.PickAncestorCandidateByScope.WeakHitFrameworkUnconfirmed (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.FrameworkAnchorForFile (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.GuiFrameworkInUse (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.LinkFormFiles (DRagLint.Storage.SQLite.pas), [drag-lint]DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveUnitUseTargets (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Pure</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsGuiFrameworkPrefix(const ANamespaceSegment: string): Boolean;

/// <summary>True when AInheritor and ACandidate are declared in units belonging
/// to DIFFERENT Delphi GUI frameworks -- one Vcl.*, the other FMX.* -- i.e. the
/// candidate is never a legitimate ancestor/type for the inheritor.</summary>
/// <param name="AInheritor">The class the answer would be grafted ONTO.</param>
/// <param name="ACandidate">The class being considered for it.</param>
/// <returns>True only when BOTH declaring units carry a GUI framework segment
/// AND those segments differ. False whenever either side is undotted, is a
/// shared namespace (System.*, Winapi.*, Data.*), or is the same framework --
/// so an ordinary RTL reference is never refused.</returns>
/// <remarks>
/// v(merge main -&gt; autodoc-phase3): PROMOTED here from a local
/// function inside DRagLint.Convert.PropTree, because a SECOND site turned out
/// to need it and a copy is how these two drift. That second site is the
/// storage-layer late-ancestor resolution in
/// TSQLiteSymbolStore.GetTransitiveAncestors, which exists only on this branch:
/// PropTree guarded its OWN walk, so when the branch's late resolution began
/// answering names PropTree's walk never asked about, criterion 5 was enforced
/// on one path and not the other. Measured, not theorised -- it reddened
/// run_proptree_ancestor_climb and run_proptree_prop_type_scope, both of which
/// pass on main, the moment the two branches met.
/// <para>Why the refusal is needed at all even though a scope rule exists:
/// PickCandidate short-circuits on a LONE candidate before any scope rule runs,
/// so a type name with exactly one -- possibly wrong-framework -- definition is
/// returned with no scope check. This is the backstop for precisely that.</para>
/// <para>A Delphi class surface is either VCL or FireMonkey; the two are
/// parallel, and a type from one is never a stand-in for a same-named type from
/// the other. The pair itself is named in IsGuiFrameworkPrefix, which is the one
/// place it is written down.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain.ClimbFrom (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.ResolveViaBridgedAncestry.Climb (DRagLint.Convert.PropTree.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.BindAliasAncestors (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetTransitiveAncestors (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: DRagLint.Core.Model.DeclaringUnitOfQName, DRagLint.Core.Model.IsGuiFrameworkPrefix, DRagLint.Core.Model.UnitFrameworkPrefix, System.SysUtils.SameText/2</para>
/// <seealso cref="DRagLint.Core.Model.DeclaringUnitOfQName"/>
/// <seealso cref="DRagLint.Core.Model.IsGuiFrameworkPrefix"/>
/// <seealso cref="DRagLint.Core.Model.UnitFrameworkPrefix"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CrossesGuiFramework(const AInheritor, ACandidate: TSymbol): Boolean;

const
  /// <summary>N-06: the refusal kind every uses editor reports for an entry
  /// that lives inside an include file.</summary>
  REFUSAL_USES_IN_INCLUDE = 'uses-in-include';
  /// <summary>152c CYC3 item 2: the refusal kind `cycles --plan` / `--fix` report when the
  /// declaration a cut would move lives in an include file of the declaring unit.</summary>
  REFUSAL_DECLARATION_IN_INCLUDE = 'declaration-in-include';
  /// <summary>152c CYC3 item 2: the refusal kind `cycles --plan` / `--fix` report when a
  /// reference a cut would redirect lives in an include file of the consuming unit.</summary>
  REFUSAL_REFERENCE_IN_INCLUDE = 'reference-in-include';

/// <summary>N-06: the one refusal text every uses EDITOR prints when the entry
/// it would edit lives inside an include file (an .inc may be shared by many
/// hosts, so no editor ever edits one).</summary>
/// <param name="AVerb">The refusing verb as the user typed it, e.g. 'cycles --fix'.</param>
/// <param name="AUse">The include row (FromInclude must be True).</param>
/// <param name="AHostPath">The owning unit's path; only its file name is printed.</param>
/// <returns>'refused: uses-in-include -- ...' naming the unit, the host, the
/// include, the host line and the entry's line inside the include.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.UsesVerbs.DoUsesFix.ItemsToJson (DRagLint.CLI.UsesVerbs.pas), DRagLint.Refactor.EnumHelper.TEnumHelperRefactoring.Build (DRagLint.Refactor.EnumHelper.pas), DRagLint.Refactor.TextEdit.TFindUnitRefactoring.Build/8 (DRagLint.Refactor.TextEdit.pas), DRagLint.Report.CyclePlan.TCyclePlanner.BuildClauseEdit (DRagLint.Report.CyclePlan.pas)</para>
/// <para>Calls: System.SysUtils.ExtractFileName, System.SysUtils.Format/2</para>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IncludeUsesRefusal(const AVerb: string; const AUse: TUnitUse; const AHostPath: string): string;

/// <summary>152c CYC3 item 2: the reason text of a `declaration-in-include` or
/// `reference-in-include` refusal (the kind itself is not part of it).</summary>
/// <param name="AKind">REFUSAL_DECLARATION_IN_INCLUDE or REFUSAL_REFERENCE_IN_INCLUDE.</param>
/// <param name="ASymbol">The symbol the cut would move (declaration) or redirect (reference).</param>
/// <param name="AIncPath">The include file; only its file name is printed.</param>
/// <param name="AIncLine">The symbol's line inside the include.</param>
/// <param name="AHostPath">The unit whose text includes it; only its file name is printed.</param>
/// <param name="AHostLine">The line of the host's {$I} directive (the outermost one for a nested include).</param>
/// <returns>One sentence naming the symbol, the include and its line, the {$I} site in the
/// host, that drag-lint never edits an include, what to move into the host, and the lint rule
/// `cycle-edge-in-include`.</returns>
/// <remarks>
/// An include may be shared by other units, so no cycle recipe ever edits one; the
/// remedy is the same for both kinds: put the text into the host unit and plan again.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Report.CyclePlan.TCyclePlanner.ApplyIncludeRefusals (DRagLint.Report.CyclePlan.pas), DRagLint.Report.CyclePlan.TCyclePlanner.IncludeDeclWhy (DRagLint.Report.CyclePlan.pas)</para>
/// <para>Calls: System.SysUtils.ExtractFileName, System.SysUtils.Format/2</para>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IncludeEditRefusal(const AKind, ASymbol, AIncPath: string; AIncLine: Integer;
  const AHostPath: string; AHostLine: Integer): string;

/// <summary>Whether a symbol is a constant declared by a statement in a routine body.</summary>
/// <param name="ASym">Any symbol; Kind and Modifiers are read.</param>
/// <returns>True for a const row whose modifiers hold CONST_MOD_INLINE.</returns>
/// <remarks>
/// A reader that takes a const for a compile-time value, or for visible in its whole routine,
/// must leave these out.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LocalScopeCovers/5 (DRagLint.Index.CallResolver.pas), DRagLint.Lint.EffectRules.TLoopInvariantRun.ClassifyName (DRagLint.Lint.EffectRules.pas), DRagLint.Parser.Delphi13.FilterConstCandidates (DRagLint.Parser.Delphi13.pas), DRagLint.Parser.Delphi13.TV163Collector.Create (DRagLint.Parser.Delphi13.pas)</para>
/// <para>Calls: System.SysUtils.TStringHelper.ToLower/0</para>
/// <para>Returns: (ASym.Kind = skConstDecl) and (' ' + ASym.Modifiers.ToLower + ' ').Contains(' ' + CONST_MOD_INLINE + ' ')</para>
/// <seealso cref="System.SysUtils.TStringHelper.ToLower"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsInlineConst(const ASym: TSymbol): Boolean;

/// <summary>The visibility phrase held in a symbols.modifiers value, without the other words stored beside it.</summary>
/// <param name="AModifiers">A symbols.modifiers value, any case: 'private', 'strict protected', 'private typed',
/// 'typed', 'inline', ''.</param>
/// <returns>'strict private', 'strict protected', 'private', 'protected', 'public' or 'published' (lower case), or ''
/// when the value names no visibility.</returns>
/// <remarks>Since 2.5 (CLASSCONSTVIS25) a class constant stores its section's visibility and a typed one adds
/// 'typed' after it ('strict private typed'), so a reader that took the whole value for a visibility reads it
/// through this. Pure; thread-safe.</remarks>
function VisibilityOfModifiers(const AModifiers: string): string;

/// <summary>2.9 W3-3: the type a class or record helper helps, from symbols.heritage of the helper.</summary>
/// <param name="AHeritage">The heritage text: the parent helpers in source order, then the helped type
/// ('TBaseHelper, TStrings'), or the helped type alone.</param>
/// <returns>The last entry, trimmed; a comma inside generic arguments does not separate. '' for ''.</returns>
function HelpedTypeText(const AHeritage: string): string;

implementation

uses
  System.Math,
  System.StrUtils,
  System.SysUtils,
  System.Generics.Defaults
  ;

class function TLintFinding.AtSymbol(const pRuleId, pFilePath: string; const pSym: TSymbol;
  const pSeverity: string): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId    := pRuleId;
  Result.FileId    := pSym.FileId;
  Result.FilePath  := pFilePath;
  Result.StartLine := pSym.StartLine;
  Result.EndLine   := pSym.StartLine;
  Result.StartCol  := if pSym.StartCol > 0 then pSym.StartCol else 1;
  Result.EndCol    := Result.StartCol + Length(pSym.Name);
  Result.Severity  := pSeverity;
  Result.SymbolName:= pSym.Name;
end;

class procedure TLintFinding.SortByLocation(const pList: TList<TLintFinding>);
begin
  pList.Sort(TComparer<TLintFinding>.Construct(
    function(const A, B: TLintFinding): Integer
    begin
      Result:= CompareText(A.FilePath, B.FilePath);
      if Result = 0 then Result:= A.StartLine - B.StartLine;
      if Result = 0 then Result:= A.StartCol - B.StartCol;
    end));
end;

function IncludeUsesRefusal(const AVerb: string; const AUse: TUnitUse; const AHostPath: string): string;
var
  HostName: string;
  IncName : string;
begin
  HostName:= ExtractFileName(AHostPath);
  IncName := ExtractFileName(AUse.OriginPath);
  Result:= Format('refused: %s -- ''%s'' is used by %s through {$I %s} (host line %d; entry at %s:%d). ' +
    '%s edits only a unit''s own uses clause; edit %s by hand, or inline the clause into %s and reindex.',
    [REFUSAL_USES_IN_INCLUDE, AUse.UnitName, HostName, IncName, AUse.IncludeLine, IncName, AUse.StartLine,
     AVerb, IncName, HostName]);
end;

function IncludeEditRefusal(const AKind, ASymbol, AIncPath: string; AIncLine: Integer;
  const AHostPath: string; AHostLine: Integer): string;
var
  HostName: string;
  IncName : string;
begin
  HostName:= ExtractFileName(AHostPath);
  IncName := ExtractFileName(AIncPath);
  Result:= Format('`%s` is %s in %s (line %d), which %s includes through {$I %s} at line %d: drag-lint never ' +
    'edits an include (it may be shared by other units); move %s into %s, then run `cycles --plan` again ' +
    '(the lint rule `cycle-edge-in-include` reports such an edge)',
    [ASymbol, (if AKind = REFUSAL_DECLARATION_IN_INCLUDE then 'declared' else 'named'), IncName, AIncLine,
     HostName, IncName, AHostLine,
     (if AKind = REFUSAL_DECLARATION_IN_INCLUDE then 'the declaration' else 'that code'), HostName]);
end;
{ TUnitUse }

function TUnitUse.FromInclude: Boolean;
begin
  Result:= OriginPath <> '';
end;

function TUnitUse.HostLine: Integer;
begin
  Result:= if FromInclude then IncludeLine else StartLine;
end;

function TUnitUse.HostCol: Integer;
begin
  Result:= if FromInclude then 1 else StartCol;
end;

function TUnitUse.IncludeSuffix: string;
begin
  Result:= if FromInclude then Format(' (in include %s, line %d)', [ExtractFileName(OriginPath), StartLine]) else '';
end;

{ TSymbol }

function TSymbol.DisplayName: string;
begin
  Result:= if GenericParams <> '' then Name + '<' + GenericParams + '>' else Name;
end;

{ TTypeAncestor }

function TTypeAncestor.MatchesName(const AName: string): Boolean;
begin
  if AName = '' then Exit(False);
  Result:= SameText(Name, AName) or
           ((ResolvedName <> '') and SameText(ResolvedName, AName));
end;

function SplitGenericName(const AText: string; out ABare, AParams: string): Boolean;
var
  P, Q: Integer;
begin
  ABare  := Trim(AText);
  AParams:= '';
  Result := False;
  P:= Pos('<', ABare);
  if P <= 0 then Exit;
  Q:= Length(ABare);
  while (Q > P) and (ABare[Q] <> '>') do Dec(Q);
  if Q <= P then Exit; // '<' without a closing '>' -- leave the text alone
  AParams:= Trim(Copy(ABare, P + 1, Q - P - 1));
  ABare  := Trim(Copy(ABare, 1, P - 1));
  Result := True;
end;

function GenericArity(const AParamsOrArgs: string): Integer;
var
  I, Depth, GroupStart, GroupCount: Integer;
  InConstraint: Boolean;

  { A group contributes its name count only when it has text at all, so a
    stray trailing ';' does not invent a parameter. }
  procedure CloseGroup(AEnd: Integer);
  begin
    if Trim(Copy(AParamsOrArgs, GroupStart, AEnd - GroupStart)) <> '' then
      Inc(Result, GroupCount);
    GroupStart  := AEnd + 1;
    GroupCount  := 1;
    InConstraint:= False;
  end;

begin
  Result      := 0;
  Depth       := 0;
  GroupStart  := 1;
  GroupCount  := 1;
  InConstraint:= False;
  for I:= 1 to Length(AParamsOrArgs) do
    case AParamsOrArgs[I] of
      '<': Inc(Depth);
      '>': Dec(Depth);
      ':': if Depth <= 0 then InConstraint:= True;
      ',': if (Depth <= 0) and not InConstraint then Inc(GroupCount);
      ';': if Depth <= 0 then CloseGroup(I);
    end;
  CloseGroup(Length(AParamsOrArgs) + 1);
end;

function LastTopLevelSegment(const AName: string): string;
var
  I, Depth, Start: Integer;
begin
  Depth:= 0;
  Start:= 1;
  for I:= 1 to Length(AName) do
    case AName[I] of
      '<': Inc(Depth);
      '>': Dec(Depth);
      '.': if Depth <= 0 then Start:= I + 1;
    end;
  Result:= Copy(AName, Start, MaxInt);
end;

function StripGenericSegments(const AName: string): string;
var
  I, Depth, Start: Integer;

  procedure FlushSegment(AEnd: Integer);
  var
    Bare, Params: string;
  begin
    SplitGenericName(Copy(AName, Start, AEnd - Start), Bare, Params);
    if Start > 1 then Result:= Result + '.';
    Result:= Result + Bare;
  end;

begin
  Result:= '';
  Depth:= 0;
  Start:= 1;
  for I:= 1 to Length(AName) do
    case AName[I] of
      '<': Inc(Depth);
      '>': Dec(Depth);
      '.': if Depth <= 0 then
           begin
             FlushSegment(I);
             Start:= I + 1;
           end;
    end;
  FlushSegment(Length(AName) + 1);
end;

function IntrinsicSignature(const AName: string): string;
begin
  if SameText(AName, 'Assigned') then Result:= 'function System.Assigned(var P): Boolean'
  else if SameText(AName, 'Length'   ) then Result:= 'function System.Length(const S): Integer'
  else if SameText(AName, 'SetLength') then Result:= 'procedure System.SetLength(var S; NewLength: Integer)'
  else if SameText(AName, 'Inc'      ) then Result:= 'procedure System.Inc(var X [; N: Integer])'
  else if SameText(AName, 'Dec'      ) then Result:= 'procedure System.Dec(var X [; N: Integer])'
  else if SameText(AName, 'Ord'      ) then Result:= 'function System.Ord(X): Integer'
  else if SameText(AName, 'Chr'      ) then Result:= 'function System.Chr(B: Byte): AnsiChar'
  else if SameText(AName, 'High'     ) then Result:= 'function System.High(X): <ordinal>'
  else if SameText(AName, 'Low'      ) then Result:= 'function System.Low(X): <ordinal>'
  else if SameText(AName, 'SizeOf'   ) then Result:= 'function System.SizeOf(X): Integer'
  else if SameText(AName, 'TypeInfo' ) then Result:= 'function System.TypeInfo(X): Pointer'
  else if SameText(AName, 'Succ'     ) then Result:= 'function System.Succ(X): <ordinal>'
  else if SameText(AName, 'Pred'     ) then Result:= 'function System.Pred(X): <ordinal>'
  else if SameText(AName, 'Trunc'    ) then Result:= 'function System.Trunc(X: Extended): Int64'
  else if SameText(AName, 'Round'    ) then Result:= 'function System.Round(X: Extended): Int64'
  else if SameText(AName, 'Frac'     ) then Result:= 'function System.Frac(X: Extended): Extended'
  else if SameText(AName, 'Abs'      ) then Result:= 'function System.Abs(X): <numeric>'
  else if SameText(AName, 'Sqr'      ) then Result:= 'function System.Sqr(X): <numeric>'
  else if SameText(AName, 'Sqrt'     ) then Result:= 'function System.Sqrt(X: Extended): Extended'
  else if SameText(AName, 'Exit'     ) then Result:= 'procedure System.Exit [(Result)]'
  else if SameText(AName, 'Break'    ) then Result:= 'procedure System.Break'
  else if SameText(AName, 'Continue' ) then Result:= 'procedure System.Continue'
  else if SameText(AName, 'Halt'     ) then Result:= 'procedure System.Halt [(ExitCode: Integer)]'
  else if SameText(AName, 'Assert'   ) then Result:= 'procedure System.Assert(expr: Boolean [; const msg: string])'
  else Result:= '';
end; // function

function IsCompilerIntrinsic(const AName: string): Boolean;
begin
  Result:= IntrinsicSignature(AName) <> '';
end;

function DeclaringUnitOfQName(const AQName: string): string;
var P: Integer;
begin
  Result:= '';
  P:= LastDelimiter('.', AQName);
  if P > 1 then Result:= Copy(AQName, 1, P - 1);
end;

function UnitFrameworkPrefix(const AUnitName: string): string;
var P: Integer;
begin
  Result:= '';
  P:= Pos('.', AUnitName);
  if P > 0 then Result:= Copy(AUnitName, 1, P - 1);
end;

function IsGuiFrameworkPrefix(const ANamespaceSegment: string): Boolean;
begin
  Result:= SameText(ANamespaceSegment, 'Vcl') or SameText(ANamespaceSegment, 'FMX');
end;

function CrossesGuiFramework(const AInheritor, ACandidate: TSymbol): Boolean;
var
  InhPrefix : string;
  CandPrefix: string;
begin
  InhPrefix := UnitFrameworkPrefix(DeclaringUnitOfQName(AInheritor.QualifiedName));
  CandPrefix:= UnitFrameworkPrefix(DeclaringUnitOfQName(ACandidate.QualifiedName));
  Result    := IsGuiFrameworkPrefix(InhPrefix) and IsGuiFrameworkPrefix(CandPrefix) and
               not SameText(InhPrefix, CandPrefix);
end;

const
  KindText: array[TSymbolKind] of string = (
    'unit', 'program', 'package', 'class', 'interface', 'record', 'enum', 'enum_value', 'procedure', 'function', 'method', 'constructor', 'destructor', 'property', 'field', 'var',
    'const', 'type', 'form', 'component', 'sql_table', 'sql_column', 'sql_index', 'sql_trigger', 'sql_generator', 'sql_procedure', 'sql_view', 'sql_exception', 'sql_domain',
    'sql_constraint', 'initialization', 'finalization',
    'local_var', 'param',
    'classref');   // v14 (D5): local_var, param; 1.25.0 extractor (E1): classref

function TSymbolKindHelper.ToText: string;
begin
  Result:= KindText[Self];
end;

function TTypeCategoryHelper.ToText: string;
begin
  case Self of
    tcFloat    : Result:= 'float';
    tcString   : Result:= 'string';
    tcChar     : Result:= 'char';
    tcOrdinal  : Result:= 'ordinal';
    tcBoolean  : Result:= 'boolean';
    tcInterface: Result:= 'interface';
    tcClass    : Result:= 'class';
    tcRecord   : Result:= 'record';
    tcPointer  : Result:= 'pointer';
    tcEnum     : Result:= 'enum';
    else         Result:= 'unknown';
  end;
end;

class function TSymbolKindHelper.FromText(const AText: string): TSymbolKind;
var
  K: TSymbolKind;
begin
  for K:= Low(TSymbolKind) to High(TSymbolKind) do
    if SameText(KindText[K], AText) then Exit(K);
  raise EArgumentException.CreateFmt('Unknown symbol kind: "%s"', [AText]);
end;

function UnitUseSectionToStr(ASection: TUnitUseSection): string;
begin
  case ASection of
    uusInterface     : Result:= 'interface';
    uusImplementation: Result:= 'implementation';
    uusProgram       : Result:= 'program';
    uusPackage       : Result:= 'package';
    else Result:= 'unknown';
  end;
end;

function StrToUnitUseSection(const AStr: string): TUnitUseSection;
begin
  if SameText(AStr, 'interface') then Result:= uusInterface
  else if SameText(AStr, 'implementation') then Result:= uusImplementation
  else if SameText(AStr, 'program'       ) then Result:= uusProgram
  else if SameText(AStr, 'package'       ) then Result:= uusPackage
  else Result:= uusImplementation;
end;

function DocFormatToStr(AFormat: TDocFormat): string;
begin
  case AFormat of
    dfXmlDoc : Result:= 'xmldoc';
    dfPasDoc : Result:= 'pasdoc';
    dfOneline: Result:= 'oneline';
    dfLoose  : Result:= 'loose';
    else Result:= 'unknown';
  end;
end;

function CapOmittedNote(AOmitted, ACap: Integer; AAtLeast: Boolean; const AFlag: string; ARerun: Integer): string;
begin
  Result:= Format('-- %s%d omitted by cap %d; rerun with %s %d', [if AAtLeast then 'at least ' else '', AOmitted, ACap, AFlag, ARerun]);
end;

function JsonEscape(const S: string; AAsciiOnly: Boolean): string;  // dl:ok boolean-flag-parameter@3e37 -- REVIEWED 2026-12-24 MCPCLI27: two spellings of the one escaper, not two behaviours to split
const
  LAST_PRINTABLE_ASCII = #126;
var
  I: Integer;
  C: Char   ;
begin
  Result:= '';
  for I:= 1 to Length(S) do
  begin
    C:= S[I];
    if AAsciiOnly and ((C < #32) or (C > LAST_PRINTABLE_ASCII)) then
    begin
      Result:= Result + Format('\u%.4x', [Ord(C)]);  // dl:ok concat-in-loop@07dd -- REVIEWED 2026-12-24 MCPCLI27: the escaper shape the outputs were pinned on; only the ASCII branch is new
      Continue;
    end;
    case C of
      '"': Result:= Result + '\"';
      '\': Result:= Result + '\\';
      #8 : Result:= Result + '\b';
      #9 : Result:= Result + '\t';
      #10: Result:= Result + '\n';
      #13: Result:= Result + '\r';
      else if C < #32 then Result:= Result + Format('\u%.4x', [Ord(C)])
      else Result:= Result + C;
    end;
  end; // for
end; // function

function ParamsToJson(const AParams: TArray<TDocParam>): string;
var
  Parts: TArray<string>;
  I    : Integer       ;
begin
  if Length(AParams) = 0 then Exit('');
  SetLength(Parts, Length(AParams));
  for I:= 0 to High(AParams) do Parts[I]:= Format('{"name":"%s","desc":"%s"}', [JsonEscape(AParams[I].Name), JsonEscape(AParams[I].Desc)]);
  Result:= '[' + string.Join(',', Parts) + ']';
end;

function ExceptionsToJson(const AExceptions: TArray<TDocException>): string;
var
  Parts: TArray<string>;
  I    : Integer       ;
begin
  if Length(AExceptions) = 0 then Exit('');
  SetLength(Parts, Length(AExceptions));
  for I:= 0 to High(AExceptions) do Parts[I]:= Format('{"type":"%s","desc":"%s"}', [JsonEscape(AExceptions[I].TypeName), JsonEscape(AExceptions[I].Desc)]);
  Result:= '[' + string.Join(',', Parts) + ']';
end;

function SeeAlsoToJson(const ASeeAlso: TArray<string>): string;
var
  Parts: TArray<string>;
  I    : Integer       ;
begin
  if Length(ASeeAlso) = 0 then Exit('');
  SetLength(Parts, Length(ASeeAlso));
  for I:= 0 to High(ASeeAlso) do Parts[I]:= Format('"%s"', [JsonEscape(ASeeAlso[I])]);
  Result:= '[' + string.Join(',', Parts) + ']';
end;

function DefaultDocConfig: TDocConfig;
begin
  Result.CaptureLooseComments:= False;
  Result.ImplPrecedence      := 'interface';
  // v(ADP3 T3j review round 2, Important 2): DOC_ALLOW_GAP, not a literal --
  // this is the default the index-time path uses when no JSON override is set,
  // so a literal here is one more way the sites could drift apart.
  Result.AllowBlankLineGap   := DOC_ALLOW_GAP;
end;

// v(ADP3 T3j review round 1): see the block comment on these three in the
// interface section for why they live here rather than in any of the three
// units that call them.
function DocRegionInGapWindow(AEndLine, ADeclLine, AAllowGap: Integer): Boolean;
begin
  Result:= InRange(AEndLine, ADeclLine - 1 - AAllowGap, ADeclLine - 1);
end;

function NoDeclarationInGap(AEndLine, ADeclLine: Integer;
  const ASymStartLines: TArray<Integer>): Boolean;
var
  L: Integer;
begin
  Result:= True;
  for L in ASymStartLines do
  begin
    // Sorted ascending, so nothing further can qualify -- and this is also what
    // excludes ADeclLine's OWN entry, which the array includes.
    if L >= ADeclLine then Break;
    if L > AEndLine then Exit(False);
  end;
end;

function DocRegionFitsDecl(AEndLine, ADeclLine, AAllowGap: Integer;
  const ASymStartLines: TArray<Integer>): Boolean;
begin
  Result:= DocRegionInGapWindow(AEndLine, ADeclLine, AAllowGap)
           and NoDeclarationInGap(AEndLine, ADeclLine, ASymStartLines);
end;

function IsForInImplicitSite(const ANameText, ALineText: string; ACol: Integer): Boolean; overload;
begin
  Result:= (SameText(ANameText, FORIN_GET_ENUMERATOR) or SameText(ANameText, FORIN_MOVE_NEXT)
            or SameText(ANameText, FORIN_CURRENT))
           and (ACol >= 1);
  if not Result then Exit;
  var After: Integer:= ACol + Length(ANameText);
  { The name itself is there only as a whole word: `for X in CurrentList` is still implicit. }
  Result:= not SameText(Copy(ALineText, ACol, Length(ANameText)), ANameText)
           or ((After <= Length(ALineText)) and CharInSet(ALineText[After], ['A'..'Z', 'a'..'z', '0'..'9', '_']));
end;

function IsForInImplicitSite(const ANameText, AReceiverText, ALineText: string; ACol: Integer): Boolean; overload;

  function StartsWithWord(const AText, AWord: string): Boolean;
  begin
    Result:= SameText(Copy(AText, 1, Length(AWord)), AWord)
             and ((Length(AText) = Length(AWord))
                  or not CharInSet(AText[Length(AWord) + 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']));
  end;

  function AfterDot: Boolean;
  begin
    var P: Integer:= ACol - 1;
    while (P >= 1) and CharInSet(ALineText[P], [' ', #9]) do Dec(P);
    Result:= (P >= 1) and (ALineText[P] = '.');
  end;

begin
  Result:= IsForInImplicitSite(ANameText, ALineText, ACol);
  { The text at ACol is not the name: the text-only answer already holds. Otherwise the span
    begins with the name itself -- an explicit use, or an iterable named like the member. }
  if Result or (ACol < 1) or (ACol > Length(ALineText)) then Exit;
  var IsGet: Boolean:= SameText(ANameText, FORIN_GET_ENUMERATOR);
  if not (IsGet or SameText(ANameText, FORIN_MOVE_NEXT) or SameText(ANameText, FORIN_CURRENT)) then Exit;
  var Iterable: string:= AReceiverText;
  if not IsGet then
  begin
    if not Iterable.EndsWith(FORIN_ENUMERATOR_SUFFIX, True) then Exit;
    Iterable:= Copy(Iterable, 1, Length(Iterable) - Length(FORIN_ENUMERATOR_SUFFIX));
  end;
  Result:= StartsWithWord(Iterable, ANameText) and not AfterDot;
end;

function IsBareInheritedSite(const ANameText, AReceiverText, ALineText: string; ACol: Integer): Boolean;
const
  CInherited = 'inherited';

  function WordAt(const AWord: string; AAt: Integer): Boolean;
  begin
    Result:= (AAt >= 1) and SameText(Copy(ALineText, AAt, Length(AWord)), AWord);
    if not Result then Exit;
    var After: Integer:= AAt + Length(AWord);
    var OpenEdge: Boolean:= (AAt = 1) or not CharInSet(ALineText[AAt - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']);
    var CloseEdge: Boolean:= (After > Length(ALineText)) or not CharInSet(ALineText[After], ['A'..'Z', 'a'..'z', '0'..'9', '_']);
    Result:= OpenEdge and CloseEdge;
  end;

begin
  Result:= SameText(AReceiverText, CInherited) and WordAt(CInherited, ACol);
  if not Result then Exit;
  var P: Integer:= ACol + Length(CInherited);
  while (P <= Length(ALineText)) and CharInSet(ALineText[P], [' ', #9]) do Inc(P);
  Result:= (ANameText = '') or not WordAt(ANameText, P);
end;

function SameKnownReceiver(const A, B: string): Boolean;
begin
  { equal texts: one test for the sentinel covers both sides }
  Result:= SameText(A, B) and (A <> REF_RECEIVER_TOO_LONG);
end;

function CallSiteRefKindSql(const ARefAlias: string): string;
{ QuotedStr doubles any embedded apostrophe, so the emitted fragment stays
  well-formed no matter what REF_KIND_CALL is set to.
  v(ADP3 T3i review round 2): the blank-alias guard is real, not decorative --
  without it an empty alias yields '.kind = ''call''', which is invalid SQL that
  fails at prepare time with a message pointing at the whole query rather than
  at the caller that forgot its alias. }
begin
  if Trim(ARefAlias) = '' then
    raise EArgumentException.Create('CallSiteRefKindSql: ARefAlias must name a table or alias');
  Result:= ARefAlias + '.kind = ' + QuotedStr(REF_KIND_CALL);
end;

function IsInlineConst(const ASym: TSymbol): Boolean;
begin
  Result:= (ASym.Kind = skConstDecl) and (' ' + ASym.Modifiers.ToLower + ' ').Contains(' ' + CONST_MOD_INLINE + ' ');
end;

function VisibilityOfModifiers(const AModifiers: string): string;
begin
  Result:= '';
  var IsStrict: Boolean:= False;
  for var W: string in AModifiers.ToLower.Split([' '], TStringSplitOptions.ExcludeEmpty) do
    if SameText(W, 'strict') then IsStrict:= True
    else if SameText(W, 'private') or SameText(W, 'protected') then Exit(if IsStrict then 'strict ' + W else W)
    else if SameText(W, 'public') or SameText(W, 'published') then Exit(W);
end;

function HelpedTypeText(const AHeritage: string): string;
begin
  var Depth: Integer:= 0;
  for var i: Integer:= Length(AHeritage) downto 1 do
    case AHeritage[i] of
      '>': Inc(Depth);
      '<': Dec(Depth);
      ',': if Depth = 0 then Exit(Trim(Copy(AHeritage, i + 1, MaxInt)));
    end;
  Result:= Trim(AHeritage);
end;

function CanBeCallTarget(AKind: TSymbolKind): Boolean;
begin
  Result:= AKind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor];
end;

function ExternalKindIsNoRoutine(const AKind: string): Boolean;
begin
  Result:= MatchText(AKind, [EXTERNAL_KIND_INTRINSIC, EXTERNAL_KIND_NAMESPACE, EXTERNAL_KIND_TYPE]);
end;

function ExternalRoutineOnlySql(const ARefAlias: string): string;
begin
  Result:= Format('(%s.external_kind IS NULL OR %s.external_kind NOT IN (%s, %s, %s))',
    [ARefAlias, ARefAlias, QuotedStr(EXTERNAL_KIND_INTRINSIC), QuotedStr(EXTERNAL_KIND_NAMESPACE), QuotedStr(EXTERNAL_KIND_TYPE)]);
end;

function SqlTablesDisplay(const ACsv: string): string;
begin
  var Parts: TArray<string>:= ACsv.Split([', ']);
  if Length(Parts) <= SQL_TABLE_DISPLAY_CAP then
    Exit(ACsv);
  Result:= string.Join(', ', Copy(Parts, 0, SQL_TABLE_DISPLAY_CAP)) +
    Format(' (+%d more)', [Length(Parts) - SQL_TABLE_DISPLAY_CAP]);
end;

function CallsOnlyEdgeSql(const AAlias: string; AHasEdgeKind: Boolean): string;
begin
  Result:= if AHasEdgeKind then '(' + AAlias + '.edge_kind IS NULL)' else '(1 = 1)';
end;

function CallEdgesOnly(const AEdges: TArray<TCallEdge>; AApply: Boolean): TArray<TCallEdge>;
begin
  if not AApply then Exit(AEdges);
  Result:= nil;
  for var E in AEdges do
    if E.EdgeKind = '' then Result:= Result + [E];
end;

function ResolvedCallsOnly(const ACallers: TArray<TResolvedCaller>; AApply: Boolean): TArray<TResolvedCaller>;
begin
  if not AApply then Exit(ACallers);
  Result:= nil;
  for var C in ACallers do
    if C.EdgeKind = '' then Result:= Result + [C];
end;
class function TDocHandlesOptions.Defaults: TDocHandlesOptions;
begin
  { The four VCL shapes a Delphi handler shows an error with. A project whose
    dialog is its own routine lists it in docs.dialog_routines instead; this
    set is what an ABSENT key means, and an explicit [] means none. }
  Result.DialogRoutines:= ['ShowMessage', 'MessageDlg', 'Application.MessageBox',
                           'Application.HandleException'];
  Result.MaxHandles    := DOC_HANDLES_DEFAULT_CAP;
end;

end.
