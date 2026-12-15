unit DRagLint.FieldRepo.ConstGen;

{ drag-lint 1.53 -- lane FR-CONSTGEN: `repo gen-const`, the registry-constant generator
  (docs\superpowers\specs\2026-11-22-field-repository-v2-design.md section 7, FR-1).
  Reads an open repository and returns the source of ONE unit, shared by SERVER and CLIENT,
  that carries every row of the chosen tables as constant record arrays (the read-only
  replacement for the FIB$ tables). The header and a constant carry the repository mark that
  `repo check-const` compares (DRagLint.FieldRepo.ConstMark). The tables and their columns come
  from RepoTablesFor(schema version of the repository), so v1 and v2 both work. Readers that need
  a TFDMemTable use the pre-filled data module (DRagLint.FieldRepo.ConstDataModule). }

interface

uses
  System.SysUtils,
  Data.DB,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.ConstMark; // dl:unit DRagLint.FieldRepo.ConstMark accepted -- CONST_MARK_NAME is the const-block marker ConstMark owns; the generator must emit the exact same name

type
  /// <summary>Raised for a bad option: an unknown or refused table, or a unit name that is not an identifier.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoConstGen.RunRepoGenConst (DRagLint.CLI.RepoConstGen.pas) ?, DRagLint.FieldRepo.ConstDataModule.GenRepoDataModule (DRagLint.FieldRepo.ConstDataModule.pas), DRagLint.FieldRepo.ConstGen.ConstColumnFields (DRagLint.FieldRepo.ConstGen.pas), DRagLint.FieldRepo.ConstGen.GenRepoConstUnit (DRagLint.FieldRepo.ConstGen.pas), DRagLint.FieldRepo.ConstGen.SelectConstTables (DRagLint.FieldRepo.ConstGen.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoConstGen, DRagLint.FieldRepo.ConstDataModule, DRagLint.FieldRepo.ConstGen, DRagLint.FieldRepo.FibConsumer</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EConstGenError = class(Exception);

  /// <summary>What to generate.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoConstGen.Generate (DRagLint.CLI.RepoConstGen.pas) ?, DRagLint.CLI.RepoConstGen.ReadOptions (DRagLint.CLI.RepoConstGen.pas), DRagLint.CLI.RepoConstGen.UsageError (DRagLint.CLI.RepoConstGen.pas) ?, DRagLint.CLI.RepoConstGen.WriteSources (DRagLint.CLI.RepoConstGen.pas) ?, DRagLint.FieldRepo.FibConsumer.GenFibConsumer (DRagLint.FieldRepo.FibConsumer.pas) (+8 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoConstGen, DRagLint.FieldRepo.ConstDataModule, DRagLint.FieldRepo.ConstGen, DRagLint.FieldRepo.FibConsumer</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TConstGenOptions = record
    /// <summary>Name of the generated unit; must be a Pascal identifier.</summary>
    UnitName: string;
    /// <summary>Base name of the source repository, written into the header comment.</summary>
    SourceName: string;
    /// <summary>Tables to emit (e.g. DL_ENUMVALUES); empty means the four registry tables DL_FIELDS_INFO, DL_DATASETS_INFO, DL_ENUMVALUES, DL_ERROR_MESSAGES.</summary>
    Tables: TArray<string>;
  end;

  /// <summary>Row count of one table to be generated (the --dry-run report).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.ConstGen.pas), DRagLint.CLI.RepoConstGen.Generate (DRagLint.CLI.RepoConstGen.pas), DRagLint.FieldRepo.ConstGen.CountConstRows (DRagLint.FieldRepo.ConstGen.pas), DRagLint.FieldRepo.FibConsumer.GenFibConsumer (DRagLint.FieldRepo.FibConsumer.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoConstGen, DRagLint.FieldRepo.ConstGen, DRagLint.FieldRepo.FibConsumer</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TConstGenCount = record
    /// <summary>Repository table name.</summary>
    Table: string;
    /// <summary>Number of rows the generated array holds.</summary>
    Rows: Integer;
  end;

