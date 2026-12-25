unit DRagLint.FieldRepo.CacheOriginTrace;

{ drag-lint 1.71 -- lane LOOKUPCACHE: finds what fills a lookup cache (DRagLint.FieldRepo.CacheOrigin holds the rows).
  The trace reads the project index only (refs with their receivers, call arguments, literal arguments, loop and string
  facts) plus the DFM of a source dataset. Every fill is checked against the unit text on disk, so an index that is older
  than the unit gives no origin. What the code does not state is recorded as unknown with the reason, never guessed. }

interface

uses
  DRagLint.FieldRepo.CacheOrigin;  // dl:ok uses-global-census@20c0 -- REVIEWED 2026-12-20 LOOKUPCACHE: the pattern names belong to the unit of the rows; the pair travels together

type
  /// <summary>Is this the name of a table the repository holds?</summary>
  /// <param name="pName">The name; compared without case.</param>
  /// <returns>True when the repository has column rows of it.</returns>
  TFrTableCheck = reference to function(const pName: string): Boolean;

  /// <summary>A memory table that a class of the project owns as a field (2.2).</summary>
  TFrMemberDataset = record
    /// <summary>The index symbol of the field.</summary>
    SymbolId: Int64;
    /// <summary>The class that declares the field.</summary>
    OwnerClass: string;
    /// <summary>The field name.</summary>
    Field: string;
    /// <summary>The unit that declares it.</summary>
    UnitName: string;
  end;

  /// <summary>Traces the origin of memory tables in one project index.</summary>
  /// <remarks>
  /// Holds one read-only connection; the trace never writes. Not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.CacheOriginTrace.pas), DRagLint.FieldRepo.CacheOriginTrace.NewCacheOriginTracer (DRagLint.FieldRepo.CacheOriginTrace.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.PlanOrigins (DRagLint.FieldRepo.DfmReadPlan.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.CacheOriginTrace, DRagLint.FieldRepo.DfmReadPlan</para>
  /// <para>Implemented by: TCacheOriginTracer</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IFrCacheOriginTracer = interface
    ['{5D119D09-97E3-476A-AD05-762DA020ACE3}']
    /// <summary>Where the rows of a dataset come from.</summary>
    /// <param name="pDfmFile">The DFM that declares the dataset.</param>
    /// <param name="pDataset">The component name.</param>
    /// <returns>One row per place that fills it, in file and line order; one row of the pattern unknown, with the reason in
    /// Note, when the index shows none.</returns>
    function Trace(const pDfmFile, pDataset: string): TArray<TFrCacheOrigin>;
    /// <summary>The memory tables the classes of the project own (2.2): class fields declared as a memory table class
    /// (TFDMemTable, TClientDataSet, TdxMemData, TkbmMemTable, TJvMemoryData).</summary>
    /// <returns>One per field, ordered by class and field; nil without an index.</returns>
    function MemberDatasets: TArray<TFrMemberDataset>;
    /// <summary>Where the rows of a member dataset come from, as Trace.</summary>
    /// <param name="pSymbol">TFrMemberDataset.SymbolId.</param>
    /// <returns>One row per place that fills it; one row of the pattern unknown, with the reason, when the index shows
    /// none.</returns>
    function TraceMember(pSymbol: Int64): TArray<TFrCacheOrigin>;
  end;

/// <summary>Opens a project index for tracing.</summary>
/// <param name="pIndexFile">The index database; '' or a missing file = every trace answers unknown and says why.</param>
/// <param name="pIsTable">Says whether a name in the code is a table of the repository.</param>
/// <returns>The tracer.</returns>
function NewCacheOriginTracer(const pIndexFile: string; const pIsTable: TFrTableCheck): IFrCacheOriginTracer;

implementation

uses
  DRagLint.Core.Encoding,
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DRagLint.Storage.FileMembership,
  DRagLint.FieldRepo.DfmRead,
  DRagLint.FieldRepo.DfmReadSql;

