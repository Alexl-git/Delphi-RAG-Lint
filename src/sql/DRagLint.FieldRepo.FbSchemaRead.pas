unit DRagLint.FieldRepo.FbSchemaRead;

{ drag-lint 1.53 -- lane FR-SCHEMA: the schema model of a Firebird database (domains, columns, constraints,
  generators) and its LIVE reader (design 2026-11-22-field-repository-v2-design.md section 5).

  The result sets arrive as datasets (TFbSchemaSources), so the reader runs on TFDMemTable in the tests and on live
  queries (OpenFbSchemaSources) in the CLI. Firebird is only READ: the live queries run in a read-only transaction.
  The offline twin that fills the same model from a DDL file is DRagLint.FieldRepo.FbDdl.

  1.63 lane RG-MODEL.2: the schema-8 facts (contract C3, REGEN spec 2.1): column position, own default, COMPUTED BY,
  identity, precision, charset, collation, descriptions; CHECK text and backing index of a constraint; generator start
  and increment; three more result sets (tables, indices, index segments). Firebird 3 or later (RDB$IDENTITY_TYPE). }

interface

uses
  System.SysUtils,
  Data.DB,
  FireDAC.Comp.Client;

type
  /// <summary>One user domain (RDB$FIELDS row whose name is not RDB$-generated).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.FbDdl.TDdlParser.ParseCreateDomain (DRagLint.FieldRepo.FbDdl.pas), DRagLint.FieldRepo.FbSchemaRead.ReadDomains (DRagLint.FieldRepo.FbSchemaRead.pas), DRagLint.FieldRepo.ImportTextSize.ReadDomain (DRagLint.FieldRepo.ImportTextSize.pas), DRagLint.FieldRepo.RegenRepoRead.ReadDomains (DRagLint.FieldRepo.RegenRepoRead.pas), DRagLint.FieldRepo.RegenSql.FindDomain (DRagLint.FieldRepo.RegenSql.pas) (+24 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.FbDdl, DRagLint.FieldRepo.FbSchemaRead, DRagLint.FieldRepo.ImportTextSize, DRagLint.FieldRepo.RegenDdl, DRagLint.FieldRepo.RegenPlan, DRagLint.FieldRepo.RegenRepoRead, DRagLint.FieldRepo.RegenSql, DRagLint.FieldRepo.SchemaSeed</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFbDomain = record
    Name: string;
    FieldType: Integer;
    SubType: Integer;
    FieldLength: Integer;
    /// <summary>Declared character length; 0 when the type is not a character type.</summary>
    CharLength: Integer;
    Scale: Integer;
    Precision: Integer;
    NullFlag: Integer;
    DefaultSource: string;
    CheckSource: string;
    Charset: string;
    /// <summary>Schema 8: the COLLATE name; '' for the default collation of the charset.</summary>
    Collation: string;
    /// <summary>Schema 8: COMMENT ON DOMAIN text; '' when none.</summary>
    Description: string;
  end;

  /// <summary>Identity kind of a column (RDB$IDENTITY_TYPE: NULL, 0, 1).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.FbDdl.pas), declaration (DRagLint.FieldRepo.FbSchemaRead.pas), declaration (DRagLint.FieldRepo.SchemaSeed.pas), DRagLint.FieldRepo.FbSchemaRead.IdentityOf (DRagLint.FieldRepo.FbSchemaRead.pas), DRagLint.FieldRepo.SchemaSeed.IdentityTypeOf (DRagLint.FieldRepo.SchemaSeed.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFbIdentity = (fiNone, fiAlways, fiByDefault);

  /// <summary>One column of a user table.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.FbDdl.TDdlParser.ParseColumn (DRagLint.FieldRepo.FbDdl.pas), DRagLint.FieldRepo.FbSchemaRead.ReadColumns (DRagLint.FieldRepo.FbSchemaRead.pas), DRagLint.FieldRepo.ModuleImport.AddTable (DRagLint.FieldRepo.ModuleImport.pas), DRagLint.FieldRepo.RegenPlan.DomainTypeKey (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.FindColumn (DRagLint.FieldRepo.RegenPlan.pas) (+56 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.ColumnChanges, DRagLint.FieldRepo.FbDdl, DRagLint.FieldRepo.FbSchemaRead, DRagLint.FieldRepo.ImportTextSize, DRagLint.FieldRepo.ModuleImport, DRagLint.FieldRepo.RegenDdl, DRagLint.FieldRepo.RegenPlan, DRagLint.FieldRepo.RegenRepoRead, DRagLint.FieldRepo.RegenSql, DRagLint.FieldRepo.RegenVerifyFb, DRagLint.FieldRepo.SchemaSeed</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFbColumn = record
    TableName: string;
    ColumnName: string;
    /// <summary>The user domain the column is declared with; '' for an inline type.</summary>
    DomainName: string;
    FieldType: Integer;
    SubType: Integer;
    FieldLength: Integer;
    /// <summary>Declared character length; 0 when the type is not a character type.</summary>
    CharLength: Integer;
    Scale: Integer;
    NullFlag: Integer;
    /// <summary>The EFFECTIVE default: the column's own, else its domain's; Firebird's source text, e.g. 'DEFAULT 0';
    /// '' when none.</summary>
    DefaultSource: string;
    /// <summary>Schema 8: 0-based position in the table (RDB$FIELD_POSITION).</summary>
    Position: Integer;
    /// <summary>Schema 8: the column's OWN default text (a domain default is not repeated here); '' when none.</summary>
    OwnDefaultSource: string;
    /// <summary>Schema 8: COMPUTED BY / GENERATED ALWAYS AS source with its parentheses, e.g. '(A + B)'; '' when stored.</summary>
    ComputedSource: string;
    /// <summary>Schema 8: identity kind; fiNone for an ordinary column.</summary>
    Identity: TFbIdentity;
    /// <summary>Schema 8: START WITH of the identity (RDB$INITIAL_VALUE); 0 when no identity.</summary>
    IdentityStart: Int64;
    /// <summary>Schema 8: INCREMENT BY of the identity; 0 when no identity.</summary>
    IdentityIncrement: Int64;
    /// <summary>Schema 8: precision of a NUMERIC / DECIMAL (own or the domain's); 0 otherwise.</summary>
    Precision: Integer;
    /// <summary>Schema 8: character set name; '' for a non-character type, or offline when the DDL does not say.</summary>
    Charset: string;
    /// <summary>Schema 8: the column's COLLATE, else its domain's; '' for the default collation.</summary>
    Collation: string;
    /// <summary>Schema 8: COMMENT ON COLUMN text; '' when none.</summary>
    Description: string;
  end;

  /// <summary>One PRIMARY KEY / UNIQUE / FOREIGN KEY / CHECK constraint with its ordered columns.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.FbDdl.TDdlParser.AddForeignKey (DRagLint.FieldRepo.FbDdl.pas), DRagLint.FieldRepo.FbDdl.TDdlParser.AddKey (DRagLint.FieldRepo.FbDdl.pas), DRagLint.FieldRepo.FbSchemaRead.ReadConstraints (DRagLint.FieldRepo.FbSchemaRead.pas), DRagLint.FieldRepo.ModuleImport.AddTable (DRagLint.FieldRepo.ModuleImport.pas), DRagLint.FieldRepo.RegenRepoRead.ReadConstraints (DRagLint.FieldRepo.RegenRepoRead.pas) (+28 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.FbDdl, DRagLint.FieldRepo.FbSchemaRead, DRagLint.FieldRepo.ImportTextSize, DRagLint.FieldRepo.ModuleImport, DRagLint.FieldRepo.RegenDdl, DRagLint.FieldRepo.RegenPlan, DRagLint.FieldRepo.RegenRepoRead, DRagLint.FieldRepo.RegenSql, DRagLint.FieldRepo.RegenVerifyFb, DRagLint.FieldRepo.SchemaSeed</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFbConstraint = record
    Name: string;
    TableName: string;
    /// <summary>'PK', 'UNIQUE', 'FK' or 'CHECK'.</summary>
    Kind: string;
    RefTable: string;
    RefConstraint: string;
    UpdateRule: string;
    DeleteRule: string;
    /// <summary>Key columns in key order (position 1 first).</summary>
    Columns: TArray<string>;
    /// <summary>Schema 8: the CHECK text as Firebird keeps it, e.g. 'CHECK (A > 0)'; '' for the other kinds.</summary>
    CheckSource: string;
    /// <summary>Schema 8: the index backing a PK / UNIQUE / FK; '' for CHECK, or offline when Firebird picks the name.</summary>
    IndexName: string;
    /// <summary>Schema 8: True when the backing index is DESCENDING (USING DESC INDEX).</summary>
    IndexDescending: Boolean;
  end;

  /// <summary>Schema 8: one user sequence / generator with its creation options.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.FbDdl.pas) ?, DRagLint.FieldRepo.FbDdl.TDdlParser.Create (DRagLint.FieldRepo.FbDdl.pas) ?, DRagLint.FieldRepo.FbDdl.TDdlParser.ParseCreateSequence (DRagLint.FieldRepo.FbDdl.pas), DRagLint.FieldRepo.FbSchemaRead.ReadGenerators (DRagLint.FieldRepo.FbSchemaRead.pas), DRagLint.FieldRepo.RegenRepoRead.ReadGenerators (DRagLint.FieldRepo.RegenRepoRead.pas) (+14 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.FbDdl, DRagLint.FieldRepo.FbSchemaRead, DRagLint.FieldRepo.RegenDdl, DRagLint.FieldRepo.RegenPlan, DRagLint.FieldRepo.RegenRepoRead, DRagLint.FieldRepo.RegenSql, DRagLint.FieldRepo.SchemaSeed</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFbGenerator = record
    Name: string;
    /// <summary>START WITH (RDB$INITIAL_VALUE); Firebird 4 defaults to 1.</summary>
    InitialValue: Int64;
    /// <summary>INCREMENT BY (RDB$GENERATOR_INCREMENT); default 1.</summary>
    IncrementBy: Int64;
    /// <summary>COMMENT ON SEQUENCE / GENERATOR text; '' when none.</summary>
    Description: string;
  end;

  /// <summary>Schema 8: one stored table (views are not stored).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.FbDdl.pas) ?, DRagLint.FieldRepo.FbDdl.TDdlParser.ParseCreateTable (DRagLint.FieldRepo.FbDdl.pas), DRagLint.FieldRepo.FbSchemaRead.ReadTables (DRagLint.FieldRepo.FbSchemaRead.pas), DRagLint.FieldRepo.RegenPlan.FindTable (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenRepoRead.ReadTables (DRagLint.FieldRepo.RegenRepoRead.pas) (+22 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.FbDdl, DRagLint.FieldRepo.FbSchemaRead, DRagLint.FieldRepo.RegenDdl, DRagLint.FieldRepo.RegenPlan, DRagLint.FieldRepo.RegenRepoRead, DRagLint.FieldRepo.RegenSql, DRagLint.FieldRepo.RegenVerifyFb, DRagLint.FieldRepo.SchemaSeed</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFbTable = record
    Name: string;
    /// <summary>One of REPO_RELKIND_* ('persistent', 'external', 'gtt-preserve', 'gtt-delete').</summary>
    RelationKind: string;
    /// <summary>The EXTERNAL FILE name as declared; '' for any other kind.</summary>
    ExternalFile: string;
    /// <summary>COMMENT ON TABLE text; '' when none.</summary>
    Description: string;
    /// <summary>RDB$OWNER_NAME, report only; '' offline.</summary>
    OwnerName: string;
  end;

  /// <summary>Schema 8: one index that does not back a constraint.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.FbDdl.pas) ?, DRagLint.FieldRepo.FbDdl.TDdlParser.Create (DRagLint.FieldRepo.FbDdl.pas) ?, DRagLint.FieldRepo.FbDdl.TDdlParser.ParseCreateIndex (DRagLint.FieldRepo.FbDdl.pas), DRagLint.FieldRepo.FbSchemaRead.ReadIndices (DRagLint.FieldRepo.FbSchemaRead.pas), DRagLint.FieldRepo.RegenRepoRead.ReadIndices (DRagLint.FieldRepo.RegenRepoRead.pas) (+12 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.FbDdl, DRagLint.FieldRepo.FbSchemaRead, DRagLint.FieldRepo.RegenDdl, DRagLint.FieldRepo.RegenPlan, DRagLint.FieldRepo.RegenRepoRead, DRagLint.FieldRepo.RegenSql, DRagLint.FieldRepo.SchemaSeed</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFbIndex = record
    Name: string;
    TableName: string;
    Unique: Boolean;
    Descending: Boolean;
    /// <summary>True when the index is INACTIVE.</summary>
    Inactive: Boolean;
    /// <summary>COMPUTED BY source with its parentheses; '' for a column index.</summary>
    ExpressionSource: string;
    /// <summary>COMMENT ON INDEX text; '' when none.</summary>
    Description: string;
    /// <summary>Column names in segment order; empty for an expression index.</summary>
    Segments: TArray<string>;
  end;

  /// <summary>Everything the repository stores about a database's schema.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoSchema.ReadModel (DRagLint.CLI.RepoSchema.pas) ?, DRagLint.CLI.RepoSchema.SyncOnRepo (DRagLint.CLI.RepoSchema.pas) ?, DRagLint.FieldRepo.FbSchemaRead.ReadSchemaModel (DRagLint.FieldRepo.FbSchemaRead.pas), DRagLint.FieldRepo.RegenPlan.TPlanner.Create (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenRepoRead.ReadRepoSchemaModel (DRagLint.FieldRepo.RegenRepoRead.pas) (+77 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoSchema, DRagLint.FieldRepo.ColumnChanges, DRagLint.FieldRepo.FbDdl, DRagLint.FieldRepo.FbSchemaRead, DRagLint.FieldRepo.ModuleImport, DRagLint.FieldRepo.RegenBuildFb, DRagLint.FieldRepo.RegenDdl, DRagLint.FieldRepo.RegenPlan, DRagLint.FieldRepo.RegenRepoRead, DRagLint.FieldRepo.RegenSql, DRagLint.FieldRepo.RegenVerify, DRagLint.FieldRepo.RegenVerifyFb, DRagLint.FieldRepo.SchemaSeed</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFbSchemaModel = record
    /// <summary>'live' or 'ddl'.</summary>
    Source: string;
    /// <summary>The Database value of the connection, or the DDL file list; never a password.</summary>
    Database: string;
    Domains: TArray<TFbDomain>;
    Columns: TArray<TFbColumn>;
    Constraints: TArray<TFbConstraint>;
    /// <summary>Generator names, sorted (the 1.53 list; GeneratorFacts carries the same names with their options).</summary>
    Generators: TArray<string>;
    /// <summary>REPO_SCHEMA_VERSION_REGEN (8) when the reader captured every schema-8 fact below and on the records
    /// above; 0 when the source could not give them (then those fields are empty and nothing of schema 8 is written).</summary>
    FactsVersion: Integer;
    /// <summary>Schema 8: generators with their options, sorted by name.</summary>
    GeneratorFacts: TArray<TFbGenerator>;
    /// <summary>Schema 8: stored tables, sorted by name.</summary>
    Tables: TArray<TFbTable>;
    /// <summary>Schema 8: indices that back no constraint, sorted by name.</summary>
    Indices: TArray<TFbIndex>;
  end;

  /// <summary>The result sets the live reader consumes; column names in the ReadSchemaModel remarks.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.FbSchemaRead.pas) ?, DRagLint.CLI.RepoSchema.ReadModel (DRagLint.CLI.RepoSchema.pas) ?, DRagLint.FieldRepo.FbSchemaRead.FreeFbSchemaSources (DRagLint.FieldRepo.FbSchemaRead.pas) ?, DRagLint.FieldRepo.FbSchemaRead.OpenFbSchemaSources (DRagLint.FieldRepo.FbSchemaRead.pas), DRagLint.FieldRepo.FbSchemaRead.ReadSchemaModel (DRagLint.FieldRepo.FbSchemaRead.pas) ? (+1 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoSchema, DRagLint.FieldRepo.FbSchemaRead, DRagLint.FieldRepo.RegenVerifyFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFbSchemaSources = record
    Domains: TDataSet;
    Columns: TDataSet;
    Constraints: TDataSet;
    ConstraintColumns: TDataSet;
    Generators: TDataSet;
    /// <summary>Schema 8, optional: nil = a 1.53-shaped source without schema-8 facts.</summary>
    Tables: TDataSet;
    /// <summary>Schema 8, optional (see Tables).</summary>
    Indices: TDataSet;
    /// <summary>Schema 8, optional (see Tables).</summary>
    IndexSegments: TDataSet;
  end;

  /// <summary>Raised when a result set lacks a column the reader needs.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.FbSchemaRead.RequireColumns (DRagLint.FieldRepo.FbSchemaRead.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.FbSchemaRead</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EFbSchemaReadError = class(Exception);