/// <summary>Renders a string as a Pascal expression: apostrophes doubled, characters below 0x20
/// or above 0x7E as #nnn (CRLF is #13#10), long text split into pieces joined by " +" and a line break.</summary>
/// <param name="pText">Any string; may be empty.</param>
/// <param name="pContIndent">Prefix of every continuation line (default none).</param>
/// <returns>A literal, 7-bit ASCII, CRLF between pieces, every piece at most 200 characters; '' for the empty string.</returns>
/// <remarks>
/// Pure; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.ConstGen.ValueLiteral (DRagLint.FieldRepo.ConstGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.ConstGen.CharCost, DRagLint.FieldRepo.ConstGen.IsPrintAscii, System.SysUtils.IntToStr/1, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Clear, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.GetLength, System.SysUtils.TStringBuilder.ToString/0</para>
/// <para>Returns: ''''''; VSb.ToString</para>
/// <para>Complexity: 13 (cyclomatic, outer body), 54 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.ConstGen.CharCost"/>
/// <seealso cref="DRagLint.FieldRepo.ConstGen.IsPrintAscii"/>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Clear"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PasStringLiteral(const pText: string; const pContIndent: string = ''): string;  // dl:ok unused-public-symbol@c059 -- REVIEWED 2026-11-23 FR-PRELOAD: the escaping rule, asserted directly by tests/fieldrepo/ConstGenTests.dpr

/// <summary>True when pName is a Pascal identifier (letter or underscore, then letters, digits, underscores; 7-bit ASCII).</summary>
/// <param name="pName">Candidate unit name.</param>
/// <returns>True for an identifier.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoConstGen.UsageError (DRagLint.CLI.RepoConstGen.pas), DRagLint.FieldRepo.ConstDataModule.GenRepoDataModule (DRagLint.FieldRepo.ConstDataModule.pas), DRagLint.FieldRepo.ConstGen.GenRepoConstUnit (DRagLint.FieldRepo.ConstGen.pas), DRagLint.FieldRepo.FibConsumer.GenFibConsumer (DRagLint.FieldRepo.FibConsumer.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.ConstGen.IsIdentChar</para>
/// <para>Returns: pName &lt;&gt; ''; False</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="DRagLint.FieldRepo.ConstGen.IsIdentChar"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsPasIdent(const pName: string): Boolean;

/// <summary>Resolves the table selection to table descriptions of the repository's schema version.</summary>
/// <param name="pConn">Open repository connection (read only).</param>
/// <param name="pOptions">Selection; only Tables is used.</param>
/// <returns>The selected tables in generation order.</returns>
/// <exception cref="EConstGenError">A table is unknown for the repository's schema version or is never generated.</exception>
/// <exception cref="ERepoError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.Schema.RepoTablesFor: Unknown repository schema version %d</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.ConstDataModule.GenRepoDataModule (DRagLint.FieldRepo.ConstDataModule.pas), DRagLint.FieldRepo.ConstGen.CountConstRows (DRagLint.FieldRepo.ConstGen.pas), DRagLint.FieldRepo.ConstGen.GenRepoConstUnit (DRagLint.FieldRepo.ConstGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.ConstGen.DefaultConstTables, DRagLint.FieldRepo.ConstGen.IsRefused, DRagLint.FieldRepo.Schema.RepoSchemaVersion, DRagLint.FieldRepo.Schema.RepoTablesFor, System.SysUtils.Exception.Create/1, System.SysUtils.SameText/2</para>
/// <seealso cref="DRagLint.FieldRepo.ConstGen.DefaultConstTables"/>
/// <seealso cref="DRagLint.FieldRepo.ConstGen.IsRefused"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoSchemaVersion"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoTablesFor"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SelectConstTables(pConn: TFDConnection; const pOptions: TConstGenOptions): TArray<TRepoTable>;

/// <summary>A closed query over the whole table in primary-key order, text untrimmed and '' kept apart from NULL.</summary>
/// <param name="pConn">Open repository connection.</param>
/// <param name="pTable">The table.</param>
/// <returns>A new query; the caller opens and frees it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.ConstDataModule.LoadTable (DRagLint.FieldRepo.ConstDataModule.pas), DRagLint.FieldRepo.ConstGen.EmitConsts (DRagLint.FieldRepo.ConstGen.pas), DRagLint.FieldRepo.ConstGen.ScanTable (DRagLint.FieldRepo.ConstGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.ConstGen.OrderBy, DRagLint.FieldRepo.Schema.QuoteRepoIdent, System.Classes.TStrings.SetTextStr, System.SysUtils.SameText/2</para>
/// <para>Returns: TFDQuery.Create(nil)</para>
/// <para>Owns returned: new (caller owns)</para>
/// <seealso cref="DRagLint.FieldRepo.ConstGen.OrderBy"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.QuoteRepoIdent"/>
/// <seealso cref="System.Classes.TStrings.SetTextStr"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NewConstQuery(pConn: TFDConnection; const pTable: TRepoTable): TFDQuery;

