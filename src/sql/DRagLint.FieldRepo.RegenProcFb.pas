unit DRagLint.FieldRepo.RegenProcFb;

{ drag-lint 1.63 -- lane RG-PROC (PLAN-163 G3 + N2): the Firebird half of procedural-object regeneration.
  ReadProceduralObjects reads the catalog of a source database in ONE read-only SNAPSHOT transaction;
  RebuildAndCompare builds a SECOND database from that extraction (a NEW local file, never the source) and diffs
  the two extracts: anything the source has and the rebuilt file lacks is a MISS of the regeneration, by name.
  Measured on Firebird 4.0 embedded (procedure / function source = the text after AS, trigger source starts with
  AS, view source = the SELECT, package sources = the text after AS). }

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.RegenProc;

type
  /// <summary>Raised for a refused target or source of RebuildAndCompare.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.RegenProcFb.RequireNewLocalTarget (DRagLint.FieldRepo.RegenProcFb.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenProcFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ERgProcFbError = class(Exception);

  /// <summary>The outcome of RebuildAndCompare.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenProcFb.pas) ?, DRagLint.FieldRepo.RegenProcFb.ApplyAll (DRagLint.FieldRepo.RegenProcFb.pas) ?, DRagLint.FieldRepo.RegenProcFb.RebuildAndCompare (DRagLint.FieldRepo.RegenProcFb.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenProcFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgRebuildResult = record
    /// <summary>The extract of the source database (skipped objects marked, still present).</summary>
    Source: TRgExtract;
    /// <summary>The extract read back from the rebuilt database.</summary>
    Rebuilt: TRgExtract;
    /// <summary>Statements of the table / domain / sequence shell (the stand-in for regen-plan files 10-25).</summary>
    ShellStatements: Integer;
    /// <summary>Statements that ran without error (shell + 70 + 80 + 90).</summary>
    Applied: Integer;
    /// <summary>One line per failed statement: its first line, then the server message.</summary>
    Failures: TArray<string>;
    /// <summary>CompareExtracts(Source, Rebuilt).</summary>
    Differences: TArray<TRgDifference>;
  end;

/// <summary>Reads every procedural object, role, grant, description and procedural dependency of a database.</summary>
/// <param name="pConnection">An open FireDAC Firebird connection; only read through a read-only SNAPSHOT
/// transaction this function starts and rolls back.</param>
/// <param name="pSkip">Object names to mark skipped ("told to skip"); case-sensitive, as stored.</param>
/// <returns>The extract. External (UDR / UDF) routines and DDL triggers are present with a SkipReason.</returns>
/// <remarks>
/// Implicit owner grants (user = grantor) and system objects are left out. Package members are part of
/// their package, not separate objects. Not thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenProcFb.RebuildAndCompare (DRagLint.FieldRepo.RegenProcFb.pas), DRagLint.FieldRepo.RegenVerifyFb.ReadDbFacts (DRagLint.FieldRepo.RegenVerifyFb.pas), DRagLint.FieldRepo.RegenVerifyFb.ReadSourceForPlan (DRagLint.FieldRepo.RegenVerifyFb.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.RegenProcFb.EndReadOnly, DRagLint.FieldRepo.RegenProcFb.ReadComments, DRagLint.FieldRepo.RegenProcFb.ReadGrants, DRagLint.FieldRepo.RegenProcFb.ReadOthers, DRagLint.FieldRepo.RegenProcFb.ReadRoutines, DRagLint.FieldRepo.RegenProcFb.ReadStructure, DRagLint.FieldRepo.RegenProcFb.StartReadOnly</para>
/// <para>Returns: Default(TRgExtract)</para>
/// <seealso cref="DRagLint.FieldRepo.RegenProcFb.EndReadOnly"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProcFb.ReadComments"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProcFb.ReadGrants"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProcFb.ReadOthers"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProcFb.ReadRoutines"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadProceduralObjects(pConnection: TFDConnection; const pSkip: array of string): TRgExtract;  // dl:ok unused-public-symbol@6ec9 -- public API of the RG-PROC engine: tests\fieldrepo\regen\proc\RegenProcTests.dpr calls it now, the 1.64 RG-CLI repo regen verbs will (no CLI caller in 1.63 by plan)

/// <summary>The minimal table shell a procedural rebuild needs: CREATE DOMAIN, CREATE SEQUENCE, CREATE TABLE
/// with column types, NOT NULL and the primary key (no other constraint, no index, no data).</summary>
/// <param name="pConnection">An open source connection; read-only SNAPSHOT transaction as above.</param>
/// <returns>Statements in creation order. Computed and identity columns become plain columns of their type;
/// global temporary tables keep their ON COMMIT kind.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.GetItem</exception>
/// <remarks>
/// A stand-in for regen-plan files 10 / 20 / 25 (lanes RG-PLAN / RG-DIALECT) used only by
/// RebuildAndCompare.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenProcFb.RebuildAndCompare (DRagLint.FieldRepo.RegenProcFb.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.DbProvider.IFrDbDialect.CreateDomain, DRagLint.FieldRepo.DbProvider.IFrDbDialect.TypeClause, DRagLint.FieldRepo.DbProviderFb.FirebirdDialect, DRagLint.FieldRepo.RegenProc.QuoteName, DRagLint.FieldRepo.RegenProcFb.EndReadOnly, DRagLint.FieldRepo.RegenProcFb.Rows, DRagLint.FieldRepo.RegenProcFb.StartReadOnly, DRagLint.FieldRepo.RegenProcFb.TypeFromRow, DRagLint.FieldRepo.RegenProcFb.UserObject, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.TStringHelper.StartsWith/1</para>
/// <para>Complexity: 12 (cyclomatic, outer body), 63 lines (full implementation)</para>
/// <para>SQL: reads RDB$GENERATORS, RDB$INDEX_SEGMENTS, RDB$RELATION_CONSTRAINTS, RDB$RELATIONS</para>
/// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.CreateDomain"/>
/// <seealso cref="DRagLint.FieldRepo.DbProvider.IFrDbDialect.TypeClause"/>
/// <seealso cref="DRagLint.FieldRepo.DbProviderFb.FirebirdDialect"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.QuoteName"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProcFb.EndReadOnly"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadShellStatements(pConnection: TFDConnection): TArray<string>;  // dl:ok unused-public-symbol@8d10 -- public API of the RG-PROC engine: tests\fieldrepo\regen\proc\RegenProcTests.dpr calls it now, the 1.64 RG-CLI repo regen verbs will (no CLI caller in 1.63 by plan)

