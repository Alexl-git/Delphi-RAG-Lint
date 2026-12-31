# Field repository schema (schema 15)

Reference for the SQLite file of the field repository (`repo init` creates it; default `<project folder>\_DL-REPO\<project base name>.dlrepo`, or the file named with `--repo`; path resolution in [[field-repository]]). The layout is internal: read and write it with the `repo` verbs (CLI or MCP), not with your own SQL. What drag-lint promises about it and what it does not is in the Stability section of the README; this page only describes what is there. The same page for the project index database is [[Index-DB-Schema]]. How the verbs use the tables is in [[field-repository]].

* **Version.** `PRAGMA user_version` and `DL_META.schema_version` hold the schema number, 15 in 2.15 (`REPO_SCHEMA_VERSION` in `src\sql\DRagLint.FieldRepo.Schema.pas`). `repo migrate` raises an older file step by step (`repo migrate`; without `--apply` it prints the plan). The oldest file the engine opens is schema 1. `SQLite application_id` is `DLFR`.
* **What each version added.** 2 (1.53): `DL_FIELDS_INFO.CALC_BODY`, `DL_LAYOUT_EVENTS`, `DL_EXCEPTIONS` and the schema-fact tables. 3 (1.54): the event columns of `DL_FIELDS_INFO` and `DL_GRID_COLUMNS`. 4 (1.55): `DL_RELATIONS`, `DL_RELATION_COLUMNS`, `DL_FIELD_INPUTS`. 5 (1.56): editor and note columns. 6 (1.60): grid column caption, width, events, view class. 7 (1.61): `DL_GRID_CONTAINERS` and the layout columns. 8 (1.63): the regeneration facts (`DL_DOMAINS`, `DL_CONSTRAINTS`, ..., the schema-8 columns of `DL_FIELDS_INFO`). 9 (1.67): `DL_DATASET_HOMES`. 10 (1.69): `DL_FIELD_PROVENANCE`. 11 (1.69): `DL_GRID_VIEW_EVENTS`. 12 (2.0): `DL_DATASET_ORIGINS` and `DL_FIELDS_INFO.DESTTABLE` widened from 35 to 68 characters. 13 (2.9): `DL_EVENT_SIDES`. 14 (2.9): `DL_DATASET_EVENTS`. 15 (2.15): `DL_FIELDS_INFO.LONG_LABEL` and `SENSITIVE`.
* **Older and newer.** An engine refuses a file whose schema is newer than its own, writes nothing and says so. `repo migrate --undo --apply` takes a schema-15 file back to schema 14 for a drag-lint before 2.15. The step to a newer schema is always yours: no other command makes it.
* **Types.** TEXT columns hold UTF-8 text of any length; `VARCHAR(n)` is a TEXT with a length check (a longer value is refused); BOOLEAN is 0 / 1. Key columns are NOT NULL; `NULL` in any other column means "not stated". Names of tables and columns of the described database (Firebird) are stored in capitals.
* **Who fills what.** `repo init` creates every table empty. `repo import-fb`, `repo seed-fb` and `repo refresh-schema` fill the Firebird side (`DL_FIELDS_INFO`, `DL_DATASETS_INFO`, `DL_ERROR_MESSAGES`, `DL_ENUMVALUES` and the schema-8 tables). `repo read-dfm` and `repo read-grid` fill the form side (`DL_GRID_COLUMNS`, `DL_GRID_CONTAINERS`, `DL_GRID_VIEW_EVENTS`, `DL_LAYOUT_EVENTS`, `DL_FIELD_INPUTS`, `DL_RELATIONS`, `DL_DATASET_HOMES`, `DL_DATASET_ORIGINS`). `repo reconcile --apply` and `repo suggest-by-name --select` write `DL_FIELD_PROVENANCE`. `DL_EXCEPTIONS` rows are the lint exceptions described in [[field-repository]] (Lint exceptions). `DL_META` is written by every verb that stamps the file.

Tables, 26 in all. Every row below is `column | type | meaning`; the key of the table is named under its heading.

### DL_META
Key: `META_KEY`. Key / value facts about the file.

| column | type | meaning |
|---|---|---|
| META_KEY | VARCHAR(63) | key: `schema_version`, `schema_facts_complete` (value `8` after a capture stored every schema-8 fact), `visible_stated` (value `1`, 2.13.1: every VISIBLE of the file is a stated one, see DL_FIELDS_INFO), and others the verbs stamp |
| META_VALUE | VARCHAR(1000) | its value |

