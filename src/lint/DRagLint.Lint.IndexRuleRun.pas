unit DRagLint.Lint.IndexRuleRun;

/// <summary>Runs the SELECT of a rule of your own on an index and turns its rows into findings.</summary>
/// <remarks>The statement may come from a project somebody else wrote. SQLite itself keeps it to reading: the guard of
/// `drag-lint sql` refuses ATTACH, PRAGMA, every write and every DDL, and this unit adds what a foreign text needs. Only the
/// functions on a list may be called, only tables of the index may be read, a value holds at most 1,000,000 characters, and time
/// and rows are limited, also inside the functions that can work for minutes (DRagLint.Sql.StoppableFunctions). The rule gets a connection of its own, so its limits and its guard touch no other reader.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.Lint.IndexRuleFile,
  DRagLint.Sql.StoppableFunctions,
  DRagLint.Storage.SQLite;

type
  /// <summary>How the run of one rule ended.</summary>
  /// <remarks>irsOk: every row is a finding. irsLimited: there are findings, but not all (the row limit, or rows without a place).
  /// irsNotRun: the index lacks what the rule needs. irsFailed: a broken file, a refused or wrong statement, or the time limit.</remarks>
  TIndexRuleStatus = (irsOk, irsLimited, irsNotRun, irsFailed);

  /// <summary>The answer of one rule.</summary>
  TIndexRuleResult = record
    /// <summary>One per row that names a file of the index and a line.</summary>
    Findings: TArray<TLintFinding>;
    /// <summary>How it ended.</summary>
    Status: TIndexRuleStatus;
    /// <summary>One line that says why Status is not irsOk; '' for irsOk.</summary>
    Reason: string;
    /// <summary>Milliseconds the query took.</summary>
    ElapsedMs: Int64;
  end;

  /// <summary>Runs rules on one index. Not thread-safe; use one per thread.</summary>
  TIndexRuleRunner = class
  strict private
    FFunctions: TStoppableSqlFunctions;
    FExpired  : TFunc<Boolean>; { asks the guard of the running rule; nil between two rules }
    FDbPath: string;
    FWallTime: Boolean;
    FStore : TSQLiteSymbolStore;
    FTables: TDictionary<string, Boolean>; { tables and views of the index, lower case }
    FFiles : TDictionary<string, string>;  { lower-case path -> the path as the index has it }
    FSchema: Integer;
    procedure Open;
    function UnmetNeed(const pRule: TIndexRule): string;
    procedure Query(const pRule: TIndexRule; var pResult: TIndexRuleResult);
  public
    /// <summary>Prepares a run; the index is opened by the first rule.</summary>
    /// <param name="pDbPath">The index, read only.</param>
    /// <param name="pWallTime">False: the limits are processor time, so a busy machine gives the same findings. True: wall time, for an editor that waits.</param>
    constructor Create(const pDbPath: string; pWallTime: Boolean = False);
    destructor Destroy; override;
    /// <summary>Runs one rule.</summary>
    /// <param name="pRule">The rule; one with a Problem is not run and fails with it.</param>
    /// <param name="pBudgetMs">The time left for the whole run; the smaller of this and the limit of the rule counts.</param>
    /// <returns>The findings and how the run ended. An error of the rule never raises.</returns>
    /// <exception cref="Exception">Only what says that the index itself cannot be read (too old, damaged, locked).</exception>
    function Run(const pRule: TIndexRule; pBudgetMs: Integer): TIndexRuleResult;
  end;

implementation

uses
  System.StrUtils,
  System.Math,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Async,
  FireDAC.Stan.Option,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  FireDAC.Phys.SQLiteWrapper,
  DRagLint.Lint.RuleGuard,
  DRagLint.Sql.Guarded,
  DRagLint.Storage.IndexAge;