/// <summary>Builds the schema model from the result sets.</summary>
/// <param name="pSources">Datasets with these columns. Domains: DOMAIN_NAME, FIELD_TYPE, FIELD_SUB_TYPE,
/// FIELD_LENGTH, CHAR_LENGTH, FIELD_SCALE, FIELD_PRECISION, NULL_FLAG, DEFAULT_SOURCE, CHECK_SOURCE, CHARSET.
/// Columns: TABLE_NAME, FIELD_NAME, DOMAIN_NAME, FIELD_TYPE, FIELD_SUB_TYPE, FIELD_LENGTH, CHARACTER_LEN,
/// FIELD_SCALE, NULL_FLAG, DEFAULT_SOURCE. Constraints: CONSTRAINT_NAME, TABLE_NAME, KIND, REF_TABLE,
/// REF_CONSTRAINT, UPDATE_RULE, DELETE_RULE. ConstraintColumns: CONSTRAINT_NAME, POSITION, COLUMN_NAME.
/// Generators: GENERATOR_NAME. Schema 8 (only when Tables, Indices and IndexSegments are all assigned): Domains +
/// COLLATE_NAME, DESCRIPTION; Columns + FIELD_POSITION, OWN_DEFAULT_SOURCE, COMPUTED_SOURCE, IDENTITY_TYPE,
/// IDENTITY_START, IDENTITY_INCREMENT, FIELD_PRECISION, CHARSET, COLLATE_NAME, DESCRIPTION; Constraints + CHECK_SOURCE,
/// INDEX_NAME, INDEX_TYPE; Generators + INITIAL_VALUE, INCREMENT_BY, DESCRIPTION; Tables: TABLE_NAME, RELATION_TYPE,
/// EXTERNAL_FILE, DESCRIPTION, OWNER_NAME; Indices: INDEX_NAME, TABLE_NAME, UNIQUE_FLAG, INDEX_TYPE, EXPRESSION_SOURCE,
/// INACTIVE, DESCRIPTION; IndexSegments: INDEX_NAME, POSITION, COLUMN_NAME.</param>
/// <param name="pSource">The Source value to stamp ('live').</param>
/// <param name="pDatabase">The Database value to stamp; the caller strips any password.</param>
/// <returns>The model, every list sorted by name (columns by table then name) so the result is deterministic;
/// FactsVersion 8 when the three schema-8 sets were given, else 0.</returns>
/// <exception cref="EFbSchemaReadError">A dataset is nil or lacks a named column (a schema-8 column when the schema-8
/// sets are given).</exception>
/// <remarks>
/// Names are trimmed (RDB$ names are CHAR-padded); *_SOURCE text is trimmed. Datasets are read once, front
/// to back. RELATION_TYPE 2 / 4 / 5 map to external / gtt-preserve / gtt-delete, anything else to persistent (external
/// when EXTERNAL_FILE is set); INDEX_TYPE 1 = descending; INACTIVE &lt;&gt; 0 = inactive.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoSchema.ReadModel (DRagLint.CLI.RepoSchema.pas), DRagLint.FieldRepo.RegenVerifyFb.ReadSchema (DRagLint.FieldRepo.RegenVerifyFb.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.FbSchemaRead.ReadColumns, DRagLint.FieldRepo.FbSchemaRead.ReadConstraints, DRagLint.FieldRepo.FbSchemaRead.ReadDomains, DRagLint.FieldRepo.FbSchemaRead.ReadGenerators, DRagLint.FieldRepo.FbSchemaRead.ReadIndices, DRagLint.FieldRepo.FbSchemaRead.ReadTables, DRagLint.FieldRepo.FbSchemaRead.SortSchemaModel</para>
/// <para>Returns: Default(TFbSchemaModel)</para>
/// <seealso cref="DRagLint.FieldRepo.FbSchemaRead.ReadColumns"/>
/// <seealso cref="DRagLint.FieldRepo.FbSchemaRead.ReadConstraints"/>
/// <seealso cref="DRagLint.FieldRepo.FbSchemaRead.ReadDomains"/>
/// <seealso cref="DRagLint.FieldRepo.FbSchemaRead.ReadGenerators"/>
/// <seealso cref="DRagLint.FieldRepo.FbSchemaRead.ReadIndices"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadSchemaModel(const pSources: TFbSchemaSources; const pSource, pDatabase: string): TFbSchemaModel;