### DL_FIELDS_INFO
Key: `(TABLE_NAME, FIELD_NAME)`. One row per field: of a table, of a view, of a dataset home (a `@Form.Dataset` memory table) or an entry that is not a data field (see `FIELD_KIND`). The main table; most verbs read it.

| column | type | meaning |
|---|---|---|
| TABLE_NAME | VARCHAR(68) | table, view or dataset home the field belongs to |
| FIELD_NAME | VARCHAR(68) | field name |
| DISPLAY_LABEL | VARCHAR(40) | caption shown for the field |
| VISIBLE | BOOLEAN | shown in a grid by default (default 1). With `visible_stated` in DL_META, 0 means that a form or a person said so. Older files have 0 in rows nobody edited, and there a 0 is not taken for a statement; what to do there: [[repo-write-dfm]], "Visible in a repository older than 2.13.1" |
| DISPLAY_FORMAT | VARCHAR(20) | `DisplayFormat` |
| EDIT_FORMAT | VARCHAR(20) | `EditFormat` |
| TRIGGERED | BOOLEAN | the database fills the field by a trigger |
| DISPLAY_WIDTH | INTEGER | `DisplayWidth` |
| FIELD_AS_TYPE | VARCHAR(20) | the Pascal type the field is read as (`AsString`, `AsInteger`, ...) |
| VAR_TYPE | VARCHAR(20) | the Pascal variable type generated for it |
| BG_COLOR | BOOLEAN | the grid colours the background by a rule |
| FG_COLOR | BOOLEAN | the grid colours the text by a rule |
| ALIGNMENT | SMALLINT | `Alignment` (0 left, 1 right, 2 centre; NULL = default) |
| DEFAULTVAL | VARCHAR(50) | default value as the form states it |
| FIELD_SIZE | SMALLINT | `Size` of the TField |
| STRING_SIZE | SMALLINT | length of a string field |
| NULL_FLAG | SMALLINT | 1 = NOT NULL in the database |
| UNIQUE_FLAG | BOOLEAN | a unique constraint covers the field |
| FIELD_KIND | SMALLINT | what the row is: NULL / 1 data, 2 calc, 3 lookup, 4 internal-calc, 5 aggregate, 10 graphical (see [[field-repository]], Field kinds) |
| PRIMARY_KEY | BOOLEAN | part of the primary key |
| SEQUENCE_NAME | VARCHAR(35) | generator (sequence) that fills the key |
| CUSTOM_TYPE | BOOLEAN | the field uses a hand-written type |
| ISCALCULATED | BOOLEAN | equals "FIELD_KIND is 2 or 4" |
| ISLOOKUP | BOOLEAN | equals "FIELD_KIND is 3" |
| ISENUM | BOOLEAN | the field holds an enumeration (`ENUMTYPE` names it) |
| DESTTABLE | VARCHAR(68) | lookup: the lookup table, or the dataset home `@Form.Dataset` of a memory table (68 characters since schema 12) |
| SOURCEKEY | VARCHAR(35) | lookup: the key field(s) in this table |
| DESTKEY | VARCHAR(35) | lookup: the key in the lookup table (empty = its primary key) |
| DESTVALUE | VARCHAR(35) | lookup: the result field |
| DOC_SUMMARY | TEXT | generated `<summary>` text for the field |
| DOC_REMARKS | TEXT | generated `<remarks>` text |
| ENUMTYPE | VARCHAR(25) | enumeration type name (joins `DL_ENUMVALUES.ENUMTYPE`) |
| DOCUMENTATION | VARCHAR(220) | one-line documentation |
| LOADFIELD | VARCHAR(50) | the field a load reads |
| SAVEFIELD | VARCHAR(50) | the field a save writes |
| FIELD_TYPE | SMALLINT | Firebird type code of the column |
| FIELD_SUBTYPE | SMALLINT | Firebird sub type |
| FIELD_LENGTH | SMALLINT | length in bytes |
| FIELD_SCALE | SMALLINT | scale (negative as Firebird stores it) |
| UI_TAG | SMALLINT | tag of the generated control (default 0) |
| CALC_BODY | TEXT | Pascal body of a calc / internal-calc / aggregate field, `{{FIELD}}` macros |
| DOMAIN_NAME | VARCHAR(68) | the Firebird domain of the column |
| CHAR_LENGTH | INTEGER | length in characters |
| ONGETTEXT_BODY | TEXT | body of the `OnGetText` event |
| ONSETTEXT_BODY | TEXT | body of `OnSetText` |
| ONVALIDATE_BODY | TEXT | body of `OnValidate` |
| ONCHANGE_BODY | TEXT | body of `OnChange` |
| GRID_DISPLAYTEXT_BODY | TEXT | body of the grid column's `OnGetDisplayText` |
| GRID_DRAWCELL_BODY | TEXT | body of the grid column's custom draw event |
| NOTES | TEXT | free text, at most one machine-written lineage block |
| DERIVED_KIND | VARCHAR(10) | marker of a derived field; NULL or empty = not derived |
| UNBOUND_KIND | VARCHAR(10) | kind of an unbound column entry (`FIELD_KIND` 10): `graphic` or `text`; NULL reads as `graphic` |
| LOOKUP_DATASET | VARCHAR(128) | non-database lookup: the lookup dataset component as the form names it |
| LOOKUP_CACHE | SMALLINT | `LookupCache`: NULL not stated, 0 / 1 |
| FIELD_PROPS | TEXT | every other stated property of a field, `Name = Value` lines; for a column also `ClassName = <TField class>` when a FireDAC form states another class than FireDAC gives by default (2.14) |
| FIELD_POSITION | INTEGER | 0-based position of the column in its table (schema 8) |
| DEFAULT_SOURCE | TEXT | column-level DEFAULT text as Firebird gives it |
| COMPUTED_SOURCE | TEXT | COMPUTED BY text |
| IDENTITY_TYPE | SMALLINT | NULL none, 0 ALWAYS, 1 BY DEFAULT |
| IDENTITY_START | INTEGER | identity start value |
| IDENTITY_INCREMENT | INTEGER | identity increment |
| FIELD_PRECISION | SMALLINT | precision of an inline NUMERIC / DECIMAL |
| CHARSET | VARCHAR(63) | character set name |
| COLLATION | VARCHAR(63) | collation name |
| DB_DESCRIPTION | TEXT | `COMMENT ON` text |
| FIB_VERSION | INTEGER | version stamp of the source row, set by `repo import-fb` |
| LONG_LABEL | VARCHAR(220) | the long caption, longer than the 40 characters of `DISPLAY_LABEL`; optional, nothing falls back to it ([[repo-field-marks]], schema 15) |
| SENSITIVE | VARCHAR(20) | what the field says about a person or a business: `personal`, `health`, `financial`, `secret` or `other`; NULL = not marked (schema 15) |