const
  { sqlite3_limit ids }
  LIMIT_LENGTH = 0; LIMIT_COLUMN = 2; LIMIT_ATTACHED = 7; LIMIT_LIKE_PATTERN = 8;
  MAX_VALUE_CHARS = 1_000_000; { one call such as replace() on a longer value could not be interrupted }
  MAX_COLUMNS     = 100;
  MAX_LIKE        = 200; { LIKE and GLOB compare the pattern at every place of a value, and cannot be interrupted }
  PROGRESS_STEPS  = 50;  { steps of the query between two looks at the clock; each may be a function on a long value }
  ROWSET          = 10;
  COL_FILE = 'file'; COL_LINE = 'line'; COL_COL = 'col'; COL_SYMBOL = 'symbol'; COL_MESSAGE = 'message';

  { What a query over an index needs. A function that is not here is refused: SQLite and FireDAC add functions with every
    version, and some read or write files, load code or fill the memory. }
  FUNCTIONS: array[0..84] of string = (
    'abs', 'avg', 'bm25', 'ceil', 'ceiling', 'char', 'coalesce', 'concat', 'concat_ws', 'count', 'cume_dist', 'date', 'datetime',
    'dense_rank', 'first_value', 'floor', 'format', 'glob', 'group_concat', 'hex', 'highlight', 'ifnull', 'iif', 'instr', 'json',
    'json_array', 'json_array_length', 'json_each', 'json_extract', 'json_group_array', 'json_group_object', 'json_object',
    'json_quote', 'json_tree', 'json_type', 'json_valid', '->', '->>', 'julianday', 'lag', 'last_value', 'lead', 'length', 'like',
    'likelihood', 'likely', 'lower', 'ltrim', 'match', 'max', 'min', 'mod', 'nth_value', 'ntile', 'nullif', 'octet_length',
    'percent_rank', 'pow', 'power', 'printf', 'quote', 'rank', 'replace', 'round', 'row_number', 'rtrim', 'sign', 'snippet', 'sqrt',
    'strftime', 'string_agg', 'substr', 'substring', 'subtype', 'sum', 'time', 'timediff', 'total', 'trim', 'trunc', 'typeof',
    'unicode', 'unixepoch', 'unlikely', 'upper');
  { Not in sqlite_master, and harmless. }
  EXTRA_TABLES: array[0..4] of string = ('json_each', 'json_tree', 'sqlite_master', 'sqlite_schema', 'sqlite_sequence');
  { Table-valued functions that read files or raw pages; refused even when no column of them is read. }
  FILE_TABLES: array[0..9] of string = ('completion', 'csv', 'dbstat', 'fsdir', 'lsdir', 'readfile', 'sqlite_dbdata', 'sqlite_dbpage',
    'sqlite_dbptr', 'zipfile');