/// <summary>Sorts every list of a model by name (columns by table, then name) so two reads of the same schema compare equal.</summary>
/// <param name="pModel">The model to sort in place.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.FbDdl.TDdlParser.Result (DRagLint.FieldRepo.FbDdl.pas), DRagLint.FieldRepo.FbSchemaRead.ReadSchemaModel (DRagLint.FieldRepo.FbSchemaRead.pas), DRagLint.FieldRepo.RegenPlan.TPlanner.TakeObjects (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenRepoRead.ReadRepoSchemaModel (DRagLint.FieldRepo.RegenRepoRead.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.FbSchemaRead.TByName.Sort, System.Generics.Collections.TArray.Sort/1, System.Generics.Collections.TArray.Sort/2, System.SysUtils.CompareStr/2</para>
/// <seealso cref="DRagLint.FieldRepo.FbSchemaRead.TByName.Sort"/>
/// <seealso cref="System.Generics.Collections.TArray.Sort"/>
/// <seealso cref="System.SysUtils.CompareStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure SortSchemaModel(var pModel: TFbSchemaModel);

/// <summary>The Database value of a FireDAC-style connection string: the only part of it that is ever stored.</summary>
/// <param name="pConnection">'Database=..;User_Name=..;Password=..' pairs separated by ';'.</param>
/// <returns>The Database value, trimmed; '' when the string has none. User, password and every other pair are dropped.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoSchema.ReadModel (DRagLint.CLI.RepoSchema.pas)</para>
/// <para>Calls: Copy, Pos, System.SysUtils.SameText/2, System.SysUtils.Trim, System.SysUtils.TStringHelper.Split/2</para>
/// <para>Returns: ''; Trim(Copy(VPair, VEq + 1, MaxInt))</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DatabaseOfConnection(const pConnection: string): string;

