unit DRagLint.FieldRepo.Schema;

{ drag-lint 1.52 -- lane TTA: field repository schema core.

  A field repository is one SQLite file (".dlrepo") holding the five DL_ tables that
  replace the Firebird FIB$ registry (design 2026-11-16-tabletools-into-dl-design.md
  section 4). Lanes TTB / TTC / TTD / TTS / TTE compile against the interface below.
  Owner ruling A4: the FIB$VERSION column is NOT carried (column counts
  2 / 40 / 12 / 6 / 3); a schema migration re-adds it if a use appears. }

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client;

const
  /// <summary>Schema version a NEW repository is created with; mirrored in PRAGMA user_version and DL_META.
  /// Version 2 (1.53) adds DL_FIELDS_INFO.CALC_BODY, DL_LAYOUT_EVENTS and DL_EXCEPTIONS; version 3 (1.54) the six event
  /// columns of DL_FIELDS_INFO and DL_GRID_COLUMNS; version 4 (1.55) DL_RELATIONS, DL_RELATION_COLUMNS and
  /// DL_FIELD_INPUTS (design 2026-11-26-cross-table-fields-design.md 2.2); version 5 (1.56) no table, four columns:
  /// DL_GRID_COLUMNS.PROPERTIES_CLASS_NAME / PROPERTIES and DL_FIELDS_INFO.NOTES / DERIVED_KIND; version 6 (1.60) no table,
  /// five columns: DL_GRID_COLUMNS.VIEW_CLASS / CAPTION / WIDTH / EVENT_NAMES and DL_FIELDS_INFO.UNBOUND_KIND; version 7 (1.61,
  /// Field Repository slice 2) the table DL_GRID_CONTAINERS and seven columns: DL_FIELDS_INFO.LOOKUP_DATASET / LOOKUP_CACHE /
  /// FIELD_PROPS and DL_GRID_COLUMNS.CONTAINER_NAME / ROW_INDEX / COL_INDEX / LAYOUT; version 8 (1.63, contract C3,
  /// REPO_SCHEMA_VERSION_REGEN) the regeneration facts: four tables and the columns RepoTablesFor lists; version 9 (1.67,
  /// TT-1, REPO_SCHEMA_VERSION_HOMES) the table DL_DATASET_HOMES; version 10 (1.69, TT-RECON-ENG,
  /// REPO_SCHEMA_VERSION_PROVENANCE) the table DL_FIELD_PROVENANCE; version 11 (1.69, TT-DFM-EVENTS,
  /// REPO_SCHEMA_VERSION_VIEW_EVENTS) the table DL_GRID_VIEW_EVENTS; version 12 (1.71, REPO_SCHEMA_VERSION_ORIGINS) the table
  /// DL_DATASET_ORIGINS and DL_FIELDS_INFO.DESTTABLE with 68 characters instead of 35; version 13 (2.9,
  /// REPO_SCHEMA_VERSION_EVENT_SIDES) the table DL_EVENT_SIDES; version 14 (2.9, REPO_SCHEMA_VERSION_DATASET_EVENTS) the table
  /// DL_DATASET_EVENTS; version 15 (2.15, REPO_SCHEMA_VERSION_MARKS) no table, two columns: DL_FIELDS_INFO.LONG_LABEL /
  /// SENSITIVE.</summary>
  REPO_SCHEMA_VERSION = 15;
  /// <summary>Oldest schema version OpenRepository still accepts (1 = the 1.52 five-table layout).</summary>
  REPO_SCHEMA_MIN_VERSION = 1;
  /// <summary>First schema version with the four schema-5 columns (DL_GRID_COLUMNS.PROPERTIES_CLASS_NAME /
  /// PROPERTIES, DL_FIELDS_INFO.NOTES / DERIVED_KIND). A reader compares RepoSchemaVersion with it before it names one
  /// of them; the one source of the number for every FieldRepo unit.</summary>
  REPO_SCHEMA_VERSION_DERIVED = 5;
  /// <summary>First schema version with the five schema-6 columns (1.60, DRagLint.FieldRepo.GridModel): a reader compares
  /// RepoSchemaVersion with it before it names one of them.</summary>
  REPO_SCHEMA_VERSION_GRID = 6;
  /// <summary>DL_GRID_COLUMNS columns of schema 6: the class of the view (TcxGridDBTableView / TDBGrid), the column's
  /// Caption, Width and its events as Event=Handler lines (format: DRagLint.FieldRepo.GridModel.EncodeColumnEvents).
  /// NULL = not stated.</summary>
  REPO_COL_VIEW_CLASS = 'VIEW_CLASS';
  REPO_COL_CAPTION = 'CAPTION';
  REPO_COL_WIDTH = 'WIDTH';
  REPO_COL_EVENT_NAMES = 'EVENT_NAMES';
  /// <summary>DL_FIELDS_INFO column of schema 6: the kind of an unbound column entry (a FIELD_KIND 10 row), 'graphic'
  /// or 'text'; NULL reads as 'graphic'.</summary>
  REPO_COL_UNBOUND_KIND = 'UNBOUND_KIND';
  /// <summary>First schema version with DL_GRID_CONTAINERS and the seven schema-7 columns (1.61 Field Repository slice 2,
  /// design 2026-11-30-fieldrepo-slice2-design.md): a reader compares RepoSchemaVersion with it before it names one of them.</summary>
  REPO_SCHEMA_VERSION_SLICE2 = 7;
  /// <summary>DL_FIELDS_INFO columns of schema 7 (R1, non-Firebird dataset fields): the LookupDataSet component as the DFM
  /// names it (qryUnits, dmMain.qryUnits), LookupCache (NULL = not stated, 0 / 1) and every other stated property of
  /// a calc / internal-calc / lookup / aggregate field as Name=Value lines (format: TFrGridColumn.Properties; an
  /// aggregate's GroupingLevel / IndexName / Active live here, its Expression in CALC_BODY).</summary>
  REPO_COL_LOOKUP_DATASET = 'LOOKUP_DATASET';
  REPO_COL_LOOKUP_CACHE = 'LOOKUP_CACHE';
  REPO_COL_FIELD_PROPS = 'FIELD_PROPS';
  /// <summary>DL_GRID_COLUMNS columns of schema 7 (banded and layout views): the container the column sits in (a band
  /// key Band<n>, n = Position.BandIndex; or the TdxLayoutGroup name of a layout item), Position.RowIndex /
  /// Position.ColIndex inside a band, and every other placement line as Name=Value lines (banded: LineCount; layout:
  /// the item's AlignHorz / AlignVert / CaptionOptions.*). NULL = not stated (a table view).</summary>
  REPO_COL_CONTAINER_NAME = 'CONTAINER_NAME';
  REPO_COL_ROW_INDEX = 'ROW_INDEX';
  REPO_COL_COL_INDEX = 'COL_INDEX';
  REPO_COL_LAYOUT = 'LAYOUT';
  /// <summary>Name of the grid container table (schema 7): one row per form + view + band (banded view) or layout group
  /// (layout view).</summary>
  REPO_TABLE_GRID_CONTAINERS = 'DL_GRID_CONTAINERS';
  /// <summary>DL_GRID_CONTAINERS.CONTAINER_KIND values: a band of a banded view, a group of a layout view.</summary>
  REPO_CONTAINER_BAND = 'band';
  REPO_CONTAINER_GROUP = 'group';
  /// <summary>Name of the layout event code table (schema 2): event code of non-DBTable layouts and of views (FIELD_NAME '').</summary>
  REPO_TABLE_LAYOUT_EVENTS = 'DL_LAYOUT_EVENTS';
  /// <summary>Name of the lint exception table (schema 2).</summary>
  REPO_TABLE_EXCEPTIONS = 'DL_EXCEPTIONS';
  /// <summary>Name of the grid column order table (schema 3): one row per form + grid view + column.</summary>
  REPO_TABLE_GRID_COLUMNS = 'DL_GRID_COLUMNS';
  /// <summary>DL_GRID_COLUMNS columns of schema 5: the column's `PropertiesClassName` and its `Properties.*` lines
  /// (format: TFrGridColumn.Properties). Both NULL = the column has no editor of its own.</summary>
  REPO_COL_PROPERTIES_CLASS_NAME = 'PROPERTIES_CLASS_NAME';
  REPO_COL_PROPERTIES = 'PROPERTIES';
  /// <summary>DL_FIELDS_INFO columns of schema 5 (design 2026-11-27-derived-field-lineage-design.md section 3): free
  /// text per field, holding at most one machine-written lineage block, and the derived marker (FR_DERIVED_*; NULL or
  /// '' = not derived).</summary>
  REPO_COL_NOTES = 'NOTES';
  REPO_COL_DERIVED_KIND = 'DERIVED_KIND';
  /// <summary>LAYOUT_TYPE 1.54 development builds gave a TField event in DL_LAYOUT_EVENTS. The event columns of schema 3
  /// replaced it: migration moves such rows, `repo check` reports one that is left.</summary>
  REPO_LAYOUT_FIELD = 'Field';
  /// <summary>Schema-fact tables (schema 2, FR-SCHEMA): written only by the DB-to-repository change set.</summary>
  REPO_TABLE_DOMAINS = 'DL_DOMAINS';
  REPO_TABLE_CONSTRAINTS = 'DL_CONSTRAINTS';
  REPO_TABLE_CONSTRAINT_COLUMNS = 'DL_CONSTRAINT_COLUMNS';
  REPO_TABLE_GENERATORS = 'DL_GENERATORS';
  /// <summary>Cross-table tables (schema 4): one N:1 step from a child row to ONE parent row, its column pairs,
  /// and the input aliases of a field (`{{ALIAS.FIELD}}`) with the path each one follows.</summary>
  REPO_TABLE_RELATIONS = 'DL_RELATIONS';
  REPO_TABLE_RELATION_COLUMNS = 'DL_RELATION_COLUMNS';
  REPO_TABLE_FIELD_INPUTS = 'DL_FIELD_INPUTS';
  /// <summary>DL_RELATIONS.SOURCE values: a declared foreign key, a join found in a form and confirmed, added by hand.</summary>
  REPO_RELATION_FK = 'FK';
  REPO_RELATION_FORM = 'FORM';
  REPO_RELATION_HAND = 'HAND';
  /// <summary>Separator of the relation names in DL_FIELD_INPUTS.PATH.</summary>
  REPO_PATH_SEPARATOR = '>';
  /// <summary>SQLite application_id of a field repository ('DLFR').</summary>
  REPO_APPLICATION_ID = $444C4652;
  /// <summary>File extension of a repository file.</summary>
  REPO_FILE_EXT = '.dlrepo';
  /// <summary>Folder (next to the project file) that holds the default repository.</summary>
  REPO_FOLDER_NAME = '_DL-REPO';
  /// <summary>Name of the key/value table with repository metadata.</summary>
  REPO_META_TABLE = 'DL_META';
  /// <summary>META_KEY of the schema version in DL_META; the same number as PRAGMA user_version.</summary>
  REPO_META_SCHEMA_VERSION = 'schema_version';
  /// <summary>Schema 8 (1.63, contract C3: regeneration facts, PLAN-163 G1 + N1 + addendum E2a). A reader compares
  /// RepoSchemaVersion with it before it names a schema-8 table or column.</summary>
  /// <remarks>ERRATUM (PLAN-163 0.3): the REGEN spec says "schema 7 / migration 6 -> 7 / #DLREPO 7" in its sections 2.1,
  /// 6.1, 10, 11.6 and Q-RG1. Schema 7 already shipped in 1.61 (slice 2: DL_GRID_CONTAINERS plus seven columns). Every
  /// one of those references means schema 8 / migration 7 -> 8 / #DLREPO 8, shipped in 1.63; the schema-7 definition and
  /// its migration are frozen. Contract C3 = the table set RepoTablesFor(8) returns: every column appended to an existing
  /// table is NULL-able with no default (NULL = not captured yet), the four new tables follow DL_GRID_CONTAINERS. Other
  /// lanes REQUEST columns from RG-MODEL (lanes\v163\REQUESTS.md), the one writer of the schema in 1.63. A 7 file migrates
  /// to 8 by ADD COLUMN / CREATE TABLE only (no row step); a #DLREPO 7 text backup restores into 8 unchanged.</remarks>
  REPO_SCHEMA_VERSION_REGEN = 8;
  /// <summary>DL_META key written by `repo refresh-schema` / `repo seed-schema` after a capture that stored every schema-8
  /// fact of the source (value '8'); absent or '' = the facts were never captured completely, so a NULL schema-8 column
  /// means "not captured yet". The regeneration plan (RG-PLAN) refuses a repository without it.</summary>
  REPO_META_SCHEMA_FACTS_VERSION = 'schema_facts_version';
  /// <summary>DL_META key a schema seed writes when it fills a repository without any field row (2.13.1): new rows are VISIBLE
  /// True there, so a stored False was set by a form or a person. Without it (an older repository) False may only be the value of
  /// a new row.</summary>
  REPO_META_VISIBLE_STATED = 'visible_stated';
  /// <summary>The value of REPO_META_VISIBLE_STATED.</summary>
  REPO_META_ON = '1';
  /// <summary>Column facts of schema 8 appended to DL_FIELDS_INFO (Firebird source in brackets): position in the table
  /// [RDB$FIELD_POSITION, 0-based], column-level DEFAULT text [RF.RDB$DEFAULT_SOURCE], COMPUTED BY text, identity type
  /// [RDB$IDENTITY_TYPE: NULL none, 0 ALWAYS, 1 BY DEFAULT], identity start and increment, precision of an inline
  /// NUMERIC / DECIMAL, character set and collation names, and COMMENT ON text. *_SOURCE text is stored as Firebird
  /// gives it, trimmed.</summary>
  REPO_COL_FIELD_POSITION = 'FIELD_POSITION';
  REPO_COL_DEFAULT_SOURCE = 'DEFAULT_SOURCE';
  REPO_COL_COMPUTED_SOURCE = 'COMPUTED_SOURCE';
  REPO_COL_IDENTITY_TYPE = 'IDENTITY_TYPE';
  REPO_COL_IDENTITY_START = 'IDENTITY_START';
  REPO_COL_IDENTITY_INCREMENT = 'IDENTITY_INCREMENT';
  REPO_COL_FIELD_PRECISION = 'FIELD_PRECISION';
  REPO_COL_CHARSET = 'CHARSET';
  REPO_COL_COLLATION = 'COLLATION';
  REPO_COL_DB_DESCRIPTION = 'DB_DESCRIPTION';
  /// <summary>N1: the FIB$VERSION stamp of a FIB$FIELDS_INFO / FIB$DATASETS_INFO / FIB$ERROR_MESSAGES row, filled by
  /// import-fb (named without the $ like ORM3's own FIB$VERSION AS FIB_VERSION alias, so backup key lines stay plain).</summary>
  REPO_COL_FIB_VERSION = 'FIB_VERSION';
  /// <summary>Schema 8 on DL_CONSTRAINTS: the CHECK text, the backing index name and its order (USING [DESC] INDEX;
  /// 1 = descending).</summary>
  REPO_COL_CHECK_SOURCE = 'CHECK_SOURCE';
  REPO_COL_INDEX_NAME = 'INDEX_NAME';
  REPO_COL_INDEX_DESCENDING = 'INDEX_DESCENDING';
  /// <summary>Schema 8 on DL_GENERATORS: START WITH and INCREMENT BY (the current value is not stored).</summary>
  REPO_COL_INITIAL_VALUE = 'INITIAL_VALUE';
  REPO_COL_INCREMENT_BY = 'INCREMENT_BY';
  /// <summary>E2a, schema 8 on DL_ENUMVALUES: the Delphi ordinal of the member (= the stored byte under the type's
  /// BYTE_ENCODING; contiguous 0..n, holes filled by filler rows), the legacy stored code as text ('A', '-1', '3'), the
  /// display caption, and 1 for a generated filler member (NULL / 0 = a real member).</summary>
  REPO_COL_ORDINAL = 'ORDINAL';
  REPO_COL_LEGACY_CODE = 'LEGACY_CODE';
  REPO_COL_ENUM_CAPTION = 'CAPTION';
  REPO_COL_IS_FILLER = 'IS_FILLER';
  /// <summary>Schema 8: one row per table (views are not stored); RELATION_KIND is one of REPO_RELKIND_*.</summary>
  REPO_TABLE_TABLES_INFO = 'DL_TABLES_INFO';
  /// <summary>Schema 8: indices that do not back a constraint, and the columns of every index (POSITION 0-based).</summary>
  REPO_TABLE_INDICES = 'DL_INDICES';
  REPO_TABLE_INDEX_SEGMENTS = 'DL_INDEX_SEGMENTS';
  /// <summary>E2a, schema 8: per-enum metadata (owner Q-E4a: legacy enums are not uniform): Delphi type, storage type,
  /// byte encoding (REPO_ENC_*) and offset, valid range, undefined value, out-of-range policy (REPO_RANGE_*) and fallback
  /// member, and LEGACY_HELPER 1 = keep the existing record helper (never generate one). NULL = not decided.</summary>
  REPO_TABLE_ENUM_TYPES = 'DL_ENUM_TYPES';
  /// <summary>DL_TABLES_INFO.RELATION_KIND values (RDB$RELATION_TYPE 0 / 2 / 4 / 5).</summary>
  REPO_RELKIND_PERSISTENT = 'persistent';
  REPO_RELKIND_EXTERNAL = 'external';
  REPO_RELKIND_GTT_PRESERVE = 'gtt-preserve';
  REPO_RELKIND_GTT_DELETE = 'gtt-delete';
  /// <summary>DL_ENUM_TYPES.BYTE_ENCODING values: stored value = ordinal; negative codes by two's complement (-1 = 255);
  /// stored value + BYTE_OFFSET = ordinal.</summary>
  REPO_ENC_DIRECT = 'direct';  // dl:ok unused-global@1a1d -- schema-8 DL_ENUM_TYPES value vocabulary (BYTE_ENCODING / OUT_OF_RANGE), stored and documented for repository consumers; the 1.64 enum regeneration names them
  REPO_ENC_TWOS_COMPLEMENT = 'twos-complement';
  REPO_ENC_OFFSET = 'offset';
  /// <summary>DL_ENUM_TYPES.OUT_OF_RANGE values: raise, fall back to FALLBACK_MEMBER (legacy only), report and keep.</summary>
  REPO_RANGE_RAISE = 'raise';
  REPO_RANGE_FALLBACK = 'fallback';
  REPO_RANGE_REPORT = 'report';
  /// <summary>Schema 9 (1.67, TT-1, spec SPEC-TT-R1-dfm-fields Q1 A): DL_DATASET_HOMES. A reader compares
  /// RepoSchemaVersion with it before it names that table; a 8 file migrates by CREATE TABLE only.</summary>
  REPO_SCHEMA_VERSION_HOMES = 9;
  /// <summary>Name of the dataset home table (schema 9): one row per dataset that has no Firebird table (a memory
  /// table, a TTable / TQuery with no TableName and no SQL). Its fields are DL_FIELDS_INFO rows whose TABLE_NAME is the
  /// HOME_NAME '@' + form + '.' + dataset (DRagLint.FieldRepo.Kinds.IsDatasetHome).</summary>
  REPO_TABLE_DATASET_HOMES = 'DL_DATASET_HOMES';
  /// <summary>DL_DATASET_HOMES columns: the key, the DFM root name, the dataset component, its class, the DFM path
  /// relative to the project folder, the dataset its one CopyDataSet / AttachedTo link names (NULL = none) and the
  /// FieldDefs lines of a memory table as the DFM has them (NULL = none streamed).</summary>
  REPO_COL_HOME_NAME = 'HOME_NAME';
  REPO_COL_FORM_NAME = 'FORM_NAME';
  REPO_COL_DATASET_NAME = 'DATASET_NAME';
  REPO_COL_DATASET_CLASS = 'DATASET_CLASS';
  REPO_COL_DFM_PATH = 'DFM_PATH';
  REPO_COL_LINKED_FROM = 'LINKED_FROM';
  REPO_COL_FIELD_DEFS = 'FIELD_DEFS';
  /// <summary>Schema 10 (1.69, TT-RECON-ENG, spec SPEC-TT-RECON sec. 6): DL_FIELD_PROVENANCE. A reader compares
  /// RepoSchemaVersion with it before it names that table; a 9 file migrates by CREATE TABLE only.</summary>
  REPO_SCHEMA_VERSION_PROVENANCE = 10;
  /// <summary>Name of the provenance table (schema 10): one row per reconciled (field, property) -- the winner `repo
  /// reconcile --apply` wrote, where it came from and who decided. A row makes the repository THE source of that
  /// property (owner ruling OQ15).</summary>
  REPO_TABLE_FIELD_PROVENANCE = 'DL_FIELD_PROVENANCE';
  /// <summary>DL_FIELD_PROVENANCE columns: the key (TABLE_NAME, FIELD_NAME, PROPERTY = a DL_FIELDS_INFO column or
  /// `FIELD_PROPS:<Name>`), the value written, its origin kind (dataset | grid | owner | keep) and origin text, the votes
  /// of the winner and the number of alternatives offered, who decided (owner | preselect | single), when (UTC, ISO
  /// 8601), the value before and the report plan the pick answered.</summary>
  REPO_COL_PROPERTY = 'PROPERTY';
  REPO_COL_PROV_VALUE = 'VALUE';
  REPO_COL_ORIGIN_KIND = 'ORIGIN_KIND';
  REPO_COL_ORIGIN = 'ORIGIN';
  REPO_COL_VOTES = 'VOTES';
  REPO_COL_ALTERNATIVES = 'ALTERNATIVES';
  REPO_COL_DECIDED_BY = 'DECIDED_BY';
  REPO_COL_DECIDED_AT_UTC = 'DECIDED_AT_UTC';
  REPO_COL_PREVIOUS_VALUE = 'PREVIOUS_VALUE';
  REPO_COL_PLAN = 'PLAN';
  /// <summary>Schema 11 (1.69, TT-DFM-EVENTS, owner ruling 2026-12-15): DL_GRID_VIEW_EVENTS. A reader compares
  /// RepoSchemaVersion with it before it names that table; a 10 file migrates by CREATE TABLE only.</summary>
  REPO_SCHEMA_VERSION_VIEW_EVENTS = 11;
  /// <summary>Name of the grid view event table (schema 11): one row per form, view and event -- the whole handler body of a
  /// VIEW event, not split per column (DRagLint.FieldRepo.GridViewEvents).</summary>
  REPO_TABLE_GRID_VIEW_EVENTS = 'DL_GRID_VIEW_EVENTS';
  /// <summary>DL_GRID_VIEW_EVENTS columns beside FORM_NAME and TABLE_NAME: the view and event of the key, the body, and the
  /// names of the form and its unit the body uses (separated by a semicolon; NULL = none).</summary>
  REPO_COL_VIEW_NAME = 'VIEW_NAME';
  REPO_COL_EVENT_NAME = 'EVENT_NAME';
  REPO_COL_EVENT_CODE = 'EVENT_CODE';
  REPO_COL_FORM_NAMES = 'FORM_NAMES';
  /// <summary>Schema 12 (1.71, owner ruling 2026-12-20, lookup caches): DL_FIELDS_INFO.DESTTABLE holds a dataset home name
  /// (68 characters) and DL_DATASET_ORIGINS says what fills such a dataset. A reader compares RepoSchemaVersion with it before
  /// it names the table; an 11 file migrates by a copy of DL_FIELDS_INFO into the wider table and by CREATE TABLE.</summary>
  REPO_SCHEMA_VERSION_ORIGINS = 12;
  /// <summary>Name of the cache origin table (schema 12): one row per place that fills a dataset home a lookup field takes its
  /// values from (DRagLint.FieldRepo.CacheOrigin).</summary>
  REPO_TABLE_DATASET_ORIGINS = 'DL_DATASET_ORIGINS';
  /// <summary>DL_DATASET_ORIGINS columns beside the key (HOME_NAME, POSITION): the fill pattern, the dataset, tables and SQL
  /// the rows come from, the unit and routine that fills, and what else is known (NULL = not known).</summary>
  REPO_COL_PATTERN = 'PATTERN';
  REPO_COL_SOURCE_DATASET = 'SOURCE_DATASET';
  REPO_COL_SOURCE_TABLES = 'SOURCE_TABLES';
  REPO_COL_SOURCE_SQL = 'SOURCE_SQL';
  REPO_COL_FILL_UNIT = 'FILL_UNIT';
  REPO_COL_FILL_ROUTINE = 'FILL_ROUTINE';
  REPO_COL_NOTE = 'NOTE';
  /// <summary>Schema 13 (2.9, FEV29-A): DL_EVENT_SIDES. A reader compares RepoSchemaVersion with it before it names that table;
  /// a 12 file migrates by CREATE TABLE and by the rows the rule gives.</summary>
  REPO_SCHEMA_VERSION_EVENT_SIDES = 13;
  /// <summary>Name of the event side table (schema 13): one row per event with stored code -- which side runs it
  /// (DRagLint.FieldRepo.EventSide).</summary>
  REPO_TABLE_EVENT_SIDES = 'DL_EVENT_SIDES';
  /// <summary>DL_EVENT_SIDES columns beside EVENT_NAME: the key (OWNER_NAME = table or form, ITEM_NAME = field or view,
  /// SCOPE = Field, a layout type or View), the side (client, server, both), who said so (derived, set) and why.</summary>
  REPO_COL_OWNER_NAME = 'OWNER_NAME';
  REPO_COL_ITEM_NAME = 'ITEM_NAME';
  REPO_COL_SCOPE = 'SCOPE';
  REPO_COL_SIDE = 'SIDE';
  REPO_COL_SIDE_SOURCE = 'SIDE_SOURCE';
  REPO_COL_REASON = 'REASON';
  /// <summary>Schema 14 (2.9, FEV29-C): DL_DATASET_EVENTS. A reader compares RepoSchemaVersion with it before it names that
  /// table; a 13 file migrates by CREATE TABLE only.</summary>
  REPO_SCHEMA_VERSION_DATASET_EVENTS = 14;
  /// <summary>Name of the dataset event table (schema 14): one row per table and dataset event (BeforePost, OnNewRecord, ...);
  /// OWNER_NAME is a dataset home name when the dataset has no table of its own
  /// (DRagLint.FieldRepo.DatasetEvents).</summary>
  REPO_TABLE_DATASET_EVENTS = 'DL_DATASET_EVENTS';
  /// <summary>DL_DATASET_EVENTS columns beside OWNER_NAME, EVENT_NAME, EVENT_CODE and NOTE (why the owner is no table): the
  /// fields the code touches, separated by a comma.</summary>
  REPO_COL_FIELD_NAMES = 'FIELD_NAMES';
  /// <summary>Schema 15 (2.15): DL_FIELDS_INFO.LONG_LABEL and SENSITIVE. A reader compares RepoSchemaVersion with it before it
  /// names one of them; a 14 file migrates by ADD COLUMN only and goes back with `repo migrate --undo`.</summary>
  REPO_SCHEMA_VERSION_MARKS = 15;
  /// <summary>DL_FIELDS_INFO column of schema 15: the optional long text of a field, for a hint or a place with room. Forms and
  /// grids use DISPLAY_LABEL; NULL = there is no long text and nothing takes its place.</summary>
  REPO_COL_LONG_LABEL = 'LONG_LABEL';
  /// <summary>Longest LONG_LABEL.</summary>
  LONG_LABEL_LEN = 220;
  /// <summary>DL_FIELDS_INFO column of schema 15: the kind of sensitive data the field holds
  /// (DRagLint.FieldRepo.FieldMarks); NULL = not marked.</summary>
  REPO_COL_SENSITIVE = 'SENSITIVE';
  /// <summary>Longest SENSITIVE.</summary>
  SENSITIVE_LEN = 20;

