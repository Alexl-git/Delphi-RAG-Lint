unit DRagLint.FieldRepo.DbProvider;

{ drag-lint 1.54 -- lane TT-ALTER: the database side of the per-table ALTER, vendor-neutral
  (design 2026-11-22-field-repository-v2-design.md section 9). Fact records of ONE table, the SQL text
  generator (IFrDbDialect, pure: no connection) and the connection (IFrDbProvider). Firebird lives in
  DRagLint.FieldRepo.DbProviderFb; another database plugs in by implementing the two interfaces. }

interface

uses
  System.SysUtils;

type
  /// <summary>Raised when a provider cannot read or is asked something it does not support.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.DbProviderFb.RequireFbDriver (DRagLint.FieldRepo.DbProviderFb.pas), DRagLint.FieldRepo.DbProviderFb.TFrFirebirdProvider.BeginWrite (DRagLint.FieldRepo.DbProviderFb.pas), DRagLint.FieldRepo.DbProviderFb.TFrFirebirdProvider.Commit (DRagLint.FieldRepo.DbProviderFb.pas), DRagLint.FieldRepo.DbProviderFb.TFrFirebirdProvider.Create (DRagLint.FieldRepo.DbProviderFb.pas), DRagLint.FieldRepo.DbProviderFb.TFrFirebirdProvider.Execute (DRagLint.FieldRepo.DbProviderFb.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DbProviderFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EFrDbProviderError = class(Exception);

  /// <summary>The data type of a column or domain, in RDB$ codes.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.AddColumn.pas) ?, DRagLint.FieldRepo.ColumnChanges.FactsOf (DRagLint.FieldRepo.ColumnChanges.pas), DRagLint.FieldRepo.ColumnChanges.TChangeLines.OldType (DRagLint.FieldRepo.ColumnChanges.pas), DRagLint.FieldRepo.DbProviderFb.ReadTypeFields (DRagLint.FieldRepo.DbProviderFb.pas), DRagLint.FieldRepo.RegenSql.TypeFactsOf (DRagLint.FieldRepo.RegenSql.pas) (+48 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.AddColumn, DRagLint.FieldRepo.Alter, DRagLint.FieldRepo.ColumnChanges, DRagLint.FieldRepo.DbProvider, DRagLint.FieldRepo.DbProviderFb, DRagLint.FieldRepo.OrmReadBack, DRagLint.FieldRepo.RegenProcFb, DRagLint.FieldRepo.RegenSql</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrTypeFacts = record
    /// <summary>RDB$FIELDS.RDB$FIELD_TYPE.</summary>
    FieldType: Integer;
    /// <summary>RDB$FIELD_SUB_TYPE (0 when NULL).</summary>
    SubType: Integer;
    /// <summary>Byte length.</summary>
    ByteLength: Integer;
    /// <summary>Declared character length; 0 = not a character type or unknown.</summary>
    CharLength: Integer;
    /// <summary>RDB$FIELD_SCALE (zero or negative).</summary>
    Scale: Integer;
    /// <summary>Declared precision; 0 = unknown (the repository holds it for columns since schema 8).</summary>
    Precision: Integer;
    /// <summary>Character set; '' = the database default or unknown.</summary>
    Charset: string;
    /// <summary>Collation; '' = the default of the character set or unknown.</summary>
    Collation: string;
  end;

  /// <summary>One user domain.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.Alter.TAlterPlanner.DomainOf (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanAdds (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanType (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.AlterFacts.ReadDomains (DRagLint.FieldRepo.AlterFacts.pas), DRagLint.FieldRepo.DbProvider.TFrTableFacts.FindDomain (DRagLint.FieldRepo.DbProvider.pas) (+12 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Alter, DRagLint.FieldRepo.AlterApply, DRagLint.FieldRepo.AlterFacts, DRagLint.FieldRepo.DbProvider, DRagLint.FieldRepo.DbProviderFb, DRagLint.FieldRepo.RegenProcFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrDomainFacts = record
    Name: string;
    DataType: TFrTypeFacts;
    NotNull: Boolean;
    DefaultSource: string;
    CheckSource: string;
  end;

  /// <summary>One live column.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Alter.pas) ?, DRagLint.FieldRepo.Alter.LiveFingerprint (DRagLint.FieldRepo.Alter.pas) ?, DRagLint.FieldRepo.Alter.TAlterPlanner.CheckRequest (DRagLint.FieldRepo.Alter.pas) ?, DRagLint.FieldRepo.DbProvider.TFrTableFacts.FindColumn (DRagLint.FieldRepo.DbProvider.pas), DRagLint.FieldRepo.DbProviderFb.TFrFirebirdProvider.ReadColumns (DRagLint.FieldRepo.DbProviderFb.pas) (+18 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Alter, DRagLint.FieldRepo.AlterApply, DRagLint.FieldRepo.DbProvider, DRagLint.FieldRepo.DbProviderFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrColumnFacts = record
    Name: string;
    /// <summary>0-based position in the table.</summary>
    Position: Integer;
    /// <summary>The user domain; '' for an inline type.</summary>
    DomainName: string;
    DataType: TFrTypeFacts;
    /// <summary>NOT NULL declared on the column itself.</summary>
    ColumnNotNull: Boolean;
    /// <summary>NOT NULL that comes from the domain.</summary>
    DomainNotNull: Boolean;
    /// <summary>Column-level default, e.g. 'DEFAULT 0'; '' when none.</summary>
    DefaultSource: string;
    /// <summary>COMPUTED BY source; '' for a stored column.</summary>
    ComputedSource: string;
    IsIdentity: Boolean;
    HasColumnGrants: Boolean;
    Description: string;
    /// <summary>True when the column cannot hold NULL, whatever the reason.</summary>
    /// <returns>Column-level or domain-level NOT NULL.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.BuildSafeSteps (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanDirectType (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanNullability (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.AlterApply.VerifyColumn (DRagLint.FieldRepo.AlterApply.pas)</para>
    /// <para>Returns: ColumnNotNull or DomainNotNull</para>
    /// <para>Reads: ColumnNotNull, DomainNotNull</para>
    /// <para>Effect-free (proven)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function NotNull: Boolean;
  end;

  /// <summary>What kind of object depends on a column.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DbProvider.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrDependencyKind = (fdkObject, fdkCheck, fdkComputed, fdkExpressionIndex);

  /// <summary>One object that depends on one column.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.Alter.LiveFingerprint (DRagLint.FieldRepo.Alter.pas) ?, DRagLint.FieldRepo.Alter.TAlterPlanner.ObjectReasons (DRagLint.FieldRepo.Alter.pas) ?, DRagLint.FieldRepo.Alter.TAlterPlanner.PlanRenames (DRagLint.FieldRepo.Alter.pas) ?, DRagLint.FieldRepo.Alter.TAlterPlanner.WideningReasons (DRagLint.FieldRepo.Alter.pas) ?, DRagLint.FieldRepo.DbProviderFb.TFrFirebirdProvider.ReadDependencies (DRagLint.FieldRepo.DbProviderFb.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Alter, DRagLint.FieldRepo.DbProvider, DRagLint.FieldRepo.DbProviderFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrDependency = record
    ColumnName: string;
    DependentName: string;
    Kind: TFrDependencyKind;
    /// <summary>Readable object type: view, trigger, procedure, ...</summary>
    KindText: string;
  end;

  /// <summary>One key constraint or plain index with its columns.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Alter.pas) ?, DRagLint.FieldRepo.Alter.LiveFingerprint (DRagLint.FieldRepo.Alter.pas) ?, DRagLint.FieldRepo.Alter.TAlterPlanner.KeyTooLong (DRagLint.FieldRepo.Alter.pas) ?, DRagLint.FieldRepo.Alter.TAlterPlanner.ObjectReasons (DRagLint.FieldRepo.Alter.pas) ?, DRagLint.FieldRepo.DbProviderFb.TFrFirebirdProvider.ReadKeys (DRagLint.FieldRepo.DbProviderFb.pas) (+5 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Alter, DRagLint.FieldRepo.DbProvider, DRagLint.FieldRepo.DbProviderFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrKeyFacts = record
    Name: string;
    /// <summary>'PK', 'UNIQUE', 'FK' or 'INDEX'.</summary>
    Kind: string;
    Columns: TArray<string>;
  end;

  /// <summary>Everything the diff engine needs about one live table.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Alter.pas) ?, DRagLint.FieldRepo.Alter.LiveFingerprint (DRagLint.FieldRepo.Alter.pas) ?, DRagLint.FieldRepo.Alter.PlanAlter (DRagLint.FieldRepo.Alter.pas) ?, DRagLint.FieldRepo.AlterApply.VerifyColumn (DRagLint.FieldRepo.AlterApply.pas) ?, DRagLint.FieldRepo.DbProviderFb.TFrFirebirdProvider.ReadTable (DRagLint.FieldRepo.DbProviderFb.pas) (+4 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Alter, DRagLint.FieldRepo.AlterApply, DRagLint.FieldRepo.DbProvider, DRagLint.FieldRepo.DbProviderFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrTableFacts = record
    TableName: string;
    /// <summary>False = no such table (the other fields are then empty).</summary>
    Exists: Boolean;
    /// <summary>Non-empty = the relation is not a persistent table (view, GTT, external): not altered.</summary>
    NotPlainTable: string;
    /// <summary>In position order.</summary>
    Columns: TArray<TFrColumnFacts>;
    Domains: TArray<TFrDomainFacts>;
    Keys: TArray<TFrKeyFacts>;
    Dependencies: TArray<TFrDependency>;
    /// <summary>Active user triggers that fire on UPDATE.</summary>
    UpdateTriggers: TArray<string>;
    /// <summary>Longest index key of the database in bytes; 0 = unknown (not checked then).</summary>
    MaxIndexKey: Integer;
    /// <summary>Finds a column (case-insensitive).</summary>
    /// <param name="pName">Column name.</param>
    /// <param name="pColumn">The column; empty when not found.</param>
    /// <returns>True when found.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.CheckRequest (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.FinalNames (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.KeyTooLong.SegmentBytes (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanAdds (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanNullability (DRagLint.FieldRepo.Alter.pas) (+4 more)</para>
    /// <para>Calls: Default, System.SysUtils.SameText/2</para>
    /// <para>Returns: False; True</para>
    /// <para>Reads: Columns</para>
    /// <para>Mutates: pColumn (out)</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.TFrTableFacts.FindDomain"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.TFrTableFacts.IsPrimaryKey"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindColumn(const pName: string; out pColumn: TFrColumnFacts): Boolean;
    /// <summary>Finds a domain (case-insensitive).</summary>
    /// <param name="pName">Domain name.</param>
    /// <param name="pDomain">The domain; empty when not found.</param>
    /// <returns>True when found.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.DomainOf (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.AlterApply.Verify (DRagLint.FieldRepo.AlterApply.pas)</para>
    /// <para>Calls: Default, System.SysUtils.SameText/2</para>
    /// <para>Returns: False; True</para>
    /// <para>Reads: Domains</para>
    /// <para>Mutates: pDomain (out)</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.TFrTableFacts.FindColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.TFrTableFacts.IsPrimaryKey"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindDomain(const pName: string; out pDomain: TFrDomainFacts): Boolean;
    /// <summary>True when the column is in the primary key.</summary>
    /// <param name="pName">Column name.</param>
    /// <returns>True for a primary key column.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.PlanNullability (DRagLint.FieldRepo.Alter.pas)</para>
    /// <para>Calls: System.SysUtils.SameText/2</para>
    /// <para>Returns: False; True</para>
    /// <para>Reads: Keys</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.TFrTableFacts.FindColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.TFrTableFacts.FindDomain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsPrimaryKey(const pName: string): Boolean;
  end;

  /// <summary>What a database can do; a missing capability turns the change into BLOCKED.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DbProvider.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrDbCapability = (fdcSetNotNull, fdcColumnPosition, fdcSafePath);

  /// <summary>What a database can do.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DbProvider.pas), declaration (DRagLint.FieldRepo.DbProviderFb.pas), DRagLint.FieldRepo.DbProviderFb.TFrFirebirdDialect.Capabilities (DRagLint.FieldRepo.DbProviderFb.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrDbCapabilities = set of TFrDbCapability;

  /// <summary>SQL text of one database product. Pure: no connection, no state.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Alter.pas), declaration (DRagLint.FieldRepo.ColumnChanges.pas), declaration (DRagLint.FieldRepo.DbProvider.pas), declaration (DRagLint.FieldRepo.DbProviderFb.pas), DRagLint.FieldRepo.Alter.PlanAlter (DRagLint.FieldRepo.Alter.pas) (+6 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Alter, DRagLint.FieldRepo.ColumnChanges, DRagLint.FieldRepo.DbProvider, DRagLint.FieldRepo.DbProviderFb, DRagLint.FieldRepo.SchemaHook</para>
  /// <para>Implemented by: TFrFirebirdDialect</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IFrDbDialect = interface
    ['{4A7E0C55-6E0F-4C0E-9B7B-0E4A7D8C1F01}']
    /// <summary>Product name for reports.</summary>
    /// <returns>For example 'Firebird'.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.PlanDirectType (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanNullability (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanOrder (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.Run (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.SafeReasons (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Name: string;
    /// <summary>What the product can do.</summary>
    /// <returns>The capability set.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.BuildSafeSteps (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanDirectType (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanNullability (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanOrder (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.SafeReasons (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CountCastFailures"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Capabilities: TFrDbCapabilities;
    /// <summary>Longest identifier.</summary>
    /// <returns>Characters.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.SafeReasons (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MaxIdentifier: Integer;
    /// <summary>Quotes an identifier.</summary>
    /// <param name="pName">The name.</param>
    /// <returns>The quoted name.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.BuildSafeSteps (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanAdds (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanDirectType (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function QuoteIdent(const pName: string): string;
    /// <summary>Type text, e.g. VARCHAR(20).</summary>
    /// <param name="pType">The type.</param>
    /// <param name="pWithCharset">Adds CHARACTER SET when known.</param>
    /// <returns>The text; '' when the type cannot be written.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.AddColumn.TFrNewColumn.TypeText (DRagLint.FieldRepo.AddColumn.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.BuildSafeSteps (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanAdds (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanDirectType (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanDomains (DRagLint.FieldRepo.Alter.pas) (+7 more)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TypeClause(const pType: TFrTypeFacts; pWithCharset: Boolean): string;
    /// <summary>CREATE DOMAIN statement.</summary>
    /// <param name="pDomain">The domain.</param>
    /// <returns>The statement.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.PlanDomains (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.RegenProcFb.ReadShellStatements (DRagLint.FieldRepo.RegenProcFb.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CreateDomain(const pDomain: TFrDomainFacts): string;
    /// <summary>ADD column statement.</summary>
    /// <param name="pTable">Table.</param>
    /// <param name="pColumn">New column.</param>
    /// <param name="pDefinition">Type or quoted domain plus DEFAULT / NOT NULL / COLLATE.</param>
    /// <returns>The statement.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.BuildSafeSteps (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanAdds (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CountCastFailures"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AddColumn(const pTable, pColumn, pDefinition: string): string;
    /// <summary>DROP column statement.</summary>
    /// <param name="pTable">Table.</param>
    /// <param name="pColumn">Column.</param>
    /// <returns>The statement.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.BuildSafeSteps (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanDrops (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DropColumn(const pTable, pColumn: string): string;
    /// <summary>Rename statement.</summary>
    /// <param name="pTable">Table.</param>
    /// <param name="pOld">Current name.</param>
    /// <param name="pNew">New name.</param>
    /// <returns>The statement.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.BuildSafeSteps (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanRenames (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RenameColumn(const pTable, pOld, pNew: string): string;
    /// <summary>Type change statement.</summary>
    /// <param name="pTable">Table.</param>
    /// <param name="pColumn">Column.</param>
    /// <param name="pTypeText">Type text or quoted domain.</param>
    /// <returns>The statement.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.PlanDirectType (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CountCastFailures"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AlterType(const pTable, pColumn, pTypeText: string): string;
    /// <summary>SET / DROP NOT NULL statement.</summary>
    /// <param name="pTable">Table.</param>
    /// <param name="pColumn">Column.</param>
    /// <param name="pNotNull">True = SET.</param>
    /// <returns>The statement.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.BuildSafeSteps (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanDirectType (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanNullability (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SetNotNull(const pTable, pColumn: string; pNotNull: Boolean): string;
    /// <summary>Column default statement.</summary>
    /// <param name="pTable">Table.</param>
    /// <param name="pColumn">Column.</param>
    /// <param name="pDefaultSource">'DEFAULT x'.</param>
    /// <returns>The statement.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.BuildSafeSteps (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SetDefault(const pTable, pColumn, pDefaultSource: string): string;
    /// <summary>Position statement.</summary>
    /// <param name="pTable">Table.</param>
    /// <param name="pColumn">Column.</param>
    /// <param name="pPosition">1-based.</param>
    /// <returns>The statement.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.BuildSafeSteps (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanOrder (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SetPosition(const pTable, pColumn: string; pPosition: Integer): string;
    /// <summary>Column description statement.</summary>
    /// <param name="pTable">Table.</param>
    /// <param name="pColumn">Column.</param>
    /// <param name="pText">The description.</param>
    /// <returns>The statement.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.BuildSafeSteps (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CountCastFailures"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CommentColumn(const pTable, pColumn, pText: string): string;
    /// <summary>UPDATE that fills a column from another one with a CAST.</summary>
    /// <param name="pTable">Table.</param>
    /// <param name="pFrom">Source column.</param>
    /// <param name="pTo">Target column.</param>
    /// <param name="pType">Target type.</param>
    /// <returns>The statement.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.BuildSafeSteps (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CountCastFailures"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CopyColumn(const pTable, pFrom, pTo: string; const pType: TFrTypeFacts): string;
    /// <summary>Row count query.</summary>
    /// <param name="pTable">Table.</param>
    /// <returns>A one-value query.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.PlanAdds (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.FbBackup.CountTable (DRagLint.FieldRepo.FbBackup.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CountRows(const pTable: string): string;
    /// <summary>NULL count query.</summary>
    /// <param name="pTable">Table.</param>
    /// <param name="pColumn">Column.</param>
    /// <returns>A one-value query.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.PlanDirectType (DRagLint.FieldRepo.Alter.pas), DRagLint.FieldRepo.Alter.TAlterPlanner.PlanNullability (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CountNulls(const pTable, pColumn: string): string;
    /// <summary>Non-NULL count query.</summary>
    /// <param name="pTable">Table.</param>
    /// <param name="pColumn">Column.</param>
    /// <returns>A one-value query.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.PlanDrops (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CountValues(const pTable, pColumn: string): string;
    /// <summary>Counts the rows whose CAST to the new type raises an error.</summary>
    /// <param name="pTable">Table.</param>
    /// <param name="pColumn">Column.</param>
    /// <param name="pNew">Target type.</param>
    /// <returns>A one-value query; it writes nothing.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.PlanSafeType (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CountCastFailures(const pTable, pColumn: string; const pNew: TFrTypeFacts): string;
    /// <summary>Counts the rows whose CAST succeeds but changes the value.</summary>
    /// <param name="pTable">Table.</param>
    /// <param name="pColumn">Column.</param>
    /// <param name="pOld">Current type.</param>
    /// <param name="pNew">Target type.</param>
    /// <returns>A one-value query; it writes nothing.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.PlanSafeType (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CountLosses(const pTable, pColumn: string; const pOld, pNew: TFrTypeFacts): string;
    /// <summary>Counts the rows where a filled copy does not match its source (run before the source is dropped).</summary>
    /// <param name="pTable">Table.</param>
    /// <param name="pFrom">Source column.</param>
    /// <param name="pCopy">Filled copy.</param>
    /// <param name="pOld">Source type.</param>
    /// <param name="pNew">Copy type.</param>
    /// <returns>A one-value query.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Alter.TAlterPlanner.BuildSafeSteps (DRagLint.FieldRepo.Alter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AddColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.AlterType"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.Capabilities"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CommentColumn"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CopyColumn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CountMismatches(const pTable, pFrom, pCopy: string; const pOld, pNew: TFrTypeFacts): string;
  end;

  /// <summary>One value of a row as text.</summary>
  TFrCell = record
    Text: string;
    IsNull: Boolean;
  end;

  /// <summary>Reads whole rows; the provider of a live database has it beside IFrDbProvider (2.14).</summary>
  IFrRowReader = interface
    ['{1E5B7C1A-52B0-4C0E-9B4F-0C6D7E2A9314}']
    /// <summary>Runs a query in a read-only transaction of its own.</summary>
    /// <param name="pSql">The query, sent as it is.</param>
    /// <returns>All rows, each with one cell per column.</returns>
    /// <exception cref="Exception">The database refused the query.</exception>
    function ReadRows(const pSql: string): TArray<TArray<TFrCell>>;
  end;

  /// <summary>One open connection to one database.</summary>
  /// <remarks>
  /// Reads run in read-only transactions. Writes need BeginWrite; the only caller is
  /// DRagLint.FieldRepo.AlterApply, which refuses without a pre-check ticket of the same session.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.AlterApply.pas), DRagLint.CLI.RepoAlter.AlterTable (DRagLint.CLI.RepoAlter.pas), DRagLint.FieldRepo.AlterApply.CheckTicket (DRagLint.FieldRepo.AlterApply.pas), DRagLint.FieldRepo.AlterApply.RunPrechecks (DRagLint.FieldRepo.AlterApply.pas), DRagLint.FieldRepo.AlterApply.TryRollback (DRagLint.FieldRepo.AlterApply.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoAlter, DRagLint.FieldRepo.AlterApply, DRagLint.FieldRepo.DbProviderFb</para>
  /// <para>Implemented by: TFrFirebirdProvider</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IFrDbProvider = interface
    ['{9C9B0D57-4B0B-4E6B-8B44-6B8F2D6C7A02}']
    /// <summary>The SQL generator.</summary>
    /// <returns>The dialect.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoAlter.AlterTable (DRagLint.CLI.RepoAlter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.BeginWrite"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Commit"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.DatabaseName"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Execute"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.ReadScalar"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Dialect: IFrDbDialect;
    /// <summary>The Database value of the connection; never a password.</summary>
    /// <returns>The name.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoAlter.AlterTable (DRagLint.CLI.RepoAlter.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.BeginWrite"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Commit"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Dialect"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Execute"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.ReadScalar"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DatabaseName: string;
    /// <summary>Unique per opened connection.</summary>
    /// <returns>An opaque id.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.AlterApply.CheckTicket (DRagLint.FieldRepo.AlterApply.pas), DRagLint.FieldRepo.AlterApply.RunPrechecks (DRagLint.FieldRepo.AlterApply.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.BeginWrite"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Commit"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.DatabaseName"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Dialect"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Execute"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SessionId: string;
    /// <summary>Reads the facts of one table.</summary>
    /// <param name="pTable">Table name (upper-case).</param>
    /// <returns>The facts; Exists = False when there is no such table.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoAlter.AlterTable (DRagLint.CLI.RepoAlter.pas), DRagLint.FieldRepo.AlterApply.CheckTicket (DRagLint.FieldRepo.AlterApply.pas), DRagLint.FieldRepo.AlterApply.Verify (DRagLint.FieldRepo.AlterApply.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.BeginWrite"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Commit"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.DatabaseName"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Dialect"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Execute"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ReadTable(const pTable: string): TFrTableFacts;
    /// <summary>Runs a one-value query in a read-only transaction.</summary>
    /// <param name="pSql">The query.</param>
    /// <returns>The value (0 for NULL).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoAlter.AlterTable (DRagLint.CLI.RepoAlter.pas), DRagLint.FieldRepo.AlterApply.RunPrechecks (DRagLint.FieldRepo.AlterApply.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.BeginWrite"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Commit"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.DatabaseName"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Dialect"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Execute"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ReadScalar(const pSql: string): Int64;
    /// <summary>Starts a write transaction.</summary>
    /// <param name="pLockTable">Non-empty = reserve this table against other writers for the whole transaction.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.AlterApply.RunOne (DRagLint.FieldRepo.AlterApply.pas), DRagLint.FieldRepo.AlterApply.RunPlain (DRagLint.FieldRepo.AlterApply.pas), DRagLint.FieldRepo.AlterApply.RunSafe (DRagLint.FieldRepo.AlterApply.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Commit"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.DatabaseName"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Dialect"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Execute"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.ReadScalar"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BeginWrite(const pLockTable: string);
    /// <summary>Runs a statement in the write transaction.</summary>
    /// <param name="pSql">The statement.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.AlterApply.RunOne (DRagLint.FieldRepo.AlterApply.pas), DRagLint.FieldRepo.AlterApply.RunPlain (DRagLint.FieldRepo.AlterApply.pas), DRagLint.FieldRepo.AlterApply.RunSafe (DRagLint.FieldRepo.AlterApply.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.BeginWrite"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Commit"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.DatabaseName"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Dialect"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.ReadScalar"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Execute(const pSql: string);
    /// <summary>Runs a one-value query in the write transaction.</summary>
    /// <param name="pSql">The query.</param>
    /// <returns>The value (0 for NULL).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.AlterApply.RunSafe (DRagLint.FieldRepo.AlterApply.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.BeginWrite"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Commit"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.DatabaseName"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Dialect"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Execute"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function WriteScalar(const pSql: string): Int64;
    /// <summary>Commits the write transaction.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.AlterApply.RunOne (DRagLint.FieldRepo.AlterApply.pas), DRagLint.FieldRepo.AlterApply.RunPlain (DRagLint.FieldRepo.AlterApply.pas), DRagLint.FieldRepo.AlterApply.RunSafe (DRagLint.FieldRepo.AlterApply.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.BeginWrite"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.DatabaseName"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Dialect"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Execute"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.ReadScalar"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Commit;
    /// <summary>Rolls the write transaction back; no-op when none is open.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.AlterApply.TryRollback (DRagLint.FieldRepo.AlterApply.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.BeginWrite"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Commit"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.DatabaseName"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Dialect"/>
    /// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbProvider.Execute"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Rollback;
  end;

implementation

function TFrColumnFacts.NotNull: Boolean;
begin
  Result := ColumnNotNull or DomainNotNull;
end;

function TFrTableFacts.FindColumn(const pName: string; out pColumn: TFrColumnFacts): Boolean;
var
  VItem: TFrColumnFacts;
begin
  Result := False;
  pColumn := Default(TFrColumnFacts);
  for VItem in Columns do
    if SameText(VItem.Name, pName) then
    begin
      pColumn := VItem;
      Exit(True);
    end;
end;

function TFrTableFacts.FindDomain(const pName: string; out pDomain: TFrDomainFacts): Boolean;
var
  VItem: TFrDomainFacts;
begin
  Result := False;
  pDomain := Default(TFrDomainFacts);
  for VItem in Domains do
    if SameText(VItem.Name, pName) then
    begin
      pDomain := VItem;
      Exit(True);
    end;
end;

function TFrTableFacts.IsPrimaryKey(const pName: string): Boolean;
var
  VKey: TFrKeyFacts;
  VColumn: string;
begin
  Result := False;
  for VKey in Keys do
    if VKey.Kind = 'PK' then
      for VColumn in VKey.Columns do
        if SameText(VColumn, pName) then
          Exit(True);
end;

end.