/// <summary>The fields of an open query in the table's column order.</summary>
/// <param name="pQuery">Open query over the table.</param>
/// <param name="pTable">The table.</param>
/// <returns>One field per column; owned by the query.</returns>
/// <exception cref="EConstGenError">The query has no field for a column.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.ConstDataModule.LoadTable (DRagLint.FieldRepo.ConstDataModule.pas), DRagLint.FieldRepo.ConstGen.EmitConsts (DRagLint.FieldRepo.ConstGen.pas), DRagLint.FieldRepo.ConstGen.ScanTable (DRagLint.FieldRepo.ConstGen.pas)</para>
/// <para>Calls: System.SysUtils.Exception.Create/1</para>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ConstColumnFields(pQuery: TFDQuery; const pTable: TRepoTable): TArray<TField>;

/// <summary>The header comment of a generated unit: origin, source repository name, repository mark.</summary>
/// <param name="pSourceName">Source repository name; a non-printable character is shown as ?.</param>
/// <param name="pMarks">Marks of the generated tables.</param>
/// <param name="pFormHash">FormTextHash of the form text; '' for a constant unit.</param>
/// <returns>CRLF-terminated comment lines, 7-bit ASCII.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.ConstDataModule.UnitText (DRagLint.FieldRepo.ConstDataModule.pas), DRagLint.FieldRepo.ConstGen.GenRepoConstUnit (DRagLint.FieldRepo.ConstGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.ConstGen.IsPrintAscii, DRagLint.FieldRepo.ConstMark.ConstMarkHeader, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
/// <para>Returns: VSb.ToString</para>
/// <seealso cref="DRagLint.FieldRepo.ConstGen.IsPrintAscii"/>
/// <seealso cref="DRagLint.FieldRepo.ConstMark.ConstMarkHeader"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ConstHeaderComment(const pSourceName: string; const pMarks: TArray<TConstTableMark>; const pFormHash: string): string;

/// <summary>Counts the rows each selected table would contribute, without generating anything.</summary>
/// <param name="pConn">Open repository connection (read only).</param>
/// <param name="pOptions">Selection; UnitName is not used.</param>
/// <returns>One entry per selected table, in generation order.</returns>
/// <exception cref="EConstGenError">A table is unknown for the repository's schema version or is never generated
/// (DL_META, DL_EXCEPTIONS, DL_LAYOUT_EVENTS, DL_DOMAINS, DL_CONSTRAINTS, DL_CONSTRAINT_COLUMNS, DL_GENERATORS,
/// DL_GRID_COLUMNS).</exception>
/// <exception cref="ERepoError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.Schema.RepoRowCount: Not a repository table: %s</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoConstGen.Generate (DRagLint.CLI.RepoConstGen.pas), DRagLint.FieldRepo.FibConsumer.GenFibConsumer (DRagLint.FieldRepo.FibConsumer.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.ConstGen.SelectConstTables, DRagLint.FieldRepo.Schema.RepoRowCount</para>
/// <seealso cref="DRagLint.FieldRepo.ConstGen.SelectConstTables"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoRowCount"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CountConstRows(pConn: TFDConnection; const pOptions: TConstGenOptions): TArray<TConstGenCount>;