type
  /// <summary>Number of rows each data step of a migration changes.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Schema.pas) ?, DRagLint.FieldRepo.Migrate.MigrateRepository (DRagLint.FieldRepo.Migrate.pas) ?, DRagLint.FieldRepo.Schema.CountRepoRowChanges (DRagLint.FieldRepo.Schema.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Migrate, DRagLint.FieldRepo.Schema</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRepoRowChanges = record
    /// <summary>ISCALCULATED rows whose FIELD_KIND is NULL or 1.</summary>
    CalcRows: Integer;
    /// <summary>Rows with ALIGNMENT -2.</summary>
    AlignmentRows: Integer;
    /// <summary>DL_LAYOUT_EVENTS rows of layout type Field that have an event column and a field row.</summary>
    EventRows: Integer;
  end;

  /// <summary>Base class of every repository error (missing / existing file, unknown table).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoBackup.RequiredFormat (DRagLint.CLI.RepoBackup.pas), DRagLint.CLI.RepoBackup.RunRepoFormatBackup (DRagLint.CLI.RepoBackup.pas), DRagLint.CLI.RepoBackup.RunRepoFormatRestore (DRagLint.CLI.RepoBackup.pas), DRagLint.CLI.RepoCalcGen.RunOptions (DRagLint.CLI.RepoCalcGen.pas), DRagLint.CLI.RepoDfmWrite.RunOptionsOnRepo (DRagLint.CLI.RepoDfmWrite.pas) (+50 more)</para>
  /// <para>Used in units: DRagLint.Charts.FieldEvents, DRagLint.CLI.Repo, DRagLint.CLI.RepoBackup, DRagLint.CLI.RepoCalcGen, DRagLint.CLI.RepoDfmWrite, DRagLint.CLI.RepoEventSync, DRagLint.CLI.RepoHandlers, DRagLint.CLI.RepoLookup, DRagLint.CLI.RepoLookupLayer, DRagLint.FieldRepo.ConstMark (+15 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ERepoError = class(Exception);

  /// <summary>Raised when a file is not a repository of this schema version.
  /// The message names the cause (application_id, user_version, table, column).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.Schema.ValidateColumns (DRagLint.FieldRepo.Schema.pas), DRagLint.FieldRepo.Schema.ValidateRepository (DRagLint.FieldRepo.Schema.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Schema</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ERepoSchemaError = class(ERepoError);

  /// <summary>Column kind; selects the SQLite declaration and the FireDAC TField class.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.ConstDataModule.CopyField (DRagLint.FieldRepo.ConstDataModule.pas), DRagLint.FieldRepo.ConstDataModule.FieldTypeOf (DRagLint.FieldRepo.ConstDataModule.pas), DRagLint.FieldRepo.ConstDataModule.FieldTypeText (DRagLint.FieldRepo.ConstDataModule.pas), DRagLint.FieldRepo.ConstGen.EmptyValue (DRagLint.FieldRepo.ConstGen.pas), DRagLint.FieldRepo.ConstGen.PasType (DRagLint.FieldRepo.ConstGen.pas) (+6 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRepoColKind = (rckString, rckInteger, rckSmallint, rckBoolean, rckText, rckByte);

  /// <summary>One column of a repository table (design section 4).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.ConstDataModule.EmitTableObject (DRagLint.FieldRepo.ConstDataModule.pas) ?, DRagLint.FieldRepo.ConstDataModule.LoadTable (DRagLint.FieldRepo.ConstDataModule.pas) ?, DRagLint.FieldRepo.ConstGen.OrderBy (DRagLint.FieldRepo.ConstGen.pas) ?, DRagLint.FieldRepo.FbImport.TargetFibVersionColumn (DRagLint.FieldRepo.FbImport.pas), DRagLint.FieldRepo.Schema.TRepoTable.FindColumn (DRagLint.FieldRepo.Schema.pas) (+46 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.ConstDataModule, DRagLint.FieldRepo.ConstGen, DRagLint.FieldRepo.ConstMark, DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.FbImport, DRagLint.FieldRepo.FibConsumer, DRagLint.FieldRepo.Migrate, DRagLint.FieldRepo.ReconcileRun, DRagLint.FieldRepo.Schema, DRagLint.FieldRepo.SchemaSeed, DRagLint.FieldRepo.SqlBackup, DRagLint.FieldRepo.TextBackup</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRepoColumn = record
    /// <summary>Exact column name, e.g. 'TABLE_NAME'.</summary>
    Name: string;
    /// <summary>Column kind.</summary>
    Kind: TRepoColKind;
    /// <summary>Maximum length; rckString only, else 0.</summary>
    MaxLen: Integer;
    /// <summary>True for NOT NULL.</summary>
    NotNull: Boolean;
    /// <summary>SQL literal ('0', '1', '''UNIQUE'''); '' means no default.</summary>
    DefaultSql: string;
    /// <summary>1-based position in the primary key; 0 = not a key column.</summary>
    PkOrder: Integer;
  end;

  /// <summary>One repository table: name, Firebird source name and ordered columns.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.Repo.RepoImportFb (DRagLint.CLI.Repo.pas) ?, DRagLint.CLI.Repo.RepoInfo (DRagLint.CLI.Repo.pas) ?, DRagLint.FieldRepo.ConstMark.FindTable (DRagLint.FieldRepo.ConstMark.pas), DRagLint.FieldRepo.Migrate.FindTable (DRagLint.FieldRepo.Migrate.pas), DRagLint.FieldRepo.Schema.FindRepoTable (DRagLint.FieldRepo.Schema.pas) (+98 more)</para>
  /// <para>Used in units: DRagLint.CLI.Repo, DRagLint.FieldRepo.ConstDataModule, DRagLint.FieldRepo.ConstGen, DRagLint.FieldRepo.ConstMark, DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.FbImport, DRagLint.FieldRepo.FibConsumer, DRagLint.FieldRepo.Migrate, DRagLint.FieldRepo.ReconcileRun, DRagLint.FieldRepo.Schema, DRagLint.FieldRepo.SchemaSeed, DRagLint.FieldRepo.SqlBackup, DRagLint.FieldRepo.TextBackup</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRepoTable = record
    /// <summary>Table name, e.g. 'DL_FIELDS_INFO'.</summary>
    Name: string;
    /// <summary>Firebird source table, e.g. 'FIB$FIELDS_INFO'; '' for DL_META.</summary>
    SourceName: string;
    /// <summary>Columns in declaration order.</summary>
    Columns: TArray<TRepoColumn>;
    /// <summary>Key columns in PkOrder.</summary>
    /// <returns>The primary-key columns, ordered by PkOrder.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.ConstGen.OrderBy (DRagLint.FieldRepo.ConstGen.pas), DRagLint.FieldRepo.FibConsumer.ConstFinder (DRagLint.FieldRepo.FibConsumer.pas), DRagLint.FieldRepo.FibConsumer.DfmLocator (DRagLint.FieldRepo.FibConsumer.pas), DRagLint.FieldRepo.Schema.RepoTableDdl (DRagLint.FieldRepo.Schema.pas), DRagLint.FieldRepo.SqlBackup.OrderBy (DRagLint.FieldRepo.SqlBackup.pas) (+3 more)</para>
    /// <para>Calls: System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: List.ToArray</para>
    /// <para>Reads: Columns</para>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.FieldRepo.Schema.TRepoTable.FindColumn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function PkColumns: TArray<TRepoColumn>;
    /// <summary>Looks a column up by name, case-insensitively.</summary>
    /// <param name="pName">Column name.</param>
    /// <param name="pColumn">Receives the column when found.</param>
    /// <returns>True when the column exists.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmReadPlan.GridRowBlock (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.NewRowBlock (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TFieldFacts.Add (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.FbImport.CheckSourceColumns (DRagLint.FieldRepo.FbImport.pas), DRagLint.FieldRepo.FbImport.TargetFibVersionColumn (DRagLint.FieldRepo.FbImport.pas) (+8 more)</para>
    /// <para>Calls: Default, System.SysUtils.SameText/2</para>
    /// <para>Returns: False; True</para>
    /// <para>Reads: Columns</para>
    /// <para>Mutates: pColumn (out)</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.FieldRepo.Schema.TRepoTable.PkColumns"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindColumn(const pName: string; out pColumn: TRepoColumn): Boolean;
  end;