### DL_DATASETS_INFO
Key: `DS_ID`. One row per dataset definition imported from the Firebird side (the SQL a dataset runs).

| column | type | meaning |
|---|---|---|
| DS_ID | INTEGER | dataset id |
| DESCRIPTION | VARCHAR(220) | description |
| SELECT_SQL | TEXT | select statement |
| UPDATE_SQL | TEXT | update statement |
| INSERT_SQL | TEXT | insert statement |
| DELETE_SQL | TEXT | delete statement |
| REFRESH_SQL | TEXT | refresh statement |
| NAME_GENERATOR | VARCHAR(68) | generator that numbers new rows |
| KEY_FIELD | VARCHAR(68) | key field |
| UPDATE_TABLE_NAME | VARCHAR(68) | table the updates go to |
| UPDATE_ONLY_MODIFIED_FIELDS | BOOLEAN | update changed fields only (default 1) |
| CONDITIONS | TEXT | extra conditions text |
| FIB_VERSION | INTEGER | version stamp of the source row |

### DL_ENUMVALUES
Key: `(ENUMTYPE, EORDER)`. The members of an enumeration.

| column | type | meaning |
|---|---|---|
| ENUMTYPE | VARCHAR(15) | enumeration type |
| EORDER | INTEGER | order of the member |
| NAME | VARCHAR(20) | member name |
| ESTRING | VARCHAR(50) | the text stored / shown for the member |
| DOCUMENTATION | VARCHAR(220) | documentation |
| EVALUE | SMALLINT | stored value, 0 to 255 |
| ORDINAL | INTEGER | Pascal ordinal when it differs from `EORDER` |
| LEGACY_CODE | VARCHAR(20) | code of the old storage format |
| CAPTION | VARCHAR(255) | caption shown to the user |
| IS_FILLER | SMALLINT | 1 = a filler member kept only for the numbering |