/// <summary>N2: extracts the source, creates a NEW database file, applies shell + 70 + 80 + 90 to it, reads it
/// back and compares.</summary>
/// <param name="pSourceConnection">FireDAC string of the source; DRagLint.Sql.FbConnString rules apply; it is
/// only read.</param>
/// <param name="pTargetConnection">FireDAC string whose Database is a local absolute path (X:\...) of a file that
/// does not exist yet; the function adds OpenMode=Create itself.</param>
/// <param name="pSkip">Object names not to recreate (the positive control: each must come back as a MISS).</param>
/// <returns>The extracts, the failed statements and the differences.</returns>
/// <exception cref="ERgProcFbError">The target names no file, a server (host:, \\, inet://, xnet://), an existing
/// file or the source file, or carries OpenMode / CreateDatabase / DropDatabase / Server / Port / Protocol / a
/// non-FB DriverID.</exception>
/// <exception cref="EFbConnStringError">The source string is refused by DRagLint.Sql.FbConnString.</exception>
/// <remarks>
/// Each statement runs in its own transaction; a failing statement is recorded and the build goes on,
/// so everything that depends on it shows up as a MISS too. The target file stays on disk for the caller (a
/// scratch file). The database default character set and page size are taken from the source.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: Default, DRagLint.FieldRepo.FbImport.OpenSourceConnection, DRagLint.FieldRepo.RegenProc.CommentStatements, DRagLint.FieldRepo.RegenProc.CompareExtracts, DRagLint.FieldRepo.RegenProc.GrantStatements, DRagLint.FieldRepo.RegenProc.ProceduralStatements, DRagLint.FieldRepo.RegenProcFb.ApplyAll, DRagLint.FieldRepo.RegenProcFb.ConnectionPairs, DRagLint.FieldRepo.RegenProcFb.ConnectionValue, DRagLint.FieldRepo.RegenProcFb.EndReadOnly (+10 more)</para>
/// <para>Returns: Default(TRgRebuildResult)</para>
/// <para>SQL: reads MON$DATABASE, RDB$DATABASE</para>
/// <seealso cref="DRagLint.FieldRepo.FbImport.OpenSourceConnection"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.CommentStatements"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.CompareExtracts"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.GrantStatements"/>
/// <seealso cref="DRagLint.FieldRepo.RegenProc.ProceduralStatements"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RebuildAndCompare(const pSourceConnection, pTargetConnection: string; const pSkip: array of string): TRgRebuildResult;  // dl:ok unused-public-symbol@af1e -- public API of the RG-PROC engine: tests\fieldrepo\regen\proc\RegenProcTests.dpr calls it now, the 1.64 RG-CLI repo regen verbs will (no CLI caller in 1.63 by plan)

implementation

uses
  System.Classes,
  System.StrUtils,
  System.RegularExpressions,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  FireDAC.Stan.Option,
  DRagLint.Sql.FbConnString,
  DRagLint.FieldRepo.DbProvider,
  DRagLint.FieldRepo.DbProviderFb,
  DRagLint.FieldRepo.FbImport;

type
  TRow = TArray<string>;

const
  { RDB$FIELDS type columns, in TypeFromRow order; F = RDB$FIELDS, CS = RDB$CHARACTER_SETS }
  TYPE_COLUMNS = 'F.RDB$FIELD_TYPE, F.RDB$FIELD_SUB_TYPE, F.RDB$FIELD_LENGTH, F.RDB$CHARACTER_LENGTH, F.RDB$FIELD_SCALE, ' +
    'F.RDB$FIELD_PRECISION, TRIM(CS.RDB$CHARACTER_SET_NAME)';
  TYPE_JOIN = ' LEFT JOIN RDB$FIELDS F ON F.RDB$FIELD_NAME = X.RDB$FIELD_SOURCE' +
    ' LEFT JOIN RDB$CHARACTER_SETS CS ON CS.RDB$CHARACTER_SET_ID = F.RDB$CHARACTER_SET_ID' +
    ' LEFT JOIN RDB$COLLATIONS CO ON CO.RDB$COLLATION_ID = X.RDB$COLLATION_ID AND CO.RDB$CHARACTER_SET_ID = F.RDB$CHARACTER_SET_ID';
  { declaration columns of a parameter / argument row X, in Declaration order }
  DECL_COLUMNS = 'TRIM(X.RDB$FIELD_SOURCE), %s, TRIM(X.RDB$RELATION_NAME), TRIM(X.RDB$FIELD_NAME), X.RDB$NULL_FLAG, ' +
    'X.RDB$DEFAULT_SOURCE, TRIM(CO.RDB$COLLATION_NAME), ' + TYPE_COLUMNS;
  USER_OBJECT = 'COALESCE(%s.RDB$SYSTEM_FLAG, 0) = 0';
  FLAG_SET = '1';
  MECHANISM_TYPE_OF = '1';
  IMPLICIT_DOMAIN = 'RDB$';
  SYSTEM_PREFIXES: array[0..2] of string = ('RDB$', 'MON$', 'SEC$');
  REL_GTT_PRESERVE = '4';
  { column offsets: the type columns inside DECL_COLUMNS; DECL_COLUMNS after owner, name, output flag; the type
    columns of a shell column row after relation, name, source, null flag }
  DECL_TYPE_AT = 7;
  ROW_DECL_AT = 3;
  SHELL_TYPE_AT = 4;
  LOCAL_FILE_PATTERN = '^[A-Za-z]:\\[^:]+$';
  REL_GTT_DELETE = '5';
  OT_RELATION = 0;
  OT_VIEW = 1;
  OT_TRIGGER = 2;
  OT_PROCEDURE = 5;
  OT_EXCEPTION = 7;
  OT_USER = 8;
  OT_DOMAIN = 9;
  OT_ROLE = 13;
  OT_SEQUENCE = 14;
  OT_FUNCTION = 15;
  OT_PACKAGE = 18;
  DT_VIEW = '1';
  DT_PACKAGE = '18';
  GRANTEE_PUBLIC = 'PUBLIC';
  SKIP_TOLD = 'told to skip';
  SKIP_EXTERNAL = 'external routine (engine %s%s): its body is not in the catalog';
  SKIP_DDL_TRIGGER = 'DDL trigger: not recreated by this version';
  DEFAULT_PAGE_SIZE = '8192';
  KEYS_REFUSED_IN_TARGET: array[0..5] of string = ('OpenMode', 'CreateDatabase', 'DropDatabase', 'Server', 'Port', 'Protocol');

{ ---------- reading ---------- }

function StartReadOnly(pConnection: TFDConnection): TFDTransaction;
begin
  Result := TFDTransaction.Create(nil);
  try
    Result.Connection := pConnection;
    Result.Options.ReadOnly := True;
    Result.Options.Isolation := xiSnapshot;
    Result.Options.AutoStart := False;
    Result.Options.AutoStop := False;
    Result.Options.AutoCommit := False;
    Result.Options.DisconnectAction := xdRollback;
    Result.StartTransaction;
  except
    Result.Free;
    raise;
  end;
end;

procedure EndReadOnly(pTransaction: TFDTransaction);
begin
  try
    if pTransaction.Active then
      pTransaction.Rollback;
  finally
    pTransaction.Free;  // dl:ok free-of-parameter@78f3 -- REVIEWED 2026-12-01: REVIEWED 2026-12-01 RG-PROC: EndReadOnly is the ownership sink of StartReadOnly by design; every caller drops its reference after it
  end;
end;

{ NULL reads as '' -- every caller treats '' and NULL alike }
function Rows(pTransaction: TFDTransaction; const pSql: string): TArray<TRow>;
var
  VQuery: TFDQuery;
  VRow: TRow;
  VIndex: Integer;