/// <summary>Generates the registry unit.</summary>
/// <param name="pConn">Open repository connection (read only); never modified.</param>
/// <param name="pOptions">Unit name, source name, table selection.</param>
/// <returns>The unit source: 7-bit ASCII, CRLF, identical bytes for identical repository content.</returns>
/// <exception cref="EConstGenError">UnitName is not an identifier, or a table is unknown or refused.</exception>
/// <exception cref="ERepoError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.ConstMark.ConstTableMarks: the repository backup has no table</exception>
/// <remarks>
/// Pure over the connection. Rows are in primary-key order; a column that holds a NULL in the data gets a
/// companion field &lt;Col&gt;IsNull; a table with no rows gets only &lt;TABLE&gt;_ROW_COUNT = 0 (Delphi has no empty constant array).
/// Not thread-safe over one connection.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoConstGen.WriteSources (DRagLint.CLI.RepoConstGen.pas), DRagLint.FieldRepo.FibConsumer.GenFibConsumer (DRagLint.FieldRepo.FibConsumer.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.ConstGen.ConstHeaderComment, DRagLint.FieldRepo.ConstGen.EmitConsts, DRagLint.FieldRepo.ConstGen.EmitRecordType, DRagLint.FieldRepo.ConstGen.IsPasIdent, DRagLint.FieldRepo.ConstGen.ScanTable, DRagLint.FieldRepo.ConstGen.SelectConstTables, DRagLint.FieldRepo.ConstMark.ConstMarkHash, DRagLint.FieldRepo.ConstMark.ConstTableMarks, System.SysUtils.Exception.Create/1, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
/// <para>Returns: VSb.ToString</para>
/// <seealso cref="DRagLint.FieldRepo.ConstGen.ConstHeaderComment"/>
/// <seealso cref="DRagLint.FieldRepo.ConstGen.EmitConsts"/>
/// <seealso cref="DRagLint.FieldRepo.ConstGen.EmitRecordType"/>
/// <seealso cref="DRagLint.FieldRepo.ConstGen.IsPasIdent"/>
/// <seealso cref="DRagLint.FieldRepo.ConstGen.ScanTable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GenRepoConstUnit(pConn: TFDConnection; const pOptions: TConstGenOptions): string;

implementation

uses
  System.Classes,
  System.StrUtils,
  System.Math,
  DRagLint.FieldRepo.Kinds;

const
  CRLF = #13#10;
  PIECE_MAX = 200;
  FIELDS_TABLE_NAME = 'DL_FIELDS_INFO';
  PRINT_FIRST = #32;
  PRINT_LAST = #126;
  INDENT1 = '  ';
  INDENT2 = '    ';
  INDENT3 = '      ';
  INDENT4 = '        ';
  FIELD_PIECE_INDENT = INDENT4;
  REFUSED_TABLES: array[0..7] of string = ('DL_META', 'DL_EXCEPTIONS', 'DL_LAYOUT_EVENTS', 'DL_DOMAINS',
    'DL_CONSTRAINTS', 'DL_CONSTRAINT_COLUMNS', 'DL_GENERATORS', 'DL_GRID_COLUMNS');

type
  TTableData = record
    Table: TRepoTable;
    NullCols: TArray<Boolean>;
    Rows: Integer;
  end;

function IsPrintAscii(pC: Char): Boolean;
begin
  Result := InRange(Ord(pC), Ord(PRINT_FIRST), Ord(PRINT_LAST));
end;

function IsIdentChar(pC: Char; pFirst: Boolean): Boolean;
begin
  Result := CharInSet(pC, ['A'..'Z', 'a'..'z', '_']) or ((not pFirst) and CharInSet(pC, ['0'..'9']));
end;

function IsPasIdent(const pName: string): Boolean;
var
  VI: Integer;
begin
  Result := pName <> '';
  for VI := 1 to Length(pName) do
    if not IsIdentChar(pName[VI], VI = 1) then
      Exit(False);
end;

function DefaultConstTables: TArray<string>;
begin
  Result := [FIELDS_TABLE_NAME, 'DL_DATASETS_INFO', 'DL_ENUMVALUES', 'DL_ERROR_MESSAGES'];
end;