### DL_ENUM_TYPES
Key: `ENUMTYPE`. One row per enumeration type (schema 8): how it is declared and stored.

| column | type | meaning |
|---|---|---|
| ENUMTYPE | VARCHAR(63) | type name, joins `DL_ENUMVALUES` |
| DELPHI_TYPE | VARCHAR(63) | Pascal type name |
| STORAGE_TYPE | VARCHAR(63) | database storage type |
| BYTE_ENCODING | VARCHAR(20) | how the value is written to a byte stream |
| BYTE_OFFSET | INTEGER | offset added to the ordinal in a byte stream |
| VALID_MIN | INTEGER | lowest valid value |
| VALID_MAX | INTEGER | highest valid value |
| UNDEFINED_VALUE | INTEGER | the "not set" value |
| OUT_OF_RANGE | VARCHAR(20) | what a read does with a value out of range |
| FALLBACK_MEMBER | VARCHAR(63) | member used for such a value |
| LEGACY_HELPER | BOOLEAN | a helper for the old format is generated |
| DOCUMENTATION | TEXT | documentation |

### DL_ERROR_MESSAGES
Key: `CONSTRAINT_NAME`. The message a user sees for a violated constraint.

| column | type | meaning |
|---|---|---|
| CONSTRAINT_NAME | VARCHAR(68) | constraint (joins `DL_CONSTRAINTS`) |
| MESSAGE_STRING | VARCHAR(220) | the message |
| CONSTR_TYPE | VARCHAR(15) | `UNIQUE` (default), `FOREIGN KEY`, `CHECK`, ... |
| FIB_VERSION | INTEGER | version stamp of the source row |

### DL_LAYOUT_EVENTS
Key: `(TABLE_NAME, FIELD_NAME, LAYOUT_TYPE, EVENT_NAME)`. Event code of non-table layouts and of views (`FIELD_NAME` empty), including every event of a banded column.

| column | type | meaning |
|---|---|---|
| TABLE_NAME | VARCHAR(68) | table |
| FIELD_NAME | VARCHAR(68) | field; empty for a view event |
| LAYOUT_TYPE | VARCHAR(40) | the layout (view class or kind) the event belongs to |
| EVENT_NAME | VARCHAR(63) | event name |
| EVENT_CODE | TEXT | handler body |

### DL_EXCEPTIONS
Key: `(RULE_ID, DATASET_KEY, TABLE_NAME, FIELD_NAME, PROP)`. Lint exceptions: a finding the owner accepted.

| column | type | meaning |
|---|---|---|
| RULE_ID | VARCHAR(63) | rule the exception is for |
| DATASET_KEY | VARCHAR(255) | dataset (form and component) the exception covers; empty = any |
| TABLE_NAME | VARCHAR(68) | table; empty = any |
| FIELD_NAME | VARCHAR(68) | field; empty = any |
| PROP | VARCHAR(63) | property; empty = any |
| REASON | VARCHAR(220) | why it is accepted (required) |

### DL_DOMAINS
Key: `DOMAIN_NAME`. Firebird domains (schema 8).

| column | type | meaning |
|---|---|---|
| DOMAIN_NAME | VARCHAR(68) | domain |
| FIELD_TYPE | SMALLINT | Firebird type code |
| FIELD_SUBTYPE | SMALLINT | sub type |
| FIELD_LENGTH | SMALLINT | length in bytes |
| CHAR_LENGTH | INTEGER | length in characters |
| FIELD_SCALE | SMALLINT | scale |
| FIELD_PRECISION | SMALLINT | precision |
| NULL_FLAG | SMALLINT | 1 = NOT NULL |
| DEFAULT_SOURCE | TEXT | DEFAULT text |
| CHECK_SOURCE | TEXT | CHECK text |
| CHARSET | VARCHAR(63) | character set |
| COLLATION | VARCHAR(63) | collation |
| DB_DESCRIPTION | TEXT | `COMMENT ON` text |

### DL_CONSTRAINTS
Key: `CONSTRAINT_NAME`. Primary, unique, foreign key and check constraints (schema 8).