begin
  Result := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pTransaction.Connection;
    VQuery.Transaction := pTransaction;
    VQuery.ResourceOptions.MacroCreate := False;
    VQuery.ResourceOptions.MacroExpand := False;
    VQuery.ResourceOptions.EscapeExpand := False;
    VQuery.ResourceOptions.ParamCreate := False;
    VQuery.ResourceOptions.ParamExpand := False;
    VQuery.Open(pSql);
    while not VQuery.Eof do
    begin
      VRow := nil;
      SetLength(VRow, VQuery.FieldCount);
      for VIndex := 0 to VQuery.FieldCount - 1 do
        VRow[VIndex] := if VQuery.Fields[VIndex].IsNull then '' else VQuery.Fields[VIndex].AsString;
      Result := Result + [VRow];
      VQuery.Next;
    end;
    VQuery.Close;
  finally
    VQuery.Free;
  end;
end;

function UserObject(const pAlias: string): string;
begin
  Result := Format(USER_OBJECT, [pAlias]);
end;

function TypeFromRow(const pRow: TRow; pFirst: Integer): TFrTypeFacts;
begin
  Result.FieldType := StrToIntDef(pRow[pFirst], 0);  // dl:ok index-possibly-out-of-range@c58f -- REVIEWED 2026-12-01: REVIEWED 2026-12-01 RG-PROC: pFirst is a fixed column offset into a row whose width the query in this unit fixes (TYPE_COLUMNS)
  Result.SubType := StrToIntDef(pRow[pFirst + 1], 0);
  Result.ByteLength := StrToIntDef(pRow[pFirst + 2], 0);
  Result.CharLength := StrToIntDef(pRow[pFirst + 3], 0);
  Result.Scale := StrToIntDef(pRow[pFirst + 4], 0);
  Result.Precision := StrToIntDef(pRow[pFirst + 5], 0);
  Result.Charset := pRow[pFirst + 6];
  Result.Collation := '';
end;

{ a DECL_COLUMNS row from column pFirst on: TYPE OF COLUMN / domain / plain type, then NOT NULL, COLLATE, default }
function Declaration(const pRow: TRow; pFirst: Integer): string;
var
  VSource, VMechanism, VRelation, VField: string;
begin
  VSource := pRow[pFirst];  // dl:ok index-possibly-out-of-range@0b87 -- REVIEWED 2026-12-01: REVIEWED 2026-12-01 RG-PROC: pFirst is a fixed column offset into a row whose width the query in this unit fixes (DECL_COLUMNS)
  VMechanism := pRow[pFirst + 1];
  VRelation := pRow[pFirst + 2];
  VField := pRow[pFirst + 3];
  if (VRelation <> '') and (VField <> '') and (VMechanism = MECHANISM_TYPE_OF) then
    Result := 'TYPE OF COLUMN ' + QuoteName(VRelation) + '.' + QuoteName(VField)
  else if (VSource <> '') and not VSource.StartsWith(IMPLICIT_DOMAIN) then
    Result := (if VMechanism = MECHANISM_TYPE_OF then 'TYPE OF ' else '') + QuoteName(VSource)
  else
    Result := FirebirdDialect.TypeClause(TypeFromRow(pRow, pFirst + DECL_TYPE_AT), True);
  if pRow[pFirst + 4] = FLAG_SET then
    Result := Result + ' NOT NULL';
  if pRow[pFirst + 6] <> '' then
    Result := Result + ' COLLATE ' + pRow[pFirst + 6];
  if pRow[pFirst + 5] <> '' then
    Result := Result + ' ' + Trim(pRow[pFirst + 5]);
end;

function IsSystemName(const pName: string): Boolean;
var
  VPrefix: string;
begin
  for VPrefix in SYSTEM_PREFIXES do
    if pName.StartsWith(VPrefix) then
      Exit(True);
  Result := False;
end;

function NewObject(pKind: TRgKind; const pName, pSource: string): TRgObject;
begin
  Result := Default(TRgObject);
  Result.Kind := pKind;
  Result.Name := pName;
  Result.Source := pSource;
end;

function ExternalReason(const pEngine, pModule: string): string;
begin
  Result := Format(SKIP_EXTERNAL, [pEngine, if pModule = '' then '' else ', module ' + pModule]);
end;

procedure AddParams(var pObjects: TArray<TRgObject>; const pIndex: TDictionary<string, Integer>; const pRows: TArray<TRow>);
var
  VRow: TRow;
  VParam: TRgParam;
  VAt: Integer;
begin
  { row: owner, name, is-output, DECL_COLUMNS }
  for VRow in pRows do
    if pIndex.TryGetValue(VRow[0], VAt) then
    begin
      VParam.Name := VRow[1];
      VParam.IsOutput := VRow[2] = FLAG_SET;
      VParam.Declaration := Declaration(VRow, ROW_DECL_AT);
      pObjects[VAt].Params := pObjects[VAt].Params + [VParam];
    end;
end;

{ row: function, position, mechanism, type, sub type, length, scale, precision, charset name, bytes per char }
function ReadUdfArgs(pTransaction: TFDTransaction): TArray<TRow>;
begin
  Result := Rows(pTransaction, 'SELECT TRIM(A.RDB$FUNCTION_NAME), A.RDB$ARGUMENT_POSITION, A.RDB$MECHANISM, A.RDB$FIELD_TYPE, ' +
    'COALESCE(A.RDB$FIELD_SUB_TYPE, 0), COALESCE(A.RDB$FIELD_LENGTH, 0), COALESCE(A.RDB$FIELD_SCALE, 0), ' +
    'COALESCE(A.RDB$FIELD_PRECISION, 0), TRIM(CS.RDB$CHARACTER_SET_NAME), COALESCE(CS.RDB$BYTES_PER_CHARACTER, 1) ' +
    'FROM RDB$FUNCTION_ARGUMENTS A JOIN RDB$FUNCTIONS F ON F.RDB$FUNCTION_NAME = A.RDB$FUNCTION_NAME AND F.RDB$PACKAGE_NAME IS NULL ' +
    'LEFT JOIN RDB$CHARACTER_SETS CS ON CS.RDB$CHARACTER_SET_ID = A.RDB$CHARACTER_SET_ID ' +
    'WHERE A.RDB$PACKAGE_NAME IS NULL AND F.RDB$MODULE_NAME IS NOT NULL AND F.RDB$ENGINE_NAME IS NULL ORDER BY 1, 2');
end;

function UdfArgsFor(const pRows: TArray<TRow>; const pName: string): TArray<TRgUdfArg>;
const
  AT_POSITION = 1;
  AT_MECHANISM = 2;
  AT_TYPE = 3;
  AT_SUB_TYPE = 4;
  AT_LENGTH = 5;
  AT_SCALE = 6;
  AT_PRECISION = 7;
  AT_CHARSET = 8;
  AT_BYTES = 9;
var
  VArg: TRgUdfArg;