/// <summary>Opens the eight result sets (five 1.53 ones plus the three schema-8 ones) on a live Firebird connection,
/// read only.</summary>
/// <param name="pFb">An open Firebird 3+ connection; its transaction is switched to read only.</param>
/// <returns>Open, fully fetched datasets; release with FreeFbSchemaSources.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoSchema.ReadModel (DRagLint.CLI.RepoSchema.pas), DRagLint.FieldRepo.RegenVerifyFb.ReadSchema (DRagLint.FieldRepo.RegenVerifyFb.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.FbSchemaRead.FreeFbSchemaSources, DRagLint.FieldRepo.FbSchemaRead.OpenFbSchemaSources.OpenQuery</para>
/// <para>Returns: Default(TFbSchemaSources)</para>
/// <para>Catches: Exception (re-raise)</para>
/// <seealso cref="DRagLint.FieldRepo.FbSchemaRead.FreeFbSchemaSources"/>
/// <seealso cref="DRagLint.FieldRepo.FbSchemaRead.OpenFbSchemaSources.OpenQuery"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OpenFbSchemaSources(pFb: TFDConnection): TFbSchemaSources;

/// <summary>Frees the datasets of a TFbSchemaSources.</summary>
/// <param name="pSources">The record to release; its fields are nil afterwards.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoSchema.ReadModel (DRagLint.CLI.RepoSchema.pas), DRagLint.FieldRepo.FbSchemaRead.OpenFbSchemaSources (DRagLint.FieldRepo.FbSchemaRead.pas), DRagLint.FieldRepo.RegenVerifyFb.ReadSchema (DRagLint.FieldRepo.RegenVerifyFb.pas)</para>
/// <para>Calls: System.SysUtils.FreeAndNil</para>
/// <seealso cref="System.SysUtils.FreeAndNil"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure FreeFbSchemaSources(var pSources: TFbSchemaSources);

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  FireDAC.Stan.Option,
  DRagLint.FieldRepo.Schema;  // dl:ok uses-global-census@7cd7 -- the REPO_* schema-8 vocabulary consts of FieldRepo.Schema are the one source of the values the live reader stores