/// <summary>The five repository tables in the fixed order DL_META, DL_FIELDS_INFO,
/// DL_DATASETS_INFO, DL_ENUMVALUES, DL_ERROR_MESSAGES.</summary>
/// <returns>A fresh array of table descriptions.</returns>
/// <exception cref="ERepoError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.Schema.RepoTablesFor: Unknown repository schema version %d</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Schema.FindRepoTable (DRagLint.FieldRepo.Schema.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Schema.RepoTablesFor</para>
/// <para>Returns: RepoTablesFor(REPO_SCHEMA_VERSION)</para>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoTablesFor"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RepoTables: TArray<TRepoTable>;

/// <summary>The table set of one schema version: v1 = the five 1.52 tables; v2 = the same order with
/// DL_FIELDS_INFO.CALC_BODY appended as its last column, then DL_LAYOUT_EVENTS and DL_EXCEPTIONS; v3 = v2 with the six
/// event columns appended to DL_FIELDS_INFO, then DL_GRID_COLUMNS; v4 = v3, then DL_RELATIONS, DL_RELATION_COLUMNS and
/// DL_FIELD_INPUTS; v5 = the tables of v4 with NOTES and DERIVED_KIND appended to DL_FIELDS_INFO and
/// PROPERTIES_CLASS_NAME and PROPERTIES appended to DL_GRID_COLUMNS; v6 = the tables of v5 with UNBOUND_KIND appended to
/// DL_FIELDS_INFO and VIEW_CLASS, CAPTION, WIDTH, EVENT_NAMES appended to DL_GRID_COLUMNS; v7 = the tables of v6 with
/// LOOKUP_DATASET, LOOKUP_CACHE, FIELD_PROPS appended to DL_FIELDS_INFO and CONTAINER_NAME, ROW_INDEX, COL_INDEX, LAYOUT
/// appended to DL_GRID_COLUMNS, then DL_GRID_CONTAINERS; v8 (contract C3, REPO_SCHEMA_VERSION_REGEN) = the tables of v7
/// with the schema-8 columns appended to DL_FIELDS_INFO, DL_DATASETS_INFO, DL_ENUMVALUES, DL_ERROR_MESSAGES, DL_DOMAINS,
/// DL_CONSTRAINTS and DL_GENERATORS, then DL_TABLES_INFO, DL_INDICES, DL_INDEX_SEGMENTS and DL_ENUM_TYPES; v9 adds
/// DL_DATASET_HOMES, v10 DL_FIELD_PROVENANCE, v11 DL_GRID_VIEW_EVENTS, v12 DL_DATASET_ORIGINS (and widens DESTTABLE), v13 DL_EVENT_SIDES,
/// v14 DL_DATASET_EVENTS; v15 = the tables of v14 with LONG_LABEL and SENSITIVE appended to DL_FIELDS_INFO.
/// RepoTables is RepoTablesFor(REPO_SCHEMA_VERSION).</summary>
/// <param name="pVersion">1 to REPO_SCHEMA_VERSION.</param>
/// <returns>A fresh array of table descriptions.</returns>
/// <exception cref="ERepoError">The version is outside REPO_SCHEMA_MIN_VERSION..REPO_SCHEMA_VERSION.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RepoInfo (DRagLint.CLI.Repo.pas), DRagLint.FieldRepo.ConstGen.SelectConstTables (DRagLint.FieldRepo.ConstGen.pas), DRagLint.FieldRepo.ConstMark.CheckTables (DRagLint.FieldRepo.ConstMark.pas), DRagLint.FieldRepo.FbImport.ImportSourceDataSet (DRagLint.FieldRepo.FbImport.pas), DRagLint.FieldRepo.FbImport.TargetFibVersionColumn (DRagLint.FieldRepo.FbImport.pas) (+18 more)</para>
/// <para>Calls: DRagLint.FieldRepo.Schema.ConstraintColumnsTable, DRagLint.FieldRepo.Schema.ConstraintsTable, DRagLint.FieldRepo.Schema.DatasetEventsTable, DRagLint.FieldRepo.Schema.DatasetHomesTable, DRagLint.FieldRepo.Schema.DatasetOriginsTable, DRagLint.FieldRepo.Schema.DatasetsInfoTable, DRagLint.FieldRepo.Schema.DomainsTable, DRagLint.FieldRepo.Schema.EnumTypesTable, DRagLint.FieldRepo.Schema.EnumValuesTable, DRagLint.FieldRepo.Schema.ErrorMessagesTable (+17 more)</para>
/// <para>Complexity: 14 (cyclomatic, outer body), 29 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.Schema.ConstraintColumnsTable"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.ConstraintsTable"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.DatasetEventsTable"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.DatasetHomesTable"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.DatasetOriginsTable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RepoTablesFor(pVersion: Integer): TArray<TRepoTable>;