begin
  Result := nil;
  for var VRow in pRows do
    if VRow[0] = pName then
    begin
      VArg.Position := StrToIntDef(VRow[AT_POSITION], 0);
      VArg.Mechanism := StrToIntDef(VRow[AT_MECHANISM], 1);
      VArg.FieldType := StrToIntDef(VRow[AT_TYPE], 0);
      VArg.SubType := StrToIntDef(VRow[AT_SUB_TYPE], 0);
      VArg.Length := StrToIntDef(VRow[AT_LENGTH], 0);
      VArg.Scale := StrToIntDef(VRow[AT_SCALE], 0);
      VArg.Precision := StrToIntDef(VRow[AT_PRECISION], 0);
      VArg.Charset := VRow[AT_CHARSET];
      VArg.BytesPerChar := StrToIntDef(VRow[AT_BYTES], 1);
      Result := Result + [VArg];
    end;
end;

procedure ReadRoutines(pTransaction: TFDTransaction; var pObjects: TArray<TRgObject>);
var
  VRow: TRow;
  VIndex: TDictionary<string, Integer>;
  VObject: TRgObject;
  VReturnAt: TDictionary<string, string>;
  VReturn, VWhy: string;
  VUdfRows: TArray<TRow>;
begin
  VIndex := TDictionary<string, Integer>.Create;
  VReturnAt := TDictionary<string, string>.Create;
  try
    for VRow in Rows(pTransaction, 'SELECT TRIM(X.RDB$PROCEDURE_NAME), X.RDB$PROCEDURE_SOURCE, TRIM(X.RDB$ENGINE_NAME), TRIM(X.RDB$ENTRYPOINT) ' +
      'FROM RDB$PROCEDURES X WHERE ' + UserObject('X') + ' AND X.RDB$PACKAGE_NAME IS NULL ORDER BY 1') do
    begin
      VObject := NewObject(rgkProcedure, VRow[0], VRow[1]);
      if VRow[2] <> '' then
        VObject.SkipReason := ExternalReason(VRow[2], '');
      VIndex.Add('P' + VObject.Name, Length(pObjects));
      pObjects := pObjects + [VObject];
    end;
    VUdfRows := ReadUdfArgs(pTransaction);
    for VRow in Rows(pTransaction, 'SELECT TRIM(X.RDB$FUNCTION_NAME), X.RDB$FUNCTION_SOURCE, TRIM(X.RDB$ENGINE_NAME), TRIM(X.RDB$MODULE_NAME), ' +
      'X.RDB$RETURN_ARGUMENT, X.RDB$DETERMINISTIC_FLAG, TRIM(X.RDB$ENTRYPOINT) FROM RDB$FUNCTIONS X WHERE ' + UserObject('X') +
      ' AND X.RDB$PACKAGE_NAME IS NULL ORDER BY 1') do
    begin
      VObject := NewObject(rgkFunction, VRow[0], VRow[1]);
      VObject.Deterministic := VRow[5] = FLAG_SET;
      { a legacy UDF (module, no engine) is declared again from its catalog rows (v166 RG-C); UDR routines stay skipped }
      if (VRow[2] = '') and (VRow[3] <> '') then
      begin
        if not UdfDeclaration(VObject.Name, VRow[3], VRow[6], StrToIntDef(VRow[4], 0), UdfArgsFor(VUdfRows, VObject.Name),
          VObject.Declaration, VWhy) then
          VObject.SkipReason := VWhy;
      end
      else if (VRow[2] <> '') or (VRow[3] <> '') then
        VObject.SkipReason := ExternalReason(VRow[2], VRow[3]);
      VReturnAt.Add(VObject.Name, VRow[4]);
      VIndex.Add('F' + VObject.Name, Length(pObjects));
      pObjects := pObjects + [VObject];
    end;
    { procedure parameters: inputs (type 0) first, then outputs, each by number }
    AddParams(pObjects, VIndex, Rows(pTransaction, 'SELECT ''P'' || TRIM(X.RDB$PROCEDURE_NAME), TRIM(X.RDB$PARAMETER_NAME), X.RDB$PARAMETER_TYPE, ' +
      Format(DECL_COLUMNS, ['X.RDB$PARAMETER_MECHANISM']) + ' FROM RDB$PROCEDURE_PARAMETERS X' + TYPE_JOIN +
      ' WHERE X.RDB$PACKAGE_NAME IS NULL AND ' + UserObject('X') + ' ORDER BY 1, 3, X.RDB$PARAMETER_NUMBER'));
    { function arguments: the RETURN argument becomes Returns, the others inputs }
    for VRow in Rows(pTransaction, 'SELECT TRIM(X.RDB$FUNCTION_NAME), TRIM(X.RDB$ARGUMENT_NAME), X.RDB$ARGUMENT_POSITION, ' +
      Format(DECL_COLUMNS, ['X.RDB$ARGUMENT_MECHANISM']) + ' FROM RDB$FUNCTION_ARGUMENTS X' + TYPE_JOIN +
      ' WHERE X.RDB$PACKAGE_NAME IS NULL AND ' + UserObject('X') + ' ORDER BY 1, 3') do
      if VReturnAt.TryGetValue(VRow[0], VReturn) and (VReturn = VRow[2]) then
        pObjects[VIndex['F' + VRow[0]]].Returns := Declaration(VRow, ROW_DECL_AT)
      else
        AddParams(pObjects, VIndex, [['F' + VRow[0], VRow[1], ''] + Copy(VRow, ROW_DECL_AT, MaxInt)]);
  finally
    VReturnAt.Free;
    VIndex.Free;
  end;
end;

procedure ReadOthers(pTransaction: TFDTransaction; var pObjects: TArray<TRgObject>);
var
  VRow: TRow;
  VObject: TRgObject;
  VText: string;
begin
  for VRow in Rows(pTransaction, 'SELECT TRIM(X.RDB$EXCEPTION_NAME), X.RDB$MESSAGE FROM RDB$EXCEPTIONS X WHERE ' + UserObject('X') + ' ORDER BY 1') do
    pObjects := pObjects + [NewObject(rgkException, VRow[0], VRow[1])];
  for VRow in Rows(pTransaction, 'SELECT TRIM(X.RDB$PACKAGE_NAME), X.RDB$PACKAGE_HEADER_SOURCE, X.RDB$PACKAGE_BODY_SOURCE FROM RDB$PACKAGES X WHERE ' +
    UserObject('X') + ' ORDER BY 1') do
  begin
    VObject := NewObject(rgkPackage, VRow[0], VRow[1]);
    VObject.BodySource := VRow[2];
    pObjects := pObjects + [VObject];
  end;
  for VRow in Rows(pTransaction, 'SELECT TRIM(X.RDB$RELATION_NAME), X.RDB$VIEW_SOURCE FROM RDB$RELATIONS X WHERE X.RDB$VIEW_BLR IS NOT NULL AND ' +
    UserObject('X') + ' ORDER BY 1') do
    pObjects := pObjects + [NewObject(rgkView, VRow[0], VRow[1])];
  for VRow in Rows(pTransaction, 'SELECT TRIM(X.RDB$TRIGGER_NAME), TRIM(X.RDB$RELATION_NAME), X.RDB$TRIGGER_TYPE, X.RDB$TRIGGER_SEQUENCE, ' +
    'X.RDB$TRIGGER_INACTIVE, X.RDB$TRIGGER_SOURCE, TRIM(X.RDB$ENGINE_NAME) FROM RDB$TRIGGERS X WHERE ' + UserObject('X') + ' ORDER BY 1') do
  begin
    VObject := NewObject(rgkTrigger, VRow[0], VRow[5]);
    VObject.Relation := VRow[1];
    VObject.TriggerType := StrToInt64Def(VRow[2], 0);
    VObject.Position := StrToIntDef(VRow[3], 0);
    VObject.Inactive := VRow[4] = FLAG_SET;
    if VRow[6] <> '' then
      VObject.SkipReason := ExternalReason(VRow[6], '')
    else if not TriggerTypeText(VObject.TriggerType, VText) then
      VObject.SkipReason := SKIP_DDL_TRIGGER;
    pObjects := pObjects + [VObject];
  end;