const
  { RDB$RELATION_TYPE values (Firebird 3+) and RDB$INDEX_TYPE / RDB$IDENTITY_TYPE codes }
  FB_RELTYPE_EXTERNAL = 2;
  FB_RELTYPE_GTT_PRESERVE = 4;
  FB_RELTYPE_GTT_DELETE = 5;
  FB_INDEX_DESCENDING = 1;
  FB_IDENTITY_ALWAYS = 0;
  FB_IDENTITY_BY_DEFAULT = 1;
  SQL_USER_TABLE =
    'R.RDB$VIEW_BLR IS NULL AND (R.RDB$SYSTEM_FLAG IS NULL OR R.RDB$SYSTEM_FLAG = 0)';
  SQL_NOT_CONSTRAINT_INDEX =
    'NOT EXISTS (SELECT 1 FROM RDB$RELATION_CONSTRAINTS RC WHERE RC.RDB$INDEX_NAME = I.RDB$INDEX_NAME)';
  { a collation id 0 is the charset's default collation: stored as NULL, like a DDL without COLLATE }
  SQL_DOMAINS =
    'SELECT TRIM(F.RDB$FIELD_NAME) AS DOMAIN_NAME, F.RDB$FIELD_TYPE AS FIELD_TYPE, ' +
    'F.RDB$FIELD_SUB_TYPE AS FIELD_SUB_TYPE, F.RDB$FIELD_LENGTH AS FIELD_LENGTH, ' +
    'F.RDB$CHARACTER_LENGTH AS "CHAR_LENGTH", F.RDB$FIELD_SCALE AS FIELD_SCALE, ' +
    'F.RDB$FIELD_PRECISION AS FIELD_PRECISION, F.RDB$NULL_FLAG AS NULL_FLAG, ' +
    'F.RDB$DEFAULT_SOURCE AS DEFAULT_SOURCE, F.RDB$VALIDATION_SOURCE AS CHECK_SOURCE, ' +
    'TRIM(CS.RDB$CHARACTER_SET_NAME) AS CHARSET, TRIM(CO.RDB$COLLATION_NAME) AS COLLATE_NAME, ' +
    'F.RDB$DESCRIPTION AS DESCRIPTION ' +
    'FROM RDB$FIELDS F LEFT JOIN RDB$CHARACTER_SETS CS ON CS.RDB$CHARACTER_SET_ID = F.RDB$CHARACTER_SET_ID ' +
    'LEFT JOIN RDB$COLLATIONS CO ON CO.RDB$CHARACTER_SET_ID = F.RDB$CHARACTER_SET_ID ' +
    'AND CO.RDB$COLLATION_ID = F.RDB$COLLATION_ID AND F.RDB$COLLATION_ID <> 0 ' +
    'WHERE F.RDB$FIELD_NAME NOT STARTING WITH ''RDB$'' AND (F.RDB$SYSTEM_FLAG IS NULL OR F.RDB$SYSTEM_FLAG = 0) ' +
    'ORDER BY 1';
  { identical column list to the TableTools field query (DRagLint.FieldRepo.SchemaSeed), plus DOMAIN_NAME and the
    schema-8 facts }
  SQL_COLUMNS =
    'SELECT TRIM(F.RDB$RELATION_NAME) AS TABLE_NAME, TRIM(F.RDB$FIELD_NAME) AS FIELD_NAME, ' +
    'CASE WHEN F.RDB$FIELD_SOURCE STARTING WITH ''RDB$'' THEN '''' ELSE TRIM(F.RDB$FIELD_SOURCE) END AS DOMAIN_NAME, ' +
    'COALESCE(F.RDB$DEFAULT_SOURCE, L.RDB$DEFAULT_SOURCE) AS DEFAULT_SOURCE, L.RDB$FIELD_LENGTH AS FIELD_LENGTH, ' +
    'L.RDB$FIELD_TYPE AS FIELD_TYPE, L.RDB$FIELD_SUB_TYPE AS FIELD_SUB_TYPE, ' +
    'CASE WHEN F.RDB$NULL_FLAG = 1 OR L.RDB$NULL_FLAG = 1 THEN 1 ELSE 0 END AS NULL_FLAG, L.RDB$CHARACTER_LENGTH AS CHARACTER_LEN, ' +
    'L.RDB$FIELD_SCALE AS FIELD_SCALE, F.RDB$FIELD_POSITION AS FIELD_POSITION, ' +
    'F.RDB$DEFAULT_SOURCE AS OWN_DEFAULT_SOURCE, L.RDB$COMPUTED_SOURCE AS COMPUTED_SOURCE, ' +
    'F.RDB$IDENTITY_TYPE AS IDENTITY_TYPE, G.RDB$INITIAL_VALUE AS IDENTITY_START, ' +
    'G.RDB$GENERATOR_INCREMENT AS IDENTITY_INCREMENT, L.RDB$FIELD_PRECISION AS FIELD_PRECISION, ' +
    'TRIM(CS.RDB$CHARACTER_SET_NAME) AS CHARSET, TRIM(CO.RDB$COLLATION_NAME) AS COLLATE_NAME, ' +
    'F.RDB$DESCRIPTION AS DESCRIPTION ' +
    'FROM RDB$RELATION_FIELDS F ' +
    'INNER JOIN RDB$RELATIONS R ON F.RDB$RELATION_NAME = R.RDB$RELATION_NAME AND ' + SQL_USER_TABLE + ' ' +
    'INNER JOIN RDB$FIELDS L ON L.RDB$FIELD_NAME = F.RDB$FIELD_SOURCE ' +
    'LEFT JOIN RDB$GENERATORS G ON G.RDB$GENERATOR_NAME = F.RDB$GENERATOR_NAME ' +
    'LEFT JOIN RDB$CHARACTER_SETS CS ON CS.RDB$CHARACTER_SET_ID = L.RDB$CHARACTER_SET_ID ' +
    'LEFT JOIN RDB$COLLATIONS CO ON CO.RDB$CHARACTER_SET_ID = L.RDB$CHARACTER_SET_ID ' +
    'AND CO.RDB$COLLATION_ID = COALESCE(F.RDB$COLLATION_ID, L.RDB$COLLATION_ID) ' +
    'AND COALESCE(F.RDB$COLLATION_ID, L.RDB$COLLATION_ID) <> 0 ' +
    'ORDER BY 1, F.RDB$FIELD_POSITION';
  SQL_CONSTRAINTS =
    'SELECT TRIM(RC.RDB$CONSTRAINT_NAME) AS CONSTRAINT_NAME, TRIM(RC.RDB$RELATION_NAME) AS TABLE_NAME, ' +
    'CASE RC.RDB$CONSTRAINT_TYPE WHEN ''PRIMARY KEY'' THEN ''PK'' WHEN ''UNIQUE'' THEN ''UNIQUE'' ' +
    'WHEN ''FOREIGN KEY'' THEN ''FK'' ELSE ''CHECK'' END AS KIND, ' +
    '(SELECT TRIM(U.RDB$RELATION_NAME) FROM RDB$RELATION_CONSTRAINTS U ' +
    'WHERE U.RDB$CONSTRAINT_NAME = RF.RDB$CONST_NAME_UQ) AS REF_TABLE, ' +
    'TRIM(RF.RDB$CONST_NAME_UQ) AS REF_CONSTRAINT, TRIM(RF.RDB$UPDATE_RULE) AS UPDATE_RULE, ' +
    'TRIM(RF.RDB$DELETE_RULE) AS DELETE_RULE, ' +
    '(SELECT FIRST 1 T.RDB$TRIGGER_SOURCE FROM RDB$CHECK_CONSTRAINTS CC ' +
    'INNER JOIN RDB$TRIGGERS T ON T.RDB$TRIGGER_NAME = CC.RDB$TRIGGER_NAME ' +
    'WHERE CC.RDB$CONSTRAINT_NAME = RC.RDB$CONSTRAINT_NAME AND RC.RDB$CONSTRAINT_TYPE = ''CHECK'') AS CHECK_SOURCE, ' +
    'TRIM(RC.RDB$INDEX_NAME) AS INDEX_NAME, ' +
    '(SELECT I.RDB$INDEX_TYPE FROM RDB$INDICES I WHERE I.RDB$INDEX_NAME = RC.RDB$INDEX_NAME) AS INDEX_TYPE ' +
    'FROM RDB$RELATION_CONSTRAINTS RC ' +
    'LEFT JOIN RDB$REF_CONSTRAINTS RF ON RF.RDB$CONSTRAINT_NAME = RC.RDB$CONSTRAINT_NAME ' +
    'WHERE RC.RDB$CONSTRAINT_TYPE IN (''PRIMARY KEY'', ''UNIQUE'', ''FOREIGN KEY'', ''CHECK'') ' +
    'AND RC.RDB$RELATION_NAME NOT STARTING WITH ''RDB$'' AND RC.RDB$RELATION_NAME NOT STARTING WITH ''MON$'' ' +
    'AND RC.RDB$RELATION_NAME NOT STARTING WITH ''SEC$'' ORDER BY 1';
  SQL_CONSTRAINT_COLUMNS =
    'SELECT TRIM(RC.RDB$CONSTRAINT_NAME) AS CONSTRAINT_NAME, SG.RDB$FIELD_POSITION + 1 AS "POSITION", ' +
    'TRIM(SG.RDB$FIELD_NAME) AS COLUMN_NAME ' +
    'FROM RDB$RELATION_CONSTRAINTS RC INNER JOIN RDB$INDEX_SEGMENTS SG ON SG.RDB$INDEX_NAME = RC.RDB$INDEX_NAME ' +
    'WHERE RC.RDB$CONSTRAINT_TYPE IN (''PRIMARY KEY'', ''UNIQUE'', ''FOREIGN KEY'') ORDER BY 1, 2';
  SQL_GENERATORS =
    'SELECT TRIM(RDB$GENERATOR_NAME) AS GENERATOR_NAME, RDB$INITIAL_VALUE AS INITIAL_VALUE, ' +
    'RDB$GENERATOR_INCREMENT AS INCREMENT_BY, RDB$DESCRIPTION AS DESCRIPTION FROM RDB$GENERATORS ' +
    'WHERE RDB$SYSTEM_FLAG IS NULL OR RDB$SYSTEM_FLAG = 0 ORDER BY 1';
  SQL_TABLES =
    'SELECT TRIM(R.RDB$RELATION_NAME) AS TABLE_NAME, R.RDB$RELATION_TYPE AS RELATION_TYPE, ' +
    'R.RDB$EXTERNAL_FILE AS EXTERNAL_FILE, R.RDB$DESCRIPTION AS DESCRIPTION, TRIM(R.RDB$OWNER_NAME) AS OWNER_NAME ' +
    'FROM RDB$RELATIONS R WHERE ' + SQL_USER_TABLE + ' ORDER BY 1';
  SQL_INDICES =
    'SELECT TRIM(I.RDB$INDEX_NAME) AS INDEX_NAME, TRIM(I.RDB$RELATION_NAME) AS TABLE_NAME, ' +
    'I.RDB$UNIQUE_FLAG AS UNIQUE_FLAG, I.RDB$INDEX_TYPE AS INDEX_TYPE, I.RDB$EXPRESSION_SOURCE AS EXPRESSION_SOURCE, ' +
    'I.RDB$INDEX_INACTIVE AS INACTIVE, I.RDB$DESCRIPTION AS DESCRIPTION ' +
    'FROM RDB$INDICES I INNER JOIN RDB$RELATIONS R ON R.RDB$RELATION_NAME = I.RDB$RELATION_NAME AND ' + SQL_USER_TABLE +
    ' WHERE ' + SQL_NOT_CONSTRAINT_INDEX + ' ORDER BY 1';
  SQL_INDEX_SEGMENTS =
    'SELECT TRIM(SG.RDB$INDEX_NAME) AS INDEX_NAME, SG.RDB$FIELD_POSITION AS "POSITION", ' +
    'TRIM(SG.RDB$FIELD_NAME) AS COLUMN_NAME ' +
    'FROM RDB$INDEX_SEGMENTS SG INNER JOIN RDB$INDICES I ON I.RDB$INDEX_NAME = SG.RDB$INDEX_NAME ' +
    'INNER JOIN RDB$RELATIONS R ON R.RDB$RELATION_NAME = I.RDB$RELATION_NAME AND ' + SQL_USER_TABLE +
    ' WHERE ' + SQL_NOT_CONSTRAINT_INDEX + ' ORDER BY 1, 2';

type
  TKeyColumn = record
    Position: Integer;
    Name: string;
  end;

procedure RequireColumns(pData: TDataSet; const pRole: string; const pNames: array of string);
var
  VMissing, VName: string;
begin
  if pData = nil then
    raise EFbSchemaReadError.CreateFmt('Schema source %s is missing', [pRole]);
  VMissing := '';
  for VName in pNames do
    if pData.FindField(VName) = nil then
      VMissing := VMissing + (if VMissing = '' then '' else ', ') + VName;
  if VMissing <> '' then
    raise EFbSchemaReadError.CreateFmt('Schema source %s lacks column(s): %s', [pRole, VMissing]);
end;

function Txt(pField: TField): string;
begin
  Result := Trim(pField.AsString);
end;

function Num(pField: TField): Integer;
begin
  Result := pField.AsInteger;
end;

{ a schema-8 column: the field when the source carries the facts, nil otherwise (reads as '' / 0 / False) }
function Fact(pData: TDataSet; pFacts: Boolean; const pName: string): TField;
begin
  Result := if pFacts then pData.FieldByName(pName) else nil;
end;

function FactTxt(pField: TField): string;
begin
  Result := if pField = nil then '' else Trim(pField.AsString);
end;

function FactNum(pField: TField): Int64;
begin
  Result := if (pField = nil) or pField.IsNull then 0 else pField.AsLargeInt;
end;

function FactInt(pField: TField): Integer;
begin
  Result := if (pField = nil) or pField.IsNull then 0 else pField.AsInteger;
end;

function ReadDomains(pData: TDataSet; pFacts: Boolean): TArray<TFbDomain>;
var
  VColDomainName: TField;
  VColFieldType: TField;
  VColFieldSubType: TField;
  VColFieldLength: TField;
  VColCharLength: TField;
  VColFieldScale: TField;
  VColFieldPrecision: TField;
  VColNullFlag: TField;
  VColDefaultSource: TField;
  VColCheckSource: TField;
  VColCharset: TField;
  VColCollation: TField;
  VColDescription: TField;
  VItem: TFbDomain;
  VList: TList<TFbDomain>;
begin
  RequireColumns(pData, 'Domains', ['DOMAIN_NAME', 'FIELD_TYPE', 'FIELD_SUB_TYPE', 'FIELD_LENGTH', 'CHAR_LENGTH',
    'FIELD_SCALE', 'FIELD_PRECISION', 'NULL_FLAG', 'DEFAULT_SOURCE', 'CHECK_SOURCE', 'CHARSET']);
  if pFacts then
    RequireColumns(pData, 'Domains', ['COLLATE_NAME', 'DESCRIPTION']);
  VColDomainName := pData.FieldByName('DOMAIN_NAME');
  VColFieldType := pData.FieldByName('FIELD_TYPE');
  VColFieldSubType := pData.FieldByName('FIELD_SUB_TYPE');
  VColFieldLength := pData.FieldByName('FIELD_LENGTH');
  VColCharLength := pData.FieldByName('CHAR_LENGTH');
  VColFieldScale := pData.FieldByName('FIELD_SCALE');
  VColFieldPrecision := pData.FieldByName('FIELD_PRECISION');
  VColNullFlag := pData.FieldByName('NULL_FLAG');
  VColDefaultSource := pData.FieldByName('DEFAULT_SOURCE');
  VColCheckSource := pData.FieldByName('CHECK_SOURCE');
  VColCharset := pData.FieldByName('CHARSET');
  VColCollation := Fact(pData, pFacts, 'COLLATE_NAME');
  VColDescription := Fact(pData, pFacts, 'DESCRIPTION');
  VList := TList<TFbDomain>.Create;
  try
    pData.First;
    while not pData.Eof do
    begin
      VItem := Default(TFbDomain);
      VItem.Name := Txt(VColDomainName);
      VItem.FieldType := Num(VColFieldType);
      VItem.SubType := Num(VColFieldSubType);
      VItem.FieldLength := Num(VColFieldLength);
      VItem.CharLength := Num(VColCharLength);
      VItem.Scale := Num(VColFieldScale);
      VItem.Precision := Num(VColFieldPrecision);
      VItem.NullFlag := Num(VColNullFlag);
      VItem.DefaultSource := Trim(VColDefaultSource.AsString);
      VItem.CheckSource := Trim(VColCheckSource.AsString);
      VItem.Charset := Txt(VColCharset);
      VItem.Collation := FactTxt(VColCollation);
      VItem.Description := FactTxt(VColDescription);
      VList.Add(VItem);
      pData.Next;
    end;
    Result := VList.ToArray;
  finally
    VList.Free;
  end;
end;

function IdentityOf(pField: TField): TFbIdentity;
begin
  Result := fiNone;
  if (pField <> nil) and not pField.IsNull then
    case pField.AsInteger of
      FB_IDENTITY_ALWAYS: Result := fiAlways;
      FB_IDENTITY_BY_DEFAULT: Result := fiByDefault;
    end;
end;

function ReadColumns(pData: TDataSet; pFacts: Boolean): TArray<TFbColumn>;
var
  VColTableName: TField;
  VColFieldName: TField;
  VColDomainName: TField;
  VColFieldType: TField;
  VColFieldSubType: TField;
  VColFieldLength: TField;
  VColCharacterLen: TField;
  VColFieldScale: TField;
  VColNullFlag: TField;
  VColDefaultSource: TField;
  VColPosition, VColOwnDefault, VColComputed, VColIdentity, VColIdStart, VColIdIncrement: TField;
  VColPrecision, VColCharset, VColCollation, VColDescription: TField;
  VItem: TFbColumn;
  VList: TList<TFbColumn>;
begin
  RequireColumns(pData, 'Columns', ['TABLE_NAME', 'FIELD_NAME', 'DOMAIN_NAME', 'FIELD_TYPE', 'FIELD_SUB_TYPE',
    'FIELD_LENGTH', 'CHARACTER_LEN', 'FIELD_SCALE', 'NULL_FLAG', 'DEFAULT_SOURCE']);
  if pFacts then
    RequireColumns(pData, 'Columns', ['FIELD_POSITION', 'OWN_DEFAULT_SOURCE', 'COMPUTED_SOURCE', 'IDENTITY_TYPE',
      'IDENTITY_START', 'IDENTITY_INCREMENT', 'FIELD_PRECISION', 'CHARSET', 'COLLATE_NAME', 'DESCRIPTION']);
  VColTableName := pData.FieldByName('TABLE_NAME');
  VColFieldName := pData.FieldByName('FIELD_NAME');
  VColDomainName := pData.FieldByName('DOMAIN_NAME');
  VColFieldType := pData.FieldByName('FIELD_TYPE');
  VColFieldSubType := pData.FieldByName('FIELD_SUB_TYPE');
  VColFieldLength := pData.FieldByName('FIELD_LENGTH');
  VColCharacterLen := pData.FieldByName('CHARACTER_LEN');
  VColFieldScale := pData.FieldByName('FIELD_SCALE');
  VColNullFlag := pData.FieldByName('NULL_FLAG');
  VColDefaultSource := pData.FieldByName('DEFAULT_SOURCE');
  VColPosition := Fact(pData, pFacts, 'FIELD_POSITION');
  VColOwnDefault := Fact(pData, pFacts, 'OWN_DEFAULT_SOURCE');
  VColComputed := Fact(pData, pFacts, 'COMPUTED_SOURCE');
  VColIdentity := Fact(pData, pFacts, 'IDENTITY_TYPE');
  VColIdStart := Fact(pData, pFacts, 'IDENTITY_START');
  VColIdIncrement := Fact(pData, pFacts, 'IDENTITY_INCREMENT');
  VColPrecision := Fact(pData, pFacts, 'FIELD_PRECISION');
  VColCharset := Fact(pData, pFacts, 'CHARSET');
  VColCollation := Fact(pData, pFacts, 'COLLATE_NAME');
  VColDescription := Fact(pData, pFacts, 'DESCRIPTION');
  VList := TList<TFbColumn>.Create;
  try
    pData.First;
    while not pData.Eof do
    begin
      VItem := Default(TFbColumn);
      VItem.TableName := Txt(VColTableName);
      VItem.ColumnName := Txt(VColFieldName);
      VItem.DomainName := Txt(VColDomainName);
      VItem.FieldType := Num(VColFieldType);
      VItem.SubType := Num(VColFieldSubType);
      VItem.FieldLength := Num(VColFieldLength);
      VItem.CharLength := Num(VColCharacterLen);
      VItem.Scale := Num(VColFieldScale);
      VItem.NullFlag := Num(VColNullFlag);
      VItem.DefaultSource := VColDefaultSource.AsString;
      VItem.Position := FactInt(VColPosition);
      VItem.OwnDefaultSource := FactTxt(VColOwnDefault);
      VItem.ComputedSource := FactTxt(VColComputed);
      VItem.Identity := IdentityOf(VColIdentity);
      if VItem.Identity <> fiNone then
      begin
        VItem.IdentityStart := FactNum(VColIdStart);
        VItem.IdentityIncrement := FactNum(VColIdIncrement);
      end;
      VItem.Precision := FactInt(VColPrecision);
      VItem.Charset := FactTxt(VColCharset);
      VItem.Collation := FactTxt(VColCollation);
      VItem.Description := FactTxt(VColDescription);
      VList.Add(VItem);
      pData.Next;
    end;
    Result := VList.ToArray;
  finally
    VList.Free;
  end;
end;

{ key columns per constraint / index name, ordered by POSITION }
function ReadKeyColumns(pData: TDataSet; const pRole, pNameColumn: string): TObjectDictionary<string, TList<TKeyColumn>>;
var
  VColConstraintName: TField;
  VColPosition: TField;
  VColColumnName: TField;
  VKey: TKeyColumn;
  VName: string;
  VList: TList<TKeyColumn>;
begin
  RequireColumns(pData, pRole, [pNameColumn, 'POSITION', 'COLUMN_NAME']);
  VColConstraintName := pData.FieldByName(pNameColumn);
  VColPosition := pData.FieldByName('POSITION');
  VColColumnName := pData.FieldByName('COLUMN_NAME');
  Result := TObjectDictionary<string, TList<TKeyColumn>>.Create([doOwnsValues]);
  try
    pData.First;
    while not pData.Eof do
    begin
      VName := Txt(VColConstraintName);
      VKey.Position := Num(VColPosition);
      VKey.Name := Txt(VColColumnName);
      if not Result.TryGetValue(VName, VList) then
      begin
        VList := TList<TKeyColumn>.Create;
        Result.Add(VName, VList);
      end;
      VList.Add(VKey);
      pData.Next;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function SortedNames(pKeys: TObjectDictionary<string, TList<TKeyColumn>>; const pName: string): TArray<string>;
var
  VCols: TList<TKeyColumn>;
  VCol: TKeyColumn;
begin
  Result := nil;
  if not pKeys.TryGetValue(pName, VCols) then
    Exit;
  VCols.Sort(TComparer<TKeyColumn>.Construct(
    function(const pLeft, pRight: TKeyColumn): Integer
    begin
      Result := pLeft.Position - pRight.Position;
    end));
  for VCol in VCols do
    Result := Result + [VCol.Name];
end;

function ReadConstraints(pData, pKeyData: TDataSet; pFacts: Boolean): TArray<TFbConstraint>;
var
  VColConstraintName: TField;
  VColTableName: TField;
  VColKind: TField;
  VColRefTable: TField;
  VColRefConstraint: TField;
  VColUpdateRule: TField;
  VColDeleteRule: TField;
  VColCheck, VColIndex, VColIndexType: TField;
  VItem: TFbConstraint;
  VList: TList<TFbConstraint>;
  VKeys: TObjectDictionary<string, TList<TKeyColumn>>;
begin
  RequireColumns(pData, 'Constraints', ['CONSTRAINT_NAME', 'TABLE_NAME', 'KIND', 'REF_TABLE', 'REF_CONSTRAINT',
    'UPDATE_RULE', 'DELETE_RULE']);
  if pFacts then
    RequireColumns(pData, 'Constraints', ['CHECK_SOURCE', 'INDEX_NAME', 'INDEX_TYPE']);
  VColConstraintName := pData.FieldByName('CONSTRAINT_NAME');
  VColTableName := pData.FieldByName('TABLE_NAME');
  VColKind := pData.FieldByName('KIND');
  VColRefTable := pData.FieldByName('REF_TABLE');
  VColRefConstraint := pData.FieldByName('REF_CONSTRAINT');
  VColUpdateRule := pData.FieldByName('UPDATE_RULE');
  VColDeleteRule := pData.FieldByName('DELETE_RULE');
  VColCheck := Fact(pData, pFacts, 'CHECK_SOURCE');
  VColIndex := Fact(pData, pFacts, 'INDEX_NAME');
  VColIndexType := Fact(pData, pFacts, 'INDEX_TYPE');
  VKeys := ReadKeyColumns(pKeyData, 'ConstraintColumns', 'CONSTRAINT_NAME');
  VList := TList<TFbConstraint>.Create;
  try
    pData.First;
    while not pData.Eof do
    begin
      VItem := Default(TFbConstraint);
      VItem.Name := Txt(VColConstraintName);
      VItem.TableName := Txt(VColTableName);
      VItem.Kind := Txt(VColKind);
      VItem.RefTable := Txt(VColRefTable);
      VItem.RefConstraint := Txt(VColRefConstraint);
      VItem.UpdateRule := Txt(VColUpdateRule);
      VItem.DeleteRule := Txt(VColDeleteRule);
      VItem.Columns := SortedNames(VKeys, VItem.Name);
      VItem.CheckSource := FactTxt(VColCheck);
      VItem.IndexName := FactTxt(VColIndex);
      VItem.IndexDescending := FactNum(VColIndexType) = FB_INDEX_DESCENDING;
      VList.Add(VItem);
      pData.Next;
    end;
    Result := VList.ToArray;
  finally
    VList.Free;
    VKeys.Free;
  end;
end;

procedure ReadGenerators(pData: TDataSet; pFacts: Boolean; var pModel: TFbSchemaModel);
var
  VColGeneratorName, VColInitial, VColIncrement, VColDescription: TField;
  VList: TList<string>;
  VFacts: TList<TFbGenerator>;
  VItem: TFbGenerator;
begin
  RequireColumns(pData, 'Generators', ['GENERATOR_NAME']);
  if pFacts then
    RequireColumns(pData, 'Generators', ['INITIAL_VALUE', 'INCREMENT_BY', 'DESCRIPTION']);
  VColGeneratorName := pData.FieldByName('GENERATOR_NAME');
  VColInitial := Fact(pData, pFacts, 'INITIAL_VALUE');
  VColIncrement := Fact(pData, pFacts, 'INCREMENT_BY');
  VColDescription := Fact(pData, pFacts, 'DESCRIPTION');
  VList := TList<string>.Create;
  VFacts := TList<TFbGenerator>.Create;
  try
    pData.First;
    while not pData.Eof do
    begin
      VItem := Default(TFbGenerator);
      VItem.Name := Txt(VColGeneratorName);
      VItem.InitialValue := FactNum(VColInitial);
      VItem.IncrementBy := FactNum(VColIncrement);
      VItem.Description := FactTxt(VColDescription);
      VList.Add(VItem.Name);
      if pFacts then
        VFacts.Add(VItem);
      pData.Next;
    end;
    pModel.Generators := VList.ToArray;
    pModel.GeneratorFacts := VFacts.ToArray;
  finally
    VFacts.Free;
    VList.Free;
  end;
end;

function RelationKindOf(pType: TField; const pExternalFile: string): string;
begin
  Result := REPO_RELKIND_PERSISTENT;
  if not pType.IsNull then
    case pType.AsInteger of
      FB_RELTYPE_EXTERNAL: Result := REPO_RELKIND_EXTERNAL;
      FB_RELTYPE_GTT_PRESERVE: Result := REPO_RELKIND_GTT_PRESERVE;
      FB_RELTYPE_GTT_DELETE: Result := REPO_RELKIND_GTT_DELETE;
    end;
  if (Result = REPO_RELKIND_PERSISTENT) and (pExternalFile <> '') then
    Result := REPO_RELKIND_EXTERNAL;
end;

function ReadTables(pData: TDataSet): TArray<TFbTable>;
var
  VColName, VColType, VColFile, VColDescription, VColOwner: TField;
  VItem: TFbTable;
  VList: TList<TFbTable>;
begin
  RequireColumns(pData, 'Tables', ['TABLE_NAME', 'RELATION_TYPE', 'EXTERNAL_FILE', 'DESCRIPTION', 'OWNER_NAME']);
  VColName := pData.FieldByName('TABLE_NAME');
  VColType := pData.FieldByName('RELATION_TYPE');
  VColFile := pData.FieldByName('EXTERNAL_FILE');
  VColDescription := pData.FieldByName('DESCRIPTION');
  VColOwner := pData.FieldByName('OWNER_NAME');
  VList := TList<TFbTable>.Create;
  try
    pData.First;
    while not pData.Eof do
    begin
      VItem := Default(TFbTable);
      VItem.Name := Txt(VColName);
      VItem.ExternalFile := Txt(VColFile);
      VItem.RelationKind := RelationKindOf(VColType, VItem.ExternalFile);
      VItem.Description := Txt(VColDescription);
      VItem.OwnerName := Txt(VColOwner);
      VList.Add(VItem);
      pData.Next;
    end;
    Result := VList.ToArray;
  finally
    VList.Free;
  end;
end;

function ReadIndices(pData, pSegData: TDataSet): TArray<TFbIndex>;
var
  VColName, VColTable, VColUnique, VColType, VColInactive, VColExpression, VColDescription: TField;
  VItem: TFbIndex;
  VList: TList<TFbIndex>;
  VSegs: TObjectDictionary<string, TList<TKeyColumn>>;
begin
  RequireColumns(pData, 'Indices', ['INDEX_NAME', 'TABLE_NAME', 'UNIQUE_FLAG', 'INDEX_TYPE', 'EXPRESSION_SOURCE',
    'INACTIVE', 'DESCRIPTION']);
  VColName := pData.FieldByName('INDEX_NAME');
  VColTable := pData.FieldByName('TABLE_NAME');
  VColUnique := pData.FieldByName('UNIQUE_FLAG');
  VColType := pData.FieldByName('INDEX_TYPE');
  VColInactive := pData.FieldByName('INACTIVE');
  VColExpression := pData.FieldByName('EXPRESSION_SOURCE');
  VColDescription := pData.FieldByName('DESCRIPTION');
  VSegs := ReadKeyColumns(pSegData, 'IndexSegments', 'INDEX_NAME');
  VList := TList<TFbIndex>.Create;
  try
    pData.First;
    while not pData.Eof do
    begin
      VItem := Default(TFbIndex);
      VItem.Name := Txt(VColName);
      VItem.TableName := Txt(VColTable);
      VItem.Unique := FactInt(VColUnique) <> 0;
      VItem.Descending := FactNum(VColType) = FB_INDEX_DESCENDING;
      VItem.Inactive := FactInt(VColInactive) <> 0;
      VItem.ExpressionSource := Txt(VColExpression);
      VItem.Description := Txt(VColDescription);
      VItem.Segments := SortedNames(VSegs, VItem.Name);
      VList.Add(VItem);
      pData.Next;
    end;
    Result := VList.ToArray;
  finally
    VList.Free;
    VSegs.Free;
  end;
end;

type
  { sorts a list of records by their name, CompareStr (ordinal) so two reads of the same schema compare equal }
  TByName = class
    class procedure Sort<T>(var pItems: TArray<T>; const pName: TFunc<T, string>); static;
  end;

class procedure TByName.Sort<T>(var pItems: TArray<T>; const pName: TFunc<T, string>);
begin
  TArray.Sort<T>(pItems, TComparer<T>.Construct(
    function(const pLeft, pRight: T): Integer
    begin
      Result := CompareStr(pName(pLeft), pName(pRight));
    end));
end;

procedure SortSchemaModel(var pModel: TFbSchemaModel);
begin
  TByName.Sort<TFbDomain>(pModel.Domains, function(pItem: TFbDomain): string begin Result := pItem.Name; end);
  TArray.Sort<TFbColumn>(pModel.Columns, TComparer<TFbColumn>.Construct(
    function(const pLeft, pRight: TFbColumn): Integer
    begin
      Result := CompareStr(pLeft.TableName, pRight.TableName);
      if Result = 0 then
        Result := CompareStr(pLeft.ColumnName, pRight.ColumnName);
    end));
  TByName.Sort<TFbConstraint>(pModel.Constraints, function(pItem: TFbConstraint): string begin Result := pItem.Name; end);
  TArray.Sort<string>(pModel.Generators);
  TByName.Sort<TFbGenerator>(pModel.GeneratorFacts, function(pItem: TFbGenerator): string begin Result := pItem.Name; end);
  TByName.Sort<TFbTable>(pModel.Tables, function(pItem: TFbTable): string begin Result := pItem.Name; end);
  TByName.Sort<TFbIndex>(pModel.Indices, function(pItem: TFbIndex): string begin Result := pItem.Name; end);
end;

function ReadSchemaModel(const pSources: TFbSchemaSources; const pSource, pDatabase: string): TFbSchemaModel;
var
  VFacts: Boolean;
begin
  Result := Default(TFbSchemaModel);
  Result.Source := pSource;
  Result.Database := pDatabase;
  VFacts := (pSources.Tables <> nil) and (pSources.Indices <> nil) and (pSources.IndexSegments <> nil);
  Result.Domains := ReadDomains(pSources.Domains, VFacts);
  Result.Columns := ReadColumns(pSources.Columns, VFacts);
  Result.Constraints := ReadConstraints(pSources.Constraints, pSources.ConstraintColumns, VFacts);
  ReadGenerators(pSources.Generators, VFacts, Result);
  if VFacts then
  begin
    Result.Tables := ReadTables(pSources.Tables);
    Result.Indices := ReadIndices(pSources.Indices, pSources.IndexSegments);
    Result.FactsVersion := REPO_SCHEMA_VERSION_REGEN;
  end;
  SortSchemaModel(Result);
end;

function DatabaseOfConnection(const pConnection: string): string;
var
  VPair: string;
  VEq: Integer;
begin
  Result := '';
  for VPair in pConnection.Split([';'], TStringSplitOptions.ExcludeEmpty) do
  begin
    VEq := Pos('=', VPair);
    if (VEq > 0) and SameText(Trim(Copy(VPair, 1, VEq - 1)), 'Database') then
      Exit(Trim(Copy(VPair, VEq + 1, MaxInt)));
  end;
end;

function OpenFbSchemaSources(pFb: TFDConnection): TFbSchemaSources;

  function OpenQuery(const pSql: string): TFDQuery;
  begin
    Result := TFDQuery.Create(nil);
    try
      Result.Connection := pFb;
      Result.FetchOptions.Unidirectional := False;
      Result.Open(pSql);
      Result.FetchAll;
    except
      Result.Free;
      raise;
    end;
  end;

begin
  Result := Default(TFbSchemaSources);
  { Firebird is only READ: a read-only transaction makes the server refuse any write }
  pFb.TxOptions.ReadOnly := True;
  try
    Result.Domains := OpenQuery(SQL_DOMAINS);
    Result.Columns := OpenQuery(SQL_COLUMNS);
    Result.Constraints := OpenQuery(SQL_CONSTRAINTS);
    Result.ConstraintColumns := OpenQuery(SQL_CONSTRAINT_COLUMNS);
    Result.Generators := OpenQuery(SQL_GENERATORS);
    Result.Tables := OpenQuery(SQL_TABLES);
    Result.Indices := OpenQuery(SQL_INDICES);
    Result.IndexSegments := OpenQuery(SQL_INDEX_SEGMENTS);
  except
    FreeFbSchemaSources(Result);
    raise;
  end;
end;

procedure FreeFbSchemaSources(var pSources: TFbSchemaSources);
begin
  FreeAndNil(pSources.Domains);
  FreeAndNil(pSources.Columns);
  FreeAndNil(pSources.Constraints);
  FreeAndNil(pSources.ConstraintColumns);
  FreeAndNil(pSources.Generators);
  FreeAndNil(pSources.Tables);
  FreeAndNil(pSources.Indices);
  FreeAndNil(pSources.IndexSegments);
end;

end.