/// <summary>Reads PRAGMA user_version of an open repository connection.</summary>
/// <param name="pConnection">A connected SQLite connection.</param>
/// <returns>The schema version stored in the file.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RepoInfo (DRagLint.CLI.Repo.pas), DRagLint.CLI.RepoEventSide.ListSides (DRagLint.CLI.RepoEventSide.pas), DRagLint.FieldRepo.AddColumn.HoldsPrecision (DRagLint.FieldRepo.AddColumn.pas), DRagLint.FieldRepo.AlterFacts.ReadRepoTable (DRagLint.FieldRepo.AlterFacts.pas), DRagLint.FieldRepo.CacheOrigin.LoadCacheOrigins (DRagLint.FieldRepo.CacheOrigin.pas) (+60 more)</para>
/// <para>Returns: pConnection.ExecSQLScalar('PRAGMA user_version')</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RepoSchemaVersion(pConnection: TFDConnection): Integer;

/// <summary>Looks a repository table up by name, case-insensitively.</summary>
/// <param name="pName">Table name.</param>
/// <param name="pTable">Receives the table when found.</param>
/// <returns>True when the table exists.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RepoImportFb (DRagLint.CLI.Repo.pas), DRagLint.FieldRepo.DfmReadPlan.GridRowBlock (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.NewRowBlock (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TFieldFacts.Add (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.FbImport.ImportFromFirebird (DRagLint.FieldRepo.FbImport.pas) (+5 more)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.Schema.RepoTables, System.SysUtils.SameText/2</para>
/// <para>Returns: False; True</para>
/// <para>Mutates: pTable (out)</para>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoTables"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindRepoTable(const pName: string; out pTable: TRepoTable): Boolean;

/// <summary>Quotes an identifier for SQLite with double quotes. Every SQL statement
/// of every lane quotes identifiers through this function.</summary>
/// <param name="pName">Unquoted identifier.</param>
/// <returns>The identifier in double quotes, embedded quotes doubled.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Check.CheckEventColumn (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.ConstGen.NewConstQuery (DRagLint.FieldRepo.ConstGen.pas), DRagLint.FieldRepo.ConstGen.OrderBy (DRagLint.FieldRepo.ConstGen.pas), DRagLint.FieldRepo.DfmWritePlan.TableText (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.FbImport.ImportFromFirebird (DRagLint.FieldRepo.FbImport.pas) (+36 more)</para>
/// <para>Calls: System.SysUtils.TStringHelper.Replace/2</para>
/// <para>Returns: '"' + pName.Replace('"', '""') + '"'</para>
/// <seealso cref="System.SysUtils.TStringHelper.Replace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function QuoteRepoIdent(const pName: string): string;

/// <summary>Builds the CREATE TABLE statement for a table: SQLite declared type per kind,
/// NOT NULL, DEFAULT, a length CHECK for strings, a 0..255 CHECK for bytes, and the primary
/// key (inline for a single integer key, table-level otherwise).</summary>
/// <param name="pTable">Table description.</param>
/// <returns>The DDL text.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Migrate.ApplyMigration (DRagLint.FieldRepo.Migrate.pas), DRagLint.FieldRepo.Migrate.WidenTable (DRagLint.FieldRepo.Migrate.pas), DRagLint.FieldRepo.Schema.CreateRepository (DRagLint.FieldRepo.Schema.pas), DRagLint.FieldRepo.SqlBackup.BackupRepositorySql (DRagLint.FieldRepo.SqlBackup.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Schema.ColumnDdl, DRagLint.FieldRepo.Schema.QuoteRepoIdent, DRagLint.FieldRepo.Schema.TRepoTable.PkColumns, System.Classes.TStringList.Add, System.Classes.TStringList.Create/0, System.Classes.TStrings.ToStringArray, System.SysUtils.TStringHelper.Join/2</para>
/// <para>Returns: 'CREATE TABLE ' + QuoteRepoIdent(pTable.Name) + ' (' + sLineBreak + '  '</para>
/// <seealso cref="DRagLint.FieldRepo.Schema.ColumnDdl"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.QuoteRepoIdent"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.TRepoTable.PkColumns"/>
/// <seealso cref="System.Classes.TStringList.Add"/>
/// <seealso cref="System.Classes.TStringList.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RepoTableDdl(const pTable: TRepoTable): string;

/// <summary>The column definition of one column, as used inside CREATE TABLE and ALTER TABLE ADD COLUMN.</summary>
/// <param name="pCol">The column.</param>
/// <param name="pInlinePk">True to append an inline PRIMARY KEY (single-column keys only).</param>
/// <returns>E.g. "DOMAIN_NAME" VARCHAR(68) CHECK (length("DOMAIN_NAME") &lt;= 68).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Migrate.ApplyMigration (DRagLint.FieldRepo.Migrate.pas), DRagLint.FieldRepo.Schema.RepoTableDdl (DRagLint.FieldRepo.Schema.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Schema.QuoteRepoIdent, System.SysUtils.IntToStr/1</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 24 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.Schema.QuoteRepoIdent"/>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ColumnDdl(const pCol: TRepoColumn; pInlinePk: Boolean): string;

/// <summary>Default repository path of a project: the project folder, then
/// REPO_FOLDER_NAME, then the project base name with REPO_FILE_EXT.</summary>
/// <param name="pProjectFile">Full path of the project file.</param>
/// <returns>For C:\P\App.dproj: C:\P\_DL-REPO\App.dlrepo.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.ResolveRepoPath (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.ExtractFilePath</para>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DefaultRepoPath(const pProjectFile: string): string;

/// <summary>Creates a new repository file with every table of the given schema version.</summary>
/// <param name="pFileName">Target file; its folder is created.</param>
/// <param name="pVersion">Schema version to create; default REPO_SCHEMA_VERSION (8). The older ones exist for
/// restoring an older backup into a missing file and for tests.</param>
/// <exception cref="ERepoError">The file already exists.</exception>
/// <remarks>
/// Sets application_id and user_version, journal_mode=DELETE, creates the tables
/// in one transaction and writes DL_META.schema_version.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.OpenOrCreateRepo (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.RepoInit (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.RepoRestore (DRagLint.CLI.Repo.pas), DRagLint.CLI.RepoBackup.RestoreSqlInto (DRagLint.CLI.RepoBackup.pas), DRagLint.CLI.RepoImportFields.PlanOnRepo (DRagLint.CLI.RepoImportFields.pas) (+1 more)</para>
/// <para>Calls: DRagLint.Core.DirWalk.CreateFolderIfMissing, DRagLint.FieldRepo.Schema.NewConnection, DRagLint.FieldRepo.Schema.RepoTableDdl, DRagLint.FieldRepo.Schema.RepoTablesFor, DRagLint.FieldRepo.Schema.SetRepoMeta, System.SysUtils.Exception.CreateFmt, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFilePath, System.SysUtils.IntToStr/1</para>
/// <para>Catches: Exception (re-raise)</para>
/// <para>Touches: file system</para>
/// <para>Transaction: starts, commits, rolls back</para>
/// <seealso cref="DRagLint.Core.DirWalk.CreateFolderIfMissing"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.NewConnection"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoTableDdl"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoTablesFor"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.SetRepoMeta"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure CreateRepository(const pFileName: string; pVersion: Integer = REPO_SCHEMA_VERSION);

/// <summary>Opens an existing repository and validates it against the table set of ITS OWN
/// schema version (1 to 8).</summary>
/// <param name="pFileName">Repository file.</param>
/// <param name="pReadOnly">True opens with OpenMode=ReadOnly.</param>
/// <returns>A connected connection; the caller frees it. Its FormatOptions.StrsTrim is
/// False, so every dataset on it keeps trailing blanks.</returns>
/// <exception cref="ERepoError">The file is missing (it is never created).</exception>
/// <exception cref="ERepoSchemaError">The file is not a repository of this version.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.OpenOrCreateRepo (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.RepoBackup (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.RepoInfo (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.RepoRestore (DRagLint.CLI.Repo.pas), DRagLint.CLI.RepoAlter.ReadRepository (DRagLint.CLI.RepoAlter.pas) (+41 more)</para>
/// <para>Calls: DRagLint.FieldRepo.Schema.NewConnection, DRagLint.FieldRepo.Schema.ValidateRepository, System.SysUtils.Exception.CreateFmt</para>
/// <para>Returns: NewConnection(pFileName, if pReadOnly then 'ReadOnly' else 'ReadWrite')</para>
/// <para>Catches: Exception (re-raise)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.Schema.NewConnection"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.ValidateRepository"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OpenRepository(const pFileName: string; pReadOnly: Boolean): TFDConnection;

/// <summary>Checks application_id, user_version, every table and every column.</summary>
/// <param name="pConnection">A connected SQLite connection.</param>
/// <exception cref="ERepoSchemaError">Names the first mismatch found.</exception>
/// <exception cref="ERepoError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.Schema.RepoTablesFor: Unknown repository schema version %d</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Schema.OpenRepository (DRagLint.FieldRepo.Schema.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Schema.RepoTablesFor, DRagLint.FieldRepo.Schema.ValidateColumns, System.SysUtils.Exception.CreateFmt</para>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoTablesFor"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.ValidateColumns"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ValidateRepository(pConnection: TFDConnection);  // dl:ok unused-public-symbol@83e8

/// <summary>Number of rows of a repository table.</summary>
/// <param name="pConnection">An open repository connection.</param>
/// <param name="pTableName">A repository table name.</param>
/// <returns>The row count.</returns>
/// <exception cref="ERepoError">The table is not a repository table.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RepoImportFb (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.RepoInfo (DRagLint.CLI.Repo.pas), DRagLint.FieldRepo.ConstGen.CountConstRows (DRagLint.FieldRepo.ConstGen.pas), DRagLint.FieldRepo.ConstMark.ConstTableMarks (DRagLint.FieldRepo.ConstMark.pas), DRagLint.FieldRepo.Schema.RepoIsEmpty (DRagLint.FieldRepo.Schema.pas) (+2 more)</para>
/// <para>Calls: DRagLint.FieldRepo.Schema.FindRepoTable, DRagLint.FieldRepo.Schema.QuoteRepoIdent, System.SysUtils.Exception.CreateFmt</para>
/// <para>Returns: pConnection.ExecSQLScalar('SELECT COUNT(*) FROM ' + QuoteRepoIdent(Tab.Name))</para>
/// <seealso cref="DRagLint.FieldRepo.Schema.FindRepoTable"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.QuoteRepoIdent"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RepoRowCount(pConnection: TFDConnection; const pTableName: string): Integer;