end;

{ view columns, DependsOn of views and package headers, and the dependency lines of procedural dependents }
procedure ReadStructure(pTransaction: TFDTransaction; var pExtract: TRgExtract);
var
  VIndex: TDictionary<string, Integer>;
  VAt, VI: Integer;
  VRow: TRow;
  VOrdered: Boolean;
begin
  VIndex := TDictionary<string, Integer>.Create;
  try
    for VI := 0 to High(pExtract.Objects) do
      VIndex.AddOrSetValue(pExtract.Objects[VI].Name, VI);
    for VRow in Rows(pTransaction, 'SELECT TRIM(RF.RDB$RELATION_NAME), TRIM(RF.RDB$FIELD_NAME) FROM RDB$RELATION_FIELDS RF ' +
      'JOIN RDB$RELATIONS X ON X.RDB$RELATION_NAME = RF.RDB$RELATION_NAME WHERE X.RDB$VIEW_BLR IS NOT NULL AND ' + UserObject('X') +
      ' ORDER BY 1, RF.RDB$FIELD_POSITION') do
      if VIndex.TryGetValue(VRow[0], VAt) then
        pExtract.Objects[VAt].ViewColumns := pExtract.Objects[VAt].ViewColumns + [VRow[1]];
    for VRow in Rows(pTransaction, 'SELECT X.RDB$DEPENDENT_TYPE, TRIM(X.RDB$DEPENDENT_NAME), X.RDB$DEPENDED_ON_TYPE, TRIM(X.RDB$DEPENDED_ON_NAME), ' +
      'TRIM(X.RDB$FIELD_NAME), TRIM(X.RDB$PACKAGE_NAME) FROM RDB$DEPENDENCIES X WHERE X.RDB$DEPENDENT_TYPE IN (1, 2, 5, 15, 18, 19) ' +
      'ORDER BY 1, 2, 3, 4, 5, 6') do
    begin
      { only dependents this extract holds: a CHECK-constraint trigger is the table's, not ours }
      if not VIndex.TryGetValue(if VRow[5] <> '' then VRow[5] else VRow[1], VAt) then
        Continue;
      pExtract.Dependencies := pExtract.Dependencies + [Format('%s:%s%s -> %s:%s%s', [VRow[0], VRow[1],
        if VRow[5] = '' then '' else ' (' + VRow[5] + ')', VRow[2], VRow[3], if VRow[4] = '' then '' else '.' + VRow[4]])];
      VOrdered := ((VRow[0] = DT_VIEW) and (pExtract.Objects[VAt].Kind = rgkView)) or ((VRow[0] = DT_PACKAGE) and (pExtract.Objects[VAt].Kind = rgkPackage));
      if VOrdered and (VRow[3] <> VRow[1]) and (IndexStr(VRow[3], pExtract.Objects[VAt].DependsOn) < 0) then
        pExtract.Objects[VAt].DependsOn := pExtract.Objects[VAt].DependsOn + [VRow[3]];
    end;
  finally
    VIndex.Free;
  end;
end;

function PrivilegeWord(const pCode: string): string;
begin
  if pCode = 'S' then Result := 'SELECT'
  else if pCode = 'I' then Result := 'INSERT'
  else if pCode = 'U' then Result := 'UPDATE'
  else if pCode = 'D' then Result := 'DELETE'
  else if pCode = 'R' then Result := 'REFERENCES'
  else if pCode = 'X' then Result := 'EXECUTE'
  else if pCode = 'G' then Result := 'USAGE'
  else Result := '';
end;

function ObjectWord(pType: Integer): string;
begin
  case pType of
    OT_RELATION: Result := ' ';
    OT_PROCEDURE: Result := ' PROCEDURE ';
    OT_FUNCTION: Result := ' FUNCTION ';
    OT_PACKAGE: Result := ' PACKAGE ';
    OT_EXCEPTION: Result := ' EXCEPTION ';
    OT_SEQUENCE: Result := ' SEQUENCE ';
    OT_DOMAIN: Result := ' DOMAIN ';
  else
    Result := '';
  end;
end;

function Grantee(pType: Integer; const pName: string): string;
begin
  case pType of
    OT_USER: Result := if pName = GRANTEE_PUBLIC then GRANTEE_PUBLIC else 'USER ' + QuoteName(pName);
    OT_ROLE: Result := 'ROLE ' + QuoteName(pName);
    OT_PROCEDURE: Result := 'PROCEDURE ' + QuoteName(pName);
    OT_FUNCTION: Result := 'FUNCTION ' + QuoteName(pName);
    OT_PACKAGE: Result := 'PACKAGE ' + QuoteName(pName);
    OT_TRIGGER: Result := 'TRIGGER ' + QuoteName(pName);
    OT_VIEW: Result := 'VIEW ' + QuoteName(pName);
  else
    Result := '';
  end;
end;

{ row: user, grantor, privilege, option, object, field, user type, object type }
function GrantFromRow(const pRow: TRow): TRgGrant;
var
  VUserType, VObjectType: Integer;
  VWord, VObjectWord, VGrantee: string;
  VOption: Boolean;
begin
  VUserType := StrToIntDef(pRow[6], -1);
  VObjectType := StrToIntDef(pRow[7], -1);
  VOption := StrToIntDef(pRow[3], 0) > 0;
  Result.Key := Format('%s|%d:%s|%s|%d:%s|%s', [pRow[2], VObjectType, pRow[4], pRow[5], VUserType, pRow[0], pRow[3]]);
  Result.Statement := '';
  VGrantee := Grantee(VUserType, pRow[0]);
  if VGrantee = '' then
    Exit;
  if (pRow[2] = 'M') and (VObjectType = OT_ROLE) then
  begin
    Result.Statement := 'GRANT ' + QuoteName(pRow[4]) + ' TO ' + VGrantee + (if VOption then ' WITH ADMIN OPTION' else '');
    Exit;
  end;
  VWord := PrivilegeWord(pRow[2]);
  VObjectWord := ObjectWord(VObjectType);
  if (VWord = '') or (VObjectWord = '') then
    Exit;
  if pRow[5] <> '' then
    VWord := VWord + ' (' + QuoteName(pRow[5]) + ')';
  Result.Statement := 'GRANT ' + VWord + ' ON' + VObjectWord + QuoteName(pRow[4]) + ' TO ' + VGrantee + (if VOption then ' WITH GRANT OPTION' else '');
end;

{ every object a grant can name, as kind letter + name (RegenProc.OrphanGrantReason), sorted ordinally }
function KnownObjects(pTransaction: TFDTransaction): TArray<string>;
begin
  Result := nil;
  for var VRow in Rows(pTransaction, 'SELECT ''R'' || TRIM(RDB$RELATION_NAME) FROM RDB$RELATIONS UNION ALL ' +
    'SELECT ''T'' || TRIM(RDB$TRIGGER_NAME) FROM RDB$TRIGGERS UNION ALL ' +
    'SELECT ''P'' || TRIM(RDB$PROCEDURE_NAME) FROM RDB$PROCEDURES WHERE RDB$PACKAGE_NAME IS NULL UNION ALL ' +
    'SELECT ''F'' || TRIM(RDB$FUNCTION_NAME) FROM RDB$FUNCTIONS WHERE RDB$PACKAGE_NAME IS NULL UNION ALL ' +
    'SELECT ''K'' || TRIM(RDB$PACKAGE_NAME) FROM RDB$PACKAGES UNION ALL ' +
    'SELECT ''X'' || TRIM(RDB$EXCEPTION_NAME) FROM RDB$EXCEPTIONS UNION ALL ' +
    'SELECT ''G'' || TRIM(RDB$GENERATOR_NAME) FROM RDB$GENERATORS UNION ALL ' +
    'SELECT ''D'' || TRIM(RDB$FIELD_NAME) FROM RDB$FIELDS UNION ALL ' +
    'SELECT ''O'' || TRIM(RDB$ROLE_NAME) FROM RDB$ROLES') do
    Result := Result + [VRow[0]];
  TArray.Sort<string>(Result, TStringComparer.Ordinal);
end;

procedure ReadGrants(pTransaction: TFDTransaction; var pExtract: TRgExtract);
var
  VRow: TRow;
  VKnown, VKeys: TArray<string>;
  VReason: string;
  VUngrantable: TDictionary<string, Integer>;
  VCount: Integer;
begin
  VKnown := KnownObjects(pTransaction);
  for VRow in Rows(pTransaction, 'SELECT TRIM(X.RDB$ROLE_NAME) FROM RDB$ROLES X WHERE ' + UserObject('X') + ' ORDER BY 1') do
    pExtract.Roles := pExtract.Roles + [VRow[0]];
  VUngrantable := TDictionary<string, Integer>.Create;
  try
    for VRow in Rows(pTransaction, 'SELECT TRIM(X.RDB$USER), TRIM(X.RDB$GRANTOR), TRIM(X.RDB$PRIVILEGE), X.RDB$GRANT_OPTION, TRIM(X.RDB$RELATION_NAME), ' +
      'TRIM(X.RDB$FIELD_NAME), X.RDB$USER_TYPE, X.RDB$OBJECT_TYPE FROM RDB$USER_PRIVILEGES X WHERE X.RDB$GRANTOR IS NOT NULL ' +
      'ORDER BY 8, 5, 7, 1, 3, 6, 4') do
    begin
      { user = grantor = the owner's implicit rights; system objects are the engine's }
      if ((VRow[0] = VRow[1]) and (VRow[6] = IntToStr(OT_USER))) or IsSystemName(VRow[4]) then
        Continue;
      { v166 RG-C: a privilege Firebird 4 has no GRANT for (USAGE on a domain) -- counted, reported once per grantee }
      VReason := UngrantableReason(VRow[2], StrToIntDef(VRow[7], -1));
      if VReason <> '' then
      begin
        if not VUngrantable.TryGetValue(VReason + ' -- to ' + VRow[0], VCount) then
          VCount := 0;
        VUngrantable.AddOrSetValue(VReason + ' -- to ' + VRow[0], VCount + 1);
        Continue;
      end;
      { v166 RG-C: a grant onto or to a dropped object (an old ODS kept it; Firebird 4 refuses it): left out, reported }
      VReason := OrphanGrantReason(StrToIntDef(VRow[6], -1), VRow[0], StrToIntDef(VRow[7], -1), VRow[4], VKnown);
      if VReason = '' then
        pExtract.Grants := pExtract.Grants + [GrantFromRow(VRow)]
      else if (pExtract.LeftOut = nil) or (pExtract.LeftOut[High(pExtract.LeftOut)] <> VReason) then
        pExtract.LeftOut := pExtract.LeftOut + [VReason];
    end;
    VKeys := VUngrantable.Keys.ToArray;
    TArray.Sort<string>(VKeys, TStringComparer.Ordinal);
    for var VKey in VKeys do
      pExtract.LeftOut := pExtract.LeftOut + [Format('%d privilege row(s): %s', [VUngrantable[VKey], VKey])];
  finally
    VUngrantable.Free;
  end;
end;

procedure AddComments(pTransaction: TFDTransaction; var pExtract: TRgExtract; const pWord, pSql: string);
var
  VRow: TRow;
  VComment: TRgComment;
begin
  { row: name, sub-name ('' = none), text }
  for VRow in Rows(pTransaction, pSql) do
  begin
    VComment.Target := pWord + ' ' + QuoteName(VRow[0]) + (if VRow[1] = '' then '' else '.' + QuoteName(VRow[1]));
    VComment.Text := VRow[2];
    pExtract.Comments := pExtract.Comments + [VComment];
  end;
end;

function DescriptionQuery(const pNameColumn, pTable, pWhere: string): string;
begin
  Result := 'SELECT TRIM(X.' + pNameColumn + '), '''', X.RDB$DESCRIPTION FROM ' + pTable + ' X WHERE X.RDB$DESCRIPTION IS NOT NULL AND ' +
    UserObject('X') + pWhere + ' ORDER BY 1';
end;

procedure ReadComments(pTransaction: TFDTransaction; var pExtract: TRgExtract);
const
  NO_PACKAGE = ' AND X.RDB$PACKAGE_NAME IS NULL';
begin
  AddComments(pTransaction, pExtract, 'TABLE', DescriptionQuery('RDB$RELATION_NAME', 'RDB$RELATIONS', ' AND X.RDB$VIEW_BLR IS NULL'));
  AddComments(pTransaction, pExtract, 'VIEW', DescriptionQuery('RDB$RELATION_NAME', 'RDB$RELATIONS', ' AND X.RDB$VIEW_BLR IS NOT NULL'));
  AddComments(pTransaction, pExtract, 'COLUMN', 'SELECT TRIM(RF.RDB$RELATION_NAME), TRIM(RF.RDB$FIELD_NAME), RF.RDB$DESCRIPTION FROM RDB$RELATION_FIELDS RF ' +
    'JOIN RDB$RELATIONS X ON X.RDB$RELATION_NAME = RF.RDB$RELATION_NAME WHERE RF.RDB$DESCRIPTION IS NOT NULL AND ' + UserObject('X') + ' ORDER BY 1, 2');
  AddComments(pTransaction, pExtract, 'DOMAIN', DescriptionQuery('RDB$FIELD_NAME', 'RDB$FIELDS', ' AND X.RDB$FIELD_NAME NOT STARTING WITH ''RDB$'''));
  AddComments(pTransaction, pExtract, 'SEQUENCE', DescriptionQuery('RDB$GENERATOR_NAME', 'RDB$GENERATORS', ''));
  AddComments(pTransaction, pExtract, 'EXCEPTION', DescriptionQuery('RDB$EXCEPTION_NAME', 'RDB$EXCEPTIONS', ''));
  AddComments(pTransaction, pExtract, 'PROCEDURE', DescriptionQuery('RDB$PROCEDURE_NAME', 'RDB$PROCEDURES', NO_PACKAGE));
  AddComments(pTransaction, pExtract, 'PARAMETER', 'SELECT TRIM(X.RDB$PROCEDURE_NAME), TRIM(X.RDB$PARAMETER_NAME), X.RDB$DESCRIPTION FROM RDB$PROCEDURE_PARAMETERS X ' +
    'WHERE X.RDB$DESCRIPTION IS NOT NULL AND ' + UserObject('X') + NO_PACKAGE + ' ORDER BY 1, 2');
  AddComments(pTransaction, pExtract, 'FUNCTION', DescriptionQuery('RDB$FUNCTION_NAME', 'RDB$FUNCTIONS', NO_PACKAGE));
  AddComments(pTransaction, pExtract, 'PACKAGE', DescriptionQuery('RDB$PACKAGE_NAME', 'RDB$PACKAGES', ''));
  AddComments(pTransaction, pExtract, 'TRIGGER', DescriptionQuery('RDB$TRIGGER_NAME', 'RDB$TRIGGERS', ''));
  AddComments(pTransaction, pExtract, 'ROLE', DescriptionQuery('RDB$ROLE_NAME', 'RDB$ROLES', ''));
