unit DRagLint.FieldRepo.RegenSql;

{ drag-lint 1.64 -- lane RG-A (SPEC-db-regeneration sections 3 and 4, files 10 / 20 / 25 / 40 / 45 / 50 / 55 / 57 /
  90): the DDL text of a regeneration plan, written from the schema model of DRagLint.FieldRepo.FbSchemaRead.
  Pure: no database is touched. Types come from the Firebird dialect of DRagLint.FieldRepo.DbProviderFb
  (TypeClause); the statements the dialect does not have yet (CREATE TABLE without constraints, keys, indices,
  sequences, computed columns -- the RG-DIALECT items that did not ship in 1.63) live here until they are folded
  into IFrDbDialect. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.FbSchemaRead;

type
  /// <summary>Raised when a schema fact cannot be written as DDL (a type the dialect has no clause for).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoRegen.RunRepoDdl (DRagLint.CLI.RepoRegen.pas) ?, DRagLint.FieldRepo.RegenSql.ConstraintStatement (DRagLint.FieldRepo.RegenSql.pas), DRagLint.FieldRepo.RegenSql.CreateTableStatement (DRagLint.FieldRepo.RegenSql.pas), DRagLint.FieldRepo.RegenSql.InlineType (DRagLint.FieldRepo.RegenSql.pas), DRagLint.FieldRepo.RegenSql.ReferencedColumns (DRagLint.FieldRepo.RegenSql.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoRegen, DRagLint.FieldRepo.RegenPlan, DRagLint.FieldRepo.RegenSql</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ERgSqlError = class(Exception);

/// <summary>The type part of a column declaration: the quoted domain name, or the inline type with its character
/// set (CHAR / VARCHAR / text BLOB).</summary>
/// <param name="pColumn">The column.</param>
/// <returns>E.g. "D_CODE", VARCHAR(40) CHARACTER SET UTF8, NUMERIC(15,2), BLOB SUB_TYPE 1 CHARACTER SET UTF8.</returns>
/// <exception cref="ERgSqlError">The inline type has no DDL clause (unknown type code, no length, odd charset).</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenPlan.BuildLoads (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.TypeKey (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenSql.ColumnDeclaration (DRagLint.FieldRepo.RegenSql.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenProc.QuoteName, DRagLint.FieldRepo.RegenSql.InlineType, DRagLint.FieldRepo.RegenSql.TypeFactsOf</para>
/// <para>Returns: QuoteName(pColumn.DomainName)</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.QuoteName"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.InlineType"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.TypeFactsOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ColumnTypeText(const pColumn: TFbColumn): string;

/// <summary>CREATE DOMAIN with type, default, NOT NULL, CHECK and COLLATE (file 10-domains.sql).</summary>
/// <param name="pDomain">The domain.</param>
/// <returns>One statement without terminator.</returns>
/// <exception cref="ERgSqlError">The domain type has no DDL clause.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenDdl.BuildPhasedDdl (DRagLint.FieldRepo.RegenDdl.pas), DRagLint.FieldRepo.RegenPlan.DomainStatementsOf (DRagLint.FieldRepo.RegenPlan.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenProc.QuoteName, DRagLint.FieldRepo.RegenSql.InlineType, DRagLint.FieldRepo.RegenSql.TypeFactsOf</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.QuoteName"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.InlineType"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.TypeFactsOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DomainStatement(const pDomain: TFbDomain): string;

/// <summary>CREATE TABLE with the stored columns only -- no key, no CHECK, no computed column (file 20-tables.sql).</summary>
/// <param name="pTable">The table; gtt-preserve / gtt-delete become CREATE GLOBAL TEMPORARY TABLE ... ON COMMIT.</param>
/// <param name="pModel">The model holding the table's columns and the domains.</param>
/// <returns>One statement; columns in Position order (ties by name).</returns>
/// <exception cref="ERgSqlError">The table has no stored column, or a column type has no DDL clause.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenDdl.BuildPhasedDdl (DRagLint.FieldRepo.RegenDdl.pas), DRagLint.FieldRepo.RegenPlan.TableStatementsOf (DRagLint.FieldRepo.RegenPlan.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenProc.QuoteName, DRagLint.FieldRepo.RegenSql.ColumnDeclaration, DRagLint.FieldRepo.RegenSql.TableColumns, System.SysUtils.Exception.CreateFmt, System.SysUtils.Format/2, System.SysUtils.TStringHelper.Join/2</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.QuoteName"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.ColumnDeclaration"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.TableColumns"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CreateTableStatement(const pTable: TFbTable; const pModel: TFbSchemaModel): string;

/// <summary>CREATE SEQUENCE with START WITH and INCREMENT BY (file 25-generators.sql).</summary>
/// <param name="pGenerator">The sequence.</param>
/// <returns>One statement.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenDdl.BuildPhasedDdl (DRagLint.FieldRepo.RegenDdl.pas), DRagLint.FieldRepo.RegenPlan.SequenceStatementsOf (DRagLint.FieldRepo.RegenPlan.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenProc.QuoteName, System.SysUtils.Format/2</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.QuoteName"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SequenceStatement(const pGenerator: TFbGenerator): string;

/// <summary>ALTER TABLE ADD CONSTRAINT for a PK, UNIQUE, CHECK or FOREIGN KEY constraint (files 40 / 50 / 55).</summary>
/// <param name="pConstraint">The constraint.</param>
/// <param name="pModel">The model; a FOREIGN KEY's referenced columns come from its RefConstraint there.</param>
/// <returns>One statement; the backing index name is kept with USING [DESC] INDEX when the model knows it. A name Firebird
/// made up (IsSystemConstraintName) is not replayed: the target names the constraint itself (v165 RG-B).</returns>
/// <exception cref="ERgSqlError">Unknown kind, a CHECK without text, or a FOREIGN KEY whose referenced constraint is
/// not in the model.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenDdl.ConstraintsOf (DRagLint.FieldRepo.RegenDdl.pas), DRagLint.FieldRepo.RegenPlan.ConstraintsOfKind (DRagLint.FieldRepo.RegenPlan.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenProc.QuoteName, DRagLint.FieldRepo.RegenSql.IsSystemConstraintName, DRagLint.FieldRepo.RegenSql.QuotedList, DRagLint.FieldRepo.RegenSql.ReferencedColumns, DRagLint.FieldRepo.RegenSql.RuleClause, DRagLint.FieldRepo.RegenSql.UsingIndex, System.SysUtils.Exception.CreateFmt</para>
/// <para>Returns: VHead + 'PRIMARY KEY (' + QuotedList(pConstraint.Columns) + ')' + UsingIndex(pConstraint); VHead + 'UNIQUE (' + QuotedList(pConstraint.Columns) + ')' + UsingIndex(pConstraint); VHead + 'FOREIGN KEY (' + QuotedList(pConstraint.Columns) + ') REFERENCES ' + QuoteName(pConstraint.RefTable); VHead + pConstraint.CheckSource</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.QuoteName"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.IsSystemConstraintName"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.QuotedList"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.ReferencedColumns"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.RuleClause"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ConstraintStatement(const pConstraint: TFbConstraint; const pModel: TFbSchemaModel): string;

/// <summary>True for a constraint name Firebird made up for an unnamed constraint (INTEG_ followed by digits): it is not a
/// schema fact, a new database numbers its own (its NOT NULL constraints take those numbers first).</summary>
/// <param name="pName">The constraint name.</param>
/// <returns>True for INTEG_&lt;digits&gt;.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenPlan.ConstraintFactName (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenSql.ConstraintStatement (DRagLint.FieldRepo.RegenSql.pas)</para>
/// <para>Calls: System.SysUtils.CharInSet/2, System.SysUtils.TStringHelper.StartsWith/1</para>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsSystemConstraintName(const pName: string): Boolean;

/// <summary>CREATE [UNIQUE] [DESCENDING] INDEX on columns or COMPUTED BY, plus ALTER INDEX INACTIVE when the index is
/// inactive (file 57-indices.sql).</summary>
/// <param name="pIndex">The index.</param>
/// <returns>One or two statements.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenDdl.BuildPhasedDdl (DRagLint.FieldRepo.RegenDdl.pas), DRagLint.FieldRepo.RegenPlan.IndexStatementsOf (DRagLint.FieldRepo.RegenPlan.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenProc.QuoteName, DRagLint.FieldRepo.RegenSql.QuotedList</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.QuoteName"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.QuotedList"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IndexStatements(const pIndex: TFbIndex): TArray<string>;

/// <summary>The computed columns of one table: ALTER TABLE ADD ... COMPUTED BY, then ALTER COLUMN POSITION back to the
/// source position (file 45-computed.sql).</summary>
/// <param name="pTable">Table name.</param>
/// <param name="pModel">The model.</param>
/// <returns>Two statements per computed column, in Position order; empty when the table has none.</returns>
/// <exception cref="ERgSqlError">A computed column type has no DDL clause.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenDdl.BuildPhasedDdl (DRagLint.FieldRepo.RegenDdl.pas), DRagLint.FieldRepo.RegenPlan.ComputedOf (DRagLint.FieldRepo.RegenPlan.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenProc.QuoteName, DRagLint.FieldRepo.RegenSql.InlineType, DRagLint.FieldRepo.RegenSql.TableColumns, DRagLint.FieldRepo.RegenSql.TypeFactsOf, System.SysUtils.Format/2</para>
/// <para>Returns: nil</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.QuoteName"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.InlineType"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.TableColumns"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.TypeFactsOf"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ComputedStatements(const pTable: string; const pModel: TFbSchemaModel): TArray<string>;

/// <summary>COMMENT ON for every described table, column, domain, sequence and index of the model (part of file
/// 90-comments.sql; procedural objects come from DRagLint.FieldRepo.RegenProc).</summary>
/// <param name="pModel">The model.</param>
/// <returns>Statements in kind order (domains, sequences, tables, columns, indices), each kind by name.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenDdl.BuildPhasedDdl (DRagLint.FieldRepo.RegenDdl.pas), DRagLint.FieldRepo.RegenPlan.CommentStatementsOf (DRagLint.FieldRepo.RegenPlan.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenProc.QuoteName, DRagLint.FieldRepo.RegenSql.CommentOn</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.QuoteName"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.CommentOn"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SchemaCommentStatements(const pModel: TFbSchemaModel): TArray<string>;

/// <summary>A plain SQL file: the header lines as -- comments, then every statement followed by ';'.</summary>
/// <param name="pHeader">Comment lines (without the -- prefix).</param>
/// <param name="pStatements">Statements without terminator.</param>
/// <returns>The text; every line ends with CRLF; same input = same text. With a character above 127 the first line says that the
/// file is UTF-8 and how isql reads it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenDdl.MakeFile (DRagLint.FieldRepo.RegenDdl.pas), DRagLint.FieldRepo.RegenPlan.BuildRegenPlan (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.SqlFile (DRagLint.FieldRepo.RegenPlan.pas)</para>
/// <para>Calls: DRagLint.Core.OutputEncoding.ScriptCharsetLine, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0, System.SysUtils.TStringHelper.Join/2</para>
/// <para>Returns: VBuilder.ToString</para>
/// <seealso cref="DRagLint.Core.OutputEncoding.ScriptCharsetLine"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
/// <seealso cref="System.SysUtils.TStringHelper.Join"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SqlFileText(const pHeader, pStatements: TArray<string>): string;

/// <summary>The stored columns of a table, or its computed ones, in Position order (ties by name).</summary>
/// <param name="pModel">The model.</param>
/// <param name="pTable">Table name (exact).</param>
/// <param name="pComputed">True = only COMPUTED BY columns; False = only stored ones.</param>
/// <returns>The columns.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenDdl.NoneRecordGaps.KeyIsSet (DRagLint.FieldRepo.RegenDdl.pas), DRagLint.FieldRepo.RegenDdl.NoneRow (DRagLint.FieldRepo.RegenDdl.pas), DRagLint.FieldRepo.RegenPlan.BuildLoads (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.FactMap (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenSql.ComputedStatements (DRagLint.FieldRepo.RegenSql.pas) (+2 more)</para>
/// <para>Calls: System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.Sort/1, System.Generics.Collections.TList.ToArray, System.SysUtils.CompareStr/2</para>
/// <para>Returns: VList.ToArray</para>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.Sort"/>
/// <seealso cref="System.Generics.Collections.TList.ToArray"/>
/// <seealso cref="System.SysUtils.CompareStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TableColumns(const pModel: TFbSchemaModel; const pTable: string; pComputed: Boolean): TArray<TFbColumn>;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.Core.OutputEncoding,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.DbProvider,
  DRagLint.FieldRepo.DbProviderFb,
  DRagLint.FieldRepo.RegenProc;

const
  FB_BLOB_TYPE = 261;
  BLOB_SUB_TEXT = 1;
  FB_CHAR_TYPE = 14;
  FB_VARCHAR_TYPE = 37;
  SUB_BINARY = 1;
  RULE_DEFAULT = 'RESTRICT';
  SYSTEM_PREFIX = 'RDB$';
  SYSTEM_CONSTRAINT_PREFIX = 'INTEG_';
  KIND_PK = 'PK';
  KIND_UNIQUE = 'UNIQUE';
  KIND_FK = 'FK';
  KIND_CHECK = 'CHECK';

function TypeFactsOf(pType, pSub, pLength, pChars, pScale, pPrecision: Integer; const pCharset: string): TFrTypeFacts;
begin
  Result := Default(TFrTypeFacts);
  Result.FieldType := pType;
  Result.SubType := pSub;
  Result.ByteLength := pLength;
  Result.CharLength := pChars;
  Result.Scale := pScale;
  Result.Precision := pPrecision;
  Result.Charset := pCharset;
end;

{ The inline type with its character set; '' never returned (raises instead). A CHAR / VARCHAR with sub type 1 is
  BINARY(n) / VARBINARY(n): "CHAR(n) CHARACTER SET OCTETS" is stored by Firebird 4 with sub type 0 (ORMDDL25). The
  regen target is always Firebird 4 or later, so the FB4 keywords are safe here (the alter-table dialect keeps OCTETS). }
function InlineType(const pFacts: TFrTypeFacts; const pWhat: string): string;
var
  VLength: Integer;
begin
  VLength := if pFacts.CharLength > 0 then pFacts.CharLength else pFacts.ByteLength;
  if (pFacts.SubType = SUB_BINARY) and (VLength > 0) and ((pFacts.FieldType = FB_CHAR_TYPE) or (pFacts.FieldType = FB_VARCHAR_TYPE)) then
    Exit(Format('%s(%d)', [if pFacts.FieldType = FB_CHAR_TYPE then 'BINARY' else 'VARBINARY', VLength]));
  Result := FirebirdDialect.TypeClause(pFacts, True);
  if Result = '' then
    raise ERgSqlError.CreateFmt('%s: type %d sub_type %d has no DDL clause', [pWhat, pFacts.FieldType, pFacts.SubType]);
  if (pFacts.FieldType = FB_BLOB_TYPE) and (pFacts.SubType = BLOB_SUB_TEXT) and (pFacts.Charset <> '') then
    Result := Result + ' CHARACTER SET ' + pFacts.Charset;
end;

function ColumnTypeText(const pColumn: TFbColumn): string;
begin
  if pColumn.DomainName <> '' then
    Exit(QuoteName(pColumn.DomainName));
  Result := InlineType(TypeFactsOf(pColumn.FieldType, pColumn.SubType, pColumn.FieldLength, pColumn.CharLength,
    pColumn.Scale, pColumn.Precision, pColumn.Charset), pColumn.TableName + '.' + pColumn.ColumnName);
end;

function FindDomain(const pModel: TFbSchemaModel; const pName: string; out pDomain: TFbDomain): Boolean;
var
  VDomain: TFbDomain;
begin
  for VDomain in pModel.Domains do
    if VDomain.Name = pName then
    begin
      pDomain := VDomain;
      Exit(True);
    end;
  pDomain := Default(TFbDomain);
  Result := False;
end;

function IdentityClause(const pColumn: TFbColumn): string;
begin
  Result := Format(' GENERATED %s AS IDENTITY (START WITH %d INCREMENT BY %d)',
    [if pColumn.Identity = fiAlways then 'ALWAYS' else 'BY DEFAULT', pColumn.IdentityStart, pColumn.IdentityIncrement]);
end;

/// <summary>A full column declaration for CREATE TABLE: name, type, identity, own default, NOT NULL, COLLATE.</summary>
/// <param name="pColumn">A stored (not computed) column.</param>
/// <param name="pModel">The model the column belongs to (its domains decide whether NOT NULL / COLLATE are the
/// domain's or the column's own).</param>
/// <returns>The declaration without a trailing comma.</returns>
/// <exception cref="ERgSqlError">As ColumnTypeText.</exception>
/// <remarks>
/// NOT NULL is written only when the domain does not already carry it; an identity column is NOT NULL by
/// itself and gets no clause. COLLATE only when it differs from the domain's.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenSql.CreateTableStatement (DRagLint.FieldRepo.RegenSql.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenProc.QuoteName, DRagLint.FieldRepo.RegenSql.ColumnTypeText, DRagLint.FieldRepo.RegenSql.FindDomain, DRagLint.FieldRepo.RegenSql.IdentityClause</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 15 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.QuoteName"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.ColumnTypeText"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.FindDomain"/>
/// <seealso cref="DRagLint.FieldRepo.RegenSql.IdentityClause"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ColumnDeclaration(const pColumn: TFbColumn; const pModel: TFbSchemaModel): string;
var
  VDomain: TFbDomain;
  VHasDomain: Boolean;
begin
  VHasDomain := (pColumn.DomainName <> '') and FindDomain(pModel, pColumn.DomainName, VDomain);
  Result := QuoteName(pColumn.ColumnName) + ' ' + ColumnTypeText(pColumn);
  if pColumn.Identity <> fiNone then
    Result := Result + IdentityClause(pColumn)
  else if pColumn.OwnDefaultSource <> '' then
    Result := Result + ' ' + pColumn.OwnDefaultSource;
  if (pColumn.NullFlag = 1) and (pColumn.Identity = fiNone) and not (VHasDomain and (VDomain.NullFlag = 1)) then
    Result := Result + ' NOT NULL';
  if (pColumn.Collation <> '') and not (VHasDomain and (VDomain.Collation = pColumn.Collation)) then
    Result := Result + ' COLLATE ' + pColumn.Collation;
end;

function DomainStatement(const pDomain: TFbDomain): string;
begin
  Result := 'CREATE DOMAIN ' + QuoteName(pDomain.Name) + ' AS ' + InlineType(TypeFactsOf(pDomain.FieldType,
    pDomain.SubType, pDomain.FieldLength, pDomain.CharLength, pDomain.Scale, pDomain.Precision, pDomain.Charset),
    'domain ' + pDomain.Name);
  if pDomain.DefaultSource <> '' then
    Result := Result + ' ' + pDomain.DefaultSource;
  if pDomain.NullFlag = 1 then
    Result := Result + ' NOT NULL';
  if pDomain.CheckSource <> '' then
    Result := Result + ' ' + pDomain.CheckSource;
  if pDomain.Collation <> '' then
    Result := Result + ' COLLATE ' + pDomain.Collation;
end;

function TableColumns(const pModel: TFbSchemaModel; const pTable: string; pComputed: Boolean): TArray<TFbColumn>;
var
  VColumn: TFbColumn;
  VList: TList<TFbColumn>;
begin
  VList := TList<TFbColumn>.Create;
  try
    for VColumn in pModel.Columns do
      if (VColumn.TableName = pTable) and ((VColumn.ComputedSource <> '') = pComputed) then
        VList.Add(VColumn);
    VList.Sort(TComparer<TFbColumn>.Construct(
      function(const pLeft, pRight: TFbColumn): Integer
      begin
        Result := pLeft.Position - pRight.Position;
        if Result = 0 then
          Result := CompareStr(pLeft.ColumnName, pRight.ColumnName);
      end));
    Result := VList.ToArray;
  finally
    VList.Free;
  end;
end;

function CreateTableStatement(const pTable: TFbTable; const pModel: TFbSchemaModel): string;
var
  VColumns: TArray<TFbColumn>;
  VParts: TArray<string>;
  VRows: string;
  VIsTemporary: Boolean;
  i: Integer;
begin
  VColumns := TableColumns(pModel, pTable.Name, False);
  if Length(VColumns) = 0 then
    raise ERgSqlError.CreateFmt('table %s has no stored column', [pTable.Name]);
  SetLength(VParts, Length(VColumns));
  for i := 0 to High(VColumns) do
    VParts[i] := ColumnDeclaration(VColumns[i], pModel);
  VRows := if pTable.RelationKind = REPO_RELKIND_GTT_PRESERVE then 'PRESERVE' else 'DELETE';
  VIsTemporary := (pTable.RelationKind = REPO_RELKIND_GTT_PRESERVE) or (pTable.RelationKind = REPO_RELKIND_GTT_DELETE);
  Result := if VIsTemporary then Format('CREATE GLOBAL TEMPORARY TABLE %s (%s) ON COMMIT %s ROWS', [QuoteName(pTable.Name),
    string.Join(', ', VParts), VRows]) else Format('CREATE TABLE %s (%s)', [QuoteName(pTable.Name), string.Join(', ', VParts)]);
end;

function SequenceStatement(const pGenerator: TFbGenerator): string;
begin
  Result := Format('CREATE SEQUENCE %s START WITH %d INCREMENT BY %d', [QuoteName(pGenerator.Name),
    pGenerator.InitialValue, pGenerator.IncrementBy]);
end;

function QuotedList(const pNames: TArray<string>): string;
var
  VParts: TArray<string>;
  i: Integer;
begin
  SetLength(VParts, Length(pNames));
  for i := 0 to High(pNames) do
    VParts[i] := QuoteName(pNames[i]);
  Result := string.Join(', ', VParts);
end;

function UsingIndex(const pConstraint: TFbConstraint): string;
begin
  Result := '';
  { a system name (RDB$PRIMARY7, RDB$FOREIGN3 ...) is Firebird's to give again }
  if (pConstraint.IndexName <> '') and not pConstraint.IndexName.StartsWith(SYSTEM_PREFIX) then
    Result := ' USING ' + (if pConstraint.IndexDescending then 'DESC ' else '') + 'INDEX ' + QuoteName(pConstraint.IndexName);
end;

function RuleClause(const pWord, pRule: string): string;
begin
  Result := '';
  if (pRule <> '') and not SameText(pRule, RULE_DEFAULT) then
    Result := ' ON ' + pWord + ' ' + pRule;
end;

function ReferencedColumns(const pConstraint: TFbConstraint; const pModel: TFbSchemaModel): TArray<string>;
var
  VCon: TFbConstraint;
begin
  for VCon in pModel.Constraints do
    if VCon.Name = pConstraint.RefConstraint then
      Exit(VCon.Columns);
  raise ERgSqlError.CreateFmt('foreign key %s: the referenced constraint %s is not in the plan',
    [pConstraint.Name, pConstraint.RefConstraint]);
end;

function IsSystemConstraintName(const pName: string): Boolean;
begin
  Result := pName.StartsWith(SYSTEM_CONSTRAINT_PREFIX) and (Length(pName) > Length(SYSTEM_CONSTRAINT_PREFIX));
  for var i := Length(SYSTEM_CONSTRAINT_PREFIX) + 1 to Length(pName) do
    Result := Result and CharInSet(pName[i], ['0'..'9']);
end;

function ConstraintStatement(const pConstraint: TFbConstraint; const pModel: TFbSchemaModel): string;
var
  VHead: string;
begin
  VHead := 'ALTER TABLE ' + QuoteName(pConstraint.TableName) + ' ADD ' +
    (if IsSystemConstraintName(pConstraint.Name) then '' else 'CONSTRAINT ' + QuoteName(pConstraint.Name) + ' ');
  if pConstraint.Kind = KIND_PK then
    Result := VHead + 'PRIMARY KEY (' + QuotedList(pConstraint.Columns) + ')' + UsingIndex(pConstraint)
  else if pConstraint.Kind = KIND_UNIQUE then
    Result := VHead + 'UNIQUE (' + QuotedList(pConstraint.Columns) + ')' + UsingIndex(pConstraint)
  else if pConstraint.Kind = KIND_FK then
    Result := VHead + 'FOREIGN KEY (' + QuotedList(pConstraint.Columns) + ') REFERENCES ' + QuoteName(pConstraint.RefTable)
      + ' (' + QuotedList(ReferencedColumns(pConstraint, pModel)) + ')' + RuleClause('UPDATE', pConstraint.UpdateRule)
      + RuleClause('DELETE', pConstraint.DeleteRule) + UsingIndex(pConstraint)
  else if (pConstraint.Kind = KIND_CHECK) and (pConstraint.CheckSource <> '') then
    Result := VHead + pConstraint.CheckSource
  else
    raise ERgSqlError.CreateFmt('constraint %s: kind %s without the facts to write it', [pConstraint.Name, pConstraint.Kind]);
end;

function IndexStatements(const pIndex: TFbIndex): TArray<string>;
var
  VText, VTail: string;
begin
  VText := 'CREATE ' + (if pIndex.Unique then 'UNIQUE ' else '') + (if pIndex.Descending then 'DESCENDING ' else '')
    + 'INDEX ' + QuoteName(pIndex.Name) + ' ON ' + QuoteName(pIndex.TableName) + ' ';
  VTail := if pIndex.ExpressionSource <> '' then 'COMPUTED BY ' + pIndex.ExpressionSource
    else '(' + QuotedList(pIndex.Segments) + ')';
  VText := VText + VTail;
  Result := [VText];
  if pIndex.Inactive then
    Result := Result + ['ALTER INDEX ' + QuoteName(pIndex.Name) + ' INACTIVE'];
end;

function ComputedStatements(const pTable: string; const pModel: TFbSchemaModel): TArray<string>;
var
  VColumn: TFbColumn;
  VType: string;
begin
  Result := nil;
  for VColumn in TableColumns(pModel, pTable, True) do
  begin
    VType := '';
    if (VColumn.DomainName = '') and (VColumn.FieldType <> 0) then { 0 = the DDL reader left the type to Firebird }
      VType := InlineType(TypeFactsOf(VColumn.FieldType, VColumn.SubType, VColumn.FieldLength, VColumn.CharLength,
        VColumn.Scale, VColumn.Precision, VColumn.Charset), pTable + '.' + VColumn.ColumnName) + ' ';
    Result := Result + [Format('ALTER TABLE %s ADD %s %sCOMPUTED BY %s', [QuoteName(pTable), QuoteName(VColumn.ColumnName),
      VType, VColumn.ComputedSource]), Format('ALTER TABLE %s ALTER COLUMN %s POSITION %d', [QuoteName(pTable),
      QuoteName(VColumn.ColumnName), VColumn.Position + 1])];
  end;
end;

function CommentOn(const pTarget, pText: string): string;
begin
  Result := 'COMMENT ON ' + pTarget + ' IS ' + QuoteText(pText);
end;

function SchemaCommentStatements(const pModel: TFbSchemaModel): TArray<string>;
var
  VDomain: TFbDomain;
  VGenerator: TFbGenerator;
  VTable: TFbTable;
  VColumn: TFbColumn;
  VIndex: TFbIndex;
begin
  Result := nil;
  for VDomain in pModel.Domains do
    if VDomain.Description <> '' then
      Result := Result + [CommentOn('DOMAIN ' + QuoteName(VDomain.Name), VDomain.Description)];
  for VGenerator in pModel.GeneratorFacts do
    if VGenerator.Description <> '' then
      Result := Result + [CommentOn('SEQUENCE ' + QuoteName(VGenerator.Name), VGenerator.Description)];
  for VTable in pModel.Tables do
    if VTable.Description <> '' then
      Result := Result + [CommentOn('TABLE ' + QuoteName(VTable.Name), VTable.Description)];
  for VColumn in pModel.Columns do
    if VColumn.Description <> '' then
      Result := Result + [CommentOn('COLUMN ' + QuoteName(VColumn.TableName) + '.' + QuoteName(VColumn.ColumnName),
        VColumn.Description)];
  for VIndex in pModel.Indices do
    if VIndex.Description <> '' then
      Result := Result + [CommentOn('INDEX ' + QuoteName(VIndex.Name), VIndex.Description)];
end;

function SqlFileText(const pHeader, pStatements: TArray<string>): string;
var
  VBuilder: TStringBuilder;
  VLine: string;
begin
  VBuilder := TStringBuilder.Create;
  try
    VBuilder.Append(ScriptCharsetLine(string.Join('', pHeader + pStatements)));
    for VLine in pHeader do
      VBuilder.Append('-- ').Append(VLine).Append(#13#10);
    for VLine in pStatements do
      VBuilder.Append(VLine).Append(';').Append(#13#10);
    Result := VBuilder.ToString;
  finally
    VBuilder.Free;
  end;
end;

end.
