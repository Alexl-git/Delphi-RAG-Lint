unit DRagLint.Storage.Schema;

interface

const
  { v20: refs.receiver_text -- the call-site receiver, so an unresolved call can
    be attributed to the type it was actually written against instead of to every
    symbol sharing its leaf name.
    v21: refs.external_target -- the qualified NAME of a call target that lives in
    another index (RTL/VCL/DevExpress/Spring), which call_edges structurally
    cannot hold because target_symbol_id is a NOT NULL FK into THIS DB.
    item 4: refs.receiver_type_text -- the receiver's declared type text (NULL = ALTERs (see there), so neither may be
    referenced from SCHEMA_DDL below -- read the INVARIANT. }
  { 21 -> 22 (2026-09-09, PLAN-routine-directives-in-index.md): additive
    symbols.directives (every routine directive, canonical, declaration order)
    and symbols.vis_explicit (was a visibility keyword written for this member's
    section). Both are ALSO retrofitted by Migrate() ALTERs for pre-v22 indexes,
    and both are present in the CREATE below for new ones -- the prop_access
    pattern. Riding the same bump: dfm-prop rows for EVERY value kind, not only
    string-valued properties. }
  { 22 -> 23 (2026-09-17, extractor batch): additive symbols.generic_params
    (the generic parameter list, name is now BARE) and
    type_ancestors.ancestor_type_args (the edge's instantiation arguments).
    Both ALTERed onto pre-v23 tables by Migrate(); type_ancestors is rebuilt
    by ResolveAncestry on every index run so its column fills on the next run.
    A pre-v23 symbols row reads generic_params NULL -> '' and its name still
    carries '<...>' until re-parsed -- which the extractor bump forces. }
  { 149 INT (2026-11-09): stays 23. Lane EX2 bumped 23 -> 24 for three file-fact tables written by
    the indexer per file (ISymbolStore.PutFileFacts) -- file_includes (F4: the
    resolved include directives of a file, with the host section and whether
    the directive stands in a uses list), dfm_objects (F5: every object block of
    a text .dfm, linked to its symbol) and pp_regions (F6: every conditional
    branch with its state under the index's profile). Created by Migrate(), not
    SCHEMA_DDL, so SCHEMA_DDL_FTS5_FIRST does not move. The bump rides extractor
    1.35, whose re-parse fills them. INT reverted the bump: the tables are ADDITIVE and probed
    (HasFileFacts), the data_flows / ref_types precedent, and a bump made every library index
    unusable (skipped as stale) until its re-parse -- the 149 battery and every post-deploy
    index run would have bound without the library.
    152b ST O16c: the unused reader ISymbolStore.GetFileIncludes (0 callers) was removed.
    152c INCR: file_includes is read by ISymbolStore.GetIncludeSites (one host file's
    sites: lint cycle-edge-in-include, unused-unit-in-uses' include-declared symbols and
    the lint-all filter that keeps a uses-fragment include from reporting parse errors);
    the indexer still writes it (PutFileFacts) and it stays SQL-facing (`drag-lint sql`,
    `schema`). Guard: DLTester DLT.T2e1.FileIncludesNoReader (R1/R2: GetFileIncludes stays gone).
    150 INT (2026-11-09): 23 -> 24 again, now SAFE on a 23 library: lane SC's read-compat range
    (SCHEMA_READ_MIN = 23) opens a v23 store for reading with the additive 150 tables probed
    (file_includes / dfm_objects / pp_regions, project_settings, pp_directives); a writer at
    v23 still takes the stale -> rebuild path.
    151 INT (2026-11-11): 24 -> 25 for dfm_properties and comment_facts (lane ST spec
    docs\superpowers\specs\2026-11-11-dfm-props-and-comment-facts.md): both ADDITIVE, created by
    Migrate and probed per table, so SCHEMA_READ_MIN stays 23 (a 23 / 24 index reads with the text
    fallback).
    1.51.1 lane INC2 (2026-11-16): 25 -> 26 for ref_host_bindings (B10, owner ruling OQ18: a ref
    inside a code include that several units include keeps one binding PER HOST). ADDITIVE,
    created by Migrate and probed by its readers (HasRefHostBindings), so SCHEMA_READ_MIN stays
    23: an older index reads as before (such a ref is unbound where its hosts differ). Written
    by the calls pass only, for refs it leaves unbound on the ref; filled by the next resolve
    of the include's refs.
    1.52 lane EXTINC (2026-11-17): 26 -> 27 for per-inclusion include parses (owner ruling B9i:
    an .inc is parsed in each host's own define context, contexts need not agree): the table
    inc_variants (include, host, variant, context hash) and the columns symbols.inc_variant /
    refs.inc_variant (0 = in every context of the include, k = context k only). ADDITIVE:
    created / ALTERed by Migrate (NOT NULL DEFAULT 0, so every existing row reads "every
    context") and read only by the resolve pass, which runs on a migrated writer; probed by
    HasIncVariants. SCHEMA_READ_MIN stays 23. Filled by the re-parse of the extractor bump
    that ships with it (INT). }
  { 1.56 lane EXT-S S1 (2026-11-26): stayed 27 until the bump commit (INT-FINAL, 2026-11-27: now 28). The 1.56 tables / columns (SCHEMA_DDL_V156*
    below) are ADDITIVE and probed; the version moves ONCE, in the bump commit at the freeze
    (the same commit as DRAGLINT_EXTRACTOR_VERSION), because schema= is part of the indexer
    fingerprint and a change re-parses every DB. }
  { 1.67 EXT168-PIN (2026-12-05): 28 -> 29 in the ONE 1.67 bump commit, the 1.56 rule above. The 1.67
    additions are ADDITIVE and probed: call_edges.edge_kind (ALTERed by Migrate, HasCallEdgeKind),
    the conditional-index tables (project_copies and the per-host define-set facts, COND-EXT). So
    SCHEMA_READ_MIN stays 23: a 23..28 index still opens for reading. }
  { 1.69 EXT169-PIN (2026-12-13): 29 -> 30 in the ONE 1.69 bump commit, the 1.56 rule above. The 1.69
    additions are ADDITIVE and probed or rebuilt in place by Migrate: alias_slots / alias_events /
    alias_summaries, dfm_objects.pas_symbol_id, files.form_file_id / framework, file_includes_inactive,
    classref_args class_qname / param_qname (nullable ids, rebuilt), symbols.impl_file_id. So
    SCHEMA_READ_MIN stays 23: a 23..29 index still opens for reading. }
  SCHEMA_VERSION = 30;

  /// <summary>The oldest stored schema_version this engine READS without migrating
  /// (150 SC, docs\superpowers\specs\2026-11-09-schema-read-compat.md).</summary>
  /// <remarks>Every table or column added after SCHEMA_READ_MIN must be ADDITIVE
  /// and PROBED by its readers (HasFileFacts, HasDataFlows, TableExists ...), so a
  /// read-only open of an index in [SCHEMA_READ_MIN, SCHEMA_VERSION] is fully
  /// functional. A change that cannot be additive raises SCHEMA_READ_MIN to the new
  /// SCHEMA_VERSION in the same commit. Writers still upgrade through Migrate.</remarks>
  SCHEMA_READ_MIN = 23;

  // First index in SCHEMA_DDL that requires the SQLite FTS5 module.
  // Statements before this index are plain DDL safe on any SQLite build.
  // v14 (D5): call_edges (base SQLite, no FTS5) was inserted at indices
  // 47-49 (before the FTS5 block), so the FTS5-first index shifted from
  // 47 to 50 -- update this constant whenever entries are inserted before
  // the FTS5 block.
  // v15: type_helpers (base SQLite, no FTS5) adds 3 more statements,
  // shifting the FTS5-first index from 50 to 53.
  // v18 (ADP2 T1): symbol_facts (base SQLite, no FTS5) inserted at index 53
  // (right after the string_literals indexes, before the FTS5 block), so the
  // FTS5-first index shifted from 53 to 54.
  // B2 (2026-10-25): corrected 54 -> 56. v19 grew the base block by two statements
  // without moving this, so the FTS5 loop started at idx_string_literals_source /
  // symbol_facts and, with FTS5 or trigram absent, symbol_facts was never created.
  SCHEMA_DDL_FTS5_FIRST = 56;

  // Each statement is terminated with a semicolon on its own conceptual block.
  // We rely on FireDAC ExecSQL with a single statement per call (split at ';').
  //
  // INVARIANT (v0.83.1): no statement here may reference a column that was
  // retrofitted onto an existing table by a Migrate() ALTER (v9 impl spans,
  // v11 heritage, v12 is_virtual, v13 refs.enclosing_symbol_id). This array
  // runs BEFORE the ALTERs, and CREATE TABLE IF NOT EXISTS leaves an old
  // table's shape untouched -- so e.g. an index on such a column aborts the
  // whole migration with "no such column" on every pre-vN database. Indexes
  // on retrofitted columns belong in Migrate(), after their ALTER.
  // Purity v2: symbol_facts.effect_free / effect_summary / effect_witness are
  // Migrate() ALTERs too (no SCHEMA_VERSION bump) and must never enter this array.
  SCHEMA_DDL: array[0..60] of string = (
    'CREATE TABLE IF NOT EXISTS schema_meta (' + '  key   TEXT PRIMARY KEY,' + '  value TEXT NOT NULL' + ')',

    'CREATE TABLE IF NOT EXISTS files (' + '  id          INTEGER PRIMARY KEY,' + '  path        TEXT NOT NULL UNIQUE,' + '  mtime_unix  INTEGER NOT NULL,' +
    '  sha256      TEXT NOT NULL,' + '  parsed_at   INTEGER NOT NULL,' + '  language    TEXT NOT NULL' + ')',

    'CREATE TABLE IF NOT EXISTS symbols (' + '  id              INTEGER PRIMARY KEY,' + '  file_id         INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,' +
    '  parent_id       INTEGER REFERENCES symbols(id) ON DELETE CASCADE,' + '  kind            TEXT NOT NULL,' + '  name            TEXT NOT NULL,' +
    '  qualified_name  TEXT NOT NULL,' + '  signature       TEXT,' + '  modifiers       TEXT,' + '  section         TEXT,' + // interface | implementation (usability)
    // v11 (M1): raw ancestor list text for class/interface symbols ('TBar, IBaz');
    // NULL for non-class/interface or no ancestors. Migrate() ALTERs it onto
    // pre-v11 tables. Name normalization + cross-unit resolution happen later.
    '  heritage        TEXT,' +
    // v12 (M1): 1 when a method is virtually dispatched (virtual/dynamic/override),
    // else 0/NULL. Powers cross-unit virtual-method-in-constructor. Migrate() ALTERs.
    '  is_virtual      INTEGER,' +
    '  start_line      INTEGER NOT NULL,' + '  start_col       INTEGER NOT NULL,' + '  end_line        INTEGER NOT NULL,' + '  end_col         INTEGER NOT NULL,' +
    // v9: implementation body span (header..final 'end'); 0 when no body.
    // Migrate() ALTERs these onto pre-v9 tables (CREATE TABLE IF NOT EXISTS
    // does not add columns to an existing table).
    '  impl_start_line INTEGER,' + '  impl_end_line   INTEGER,' +
    // v17: property-leaf assignability engine. Accessor descriptor for a
    // property leaf -- 'ro' (read-only) / 'rw' (read+write) / 'wo' (write-only),
    // captured from the property's read/write clause during extraction (Task 6);
    // drives proptree is_writable = (prop_access <> 'ro'). NULL for non-property
    // symbols and for a bare redeclaration with no own accessor (resolved via
    // inheritance at query time). Migrate() ALTERs it onto pre-v17 tables.
    '  prop_access     TEXT,' +
    { v22: every routine directive, canonical lowercase, DECLARATION order,
      space-joined ('virtual overload stdcall'); '' when the routine has none;
      '' for non-routine symbols. NULL only on a row written by a pre-v22 index.
      Deliberately NOT folded into modifiers -- four consumers equality-match
      that as THE visibility word. No index: nothing queries it by value at
      volume; it is read per-symbol alongside the row. }
    '  directives      TEXT,' +
    { v22: 1 when a visibility keyword was written for this member's section,
      0 for the unlabelled leading section of a class or record. Under $M+ that
      unlabelled section is PUBLISHED while modifiers says 'public' for both,
      which is the ambiguity this resolves. NULL on a pre-v22 row, read back as
      1 (claiming the keyword was written invents nothing; the other default
      would invent published members across every old index). }
    '  vis_explicit    INTEGER,' +
    { v23: generic parameter list as written, brackets stripped; NULL for a
      non-generic symbol. Never a match key -- name is bare. }
    '  generic_params  TEXT,' +
    { 1.40 (CLASSCTOR-KIND): 1 for a routine declared with `class` (class
      constructor/destructor/procedure/function/operator), 0 otherwise. NULL on
      a row written before the column existed, read back as 0. Migrate() ALTERs
      it onto older tables -- the prop_access pattern. }
    '  is_class_method INTEGER' + ')',

    'CREATE INDEX IF NOT EXISTS idx_symbols_name ON symbols(name)', 'CREATE INDEX IF NOT EXISTS idx_symbols_qname ON symbols(qualified_name)',
    'CREATE INDEX IF NOT EXISTS idx_symbols_file ON symbols(file_id)', 'CREATE INDEX IF NOT EXISTS idx_symbols_parent ON symbols(parent_id)',

    // NOCASE companions to the two name indexes above. They serve the
    // case-insensitive RETRY that FindSymbolsByExactName /
    // FindSymbolsByQualifiedName fire when a byte-exact lookup found nothing
    // (Delphi identifiers are case-insensitive, so a wrong-case name must not
    // read as "no such symbol" -- see CaseSensitiveLookups).
    //
    // Both collations are kept, and the BINARY ones remain the hot path: SQLite
    // cannot serve a NOCASE comparison from a binary index, and it cannot serve
    // an exact one from a NOCASE index either. Measured cost of getting that
    // backwards, on library-Win64.sqlite (2.17M symbols, no NOCASE index): a
    // single `query --name` 0.63 s -> 2.77 s, and a proptree ancestor climb 2 s
    // -> 300 s+. That is why the retry, not the primary lookup, is the NOCASE
    // one.
    //
    // An EXISTING index gains these only when next opened WRITABLE, because
    // Migrate runs this list and read verbs never call it. That is now a
    // PERFORMANCE detail of the retry alone rather than of every lookup: until
    // then a retry costs one scan, and only in the case that previously returned
    // a wrong answer. Any `drag-lint index` adds them; --force-reparse is NOT
    // needed, since this is pure DDL and touches no extracted data.
    'CREATE INDEX IF NOT EXISTS idx_symbols_name_nocase  ON symbols(name COLLATE NOCASE)',
    'CREATE INDEX IF NOT EXISTS idx_symbols_qname_nocase ON symbols(qualified_name COLLATE NOCASE)',

    'CREATE TABLE IF NOT EXISTS refs (' + '  id          INTEGER PRIMARY KEY,' + '  symbol_id   INTEGER REFERENCES symbols(id) ON DELETE SET NULL,' +
    '  file_id     INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,' + '  kind        TEXT NOT NULL,' + '  name_text   TEXT NOT NULL,' + '  start_line  INTEGER NOT NULL,' +
    '  start_col   INTEGER NOT NULL,' + '  end_line    INTEGER NOT NULL,' + '  end_col     INTEGER NOT NULL,' +
    // v13 (v0.82): the innermost routine whose impl body [impl_start_line..
    // impl_end_line] contains this ref's start_line; NULL when the ref is not
    // inside any routine body. Attributed per-file in IndexFile. Migrate()
    // ALTERs it onto pre-v13 tables (additive; CREATE TABLE IF NOT EXISTS
    // never adds columns to an existing table).
    '  enclosing_symbol_id INTEGER REFERENCES symbols(id) ON DELETE SET NULL' + ')',

    // v0.42 perf: per-file re-index does DELETE FROM refs WHERE file_id, and
    // deleting a symbol fires the FK refs.symbol_id ON DELETE SET NULL. Without
    // these two indexes both operations scan the whole refs table, so per-file
    // indexing cost grew with the DB (0.04 -> 0.55 s/file fresh; ~3.2 s/file
    // re-index on a 1.2 GB DB). With them it's an index seek.
    'CREATE INDEX IF NOT EXISTS idx_refs_file ON refs(file_id)', 'CREATE INDEX IF NOT EXISTS idx_refs_symbol ON refs(symbol_id)',
    // v13 note: idx_refs_enclosing (on refs.enclosing_symbol_id) is created in
    // Migrate() after the ALTER that retrofits the column -- see the INVARIANT
    // comment above SCHEMA_DDL. Do not add it here.

    // v2: trigram inverted index for fast fuzzy lookup. Populated lazily on
    // first fuzzy query for any DB that's missing it (so v1 .sqlite files
    // upgrade transparently).
    'CREATE TABLE IF NOT EXISTS symbol_trigrams (' + '  trigram     TEXT NOT NULL,' + '  symbol_id   INTEGER NOT NULL REFERENCES symbols(id) ON DELETE CASCADE,' +
    '  PRIMARY KEY (trigram, symbol_id)' + ') WITHOUT ROWID',

    'CREATE INDEX IF NOT EXISTS idx_symbol_trigrams_trigram ' + '  ON symbol_trigrams(trigram)',

    // v0.42 perf: the PK (trigram, symbol_id) can't serve symbol_id-only
    // lookups, so the FK symbol_trigrams.symbol_id ON DELETE CASCADE scanned
    // the entire (multi-million row) trigram table for every symbol deleted
    // during a per-file re-index. Index symbol_id so the cascade is a seek.
    'CREATE INDEX IF NOT EXISTS idx_symbol_trigrams_symbol ' + '  ON symbol_trigrams(symbol_id)',

    // v3: compiler-log ingest. One row per finding extracted from a
    // dcc32/dcc64/msbuild log; cross-referenced to the files table when
    // the path matches an indexed file (otherwise file_id is NULL and the
    // raw path is preserved in raw_path).
    'CREATE TABLE IF NOT EXISTS compiler_findings (' + '  id          INTEGER PRIMARY KEY,' + '  file_id     INTEGER REFERENCES files(id) ON DELETE SET NULL,' +
    '  raw_path    TEXT NOT NULL,' + '  code        TEXT NOT NULL,' + '  severity    TEXT NOT NULL,' + '  line_no     INTEGER,' + '  col_no      INTEGER,' +
    '  message     TEXT NOT NULL,' + '  imported_at INTEGER NOT NULL' + ')',

    'CREATE INDEX IF NOT EXISTS idx_compiler_findings_code ' + '  ON compiler_findings(code)',

    // v4: symbol-level documentation comments (XMLDoc, PasDoc, oneline).
    // One row per documented symbol. Format-tagged so future passes can
    // target a style. raw_block preserves the original text for fallback.
    'CREATE TABLE IF NOT EXISTS symbol_docs (' + '  symbol_id        INTEGER PRIMARY KEY REFERENCES symbols(id) ON DELETE CASCADE,' + '  format           TEXT NOT NULL,' +
    '  raw_block        TEXT NOT NULL,' + '  summary          TEXT,' + '  remarks          TEXT,' + '  returns_text     TEXT,' + '  params_json      TEXT,' +
    '  exceptions_json  TEXT,' + '  example_text     TEXT,' + '  seealso_json     TEXT,' + '  since_text       TEXT,' + '  deprecated       INTEGER NOT NULL DEFAULT 0,' +
    '  start_line       INTEGER,' + '  end_line         INTEGER' + ')',

    'CREATE INDEX IF NOT EXISTS idx_symbol_docs_format ON symbol_docs(format)',

    'CREATE INDEX IF NOT EXISTS idx_symbol_docs_deprecated ' + '  ON symbol_docs(deprecated) WHERE deprecated = 1',

    // v0.40.4: unit_uses captures every entry in every uses clause across the
    // codebase. One row per (file, section, unit_name). Powers circular-
    // dependency detection, interface->implementation move-down suggestions,
    // and unused-unit elimination utilities in graphing + lint tools.
    'CREATE TABLE IF NOT EXISTS unit_uses (' + '  id              INTEGER PRIMARY KEY,' + '  file_id         INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,' +
    '  unit_name       TEXT NOT NULL,' +
    // Lowercased trailing segment for join-friendly lookups against files.
    // For "System.SysUtils" this is "sysutils" so we can match
    // files.path -> basename -> stem -> lowercase.
    '  unit_name_norm  TEXT NOT NULL,' + '  section         TEXT NOT NULL,' + // interface|implementation|program|package
    '  in_path         TEXT,' + // text from `in ''...''`; NULL if absent
    '  target_file_id  INTEGER REFERENCES files(id) ON DELETE SET NULL,' + '  start_line      INTEGER NOT NULL,' + '  start_col       INTEGER NOT NULL,' +
    '  end_line        INTEGER,' + '  end_col         INTEGER,' +
    // N-06: an entry inside a {$I} include -- absolute .inc path and the host
    // line of the directive; both NULL for the unit's own text. Also ALTERed onto
    // older tables by Migrate(), which owns idx_unit_uses_origin (never here).
    '  origin_path     TEXT,' + '  include_line    INTEGER' + ')',

    'CREATE INDEX IF NOT EXISTS idx_unit_uses_file ' + '  ON unit_uses(file_id)', 'CREATE INDEX IF NOT EXISTS idx_unit_uses_unit_norm ' + '  ON unit_uses(unit_name_norm)',
    'CREATE INDEX IF NOT EXISTS idx_unit_uses_section ' + '  ON unit_uses(section)', 'CREATE INDEX IF NOT EXISTS idx_unit_uses_target ' +
    '  ON unit_uses(target_file_id) WHERE target_file_id IS NOT NULL',

    // v0.40.5 Tier 2: live Firebird snapshot tables.
    // Each snapshot stamps `snapshot_at` so multiple snapshots can coexist
    // for drift detection (compare runs across days/weeks).
    'CREATE TABLE IF NOT EXISTS fb_relations (' + '  id                   INTEGER PRIMARY KEY,' + '  name                 TEXT NOT NULL,' +
    '  sql_table_symbol_id  INTEGER REFERENCES symbols(id) ON DELETE SET NULL,' + '  owner                TEXT,' + '  system_flag          INTEGER NOT NULL DEFAULT 0,' +
    '  description          TEXT,' + '  snapshot_at          INTEGER NOT NULL' + ')', 'CREATE INDEX IF NOT EXISTS idx_fb_relations_name ON fb_relations(name)',

    'CREATE TABLE IF NOT EXISTS fb_columns (' + '  id                   INTEGER PRIMARY KEY,' +
    '  relation_id          INTEGER NOT NULL REFERENCES fb_relations(id) ON DELETE CASCADE,' + '  name                 TEXT NOT NULL,' +
    '  position             INTEGER NOT NULL,' + '  field_source         TEXT,' + '  field_type           INTEGER,' + '  field_length         INTEGER,' +
    '  field_scale          INTEGER,' + '  field_precision      INTEGER,' + '  nullable             INTEGER NOT NULL DEFAULT 1,' + '  default_value        TEXT,' +
    '  sql_column_symbol_id INTEGER REFERENCES symbols(id) ON DELETE SET NULL,' + '  description          TEXT,' + '  snapshot_at          INTEGER NOT NULL' + ')',
    'CREATE INDEX IF NOT EXISTS idx_fb_columns_relation ON fb_columns(relation_id)', 'CREATE INDEX IF NOT EXISTS idx_fb_columns_name ON fb_columns(name)',

    'CREATE TABLE IF NOT EXISTS fb_field_info (' + '  id              INTEGER PRIMARY KEY,' + '  field_name      TEXT NOT NULL,' + '  table_name      TEXT,' +
    '  display_label   TEXT,' + '  display_format  TEXT,' + '  edit_format     TEXT,' + '  visible         INTEGER,' + '  read_only       INTEGER,' + '  triggered       INTEGER,' +
    '  display_width   INTEGER,' + '  fib_version     INTEGER,' + '  snapshot_at     INTEGER NOT NULL' + ')',
    'CREATE INDEX IF NOT EXISTS idx_fb_field_info_field ON fb_field_info(field_name)', 'CREATE INDEX IF NOT EXISTS idx_fb_field_info_table ON fb_field_info(table_name)',

    'CREATE TABLE IF NOT EXISTS fb_datasets (' + '  id                          INTEGER PRIMARY KEY,' + '  ds_id                       INTEGER,' +
    '  description                 TEXT,' + '  select_sql                  TEXT,' + '  update_sql                  TEXT,' + '  insert_sql                  TEXT,' +
    '  delete_sql                  TEXT,' + '  refresh_sql                 TEXT,' + '  name_generator              TEXT,' + '  key_field                   TEXT,' +
    '  update_table_name           TEXT,' + '  update_only_modified_fields INTEGER,' + '  conditions                  TEXT,' + '  fib_version                 INTEGER,' +
    '  snapshot_at                 INTEGER NOT NULL' + ')', 'CREATE INDEX IF NOT EXISTS idx_fb_datasets_ds_id ON fb_datasets(ds_id)',
    'CREATE INDEX IF NOT EXISTS idx_fb_datasets_table ON fb_datasets(update_table_name)',

    'CREATE TABLE IF NOT EXISTS fb_enum_values (' + '  id           INTEGER PRIMARY KEY,' + '  enum_name    TEXT NOT NULL,' + '  value_code   TEXT NOT NULL,' +
    '  value_label  TEXT,' + '  fib_version  INTEGER,' + '  snapshot_at  INTEGER NOT NULL' + ')', 'CREATE INDEX IF NOT EXISTS idx_fb_enum_name ON fb_enum_values(enum_name)',

    // v0.40.5 Tier 3: Delphi <-> SQL ORM bindings.
    // Cross-DB: delphi_db_index / sql_db_index track which --db each end
    // came from (matches the LSP store ordering). delphi_symbol_id and
    // sql_symbol_id are LOCAL to their respective DBs.
    'CREATE TABLE IF NOT EXISTS orm_links (' + '  id                INTEGER PRIMARY KEY,' + '  delphi_symbol_id  INTEGER NOT NULL,' +
    '  delphi_db_index   INTEGER NOT NULL DEFAULT 0,' + '  sql_symbol_id     INTEGER NOT NULL,' + '  sql_db_index      INTEGER NOT NULL DEFAULT 0,' +
    '  confidence        REAL NOT NULL DEFAULT 1.0,' + '  link_kind         TEXT NOT NULL,' + // class_to_table | iface_to_table | field_to_column
    '  evidence          TEXT,' + '  computed_at       INTEGER NOT NULL' + ')', 'CREATE INDEX IF NOT EXISTS idx_orm_links_delphi ON orm_links(delphi_symbol_id, delphi_db_index)',
    'CREATE INDEX IF NOT EXISTS idx_orm_links_sql    ON orm_links(sql_symbol_id, sql_db_index)', 'CREATE INDEX IF NOT EXISTS idx_orm_links_kind   ON orm_links(link_kind)',

    // v8 (2026-06-17): Spring4D DI bindings. One row per resolved
    // RegisterType<TImpl>.Implements<IIntf> registration. interface_name and
    // impl_name are stored verbatim, including nested generics. Per-file cascade
    // matches the symbols/refs reindex path.
    'CREATE TABLE IF NOT EXISTS di_bindings (' + '  id             INTEGER PRIMARY KEY,' + '  file_id        INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,' +
    '  interface_name TEXT NOT NULL,' + '  impl_name      TEXT NOT NULL,' + '  lifetime       TEXT NOT NULL,' + '  start_line     INTEGER NOT NULL,' +
    '  start_col      INTEGER NOT NULL,' + '  end_line       INTEGER NOT NULL,' + '  end_col        INTEGER NOT NULL' + ')',
    'CREATE INDEX IF NOT EXISTS idx_di_interface ON di_bindings(interface_name)', 'CREATE INDEX IF NOT EXISTS idx_di_impl      ON di_bindings(impl_name)',

    // v14 (D5): resolved call-site edges. One row per ref that was resolved
    // to a concrete call target; ref_id is the PK so a ref resolves to at
    // most one edge. receiver_type_symbol_id is the (optional) statically
    // known type of the call receiver, used to disambiguate overloads/
    // virtual dispatch in later D5 tasks. Base SQLite only (no FTS5), so it
    // is placed before the FTS5 block -- keep SCHEMA_DDL_FTS5_FIRST in sync.
    'CREATE TABLE IF NOT EXISTS call_edges (' +
    '  ref_id                  INTEGER NOT NULL PRIMARY KEY REFERENCES refs(id) ON DELETE CASCADE,' +
    '  target_symbol_id        INTEGER NOT NULL REFERENCES symbols(id) ON DELETE CASCADE,' +
    '  confidence              TEXT    NOT NULL,' +
    '  receiver_type_symbol_id INTEGER REFERENCES symbols(id) ON DELETE SET NULL' +
    ')',
    'CREATE INDEX IF NOT EXISTS idx_call_edges_target ON call_edges(target_symbol_id)',
    'CREATE INDEX IF NOT EXISTS idx_call_edges_ref    ON call_edges(ref_id)',

    // v15: first-class helper-target edges. One row per record/class helper
    // declaration linked to its target type (e.g. 'record helper for TColor').
    // Captured at parse time from the declHelper node (the target type in the
    // typeref after the 'for' keyword; helper-marked symbols carry is_helper=1
    // and the target text as the last entry of heritage, behind parent helpers), resolved and linked at index time
    // (like type_ancestors).
    'CREATE TABLE IF NOT EXISTS type_helpers (' +
      '  helper_symbol_id INTEGER NOT NULL REFERENCES symbols(id) ON DELETE CASCADE,' +
      '  target_name      TEXT NOT NULL,' +
      '  target_symbol_id INTEGER REFERENCES symbols(id) ON DELETE SET NULL,' +
      '  target_file_id   INTEGER,' +
      '  helper_kind      TEXT NOT NULL)',
    'CREATE INDEX IF NOT EXISTS idx_type_helpers_helper ON type_helpers(helper_symbol_id)',
    'CREATE INDEX IF NOT EXISTS idx_type_helpers_target ON type_helpers(target_name)'

    // v10: string-content index (text search) --------------------------------
    , 'CREATE TABLE IF NOT EXISTS string_literals (' + '  id         INTEGER PRIMARY KEY,' +
    '  file_id    INTEGER NOT NULL REFERENCES files(id)  ON DELETE CASCADE,' +
    '  symbol_id  INTEGER          REFERENCES symbols(id) ON DELETE SET NULL,' +
    '  source     TEXT NOT NULL,' + '  kind       TEXT NOT NULL,' + '  owner_name TEXT,' +
    '  text       TEXT NOT NULL,' + '  start_line INTEGER NOT NULL,' + '  start_col INTEGER NOT NULL,' +
    '  end_line   INTEGER NOT NULL,' + '  end_col   INTEGER NOT NULL' + ')'
    , 'CREATE INDEX IF NOT EXISTS idx_string_literals_file   ON string_literals(file_id)'
    , 'CREATE INDEX IF NOT EXISTS idx_string_literals_symbol ON string_literals(symbol_id)'
    , 'CREATE INDEX IF NOT EXISTS idx_string_literals_source ON string_literals(source)'

    // v18 (ADP2 T1): index-time ANALYSIS facts, one row per documented-worthy
    // symbol (read/write field sets, return ownership, cyclomatic complexity,
    // body size, DFM event wiring, SQL tables touched, covering tests). Base
    // SQLite only (no FTS5) -- placed HERE (before SCHEMA_DDL_FTS5_FIRST) so it
    // is created unconditionally on both FTS5 and non-FTS5 builds, same as
    // call_edges/type_helpers. References only symbols(id), a base PRIMARY KEY
    // column (not a Migrate()-retrofitted one), so it is safe at this position
    // -- see the INVARIANT comment atop this array. symbol_id is the PK: at
    // most one facts row per symbol; ON DELETE CASCADE drops it when the
    // symbol is removed (per-file reindex). No facts are computed by Task 1 --
    // every column stays NULL until a later Phase 2 analyzer writes it.
    , 'CREATE TABLE IF NOT EXISTS symbol_facts (' +
      '  symbol_id     INTEGER PRIMARY KEY REFERENCES symbols(id) ON DELETE CASCADE,' +
      '  reads_fields  TEXT,' +
      '  writes_fields TEXT,' +
      '  returns_owner TEXT,' +
      '  cyclomatic    INTEGER,' +
      '  body_loc      INTEGER,' +
      '  dfm_event     TEXT,' +
      '  sql_reads     TEXT,' +
      '  sql_writes    TEXT,' +
      '  covered_by    TEXT,' +
      // v19 (ADP3 T11-T14): four ADDITIVE analysis columns. The table stays
      // WIDE (a narrow key/value fact table was considered and rejected in the
      // Phase 3 design); the accepted consequence is that a future fact kind
      // repeats this migration + full-reindex cycle.
      '  mutates_params TEXT,' +
      '  ui_affinity    TEXT,' +
      '  touches        TEXT,' +
      '  wiring         TEXT)'

    , 'CREATE VIRTUAL TABLE IF NOT EXISTS string_fts USING fts5(' +
    '  text, content=''string_literals'', content_rowid=''id'', tokenize=''unicode61'')'
    , 'CREATE VIRTUAL TABLE IF NOT EXISTS string_fts_tri USING fts5(' +
    '  text, content=''string_literals'', content_rowid=''id'', tokenize=''trigram'')'
    , 'CREATE TRIGGER IF NOT EXISTS string_literals_ai AFTER INSERT ON string_literals BEGIN' +
    '  INSERT INTO string_fts(rowid, text) VALUES (new.id, new.text);' +
    '  INSERT INTO string_fts_tri(rowid, text) VALUES (new.id, new.text); END'
    , 'CREATE TRIGGER IF NOT EXISTS string_literals_ad AFTER DELETE ON string_literals BEGIN' +
    '  INSERT INTO string_fts(string_fts, rowid, text) VALUES (''delete'', old.id, old.text);' +
    '  INSERT INTO string_fts_tri(string_fts_tri, rowid, text) VALUES (''delete'', old.id, old.text); END'
    , 'CREATE TRIGGER IF NOT EXISTS string_literals_au AFTER UPDATE ON string_literals BEGIN' +
    '  INSERT INTO string_fts(string_fts, rowid, text) VALUES (''delete'', old.id, old.text);' +
    '  INSERT INTO string_fts_tri(string_fts_tri, rowid, text) VALUES (''delete'', old.id, old.text);' +
    '  INSERT INTO string_fts(rowid, text) VALUES (new.id, new.text);' +
    '  INSERT INTO string_fts_tri(rowid, text) VALUES (new.id, new.text); END');

  /// <summary>Index of the string_fts_tri CREATE VIRTUAL TABLE inside
  /// SCHEMA_DDL (B2). Migrate skips it when the sqlite3.dll has no trigram
  /// tokenizer (SQLite older than 3.34).</summary>
  SCHEMA_DDL_FTS5_TRI_TABLE = SCHEMA_DDL_FTS5_FIRST + 1;  // dl:ok unused-global@0713 -- names the second table of the pair, so the order of the list is written down

  /// <summary>The three string_literals sync triggers WITHOUT the string_fts_tri
  /// statements (B2), created instead of SCHEMA_DDL[FIRST+2..FIRST+4] when the
  /// trigram tokenizer is unavailable. Same names, so a later trigram-capable
  /// open replaces them.</summary>
  SCHEMA_DDL_NOTRI_TRIGGERS: array[0..2] of string = (
    'CREATE TRIGGER IF NOT EXISTS string_literals_ai AFTER INSERT ON string_literals BEGIN' +
    '  INSERT INTO string_fts(rowid, text) VALUES (new.id, new.text); END',
    'CREATE TRIGGER IF NOT EXISTS string_literals_ad AFTER DELETE ON string_literals BEGIN' +
    '  INSERT INTO string_fts(string_fts, rowid, text) VALUES (''delete'', old.id, old.text); END',
    'CREATE TRIGGER IF NOT EXISTS string_literals_au AFTER UPDATE ON string_literals BEGIN' +
    '  INSERT INTO string_fts(string_fts, rowid, text) VALUES (''delete'', old.id, old.text);' +
    '  INSERT INTO string_fts(rowid, text) VALUES (new.id, new.text); END');

  /// <summary>XERJ item 5 (concept search): the derived symbol_search table, its
  /// FTS5 mirror and the three sync triggers. Kept OUT of SCHEMA_DDL on purpose
  /// (Migrate loops SCHEMA_DDL_FTS5_FIRST..High only in the trigram branch):
  /// Migrate runs these through TryExec when FTS5 is available and otherwise
  /// drops the three triggers so a cascade from symbols never reaches a missing
  /// fts5 module. Derived data only: filled by the `search` index stage
  /// (ISymbolStore.BuildSymbolSearch), never by the extractor.</summary>
  SCHEMA_DDL_SYMBOL_SEARCH: array[0..4] of string = (
    'CREATE TABLE IF NOT EXISTS symbol_search (' +
    '  symbol_id INTEGER PRIMARY KEY REFERENCES symbols(id) ON DELETE CASCADE,' +
    '  tokens TEXT NOT NULL, summary TEXT, remarks TEXT)',
    'CREATE VIRTUAL TABLE IF NOT EXISTS symbol_search_fts USING fts5(' +
    '  tokens, summary, remarks, content=''symbol_search'', content_rowid=''symbol_id'',' +
    '  tokenize=''porter unicode61'')',
    'CREATE TRIGGER IF NOT EXISTS symbol_search_ai AFTER INSERT ON symbol_search BEGIN' +
    '  INSERT INTO symbol_search_fts(rowid, tokens, summary, remarks)' +
    '  VALUES (new.symbol_id, new.tokens, new.summary, new.remarks); END',
    'CREATE TRIGGER IF NOT EXISTS symbol_search_ad AFTER DELETE ON symbol_search BEGIN' +
    '  INSERT INTO symbol_search_fts(symbol_search_fts, rowid, tokens, summary, remarks)' +
    '  VALUES (''delete'', old.symbol_id, old.tokens, old.summary, old.remarks); END',
    'CREATE TRIGGER IF NOT EXISTS symbol_search_au AFTER UPDATE ON symbol_search BEGIN' +
    '  INSERT INTO symbol_search_fts(symbol_search_fts, rowid, tokens, summary, remarks)' +
    '  VALUES (''delete'', old.symbol_id, old.tokens, old.summary, old.remarks);' +
    '  INSERT INTO symbol_search_fts(rowid, tokens, summary, remarks)' +
    '  VALUES (new.symbol_id, new.tokens, new.summary, new.remarks); END');

  /// <summary>symbols.kind values concept search indexes, as the body of a SQL
  /// IN (...) list. Excluded on purpose (noise): param, local_var, enum_value,
  /// initialization, finalization.</summary>
  CONCEPT_SEARCH_KINDS =
    '''unit'',''class'',''interface'',''record'',''type'',''enum'',''method'',''function'',' +
    '''procedure'',''constructor'',''destructor'',''property'',''field'',''const'',''var'',' +
    '''component'',''form''';


  /// <summary>1.56 lane EXT-S (S1): every table and index the ONE 1.56 extractor bump adds, plain
  /// SQLite (no FTS5). Run by TSQLiteSymbolStore.Migrate through its additive TryExec on every
  /// writable open; ADDITIVE and probed by the readers (ISymbolStore.HasV156Facts, HasIndirectEdges,
  /// HasConceptTables), so SCHEMA_READ_MIN does not move.</summary>
  /// <remarks>
  /// Kept OUT of SCHEMA_DDL (SCHEMA_DDL_FTS5_FIRST does not move). Column semantics: the row
  /// records of DRagLint.Core.Model (TSymbolExtraRow, TDsFieldAccessRow, TLoopFactRow,
  /// TCallLiteralArgRow, TIndirectEdgeRow); ds_field_accesses and loop_facts are column for column
  /// the DDL of docs\superpowers\specs\2026-11-27-derived-field-lineage-design.md section 4.3;
  /// repo_copy and concept_* are column for column section 2.2 of the three-place-search /
  /// caption-concepts design (names frozen there), plus two indexes on the symbol-id columns of
  /// concept_links (the v0.85 PERF rule: every FK child column leads an index).
  /// Every column REFERENCING symbols(id) is classified in TSQLiteSymbolStore's
  /// SYMBOL_ID_COLUMN_CLASSES (guard tests\autotest\run_v153_symid_fk_classes.ps1).
  /// </remarks>
  SCHEMA_DDL_V156: array[0..23] of string = (
    { B1 / B2 / B8: per-symbol facts, sparse, replaced per file by PutExtFacts }
    'CREATE TABLE IF NOT EXISTS symbol_extras (' +
    '  symbol_id    INTEGER PRIMARY KEY REFERENCES symbols(id) ON DELETE CASCADE,' +
    '  file_id      INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,' +
    '  noreturn     INTEGER NOT NULL DEFAULT 0,' +
    '  variant_part INTEGER NOT NULL DEFAULT 0,' +
    '  variant_tag  INTEGER NOT NULL DEFAULT 0,' +
    '  param_mode   TEXT    NOT NULL DEFAULT '''',' +
    '  param_index  INTEGER NOT NULL DEFAULT -1)',
    'CREATE INDEX IF NOT EXISTS idx_symbol_extras_file ON symbol_extras(file_id)',
    { B14-1 }
    'CREATE TABLE IF NOT EXISTS ds_field_accesses (' +
    '  file_id        INTEGER NOT NULL REFERENCES files(id)   ON DELETE CASCADE,' +
    '  symbol_id      INTEGER NOT NULL REFERENCES symbols(id) ON DELETE CASCADE,' +
    '  ordinal        INTEGER NOT NULL,' +
    '  mode           TEXT    NOT NULL,' +
    '  line           INTEGER NOT NULL,' +
    '  col            INTEGER NOT NULL,' +
    '  shape          TEXT    NOT NULL,' +
    '  dataset_text   TEXT    NOT NULL,' +
    '  field_text     TEXT    NOT NULL,' +
    '  field_name     TEXT    NOT NULL,' +
    '  name_kind      TEXT    NOT NULL,' +
    '  name_text      TEXT    NOT NULL,' +
    '  accessor       TEXT    NOT NULL,' +
    '  root_kind      TEXT    NOT NULL,' +
    '  root_name      TEXT    NOT NULL,' +
    '  root_index     INTEGER NOT NULL,' +
    '  with_ctx       TEXT    NOT NULL,' +
    '  rhs_start_line INTEGER NOT NULL,' +
    '  rhs_start_col  INTEGER NOT NULL,' +
    '  rhs_end_line   INTEGER NOT NULL,' +
    '  rhs_end_col    INTEGER NOT NULL,' +
    '  stmt_line      INTEGER NOT NULL,' +
    '  stmt_col       INTEGER NOT NULL,' +
    '  PRIMARY KEY (file_id, ordinal))',
    'CREATE INDEX IF NOT EXISTS idx_ds_field_accesses_sym ON ds_field_accesses(symbol_id, mode)',
    'CREATE INDEX IF NOT EXISTS idx_ds_field_accesses_pos ON ds_field_accesses(file_id, line, col)',
    { B14-5 }
    'CREATE TABLE IF NOT EXISTS loop_facts (' +
    '  file_id         INTEGER NOT NULL REFERENCES files(id)   ON DELETE CASCADE,' +
    '  symbol_id       INTEGER NOT NULL REFERENCES symbols(id) ON DELETE CASCADE,' +
    '  ordinal         INTEGER NOT NULL,' +
    '  parent          INTEGER NOT NULL,' +
    '  kind            TEXT    NOT NULL,' +
    '  start_line      INTEGER NOT NULL,' +
    '  start_col       INTEGER NOT NULL,' +
    '  end_line        INTEGER NOT NULL,' +
    '  end_col         INTEGER NOT NULL,' +
    '  cond_start_line INTEGER NOT NULL,' +
    '  cond_start_col  INTEGER NOT NULL,' +
    '  cond_end_line   INTEGER NOT NULL,' +
    '  cond_end_col    INTEGER NOT NULL,' +
    '  PRIMARY KEY (file_id, ordinal))',
    'CREATE INDEX IF NOT EXISTS idx_loop_facts_sym ON loop_facts(symbol_id)',
    { SPEC-SEARCH C-1: the literal-argument fact }
    'CREATE TABLE IF NOT EXISTS call_literal_args (' +
    '  file_id       INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,' +
    '  ordinal       INTEGER NOT NULL,' +
    '  symbol_id     INTEGER REFERENCES symbols(id) ON DELETE CASCADE,' +
    '  call_line     INTEGER NOT NULL,' +
    '  call_col      INTEGER NOT NULL,' +
    '  callee_name   TEXT    NOT NULL,' +
    '  receiver_text TEXT    NOT NULL DEFAULT '''',' +
    '  arg_index     INTEGER NOT NULL,' +
    '  arg_count     INTEGER NOT NULL,' +
    '  lit_line      INTEGER NOT NULL,' +
    '  lit_col       INTEGER NOT NULL,' +
    '  lit_kind      TEXT    NOT NULL,' +
    '  value         TEXT    NOT NULL,' +
    '  PRIMARY KEY (file_id, ordinal))',
    'CREATE INDEX IF NOT EXISTS idx_call_literal_args_call ON call_literal_args(file_id, call_line, call_col)',
    'CREATE INDEX IF NOT EXISTS idx_call_literal_args_sym  ON call_literal_args(symbol_id)',
    'CREATE INDEX IF NOT EXISTS idx_call_literal_args_name ON call_literal_args(callee_name COLLATE NOCASE, value COLLATE NOCASE)',
    { B5: indirect-call edges, DERIVED, replaced whole by ReplaceIndirectEdges }
    'CREATE TABLE IF NOT EXISTS indirect_edges (' +
    '  id               INTEGER PRIMARY KEY,' +
    '  ref_id           INTEGER REFERENCES refs(id)    ON DELETE CASCADE,' +
    '  caller_symbol_id INTEGER REFERENCES symbols(id) ON DELETE CASCADE,' +
    '  target_symbol_id INTEGER NOT NULL REFERENCES symbols(id) ON DELETE CASCADE,' +
    '  kind             TEXT    NOT NULL,' +
    '  via_text         TEXT    NOT NULL DEFAULT '''',' +
    '  bind_file_id     INTEGER NOT NULL DEFAULT 0,' +
    '  bind_line        INTEGER NOT NULL DEFAULT 0,' +
    '  bind_col         INTEGER NOT NULL DEFAULT 0,' +
    '  confidence       TEXT    NOT NULL)',
    'CREATE INDEX IF NOT EXISTS idx_indirect_edges_ref    ON indirect_edges(ref_id)',
    'CREATE INDEX IF NOT EXISTS idx_indirect_edges_caller ON indirect_edges(caller_symbol_id)',
    'CREATE INDEX IF NOT EXISTS idx_indirect_edges_target ON indirect_edges(target_symbol_id)',
    { CONCEPT (three-place search / caption concepts, design section 2.2) }
    'CREATE TABLE IF NOT EXISTS repo_copy (' +
    '  id                  INTEGER PRIMARY KEY CHECK (id = 1),' +
    '  state               TEXT    NOT NULL,' +
    '  repo_path           TEXT    NOT NULL DEFAULT '''',' +
    '  repo_sha256         TEXT    NOT NULL DEFAULT '''',' +
    '  repo_size           INTEGER NOT NULL DEFAULT 0,' +
    '  repo_mtime_unix     INTEGER NOT NULL DEFAULT 0,' +
    '  repo_schema_version INTEGER NOT NULL DEFAULT 0,' +
    '  copied_at_unix      INTEGER NOT NULL DEFAULT 0,' +
    '  checked_at_unix     INTEGER NOT NULL DEFAULT 0,' +
    '  copy_format         INTEGER NOT NULL DEFAULT 0,' +
    '  derived_format      INTEGER NOT NULL DEFAULT 0,' +
    '  derived_at_unix     INTEGER NOT NULL DEFAULT 0,' +
    '  last_error          TEXT    NOT NULL DEFAULT '''')',
    'CREATE TABLE IF NOT EXISTS concept_fields (' +
    '  id            INTEGER PRIMARY KEY,' +
    '  table_name    TEXT    NOT NULL COLLATE NOCASE,' +
    '  field_name    TEXT    NOT NULL COLLATE NOCASE,' +
    '  caption       TEXT    NOT NULL DEFAULT '''',' +
    '  type_text     TEXT    NOT NULL DEFAULT '''',' +
    '  field_kind    INTEGER,' +
    '  is_calculated INTEGER NOT NULL DEFAULT 0,' +
    '  is_lookup     INTEGER NOT NULL DEFAULT 0,' +
    '  visible       INTEGER NOT NULL DEFAULT 1,' +
    '  UNIQUE (table_name, field_name))',
    'CREATE TABLE IF NOT EXISTS concept_texts (' +
    '  id          INTEGER PRIMARY KEY,' +
    '  place       TEXT    NOT NULL,' +
    '  text_kind   TEXT    NOT NULL,' +
    '  table_name  TEXT    NOT NULL DEFAULT '''' COLLATE NOCASE,' +
    '  field_name  TEXT    NOT NULL DEFAULT '''' COLLATE NOCASE,' +
    '  text        TEXT    NOT NULL,' +
    '  uses        INTEGER NOT NULL DEFAULT 1,' +
    '  UNIQUE (place, text_kind, table_name, field_name, text))',
    'CREATE INDEX IF NOT EXISTS idx_concept_texts_field ON concept_texts(table_name, field_name)',
    'CREATE TABLE IF NOT EXISTS concept_links (' +
    '  id                  INTEGER PRIMARY KEY,' +
    '  link_kind           TEXT    NOT NULL,' +
    '  confidence          TEXT    NOT NULL,' +
    '  table_name          TEXT    NOT NULL DEFAULT '''' COLLATE NOCASE,' +
    '  field_name          TEXT    NOT NULL COLLATE NOCASE,' +
    '  file_id             INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,' +
    '  line                INTEGER NOT NULL,' +
    '  col                 INTEGER NOT NULL,' +
    '  form_name           TEXT    NOT NULL DEFAULT '''',' +
    '  form_class          TEXT    NOT NULL DEFAULT '''',' +
    '  component_name      TEXT    NOT NULL DEFAULT '''',' +
    '  dataset_name        TEXT    NOT NULL DEFAULT '''',' +
    '  symbol_id           INTEGER REFERENCES symbols(id) ON DELETE SET NULL,' +
    '  enclosing_symbol_id INTEGER REFERENCES symbols(id) ON DELETE SET NULL,' +
    '  via                 TEXT    NOT NULL DEFAULT '''',' +
    '  caption             TEXT    NOT NULL DEFAULT '''')',
    'CREATE INDEX IF NOT EXISTS idx_concept_links_field  ON concept_links(field_name, table_name)',
    'CREATE INDEX IF NOT EXISTS idx_concept_links_file   ON concept_links(file_id)',
    'CREATE INDEX IF NOT EXISTS idx_concept_links_symbol ON concept_links(symbol_id)',
    'CREATE INDEX IF NOT EXISTS idx_concept_links_encl   ON concept_links(enclosing_symbol_id)');

  /// <summary>1.56 lane EXT-S: the columns the bump adds to EXISTING tables; each statement is an
  /// `ALTER TABLE .. ADD COLUMN` Migrate runs through TryExec (a duplicate column is tolerated).</summary>
  /// <remarks>data_flows.val_class (B3, TDataFlowRow.ValClass) and symbol_facts.must_writes (B5,
  /// TSymbolFacts.MustWrites). Never referenced from SCHEMA_DDL (its INVARIANT); readers probe
  /// (a read-only open of an older index has neither column and reads '').</remarks>
  SCHEMA_DDL_V156_ALTER: array[0..1] of string = (
    'ALTER TABLE data_flows ADD COLUMN val_class TEXT NOT NULL DEFAULT ''''',
    'ALTER TABLE symbol_facts ADD COLUMN must_writes TEXT');
  /// <summary>2.6: the column symbol_facts.index_facts (TSymbolFacts.IndexFacts).</summary>
  /// <remarks>NULL = nothing proven, or an index of an older engine. ADDITIVE: run by Migrate through TryExec, never
  /// referenced from SCHEMA_DDL (its INVARIANT); readers probe for it.</remarks>
  SCHEMA_DDL_V260_INDEX_FACTS = 'ALTER TABLE symbol_facts ADD COLUMN index_facts TEXT';
  /// <summary>Index into SCHEMA_DDL_V156_ALTER: data_flows.val_class.</summary>
  V156_ALTER_VAL_CLASS   = 0;
  /// <summary>Index into SCHEMA_DDL_V156_ALTER: symbol_facts.must_writes.</summary>
  V156_ALTER_MUST_WRITES = 1;

  /// <summary>1.56 lane EXT-S2: the index a ref-to-ref join on one source line needs
  /// (`a.file_id = b.file_id AND a.start_line = b.start_line`, the by-position joins of data_flows,
  /// call_literal_args and the lock-site queries). Built by TSQLiteSymbolStore.SetIndexerFingerprint,
  /// that is by an index run: at once on a new DB, once by the first index run on an existing one;
  /// a writable open by any other verb (Migrate) does not build it (FIXR-B, REV-1 #13).</summary>
  /// <remarks>ADDITIVE: no reader depends on it (an index built by an older engine answers the same
  /// rows, slower). Measured by lane THR-S on the drag-lint index (795k refs): 78 s to 2.8 s for the
  /// argument lookup. idx_refs_file (file_id alone) stays: SCHEMA_DDL is frozen.</remarks>
  SCHEMA_DDL_V156_REFS_LINE_INDEX = 'CREATE INDEX IF NOT EXISTS idx_refs_file_line ON refs(file_id, start_line)';

  /// <summary>1.56 CONCEPT: the FTS5 mirror of concept_texts (external content, NO triggers: the
  /// writer refills it with `INSERT INTO concept_texts_fts(concept_texts_fts) VALUES('rebuild')`).
  /// Run by Migrate only when FTS5 is available; a reader probes for the table.</summary>
  SCHEMA_DDL_V156_FTS5 =
    'CREATE VIRTUAL TABLE IF NOT EXISTS concept_texts_fts USING fts5(' +
    '  text, content=''concept_texts'', content_rowid=''id'',' +
    '  tokenize=''unicode61 remove_diacritics 2'')';

  /// <summary>The per-file 1.56 fact tables ISymbolStore.PutExtFacts replaces (HasV156Facts probes
  /// for all of them).</summary>
  V156_FILE_FACT_TABLES: array[0..3] of string = ('symbol_extras', 'ds_field_accesses', 'loop_facts', 'call_literal_args');

  /// <summary>The CONCEPT tables ISymbolStore.HasConceptTables probes for (the FTS5 mirror is
  /// probed apart: it is absent on a SQLite build without FTS5).</summary>
  V156_CONCEPT_TABLES: array[0..3] of string = ('repo_copy', 'concept_fields', 'concept_texts', 'concept_links');

  /// <summary>1.63 EXT163-EMIT (contract C1, CONTRACTS-163 sections 0.3 / 2): the per-file fact
  /// tables of the 1.63 extractor bump -- string_exprs (X6-2), member_string_writes (X6-3) and
  /// call_arg_counts (X6-5). Run by TSQLiteSymbolStore.Migrate through its additive TryExec on
  /// every writable open; ADDITIVE and probed, so SCHEMA_VERSION / SCHEMA_READ_MIN do not move.</summary>
  /// <remarks>
  /// Written only by ISymbolStore.PutExtFacts (one file transaction, upsert on the row key, stale
  /// rows deleted). Column semantics: TStringExprPartRow, TMemberStringWriteRow, TCallArgCountRow
  /// in DRagLint.Core.Model. symbol_id (enclosing routine) is nullable like
  /// call_literal_args.symbol_id, classified 'E' in SYMBOL_ID_COLUMN_CLASSES and leads an index
  /// (the v0.85 FK rule). Readers join refs on (file_id, start_line, start_col).
  /// </remarks>
  SCHEMA_DDL_V163: array[0..7] of string = (
    { X6-2: one row per PART of a string concatenation / Format call }
    'CREATE TABLE IF NOT EXISTS string_exprs (' +
    '  file_id       INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,' +
    '  ordinal       INTEGER NOT NULL,' +
    '  part_index    INTEGER NOT NULL,' +
    '  symbol_id     INTEGER REFERENCES symbols(id) ON DELETE CASCADE,' +
    '  line          INTEGER NOT NULL,' +
    '  col           INTEGER NOT NULL,' +
    '  shape         TEXT    NOT NULL,' +
    '  part_line     INTEGER NOT NULL,' +
    '  part_col      INTEGER NOT NULL,' +
    '  part_kind     TEXT    NOT NULL,' +
    '  part_text     TEXT    NOT NULL,' +
    '  param_index   INTEGER NOT NULL DEFAULT -1,' +
    '  fmt_arg_index INTEGER NOT NULL DEFAULT -1,' +
    '  PRIMARY KEY (file_id, ordinal, part_index))',
    'CREATE INDEX IF NOT EXISTS idx_string_exprs_pos ON string_exprs(file_id, line, col)',
    'CREATE INDEX IF NOT EXISTS idx_string_exprs_sym ON string_exprs(symbol_id)',
    { X6-3: a folded string value assigned to a member }
    'CREATE TABLE IF NOT EXISTS member_string_writes (' +
    '  file_id       INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,' +
    '  ordinal       INTEGER NOT NULL,' +
    '  symbol_id     INTEGER REFERENCES symbols(id) ON DELETE CASCADE,' +
    '  line          INTEGER NOT NULL,' +
    '  col           INTEGER NOT NULL,' +
    '  target_text   TEXT    NOT NULL,' +
    '  name_text     TEXT    NOT NULL,' +
    '  receiver_text TEXT    NOT NULL DEFAULT '''',' +
    '  value         TEXT    NOT NULL DEFAULT '''',' +
    '  complete      INTEGER NOT NULL DEFAULT 0,' +
    '  expr_ordinal  INTEGER NOT NULL DEFAULT -1,' +
    '  PRIMARY KEY (file_id, ordinal))',
    'CREATE INDEX IF NOT EXISTS idx_member_string_writes_pos  ON member_string_writes(file_id, line, col)',
    'CREATE INDEX IF NOT EXISTS idx_member_string_writes_name ON member_string_writes(name_text COLLATE NOCASE)',
    'CREATE INDEX IF NOT EXISTS idx_member_string_writes_sym  ON member_string_writes(symbol_id)',
    { X6-5: the argument count of every call ref }
    'CREATE TABLE IF NOT EXISTS call_arg_counts (' +
    '  file_id    INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,' +
    '  call_line  INTEGER NOT NULL,' +
    '  call_col   INTEGER NOT NULL,' +
    '  arg_count  INTEGER NOT NULL,' +
    '  has_parens INTEGER NOT NULL,' +
    '  PRIMARY KEY (file_id, call_line, call_col))');

  /// <summary>1.63 EXT163-EMIT: the columns the bump adds to EXISTING tables (X6-1,
  /// contract 0.4): refs.access_mode, written by UpsertReference from TReference.AccessMode;
  /// FOLD-VREC (F8): symbol_extras.variant_path, written by PutExtFacts from
  /// TSymbolExtraRow.VariantPath.</summary>
  /// <remarks>NULL = not recorded (a pre-1.63 row, a ref that is no member access, a symbol in no
  /// variant branch). Run by Migrate through TryExec (a duplicate column is tolerated); never
  /// referenced from SCHEMA_DDL. Readers of variant_path probe for it (ColumnExists).</remarks>
  SCHEMA_DDL_V163_ALTER: array[0..1] of string = (
    'ALTER TABLE refs ADD COLUMN access_mode TEXT',
    'ALTER TABLE symbol_extras ADD COLUMN variant_path TEXT');

  /// <summary>The per-file 1.63 fact tables ISymbolStore.PutExtFacts replaces (the writer probes
  /// for all of them; a store without them writes none of their rows).</summary>
  V163_FILE_FACT_TABLES: array[0..2] of string = ('string_exprs', 'member_string_writes', 'call_arg_counts');

  /// <summary>2.10: the rows of ds_field_accesses the resolver took out, because the receiver is no dataset field. They are
  /// kept so that a later run can put a row back when an edit elsewhere takes the proof away.</summary>
  /// <remarks>Column for column ds_field_accesses. Written by the calls stage, emptied per file by PutExtFacts; no reader asks
  /// it. ADDITIVE: SCHEMA_READ_MIN does not move.</remarks>
  FIELD_REJECTS_TABLE = 'ds_field_rejects';
  /// <summary>The entry of SCHEMA_DDL_V156 that creates ds_field_accesses; FIELD_REJECTS_TABLE is made from the same text.</summary>
  V156_DDL_FIELD_ACCESSES = 2;

  /// <summary>2.8: value_uses -- what each name in a Delphi source is read for (TValueUseRow; use_kind = ordinal of TValueUse).</summary>
  /// <remarks>Run by Migrate through TryExec, written by ISymbolStore.PutExtFacts. ADDITIVE and probed (VALUE_USES_TABLE), so
  /// SCHEMA_READ_MIN does not move. Empty for a file of a shallow scan.</remarks>
  VALUE_USES_TABLE = 'value_uses';
  /// <summary>The statement that creates it.</summary>
  /// <remarks>The key is the position of the name, as refs has it; WITHOUT ROWID keeps it at one B-tree.</remarks>
  SCHEMA_DDL_VALUE_USES = 'CREATE TABLE IF NOT EXISTS value_uses (' +
    '  file_id   INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,' +
    '  line      INTEGER NOT NULL,' +
    '  col       INTEGER NOT NULL,' +
    '  use_kind  INTEGER NOT NULL,' +
    '  site_line INTEGER NOT NULL,' +
    '  site_col  INTEGER NOT NULL,' +
    '  PRIMARY KEY (file_id, line, col)) WITHOUT ROWID';

  /// <summary>1.68 EXT168-STORE (contract row GH24ADDR, GitHub #24): the column the 1.68 bump adds
  /// to an EXISTING table -- call_edges.edge_kind, written by ISymbolStore.UpsertCallEdge from
  /// TCallEdge.EdgeKind.</summary>
  /// <remarks>NULL = a call (every row an older engine wrote); CALL_EDGE_KIND_ADDRESS ('address')
  /// = the site takes the routine's address. Run by Migrate through TryExec (a duplicate column is
  /// tolerated), BEFORE PrepareStatements, whose call-edge insert names it; never referenced from
  /// SCHEMA_DDL (its INVARIANT). ADDITIVE: readers probe for it, so SCHEMA_READ_MIN does not move;
  /// SCHEMA_VERSION moves once, in the EXT168-PIN bump commit.</remarks>
  SCHEMA_DDL_V168_ALTER: array[0..0] of string = (
    'ALTER TABLE call_edges ADD COLUMN edge_kind TEXT');

  /// <summary>2.2 LSPS7P: the provenance column of call_edges -- NULL = bound by the DL resolve pass (every row it
  /// writes and every older row), RESOLVED_BY_LSP ('lsp') = bound from a DelphiLSP type fact.</summary>
  /// <remarks>LAZY and ADDITIVE: run only by the lsp-edges stage (DRagLint.Index.LspEdges) just before it writes the
  /// first lsp edge, so an index that never saw a typefacts sidecar keeps today's schema exactly. Never referenced
  /// from SCHEMA_DDL or Migrate; readers probe for it; SCHEMA_READ_MIN and SCHEMA_VERSION do not move.</remarks>
  SCHEMA_DDL_V220_LSP_ALTER = 'ALTER TABLE call_edges ADD COLUMN resolved_by TEXT';

  /// <summary>1.67 COND-EXT (SPEC-COND-INDEX 1.1-1.3): the conditional-define tables --
  /// file_conditionals (a host unit's conditional header), file_build (its active-code
  /// fingerprint) and project_copies (library units a PROJECT index holds with the project's
  /// defines). Run by TSQLiteSymbolStore.Migrate through its additive TryExec on every writable
  /// open; ADDITIVE and probed (HasCondFacts, HasProjectCopies), so SCHEMA_READ_MIN does not
  /// move; SCHEMA_VERSION moves once, in the bump commit.</summary>
  /// <remarks>
  /// file_conditionals.symbol is lowercased; roles ORs 1 tested, 2 defined, 4 undefined,
  /// 8 seen only via an include. file_build.profile_digest is the define digest the file was
  /// indexed with ('' = built-ins), active_fp 16 lowercase hex. Both are written by
  /// ISymbolStore.PutCondFacts (file tx). project_copies is written by PutProjectCopies (the
  /// project-copy stage), never by the indexer. Every child row cascades with its files row.
  /// </remarks>
  SCHEMA_DDL_V167: array[0..3] of string = (
    'CREATE TABLE IF NOT EXISTS file_conditionals (' +
    '  file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,' +
    '  symbol  TEXT    NOT NULL,' +
    '  roles   INTEGER NOT NULL,' +
    '  PRIMARY KEY (file_id, symbol)) WITHOUT ROWID',
    'CREATE INDEX IF NOT EXISTS idx_file_conditionals_symbol ON file_conditionals(symbol)',
    'CREATE TABLE IF NOT EXISTS file_build (' +
    '  file_id        INTEGER PRIMARY KEY REFERENCES files(id) ON DELETE CASCADE,' +
    '  profile_digest TEXT NOT NULL,' +
    '  active_fp      TEXT NOT NULL)',
    'CREATE TABLE IF NOT EXISTS project_copies (' +
    '  file_id        INTEGER PRIMARY KEY REFERENCES files(id) ON DELETE CASCADE,' +
    '  library_db     TEXT    NOT NULL,' +
    '  library_fp     TEXT    NOT NULL,' +
    '  symbols        TEXT    NOT NULL,' +
    '  copied_at_unix INTEGER NOT NULL)');

  /// <summary>1.67 COND-EXT: the per-file tables ISymbolStore.PutCondFacts replaces (HasCondFacts
  /// probes for both).</summary>
  V167_COND_FACT_TABLES: array[0..1] of string = ('file_conditionals', 'file_build');

  /// <summary>1.69 EXT169-STORE (contract row ALIAS, G-57): the alias fact tables -- alias_slots,
  /// alias_events, alias_summaries (column semantics: TAliasSlotRow, TAliasEventRow,
  /// TAliasSummaryRow in DRagLint.Core.Model; shape: EXT169-PREP ALIAS-DESIGN section 3). Run by
  /// TSQLiteSymbolStore.Migrate through its additive TryExec on every writable open; ADDITIVE and
  /// probed (HasV169AliasTables), so SCHEMA_READ_MIN does not move; SCHEMA_VERSION moves once, in the
  /// EXT169-PIN bump commit.</summary>
  /// <remarks>
  /// Written only by ISymbolStore.PutExtFacts (file transaction, upsert on (file_id, ordinal), the
  /// file's rows past the new count deleted) -- the section-3 shape plus file_id + ordinal on every
  /// table, because a claimed symbol id (GH18 reuse) fires no cascade, so a per-file writer must own
  /// the rows. alias_summaries.ordinal is NULL on the depth &gt; 0 rows of the alias-summaries resolve
  /// stage (lane design D4): the per-file trim never touches them and the UNIQUE key lets them repeat.
  /// slot_sym / via_symbol_id are nullable FKs (ON DELETE SET NULL). Every FK child column leads an
  /// index (the v0.85 PERF rule); symbol-id columns are classified in SYMBOL_ID_COLUMN_CLASSES.
  /// </remarks>
  SCHEMA_DDL_V169_ALIAS: array[0..8] of string = (
    'CREATE TABLE IF NOT EXISTS alias_slots (' +
    '  file_id    INTEGER NOT NULL REFERENCES files(id)   ON DELETE CASCADE,' +
    '  ordinal    INTEGER NOT NULL,' +
    '  symbol_id  INTEGER NOT NULL REFERENCES symbols(id) ON DELETE CASCADE,' +
    '  set_no     INTEGER NOT NULL,' +
    '  slot_kind  TEXT    NOT NULL,' +
    '  slot_name  TEXT,' +
    '  slot_index INTEGER NOT NULL,' +
    '  slot_sym   INTEGER REFERENCES symbols(id) ON DELETE SET NULL,' +
    '  ref_kind   TEXT    NOT NULL,' +
    '  type_text  TEXT,' +
    '  line       INTEGER NOT NULL,' +
    '  col        INTEGER NOT NULL,' +
    '  PRIMARY KEY (file_id, ordinal))',
    'CREATE INDEX IF NOT EXISTS idx_alias_slots_sym  ON alias_slots(symbol_id, set_no)',
    'CREATE INDEX IF NOT EXISTS idx_alias_slots_ssym ON alias_slots(slot_sym) WHERE slot_sym IS NOT NULL',
    'CREATE TABLE IF NOT EXISTS alias_events (' +
    '  file_id    INTEGER NOT NULL REFERENCES files(id)   ON DELETE CASCADE,' +
    '  ordinal    INTEGER NOT NULL,' +
    '  symbol_id  INTEGER NOT NULL REFERENCES symbols(id) ON DELETE CASCADE,' +
    '  set_no     INTEGER NOT NULL,' +
    '  ev_kind    TEXT    NOT NULL,' +
    '  via_kind   TEXT    NOT NULL,' +
    '  line       INTEGER NOT NULL,' +
    '  col        INTEGER NOT NULL,' +
    '  callee     TEXT,' +
    '  arg_index  INTEGER NOT NULL,' +
    '  cond       INTEGER NOT NULL,' +
    '  PRIMARY KEY (file_id, ordinal))',
    'CREATE INDEX IF NOT EXISTS idx_alias_events_sym ON alias_events(symbol_id, set_no)',
    'CREATE INDEX IF NOT EXISTS idx_alias_events_pos ON alias_events(file_id, line, col)',
    'CREATE TABLE IF NOT EXISTS alias_summaries (' +
    '  file_id       INTEGER NOT NULL REFERENCES files(id)   ON DELETE CASCADE,' +
    '  ordinal       INTEGER,' +
    '  symbol_id     INTEGER NOT NULL REFERENCES symbols(id) ON DELETE CASCADE,' +
    '  slot_kind     TEXT    NOT NULL,' +
    '  slot_index    INTEGER NOT NULL,' +
    '  effect        TEXT    NOT NULL,' +
    '  target        TEXT,' +
    '  depth         INTEGER NOT NULL,' +
    '  cond          INTEGER NOT NULL,' +
    '  via_symbol_id INTEGER REFERENCES symbols(id) ON DELETE SET NULL,' +
    '  UNIQUE (file_id, ordinal))',
    'CREATE INDEX IF NOT EXISTS idx_alias_sum_sym  ON alias_summaries(symbol_id, slot_kind, slot_index)',
    'CREATE INDEX IF NOT EXISTS idx_alias_sum_via  ON alias_summaries(via_symbol_id) WHERE via_symbol_id IS NOT NULL');

  /// <summary>1.69 EXT169-STORE (contract row DFMOBJ-FIELD): dfm_objects.pas_symbol_id -- the .pas
  /// symbol a .dfm object stands for: the root object -> its form class, a child -> the published
  /// field of the same name on the root class or one of its ancestors; NULL when there is none (a
  /// stale .dfm object, a form class not in this index).</summary>
  /// <remarks>Run by Migrate through TryExec (a duplicate column is tolerated); never referenced
  /// from SCHEMA_DDL. Derived, cross-file: written by TSQLiteSymbolStore.LinkDfmObjects at the end of
  /// ResolveDispatch (after the ancestry pass), every run, whole table. ADDITIVE: readers probe
  /// (HasDfmPasSymbol); SCHEMA_VERSION moves once, in the EXT169-PIN bump commit.
  /// 1.69 EXT169-PIN (INC-QNAME readers): symbols.impl_file_id -- the files.id the impl_start_line /
  /// impl_end_line count in when it is NOT the row's own file (a body in an implementation include paired
  /// with its interface declaration, TSQLiteSymbolStore.PairIncludeImplHalf); NULL = the row's own file.
  /// Every reader that slices a body takes the file from TSymbol.ImplFileId first.</remarks>
  SCHEMA_DDL_V169_ALTER: array[0..4] of string = (
    'ALTER TABLE dfm_objects ADD COLUMN pas_symbol_id INTEGER REFERENCES symbols(id) ON DELETE SET NULL',
    'CREATE INDEX IF NOT EXISTS idx_dfm_objects_pas ON dfm_objects(pas_symbol_id) WHERE pas_symbol_id IS NOT NULL',
    'ALTER TABLE symbols ADD COLUMN impl_file_id INTEGER REFERENCES files(id) ON DELETE SET NULL',
    'CREATE INDEX IF NOT EXISTS idx_symbols_impl_file ON symbols(impl_file_id) WHERE impl_file_id IS NOT NULL',
    { REV-EXT: a deleted include takes its pairing along -- no impl lines left counting in a file that is gone }
    'CREATE TRIGGER IF NOT EXISTS symbols_impl_unpair BEFORE DELETE ON files BEGIN ' +
    '  UPDATE symbols SET impl_start_line = 0, impl_end_line = 0, impl_file_id = NULL WHERE impl_file_id = OLD.id; END');

  /// <summary>1.69 EXT169-STORE2 (contract row FWREC-3): files.form_file_id -- the files.id of the
  /// form file a .pas unit pairs with (same directory and base name: the .dfm first, else the .fmx);
  /// NULL for a unit without one and for every other file. A binary form file is paired too (it has
  /// a files row, only no objects). FWREC-2: files.framework TEXT -- 'VCL' / 'FMX' / NULL (no
  /// signal), the rule in TSQLiteSymbolStore.LinkFormFiles.</summary>
  /// <remarks>Run by Migrate through TryExec (a duplicate column is tolerated). Derived, cross-file:
  /// written by TSQLiteSymbolStore.LinkFormFiles at the end of ResolveDispatch, every run, whole
  /// table (a form file indexed after its unit is paired the same run). ADDITIVE: readers probe
  /// (HasFormFileId, HasFileFramework); SCHEMA_VERSION moves once, in the EXT169-PIN bump commit.</remarks>
  SCHEMA_DDL_V169_FORM: array[0..2] of string = (
    'ALTER TABLE files ADD COLUMN form_file_id INTEGER REFERENCES files(id) ON DELETE SET NULL',
    'CREATE INDEX IF NOT EXISTS idx_files_form ON files(form_file_id) WHERE form_file_id IS NOT NULL',
    'ALTER TABLE files ADD COLUMN framework TEXT');

  /// <summary>1.69 EXT169-STORE2 (contract row COND-SEL-INACT): file_includes_inactive -- the
  /// includes a host unit's preprocess only SCANNED for their directives (named in an inactive
  /// branch or past the include depth cap, and every include those name; TPPReport.ScannedIncludes)
  /// and never entered: one row per resolved path, in first-seen order. An include also entered
  /// actively is not repeated here (file_includes has it).</summary>
  /// <remarks>A SIBLING table, not a flag column on file_includes: about ten readers of file_includes
  /// (GetIncludeSites, GetIncludeHosts, GetIncVariantHosts, IncludeIsUsesFragment,
  /// GetIncludeTopLevelSymbols, the resolve-scope and touched-include queries, CondSelect.LoadGraph)
  /// mean "an include whose text the host compiles"; a flag would have to be filtered in each, and a
  /// missed one leaks a dead include into it. Readers that want EVERY input of the host's preprocess
  /// (RecordedIncludesChanged, CondSelect.LibraryIncludesOf) union the two. Written by
  /// ISymbolStore.PutInactiveIncludes (file tx; the host's rows are replaced every parse). Run by
  /// Migrate through TryExec; ADDITIVE and probed (HasInactiveIncludes); SCHEMA_VERSION moves once,
  /// in the EXT169-PIN bump commit.</remarks>
  SCHEMA_DDL_V169_INACT_INC: array[0..1] of string = (
    'CREATE TABLE IF NOT EXISTS file_includes_inactive (' +
    '  file_id  INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,' +
    '  ordinal  INTEGER NOT NULL,' +
    '  inc_path TEXT    NOT NULL,' +
    '  PRIMARY KEY (file_id, ordinal)) WITHOUT ROWID',
    'CREATE INDEX IF NOT EXISTS idx_file_includes_inactive_path ON file_includes_inactive(inc_path COLLATE NOCASE)');

  /// <summary>1.69 PP-INC: the conditional branches INSIDE include files, as each host unit's
  /// preprocess evaluated them. pp_inc_variants holds one row per (include path, distinct branch
  /// answer) -- sig is a digest of the branch rows; pp_inc_regions the branch rows of a variant
  /// (the pp_regions columns, lines counted in the include); pp_inc_hosts links a host file and its
  /// include entry (0-based ordinal of the {$I} among the host run's include directives) to the
  /// variant it produced.</summary>
  /// <remarks>Bounded on purpose (STORE measured ~336k rows for one pp_regions row set per host vs
  /// 80k pp_regions): only includes WITH conditionals produce rows, and hosts compiled under the same
  /// effective defines share one variant, so the cost is one link row per (host, entry) plus the
  /// distinct answers. Its own tables, not pp_regions rows: every pp_regions reader (lint
  /// InitSections, CyclePlan, SharedFacts, ProjectNotes) means "the branches of THIS file". Written by
  /// ISymbolStore.PutIncludeRegions (host file tx; the host's links are replaced every parse and a
  /// variant left without a host is deleted then); a host deleted through files keeps no links (ON
  /// DELETE CASCADE) -- its last variant then stays as an unlinked row no reader returns until the
  /// next write of that include. ADDITIVE and probed (HasIncludeRegions); SCHEMA_VERSION moves once,
  /// in the EXT169-PIN bump commit.</remarks>
  SCHEMA_DDL_V169_PP_INC: array[0..3] of string = (
    'CREATE TABLE IF NOT EXISTS pp_inc_variants (' +
    '  id       INTEGER PRIMARY KEY,' +
    '  inc_path TEXT    NOT NULL COLLATE NOCASE,' +
    '  sig      TEXT    NOT NULL,' +
    '  UNIQUE (inc_path, sig))',
    'CREATE TABLE IF NOT EXISTS pp_inc_regions (' +
    '  variant_id INTEGER NOT NULL REFERENCES pp_inc_variants(id) ON DELETE CASCADE,' +
    '  region     INTEGER NOT NULL,' +
    '  branch     INTEGER NOT NULL,' +
    '  parent     INTEGER NOT NULL,' +
    '  nesting    INTEGER NOT NULL,' +
    '  directive  TEXT    NOT NULL,' +
    '  condition  TEXT    NOT NULL,' +
    '  start_line INTEGER NOT NULL,' +
    '  end_line   INTEGER NOT NULL,' +
    '  active     INTEGER NOT NULL,' +
    '  PRIMARY KEY (variant_id, region, branch)) WITHOUT ROWID',
    'CREATE TABLE IF NOT EXISTS pp_inc_hosts (' +
    '  file_id    INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,' +
    '  entry      INTEGER NOT NULL,' +
    '  variant_id INTEGER NOT NULL REFERENCES pp_inc_variants(id) ON DELETE CASCADE,' +
    '  PRIMARY KEY (file_id, entry)) WITHOUT ROWID',
    'CREATE INDEX IF NOT EXISTS idx_pp_inc_hosts_variant ON pp_inc_hosts(variant_id)');

  /// <summary>1.71 NAMESTABLE: symbol_names, one row per distinct symbols.name (binary). Symbol Search
  /// (DragLint.Plugin.SymbolRow.BuildSymbolSql) scans it instead of symbols for its slow tiers: 0.74 M names against
  /// 2.36 M symbols in the Win64 library.</summary>
  /// <remarks>Derived data. NO TRIGGER keeps it (2.0 FACTSPEED): a trigger gives every symbols row its own statement
  /// savepoint, whose release walks the file's in-memory sub-journal -- 500 us instead of 2 us per insert on a big
  /// index. The store settles it in sets inside the transaction that changes symbols
  /// (TSQLiteSymbolStore.SettleSymbolNames), so table and symbols are committed together. A fresh build runs WITHOUT the
  /// table and fills it at the end: an absent table, never a short one, is what a reader meets, and it then takes the
  /// 1.70 statement (SymbolSqlNeedsFallback). Not in a seed (CondSeed SKIP_TABLES).</remarks>
  SCHEMA_DDL_V171_NAMES = 'CREATE TABLE IF NOT EXISTS symbol_names (name TEXT NOT NULL PRIMARY KEY) WITHOUT ROWID';

  /// <summary>schema_meta key: the highest symbols.id when symbol_names was last settled. Another value than
  /// MAX(id) tells Migrate that an engine which does not know the table wrote symbols.</summary>
  SYMBOL_NAMES_UPTO_KEY = 'symbol_names_upto';

  /// <summary>1.71 NAMESTABLE: fills symbol_names from symbols.</summary>
  SCHEMA_DDL_V171_NAMES_FILL = 'INSERT OR IGNORE INTO symbol_names(name) SELECT DISTINCT name FROM symbols';
  /// <summary>1.69 EXT169-STORE2 (contract row CLASSREF-LIB): the classref_args columns. class_qname /
  /// param_qname name the class passed and the callee's `class of` parameter, so one that lives in a
  /// LIBRARY store (no symbols row here) is stored by name with a NULL id; every row
  /// TSQLiteSymbolStore.WriteClassRefArgs writes carries class_qname.</summary>
  /// <remarks>Never referenced from SCHEMA_DDL: Migrate creates classref_args with these columns and
  /// rebuilds an older table through SCHEMA_DDL_V169_CLASSREF_REBUILD. Derived (ResolveDispatch wipes
  /// and rewrites it every run). The two FK child columns keep their indexes (Migrate, after this).</remarks>
  CLASSREF_ARGS_COLUMNS =
    '  ref_id          INTEGER NOT NULL REFERENCES refs(id) ON DELETE CASCADE,' +
    '  arg_index       INTEGER NOT NULL,' +
    '  param_symbol_id INTEGER REFERENCES symbols(id) ON DELETE CASCADE,' +
    '  class_symbol_id INTEGER REFERENCES symbols(id) ON DELETE CASCADE,' +
    '  confidence      TEXT NOT NULL,' +
    '  class_qname     TEXT,' +
    '  param_qname     TEXT,' +
    '  PRIMARY KEY (ref_id, arg_index)';

  /// <summary>1.69 CLASSREF-LIB: rebuilds a pre-1.69 classref_args (NOT NULL ids, no names) into the
  /// CLASSREF_ARGS_COLUMNS shape -- SQLite cannot drop a NOT NULL in place. Keeps every row and names
  /// it from symbols.</summary>
  /// <remarks>Run by Migrate in ONE transaction, only while classref_args lacks class_qname
  /// (idempotent); the indexes the DROP takes with it are re-created by Migrate right after.</remarks>
  SCHEMA_DDL_V169_CLASSREF_REBUILD: array[0..4] of string = (
    'DROP TABLE IF EXISTS classref_args_v169',
    'CREATE TABLE classref_args_v169 (' + CLASSREF_ARGS_COLUMNS + ')',
    'INSERT INTO classref_args_v169(ref_id, arg_index, param_symbol_id, class_symbol_id, confidence, class_qname, ' +
      'param_qname) SELECT ca.ref_id, ca.arg_index, ca.param_symbol_id, ca.class_symbol_id, ca.confidence, ' +
      '(SELECT s.qualified_name FROM symbols s WHERE s.id = ca.class_symbol_id), ' +
      '(SELECT s.qualified_name FROM symbols s WHERE s.id = ca.param_symbol_id) FROM classref_args ca',
    'DROP TABLE classref_args',
    'ALTER TABLE classref_args_v169 RENAME TO classref_args');

  /// <summary>1.69 EXT169-STORE: the alias tables ISymbolStore.PutExtFacts replaces (the writer
  /// probes for all of them; a store without them writes none of their rows).</summary>
  V169_ALIAS_TABLES: array[0..2] of string = ('alias_slots', 'alias_events', 'alias_summaries');
/// <summary>True when an index whose stored schema_version is AFound can be opened
/// for READING by this engine: AFound >= SCHEMA_READ_MIN (150 SC).</summary>
/// <param name="AFound">The stored schema_version (ISymbolStore.IsSchemaCurrent's
/// AFound; 0 = no schema_meta, i.e. not a drag-lint index).</param>
/// <returns>True for [SCHEMA_READ_MIN, SCHEMA_VERSION] and for a NEWER index
/// (readable as before; writers refuse it separately).</returns>
/// <remarks>
/// The read gate. IsSchemaCurrent (AFound >= SCHEMA_VERSION) stays the
/// "no migration pending" test for writers. Pure; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CheckInit.DbUsable (DRagLint.CLI.CheckInit.pas), DRagLint.CLI.Common.AnyDbSchemaCurrent (DRagLint.CLI.Common.pas), DRagLint.CLI.Common.OpenReadOnlyStore (DRagLint.CLI.Common.pas), DRagLint.CLI.HappensBefore.DbUsable (DRagLint.CLI.HappensBefore.pas), DRagLint.CLI.IndexRun.OpenLibraryStores (DRagLint.CLI.IndexRun.pas) (+15 more)</para>
/// <para>Returns: AFound &gt;= SCHEMA_READ_MIN</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsSchemaReadable(AFound: Integer): Boolean;

/// <summary>The one refusal text for an index this engine will not read.</summary>
/// <param name="AFound">The stored schema_version (0 = not a drag-lint index).</param>
/// <returns>'index schema vN is older than this engine reads (vMIN..vCUR); re-index it'
/// -- the same words at every opener, so a guard can match them. For 0: 'the file holds no index ...', because nothing older
/// built it: an index run was stopped before it wrote its tables, or the file is something else.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Common.OpenReadOnlyStore (DRagLint.CLI.Common.pas), DRagLint.CLI.IndexRun.OpenLibraryStores (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.Sbom.TSbomRun.LoadIndex (DRagLint.CLI.Sbom.pas), DRagLint.CLI.UsesRecover.LoadSourceNames (DRagLint.CLI.UsesRecover.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.CreateReadable (DRagLint.Storage.SQLite.pas) (+2 more)</para>
/// <para>Calls: System.SysUtils.Format/2</para>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SchemaUnreadableReason(AFound: Integer): string;

/// <summary>One line for the `schema` verb: the engine's schema, the range it
/// reads and what that means for an index at AFound.</summary>
/// <param name="AFound">The index's stored schema_version.</param>
/// <returns>'engine schema vCUR reads vMIN..vCUR: ' + current / 'vN readable by vCUR;
/// re-index to write' / NEWER / the SchemaUnreadableReason text.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Schema.DoSchema (DRagLint.CLI.Schema.pas)</para>
/// <para>Calls: DRagLint.Storage.Schema.IsSchemaReadable, DRagLint.Storage.Schema.SchemaUnreadableReason, System.SysUtils.Format/2</para>
/// <para>Returns: Format('engine schema v%d reads v%d..v%d: ', [SCHEMA_VERSION, SCHEMA_READ_MIN, SCHEMA_VERSION])</para>
/// <seealso cref="DRagLint.Storage.Schema.IsSchemaReadable"/>
/// <seealso cref="DRagLint.Storage.Schema.SchemaUnreadableReason"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SchemaCompatLine(AFound: Integer): string;

implementation

uses
  System.SysUtils;

function IsSchemaReadable(AFound: Integer): Boolean;
begin
  Result:= AFound >= SCHEMA_READ_MIN;
end;

function SchemaUnreadableReason(AFound: Integer): string;
begin
  if AFound = 0 then
    Exit('the file holds no index (no schema version): an index run was stopped before it wrote anything, or this is no drag-lint index; ' +
      'build it with: drag-lint index --project <file.dproj> --db <db>');
  Result:= Format('index schema v%d is older than this engine reads (v%d..v%d); re-index it with: drag-lint index --project <file.dproj> --db <db>',
    [AFound, SCHEMA_READ_MIN, SCHEMA_VERSION]);
end;

function SchemaCompatLine(AFound: Integer): string;
begin
  Result:= Format('engine schema v%d reads v%d..v%d: ', [SCHEMA_VERSION, SCHEMA_READ_MIN, SCHEMA_VERSION]);
  Result:= Result + (if AFound > SCHEMA_VERSION then Format('this index is NEWER (v%d) -- readable, never written by this engine', [AFound])
    else if AFound = SCHEMA_VERSION then 'current'
    else if IsSchemaReadable(AFound) then Format('v%d readable by v%d; re-index to write', [AFound, SCHEMA_VERSION])
    else SchemaUnreadableReason(AFound));
end;

end.