end;

function ReadProceduralObjects(pConnection: TFDConnection; const pSkip: array of string): TRgExtract;
var
  VTransaction: TFDTransaction;
  VSkip: string;
  VI: Integer;
begin
  Result := Default(TRgExtract);
  VTransaction := StartReadOnly(pConnection);
  try
    ReadOthers(VTransaction, Result.Objects);
    ReadRoutines(VTransaction, Result.Objects);
    ReadStructure(VTransaction, Result);
    ReadGrants(VTransaction, Result);
    ReadComments(VTransaction, Result);
  finally
    EndReadOnly(VTransaction);
  end;
  for VSkip in pSkip do
    for VI := 0 to High(Result.Objects) do
      if Result.Objects[VI].Name = VSkip then
        Result.Objects[VI].SkipReason := SKIP_TOLD;
end;

{ ---------- shell ---------- }

function ReadShellStatements(pConnection: TFDConnection): TArray<string>;
var
  VTransaction: TFDTransaction;
  VRow: TRow;
  VDomain: TFrDomainFacts;
  VTables: TArray<TRow>;
  VColumns, VKeys: TDictionary<string, string>;
  VKeyNames: TDictionary<string, string>;
  VColumn, VKey, VKeyName: string;
  VGtt: Boolean;
begin
  Result := nil;
  VColumns := TDictionary<string, string>.Create;
  VKeys := TDictionary<string, string>.Create;
  VKeyNames := TDictionary<string, string>.Create;
  VTransaction := StartReadOnly(pConnection);
  try
    for VRow in Rows(VTransaction, 'SELECT TRIM(F.RDB$FIELD_NAME), ' + TYPE_COLUMNS + ', F.RDB$NULL_FLAG, F.RDB$DEFAULT_SOURCE, F.RDB$VALIDATION_SOURCE ' +
      'FROM RDB$FIELDS F LEFT JOIN RDB$CHARACTER_SETS CS ON CS.RDB$CHARACTER_SET_ID = F.RDB$CHARACTER_SET_ID WHERE ' + UserObject('F') +
      ' AND F.RDB$FIELD_NAME NOT STARTING WITH ''RDB$'' ORDER BY 1') do
    begin
      VDomain.Name := VRow[0];
      VDomain.DataType := TypeFromRow(VRow, 1);
      VDomain.NotNull := VRow[8] = FLAG_SET;
      VDomain.DefaultSource := VRow[9];
      VDomain.CheckSource := VRow[10];
      Result := Result + [FirebirdDialect.CreateDomain(VDomain)];
    end;
    for VRow in Rows(VTransaction, 'SELECT TRIM(X.RDB$GENERATOR_NAME) FROM RDB$GENERATORS X WHERE ' + UserObject('X') +
      ' AND X.RDB$GENERATOR_NAME NOT STARTING WITH ''RDB$'' ORDER BY 1') do
      Result := Result + ['CREATE SEQUENCE ' + QuoteName(VRow[0])];
    VTables := Rows(VTransaction, 'SELECT TRIM(X.RDB$RELATION_NAME), COALESCE(X.RDB$RELATION_TYPE, 0) FROM RDB$RELATIONS X WHERE X.RDB$VIEW_BLR IS NULL AND ' +
      UserObject('X') + ' ORDER BY 1');
    for VRow in Rows(VTransaction, 'SELECT TRIM(RF.RDB$RELATION_NAME), TRIM(RF.RDB$FIELD_NAME), TRIM(RF.RDB$FIELD_SOURCE), RF.RDB$NULL_FLAG, ' + TYPE_COLUMNS +
      ' FROM RDB$RELATION_FIELDS RF JOIN RDB$RELATIONS X ON X.RDB$RELATION_NAME = RF.RDB$RELATION_NAME' +
      ' LEFT JOIN RDB$FIELDS F ON F.RDB$FIELD_NAME = RF.RDB$FIELD_SOURCE LEFT JOIN RDB$CHARACTER_SETS CS ON CS.RDB$CHARACTER_SET_ID = F.RDB$CHARACTER_SET_ID' +
      ' WHERE X.RDB$VIEW_BLR IS NULL AND ' + UserObject('X') + ' ORDER BY 1, RF.RDB$FIELD_POSITION') do
    begin
      VColumn := QuoteName(VRow[1]) + ' ' + (if VRow[2].StartsWith(IMPLICIT_DOMAIN) then FirebirdDialect.TypeClause(TypeFromRow(VRow, SHELL_TYPE_AT), True) else QuoteName(VRow[2])) +
        (if VRow[3] = FLAG_SET then ' NOT NULL' else '');
      VColumns.AddOrSetValue(VRow[0], (if VColumns.ContainsKey(VRow[0]) then VColumns[VRow[0]] + ', ' else '') + VColumn);
    end;
    for VRow in Rows(VTransaction, 'SELECT TRIM(RC.RDB$RELATION_NAME), TRIM(RC.RDB$CONSTRAINT_NAME), TRIM(S.RDB$FIELD_NAME) FROM RDB$RELATION_CONSTRAINTS RC ' +
      'JOIN RDB$INDEX_SEGMENTS S ON S.RDB$INDEX_NAME = RC.RDB$INDEX_NAME WHERE RC.RDB$CONSTRAINT_TYPE = ''PRIMARY KEY'' ORDER BY 1, S.RDB$FIELD_POSITION') do
    begin
      VKeyNames.AddOrSetValue(VRow[0], VRow[1]);
      VKeys.AddOrSetValue(VRow[0], (if VKeys.ContainsKey(VRow[0]) then VKeys[VRow[0]] + ', ' else '') + QuoteName(VRow[2]));
    end;
    for VRow in VTables do
    begin
      VColumn := if VColumns.ContainsKey(VRow[0]) then VColumns[VRow[0]] else '';
      if VKeys.TryGetValue(VRow[0], VKey) and VKeyNames.TryGetValue(VRow[0], VKeyName) then
        VColumn := VColumn + ', CONSTRAINT ' + QuoteName(VKeyName) + ' PRIMARY KEY (' + VKey + ')';
      VGtt := (VRow[1] = REL_GTT_PRESERVE) or (VRow[1] = REL_GTT_DELETE);
      Result := Result + [(if VGtt then 'CREATE GLOBAL TEMPORARY TABLE ' else 'CREATE TABLE ') + QuoteName(VRow[0]) + ' (' + VColumn + ')' +
        (if not VGtt then '' else if VRow[1] = REL_GTT_DELETE then ' ON COMMIT DELETE ROWS' else ' ON COMMIT PRESERVE ROWS')];
    end;
  finally
    EndReadOnly(VTransaction);
    VKeyNames.Free;
    VKeys.Free;
    VColumns.Free;
  end;