| column | type | meaning |
|---|---|---|
| CONSTRAINT_NAME | VARCHAR(68) | constraint |
| TABLE_NAME | VARCHAR(68) | table it is on |
| KIND | VARCHAR(10) | `PRIMARY KEY`, `UNIQUE`, `FOREIGN KEY`, `CHECK` |
| REF_TABLE | VARCHAR(68) | foreign key: the referenced table |
| REF_CONSTRAINT | VARCHAR(68) | foreign key: the referenced key constraint |
| UPDATE_RULE | VARCHAR(11) | `ON UPDATE` action |
| DELETE_RULE | VARCHAR(11) | `ON DELETE` action |
| CHECK_SOURCE | TEXT | CHECK text |
| INDEX_NAME | VARCHAR(68) | the index that backs it |
| INDEX_DESCENDING | SMALLINT | 1 = that index is descending |

### DL_CONSTRAINT_COLUMNS
Key: `(CONSTRAINT_NAME, POSITION)`. The columns of a constraint, in order.

| column | type | meaning |
|---|---|---|
| CONSTRAINT_NAME | VARCHAR(68) | constraint |
| POSITION | INTEGER | place in the key |
| COLUMN_NAME | VARCHAR(68) | column |

### DL_GENERATORS
Key: `GENERATOR_NAME`. Firebird generators (schema 8).

| column | type | meaning |
|---|---|---|
| GENERATOR_NAME | VARCHAR(68) | generator |
| INITIAL_VALUE | INTEGER | start value |
| INCREMENT_BY | INTEGER | step |
| DB_DESCRIPTION | TEXT | `COMMENT ON` text |

### DL_TABLES_INFO
Key: `TABLE_NAME`. One row per relation of the described database (schema 8).

| column | type | meaning |
|---|---|---|
| TABLE_NAME | VARCHAR(68) | relation |
| RELATION_KIND | VARCHAR(15) | `TABLE`, `VIEW`, ... |
| EXTERNAL_FILE | TEXT | file of an external table |
| DB_DESCRIPTION | TEXT | `COMMENT ON` text |
| OWNER_NAME | VARCHAR(63) | owner in the database |

### DL_INDICES
Key: `INDEX_NAME`. Indexes of the described database (schema 8).

| column | type | meaning |
|---|---|---|
| INDEX_NAME | VARCHAR(68) | index |
| TABLE_NAME | VARCHAR(68) | table |
| UNIQUE_FLAG | BOOLEAN | unique index |
| DESCENDING | BOOLEAN | descending index |
| EXPRESSION_SOURCE | TEXT | text of an expression index |
| INACTIVE | BOOLEAN | the index is switched off |
| DB_DESCRIPTION | TEXT | `COMMENT ON` text |

### DL_INDEX_SEGMENTS
Key: `(INDEX_NAME, POSITION)`. The columns of an index, in order.

| column | type | meaning |
|---|---|---|
| INDEX_NAME | VARCHAR(68) | index |
| POSITION | INTEGER | place in the index |
| COLUMN_NAME | VARCHAR(68) | column |

### DL_GRID_COLUMNS
Key: `(FORM_NAME, VIEW_NAME, COLUMN_NAME)`. One row per grid column of a form's view, in order.

| column | type | meaning |
|---|---|---|
| FORM_NAME | VARCHAR(128) | form (the DFM root) |
| VIEW_NAME | VARCHAR(128) | grid view component |
| COLUMN_NAME | VARCHAR(128) | column component |
| TABLE_NAME | VARCHAR(68) | table of the bound field; NULL for an unbound column |
| FIELD_NAME | VARCHAR(68) | bound field; NULL for an unbound column |
| COLUMN_INDEX | INTEGER | order of the column in the view |
| PROPERTIES_CLASS_NAME | VARCHAR(128) | class of the column's own editor (`Properties`); NULL = none |
| PROPERTIES | TEXT | the `Properties.*` lines of that editor |
| VIEW_CLASS | VARCHAR(128) | class of the view (`TcxGridDBTableView`, `TDBGrid`, ...) |
| CAPTION | VARCHAR(255) | column caption |
| WIDTH | INTEGER | column width |
| EVENT_NAMES | TEXT | the column's events as `Event=Handler` lines |
| CONTAINER_NAME | VARCHAR(128) | banded view: band key `Band<n>`; layout view: the layout group name |
| ROW_INDEX | INTEGER | position inside a band: row |
| COL_INDEX | INTEGER | position inside a band: column |
| LAYOUT | TEXT | every other placement line, `Name=Value` (banded: `LineCount`; layout: `AlignHorz`, `AlignVert`, `CaptionOptions.*`) |