/// <summary>True when every repository table except DL_META, DL_LAYOUT_EVENTS, DL_EXCEPTIONS, DL_GRID_COLUMNS and the
/// schema-fact tables has no rows (those are data a seed / import of the field registry never writes, so they do not
/// make a repository "non-empty"). Counts only the tables of the file's own schema version.</summary>
/// <param name="pConnection">An open repository connection.</param>
/// <returns>True for a freshly created repository.</returns>
/// <exception cref="ERepoError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.Schema.RepoRowCount: Not a repository table: %s; via DRagLint.FieldRepo.Schema.RepoTablesFor: Unknown repository schema version %d</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RepoImportFb (DRagLint.CLI.Repo.pas), DRagLint.CLI.RepoImportFields.PlanOnRepo (DRagLint.CLI.RepoImportFields.pas), DRagLint.FieldRepo.FbImport.ImportFromFirebird (DRagLint.FieldRepo.FbImport.pas), DRagLint.FieldRepo.SchemaSeed.ApplySchemaChanges/6 (DRagLint.FieldRepo.SchemaSeed.pas), DRagLint.FieldRepo.SchemaSeed.PlanSchemaChanges/5 (DRagLint.FieldRepo.SchemaSeed.pas) (+2 more)</para>
/// <para>Calls: DRagLint.FieldRepo.Schema.RepoRowCount, DRagLint.FieldRepo.Schema.RepoSchemaVersion, DRagLint.FieldRepo.Schema.RepoTablesFor, System.StrUtils.MatchText</para>
/// <para>Returns: True; False</para>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoRowCount"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoSchemaVersion"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoTablesFor"/>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RepoIsEmpty(pConnection: TFDConnection): Boolean;

/// <summary>Writes (inserts or replaces) one DL_META value.</summary>
/// <param name="pConnection">A read-write repository connection.</param>
/// <param name="pKey">Meta key.</param>
/// <param name="pValue">Meta value.</param>
/// <remarks>
/// A read-only connection raises the driver's exception.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoSchema.SyncOnRepo (DRagLint.CLI.RepoSchema.pas), DRagLint.FieldRepo.DataServiceGen.SaveFormSettings.Store (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.DataServiceGen.SaveTimeStampSetting (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.DomainBind.SaveDomainBinds (DRagLint.FieldRepo.DomainBind.pas), DRagLint.FieldRepo.FbImport.ImportFromFirebird (DRagLint.FieldRepo.FbImport.pas) (+9 more)</para>
/// <para>Calls: DRagLint.FieldRepo.Schema.QuoteRepoIdent, DRagLint.Sql.WideBind.ExecWide/3</para>
/// <seealso cref="DRagLint.FieldRepo.Schema.QuoteRepoIdent"/>
/// <seealso cref="DRagLint.Sql.WideBind.ExecWide"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure SetRepoMeta(pConnection: TFDConnection; const pKey, pValue: string);

/// <summary>Reads one DL_META value.</summary>
/// <param name="pConnection">An open repository connection.</param>
/// <param name="pKey">Meta key.</param>
/// <returns>The value, or '' when the key is absent.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Check.CheckFacts (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.DataServiceGen.ActiveTimeStampBind (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.DataServiceGen.ApplyFormSettings (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.DataServiceGen.RunOrmGenVerb (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.ImportTextSize.ReadSaved (DRagLint.FieldRepo.ImportTextSize.pas) (+5 more)</para>
/// <para>Calls: DRagLint.FieldRepo.Schema.QuoteRepoIdent, DRagLint.Sql.WideBind.OpenWide</para>
/// <para>Returns: if Q.Eof then ''</para>
/// <seealso cref="DRagLint.FieldRepo.Schema.QuoteRepoIdent"/>
/// <seealso cref="DRagLint.Sql.WideBind.OpenWide"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GetRepoMeta(pConnection: TFDConnection; const pKey: string): string;

/// <summary>Counts the rows MigrateRepoRows changes.</summary>
/// <param name="pConnection">Open repository connection.</param>
/// <param name="pFrom">Schema version the rows were written with.</param>
/// <returns>The counts; a step that schema does not need counts 0.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Migrate.MigrateRepository (DRagLint.FieldRepo.Migrate.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.Schema.CountEvents, DRagLint.FieldRepo.Schema.CountRows</para>
/// <para>Returns: Default(TRepoRowChanges)</para>
/// <seealso cref="DRagLint.FieldRepo.Schema.CountEvents"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.CountRows"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CountRepoRowChanges(pConnection: TFDConnection; pFrom: Integer): TRepoRowChanges;

/// <summary>Brings rows of an older schema to schema pTo: FIELD_KIND 2 for ISCALCULATED rows (from schema 1),
/// Field events into the event columns (from schema 2 or older, when pTo is 3 or later), ALIGNMENT -2 to NULL (pTo 3 or
/// later), DL_META schema_version = pTo. Schemas 4 to 8 add tables and NULL-able columns only: no row step of their own.</summary>
/// <param name="pConnection">Open read-write connection whose tables have the columns of schema pTo.</param>
/// <param name="pFrom">Schema version the rows were written with, below pTo.</param>
/// <param name="pTo">The file's schema: REPO_SCHEMA_VERSION for a migration, the target file's own schema for a restore
/// (an old backup restored into an older, non-current file is still migrated up to that file's schema).</param>
/// <remarks>
/// Runs in the caller's transaction, for a migrated file and for an older text backup that is restored.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Migrate.ApplyMigration (DRagLint.FieldRepo.Migrate.pas), DRagLint.FieldRepo.SqlBackup.RestoreRepositorySql (DRagLint.FieldRepo.SqlBackup.pas), DRagLint.FieldRepo.TextBackup.RestoreRepositoryFromStrings (DRagLint.FieldRepo.TextBackup.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Schema.MoveEvents, DRagLint.FieldRepo.Schema.SetRepoMeta, System.SysUtils.IntToStr/1</para>
/// <seealso cref="DRagLint.FieldRepo.Schema.MoveEvents"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.SetRepoMeta"/>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure MigrateRepoRows(pConnection: TFDConnection; pFrom: Integer; pTo: Integer = REPO_SCHEMA_VERSION);

implementation

uses
  DRagLint.Sql.WideBind,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  Data.DB,
  FireDAC.Stan.Def,
  FireDAC.Stan.Pool,
  FireDAC.Stan.Async,
  FireDAC.Stan.Param,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DRagLint.Core.DirWalk,
  DRagLint.FieldRepo.Kinds;