end;

{ ---------- N2: rebuild into a second database and compare ---------- }

function ConnectionPairs(const pConnection: string): TStringList;
var
  VPair: string;
  VAt: Integer;
begin
  Result := TStringList.Create;
  try
    for VPair in pConnection.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    begin
      VAt := Pos('=', VPair);
      if VAt > 0 then
        Result.Add(Trim(Copy(VPair, 1, VAt - 1)) + '=' + Trim(Copy(VPair, VAt + 1, MaxInt)));
    end;
  except
    Result.Free;
    raise;
  end;
end;

function ConnectionValue(const pConnection, pKey: string): string;
var
  VPairs: TStringList;
  VAt: Integer;
begin
  VPairs := ConnectionPairs(pConnection);
  try
    Result := '';
    for VAt := 0 to VPairs.Count - 1 do
      if SameText(VPairs.Names[VAt], pKey) then
        Result := VPairs.ValueFromIndex[VAt];
  finally
    VPairs.Free;
  end;
end;

function IsLocalAbsolute(const pFile: string): Boolean;
begin
  Result := TRegEx.IsMatch(pFile, LOCAL_FILE_PATTERN);
end;

{ the target is created by this unit: no key may ask FireDAC to create, drop or reach anything else }
procedure RequireNewLocalTarget(const pTarget, pSourceFile: string);
var
  VKey, VDriver, VFile: string;