### DL_GRID_CONTAINERS
Key: `(FORM_NAME, VIEW_NAME, CONTAINER_NAME)`. One row per band of a banded view or group of a layout view (schema 7).

| column | type | meaning |
|---|---|---|
| FORM_NAME | VARCHAR(128) | form |
| VIEW_NAME | VARCHAR(128) | view |
| CONTAINER_NAME | VARCHAR(128) | band key or group name |
| CONTAINER_KIND | VARCHAR(10) | `band` (of a banded view) or `group` (of a layout view) |
| CONTAINER_INDEX | INTEGER | order among the containers |
| PARENT_NAME | VARCHAR(128) | containing container; NULL = top level |
| CAPTION | VARCHAR(255) | caption |
| WIDTH | INTEGER | width |
| PROPERTIES | TEXT | other stated properties, `Name=Value` lines |

### DL_GRID_VIEW_EVENTS
Key: `(FORM_NAME, VIEW_NAME, EVENT_NAME)`. The whole handler of a VIEW event, not split per column (schema 11).

| column | type | meaning |
|---|---|---|
| FORM_NAME | VARCHAR(128) | form |
| VIEW_NAME | VARCHAR(128) | view |
| EVENT_NAME | VARCHAR(63) | event |
| TABLE_NAME | VARCHAR(68) | table the view shows; NULL = unknown |
| EVENT_CODE | TEXT | the handler body, word for word |
| FORM_NAMES | TEXT | names of the form and its unit the body uses, separated by a semicolon; NULL = none |

### DL_RELATIONS
Key: `RELATION_NAME`. One N:1 step from a child table to one parent table (schema 4).

| column | type | meaning |
|---|---|---|
| RELATION_NAME | VARCHAR(63) | name used in field input paths |
| CHILD_TABLE | VARCHAR(68) | the many side |
| PARENT_TABLE | VARCHAR(68) | the one side |
| SOURCE | VARCHAR(10) | where it comes from: `FK` a declared foreign key, `FORM` a join found in a form and confirmed, `HAND` added by hand |
| CONSTRAINT_NAME | VARCHAR(68) | the foreign key, when declared |
| PARENT_KEY | VARCHAR(68) | the key of the parent the pairs refer to |
| IS_DEFAULT | BOOLEAN | the step to use when several relations connect the same two tables |

### DL_RELATION_COLUMNS
Key: `(RELATION_NAME, POSITION)`. The column pairs of a relation.

| column | type | meaning |
|---|---|---|
| RELATION_NAME | VARCHAR(63) | relation |
| POSITION | INTEGER | place in the key |
| CHILD_COLUMN | VARCHAR(68) | column in the child table |
| PARENT_COLUMN | VARCHAR(68) | column in the parent table |

### DL_FIELD_INPUTS
Key: `(TABLE_NAME, FIELD_NAME, BINDING, ALIAS)`. The input aliases of a calc field (`{{ALIAS.FIELD}}`) and the relation path each follows (schema 4).

| column | type | meaning |
|---|---|---|
| TABLE_NAME | VARCHAR(68) | table of the calc field |
| FIELD_NAME | VARCHAR(68) | the calc field |
| BINDING | VARCHAR(160) | the binding the alias is declared in (empty = the field itself) |
| ALIAS | VARCHAR(63) | alias used in the body |
| PATH | VARCHAR(1000) | relation names the alias follows, separated by `.` |
| TARGET_TABLE | VARCHAR(68) | table at the end of the path |

### DL_DATASET_HOMES
Key: `HOME_NAME`. A dataset that is its own source of fields: a memory table or other dataset with no database table (schema 9). Its fields are `DL_FIELDS_INFO` rows whose `TABLE_NAME` is the `HOME_NAME`.

| column | type | meaning |
|---|---|---|
| HOME_NAME | VARCHAR(68) | `@` + form + `.` + dataset |
| FORM_NAME | VARCHAR(128) | the DFM root the dataset is in |
| DATASET_NAME | VARCHAR(128) | the dataset component |
| DATASET_CLASS | VARCHAR(128) | its class |
| DFM_PATH | TEXT | the DFM file, relative to the project folder |
| LINKED_FROM | VARCHAR(128) | the dataset its one `CopyDataSet` / `AttachedTo` link names; NULL = none |
| FIELD_DEFS | TEXT | the `FieldDefs` lines of a memory table as the DFM has them; NULL = none streamed |