const
  MAX_HOPS = 6; // datasets and parameters on the way to the source; more is recorded as not followed
  { The members whose use fills a dataset: calls on it, and writes of Data / AttachedTo. }
  SQL_FILLS = 'SELECT DISTINCT M.name_text, M.file_id, M.start_line, M.start_col, M.enclosing_symbol_id, F.path FROM refs T ' +
    'JOIN ref_receivers R ON R.receiver_ref_id = T.id JOIN refs M ON M.id = R.ref_id JOIN files F ON F.id = M.file_id ' +
    'WHERE T.symbol_id = :S AND ((M.kind = ''call'' AND LOWER(M.name_text) IN (''copydataset'', ''loadfromdataset'', ' +
    '''copydata'', ''appenddata'', ''attachtable'', ''clonecursor'', ''loadfromstream'', ''loadfromfile'', ''append'', ' +
    '''insert'', ''appendrecord'', ''insertrecord'')) OR (M.access_mode = ''write'' AND LOWER(M.name_text) IN (''data'', ' +
    '''attachedto''))) ORDER BY F.path, M.start_line, M.start_col';
  { The AttachTable / CloneCursor calls on a line that names the dataset, with their receivers: another dataset may share
    its data and be the one code fills. }
  SQL_SHARERS = 'SELECT DISTINCT M.name_text, M.file_id, M.start_line, M.start_col, M.enclosing_symbol_id, F.path, V.symbol_id ' +
    'FROM refs T JOIN refs M ON M.file_id = T.file_id AND M.start_line = T.start_line AND M.start_col < T.start_col AND ' +
    'M.kind = ''call'' AND LOWER(M.name_text) IN (''attachtable'', ''clonecursor'') JOIN ref_receivers R ON R.ref_id = M.id ' +
    'JOIN refs V ON V.id = R.receiver_ref_id JOIN files F ON F.id = M.file_id WHERE T.symbol_id = :S AND V.symbol_id IS NOT ' +
    'NULL AND V.symbol_id <> T.symbol_id ORDER BY F.path, M.start_line, M.start_col';
  { The refs right after a position, with the receiver of each. }
  SQL_REFS_AFTER = 'SELECT X.id, X.start_line, X.start_col, X.symbol_id, R.receiver_ref_id, S.kind FROM refs X LEFT JOIN ' +
    'ref_receivers R ON R.ref_id = X.id LEFT JOIN symbols S ON S.id = X.symbol_id WHERE X.file_id = :F AND ' +
    'X.start_line BETWEEN :A AND :B AND (X.start_line > :L OR X.start_col > :C) ORDER BY X.start_line, X.start_col, X.id LIMIT 24';
  { The calls a dataset is an argument of. }
  SQL_PASSED = 'SELECT DISTINCT C.symbol_id, D.dst_index, D.file_id, D.dst_line, D.dst_col, T.enclosing_symbol_id, F.path ' +
    'FROM refs T JOIN data_flows D ON D.file_id = T.file_id AND D.dst_kind = ''arg'' AND D.via_local = 0 AND ' +
    'D.src_line = T.start_line AND D.src_col = T.start_col JOIN refs C ON C.file_id = D.file_id AND C.start_line = D.dst_line ' +
    'AND C.start_col = D.dst_col AND C.kind = ''call'' JOIN files F ON F.id = T.file_id WHERE T.symbol_id = :S AND ' +
    'C.symbol_id IS NOT NULL ORDER BY F.path, D.dst_line, D.dst_col';
  SQL_PARAM = 'SELECT id FROM symbols WHERE parent_id = :P AND kind = ''param'' ORDER BY id LIMIT 1 OFFSET :N';
  SQL_PARAM_INDEX = 'SELECT COUNT(*) FROM symbols A JOIN symbols B ON B.parent_id = A.parent_id AND B.kind = ''param'' AND ' +
    'B.id < A.id WHERE A.id = :S';
  SQL_ARGUMENT = 'SELECT DISTINCT X.symbol_id FROM data_flows D JOIN refs X ON X.file_id = D.file_id AND X.start_line = ' +
    'D.src_line AND X.start_col = D.src_col WHERE D.file_id = :F AND D.dst_kind = ''arg'' AND D.via_local = 0 AND ' +
    'D.dst_line = :L AND D.dst_col = :C AND D.dst_index = :N AND X.symbol_id IS NOT NULL';
  SQL_LITERAL_ARGS = 'SELECT DISTINCT value FROM call_literal_args WHERE file_id = :F AND call_line = :L AND call_col = :C';
  SQL_LOOPS = 'SELECT start_line, end_line FROM loop_facts WHERE symbol_id = :S AND :L BETWEEN start_line AND end_line ' +
    'ORDER BY end_line - start_line';
  { The datasets a member is called on inside a routine. }
  SQL_RECEIVERS = 'SELECT DISTINCT T.symbol_id FROM refs M JOIN ref_receivers R ON R.ref_id = M.id JOIN refs T ON T.id = ' +
    'R.receiver_ref_id WHERE M.enclosing_symbol_id = :S AND M.kind = ''call'' AND LOWER(M.name_text) = :M AND ' +
    'M.start_line BETWEEN :A AND :B AND T.symbol_id IS NOT NULL AND T.symbol_id <> :D';
  SQL_REQUESTS = 'SELECT DISTINCT text FROM string_literals WHERE symbol_id = :S AND source = ''pas'' AND ' +
    'kind <> ''comment'' AND text LIKE ''%TABLE=%''';
  SQL_SYMBOL = 'SELECT S.name, S.kind, P.name, P.kind FROM symbols S LEFT JOIN symbols P ON P.id = S.parent_id WHERE S.id = :S';
  SQL_DFM_OBJECT = 'SELECT O.name, F.path, (SELECT A.name FROM dfm_objects A WHERE A.file_id = O.file_id ORDER BY A.ordinal ' +
    'LIMIT 1) FROM dfm_objects O JOIN files F ON F.id = O.file_id WHERE O.pas_symbol_id = :S ORDER BY O.ordinal LIMIT 1';
  SQL_DFM_SYMBOL = 'SELECT O.pas_symbol_id FROM files F JOIN dfm_objects O ON O.file_id = F.id WHERE LOWER(F.path) = ' +
    'LOWER(:F) AND LOWER(O.name) = LOWER(:N) LIMIT 1';
  { The texts code puts into SQL.Text, CommandText or TableName of a dataset. }
  SQL_TEXT_WRITES = 'SELECT DISTINCT W.name_text, W.value, W.complete, W.symbol_id FROM refs T JOIN member_string_writes W ON ' +
    'W.file_id = T.file_id AND W.line = T.start_line AND W.col <= T.start_col WHERE T.symbol_id = :S AND ' +
    '(LOWER(W.target_text) = LOWER(T.name_text) || :X OR LOWER(W.target_text) LIKE ''%.'' || LOWER(T.name_text) || :Y)';
  TEXT_MEMBERS: array[0..2] of string = ('.sql.text', '.commandtext', '.tablename');
  RX_REQUEST = '(?<![\w.])TABLE=([A-Za-z][\w$]*)(?![\w$])';
  { 2.2: a request `'TABLE=' + NAME` whose name is a unit constant: per literal ending in TABLE=, the FIRST reference after it
    on the same line when that is a constant (its declaration), and the text of the literal that follows it. }
  SQL_CONST_REQUESTS = 'SELECT C.signature, (SELECT N.text FROM string_literals N WHERE N.symbol_id = L.symbol_id AND ' +
    'N.source = ''pas'' AND N.kind <> ''comment'' AND N.start_line = L.end_line AND N.start_col >= R.end_col ORDER BY ' +
    'N.start_col LIMIT 1) FROM string_literals L JOIN refs R ON R.id = (SELECT R2.id FROM refs R2 WHERE R2.file_id = ' +
    'L.file_id AND R2.enclosing_symbol_id = L.symbol_id AND R2.start_line = L.end_line AND R2.start_col >= L.end_col ' +
    'ORDER BY R2.start_col, R2.id LIMIT 1) JOIN symbols C ON C.id = R.symbol_id AND C.kind = ''const'' WHERE L.symbol_id = ' +
    ':S AND L.source = ''pas'' AND L.kind <> ''comment'' AND L.text LIKE ''%TABLE='' AND ' +
    '(LENGTH(L.text) = 6 OR SUBSTR(L.text, -7, 1) NOT GLOB ''[A-Za-z0-9_.$]'')';
  RX_CONST_TEXT = '=\s*''([A-Za-z][\w$]*)''\s*;?\s*$';
  RX_NAME_CONTINUES = '^[\w$]';  RX_GAP = '^\s*(:=|\()\s*$';
  TABLE_NAME_MEMBER = 'TableName';
  NO_SYMBOL = 0;
  ARGUMENT_LINES = 3; // an argument list may start on a line below the call
  MEMBER_NEXT = 'next';
  MEMBER_SAVE = 'savetostream';
  KIND_PARAM = 'param';
  { 2.2: the class fields whose declared type is a memory table class }
  SQL_MEMBER_DATASETS = 'SELECT S.id, P.name, S.name, F.path FROM symbols S JOIN symbols P ON P.id = S.parent_id AND P.kind = ''class'' ' +
    'JOIN files F ON F.id = S.file_id WHERE S.kind = ''field'' AND LOWER(S.signature) IN (''tfdmemtable'', ''tclientdataset'', ' +
    '''tdxmemdata'', ''tkbmmemtable'', ''tjvmemorydata'') ORDER BY P.name, S.name';

type
  TCell = TArray<string>;
  TRows = TArray<TCell>;

  { Where the rows of one dataset come from. }
  TSourceFacts = record
    Dataset: string;
    Tables: string;
    Sql: string;
    Note: string;
  end;

  { One use of a member that fills a dataset. }
  TFill = record
    Member: string;
    FileId: string;
    Line: Integer;
    Col: Integer;
    Routine: Int64;
    Path: string;
  end;

  { A call that hands a dataset to another routine. }
  TPassed = record
    Param: Int64;
    FileId: string;
    Line: Integer;
    Col: Integer;
    Caller: Int64;
    Path: string;
  end;

  TCacheOriginTracer = class(TInterfacedObject, IFrCacheOriginTracer)  // dl:ok high-response@3733 -- REVIEWED 2026-12-20 LOOKUPCACHE: one trace over one index; private to the unit, its response set is query helpers, text checks and one method per fact
  strict private
    FConn: TFDConnection;
    FWhyNot: string; // why there is no index; '' = FConn is open
    FIsTable: TFrTableCheck;
    function Rows(const pSql: string; const pParams: array of Variant): TRows;
    function Scalar(const pSql: string; const pParams: array of Variant): string;
    function FillsOf(pSymbol: Int64; out pStale: string): TArray<TFill>;
    function SharersOf(pSymbol: Int64): TArray<Int64>;
    procedure TraceSharer(pSharer: Int64; const pChain: TArray<Int64>; var pOut: TArray<TFrCacheOrigin>);
    function FirstArgument(const pFill: TFill): Int64;
    function SymbolLabel(pSymbol: Int64): string;
    function IsParam(pSymbol: Int64): Boolean;
    function TextWrites(pSymbol, pRoutine: Int64): TSourceFacts;
    function DfmSource(pSymbol: Int64): TSourceFacts;
    function SourceFacts(pSymbol, pRoutine: Int64; const pChain: TArray<Int64>): TSourceFacts;
    function LoopSource(const pFill: TFill; pSymbol: Int64; out pInLoop: Boolean): Int64;
    function StreamSource(const pFill: TFill; pSymbol: Int64; var pOrigin: TFrCacheOrigin): Int64;
    function OriginOf(const pFill: TFill; pSymbol: Int64; out pSource: Int64): TFrCacheOrigin;
    procedure ApplySource(var pOrigin: TFrCacheOrigin; pSource, pRoutine: Int64; const pChain: TArray<Int64>);
    function ArgumentOf(const pPassed: TPassed; pParam: Int64): Int64;
    procedure NameTableByLiteral(const pPassed: TPassed; var pOrigin: TFrCacheOrigin);
    function PassedTo(pSymbol: Int64): TArray<TPassed>;
    procedure TracePassed(const pPassed: TPassed; const pChain: TArray<Int64>; var pOut: TArray<TFrCacheOrigin>);
    function TraceSymbol(pSymbol: Int64; const pChain: TArray<Int64>): TArray<TFrCacheOrigin>;
  public
    constructor Create(const pIndexFile: string; const pIsTable: TFrTableCheck);
    destructor Destroy; override;
    function Trace(const pDfmFile, pDataset: string): TArray<TFrCacheOrigin>;
    function MemberDatasets: TArray<TFrMemberDataset>;
    function TraceMember(pSymbol: Int64): TArray<TFrCacheOrigin>;
  end;

function UnknownOrigin(const pWhy: string): TFrCacheOrigin;
begin
  Result := Default(TFrCacheOrigin);
  Result.Pattern := FR_ORIGIN_UNKNOWN;
  Result.Note := pWhy;
end;

procedure AddOrigin(var pOut: TArray<TFrCacheOrigin>; const pOrigin: TFrCacheOrigin);
var
  VOrigin: TFrCacheOrigin;
begin
  for VOrigin in pOut do
    if SameText(VOrigin.Text, pOrigin.Text) then
      Exit;
  pOut := pOut + [pOrigin];
end;

{ ---- text ---- }

function UnitOfPath(const pPath: string): string;
begin
  Result := TPath.GetFileNameWithoutExtension(pPath);
end;

{ The unit text from one position (1-based) to another; False = the file is gone or shorter. }
function GapText(const pPath: string; pLine, pCol, pToLine, pToCol: Integer; out pText: string): Boolean;
var
  VLines: TArray<string>;
  VI: Integer;
begin
  pText := '';
  Result := False;
  if not TFile.Exists(pPath) then
    Exit;
  VLines := TSourceFile.ReadAllLines(pPath, TEncoding.ANSI);
  if (pLine < 1) or (pToLine > Length(VLines)) or (pToLine < pLine) then
    Exit;
  Result := True;
  if pLine = pToLine then
  begin
    pText := Copy(VLines[pLine - 1], pCol, pToCol - pCol);
    Exit;
  end;
  pText := Copy(VLines[pLine - 1], pCol, MaxInt);
  for VI := pLine + 1 to pToLine - 1 do
    pText := pText + ' ' + VLines[VI - 1];
  pText := pText + ' ' + Copy(VLines[pToLine - 1], 1, pToCol - 1);
end;

{ Does the unit on disk still have the member where the index has it? }
function IsCurrent(const pFill: TFill): Boolean;
var
  VText: string;
begin
  Result := GapText(pFill.Path, pFill.Line, pFill.Col, pFill.Line, pFill.Col + Length(pFill.Member), VText)
    and SameText(VText, pFill.Member);
end;

{ The tables of a SELECT, `A;B`; '' with the reason in pWhy when the SQL is not understood. }
function TablesOfSql(const pSql: string; out pWhy: string): string;
var
  VSource: TDfmrSqlSource;
  VTable: TDfmrSqlTable;
  VNames: TArray<string>;
begin
  VSource := ReadSelectSource(pSql);
  pWhy := VSource.Reason;
  VNames := nil;
  for VTable in VSource.Tables do
    if not MatchText(VTable.Name, VNames) then
      VNames := VNames + [VTable.Name];
  Result := string.Join(FR_ORIGIN_TABLE_SEPARATOR, VNames);
end;

{ ---- the index ---- }

constructor TCacheOriginTracer.Create(const pIndexFile: string; const pIsTable: TFrTableCheck);
begin
  inherited Create;
  FIsTable := pIsTable;
  if pIndexFile = '' then
    FWhyNot := 'no project index was given (--db <project index>)'
  else if not TFile.Exists(pIndexFile) then
    FWhyNot := 'the project index does not exist: ' + pIndexFile
  else
  begin
    FConn := TFDConnection.Create(nil);
    ConnectReadOnly(FConn, pIndexFile);
  end;
end;

destructor TCacheOriginTracer.Destroy;
begin
  FConn.Free;
  inherited;
end;

function TCacheOriginTracer.Rows(const pSql: string; const pParams: array of Variant): TRows;
var
  VQuery: TFDQuery;
  VCell: TCell;
  VI: Integer;
begin
  Result := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := FConn;
    VQuery.Open(pSql, pParams);
    while not VQuery.Eof do
    begin
      VCell := nil;
      SetLength(VCell, VQuery.FieldCount);
      for VI := 0 to High(VCell) do
        VCell[VI] := VQuery.Fields[VI].AsString;
      Result := Result + [VCell];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function TCacheOriginTracer.Scalar(const pSql: string; const pParams: array of Variant): string;
var
  VRows: TRows;
begin
  VRows := Rows(pSql, pParams);
  Result := if Length(VRows) = 0 then '' else VRows[0][0];
end;

{ A row of SQL_FILLS or SQL_SHARERS. }
function FillOf(const pRow: TCell): TFill;
const
  C_MEMBER = 0;
  C_FILE = 1;
  C_LINE = 2;
  C_COL = 3;
  C_ROUTINE = 4;
  C_PATH = 5;
begin
  Result.Member := pRow[C_MEMBER];
  Result.FileId := pRow[C_FILE];
  Result.Line := pRow[C_LINE].ToInteger;
  Result.Col := pRow[C_COL].ToInteger;
  Result.Routine := StrToInt64Def(pRow[C_ROUTINE], NO_SYMBOL);
  Result.Path := pRow[C_PATH];
end;

{ The places that fill a symbol. pStale = a unit whose text is not what the index holds; its places are left out. }
function TCacheOriginTracer.FillsOf(pSymbol: Int64; out pStale: string): TArray<TFill>;
var
  VRow: TCell;
  VFill: TFill;
begin
  Result := nil;
  pStale := '';
  for VRow in Rows(SQL_FILLS, [pSymbol]) do
  begin
    VFill := FillOf(VRow);
    if IsCurrent(VFill) then
      Result := Result + [VFill]
    else
      pStale := UnitOfPath(VFill.Path);
  end;
end;

{ The datasets that take the data of pSymbol as theirs (`Other.AttachTable(X.Table, nil)`): a row put into one is in both. }
function TCacheOriginTracer.SharersOf(pSymbol: Int64): TArray<Int64>;
const
  C_SHARER = 6;
var
  VRow: TCell;
  VFill: TFill;
begin
  Result := nil;
  for VRow in Rows(SQL_SHARERS, [pSymbol]) do
  begin
    VFill := FillOf(VRow);
    if IsCurrent(VFill) and (FirstArgument(VFill) = pSymbol) then
      Result := Result + [VRow[C_SHARER].ToInt64];
  end;
end;

{ The symbol of the dataset that is the first argument of a call, or the right side of `Data :=`: `qry`, `dm.qry`,
  `dm.qry.Data`; NO_SYMBOL = anything else. Only the bracket or the assignment may stand in between. }
function TCacheOriginTracer.FirstArgument(const pFill: TFill): Int64;
const
  C_ID = 0;
  C_LINE = 1;
  C_COL = 2;
  C_SYMBOL = 3;
  C_RECEIVER = 4;
  C_KIND = 5;
  HOLDER_KINDS: array[0..5] of string = ('field', 'var', 'local', KIND_PARAM, 'variable', 'property');
var
  VRow: TCell;
  VChain: TArray<string>;
  VText: string;
begin
  Result := NO_SYMBOL;
  VChain := nil;
  for VRow in Rows(SQL_REFS_AFTER, [pFill.FileId, pFill.Line, pFill.Line + ARGUMENT_LINES, pFill.Line, pFill.Col]) do
  begin
    if VChain = nil then
    begin
      if not GapText(pFill.Path, pFill.Line, pFill.Col + Length(pFill.Member), VRow[C_LINE].ToInteger, VRow[C_COL].ToInteger,
        VText) or not TRegEx.IsMatch(VText, RX_GAP) then
        Exit;
    end
    else if not MatchStr(VRow[C_RECEIVER], VChain) then
      Continue;
    VChain := VChain + [VRow[C_ID]];
    if (VRow[C_SYMBOL] <> '') and MatchText(VRow[C_KIND], HOLDER_KINDS) then
      Result := VRow[C_SYMBOL].ToInt64;
  end;
end;

{ `Form.Component` for a component of a DFM, `TClass.Member` for a member of a class, else the name. }
function TCacheOriginTracer.SymbolLabel(pSymbol: Int64): string;
const
  C_NAME = 0;
  C_PARENT = 2;
  C_PARENT_KIND = 3;
  C_ROOT = 2;
var
  VRows: TRows;
begin
  VRows := Rows(SQL_DFM_OBJECT, [pSymbol]);
  if Length(VRows) > 0 then
    Exit(VRows[0][C_ROOT] + '.' + VRows[0][C_NAME]);
  VRows := Rows(SQL_SYMBOL, [pSymbol]);
  if Length(VRows) = 0 then
    Exit('');
  Result := if SameText(VRows[0][C_PARENT_KIND], 'class') then VRows[0][C_PARENT] + '.' + VRows[0][C_NAME]
    else VRows[0][C_NAME];
end;

function TCacheOriginTracer.IsParam(pSymbol: Int64): Boolean;
const
  C_KIND = 1;
var
  VRows: TRows;
begin
  VRows := Rows(SQL_SYMBOL, [pSymbol]);
  Result := (Length(VRows) > 0) and SameText(VRows[0][C_KIND], KIND_PARAM);
end;

{ ---- what a source dataset reads ---- }

{ The table or SQL code gives a dataset. The writes of the filling routine count first, then all; two different texts are
  no answer. }
function TCacheOriginTracer.TextWrites(pSymbol, pRoutine: Int64): TSourceFacts;
const
  C_MEMBER = 0;
  C_VALUE = 1;
  C_COMPLETE = 2;
  C_ROUTINE = 3;
  IS_COMPLETE = '1';
var
  VAll, VOwn: TRows;
  VRow: TCell;
  VMember, VWhy: string;
begin
  Result := Default(TSourceFacts);
  VAll := nil;
  for VMember in TEXT_MEMBERS do
    VAll := VAll + Rows(SQL_TEXT_WRITES, [pSymbol, VMember, VMember]);
  VOwn := nil;
  for VRow in VAll do
    if VRow[C_ROUTINE] = IntToStr(pRoutine) then
      VOwn := VOwn + [VRow];
  if Length(VOwn) > 0 then
    VAll := VOwn;
  if Length(VAll) = 0 then
    Exit;
  for VRow in VAll do
    if VRow[C_VALUE] <> VAll[0][C_VALUE] then
    begin
      Result.Note := SymbolLabel(pSymbol) + ' gets different texts in code';
      Exit;
    end;
  if VAll[0][C_COMPLETE] <> IS_COMPLETE then
    Result.Note := SymbolLabel(pSymbol) + ' gets a text that is put together at run time'
  else if SameText(VAll[0][C_MEMBER], TABLE_NAME_MEMBER) then
    Result.Tables := CleanTableName(VAll[0][C_VALUE])
  else
  begin
    Result.Sql := Trim(VAll[0][C_VALUE]);
    Result.Tables := TablesOfSql(Result.Sql, VWhy);
    Result.Note := VWhy;
  end;
end;

{ The TableName or the SQL the DFM gives a component. }
function TCacheOriginTracer.DfmSource(pSymbol: Int64): TSourceFacts;
const
  C_NAME = 0;
  C_PATH = 1;
var
  VRows: TRows;
  VDataset: TDfmrDataset;
  VWhy: string;
begin
  Result := Default(TSourceFacts);
  VRows := Rows(SQL_DFM_OBJECT, [pSymbol]);
  if (Length(VRows) = 0) or not TFile.Exists(VRows[0][C_PATH]) then
    Exit;
  for VDataset in LoadDfmForm(VRows[0][C_PATH]).Datasets do
    if SameText(VDataset.Name, VRows[0][C_NAME]) then
      if VDataset.TableName <> '' then
        Result.Tables := CleanTableName(VDataset.TableName)
      else if VDataset.Sql <> '' then
      begin
        Result.Sql := Trim(VDataset.Sql);
        Result.Tables := TablesOfSql(Result.Sql, VWhy);
        Result.Note := VWhy;
      end;
end;

{ What a source dataset reads: the text code gives it in the filling routine, the DFM's table or SQL, any other text code
  gives it, or (a cache itself) its own origins. }
function TCacheOriginTracer.SourceFacts(pSymbol, pRoutine: Int64; const pChain: TArray<Int64>): TSourceFacts;
var
  VOrigin: TFrCacheOrigin;
  VTable: string;
  VTables: TArray<string>;
begin
  Result := DfmSource(pSymbol);
  if (Result.Tables = '') and (Result.Sql = '') then
    Result := TextWrites(pSymbol, pRoutine);
  if (Result.Tables = '') and (Result.Sql = '') and (Result.Note = '') then
  begin
    VTables := nil;
    for VOrigin in TraceSymbol(pSymbol, pChain) do
    begin
      if VOrigin.SourceTables = '' then
      begin
        VTables := nil;
        Break;
      end;
      for VTable in VOrigin.SourceTables.Split([FR_ORIGIN_TABLE_SEPARATOR]) do
        if not MatchText(VTable, VTables) then
          VTables := VTables + [VTable];
    end;
    Result.Tables := string.Join(FR_ORIGIN_TABLE_SEPARATOR, VTables);
    if Result.Tables = '' then
      Result.Note := 'the source of ' + SymbolLabel(pSymbol) + ' is not known';
  end;
  Result.Dataset := SymbolLabel(pSymbol);
end;

procedure TCacheOriginTracer.ApplySource(var pOrigin: TFrCacheOrigin; pSource, pRoutine: Int64; const pChain: TArray<Int64>);
var
  VFacts: TSourceFacts;
begin
  VFacts := SourceFacts(pSource, pRoutine, pChain);
  pOrigin.SourceDataset := VFacts.Dataset;
  pOrigin.SourceTables := VFacts.Tables;
  pOrigin.SourceSql := VFacts.Sql;
  pOrigin.Note := VFacts.Note;
end;

{ ---- the fills ---- }

{ The dataset a loop around an Append walks: the ONE other dataset whose Next is called in the innermost loop that has
  one. }
function TCacheOriginTracer.LoopSource(const pFill: TFill; pSymbol: Int64; out pInLoop: Boolean): Int64;
var
  VLoop: TCell;
  VFound: TRows;
begin
  Result := NO_SYMBOL;
  pInLoop := False;
  for VLoop in Rows(SQL_LOOPS, [pFill.Routine, pFill.Line]) do
  begin
    pInLoop := True;
    VFound := Rows(SQL_RECEIVERS, [pFill.Routine, MEMBER_NEXT, VLoop[0].ToInteger, VLoop[1].ToInteger, pSymbol]);
    if Length(VFound) = 1 then
      Exit(VFound[0][0].ToInt64);
    if Length(VFound) > 1 then
      Exit;
  end;
end;

{ The rows of a stream: the one dataset the routine saves to a stream, else the one table its request text names
  (`TABLE=NAME`, or `'TABLE=' + NAME_CONST` with a unit constant whose value is the name). }
function TCacheOriginTracer.StreamSource(const pFill: TFill; pSymbol: Int64; var pOrigin: TFrCacheOrigin): Int64;
var
  VFound: TRows;
  VRow: TCell;
  VMatch: TMatch;
  VTables: TArray<string>;
  VConstText, VContinues: TRegEx;
begin
  Result := NO_SYMBOL;
  VFound := Rows(SQL_RECEIVERS, [pFill.Routine, MEMBER_SAVE, 1, MaxInt, pSymbol]);
  if Length(VFound) = 1 then
    Exit(VFound[0][0].ToInt64);
  VTables := nil;
  for VRow in Rows(SQL_REQUESTS, [pFill.Routine]) do
    for VMatch in TRegEx.Matches(VRow[0], RX_REQUEST) do
      if not MatchText(VMatch.Groups[1].Value, VTables) then
        VTables := VTables + [UpperCase(VMatch.Groups[1].Value)];
  VConstText := TRegEx.Create(RX_CONST_TEXT);
  VContinues := TRegEx.Create(RX_NAME_CONTINUES);
  for VRow in Rows(SQL_CONST_REQUESTS, [pFill.Routine]) do
  begin
    VMatch := VConstText.Match(VRow[0]);
    // a name that goes on in the text after the constant is not the constant's value
    if VMatch.Success and not VContinues.IsMatch(VRow[1]) and
      not MatchText(VMatch.Groups[1].Value, VTables) then
      VTables := VTables + [UpperCase(VMatch.Groups[1].Value)];
  end;
  if (Length(VTables) = 1) and FIsTable(VTables[0]) then
    pOrigin.SourceTables := VTables[0]
  else
    pOrigin.Note := 'the code does not say which rows the stream holds';
end;

{ One fill as an origin without the facts of its source; Pattern '' = it is none (an Append outside a loop is an edit).
  pSource = its source dataset. }
function TCacheOriginTracer.OriginOf(const pFill: TFill; pSymbol: Int64; out pSource: Int64): TFrCacheOrigin;
var
  VInLoop: Boolean;
begin
  Result := Default(TFrCacheOrigin);
  Result.FillUnit := UnitOfPath(pFill.Path);
  Result.FillRoutine := SymbolLabel(pFill.Routine);
  pSource := NO_SYMBOL;
  if MatchText(pFill.Member, ['CopyDataSet', 'LoadFromDataSet', 'CopyData', 'AppendData']) then
    Result.Pattern := FR_ORIGIN_COPY
  else if SameText(pFill.Member, 'Data') then
    Result.Pattern := FR_ORIGIN_DATA
  else if MatchText(pFill.Member, ['AttachTable', 'CloneCursor', 'AttachedTo']) then
    Result.Pattern := FR_ORIGIN_SHARED
  else if SameText(pFill.Member, 'LoadFromStream') then
  begin
    Result.Pattern := FR_ORIGIN_STREAM;
    pSource := StreamSource(pFill, pSymbol, Result);
  end
  else if SameText(pFill.Member, 'LoadFromFile') then
  begin
    Result.Pattern := FR_ORIGIN_FILE;
    Result.Note := 'the rows come from a file';
  end
  else
  begin
    pSource := LoopSource(pFill, pSymbol, VInLoop);
    if VInLoop then
      Result.Pattern := FR_ORIGIN_LOOP
    else if MatchText(pFill.Member, ['AppendRecord', 'InsertRecord']) then
    begin
      Result.Pattern := FR_ORIGIN_ROWS;
      Result.Note := 'the rows are written in the code';
    end;
  end;
  if MatchText(Result.Pattern, [FR_ORIGIN_COPY, FR_ORIGIN_DATA, FR_ORIGIN_SHARED]) then
    pSource := FirstArgument(pFill);
  if (pSource = NO_SYMBOL) and (Result.Note = '') and not Result.SourceKnown then
    Result.Note := 'the code does not name one source dataset';
end;

{ ---- a dataset handed to a routine ---- }

function TCacheOriginTracer.PassedTo(pSymbol: Int64): TArray<TPassed>;
const
  C_CALLEE = 0;
  C_INDEX = 1;
  C_FILE = 2;
  C_LINE = 3;
  C_COL = 4;
  C_CALLER = 5;
  C_PATH = 6;
var
  VRow: TCell;
  VPassed: TPassed;
begin
  Result := nil;
  for VRow in Rows(SQL_PASSED, [pSymbol]) do
  begin
    VPassed.Param := StrToInt64Def(Scalar(SQL_PARAM, [VRow[C_CALLEE].ToInt64, VRow[C_INDEX].ToInteger]), NO_SYMBOL);
    VPassed.FileId := VRow[C_FILE];
    VPassed.Line := VRow[C_LINE].ToInteger;
    VPassed.Col := VRow[C_COL].ToInteger;
    VPassed.Caller := StrToInt64Def(VRow[C_CALLER], NO_SYMBOL);
    VPassed.Path := VRow[C_PATH];
    if VPassed.Param <> NO_SYMBOL then
      Result := Result + [VPassed];
  end;
end;

{ The dataset the call gives another parameter of the routine; NO_SYMBOL = it is no single name. }
function TCacheOriginTracer.ArgumentOf(const pPassed: TPassed; pParam: Int64): Int64;
var
  VFound: TRows;
begin
  VFound := Rows(SQL_ARGUMENT, [pPassed.FileId, pPassed.Line, pPassed.Col, Scalar(SQL_PARAM_INDEX, [pParam]).ToInteger]);
  Result := if Length(VFound) = 1 then VFound[0][0].ToInt64 else NO_SYMBOL;
end;

{ A stream whose rows the routine does not name: the one table name among the literal arguments of the call. }
procedure TCacheOriginTracer.NameTableByLiteral(const pPassed: TPassed; var pOrigin: TFrCacheOrigin);
var
  VRow: TCell;
  VTables: TArray<string>;
begin
  VTables := nil;
  for VRow in Rows(SQL_LITERAL_ARGS, [pPassed.FileId, pPassed.Line, pPassed.Col]) do
    if FIsTable(VRow[0]) then
      VTables := VTables + [UpperCase(VRow[0])];
  if Length(VTables) <> 1 then
    Exit;
  pOrigin.SourceTables := VTables[0];
  pOrigin.Note := 'the call names the table';
end;

{ What fills the parameter fills the dataset. A source that is a parameter too is the argument of the same call. }
procedure TCacheOriginTracer.TracePassed(const pPassed: TPassed; const pChain: TArray<Int64>; var pOut: TArray<TFrCacheOrigin>);
var
  VFill: TFill;
  VOrigin: TFrCacheOrigin;
  VSource, VRoutine: Int64;
  VStale: string;
begin
  for VFill in FillsOf(pPassed.Param, VStale) do
  begin
    VOrigin := OriginOf(VFill, pPassed.Param, VSource);
    if VOrigin.Pattern = '' then
      Continue;
    VRoutine := VFill.Routine;
    if (VSource <> NO_SYMBOL) and IsParam(VSource) then
    begin
      VSource := ArgumentOf(pPassed, VSource);
      VRoutine := pPassed.Caller;
      if VSource = NO_SYMBOL then
        VOrigin.Note := 'the call does not name one source dataset';
    end;
    if VSource <> NO_SYMBOL then
      ApplySource(VOrigin, VSource, VRoutine, pChain)
    else if (VOrigin.Pattern = FR_ORIGIN_STREAM) and not VOrigin.SourceKnown then
      NameTableByLiteral(pPassed, VOrigin);
    VOrigin.Note := 'called from ' + SymbolLabel(pPassed.Caller) + ' (' + UnitOfPath(pPassed.Path) + ')' +
      (if VOrigin.Note = '' then '' else '; ' + VOrigin.Note);
    AddOrigin(pOut, VOrigin);
  end;
end;

{ ---- the trace ---- }

{ The rows code puts into a dataset that shares the data of the traced one. }
procedure TCacheOriginTracer.TraceSharer(pSharer: Int64; const pChain: TArray<Int64>; var pOut: TArray<TFrCacheOrigin>);
var
  VOrigin, VShared: TFrCacheOrigin;
begin
  for VOrigin in TraceSymbol(pSharer, pChain) do
    if not MatchText(VOrigin.Pattern, [FR_ORIGIN_UNKNOWN, FR_ORIGIN_SHARED]) then
    begin
      VShared := VOrigin;
      VShared.Note := 'filled through ' + SymbolLabel(pSharer) + ', which shares its data' +
        (if VOrigin.Note = '' then '' else '; ' + VOrigin.Note);
      AddOrigin(pOut, VShared);
    end;
end;

function InChain(pSymbol: Int64; const pChain: TArray<Int64>): Boolean;
var
  VSeen: Int64;
begin
  for VSeen in pChain do
    if VSeen = pSymbol then
      Exit(True);
  Result := False;
end;

{ Every place that fills a dataset. pChain = the datasets on the way (cycle guard). }
function TCacheOriginTracer.TraceSymbol(pSymbol: Int64; const pChain: TArray<Int64>): TArray<TFrCacheOrigin>;
var
  VFill: TFill;
  VPassed: TPassed;
  VOrigin: TFrCacheOrigin;
  VSource, VSharer: Int64;
  VFacts: TSourceFacts;
  VStale: string;
  VChain: TArray<Int64>;
begin
  Result := nil;
  if InChain(pSymbol, pChain) then
    Exit(TArray<TFrCacheOrigin>.Create(UnknownOrigin('the datasets fill each other')));
  if Length(pChain) >= MAX_HOPS then
    Exit(TArray<TFrCacheOrigin>.Create(UnknownOrigin(Format('the source is more than %d datasets away', [MAX_HOPS]))));
  VChain := pChain + [pSymbol];
  for VFill in FillsOf(pSymbol, VStale) do
  begin
    VOrigin := OriginOf(VFill, pSymbol, VSource);
    if InChain(VSource, VChain) then
      Continue; // its rows are already those of the dataset the trace came from
    if VSource <> NO_SYMBOL then
      ApplySource(VOrigin, VSource, VFill.Routine, VChain);
    if VOrigin.Pattern <> '' then
      AddOrigin(Result, VOrigin);
  end;
  for VPassed in PassedTo(pSymbol) do
    TracePassed(VPassed, VChain, Result);
  for VSharer in SharersOf(pSymbol) do
    TraceSharer(VSharer, VChain, Result);
  if Length(Result) > 0 then
    Exit;
  VFacts := TextWrites(pSymbol, NO_SYMBOL);
  if (VFacts.Tables <> '') or (VFacts.Sql <> '') then
  begin
    VOrigin := Default(TFrCacheOrigin);
    VOrigin.Pattern := FR_ORIGIN_CODE;
    VOrigin.SourceTables := VFacts.Tables;
    VOrigin.SourceSql := VFacts.Sql;
    VOrigin.Note := VFacts.Note;
    Exit(TArray<TFrCacheOrigin>.Create(VOrigin));
  end;
  Result := [UnknownOrigin(if VStale <> '' then 'the index is older than ' + VStale + ': index the project again'
    else 'no code in the index fills it')];
end;

function TCacheOriginTracer.Trace(const pDfmFile, pDataset: string): TArray<TFrCacheOrigin>;
var
  VSymbol, VSource: string;
  VDataset: TDfmrDataset;
  VOrigin: TFrCacheOrigin;
begin
  if FWhyNot <> '' then
    Exit(TArray<TFrCacheOrigin>.Create(UnknownOrigin(FWhyNot)));
  VSymbol := Scalar(SQL_DFM_SYMBOL, [ExpandFileName(pDfmFile), pDataset]);
  if VSymbol = '' then
    Exit(TArray<TFrCacheOrigin>.Create(UnknownOrigin(Format('the index has no declaration of %s of %s', [pDataset, ExtractFileName(pDfmFile)]))));
  for VDataset in LoadDfmForm(pDfmFile).Datasets do
    if SameText(VDataset.Name, pDataset) and (VDataset.AttachedTo <> '') then
    begin
      VOrigin := Default(TFrCacheOrigin);
      VOrigin.Pattern := FR_ORIGIN_SHARED;
      VOrigin.FillUnit := UnitOfPath(pDfmFile);
      VOrigin.SourceDataset := VDataset.AttachedTo;
      VSource := Scalar(SQL_DFM_SYMBOL, [ExpandFileName(pDfmFile), VDataset.AttachedTo]);
      if VSource <> '' then
        ApplySource(VOrigin, VSource.ToInt64, NO_SYMBOL, [VSymbol.ToInt64]);
      VOrigin.Note := 'AttachedTo in the DFM' + (if VOrigin.Note = '' then '' else '; ' + VOrigin.Note);
      Exit(TArray<TFrCacheOrigin>.Create(VOrigin));
    end;
  Result := TraceSymbol(VSymbol.ToInt64, nil);
end;

function TCacheOriginTracer.MemberDatasets: TArray<TFrMemberDataset>;
const // the fields of SQL_MEMBER_DATASETS
  C_ID = 0;
  C_CLASS = 1;
  C_FIELD = 2;
  C_PATH = 3;
var
  VRow: TCell;
  VMember: TFrMemberDataset;
begin
  Result := nil;
  if FWhyNot <> '' then
    Exit;
  for VRow in Rows(SQL_MEMBER_DATASETS, []) do
  begin
    VMember.SymbolId := VRow[C_ID].ToInt64;
    VMember.OwnerClass := VRow[C_CLASS];
    VMember.Field := VRow[C_FIELD];
    VMember.UnitName := UnitOfPath(VRow[C_PATH]);
    Result := Result + [VMember];
  end;
end;

function TCacheOriginTracer.TraceMember(pSymbol: Int64): TArray<TFrCacheOrigin>;
begin
  if FWhyNot <> '' then
    Exit(TArray<TFrCacheOrigin>.Create(UnknownOrigin(FWhyNot)));
  Result := TraceSymbol(pSymbol, nil);
end;

function NewCacheOriginTracer(const pIndexFile: string; const pIsTable: TFrTableCheck): IFrCacheOriginTracer;
begin
  Result := TCacheOriginTracer.Create(pIndexFile, pIsTable);
end;

end.