begin
  for VKey in KEYS_REFUSED_IN_TARGET do
    if ConnectionValue(pTarget, VKey) <> '' then
      raise ERgProcFbError.CreateFmt('%s is not allowed in the target connection: the target is created here, as a new local file', [VKey]);
  VDriver := ConnectionValue(pTarget, 'DriverID');
  if (VDriver <> '') and not SameText(VDriver, 'FB') then
    raise ERgProcFbError.CreateFmt('DriverID=%s is not allowed in the target connection: only FB is', [VDriver]);
  VFile := ConnectionValue(pTarget, 'Database');
  if not IsLocalAbsolute(VFile) then
    raise ERgProcFbError.CreateFmt('the target must be a new local file (X:\...), not a server, alias or relative path: "%s"', [VFile]);
  if SameText(TPath.GetFullPath(VFile), TPath.GetFullPath(pSourceFile)) then
    raise ERgProcFbError.Create('the target is the source database');
  if TFile.Exists(VFile) then
    raise ERgProcFbError.CreateFmt('the target file exists: %s (a rebuild never writes an existing file)', [VFile]);
end;

function FirstLine(const pText: string): string;
var
  VAt: Integer;
begin
  VAt := Pos(#10, pText);
  Result := Trim(if VAt > 0 then Copy(pText, 1, VAt - 1) else pText);
end;

function OneLine(const pText: string): string;
begin
  Result := NormaliseSource(pText);
end;

procedure ApplyAll(pTarget: TFDConnection; const pStatements: TArray<string>; var pResult: TRgRebuildResult);
var
  VStatement: string;
begin
  for VStatement in pStatements do
    try
      pTarget.ExecSQL(VStatement);
      Inc(pResult.Applied);
    except
      on E: Exception do
        pResult.Failures := pResult.Failures + [FirstLine(VStatement) + ': ' + OneLine(E.Message)];
    end;
end;

function RebuildAndCompare(const pSourceConnection, pTargetConnection: string; const pSkip: array of string): TRgRebuildResult;
var
  VSource, VTarget: TFDConnection;
  VSourceDb, VCharset, VPageSize: string;
  VShell: TArray<string>;
  VOptions: TArray<TRow>;
  VTransaction: TFDTransaction;
  VPairs: TStringList;
begin
  Result := Default(TRgRebuildResult);
  RequireFbConnectionSafe(pSourceConnection);
  RequireNewLocalTarget(pTargetConnection, ConnectionValue(pSourceConnection, 'Database'));
  VSource := OpenSourceConnection(pSourceConnection, VSourceDb);
  try
    Result.Source := ReadProceduralObjects(VSource, pSkip);
    VShell := ReadShellStatements(VSource);
    VTransaction := StartReadOnly(VSource);
    try
      VOptions := Rows(VTransaction, 'SELECT TRIM(D.RDB$CHARACTER_SET_NAME), M.MON$PAGE_SIZE FROM RDB$DATABASE D CROSS JOIN MON$DATABASE M');
    finally
      EndReadOnly(VTransaction);
    end;
  finally
    VSource.Free;
  end;
  VCharset := if (Length(VOptions) = 1) and (VOptions[0][0] <> '') then VOptions[0][0] else 'NONE';
  VPageSize := if (Length(VOptions) = 1) and (VOptions[0][1] <> '') then VOptions[0][1] else DEFAULT_PAGE_SIZE;
  Result.ShellStatements := Length(VShell);
  VTarget := TFDConnection.Create(nil);
  try
    VPairs := ConnectionPairs(pTargetConnection);
    try
      VTarget.Params.Assign(VPairs);
    finally
      VPairs.Free;
    end;
    if VTarget.Params.IndexOfName('DriverID') < 0 then
      VTarget.Params.Add('DriverID=FB');
    VTarget.Params.Values['CharacterSet'] := VCharset;
    VTarget.Params.Values['PageSize'] := VPageSize;
    VTarget.Params.Values['SQLDialect'] := '3';
    VTarget.Params.Values['OpenMode'] := 'Create';
    VTarget.LoginPrompt := False;
    VTarget.ResourceOptions.MacroCreate := False;
    VTarget.ResourceOptions.MacroExpand := False;
    VTarget.ResourceOptions.EscapeExpand := False;
    VTarget.ResourceOptions.ParamCreate := False;
    VTarget.ResourceOptions.ParamExpand := False;
    VTarget.Open;
    ApplyAll(VTarget, VShell, Result);
    ApplyAll(VTarget, ProceduralStatements(Result.Source), Result);
    ApplyAll(VTarget, GrantStatements(Result.Source), Result);
    ApplyAll(VTarget, CommentStatements(Result.Source), Result);
    Result.Rebuilt := ReadProceduralObjects(VTarget, []);
    VTarget.Close;
  finally
    VTarget.Free;
  end;
  Result.Differences := CompareExtracts(Result.Source, Result.Rebuilt);
end;

end.