{ Rendered length of one character given whether a quote is open. }
function CharCost(pC: Char; pInQuote: Boolean): Integer;
begin
  Result := if IsPrintAscii(pC) then
    (if pInQuote then 0 else 1) + (if pC = '''' then 2 else 1)
  else
    (if pInQuote then 1 else 0) + 1 + Length(IntToStr(Ord(pC)));
end;

function PasStringLiteral(const pText: string; const pContIndent: string): string;
var
  VSb, VPiece: TStringBuilder;
  VI: Integer;
  VC: Char;
  VInQuote: Boolean;
begin
  if pText = '' then
    Exit('''''');
  VSb := TStringBuilder.Create;
  VPiece := TStringBuilder.Create;
  try
    VInQuote := False;
    for VI := 1 to Length(pText) do
    begin
      VC := pText[VI];
      if (VPiece.Length > 0) and (VPiece.Length + CharCost(VC, VInQuote) + 1 > PIECE_MAX) then
      begin
        if VInQuote then
          VPiece.Append('''');
        if VSb.Length > 0 then
          VSb.Append(' +').Append(CRLF).Append(pContIndent);
        VSb.Append(VPiece.ToString);
        VPiece.Clear;
        VInQuote := False;
      end;
      if IsPrintAscii(VC) then
      begin
        if not VInQuote then
          VPiece.Append('''');
        VInQuote := True;
        if VC = '''' then
          VPiece.Append('''''')
        else
          VPiece.Append(VC);
      end
      else
      begin
        if VInQuote then
          VPiece.Append('''');
        VInQuote := False;
        VPiece.Append('#').Append(IntToStr(Ord(VC)));
      end;
    end;
    if VInQuote then
      VPiece.Append('''');
    if VSb.Length > 0 then
      VSb.Append(' +').Append(CRLF).Append(pContIndent);
    VSb.Append(VPiece.ToString);
    Result := VSb.ToString;
  finally
    VPiece.Free;
    VSb.Free;
  end;
end;

function IsRefused(const pName: string): Boolean;
var
  VR: string;
begin
  Result := False;
  for VR in REFUSED_TABLES do
    if SameText(VR, pName) then
      Exit(True);
end;

function SelectConstTables(pConn: TFDConnection; const pOptions: TConstGenOptions): TArray<TRepoTable>;
var
  VNames: TArray<string>;
  VName: string;
  VAll: TArray<TRepoTable>;
  VTab: TRepoTable;
  VFound: Boolean;
begin
  VNames := pOptions.Tables;
  if Length(VNames) = 0 then
    VNames := DefaultConstTables;
  VAll := RepoTablesFor(RepoSchemaVersion(pConn));
  Result := nil;
  for VName in VNames do
  begin
    if IsRefused(VName) then
      raise EConstGenError.Create('table ' + VName + ' is never generated');
    VFound := False;
    for VTab in VAll do
      if SameText(VTab.Name, VName) then
      begin
        Result := Result + [VTab];
        VFound := True;
        Break;
      end;
    if not VFound then
      raise EConstGenError.Create('unknown table ' + VName + ' for this repository schema');
  end;
end;

function OrderBy(const pTable: TRepoTable): string;
var
  VKey: TRepoColumn;
begin
  Result := '';
  for VKey in pTable.PkColumns do
    Result := Result + IfThen(Result = '', '', ', ') + QuoteRepoIdent(VKey.Name);
end;

function NewConstQuery(pConn: TFDConnection; const pTable: TRepoTable): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := pConn;
  Result.FormatOptions.StrsTrim := False;
  Result.FormatOptions.StrsEmpty2Null := False;
  Result.SQL.Text := 'SELECT * FROM ' + QuoteRepoIdent(pTable.Name) + (if SameText(pTable.Name, FIELDS_TABLE_NAME) then ' WHERE ' +
    FR_SQL_NOT_DATASET_HOME else '') + ' ORDER BY ' + OrderBy(pTable); // 1.67 TT-1: a dataset home is no Firebird table
end;

function ConstColumnFields(pQuery: TFDQuery; const pTable: TRepoTable): TArray<TField>;
var
  VI: Integer;
begin
  SetLength(Result, Length(pTable.Columns));
  for VI := 0 to High(pTable.Columns) do
  begin
    Result[VI] := pQuery.FindField(pTable.Columns[VI].Name);
    if Result[VI] = nil then
      raise EConstGenError.Create('table ' + pTable.Name + ' has no column ' + pTable.Columns[VI].Name);
  end;
end;

{ One pass over the table: row count and which columns hold a NULL. }
function ScanTable(pConn: TFDConnection; const pTable: TRepoTable): TTableData;
var
  VQ: TFDQuery;
  VFields: TArray<TField>;
  VI: Integer;
begin
  Result.Table := pTable;
  Result.Rows := 0;
  SetLength(Result.NullCols, Length(pTable.Columns));
  VQ := NewConstQuery(pConn, pTable);
  try
    VQ.Open;
    VFields := ConstColumnFields(VQ, pTable);
    while not VQ.Eof do
    begin
      Inc(Result.Rows);
      for VI := 0 to High(VFields) do
        if VFields[VI].IsNull then
          Result.NullCols[VI] := True;
      VQ.Next;
    end;
  finally
    VQ.Free;
  end;
end;

function CountConstRows(pConn: TFDConnection; const pOptions: TConstGenOptions): TArray<TConstGenCount>;
var
  VTabs: TArray<TRepoTable>;
  VI: Integer;
begin
  VTabs := SelectConstTables(pConn, pOptions);
  SetLength(Result, Length(VTabs));
  for VI := 0 to High(VTabs) do
  begin
    Result[VI].Table := VTabs[VI].Name;
    Result[VI].Rows := RepoRowCount(pConn, VTabs[VI].Name);
  end;
end;

{ ---- emission ------------------------------------------------------------ }

function PasType(pKind: TRepoColKind): string;
begin
  case pKind of
    rckInteger: Result := 'Integer';
    rckSmallint: Result := 'SmallInt';
    rckBoolean: Result := 'Boolean';
    rckByte: Result := 'Byte';
  else
    Result := 'string';
  end;
end;

function EmptyValue(pKind: TRepoColKind): string;
begin
  case pKind of
    rckInteger, rckSmallint, rckByte: Result := '0';
    rckBoolean: Result := 'False';
  else
    Result := '''''';
  end;
end;

function ValueLiteral(pField: TField; pKind: TRepoColKind; const pIndent: string): string;
begin
  case pKind of
    rckInteger, rckSmallint, rckByte: Result := IntToStr(pField.AsLargeInt);
    rckBoolean: Result := if pField.AsBoolean then 'True' else 'False';
  else
    Result := PasStringLiteral(pField.AsString, pIndent);
  end;
end;

function RecordName(const pTable: TRepoTable): string;
begin
  Result := 'T' + pTable.Name + 'Row';
end;

procedure EmitRecordType(pSb: TStringBuilder; const pData: TTableData);
var
  VI: Integer;
  VCol: TRepoColumn;
begin
  pSb.Append(INDENT1).Append('/// <summary>One row of ').Append(pData.Table.Name).Append('.</summary>').Append(CRLF);
  pSb.Append(INDENT1).Append(RecordName(pData.Table)).Append(' = record').Append(CRLF);
  for VI := 0 to High(pData.Table.Columns) do
  begin
    VCol := pData.Table.Columns[VI];
    pSb.Append(INDENT2).Append(VCol.Name).Append(': ').Append(PasType(VCol.Kind)).Append(';').Append(CRLF);
    if pData.NullCols[VI] then
      pSb.Append(INDENT2).Append(VCol.Name).Append('IsNull: Boolean;').Append(CRLF);
  end;
  pSb.Append(INDENT1).Append('end;').Append(CRLF).Append(CRLF);
end;

procedure EmitRow(pSb: TStringBuilder; const pFields: TArray<TField>; const pData: TTableData; pLast: Boolean);
var
  VI: Integer;
  VCol: TRepoColumn;
  VField: TField;
  VIsLastCol: Boolean;
  VText, VSep: string;
begin
  pSb.Append(INDENT2).Append('(').Append(CRLF);
  for VI := 0 to High(pData.Table.Columns) do
  begin
    VCol := pData.Table.Columns[VI];
    VField := pFields[VI];
    VIsLastCol := VI = High(pData.Table.Columns);
    VSep := if VIsLastCol then '' else ';';
    VText := if VField.IsNull then EmptyValue(VCol.Kind) else ValueLiteral(VField, VCol.Kind, FIELD_PIECE_INDENT);
    if pData.NullCols[VI] then
    begin
      pSb.Append(INDENT3).Append(VCol.Name).Append(': ').Append(VText).Append(';').Append(CRLF);
      pSb.Append(INDENT3).Append(VCol.Name).Append('IsNull: ').Append(if VField.IsNull then 'True' else 'False')
        .Append(VSep).Append(CRLF);
    end
    else
      pSb.Append(INDENT3).Append(VCol.Name).Append(': ').Append(VText).Append(VSep).Append(CRLF);
  end;
  pSb.Append(INDENT2).Append(')').Append(if pLast then '' else ',').Append(CRLF);
end;

procedure EmitConsts(pSb: TStringBuilder; pConn: TFDConnection; const pData: TTableData);
var
  VQ: TFDQuery;
  VFields: TArray<TField>;
  VN: Integer;
begin
  pSb.Append(INDENT1).Append('/// <summary>Number of rows in ').Append(pData.Table.Name).Append('.</summary>').Append(CRLF);
  pSb.Append(INDENT1).Append(pData.Table.Name).Append('_ROW_COUNT = ').Append(IntToStr(pData.Rows)).Append(';')
    .Append(CRLF).Append(CRLF);
  if pData.Table.SourceName <> '' then
  begin
    pSb.Append(INDENT1).Append('/// <summary>Name of the Firebird table ').Append(pData.Table.Name)
      .Append(' replaces.</summary>').Append(CRLF);
    pSb.Append(INDENT1).Append(pData.Table.Name).Append('_FIB_NAME = ''').Append(pData.Table.SourceName).Append(''';')
      .Append(CRLF).Append(CRLF);
  end;
  if pData.Rows = 0 then
  begin
    pSb.Append(INDENT1).Append('// ').Append(pData.Table.Name).Append(' holds no rows: no array is emitted.')
      .Append(CRLF).Append(CRLF);
    Exit;
  end;
  pSb.Append(INDENT1).Append('/// <summary>Every row of ').Append(pData.Table.Name).Append(' in primary-key order.</summary>')
    .Append(CRLF);
  pSb.Append(INDENT1).Append(pData.Table.Name).Append('_ROWS: array[0..').Append(IntToStr(pData.Rows - 1)).Append('] of ')
    .Append(RecordName(pData.Table)).Append(' = (').Append(CRLF);
  VQ := NewConstQuery(pConn, pData.Table);
  try
    VQ.Open;
    VFields := ConstColumnFields(VQ, pData.Table);
    VN := 0;
    while not VQ.Eof do
    begin
      Inc(VN);
      EmitRow(pSb, VFields, pData, VN = pData.Rows);
      VQ.Next;
    end;
  finally
    VQ.Free;
  end;
  pSb.Append(INDENT1).Append(');').Append(CRLF).Append(CRLF);
end;

function ConstHeaderComment(const pSourceName: string; const pMarks: TArray<TConstTableMark>; const pFormHash: string): string;
var
  VSb: TStringBuilder;
  VC: Char;
begin
  VSb := TStringBuilder.Create;
  try
    VSb.Append('// Generated by drag-lint repo gen-const -- do not edit.').Append(CRLF);
    VSb.Append('// Source repository: ');
    for VC in pSourceName do
      VSb.Append(if IsPrintAscii(VC) then VC else '?');
    VSb.Append(CRLF).Append(ConstMarkHeader(pMarks, pFormHash));
    Result := VSb.ToString;
  finally
    VSb.Free;
  end;
end;

function GenRepoConstUnit(pConn: TFDConnection; const pOptions: TConstGenOptions): string;
var
  VTabs: TArray<TRepoTable>;
  VData: TArray<TTableData>;
  VMarks: TArray<TConstTableMark>;
  VSb: TStringBuilder;
  VI: Integer;
begin
  if not IsPasIdent(pOptions.UnitName) then
    raise EConstGenError.Create('unit name "' + pOptions.UnitName + '" is not an identifier');
  VTabs := SelectConstTables(pConn, pOptions);
  SetLength(VData, Length(VTabs));
  for VI := 0 to High(VTabs) do
    VData[VI] := ScanTable(pConn, VTabs[VI]);
  VMarks := ConstTableMarks(pConn, VTabs);
  VSb := TStringBuilder.Create;
  try
    VSb.Append('unit ').Append(pOptions.UnitName).Append(';').Append(CRLF).Append(CRLF);
    VSb.Append(ConstHeaderComment(pOptions.SourceName, VMarks, '')).Append(CRLF);
    VSb.Append('interface').Append(CRLF).Append(CRLF);
    VSb.Append('type').Append(CRLF);
    for VI := 0 to High(VData) do
      EmitRecordType(VSb, VData[VI]);
    VSb.Append('const').Append(CRLF);
    VSb.Append(INDENT1).Append('/// <summary>Content hash of the repository tables this unit was generated from.</summary>').Append(CRLF);
    VSb.Append(INDENT1).Append(CONST_MARK_NAME).Append(' = ''').Append(ConstMarkHash(VMarks)).Append(''';').Append(CRLF).Append(CRLF);
    for VI := 0 to High(VData) do
      EmitConsts(VSb, pConn, VData[VI]);
    VSb.Append('implementation').Append(CRLF).Append(CRLF);
    VSb.Append('end.').Append(CRLF);
    Result := VSb.ToString;
  finally
    VSb.Free;
  end;
end;

end.
