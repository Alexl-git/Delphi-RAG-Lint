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
  DRAGLINT_VERSION = '1.66.0-alpha';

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
  /// escape hatch. Guarded by tests\autotest\run_extractor_version_guard.ps1,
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
    tests\autotest\run_impl_only_signature_type_uses.ps1 }
  { 1.21.1 -> 1.22.0 (2026-10-14, two fixes, one re-parse):
    (1) a statement-level `if C then Foo else Bar;` parses as
    (statement (exprIf ..)) -- the inline if-EXPRESSION -- and its bare-call
    branches emitted NO ref; they are now call refs. Siblings in the same
    change: a bare-identifier `ifElse` condition and the three slots of an
    expression-position exprIf now emit 'read'. Guard:
    tests\autotest\run_bare_call_in_exprif_refs.ps1.
    (2) symbol_facts SQL tables were cut at '$' (FIB$ENUMVALUES -> 'FIB', and
    a SELECT FROM such a table lost its read entirely). Guard:
    tests\autotest\run_sql_dollar_identifier.ps1. }
  { 1.22.0 -> 1.23.0 (2026-10-23, e3d/extractor-batch, one re-parse):
    (1) a type alias's target emits type_use refs (TTokList = TList<TTok>;
    plain and strong alias). Guard: tests\autotest\run_alias_rhs_refs.ps1.
    (2) routine-local type/const sections emit symbols + refs, and a local
    enum's values are scoped to their routine (TEnumValueDecl.OwnerRoutineId).
    Guard: tests\autotest\run_routine_local_decls.ps1.
    (3) the member of Self.X records receiver_text 'Self' at insert (read and
    write). Guard: tests\autotest\run_self_member_receiver.ps1. }
  { 1.23.0 -> 1.24.0 (2026-10-25, X batch, ONE re-parse for five lanes):
    (X1) the parser takes a postfix ^ before a member access (P^.K) and a
    member chain off an array element (A[0].K, R.Arr[1].K) records its
    receiver. Guard: tests\callresolve\run_local_read_chain_bind.ps1.
    (X4) an enum type declared under the SCOPEDENUMS ON directive carries the fact
    symbols.directives = 'scopedenums'. Guard:
    tests\autotest\run_enum_bare_read_scoped.ps1.
    (X5) the .dproj define reader REPLACES per config group and maps a
    custom config through its own groups, so which IFDEF branches parse
    can change. Guard: tests\preprocess\run_profile.ps1.
    (X6) a hard cast TEnum(x), extracted as a call ref, binds the enum type
    (resolver side; rides this re-parse). X2 is resolver-only. }
  { 1.24.0 -> 1.25.0 (2026-10-26, extract-136 = the 1.36.0 release, ONE re-parse for
    the EXTRACT base, XT-RAISE, XT-POLY, XT-T11 and A7-I):
    (E) a multi-line SQL.Add chain emits its table reads; non-ANSI identifiers and
    paths index. Guards: tests\autotest\run_sql_reads_multiline_add.ps1,
    run_index_nonansi_identifiers.ps1, run_index_nonansi_path.ps1.
    (RAISE) `raise E` and an `on E: T do` handler emit refs of kind raise / handle.
    Guard: tests\autotest\run_raise_handle_refs.ps1.
    (POLY) a class-reference type emits kind classref; new tables dispatch_edges and
    classref_args (additive, no schema bump). Guards: run_classref_kind.ps1,
    tests\callresolve\run_dispatch_edges.ps1, run_forms_csv_v10.ps1.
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
    Guard: tests\autotest\run_dataflow_facts.ps1 (T1).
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
    Guards: run_overload_impl_shape.ps1, run_index_facts_use_preprocessed_parse.ps1,
    run_preprocess_compiler_version.ps1. }
  { 1.27.0 -> 1.28.0 (2026-11-01, release 1.39.2): the grammar DLL is rebuilt from
    tree-sitter-delphi13 v1.4.0 (12088ad), which changes the trees every file
    parses to: the 69 directive words parse as names in a name position (aliased
    identifier -- `Message: string;` and `Platform = Integer;` were ERROR nodes);
    `var X: T library;` carries a kLibrary child; Delphi 12+ multi-line strings
    ('''...''') are a token of their own and an ordinary '...' string no longer
    runs past end of line. No extractor code change rides on it (a multi-name
    declaration already emitted every name: run_extractor_multi_name_fields.ps1). }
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
      Index.Closure; guard run_target_bds_libpath_guard).
    * Doc.SymbolFacts, Storage.SQLite (WAL threshold, stale-stamp count) and CallResolver
      / LibraryOracle fingerprint units changed with the resolver fixes below.
    Decided OUT of this bump: Inc/Dec and var/out arguments stay refs.kind read;
    see the 1.43 release notes, known limitations. }
  { 1.31.0 -> 1.32.0 (2026-11-06, 1.45, lane/145-int -- ONE bump for the wave):
    * parser: ref-gap G6, a member read off a call-rooted receiver (H.Names().FLeaf)
      now emits a refs row (Parser.Delphi13.IsCallRootedReceiver, complement of G5),
      so ref_types, member_accesses and call_edges grow for those shapes. Guards
      run_ref_type_helpers, run_facts_ref_types. The resolver code is unchanged. }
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
  DRAGLINT_EXTRACTOR_VERSION = '1.67.0-alpha';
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
  /// guarded by tests\autotest\run_resolver_version_guard.ps1.</para>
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
  /// tests\callresolve\run_interface_dispatch_generic.ps1.</para>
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
  /// the name (WITH-SELF-PROP, guard tests\autotest\run_with_self_prop.ps1).</para>
  /// <para>1.20.0-alpha -&gt; 1.21.0-alpha (2026-11-07, 1.46): A[i].X by element type
  /// (E-RENAME-ELEMENT-TYPE); the nearest override binds certain (E-BIND-NEAREST-WINS, guards
  /// tests\callresolve\run_bind_nearest_wins.ps1, run_bind_nearest_dcc.ps1); redeclared property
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
  DRAGLINT_RESOLVER_VERSION = '1.67.0-alpha';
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
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas) ?, [dclDragLintWizard]declaration (DragLint.Plugin.StructureForm.pas) ?, DRagLint.CLI.Schema.DoSchema.ColumnSemantics (DRagLint.CLI.Schema.pas), [dclDragLintWizard]DRagLint.Core.Model.CanBeCallTarget (DRagLint.Core.Model.pas) ?, [dclDragLintWizard]DRagLint.Core.Model.TSymbolKindHelper.FromText (DRagLint.Core.Model.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveLibraryRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.LibraryOracle.TLibraryOracle.BindBareRead (DRagLint.Index.LibraryOracle.pas), DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.ScanDecls (DRagLint.Lint.IncludeCycleRules.pas), [dclDragLintWizard]DragLint.Plugin.StructureForm.GlyphClassFor (DragLint.Plugin.StructureForm.pas) ?, [dclDragLintWizard]DragLint.Plugin.StructureForm.KindPrefix (DragLint.Plugin.StructureForm.pas) ?</para>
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

  TSymbolKindHelper = record helper for TSymbolKind
    /// <returns><!-- drag-lint:auto -->string -- Observed: KindText[Self].</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.LintTree.SymbolToJson (DRagLint.Analysis.LintTree.pas), DRagLint.Analysis.PurityStage.TPurityRun.IsProcTypedTarget (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.SurfaceFingerprint.CollectSymbolLines (DRagLint.Analysis.SurfaceFingerprint.pas), DRagLint.Analysis.SurfaceFingerprint.SymbolLine (DRagLint.Analysis.SurfaceFingerprint.pas), DRagLint.CLI.DoCycles.IntfEdgeSymbols (DRagLint.CLI.pas) (+35 more)</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Core.Model.TSymbolKindHelper.FromText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ToText: string                                          ;
    /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TSymbolKind</returns>
    /// <exception cref="Exception"><!-- drag-lint:auto exc -->Unknown symbol kind: "%s"</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.ReadSymbolFromQuery (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetIncludeTopLevelSymbols (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetTypeCandidates (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetUnitLevelRoutines (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetUnitLevelValueDecls (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: SameText</para>
    /// <para>Directives: static</para>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), [dclDragLintWizard]declaration (DRagLint.Core.Model.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.CatOf (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.TypeTextIsFloat (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware.TypeTextIsInterface (DRagLint.Diagnostics.AstChecks.pas)</para>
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
    /// <para>Called from: DRagLint.CLI.DoQuery (DRagLint.CLI.pas)</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 15 lines (full implementation)</para>
    /// <para>Effect-free (proven)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ToText: string;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Storage.SQLite.pas) ?, DRagLint.Core.Indexer.TIndexer.IndexFileBody (DRagLint.Core.Indexer.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveCallTargets (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveParenlessCallRefs (DRagLint.Storage.SQLite.pas) (+18 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFileTxToken = record
    FileId: Int64 ;
    Path  : string;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas), DRagLint.Analysis.PurityStage.TPurityRun.SymbolById (DRagLint.Analysis.PurityStage.pas), DRagLint.CLI.DoQuery (DRagLint.CLI.pas), DRagLint.Convert.Apply.BoundAccessSites.ScopeOf (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.CheckTypeFreshness (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.FindClassMember (DRagLint.Convert.Apply.pas), [dclDragLintWizard]DRagLint.Core.Model.CrossesGuiFramework (DRagLint.Core.Model.pas), [dclDragLintWizard]DRagLint.Core.Model.TLintFinding.AtSymbol (DRagLint.Core.Model.pas)</para>
  /// <para>Used in units: DRagLint.Analysis.LintTree, DRagLint.Analysis.PurityStage, DRagLint.Analysis.SurfaceAdapters, DRagLint.Analysis.SurfaceFingerprint, DRagLint.CLI, DRagLint.CLI.CallGraph, DRagLint.CLI.Hover, DRagLint.CLI.Wiki, DRagLint.CLI.Wiring, DRagLint.Context.Bundler, [dclDragLintWizard]DRagLint.Core.Model</para>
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
    // as TEnum.Value; rule enum-bare-read-scoped reads it.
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
    /// <summary>C2.5 (forward-stub design, 2026-09-17): when a by-name lookup
    /// folded a forward declaration (`TFoo = class;`) into THIS row -- the real
    /// declaration further down the same unit -- this is the stub's start line.
    /// 0 when no stub was folded. TRANSIENT: set only by the readers that fold
    /// (FindSymbolsByExactName / FindSymbolsByQualifiedName) and never written
    /// to the database; ReadSymbolFromQuery leaves it 0.</summary>
    ForwardLine  : Integer;
    /// <summary>The human-visible name: Name, or Name&lt;GenericParams&gt; for a
    /// generic. Renderers print this; nothing matches on it.</summary>
    /// <returns><!-- drag-lint:auto -->string -- Observed: Name + '&lt;' + GenericParams
    /// + '&gt;'; Name.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DoQuery (DRagLint.CLI.pas), DRagLint.CLI.PrintSymbols (DRagLint.CLI.pas)</para>
    /// <para>Reads: GenericParams, Name</para>
    /// <para>Pure</para>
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
  /// <para>Used by: declaration (DRagLint.Analysis.PurityStage.pas) ?, DRagLint.Analysis.PurityStage.TPurityRun.Create (DRagLint.Analysis.PurityStage.pas) ?, DRagLint.Doc.SymbolFacts.TSymbolFactsAnalyzer.Analyze (DRagLint.Doc.SymbolFacts.pas), DRagLint.Storage.SQLite.ReadSymbolFactsFromQuery (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetSymbolFacts (DRagLint.Storage.SQLite.pas) (+24 more)</para>
  /// <para>Used in units: DRagLint.Analysis.PurityStage, DRagLint.CLI, DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Doc.Facts, DRagLint.Doc.SymbolFacts, DRagLint.Lint.EffectRules, DRagLint.Lint.InitSections, DRagLint.Lint.ProjectRules, DRagLint.Storage.SQLite</para>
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
  /// <para>Used by: declaration (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.AncestorsOf (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.Create (DRagLint.Analysis.PurityStage.pas), DRagLint.Charts.Q.Hierarchy.AncestorsOf (DRagLint.Charts.Q.Hierarchy.pas), DRagLint.Charts.Q.Hierarchy.Emit (DRagLint.Charts.Q.Hierarchy.pas) (+78 more)</para>
  /// <para>Used in units: DRagLint.Analysis.PurityStage, DRagLint.Charts.Q.Hierarchy, DRagLint.Convert.Apply, DRagLint.Convert.PropTree, DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Diagnostics.AstChecks, DRagLint.Doc.Facts, DRagLint.Doc.SymbolFacts, DRagLint.Index.CallResolver (+13 more)</para>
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
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.IsComponentType (DRagLint.Convert.PropTree.pas), DRagLint.Doc.SymbolFacts.DescendsFromTestCase (DRagLint.Doc.SymbolFacts.pas), DRagLint.Lint.ProjectRules.CollectUsesGlobalCensus.IsDataModuleClass (DRagLint.Lint.ProjectRules.pas), DRagLint.LSP.Completion.EnclosingTypeDescendsFrom (DRagLint.LSP.Completion.pas), DRagLint.Query.Implementors.AncestorIs (DRagLint.Query.Implementors.pas)</para>
    /// <para>Calls: SameText</para>
    /// <para>Reads: Name, ResolvedName</para>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Index.CallResolver.pas) ?, DRagLint.CLI.DoHelpersOf (DRagLint.CLI.pas) ?, DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas) ?, DRagLint.Storage.SQLite.ReadHelperEdges (DRagLint.Storage.SQLite.pas) (+11 more)</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.Core.Interfaces, DRagLint.Index.CallResolver, DRagLint.Index.LibraryOracle, DRagLint.Lint.ProjectRules, DRagLint.Refactor.EnumHelper, DRagLint.Refactor.Unwith, DRagLint.Storage.SQLite</para>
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
  /// <para>Used by: DRagLint.Convert.Apply.BoundAccessSites.SiteIsBound (DRagLint.Convert.Apply.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped.SiteTargetType (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.RefAt (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Index.CallResolver.TCallResolver.DecideInlineInitType (DRagLint.Index.CallResolver.pas), DRagLint.Lint.InitSections.CollectHeavyInitialization (DRagLint.Lint.InitSections.pas) (+298 more)</para>
  /// <para>Used in units: DRagLint.Analysis.LintTree, DRagLint.Analysis.PurityStage, DRagLint.Charts.Q.WhoCalls, DRagLint.Charts.Q.Wiring, DRagLint.CLI, DRagLint.CLI.CallGraph, DRagLint.CLI.Wiring, DRagLint.Context.Bundler, DRagLint.Convert.Apply, DRagLint.Convert.GlyphVacuum (+41 more)</para>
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
  end;

  /// <summary>v14 (D5): one resolved call-site edge, written by the
  /// ResolveCallTargets pass and read back by the Called-from / find-callees
  /// queries. Stored Confidence is ALWAYS 'certain' or 'ambiguous' (the two
  /// values the resolver writes to call_edges.confidence).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveBareMemberRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveOne (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveParenlessRead (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveWriteEdge (DRagLint.Index.CallResolver.pas) (+60 more)</para>
  /// <para>Used in units: DRagLint.Analysis.PurityStage, DRagLint.CLI.CallGraph, DRagLint.Core.Interfaces, DRagLint.Doc.Drift, DRagLint.Doc.Facts, DRagLint.Index.CallResolver, DRagLint.Lint.InitSections, DRagLint.Lint.TaintRules, DRagLint.LSP.Feature.CallHierarchy, DRagLint.Query.Callers, DRagLint.Report.CycleEdge, DRagLint.Report.CycleHubSurface, DRagLint.Report.CyclePlan, DRagLint.Report.RCallTree, DRagLint.Storage.SQLite</para>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Storage.SQLite.pas) ?, DRagLint.CLI.Wiring.DoImpact (DRagLint.CLI.Wiring.pas) ?, DRagLint.Query.Implementors.OverridesInto (DRagLint.Query.Implementors.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindDispatchLinks (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.CLI.Wiring, DRagLint.Core.Interfaces, DRagLint.Query.Implementors, DRagLint.Storage.SQLite</para>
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
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindResolvedCallers (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindUnresolvedNameCallers (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetAmbiguousCalls (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.CLI.CallGraph, DRagLint.Core.Interfaces, DRagLint.Core.Model, DRagLint.Doc.Facts, DRagLint.Doc.SymbolFacts, DRagLint.Lint.EffectRules, DRagLint.Lint.TaintRules, DRagLint.LSP.Feature.CallHierarchy, DRagLint.Query.Callers, DRagLint.Query.HappensBefore.Roots, DRagLint.Report.RCallTree, DRagLint.Storage.SQLite</para>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Query.Callers.pas) ?, DRagLint.Doc.Facts.TDocFactsBuilder.Build.AddEchoRows (DRagLint.Doc.Facts.pas) ?, DRagLint.Query.Callers.SetterArgWriteEchoes (DRagLint.Query.Callers.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindAccessorEchoUses (DRagLint.Storage.SQLite.pas) (+1 more)</para>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.BuildMaps (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetEnumValueSymbols (DRagLint.Storage.SQLite.pas) (+7 more)</para>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Index.IncludeUses.pas) ?, DRagLint.CLI.DropUsesFragmentParseErrors (DRagLint.CLI.pas) ?, DRagLint.Index.IncludeUses.BuildFileIncludeRows (DRagLint.Index.IncludeUses.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetIncludeSites (DRagLint.Storage.SQLite.pas) (+11 more)</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.Core.Interfaces, DRagLint.Index.IncludeUses, DRagLint.Lint.IncludeCycleRules, DRagLint.Lint.ProjectRules, DRagLint.Storage.SQLite</para>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Index.CallResolver.pas) ?, DRagLint.Index.CallResolver.TCallResolver.AcrossHosts (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.AcrossHostsEdge (DRagLint.Index.CallResolver.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetIncludeHosts (DRagLint.Storage.SQLite.pas) (+11 more)</para>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.FormsMap.pas) ?, declaration (DRagLint.Parser.DFM.pas) ?, DRagLint.Parser.DFM.EmitDfmObject (DRagLint.Parser.DFM.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetDfmObjects (DRagLint.Storage.SQLite.pas) (+6 more)</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Core.Interfaces, DRagLint.FormsMap, DRagLint.Parser.DFM, DRagLint.Parser.DFMProps, DRagLint.Storage.SQLite</para>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.FormsMap.Dfm.pas) ?, DRagLint.FormsMap.Dfm.TFormDfmTree.LoadFromIndexOrFile (DRagLint.FormsMap.Dfm.pas) ?, DRagLint.FormsMap.Dfm.TFormDfmTree.LoadFromRows (DRagLint.FormsMap.Dfm.pas) ?, DRagLint.Parser.DfmNav.ScanDfmNav (DRagLint.Parser.DfmNav.pas) (+5 more)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.FormsMap.Dfm, DRagLint.Parser.DfmNav, DRagLint.Storage.SQLite</para>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), declaration (DRagLint.FormsMap.Dfm.pas), DRagLint.FormsMap.Dfm.TFormDfmTree.LoadFromIndexOrFile (DRagLint.FormsMap.Dfm.pas), DRagLint.FormsMap.Dfm.TFormDfmTree.LoadFromLines (DRagLint.FormsMap.Dfm.pas), DRagLint.FormsMap.Dfm.TFormDfmTree.LoadFromRows (DRagLint.FormsMap.Dfm.pas) (+5 more)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.FormsMap.Dfm, DRagLint.Parser.DfmNav, DRagLint.Storage.SQLite</para>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, DRagLint.Report.CyclePlan.ClauseEdit (DRagLint.Report.CyclePlan.pas) ?, DRagLint.Report.CyclePlan.DropGuardedBlocks (DRagLint.Report.CyclePlan.pas) ?, DRagLint.Report.CyclePlan.GuardRegionByTable (DRagLint.Report.CyclePlan.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetPpRegions (DRagLint.Storage.SQLite.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Report.CyclePlan, DRagLint.Storage.SQLite</para>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.FormsMap.pas) ?, DRagLint.FormsMap.DfmPropsCanonical (DRagLint.FormsMap.pas) ?, DRagLint.Parser.DFM.DfmPropRow (DRagLint.Parser.DFM.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetDfmProperties (DRagLint.Storage.SQLite.pas) (+9 more)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.FormsMap, DRagLint.Parser.DFM, DRagLint.Parser.DFMProps, DRagLint.Storage.SQLite</para>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, DRagLint.Parser.Delphi13.HarvestAttributes.AddList (DRagLint.Parser.Delphi13.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetAttributes (DRagLint.Storage.SQLite.pas), DRagLint.V152.ATLB.Support.TDebugDisplayCheck.Check (DRagLint.V152.ATLB.Support.pas) ?, DRagLint.V152.ATLB.Support.TMemberPrivacy.Find (DRagLint.V152.ATLB.Support.pas) ? (+3 more)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Parser.Delphi13, DRagLint.Storage.SQLite, DRagLint.V152.ATLB.Support</para>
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
  /// <para>Used by: DRagLint.Parser.Delphi13.HarvestStringLiterals.Visit (DRagLint.Parser.Delphi13.pas), DRagLint.Parser.DFM.WalkObject (DRagLint.Parser.DFM.pas), DRagLint.Parser.DFM.WalkProperty (DRagLint.Parser.DFM.pas), DRagLint.Parser.Markdown.TMdState.Add (DRagLint.Parser.Markdown.pas), DRagLint.Parser.Sql.TFirebirdSqlParser.Parse (DRagLint.Parser.Sql.pas) (+18 more)</para>
  /// <para>Used in units: DRagLint.Convert.Apply, DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Lint.DocRules, DRagLint.Lint.ProjectRules, DRagLint.Parser.Delphi13, DRagLint.Parser.DFM, DRagLint.Parser.Markdown, DRagLint.Parser.Sql, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TStringLiteral = record
    Id       : Int64  ;
    FileId   : Int64  ;
    /// <summary>Enclosing symbol; 0 until indexer resolves it.</summary>
    SymbolId : Int64  ;
    /// <summary>Source language: 'pas' | 'dfm' | 'sql'.</summary>
    Source   : string ;
    /// <summary>Literal kind: 'literal'|'const'|'resourcestring'|'format'|'dfm-prop'|'sql-exception'.</summary>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), declaration (DRagLint.Storage.SQLite.pas), DRagLint.CLI.CollectNearHops (DRagLint.CLI.pas), DRagLint.MCP.Server.NeighborsText (DRagLint.MCP.Server.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsWithinHops (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.Core.Interfaces, DRagLint.MCP.Server, DRagLint.Storage.SQLite</para>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, DRagLint.CLI.ApplyNearFilter (DRagLint.CLI.pas) ?, DRagLint.CLI.DoQueryText (DRagLint.CLI.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.SearchText (DRagLint.Storage.SQLite.pas), DRagLint.V152.PROJ2.Support.ClassNamedElsewhere (DRagLint.V152.PROJ2.Support.pas) ? (+1 more)</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.Core.Interfaces, DRagLint.Storage.SQLite, DRagLint.V152.PROJ2.Support</para>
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
  /// <para>Used by: declaration (DRagLint.Core.Model.pas), declaration (DRagLint.Lint.QueryRules.pas)</para>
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
  /// <summary>Per-routine row cap (a generated huge routine emits the first DF_ROW_CAP rows and a Writeln note).</summary>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Index.DataFlowFacts.pas) ?, DRagLint.Index.DataFlowFacts.TCollector.AddRow (DRagLint.Index.DataFlowFacts.pas), DRagLint.Index.DataFlowFacts.TCollector.Create (DRagLint.Index.DataFlowFacts.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.ReadDataFlowRows (DRagLint.Storage.SQLite.pas) (+27 more)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Index.DataFlowFacts, DRagLint.Lint.TaintRules, DRagLint.Storage.SQLite</para>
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
  /// <remarks>Strings use the DSFA_* constants; an unused string is '', an unused position 0. Ordinal is
  /// assigned by the store on write (the row's index in the file's array) and filled by the readers.</remarks>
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
  /// <remarks>Parent is the INDEX of the enclosing loop of the same routine in the file's
  /// TExtFileFacts.LoopFacts array (= its ordinal), -1 = none. Ordinal is set by the store.</remarks>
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
  /// <remarks>SPARSE: a symbol with no row reads as Default: may return, not in a variant part, by
  /// value, position unknown. SymbolIdx indexes TParseResult.Symbols on the write side (the store maps
  /// it to symbols.id); readers fill SymbolId and leave SymbolIdx -1.</remarks>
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
  /// <remarks>Emitted by the Delphi parser into TParseResult.CallLiteralArgs or by a routine-facts hook
  /// into TExtFileFacts.CallLiteralArgs. SymbolId is resolved by the indexer (0 = no enclosing routine)
  /// when the producer leaves it 0. A subscript (`DS.FieldValues['X']`) is stored with CallLine /
  /// CallCol = the index-access ref, CLA_KIND_STRING, CLA_KIND_CONST and CLA_KIND_IDENT only. An include parsed in
  /// several define contexts stores the union of its contexts' rows (one row per call position /
  /// argument / literal).</remarks>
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
  /// <remarks>Key (file, Ordinal, PartIndex); the PRODUCER sets Ordinal (0-based expression number in
  /// the file) and PartIndex (0-based, in source order), the store writes them as given. Line / Col =
  /// the expression start; every part of one expression repeats them. SymbolId 0 is stored NULL.
  /// PartText is cut at CLA_VALUE_MAX; at most SE_MAX_PARTS parts, the rest is one SE_PART_EXPR tail
  /// (a doubt).</remarks>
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
  /// <remarks>Ordinal = the row's index in TExtFileFacts.MemberStringWrites (set by the store).
  /// Value is the folded text when every part is a literal or a constant declared in THIS file
  /// (Complete = 1), else '' with Complete = 0 (a doubt). ExprOrdinal = string_exprs ordinal of the
  /// right side, -1 when it is one literal / constant. SymbolId 0 is stored NULL.</remarks>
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
  /// <remarks>Key (file, CallLine, CallCol); a second row at the same position replaces the first.
  /// `Q.Open;` -> 0 / HasParens 0, `Q.Open()` -> 0 / 1. No row (pre-1.63 DB) = count unknown.</remarks>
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

  /// <summary>One indirect_edges row (B5, lane EXT-C2): "the call site / event CAN run TargetId".
  /// A DERIVED whole-table fact: the indirect pass returns every row, ISymbolStore.ReplaceIndirectEdges
  /// replaces the table.</summary>
  /// <remarks>RefId 0 = no call ref (a .dfm event the framework fires); CallerId 0 = no calling routine
  /// in this index. BindFileId / BindLine / BindCol = where the target was bound (the assignment, or the
  /// .dfm property line), 0 when unknown.</remarks>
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

  /// <summary>Every 1.56 / 1.63 per-file fact of one file, written in one call by ISymbolStore.PutExtFacts
  /// (which REPLACES the file's rows in all seven tables, also when an array is empty).</summary>
  /// <remarks>Filled by the indexer: SymbolExtras and CallLiteralArgs start from the parser's
  /// TParseResult arrays; the routine-facts hooks (TIndexer.RegisterRoutineFactsHook) append to any of
  /// the four. A hook appends (`A:= A + [Row]`), never reorders: an array index is the row's ordinal and
  /// TLoopFactRow.Parent refers to it.</remarks>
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
  end;
  /// <summary>One hop of a finding's path (taint: source -> hops -> sink), serialised as an element of
  /// the `path` array in `lint --format json` and as a SARIF threadFlow location.</summary>
  /// <remarks>
  /// Empty for every rule that does not produce a path. Hop 0 is the SOURCE; the last hop is the
  /// SINK (the finding's own position).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas), DRagLint.Lint.TaintRules.TTaintWalker.Loc (DRagLint.Lint.TaintRules.pas)</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.Core.Model, DRagLint.Lint.TaintRules</para>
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
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas) ?, DRagLint.CLI.ApplyLineMarkers.EmitHint (DRagLint.CLI.pas), DRagLint.CLI.CircularUsesForFile (DRagLint.CLI.pas), DRagLint.CLI.UnitNotInLibraryFindings (DRagLint.CLI.pas), [dclDragLintWizard]DRagLint.Core.Model.TLintFinding.AtSymbol (DRagLint.Core.Model.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit.CheckList (DRagLint.Diagnostics.AstChecks.pas)</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.Core.Interfaces, [dclDragLintWizard]DRagLint.Core.Model, DRagLint.Diagnostics.AstChecks, DRagLint.Diagnostics.BoundsNilChecks, DRagLint.Diagnostics.CloneChecks, DRagLint.Diagnostics.ConcurrencyChecks, DRagLint.Diagnostics.ControlFlowChecks, DRagLint.Diagnostics.DeadCodeChecks, DRagLint.Diagnostics.DeclChecks</para>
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

    { taint wave T0 (2026-10-27): the source -> hops -> sink path of a taint finding (hop 0 = source,
      last = sink). Empty for every other rule (zeroed by Default). Serialised to `--format json` as
      `path` only when non-empty (T2) and to SARIF codeFlows (T3); never to the rule cache. }
    Path: TArray<TLintLocation>;
    { TAINTDEDUP (1.52): a taint rule reports ONE finding per sink site (file, line, col, rule); when
      more than one distinct path reaches it, Paths holds them ALL, shortest first (Paths[0] = Path),
      each source-first and sink-last. Empty when there is one path (Path says it). Serialised to
      `--format json` as `paths` only when it holds 2+ paths; never to the rule cache. }
    Paths: TArray<TArray<TLintLocation>>;

    /// <summary>A finding positioned on a symbol's declaration name.</summary>
    /// <param name="pRuleId">Rule id the finding reports under.</param>
    /// <param name="pFilePath">Path of the file declaring pSym (the store resolves it from FileId).</param>
    /// <param name="pSym">The symbol; its FileId, StartLine and Name anchor the finding.</param>
    /// <param name="pSeverity">Severity string ('hint', 'warning', ...).</param>
    /// <returns>A finding on pSym's start line, spanning its name; the column is pSym.StartCol, or 1
    /// when the index holds none. Message and every other field stay at their Default values.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.EnumOrdinalPersisted.CollectEnumOrdinalPersisted.Report (DRagLint.Lint.EnumOrdinalPersisted.pas), DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue.Report (DRagLint.Lint.UnusedEnumValue.pas), DRagLint.Lint.UnusedGlobal.CollectUnusedGlobal.Report (DRagLint.Lint.UnusedGlobal.pas)</para>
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
    /// <para>Called from: DRagLint.Lint.UnusedEnumValue.CollectUnusedEnumValue (DRagLint.Lint.UnusedEnumValue.pas), DRagLint.Lint.UnusedGlobal.CollectUnusedGlobal (DRagLint.Lint.UnusedGlobal.pas)</para>
    /// <para>Calls: CompareText</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Model.TLintFinding.AtSymbol"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure SortByLocation(const pList: TList<TLintFinding>); static;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas), DRagLint.Core.Indexer.FindDocRegionAbove (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.IndexFileBody (DRagLint.Core.Indexer.pas), DRagLint.Doc.Document.FindDocRegionAbove (DRagLint.Doc.Document.pas), DRagLint.Doc.Document.TDocumenter.ExistingDocForSymbol (DRagLint.Doc.Document.pas)</para>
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
  /// <para>Used by: DRagLint.Core.Indexer.FindDocRegionAbove (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.PaintDocOwner (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.IndexFileBody (DRagLint.Core.Indexer.pas), DRagLint.Doc.Document.FindDocRegionAbove (DRagLint.Doc.Document.pas), DRagLint.Doc.Document.NarrowToTrailingDocBlock (DRagLint.Doc.Document.pas) (+8 more)</para>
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
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas), [dclDragLintWizard]DRagLint.Core.Model.ParamsToJson (DRagLint.Core.Model.pas), DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas), DRagLint.Parser.DocComments.TDocCommentParser.ParsePasDoc (DRagLint.Parser.DocComments.pas), DRagLint.Parser.DocComments.TDocCommentParser.ParseXmlDoc (DRagLint.Parser.DocComments.pas)</para>
  /// <para>Used in units: DRagLint.Core.Model, DRagLint.Doc.Drift, DRagLint.Parser.DocComments</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocParam = record
    Name: string;
    Desc: string;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas), [dclDragLintWizard]DRagLint.Core.Model.ExceptionsToJson (DRagLint.Core.Model.pas), DRagLint.Doc.Drift.TDocDrift.Analyze/4 (DRagLint.Doc.Drift.pas), DRagLint.Parser.DocComments.TDocCommentParser.ParsePasDoc (DRagLint.Parser.DocComments.pas), DRagLint.Parser.DocComments.TDocCommentParser.ParseXmlDoc (DRagLint.Parser.DocComments.pas)</para>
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
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas), [dclDragLintWizard]DRagLint.Core.Model.StrToUnitUseSection (DRagLint.Core.Model.pas), [dclDragLintWizard]DRagLint.Core.Model.UnitUseSectionToStr (DRagLint.Core.Model.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol.PickShadowingType (DRagLint.Index.CallResolver.pas), DRagLint.Lint.InitSections.OrderDependsOnConfig (DRagLint.Lint.InitSections.pas)</para>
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
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas), [dclDragLintWizard]DRagLint.Core.Model.IncludeUsesRefusal (DRagLint.Core.Model.pas), DRagLint.Index.CallResolver.TCallResolver.ResolveTypeNameToSymbol.PickShadowingType (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.UsesOrderPick (DRagLint.Index.CallResolver.pas), DRagLint.Index.UsesRecoverWrite.HeaderRow (DRagLint.Index.UsesRecoverWrite.pas), DRagLint.Parser.Delphi13.TWalkState.EmitUnitUse (DRagLint.Parser.Delphi13.pas), DRagLint.Refactor.EnumHelper.TEnumHelperRefactoring.Build (DRagLint.Refactor.EnumHelper.pas)</para>
  /// <para>Used in units: DRagLint.Analysis.LintTree, DRagLint.Analysis.SurfaceAdapters, DRagLint.Analysis.SurfaceFingerprint, DRagLint.CLI, DRagLint.CLI.CallGraph, DRagLint.Context.Bundler, DRagLint.Convert.Apply, DRagLint.Core.Indexer, DRagLint.Core.Interfaces, [dclDragLintWizard]DRagLint.Core.Model</para>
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
    /// <para>Called from: DRagLint.CLI.DoUsesFix (DRagLint.CLI.pas), [dclDragLintWizard]DRagLint.Core.Model.TUnitUse.HostCol (DRagLint.Core.Model.pas), [dclDragLintWizard]DRagLint.Core.Model.TUnitUse.HostLine (DRagLint.Core.Model.pas), [dclDragLintWizard]DRagLint.Core.Model.TUnitUse.IncludeSuffix (DRagLint.Core.Model.pas), DRagLint.Lint.InitSections.OrderDependsOnConfig (DRagLint.Lint.InitSections.pas)</para>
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
    /// <para>Called from: DRagLint.CLI.CircularUsesForFile (DRagLint.CLI.pas), DRagLint.CLI.DoQueryUnitUsageProjectWide (DRagLint.CLI.pas), DRagLint.Lint.InitSections.TInitGraph.UsesOfFile (DRagLint.Lint.InitSections.pas), DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUsedUnitResolvable (DRagLint.Lint.ProjectChecks.pas), DRagLint.Lint.ProjectRules.CollectCircularUsesDetailed.CycleUsesLine (DRagLint.Lint.ProjectRules.pas)</para>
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
    /// <para>Called from: DRagLint.Lint.InitSections.TInitGraph.UsesOfFile (DRagLint.Lint.InitSections.pas), DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUsedUnitResolvable (DRagLint.Lint.ProjectChecks.pas), DRagLint.Lint.ProjectRules.ProjAnchorAtUsesIn (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.TProjectLintRules.CheckLayering (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas)</para>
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
    /// <para>Calls: DRagLint.Core.Model.TUnitUse.FromInclude, ExtractFileName, Format</para>
    /// <para>Returns: Format(' (in include %s, line %d)', [ExtractFileName(OriginPath), StartLine]); ''</para>
    /// <para>Reads: OriginPath, StartLine</para>
    /// <seealso cref="DRagLint.Core.Model.TUnitUse.FromInclude"/>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), declaration (DRagLint.Storage.SQLite.pas), DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls.CollectLibraryMasking (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls.CollectLibraryMasking.ReportName (DRagLint.Lint.ProjectRules.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Lint.ProjectRules, DRagLint.Storage.SQLite</para>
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
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas), DRagLint.Doc.Document.TDocumenter.BuildForSymbol (DRagLint.Doc.Document.pas), DRagLint.Doc.Document.TDocumenter.ExistingDocFor (DRagLint.Doc.Document.pas), DRagLint.Doc.Document.TDocumenter.ExistingDocForSymbol (DRagLint.Doc.Document.pas), DRagLint.LSP.Server.TLSPServer.HandleHoverBundle (DRagLint.LSP.Server.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetSymbolDoc (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.CLI.Hover, DRagLint.Core.Indexer, DRagLint.Core.Interfaces, [dclDragLintWizard]DRagLint.Core.Model, DRagLint.Doc.Document, DRagLint.Doc.Drift, DRagLint.Doc.Regions, DRagLint.Hover.Renderer, DRagLint.Lint.DocRules</para>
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
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas), DRagLint.CLI.DoSelfTestRecreate (DRagLint.CLI.pas), [dclDragLintWizard]DRagLint.Core.Model.DefaultDocConfig (DRagLint.Core.Model.pas)</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.CLI.Common, DRagLint.Core.Indexer, DRagLint.Core.Model</para>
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
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas) ?, [dclDragLintWizard]declaration (DRagLint.Index.Manifest.pas) ?, DRagLint.Doc.Document.TDocumenter.BuildFor/2 (DRagLint.Doc.Document.pas), DRagLint.Doc.Facts.TDocFactsRenderOptions.Defaults (DRagLint.Doc.Facts.pas), [dclDragLintWizard]DRagLint.Index.Manifest.LoadDocHandlesOptions (DRagLint.Index.Manifest.pas), [dclDragLintWizard]DRagLint.Index.Manifest.TDocSettings.Defaults (DRagLint.Index.Manifest.pas)</para>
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
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindTransitiveCallers (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.CLI.Wiring, DRagLint.Context.Bundler, DRagLint.Core.Interfaces, DRagLint.Core.Model, DRagLint.LSP.Server, DRagLint.MCP.Server, DRagLint.Query.CrossImpact, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TImpactLevel = record
    Depth      : Integer       ;
    CallerCount: Integer       ;
    UnitCount  : Integer       ;
    Categories : TArray<string>;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetClassSurface (DRagLint.Storage.SQLite.pas)</para>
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
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetSymbolSlice (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetSymbolSlice.StaleAnchorChunk (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.Context.Bundler, DRagLint.Core.Interfaces, DRagLint.Core.Model, DRagLint.MCP.Server, DRagLint.Storage.SQLite</para>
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
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas), DRagLint.Doc.Wiki.TWikiParser.Walk (DRagLint.Doc.Wiki.pas), DRagLint.Doc.Wiki.TWikiParser.Walk.StartTopic (DRagLint.Doc.Wiki.pas)</para>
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
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), DRagLint.CLI.ConvertApply.ReindexPreview (DRagLint.CLI.ConvertApply.pas), DRagLint.Index.Freshness.ChangedFilePaths (DRagLint.Index.Freshness.pas), DRagLint.Index.Freshness.ProbeIndexFreshness (DRagLint.Index.Freshness.pas), DRagLint.Index.Freshness.StampState (DRagLint.Index.Freshness.pas) (+5 more)</para>
  /// <para>Used in units: DRagLint.CLI.ConvertApply, DRagLint.Convert.UsesReconcile, DRagLint.Core.Interfaces, DRagLint.Index.Freshness, DRagLint.Query.SyntaxCountVerb, DRagLint.Refactor.Rename, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFileStamp = record
    /// <summary>Path in the canonical stored form (see NormalizeStoredPath).</summary>
    Path     : string;
    /// <summary>files.mtime_unix as recorded at parse time.</summary>
    MTimeUnix: Int64 ;
  end;

  // v0.18: resolved caller entry for a context bundle (FilePath pre-resolved
  // from FileId so renderers don't need a store callback).
  /// <summary><!-- drag-lint:auto sum -->v0.18: resolved caller entry for a context
  /// bundle (FilePath pre-resolved from FileId so renderers don't need a store callback).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas), DRagLint.Context.Bundler.TContextBundler.Build (DRagLint.Context.Bundler.pas)</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.Context.Bundler, DRagLint.Core.Model</para>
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
  end;

  /// <summary>Sites reaching a bundle target through one interface method.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard]declaration (DRagLint.Core.Model.pas), DRagLint.Context.Bundler.TContextBundler.Build (DRagLint.Context.Bundler.pas)</para>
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
  /// <para>Used by: declaration (DRagLint.Analysis.LintTree.pas) ?, DRagLint.Analysis.LintTree.CompileDependents (DRagLint.Analysis.LintTree.pas) ?, DRagLint.CLI.DoLintTree (DRagLint.CLI.pas) ?, DRagLint.Diagnostics.CompileCheck.TCompileChecker.ParseLine (DRagLint.Diagnostics.CompileCheck.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindCompilerFindingsForFile (DRagLint.Storage.SQLite.pas) (+23 more)</para>
  /// <para>Used in units: DRagLint.Analysis.LintTree, DRagLint.CLI, DRagLint.Core.Interfaces, DRagLint.Diagnostics.CompileCheck, DRagLint.LSP.Completion, DRagLint.MCP.Server, DRagLint.Refactor.CompileGate, DRagLint.Storage.SQLite</para>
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
  /// <para>Used by: declaration (DRagLint.Context.Bundler.pas), DRagLint.CLI.DoBenchContext (DRagLint.CLI.pas), DRagLint.CLI.DoContext (DRagLint.CLI.pas), DRagLint.Context.Bundler.CapTypeBodies (DRagLint.Context.Bundler.pas), DRagLint.Context.Bundler.OmittedMethodCount (DRagLint.Context.Bundler.pas) (+4 more)</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.Context.Bundler</para>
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
/// <para>Calls: Format</para>
/// <para>Returns: Format('-- %s%d omitted by cap %d; rerun with %s %d', [if AAtLeast then 'at least ' else '', AOmitted, ACap, AFlag, ARerun])</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CapOmittedNote(AOmitted, ACap: Integer; AAtLeast: Boolean; const AFlag: string; ARerun: Integer): string;

/// <param name="AFormat"><!-- drag-lint:auto type -->TDocFormat</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: 'xmldoc'; 'pasdoc'; 'oneline';
/// 'loose'; 'unknown'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Hover.Renderer.RenderHoverJson/2 (DRagLint.Hover.Renderer.pas), DRagLint.MCP.Server.TMCPServer.FormatDocAsJson (DRagLint.MCP.Server.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.UpsertSymbolDoc (DRagLint.Storage.SQLite.pas)</para>
/// <para>Pure</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DocFormatToStr     (AFormat : TDocFormat     ): string;
/// <param name="ASection"><!-- drag-lint:auto type -->TUnitUseSection</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: 'interface'; 'implementation';
/// 'program'; 'package'; 'unknown'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DoDumpParseUses (DRagLint.CLI.pas), DRagLint.CLI.DoQueryUnitUsageProjectWide (DRagLint.CLI.pas), DRagLint.Index.IncludeUses.BuildFileIncludeRows (DRagLint.Index.IncludeUses.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ReplaceHeaderUnits (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.UpsertUnitUse (DRagLint.Storage.SQLite.pas)</para>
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
/// <para>Calls: SameText</para>
/// <para>Pure</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function StrToUnitUseSection(const AStr: string): TUnitUseSection          ;
/// <param name="S"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto type -->string</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DoCheckUnit (DRagLint.CLI.pas), DRagLint.CLI.DoCompileCheck (DRagLint.CLI.pas), DRagLint.CLI.DoGhostCheck (DRagLint.CLI.pas), DRagLint.CLI.Graph.DoGraph (DRagLint.CLI.Graph.pas), DRagLint.Context.Bundler.TContextBundler.RenderJson (DRagLint.Context.Bundler.pas), [dclDragLintWizard]DRagLint.Core.Model.ExceptionsToJson (DRagLint.Core.Model.pas), [dclDragLintWizard]DRagLint.Core.Model.ParamsToJson (DRagLint.Core.Model.pas), [dclDragLintWizard]DRagLint.Core.Model.SeeAlsoToJson (DRagLint.Core.Model.pas)</para>
/// <para>Calls: Format</para>
/// <para>Pure</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function JsonEscape(const S: string): string                               ;
/// <param name="AParams"><!-- drag-lint:auto type -->const TArray&lt;TDocParam &gt;</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: '[' + string.Join(',', Parts) +
/// ']'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.UpsertSymbolDoc (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: DRagLint.Core.Model.JsonEscape, Format</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.Model.JsonEscape"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParamsToJson    (const AParams    : TArray<TDocParam    >): string;
/// <param name="AExceptions"><!-- drag-lint:auto type -->const TArray&lt;TDocException&gt;</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: '[' + string.Join(',', Parts) +
/// ']'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.UpsertSymbolDoc (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: DRagLint.Core.Model.JsonEscape, Format</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.Model.JsonEscape"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExceptionsToJson(const AExceptions: TArray<TDocException>): string;
/// <param name="ASeeAlso"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: '[' + string.Join(',', Parts) +
/// ']'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.UpsertSymbolDoc (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: DRagLint.Core.Model.JsonEscape, Format</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Core.Model.JsonEscape"/>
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
/// <para>Returns: (AEndLine &gt;= ADeclLine - 1 - AAllowGap) and (AEndLine &lt;= ADeclLine - 1)</para>
/// <para>Effect-free (proven)</para>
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
  it was applied to a Win64 build, while run_formsmap.ps1 (and run_wiring.ps1)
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
  regression fence for the two guards. }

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
  /// <summary>E-IS-NEVER-TRUE: symbols.directives of a class declared `class sealed`; '' on any
  /// other class. A sealed class has no descendants, so what it does not implement nobody below it
  /// can, the fact is-never-true stands on.</summary>
  CLASS_DIRECTIVE_SEALED = 'sealed';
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
  /// <summary>1.52 EXTGAPS2 (HB6): one entry of an `exports` clause (`exports Foo, U.Bar name 'b';`): the
  /// routine is named, not called. name_text = the routine's last name segment, receiver_text = its
  /// qualifier ('' when bare).</summary>
  /// <remarks>The resolver binds refs.symbol_id like a bare call (ValueOnly): NO call_edges row, so
  /// find-callers --resolved, the call graph and call-path do not list an exports entry as a caller, and
  /// the unresolved-call complement (CallSiteRefKindSql) never counts one. Kind-blind readers (usages,
  /// rename, the unused-symbol rules, find-deadcode) still see the bound ref, so an exported routine is
  /// never dead; check-init roots read it as the 'exported' escape class. Was REF_KIND_CALL with a
  /// certain call edge (150 X1) until 1.52. Emitted only by a deep (usage-ref) parse. Pinned by
  /// tests\autotest\run_exports_clause_refs.ps1 and run_extgaps2_extraction.ps1.</remarks>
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
  /// tests\autotest\run_v152_RENFACT.ps1.</remarks>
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

  /// <summary>refs.external_kind of a call through an event property or procedural field:
  /// external_target names the PROPERTY / field; the routine behind it is chosen at run time,
  /// so it is never a routine edge (owner ruling 2026-11-08, E-RECV-UNDECIDABLE D10).</summary>
  EXTERNAL_KIND_INDIRECT  = 'indirect';
  /// <summary>refs.external_kind of a compiler intrinsic call (`TBytes.Create(1, 2)`):
  /// external_target is a synthetic built-in name that no index declares (D08).</summary>
  EXTERNAL_KIND_INTRINSIC = 'intrinsic';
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
/// <remarks>An explicit `L.GetEnumerator` is spanned on its own name and answers False.
/// Case-insensitive, like Delphi. Pure. Pinned by tests\callresolve\run_forin_enumerator_refs.ps1.
/// TEXT ONLY: an iterable whose first word IS the member's name (`for X in Current do`) reads as
/// explicit here. Callers that hold the ref's receiver_text use the overload that takes it.</remarks>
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
/// <remarks>The iterable's own read (receiver ''), an explicit `E.Current` (receiver `E`) and an explicit
/// `L.GetEnumerator().Current` (after a '.') answer False. A REF_RECEIVER_TOO_LONG receiver answers as the
/// text-only overload does. Case-insensitive. Pure. Pinned by tests\autotest\run_forin_site.ps1 (unit) and
/// tests\callresolve\run_forin_named_iterable.ps1 (index / rename).</remarks>
function IsForInImplicitSite(const ANameText, AReceiverText, ALineText: string; ACol: Integer): Boolean; overload;

/// <summary>1.61 EXT.2 task B: do two recorded receiver texts name the same receiver?</summary>
/// <param name="A">One refs.receiver_text.</param>
/// <param name="B">The other.</param>
/// <returns>True when they are equal ignoring case and NEITHER is REF_RECEIVER_TOO_LONG: two
/// receivers too long to keep are two unknown texts, never a match.</returns>
/// <remarks>'' equals '' (two bare names), as plain equality had it. Pure. Pinned by
/// tests\ReceiverMatchTests.dpr (tests\autotest\run_receiver_match.ps1).</remarks>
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
/// <para>Calls: QuotedStr, Trim</para>
/// <para>Returns: ARefAlias + '.kind = ' + QuotedStr(REF_KIND_CALL)</para>
/// <para>Pure</para>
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
/// <para>Called from: DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Doc.Facts.FormatHoverCalledFromLine (DRagLint.Doc.Facts.pas), DRagLint.Doc.Facts.LeafNameIsUnambiguous (DRagLint.Doc.Facts.pas), DRagLint.Doc.Facts.LeafNameNotAmbiguous (DRagLint.Doc.Facts.pas), DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas)</para>
/// <para>Returns: AKind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor]</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CanBeCallTarget(AKind: TSymbolKind): Boolean;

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
/// <para>Called from: DRagLint.Core.Model.IsCompilerIntrinsic (DRagLint.Core.Model.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas)</para>
/// <para>Calls: SameText</para>
/// <para>Complexity: 25 (cyclomatic, outer body), 27 lines (full implementation)</para>
/// <para>Pure</para>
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
/// <para>Called from: [dclDragLintWizard]DRagLint.Core.Model.StripGenericSegments.FlushSegment (DRagLint.Core.Model.pas), DRagLint.Parser.Delphi13.ClassBodyOrphanOwner (DRagLint.Parser.Delphi13.pas), DRagLint.Parser.Delphi13.TryWalkClassOrRecord (DRagLint.Parser.Delphi13.pas), DRagLint.Parser.Delphi13.TryWalkInterface (DRagLint.Parser.Delphi13.pas), DRagLint.Parser.Delphi13.TryWalkOtherTypeDecl (DRagLint.Parser.Delphi13.pas)</para>
/// <para>Calls: Copy, Pos, Trim</para>
/// <para>Returns: False; True</para>
/// <para>Mutates: ABare (out), AParams (out)</para>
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
/// <para>Called from: DRagLint.Storage.SQLite.FilterCandidatesByArity (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.PreferArity (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetTransitiveAncestors (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveAncestry (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: Copy, DRagLint.Core.Model.GenericArity.CloseGroup, Trim</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 31 lines (full implementation)</para>
/// <para>Pure</para>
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
/// <para>Called from: DRagLint.Parser.Delphi13.WalkDeclProc (DRagLint.Parser.Delphi13.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsByExactName (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsByQualifiedName (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: Copy</para>
/// <para>Pure</para>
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
/// <para>Called from: DRagLint.Context.Bundler.ResolveUniqueName (DRagLint.Context.Bundler.pas), DRagLint.Parser.Delphi13.Walk (DRagLint.Parser.Delphi13.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsByExactName (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsByQualifiedName (DRagLint.Storage.SQLite.pas)</para>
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
/// <para>Called from: DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas), DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.ResolveSymbolAt (DRagLint.LSP.Server.pas)</para>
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
/// <para>Called from: DRagLint.CLI.PreferFrameworkFirst (DRagLint.CLI.pas), DRagLint.Core.Model.CrossesGuiFramework (DRagLint.Core.Model.pas), DRagLint.Storage.SQLite.PickAncestorCandidateByScope (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FrameworkAnchorForFile (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: Copy, LastDelimiter</para>
/// <para>Pure</para>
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
/// <para>Called from: DRagLint.CLI.PreferFrameworkFirst (DRagLint.CLI.pas), [dclDragLintWizard]DRagLint.Core.Model.CrossesGuiFramework (DRagLint.Core.Model.pas), DRagLint.Storage.SQLite.PickAncestorCandidateByScope (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.PickAncestorCandidateByScope.WeakHitFrameworkUnconfirmed (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FrameworkAnchorForFile (DRagLint.Storage.SQLite.pas)</para>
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
/// <para>Called from: DRagLint.CLI.PreferFrameworkFirst (DRagLint.CLI.pas), [dclDragLintWizard]DRagLint.Core.Model.CrossesGuiFramework (DRagLint.Core.Model.pas), DRagLint.Storage.SQLite.PickAncestorCandidateByScope.WeakHitFrameworkUnconfirmed (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FrameworkAnchorForFile (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GuiFrameworkInUse (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: SameText</para>
/// <para>Pure</para>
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
/// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.ClassChain.ClimbFrom (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.ResolveViaBridgedAncestry.Climb (DRagLint.Convert.PropTree.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetTransitiveAncestors (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: DRagLint.Core.Model.DeclaringUnitOfQName, DRagLint.Core.Model.IsGuiFrameworkPrefix, DRagLint.Core.Model.UnitFrameworkPrefix, SameText</para>
/// <seealso cref="DRagLint.Core.Model.DeclaringUnitOfQName"/>
/// <seealso cref="DRagLint.Core.Model.IsGuiFrameworkPrefix"/>
/// <seealso cref="DRagLint.Core.Model.UnitFrameworkPrefix"/>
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
/// <para>Called from: DRagLint.CLI.DoUsesFix.ItemsToJson (DRagLint.CLI.pas), DRagLint.Refactor.EnumHelper.TEnumHelperRefactoring.Build (DRagLint.Refactor.EnumHelper.pas), DRagLint.Refactor.TextEdit.TFindUnitRefactoring.Build/8 (DRagLint.Refactor.TextEdit.pas), DRagLint.Report.CyclePlan.TCyclePlanner.BuildClauseEdit (DRagLint.Report.CyclePlan.pas)</para>
/// <para>Calls: ExtractFileName, Format</para>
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
/// <para>Calls: ExtractFileName, Format</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IncludeEditRefusal(const AKind, ASymbol, AIncPath: string; AIncLine: Integer;
  const AHostPath: string; AHostLine: Integer): string;

implementation

uses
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
  if FromInclude then
    Result:= Format(' (in include %s, line %d)', [ExtractFileName(OriginPath), StartLine])
  else
    Result:= '';
end;

{ TSymbol }

function TSymbol.DisplayName: string;
begin
  if GenericParams <> '' then Result:= Name + '<' + GenericParams + '>'
  else Result:= Name;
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
  raise Exception.CreateFmt('Unknown symbol kind: "%s"', [AText]);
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

function JsonEscape(const S: string): string;
var
  I: Integer;
  C: Char   ;
begin
  Result:= '';
  for I:= 1 to Length(S) do
  begin
    C:= S[I];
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
  Result:= (AEndLine >= ADeclLine - 1 - AAllowGap) and (AEndLine <= ADeclLine - 1);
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

function CanBeCallTarget(AKind: TSymbolKind): Boolean;
begin
  Result:= AKind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor];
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