### DL_DATASET_ORIGINS
Key: `(HOME_NAME, POSITION)`. One row per place that fills a dataset home (schema 12). The codes of `PATTERN` are in [[repo-lookup-caches]].

| column | type | meaning |
|---|---|---|
| HOME_NAME | VARCHAR(68) | the dataset home that is filled |
| POSITION | INTEGER | order of the origins of that home |
| PATTERN | VARCHAR(20) | how it is filled: `copy-dataset`, `data-assign`, `shared-data`, `stream`, `append-loop`, `append-rows`, `file`, `code-source`, `unknown` |
| SOURCE_DATASET | VARCHAR(255) | the dataset it is filled from |
| SOURCE_TABLES | TEXT | the database tables of that source, separated by a semicolon |
| SOURCE_SQL | TEXT | the SQL of that source |
| FILL_UNIT | VARCHAR(255) | unit of the routine that fills it |
| FILL_ROUTINE | VARCHAR(255) | the routine that fills it |
| NOTE | TEXT | why the source is unknown, or which caller or other dataset it was traced through |

### DL_EVENT_SIDES
Key: `(OWNER_NAME, ITEM_NAME, SCOPE, EVENT_NAME)`. One row per stored event: which side runs it (schema 13, [[repo-event-side]]). A `derived` row can be older than the event.

| column | type | meaning |
|---|---|---|
| OWNER_NAME | VARCHAR(128) | the table; for a grid view event the form |
| ITEM_NAME | VARCHAR(128) | the field; for a grid view event the view; empty for a dataset event |
| SCOPE | VARCHAR(63) | `Field`, the layout type of a `DL_LAYOUT_EVENTS` row, `View`, or `Dataset` |
| EVENT_NAME | VARCHAR(63) | the event; `OnCalcFields` for `CALC_BODY` |
| SIDE | VARCHAR(10) | `client`, `server` or `both` |
| SIDE_SOURCE | VARCHAR(10) | `derived` (by the rule) or `set` (by hand) |
| REASON | VARCHAR(255) | why the rule gave this side; empty for a side set by hand |

### DL_DATASET_EVENTS
Key: `(OWNER_NAME, EVENT_NAME)`. One row per event of a dataset with code: `BeforePost`, `OnNewRecord`, `OnFilterRecord`, ... (schema 14, [[repo-sync-events]]). `repo read-dfm` and `repo sync-events` fill it; a read never deletes a row.

| column | type | meaning |
|---|---|---|
| OWNER_NAME | VARCHAR(128) | the table; `@form.dataset` for a dataset without one table |
| EVENT_NAME | VARCHAR(63) | the event |
| EVENT_CODE | TEXT | the handler, `{{FIELD}}` for each field component; without one table the name is that of the dataset field, not of a column |
| FIELD_NAMES | TEXT | the fields the code touches, separated by a comma and a blank |
| NOTE | TEXT | why the owner is no table; empty when it is one |

### DL_FIELD_PROVENANCE
Key: `(TABLE_NAME, FIELD_NAME, PROPERTY)`. One row per reconciled field property: the winner `repo reconcile --apply` wrote, where it came from and who decided (schema 10). A row makes the repository the source of that property.

| column | type | meaning |
|---|---|---|
| TABLE_NAME | VARCHAR(68) | table |
| FIELD_NAME | VARCHAR(68) | field |
| PROPERTY | VARCHAR(68) | a `DL_FIELDS_INFO` column, or `FIELD_PROPS:<Name>` |
| VALUE | TEXT | the value written |
| ORIGIN_KIND | VARCHAR(12) | where it came from: `dataset`, `grid`, `control`, `owner`, `keep`; `name` = accepted from [[repo-suggest-by-name]] |
| ORIGIN | VARCHAR(255) | the origin text (form and component) |
| VOTES | INTEGER | how many sources agreed on the winner |
| ALTERNATIVES | INTEGER | how many other values were offered |
| DECIDED_BY | VARCHAR(12) | `owner`, `preselect` or `single` |
| DECIDED_AT_UTC | VARCHAR(24) | when, ISO 8601 UTC |
| PREVIOUS_VALUE | TEXT | the value before |
| PLAN | VARCHAR(40) | the report plan the pick answered |