type
  { The guard of `drag-lint sql`, for a text that is not the user's own. }
  TIndexRuleGuard = class(TSqlGuard)
  strict private
    FKnown: TDictionary<string, Boolean>;
  protected
    function AllowsFunction(const pName: string): Boolean; override;
    function AllowsRead(const pTable, pColumn: string): Boolean; override;
  public
    constructor Create(pConnection: TFDConnection; pTimeoutMs: Integer; pTables: TDictionary<string, Boolean>; pCpuTime: Boolean);
    function TimeIsUp: Boolean;
  end;

constructor TIndexRuleGuard.Create(pConnection: TFDConnection; pTimeoutMs: Integer; pTables: TDictionary<string, Boolean>; pCpuTime: Boolean);
begin
  FKnown:= pTables; { before the hooks are set }
  inherited Create(pConnection, pTimeoutMs, pCpuTime);
end;

function TIndexRuleGuard.TimeIsUp: Boolean;
begin
  Result:= Expired;
end;

function TIndexRuleGuard.AllowsFunction(const pName: string): Boolean;
begin
  Result:= MatchText(pName, FUNCTIONS);
end;

function TIndexRuleGuard.AllowsRead(const pTable, pColumn: string): Boolean;
begin
  Result:= FKnown.ContainsKey(LowerCase(pTable)) or MatchText(pTable, EXTRA_TABLES);
  { no column: SQLite also asks for the name of a WITH table, which no list can know }
  if not Result and (pColumn = '') then
    Result:= not MatchText(pTable, FILE_TABLES) and not StartsText('pragma_', pTable);
end;

{ The first word of a statement behind blanks and comments, lower case. }
function FirstWord(const pSql: string): string;
begin
  Result:= '';
  var I: Integer:= 1;
  while I <= Length(pSql) do
  begin
    if CharInSet(pSql[I], [' ', #9, #10, #13]) then Inc(I)
    else if Copy(pSql, I, 2) = '--' then
      while (I <= Length(pSql)) and (pSql[I] <> #10) do Inc(I)
    else if Copy(pSql, I, 2) = '/*' then
    begin
      var Close: Integer:= PosEx('*/', pSql, I + 2);
      if Close = 0 then Exit;
      I:= Close + 2;
    end
    else Break;
  end;
  var First: Integer:= I;
  while (I <= Length(pSql)) and CharInSet(pSql[I], ['a'..'z', 'A'..'Z', '_']) do Inc(I);
  Result:= LowerCase(Copy(pSql, First, I - First));
end;

(* The message of a row. A value that holds {name} itself stays as it is: the pattern is read once, from left to right. *)
function MessageOf(const pPattern: string; pRow: TFDQuery): string;
begin
  Result:= '';
  var From: Integer:= 1;
  while From <= Length(pPattern) do
  begin
    var Open: Integer:= PosEx('{', pPattern, From);
    var Close: Integer:= if Open = 0 then 0 else PosEx('}', pPattern, Open);
    if Close = 0 then Exit(Result + Copy(pPattern, From, MaxInt));
    var Field: TField:= pRow.FindField(Copy(pPattern, Open + 1, Close - Open - 1));
    Result:= Result + Copy(pPattern, From, Open - From)  // dl:ok concat-in-loop@aa4c -- one pass per {column} of a message of one line
      + (if Field = nil then Copy(pPattern, Open, Close - Open + 1) else TIndexRuleFile.CleanText(Field.AsString));
    From:= Close + 1;
  end;
end;

{ A line or column number: 1 or more; 0 = the field holds none. }
function NumberIn(pField: TField): Integer;
begin
  Result:= 0;
  if (pField = nil) or pField.IsNull then Exit;
  var Number: Int64;
  if TryStrToInt64(pField.AsString, Number) and (Number > 0) and (Number <= MaxInt) then Result:= Integer(Number);
end;

constructor TIndexRuleRunner.Create(const pDbPath: string; pWallTime: Boolean);
begin
  inherited Create;
  FWallTime:= pWallTime;
  FDbPath:= pDbPath;
  FTables:= TDictionary<string, Boolean>.Create;
  FFiles := TDictionary<string, string>.Create;
end;

destructor TIndexRuleRunner.Destroy;
begin
  FStore.Free;
  FFunctions.Free; { behind the connection that calls it }
  FFiles.Free;
  FTables.Free;
  inherited;
end;

procedure TIndexRuleRunner.Open;
begin
  if FStore <> nil then Exit;
  var Store: TSQLiteSymbolStore:= TSQLiteSymbolStore.Create(FDbPath, {AReadOnly=}True);
  try
    var Row: TFDQuery:= TFDQuery.Create(nil);
    try
      Row.Connection:= Store.GetConnection;
      Row.FetchOptions.Unidirectional:= True;
      Row.Open('SELECT name FROM sqlite_master WHERE type IN (''table'', ''view'')');
      while not Row.Eof do
      begin
        FTables.AddOrSetValue(LowerCase(Row.Fields[0].AsString), True);
        Row.Next;
      end;
      Row.Open('SELECT path FROM files');
      while not Row.Eof do
      begin
        FFiles.AddOrSetValue(LowerCase(Row.Fields[0].AsString), Row.Fields[0].AsString);
        Row.Next;
      end;
      Row.Open('SELECT value FROM schema_meta WHERE key = ''schema_version''');
      if not Row.Eof then FSchema:= StrToIntDef(Row.Fields[0].AsString, 0);
    finally
      Row.Free;
    end;
    var Native: TObject:= TObject(Store.GetConnection.CliObj);
    if Native is not TSQLiteDatabase then raise ESqlGuardError.Create('the limits of the rule cannot be set');
    TSQLiteDatabase(Native).Limits[LIMIT_LENGTH]      := MAX_VALUE_CHARS;
    TSQLiteDatabase(Native).Limits[LIMIT_COLUMN]      := MAX_COLUMNS;
    TSQLiteDatabase(Native).Limits[LIMIT_ATTACHED]    := 0;
    TSQLiteDatabase(Native).Limits[LIMIT_LIKE_PATTERN]:= MAX_LIKE;
    FFunctions:= TStoppableSqlFunctions.Create(TSQLiteDatabase(Native), MAX_VALUE_CHARS,
      function: Boolean begin Result:= Assigned(FExpired) and FExpired(); end);
    FStore:= Store;
    Store:= nil;
  finally
    Store.Free;
  end;
end;

function TIndexRuleRunner.UnmetNeed(const pRule: TIndexRule): string;
begin
  Result:= '';
  if FSchema < pRule.NeedsSchema then
    Exit(Format('it needs index schema %d and this index has %d; index the project again', [pRule.NeedsSchema, FSchema]));
  for var Table: string in pRule.NeedsTables do
    if not FTables.ContainsKey(LowerCase(Table)) then
      Exit(Format('it needs the table %s, which this index does not have; index the project again', [Table]));
end;

procedure TIndexRuleRunner.Query(const pRule: TIndexRule; var pResult: TIndexRuleResult);
begin
  var Row: TFDQuery:= TFDQuery.Create(nil);
  try
    Row.Connection:= FStore.GetConnection;
    Row.FetchOptions.Mode:= fmOnDemand;
    Row.FetchOptions.RowsetSize:= ROWSET;
    Row.FetchOptions.Unidirectional:= True;
    { the text goes to SQLite as it is: no macros, no parameters, no escape sequences of FireDAC }
    Row.ResourceOptions.MacroCreate:= False;
    Row.ResourceOptions.MacroExpand:= False;
    Row.ResourceOptions.ParamCreate:= False;
    Row.ResourceOptions.EscapeExpand:= False;
    Row.SQL.Text:= pRule.Sql;  // dl:ok taint-sql-injection@ea51 -- running the query of the rule file is the feature; the authorizer of TIndexRuleGuard keeps it to reading the index
    Row.Open;

    var FileField: TField:= Row.FindField(COL_FILE);
    var LineField: TField:= Row.FindField(COL_LINE);
    if (FileField = nil) or (LineField = nil) then
    begin
      pResult.Status:= irsFailed;
      pResult.Reason:= Format('the query has no column "%s"; a rule must return "file" and "line"', [if FileField = nil then COL_FILE else COL_LINE]);
      Exit;
    end;
    var ColField: TField:= Row.FindField(COL_COL);
    var SymbolField: TField:= Row.FindField(COL_SYMBOL);
    var MessageField: TField:= Row.FindField(COL_MESSAGE);
    var Pattern: string:= if pRule.MessageText <> '' then pRule.MessageText else pRule.Title;
    var Seen: Integer:= 0;
    var Placeless: Integer:= 0;
    var Found: TList<TLintFinding>:= TList<TLintFinding>.Create;
    try
      while not Row.Eof and (Seen < pRule.MaxRows) do
      begin
        Inc(Seen);
        var Finding: TLintFinding:= Default(TLintFinding);
        Finding.StartLine:= NumberIn(LineField);
        { only a file of the index: a finding makes the run read that file for its review markers }
        if (Finding.StartLine = 0) or not FFiles.TryGetValue(LowerCase(FileField.AsString), Finding.FilePath) then Inc(Placeless)
        else
        begin
          Finding.RuleId    := pRule.Id;
          Finding.Severity  := pRule.Severity;
          Finding.StartCol  := Max(1, NumberIn(ColField));
          Finding.EndLine   := Finding.StartLine;
          Finding.EndCol    := Finding.StartCol;
          if SymbolField <> nil then Finding.SymbolName:= TIndexRuleFile.CleanText(SymbolField.AsString);
          if MessageField <> nil then Finding.Message:= TIndexRuleFile.CleanText(MessageField.AsString);
          if Finding.Message = '' then Finding.Message:= TIndexRuleFile.CleanText(MessageOf(Pattern, Row));
          Found.Add(Finding);
        end;
        Row.Next;
      end;
      pResult.Findings:= Found.ToArray;
    finally
      Found.Free;
    end;
    if not Row.Eof then
      pResult.Reason:= Format('only the first %d rows are reported ("max_rows" raises that to at most %d)', [pRule.MaxRows, TIndexRuleFile.MAX_ROWS]);
    if Placeless > 0 then
      pResult.Reason:= pResult.Reason + (if pResult.Reason = '' then '' else '; ')
        + Format('%d row(s) are left out: "file" is no file of the index or "line" no line number', [Placeless]);
    if pResult.Reason <> '' then pResult.Status:= irsLimited;
  finally
    Row.Free;
  end;
end;

function TIndexRuleRunner.Run(const pRule: TIndexRule; pBudgetMs: Integer): TIndexRuleResult;

  function Ended(pStatus: TIndexRuleStatus; const pReason: string): TIndexRuleResult;
  begin
    Result:= Default(TIndexRuleResult);
    Result.Status:= pStatus;
    Result.Reason:= TIndexRuleFile.CleanText(pReason);
  end;

begin
  if pRule.Problem <> '' then Exit(Ended(irsFailed, pRule.Problem));
  var Why: string;
  if not IsSingleStatement(pRule.Sql, Why) then Exit(Ended(irsFailed, 'refused: ' + Why));
  { BEGIN EXCLUSIVE would lock the index for the others, and it is no write }
  if not MatchStr(FirstWord(pRule.Sql), ['select', 'with']) then Exit(Ended(irsFailed, 'refused: a rule is one SELECT (or WITH .. SELECT)'));
  if pBudgetMs <= 0 then Exit(Ended(irsFailed, 'not run: the time for all rules on the index is used up'));
  Open;
  Why:= UnmetNeed(pRule);
  if Why <> '' then Exit(Ended(irsNotRun, 'not run: ' + Why));

  Result:= Default(TIndexRuleResult);
  var Limit: Integer:= Min(pRule.TimeoutMs, pBudgetMs);
  var Guard: TIndexRuleGuard:= TIndexRuleGuard.Create(FStore.GetConnection, Limit, FTables, not FWallTime);
  try
    TSQLiteDatabase(FStore.GetConnection.CliObj).ProgressNOpers:= PROGRESS_STEPS;
    FExpired:= Guard.TimeIsUp;
    try
      Query(pRule, Result);
    except
      on E: Exception do
      begin
        if Guard.TimedOut then Result:= Ended(irsFailed, Format('stopped after %d ms%s: the time limit of a rule ("timeout_ms", at most %d)',
          [Limit, if FWallTime then '' else ' of processor time', TIndexRuleFile.MAX_TIMEOUT_MS]))
        else if Guard.Denied then Result:= Ended(irsFailed, 'refused: ' + Guard.Explain)
        else if E is EIndexTooOld then Result:= Ended(irsFailed, 'the query is wrong for this index: ' + EIndexTooOld(E).SqlError) { a name the index does not have }
        else if TRuleGuard.MustPass(E, '') then raise
        else Result:= Ended(irsFailed, 'the query is wrong: ' + E.Message);
      end;
    end;
    Result.ElapsedMs:= Guard.ElapsedMs;
  finally
    FExpired:= nil;
    Guard.Free;
  end;
end;

end.