const
  MAX_BYTE = 255;
  COMPONENT_NAME_LEN = 128;
  VERSION_MODEL = 2;
  VERSION_EVENT_COLUMNS = 3;
  VERSION_CROSS_TABLE = 4;
  VERSION_EDITOR_NOTES = REPO_SCHEMA_VERSION_DERIVED; // grid column editor properties, NOTES, DERIVED_KIND
  DERIVED_KIND_LEN = 10;
  UNBOUND_KIND_LEN = 10;
  CONTAINER_KIND_LEN = 10;
  CAPTION_LEN = 255;
  { column widths of the schema-4 tables }
  TABLE_NAME_LEN = 68;
  IDENT_LEN = 63;
  SOURCE_LEN = 10;
  BINDING_LEN = 160;
  PATH_LEN = 1000;
  { column widths of the schema-8 additions }
  RELATION_KIND_LEN = 15;
  ENUM_CODE_LEN = 20;
  ENUM_POLICY_LEN = 20;
  { column widths of the schema-10 additions }
  ORIGIN_KIND_LEN = 12;
  UTC_STAMP_LEN = 24;
  PLAN_HASH_LEN = 40;
  PROVENANCE_PK_PROPERTY = 3; // DL_FIELD_PROVENANCE key: TABLE_NAME, FIELD_NAME, PROPERTY
  VIEW_EVENTS_PK_EVENT = 3; // DL_GRID_VIEW_EVENTS key: FORM_NAME, VIEW_NAME, EVENT_NAME
  DEST_TABLE_LEN_11 = 35; // DL_FIELDS_INFO.DESTTABLE up to schema 11; from 12 TABLE_NAME_LEN (a dataset home name)
  PATTERN_LEN = 20; // schema 12
  ROUTINE_LEN = 255;
  { DL_EVENT_SIDES, schema 13; its key: OWNER_NAME, ITEM_NAME, SCOPE, EVENT_NAME }
  SIDE_LEN = 10;
  EVENT_SIDES_PK_SCOPE = 3;
  EVENT_SIDES_PK_EVENT = 4;
  { Tables a seed or an import of the field registry never writes. }
  SIDE_TABLES: array[0..21] of string = (REPO_META_TABLE, REPO_TABLE_LAYOUT_EVENTS, REPO_TABLE_EXCEPTIONS,
    REPO_TABLE_DOMAINS, REPO_TABLE_CONSTRAINTS, REPO_TABLE_CONSTRAINT_COLUMNS, REPO_TABLE_GENERATORS,
    REPO_TABLE_GRID_COLUMNS, REPO_TABLE_RELATIONS, REPO_TABLE_RELATION_COLUMNS, REPO_TABLE_FIELD_INPUTS,
    REPO_TABLE_GRID_CONTAINERS, REPO_TABLE_TABLES_INFO, REPO_TABLE_INDICES, REPO_TABLE_INDEX_SEGMENTS,
    REPO_TABLE_ENUM_TYPES, REPO_TABLE_DATASET_HOMES, REPO_TABLE_FIELD_PROVENANCE,
    REPO_TABLE_GRID_VIEW_EVENTS, REPO_TABLE_DATASET_ORIGINS, REPO_TABLE_EVENT_SIDES,
    REPO_TABLE_DATASET_EVENTS);
  WHERE_CALC = ' WHERE "ISCALCULATED" = 1 AND ("FIELD_KIND" IS NULL OR "FIELD_KIND" = 1)';
  WHERE_ALIGNMENT = ' WHERE "ALIGNMENT" = -2';
  SELECT_COUNT = 'SELECT COUNT(*) FROM ';
  FIELDS_SQL = '"DL_FIELDS_INFO"';
  EVENTS_SQL = '"DL_LAYOUT_EVENTS"';
  { A Field event of one kind that has its field row; %s = event name. }
  WHERE_EVENT = ' WHERE "LAYOUT_TYPE" = ''' + REPO_LAYOUT_FIELD + ''' AND "EVENT_NAME" = ''%s'' AND EXISTS (SELECT 1 FROM ' +
    FIELDS_SQL + ' F WHERE F."TABLE_NAME" = ' + EVENTS_SQL + '."TABLE_NAME" AND F."FIELD_NAME" = ' + EVENTS_SQL + '."FIELD_NAME")';
  DELETE_EVENT = 'DELETE FROM ' + EVENTS_SQL + WHERE_EVENT;
  { %0:s = column, %1:s = event name. }
  MOVE_EVENT = 'UPDATE ' + FIELDS_SQL + ' SET "%0:s" = (SELECT E."EVENT_CODE" FROM ' + EVENTS_SQL + ' E WHERE E."TABLE_NAME" = ' +
    FIELDS_SQL + '."TABLE_NAME" AND E."FIELD_NAME" = ' + FIELDS_SQL + '."FIELD_NAME" AND E."LAYOUT_TYPE" = ''' + REPO_LAYOUT_FIELD +
    ''' AND E."EVENT_NAME" = ''%1:s'') WHERE EXISTS (SELECT 1 FROM ' + EVENTS_SQL + ' E WHERE E."TABLE_NAME" = ' + FIELDS_SQL +
    '."TABLE_NAME" AND E."FIELD_NAME" = ' + FIELDS_SQL + '."FIELD_NAME" AND E."LAYOUT_TYPE" = ''' + REPO_LAYOUT_FIELD +
    ''' AND E."EVENT_NAME" = ''%1:s'')';

function Col(const pName: string; pKind: TRepoColKind; pMaxLen: Integer; pNotNull: Boolean;
  const pDefault: string; pPk: Integer): TRepoColumn;
begin
  Result.Name := pName;
  Result.Kind := pKind;
  Result.MaxLen := pMaxLen;
  Result.NotNull := pNotNull;
  Result.DefaultSql := pDefault;
  Result.PkOrder := pPk;
end;

function Str(const pName: string; pLen: Integer; pNotNull: Boolean = False; pPk: Integer = 0): TRepoColumn;
begin
  Result := Col(pName, rckString, pLen, pNotNull, '', pPk);
end;

function Bool(const pName: string; const pDefault: string): TRepoColumn;
begin
  Result := Col(pName, rckBoolean, 0, True, pDefault, 0);
end;

function Small(const pName: string; const pDefault: string = ''): TRepoColumn;
begin
  Result := Col(pName, rckSmallint, 0, False, pDefault, 0);
end;

function Txt(const pName: string; const pDefault: string = ''): TRepoColumn;
begin
  Result := Col(pName, rckText, 0, False, pDefault, 0);
end;

{ A NULL-able integer column with no default (every integer a schema-8 migration appends). }
function Int(const pName: string): TRepoColumn;
begin
  Result := Col(pName, rckInteger, 0, False, '', 0);
end;

function MakeTable(const pName, pSource: string; const pCols: TArray<TRepoColumn>): TRepoTable;
begin
  Result.Name := pName;
  Result.SourceName := pSource;
  Result.Columns := pCols;
end;

function MetaTable: TRepoTable;
begin
  Result := MakeTable(REPO_META_TABLE, '', [
    Str('META_KEY', 63, True, 1),  // dl:ok large-magic-number@d89d -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Str('META_VALUE', 1000)]);
end;

function FieldsInfoTable(pVersion: Integer): TRepoTable;
begin
  Result := MakeTable('DL_FIELDS_INFO', 'FIB$FIELDS_INFO', [
    Str('TABLE_NAME', 68, True, 1),  // dl:ok large-magic-number@fcb2 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Str('FIELD_NAME', 68, True, 2),  // dl:ok large-magic-number@b55c -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Str('DISPLAY_LABEL', 40),  // dl:ok large-magic-number@50b4 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Bool('VISIBLE', '1'),
    Str('DISPLAY_FORMAT', 20),
    Str('EDIT_FORMAT', 20),
    Bool('TRIGGERED', '0'),
    Col('DISPLAY_WIDTH', rckInteger, 0, False, '0', 0),
    Str('FIELD_AS_TYPE', 20),
    Str('VAR_TYPE', 20),
    Bool('BG_COLOR', '0'),
    Bool('FG_COLOR', '0'),
    Small('ALIGNMENT'),
    Str('DEFAULTVAL', 50),
    Small('FIELD_SIZE'),
    Small('STRING_SIZE'),
    Small('NULL_FLAG'),
    Bool('UNIQUE_FLAG', '0'),
    Small('FIELD_KIND'),
    Bool('PRIMARY_KEY', '0'),
    Str('SEQUENCE_NAME', 35),  // dl:ok large-magic-number@5d8e -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Bool('CUSTOM_TYPE', '0'),
    Bool('ISCALCULATED', '0'),
    Bool('ISLOOKUP', '0'),
    Bool('ISENUM', '0'),
    Str('DESTTABLE', if pVersion >= REPO_SCHEMA_VERSION_ORIGINS then TABLE_NAME_LEN else DEST_TABLE_LEN_11),
    Str('SOURCEKEY', 35),  // dl:ok large-magic-number@dfde -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Str('DESTKEY', 35),  // dl:ok large-magic-number@dc1a -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Str('DESTVALUE', 35),  // dl:ok large-magic-number@c3c7 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Txt('DOC_SUMMARY', '''Summary here'''),
    Txt('DOC_REMARKS', '''Remarks here'''),
    Str('ENUMTYPE', 25),  // dl:ok large-magic-number@b633 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Str('DOCUMENTATION', 220),  // dl:ok large-magic-number@7465 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Str('LOADFIELD', 50),
    Str('SAVEFIELD', 50),
    Small('FIELD_TYPE'),
    Small('FIELD_SUBTYPE'),
    Small('FIELD_LENGTH'),
    Small('FIELD_SCALE'),
    Small('UI_TAG', '0')]);
  if pVersion >= 2 then
    Result.Columns := Result.Columns + [Txt('CALC_BODY'), Str('DOMAIN_NAME', 68),  // dl:ok large-magic-number@660f -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
      Col('CHAR_LENGTH', rckInteger, 0, False, '', 0)];
  if pVersion >= VERSION_EVENT_COLUMNS then
    Result.Columns := Result.Columns + [Txt('ONGETTEXT_BODY'), Txt('ONSETTEXT_BODY'), Txt('ONVALIDATE_BODY'),
      Txt('ONCHANGE_BODY'), Txt('GRID_DISPLAYTEXT_BODY'), Txt('GRID_DRAWCELL_BODY')];
  if pVersion >= VERSION_EDITOR_NOTES then
    Result.Columns := Result.Columns + [Txt(REPO_COL_NOTES), Str(REPO_COL_DERIVED_KIND, DERIVED_KIND_LEN)];
  if pVersion >= REPO_SCHEMA_VERSION_GRID then
    Result.Columns := Result.Columns + [Str(REPO_COL_UNBOUND_KIND, UNBOUND_KIND_LEN)];
  if pVersion >= REPO_SCHEMA_VERSION_SLICE2 then
    Result.Columns := Result.Columns + [Str(REPO_COL_LOOKUP_DATASET, COMPONENT_NAME_LEN), Small(REPO_COL_LOOKUP_CACHE),
      Txt(REPO_COL_FIELD_PROPS)];
  if pVersion >= REPO_SCHEMA_VERSION_REGEN then
    Result.Columns := Result.Columns + [Int(REPO_COL_FIELD_POSITION), Txt(REPO_COL_DEFAULT_SOURCE),
      Txt(REPO_COL_COMPUTED_SOURCE), Small(REPO_COL_IDENTITY_TYPE), Int(REPO_COL_IDENTITY_START),
      Int(REPO_COL_IDENTITY_INCREMENT), Small(REPO_COL_FIELD_PRECISION), Str(REPO_COL_CHARSET, IDENT_LEN),
      Str(REPO_COL_COLLATION, IDENT_LEN), Txt(REPO_COL_DB_DESCRIPTION), Int(REPO_COL_FIB_VERSION)];
  if pVersion >= REPO_SCHEMA_VERSION_MARKS then
    Result.Columns := Result.Columns + [Str(REPO_COL_LONG_LABEL, LONG_LABEL_LEN), Str(REPO_COL_SENSITIVE, SENSITIVE_LEN)];
end;

function GridColumnsTable(pVersion: Integer): TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_GRID_COLUMNS, '', [
    Str('FORM_NAME', COMPONENT_NAME_LEN, True, 1),
    Str('VIEW_NAME', COMPONENT_NAME_LEN, True, 2),
    Str('COLUMN_NAME', COMPONENT_NAME_LEN, True, 3),
    Str('TABLE_NAME', 68),  // dl:ok large-magic-number@1b56 -- REVIEWED 2026-11-23 EVCOLS: column width of a schema table definition, named by the column beside it
    Str('FIELD_NAME', 68),  // dl:ok large-magic-number@0f83 -- REVIEWED 2026-11-23 EVCOLS: column width of a schema table definition, named by the column beside it
    Col('COLUMN_INDEX', rckInteger, 0, True, '', 0)]);
  if pVersion >= VERSION_EDITOR_NOTES then
    Result.Columns := Result.Columns + [Str(REPO_COL_PROPERTIES_CLASS_NAME, COMPONENT_NAME_LEN), Txt(REPO_COL_PROPERTIES)];
  if pVersion >= REPO_SCHEMA_VERSION_GRID then
    Result.Columns := Result.Columns + [Str(REPO_COL_VIEW_CLASS, COMPONENT_NAME_LEN), Str(REPO_COL_CAPTION, CAPTION_LEN),
      Col(REPO_COL_WIDTH, rckInteger, 0, False, '', 0), Txt(REPO_COL_EVENT_NAMES)];
  if pVersion >= REPO_SCHEMA_VERSION_SLICE2 then
    Result.Columns := Result.Columns + [Str(REPO_COL_CONTAINER_NAME, COMPONENT_NAME_LEN),
      Col(REPO_COL_ROW_INDEX, rckInteger, 0, False, '', 0), Col(REPO_COL_COL_INDEX, rckInteger, 0, False, '', 0),
      Txt(REPO_COL_LAYOUT)];
end;

{ Schema 7 (1.61 slice 2): bands of a banded view and groups of a layout view; PARENT_NAME NULL = a root container. }
function GridContainersTable: TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_GRID_CONTAINERS, '', [
    Str('FORM_NAME', COMPONENT_NAME_LEN, True, 1),
    Str('VIEW_NAME', COMPONENT_NAME_LEN, True, 2),
    Str('CONTAINER_NAME', COMPONENT_NAME_LEN, True, 3),
    Str('CONTAINER_KIND', CONTAINER_KIND_LEN, True),
    Col('CONTAINER_INDEX', rckInteger, 0, True, '', 0),
    Str('PARENT_NAME', COMPONENT_NAME_LEN),
    Str(REPO_COL_CAPTION, CAPTION_LEN),
    Col(REPO_COL_WIDTH, rckInteger, 0, False, '', 0),
    Txt(REPO_COL_PROPERTIES)]);
end;

function DomainsTable(pVersion: Integer): TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_DOMAINS, '', [
    Str('DOMAIN_NAME', 68, True, 1),  // dl:ok large-magic-number@2380 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Small('FIELD_TYPE'), Small('FIELD_SUBTYPE'), Small('FIELD_LENGTH'),
    Col('CHAR_LENGTH', rckInteger, 0, False, '', 0),
    Small('FIELD_SCALE'), Small('FIELD_PRECISION'), Small('NULL_FLAG'),
    Txt('DEFAULT_SOURCE'), Txt('CHECK_SOURCE'), Str('CHARSET', 63)]);  // dl:ok large-magic-number@6836 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
  if pVersion >= REPO_SCHEMA_VERSION_REGEN then
    Result.Columns := Result.Columns + [Str(REPO_COL_COLLATION, IDENT_LEN), Txt(REPO_COL_DB_DESCRIPTION)];
end;

function ConstraintsTable(pVersion: Integer): TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_CONSTRAINTS, '', [
    Str('CONSTRAINT_NAME', 68, True, 1),  // dl:ok large-magic-number@3079 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Str('TABLE_NAME', 68, True),  // dl:ok large-magic-number@8300 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Str('KIND', 10, True),
    Str('REF_TABLE', 68),  // dl:ok large-magic-number@0f40 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Str('REF_CONSTRAINT', 68),  // dl:ok large-magic-number@9139 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Str('UPDATE_RULE', 11),
    Str('DELETE_RULE', 11)]);
  if pVersion >= REPO_SCHEMA_VERSION_REGEN then
    Result.Columns := Result.Columns + [Txt(REPO_COL_CHECK_SOURCE), Str(REPO_COL_INDEX_NAME, TABLE_NAME_LEN),
      Small(REPO_COL_INDEX_DESCENDING)];
end;

function ConstraintColumnsTable: TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_CONSTRAINT_COLUMNS, '', [
    Str('CONSTRAINT_NAME', 68, True, 1),  // dl:ok large-magic-number@3079 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Col('POSITION', rckInteger, 0, True, '', 2),
    Str('COLUMN_NAME', 68, True)]);  // dl:ok large-magic-number@bb5d -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
end;

function GeneratorsTable(pVersion: Integer): TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_GENERATORS, '', [Str('GENERATOR_NAME', 68, True, 1)]);  // dl:ok large-magic-number@5823 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
  if pVersion >= REPO_SCHEMA_VERSION_REGEN then
    Result.Columns := Result.Columns + [Int(REPO_COL_INITIAL_VALUE), Int(REPO_COL_INCREMENT_BY), Txt(REPO_COL_DB_DESCRIPTION)];
end;

{ Schema 8: one row per stored table; views are not stored (Q-RG1 A). }
function TablesInfoTable: TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_TABLES_INFO, '', [
    Str('TABLE_NAME', TABLE_NAME_LEN, True, 1),
    Str('RELATION_KIND', RELATION_KIND_LEN, True),
    Txt('EXTERNAL_FILE'),
    Txt(REPO_COL_DB_DESCRIPTION),
    Str('OWNER_NAME', IDENT_LEN)]);
end;

{ Schema 8: an index that does not back a constraint (those are DL_CONSTRAINTS.INDEX_NAME). }
function IndicesTable: TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_INDICES, '', [
    Str(REPO_COL_INDEX_NAME, TABLE_NAME_LEN, True, 1),
    Str('TABLE_NAME', TABLE_NAME_LEN, True),
    Bool('UNIQUE_FLAG', '0'),
    Bool('DESCENDING', '0'),
    Txt('EXPRESSION_SOURCE'),
    Bool('INACTIVE', '0'),
    Txt(REPO_COL_DB_DESCRIPTION)]);
end;

{ Schema 8: the columns of every index, constraint-backing ones included; POSITION is 0-based as in Firebird. }
function IndexSegmentsTable: TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_INDEX_SEGMENTS, '', [
    Str(REPO_COL_INDEX_NAME, TABLE_NAME_LEN, True, 1),
    Col('POSITION', rckInteger, 0, True, '', 2),
    Str('COLUMN_NAME', TABLE_NAME_LEN, True)]);
end;

{ Schema 8, E2a: per-enum metadata; ENUMTYPE matches DL_ENUMVALUES.ENUMTYPE / DL_FIELDS_INFO.ENUMTYPE. }
function EnumTypesTable: TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_ENUM_TYPES, '', [
    Str('ENUMTYPE', IDENT_LEN, True, 1),
    Str('DELPHI_TYPE', IDENT_LEN),
    Str('STORAGE_TYPE', IDENT_LEN),
    Str('BYTE_ENCODING', ENUM_POLICY_LEN),
    Int('BYTE_OFFSET'),
    Int('VALID_MIN'),
    Int('VALID_MAX'),
    Int('UNDEFINED_VALUE'),
    Str('OUT_OF_RANGE', ENUM_POLICY_LEN),
    Str('FALLBACK_MEMBER', IDENT_LEN),
    Bool('LEGACY_HELPER', '0'),
    Txt('DOCUMENTATION')]);
end;

{ Schema 9 (TT-1): a dataset with no Firebird table; HOME_NAME is the TABLE_NAME of its DL_FIELDS_INFO rows. }
function DatasetHomesTable: TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_DATASET_HOMES, '', [
    Str(REPO_COL_HOME_NAME, TABLE_NAME_LEN, True, 1),
    Str(REPO_COL_FORM_NAME, COMPONENT_NAME_LEN, True),
    Str(REPO_COL_DATASET_NAME, COMPONENT_NAME_LEN, True),
    Str(REPO_COL_DATASET_CLASS, COMPONENT_NAME_LEN),
    Txt(REPO_COL_DFM_PATH),
    Str(REPO_COL_LINKED_FROM, COMPONENT_NAME_LEN),
    Txt(REPO_COL_FIELD_DEFS)]);
end;

{ Schema 10 (TT-RECON-ENG): the reconciled winner of one (field, property) and where it came from. }
function FieldProvenanceTable: TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_FIELD_PROVENANCE, '', [
    Str('TABLE_NAME', TABLE_NAME_LEN, True, 1),
    Str('FIELD_NAME', TABLE_NAME_LEN, True, 2),
    Str(REPO_COL_PROPERTY, TABLE_NAME_LEN, True, PROVENANCE_PK_PROPERTY),
    Txt(REPO_COL_PROV_VALUE),
    Str(REPO_COL_ORIGIN_KIND, ORIGIN_KIND_LEN, True),
    Str(REPO_COL_ORIGIN, CAPTION_LEN),
    Int(REPO_COL_VOTES),
    Int(REPO_COL_ALTERNATIVES),
    Str(REPO_COL_DECIDED_BY, ORIGIN_KIND_LEN, True),
    Str(REPO_COL_DECIDED_AT_UTC, UTC_STAMP_LEN, True),
    Txt(REPO_COL_PREVIOUS_VALUE),
    Str(REPO_COL_PLAN, PLAN_HASH_LEN)]);
end;

{ Schema 11 (TT-DFM-EVENTS): the whole handler body of one event of one grid view of one form. }
function GridViewEventsTable: TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_GRID_VIEW_EVENTS, '', [
    Str(REPO_COL_FORM_NAME, COMPONENT_NAME_LEN, True, 1),
    Str(REPO_COL_VIEW_NAME, COMPONENT_NAME_LEN, True, 2),
    Str(REPO_COL_EVENT_NAME, IDENT_LEN, True, VIEW_EVENTS_PK_EVENT),
    Str('TABLE_NAME', TABLE_NAME_LEN),
    Txt(REPO_COL_EVENT_CODE),
    Txt(REPO_COL_FORM_NAMES)]);
end;

{ Schema 12: what fills a dataset home a lookup field takes its values from; one row per place, POSITION 1-based. }
function DatasetOriginsTable: TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_DATASET_ORIGINS, '', [
    Str(REPO_COL_HOME_NAME, TABLE_NAME_LEN, True, 1),
    Col('POSITION', rckInteger, 0, True, '', 2),
    Str(REPO_COL_PATTERN, PATTERN_LEN, True),
    Str(REPO_COL_SOURCE_DATASET, ROUTINE_LEN),
    Txt(REPO_COL_SOURCE_TABLES),
    Txt(REPO_COL_SOURCE_SQL),
    Str(REPO_COL_FILL_UNIT, ROUTINE_LEN),
    Str(REPO_COL_FILL_ROUTINE, ROUTINE_LEN),
    Txt(REPO_COL_NOTE)]);
end;

{ Schema 13 (2.9): which side runs a stored event. The owner is a table, or the form of a grid view event. }
function EventSidesTable: TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_EVENT_SIDES, '', [
    Str(REPO_COL_OWNER_NAME, COMPONENT_NAME_LEN, True, 1),
    Str(REPO_COL_ITEM_NAME, COMPONENT_NAME_LEN, True, 2),
    Str(REPO_COL_SCOPE, IDENT_LEN, True, EVENT_SIDES_PK_SCOPE),
    Str(REPO_COL_EVENT_NAME, IDENT_LEN, True, EVENT_SIDES_PK_EVENT),
    Str(REPO_COL_SIDE, SIDE_LEN, True),
    Str(REPO_COL_SIDE_SOURCE, SIDE_LEN, True),
    Str(REPO_COL_REASON, ROUTINE_LEN)]);
end;

{ Schema 14 (2.9): the events of a dataset, bound to its table (or to the dataset home of one without a table). }
function DatasetEventsTable: TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_DATASET_EVENTS, '', [
    Str(REPO_COL_OWNER_NAME, COMPONENT_NAME_LEN, True, 1),
    Str(REPO_COL_EVENT_NAME, IDENT_LEN, True, 2),
    Txt(REPO_COL_EVENT_CODE),
    Txt(REPO_COL_FIELD_NAMES),
    Txt(REPO_COL_NOTE)]);
end;

function LayoutEventsTable: TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_LAYOUT_EVENTS, '', [
    Str('TABLE_NAME', 68, True, 1),  // dl:ok large-magic-number@fcb2 -- REVIEWED 2026-11-22 FR-SCHEMA: column width of a schema table definition, named by the column beside it
    Str('FIELD_NAME', 68, True, 2),  // dl:ok large-magic-number@b55c -- REVIEWED 2026-11-22 FR-SCHEMA: column width of a schema table definition, named by the column beside it
    Str('LAYOUT_TYPE', 40, True, 3),  // dl:ok large-magic-number@146b -- REVIEWED 2026-11-22 FR-SCHEMA: column width of a schema table definition, named by the column beside it
    Str('EVENT_NAME', 63, True, 4),  // dl:ok large-magic-number@9b9c -- REVIEWED 2026-11-22 FR-SCHEMA: column width of a schema table definition, named by the column beside it
    Txt('EVENT_CODE')]);
end;

function ExceptionsTable: TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_EXCEPTIONS, '', [
    Col('RULE_ID', rckString, 63, True, '', 1),  // dl:ok large-magic-number@a7be -- REVIEWED 2026-11-22 FR-SCHEMA: column width of a schema table definition, named by the column beside it
    Col('DATASET_KEY', rckString, 255, True, '''''', 2),
    Col('TABLE_NAME', rckString, 68, True, '''''', 3),  // dl:ok large-magic-number@c1a7 -- REVIEWED 2026-11-22 FR-SCHEMA: column width of a schema table definition, named by the column beside it
    Col('FIELD_NAME', rckString, 68, True, '''''', 4),  // dl:ok large-magic-number@c92f -- REVIEWED 2026-11-22 FR-SCHEMA: column width of a schema table definition, named by the column beside it
    Col('PROP', rckString, 63, True, '''''', 5),  // dl:ok large-magic-number@6727 -- REVIEWED 2026-11-22 FR-SCHEMA: column width of a schema table definition, named by the column beside it
    Str('REASON', 220, True)]);  // dl:ok large-magic-number@4ec3 -- REVIEWED 2026-11-22 FR-SCHEMA: column width of a schema table definition, named by the column beside it
end;

{ Design 2026-11-26-cross-table-fields 2.2: one N:1 step, child row to ONE parent row. }
function RelationsTable: TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_RELATIONS, '', [
    Str('RELATION_NAME', IDENT_LEN, True, 1),
    Str('CHILD_TABLE', TABLE_NAME_LEN, True),
    Str('PARENT_TABLE', TABLE_NAME_LEN, True),
    Str('SOURCE', SOURCE_LEN, True),
    Str('CONSTRAINT_NAME', TABLE_NAME_LEN),
    Str('PARENT_KEY', TABLE_NAME_LEN, True),
    Bool('IS_DEFAULT', '0')]);
end;

function RelationColumnsTable: TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_RELATION_COLUMNS, '', [
    Str('RELATION_NAME', IDENT_LEN, True, 1),
    Col('POSITION', rckInteger, 0, True, '', 2),
    Str('CHILD_COLUMN', TABLE_NAME_LEN, True),
    Str('PARENT_COLUMN', TABLE_NAME_LEN, True)]);
end;

function FieldInputsTable: TRepoTable;
begin
  Result := MakeTable(REPO_TABLE_FIELD_INPUTS, '', [
    Str('TABLE_NAME', TABLE_NAME_LEN, True, 1),
    Str('FIELD_NAME', TABLE_NAME_LEN, True, 2),
    Col('BINDING', rckString, BINDING_LEN, True, '''''', 3),
    Str('ALIAS', IDENT_LEN, True, 4),
    Col('PATH', rckString, PATH_LEN, True, '''''', 0),
    Str('TARGET_TABLE', TABLE_NAME_LEN, True)]);
end;

function DatasetsInfoTable(pVersion: Integer): TRepoTable;
begin
  Result := MakeTable('DL_DATASETS_INFO', 'FIB$DATASETS_INFO', [
    Col('DS_ID', rckInteger, 0, True, '', 1),
    Str('DESCRIPTION', 220),  // dl:ok large-magic-number@83e5 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Txt('SELECT_SQL'),
    Txt('UPDATE_SQL'),
    Txt('INSERT_SQL'),
    Txt('DELETE_SQL'),
    Txt('REFRESH_SQL'),
    Str('NAME_GENERATOR', 68),  // dl:ok large-magic-number@6a14 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Str('KEY_FIELD', 68),  // dl:ok large-magic-number@c652 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Str('UPDATE_TABLE_NAME', 68),  // dl:ok large-magic-number@84dd -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Bool('UPDATE_ONLY_MODIFIED_FIELDS', '1'),
    Txt('CONDITIONS')]);
  if pVersion >= REPO_SCHEMA_VERSION_REGEN then
    Result.Columns := Result.Columns + [Int(REPO_COL_FIB_VERSION)];
end;

function EnumValuesTable(pVersion: Integer): TRepoTable;
begin
  Result := MakeTable('DL_ENUMVALUES', 'FIB$ENUMVALUES', [
    Str('ENUMTYPE', 15, True, 1),
    Col('EORDER', rckInteger, 0, True, '', 2),
    Str('NAME', 20, True),
    Str('ESTRING', 50, True),
    Str('DOCUMENTATION', 220),  // dl:ok large-magic-number@7465 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Col('EVALUE', rckByte, 0, False, '0', 0)]);
  if pVersion >= REPO_SCHEMA_VERSION_REGEN then
    Result.Columns := Result.Columns + [Int(REPO_COL_ORDINAL), Str(REPO_COL_LEGACY_CODE, ENUM_CODE_LEN),
      Str(REPO_COL_ENUM_CAPTION, CAPTION_LEN), Small(REPO_COL_IS_FILLER)];
end;

function ErrorMessagesTable(pVersion: Integer): TRepoTable;
begin
  Result := MakeTable('DL_ERROR_MESSAGES', 'FIB$ERROR_MESSAGES', [
    Str('CONSTRAINT_NAME', 68, True, 1),  // dl:ok large-magic-number@3079 -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Str('MESSAGE_STRING', 220),  // dl:ok large-magic-number@cb9e -- REVIEWED 2026-12-23 SELFLZ24: width / precision / ordinal in a declarative column table; the column name on the same row is the meaning
    Col('CONSTR_TYPE', rckString, 15, True, '''UNIQUE''', 0)]);
  if pVersion >= REPO_SCHEMA_VERSION_REGEN then
    Result.Columns := Result.Columns + [Int(REPO_COL_FIB_VERSION)];
end;

function RepoTablesFor(pVersion: Integer): TArray<TRepoTable>;
begin
  if (pVersion < REPO_SCHEMA_MIN_VERSION) or (pVersion > REPO_SCHEMA_VERSION) then
    raise ERepoError.CreateFmt('Unknown repository schema version %d', [pVersion]);
  Result := [MetaTable, FieldsInfoTable(pVersion), DatasetsInfoTable(pVersion), EnumValuesTable(pVersion),
    ErrorMessagesTable(pVersion)];
  if pVersion >= VERSION_MODEL then
    Result := Result + [LayoutEventsTable, ExceptionsTable, DomainsTable(pVersion), ConstraintsTable(pVersion),
      ConstraintColumnsTable, GeneratorsTable(pVersion)];
  if pVersion >= VERSION_EVENT_COLUMNS then
    Result := Result + [GridColumnsTable(pVersion)];
  if pVersion >= VERSION_CROSS_TABLE then
    Result := Result + [RelationsTable, RelationColumnsTable, FieldInputsTable];
  if pVersion >= REPO_SCHEMA_VERSION_SLICE2 then
    Result := Result + [GridContainersTable];
  if pVersion >= REPO_SCHEMA_VERSION_REGEN then
    Result := Result + [TablesInfoTable, IndicesTable, IndexSegmentsTable, EnumTypesTable];
  if pVersion >= REPO_SCHEMA_VERSION_HOMES then
    Result := Result + [DatasetHomesTable];
  if pVersion >= REPO_SCHEMA_VERSION_PROVENANCE then
    Result := Result + [FieldProvenanceTable];
  if pVersion >= REPO_SCHEMA_VERSION_VIEW_EVENTS then
    Result := Result + [GridViewEventsTable];
  if pVersion >= REPO_SCHEMA_VERSION_ORIGINS then
    Result := Result + [DatasetOriginsTable];
  if pVersion >= REPO_SCHEMA_VERSION_EVENT_SIDES then
    Result := Result + [EventSidesTable];
  if pVersion >= REPO_SCHEMA_VERSION_DATASET_EVENTS then
    Result := Result + [DatasetEventsTable];
end;

function RepoTables: TArray<TRepoTable>;
begin
  Result := RepoTablesFor(REPO_SCHEMA_VERSION);
end;

function RepoSchemaVersion(pConnection: TFDConnection): Integer;
begin
  Result := pConnection.ExecSQLScalar('PRAGMA user_version');
end;

function TRepoTable.PkColumns: TArray<TRepoColumn>;
var
  List: TList<TRepoColumn>;
  ColItem: TRepoColumn;
  Order: Integer;
begin
  List := TList<TRepoColumn>.Create;
  try
    for Order := 1 to Length(Columns) do
      for ColItem in Columns do
        if ColItem.PkOrder = Order then
          List.Add(ColItem);
    Result := List.ToArray;
  finally
    List.Free;
  end;
end;

function TRepoTable.FindColumn(const pName: string; out pColumn: TRepoColumn): Boolean;
var
  ColItem: TRepoColumn;
begin
  Result := False;
  pColumn := Default(TRepoColumn);
  for ColItem in Columns do
    if SameText(ColItem.Name, pName) then
    begin
      pColumn := ColItem;
      Exit(True);
    end;
end;

function FindRepoTable(const pName: string; out pTable: TRepoTable): Boolean;
var
  Tab: TRepoTable;
begin
  Result := False;
  pTable := Default(TRepoTable);
  for Tab in RepoTables do
    if SameText(Tab.Name, pName) then
    begin
      pTable := Tab;
      Exit(True);
    end;
end;

function QuoteRepoIdent(const pName: string): string;
begin
  Result := '"' + pName.Replace('"', '""') + '"';
end;

function ColumnDdl(const pCol: TRepoColumn; pInlinePk: Boolean): string;
var
  Q: string;
begin
  Q := QuoteRepoIdent(pCol.Name);
  case pCol.Kind of
    rckString:   Result := Q + ' VARCHAR(' + IntToStr(pCol.MaxLen) + ')';
    rckInteger:  Result := Q + ' INTEGER';
    rckSmallint: Result := Q + ' SMALLINT';
    rckBoolean:  Result := Q + ' BOOLEAN';
    rckText:     Result := Q + ' TEXT';
  else
    Result := Q + ' SMALLINT';
  end;
  if pCol.NotNull then
    Result := Result + ' NOT NULL';
  if pInlinePk then
    Result := Result + ' PRIMARY KEY';
  if pCol.DefaultSql <> '' then
    Result := Result + ' DEFAULT ' + pCol.DefaultSql;
  if pCol.Kind = rckString then
    Result := Result + ' CHECK (length(' + Q + ') <= ' + IntToStr(pCol.MaxLen) + ')';
  if pCol.Kind = rckByte then
    Result := Result + ' CHECK (' + Q + ' BETWEEN 0 AND ' + IntToStr(MAX_BYTE) + ')';
end;

function RepoTableDdl(const pTable: TRepoTable): string;
var
  Pk: TArray<TRepoColumn>;
  InlineVal: Boolean;
  ColItem: TRepoColumn;
  Parts: TStringList;
  Keys: string;
  I: Integer;
begin
  Pk := pTable.PkColumns;
  InlineVal := (Length(Pk) = 1) and (Pk[0].Kind = rckInteger);
  Parts := TStringList.Create;
  try
    for ColItem in pTable.Columns do
      Parts.Add(ColumnDdl(ColItem, InlineVal and (ColItem.PkOrder = 1)));
    if (Length(Pk) > 0) and not InlineVal then
    begin
      Keys := '';
      for I := 0 to High(Pk) do
        Keys := Keys + (if I > 0 then ', ' else '') + QuoteRepoIdent(Pk[I].Name);
      Parts.Add('PRIMARY KEY (' + Keys + ')');
    end;
    Result := 'CREATE TABLE ' + QuoteRepoIdent(pTable.Name) + ' (' + sLineBreak + '  '
      + string.Join(',' + sLineBreak + '  ', Parts.ToStringArray) + sLineBreak + ')';
  finally
    Parts.Free;
  end;
end;

function DefaultRepoPath(const pProjectFile: string): string;
begin
  Result := TPath.Combine(TPath.Combine(ExtractFilePath(pProjectFile), REPO_FOLDER_NAME),
    TPath.GetFileNameWithoutExtension(pProjectFile) + REPO_FILE_EXT);
end;

function NewConnection(const pFileName, pOpenMode: string): TFDConnection;
begin
  Result := TFDConnection.Create(nil);
  try
    Result.LoginPrompt := False;
    Result.Params.Values['DriverID'] := 'SQLite';
    Result.Params.Values['Database'] := pFileName;
    Result.Params.Values['OpenMode'] := pOpenMode;
    Result.Params.Values['LockingMode'] := 'Normal';
    Result.Params.Values['Synchronous'] := 'Full';
    Result.Params.Values['ForeignKeys'] := 'On';
    Result.Params.Values['StringFormat'] := 'Unicode';
    Result.Connected := True;
  except
    Result.Free;
    raise;
  end;
end;

procedure CreateRepository(const pFileName: string; pVersion: Integer);
var
  Conn: TFDConnection;
  Tab: TRepoTable;
  Tables: TArray<TRepoTable>;
begin
  Tables := RepoTablesFor(pVersion);
  if TFile.Exists(pFileName) then
    raise ERepoError.CreateFmt('Repository already exists: %s', [pFileName]);
  CreateFolderIfMissing(ExtractFilePath(ExpandFileName(pFileName)));
  Conn := NewConnection(pFileName, 'CreateUTF8');
  try
    Conn.ExecSQL('PRAGMA application_id = ' + IntToStr(REPO_APPLICATION_ID));
    Conn.ExecSQL('PRAGMA user_version = ' + IntToStr(pVersion));
    Conn.ExecSQLScalar('PRAGMA journal_mode = DELETE');
    Conn.StartTransaction;
    try
      for Tab in Tables do
        Conn.ExecSQL(RepoTableDdl(Tab));
      SetRepoMeta(Conn, REPO_META_SCHEMA_VERSION, IntToStr(pVersion));
      Conn.Commit;
    except
      Conn.Rollback;
      raise;
    end;
  finally
    Conn.Free;
  end;
end;

procedure ValidateColumns(pConnection: TFDConnection; const pTable: TRepoTable);
var
  Q: TFDQuery;
  Seen: TStringList;
  ColItem: TRepoColumn;
  Name: string;
  NameField: TField;
begin
  Seen := TStringList.Create;
  Q := TFDQuery.Create(nil);
  try
    Seen.CaseSensitive := False;
    Q.Connection := pConnection;
    Q.Open('PRAGMA table_info(' + QuoteRepoIdent(pTable.Name) + ')');  // dl:ok path-traversal@de2f -- SQL text, not a path: the identifier goes through QuoteRepoIdent
    NameField := Q.FieldByName('name');
    while not Q.Eof do
    begin
      Name := NameField.AsString;
      Seen.Add(Name);
      if not pTable.FindColumn(Name, ColItem) then
        raise ERepoSchemaError.CreateFmt('Unexpected column %s.%s', [pTable.Name, Name]);
      Q.Next;
    end;
    if Seen.Count = 0 then
      raise ERepoSchemaError.CreateFmt('Missing table %s', [pTable.Name]);
    for ColItem in pTable.Columns do
      if Seen.IndexOf(ColItem.Name) < 0 then
        raise ERepoSchemaError.CreateFmt('Missing column %s.%s', [pTable.Name, ColItem.Name]);
  finally
    Q.Free;
    Seen.Free;
  end;
end;

procedure ValidateRepository(pConnection: TFDConnection);
var
  Id, Ver: Integer;
  Tab: TRepoTable;
begin
  Id := pConnection.ExecSQLScalar('PRAGMA application_id');
  if Id <> REPO_APPLICATION_ID then
    raise ERepoSchemaError.CreateFmt('Not a field repository: application_id is %d, expected %d',
      [Id, REPO_APPLICATION_ID]);
  Ver := pConnection.ExecSQLScalar('PRAGMA user_version');
  if Ver > REPO_SCHEMA_VERSION then
    raise ERepoSchemaError.CreateFmt('Unsupported repository schema: user_version is %d, expected %d..%d: a newer drag-lint wrote this ' +
      'repository; nothing was changed. Update this drag-lint, or take the schema back with the newer one: repo migrate --undo',
      [Ver, REPO_SCHEMA_MIN_VERSION, REPO_SCHEMA_VERSION]);
  if Ver < REPO_SCHEMA_MIN_VERSION then
    raise ERepoSchemaError.CreateFmt('Unsupported repository schema: user_version is %d, expected %d..%d',
      [Ver, REPO_SCHEMA_MIN_VERSION, REPO_SCHEMA_VERSION]);
  for Tab in RepoTablesFor(Ver) do
    ValidateColumns(pConnection, Tab);
end;

function OpenRepository(const pFileName: string; pReadOnly: Boolean): TFDConnection;
begin
  if not TFile.Exists(pFileName) then
    raise ERepoError.CreateFmt('Repository not found: %s', [pFileName]);
  Result := NewConnection(pFileName, if pReadOnly then 'ReadOnly' else 'ReadWrite');
  try
    // Repository text is byte-exact (trailing blanks are data): every dataset on this
    // connection inherits StrsTrim = False, so readers need not set it per query.
    Result.FormatOptions.StrsTrim := False;
    ValidateRepository(Result);
  except
    Result.Free;
    raise;
  end;
end;

function RepoRowCount(pConnection: TFDConnection; const pTableName: string): Integer;
var
  Tab: TRepoTable;
begin
  if not FindRepoTable(pTableName, Tab) then
    raise ERepoError.CreateFmt('Not a repository table: %s', [pTableName]);
  Result := pConnection.ExecSQLScalar('SELECT COUNT(*) FROM ' + QuoteRepoIdent(Tab.Name));
end;

function RepoIsEmpty(pConnection: TFDConnection): Boolean;
var
  Tab: TRepoTable;
begin
  Result := True;
  for Tab in RepoTablesFor(RepoSchemaVersion(pConnection)) do
    if (not MatchText(Tab.Name, SIDE_TABLES)) and (RepoRowCount(pConnection, Tab.Name) > 0) then
      Exit(False);
end;

procedure SetRepoMeta(pConnection: TFDConnection; const pKey, pValue: string);
begin
  ExecWide(pConnection, 'INSERT OR REPLACE INTO ' + QuoteRepoIdent(REPO_META_TABLE)
    + ' ("META_KEY", "META_VALUE") VALUES (:k, :v)', [pKey, pValue]);
end;

function GetRepoMeta(pConnection: TFDConnection; const pKey: string): string;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := pConnection;
    OpenWide(Q, 'SELECT "META_VALUE" FROM ' + QuoteRepoIdent(REPO_META_TABLE) + ' WHERE "META_KEY" = :k', [pKey]);
    Result := if Q.Eof then '' else Q.Fields[0].AsString;
  finally
    Q.Free;
  end;
end;

{ One row change per step; CountRepoRowChanges and MigrateRepoRows use the same conditions. }
function CountRows(pConn: TFDConnection; const pFromWhere: string): Integer;
begin
  Result := Integer(pConn.ExecSQLScalar(SELECT_COUNT + pFromWhere));
end;

function CountEvents(pConn: TFDConnection): Integer;
var
  VEvent: TFrEventColumn;
begin
  Result := 0;
  for VEvent in FR_EVENT_COLUMNS do
    if not VEvent.IsGrid then
      Inc(Result, CountRows(pConn, EVENTS_SQL + Format(WHERE_EVENT, [VEvent.Event])));
end;

procedure MoveEvents(pConn: TFDConnection);
var
  VEvent: TFrEventColumn;
begin
  for VEvent in FR_EVENT_COLUMNS do
    if not VEvent.IsGrid then
    begin
      pConn.ExecSQL(Format(MOVE_EVENT, [VEvent.Column, VEvent.Event]));
      pConn.ExecSQL(Format(DELETE_EVENT, [VEvent.Event]));
    end;
end;

function CountRepoRowChanges(pConnection: TFDConnection; pFrom: Integer): TRepoRowChanges;
begin
  Result := Default(TRepoRowChanges);
  Result.AlignmentRows := CountRows(pConnection, FIELDS_SQL + WHERE_ALIGNMENT);
  if pFrom < VERSION_MODEL then
    Result.CalcRows := CountRows(pConnection, FIELDS_SQL + WHERE_CALC)
  else if pFrom < VERSION_EVENT_COLUMNS then
    Result.EventRows := CountEvents(pConnection);
end;

procedure MigrateRepoRows(pConnection: TFDConnection; pFrom: Integer; pTo: Integer);
begin
  if pFrom < VERSION_MODEL then
    pConnection.ExecSQL('UPDATE ' + FIELDS_SQL + ' SET "FIELD_KIND" = 2' + WHERE_CALC)
  else if (pFrom < VERSION_EVENT_COLUMNS) and (pTo >= VERSION_EVENT_COLUMNS) then
    MoveEvents(pConnection);
  if pTo >= VERSION_EVENT_COLUMNS then
    pConnection.ExecSQL('UPDATE ' + FIELDS_SQL + ' SET "ALIGNMENT" = NULL' + WHERE_ALIGNMENT);
  SetRepoMeta(pConnection, REPO_META_SCHEMA_VERSION, IntToStr(pTo));
end;

end.
