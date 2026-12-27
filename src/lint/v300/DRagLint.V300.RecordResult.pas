unit DRagLint.V300.RecordResult;

{ result-record-field-not-set: a function fills its record result field by field and returns with a field it never set. The compiler
  clears the strings, interfaces and dynamic arrays of a record result; a number, a Boolean, an enumeration, a pointer or an object
  keeps what was in that memory before. function-result-not-set is content with one field.

  PROOF. The record is declared once in the project, has no variant part (its fields share memory) and no `class operator Initialize`.
  Every way through the routine is followed: `Result.F := X` sets F; every other use of Result (`Result := X`, `Result.Init`, an
  argument, `with Result do`) may set all of it and ends the question for that way. A way that ends with an exception does not count.

  REPORTED only when code of the project reads the field, so that the garbage arrives somewhere. The message names one reader. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V270.CallPaths
  ;

const
  /// <summary>Rule id: a field of a record result is not set on some way through the function.</summary>
  RULE_RECORD_RESULT = 'result-record-field-not-set';

/// <summary>Finds functions that return a record with a field they did not set.</summary>
/// <param name="APaths">The call graph of the project.</param>
/// <returns>One finding per function, on its first line; it names every such field.</returns>
function RecordResultsNotSet(APaths: TCallPaths): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Analysis.Cfg
  , DRagLint.Analysis.DataFlow
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  WORD_RESULT = 'result';
  OPERATOR_INITIALIZE = 'Initialize';
  KIND_FIELD = 'field';
  NOTHING = -1;
  { types whose memory the compiler does not clear }
  PLAIN_TYPES: array[0..43] of string = ('integer', 'cardinal', 'longint', 'longword', 'int64', 'uint64', 'int32', 'uint32', 'smallint', 'shortint',
    'byte', 'word', 'int8', 'uint8', 'int16', 'uint16', 'nativeint', 'nativeuint', 'dword', 'boolean', 'bytebool', 'wordbool', 'longbool', 'bool',
    'double', 'single', 'extended', 'currency', 'real', 'comp', 'tdatetime', 'tdate', 'ttime', 'char', 'widechar', 'ansichar', 'pointer', 'pchar',
    'thandle', 'hwnd', 'hdc', 'hresult', 'tcolor', 'uint');
  SQL_FIELDS =
    'SELECT r.id, r.name, f.path, r.start_line, r.end_line, m.kind, m.name, COALESCE(m.signature, ''''), m.id FROM symbols r ' +
    'JOIN symbols m ON m.parent_id = r.id JOIN files f ON f.id = r.file_id WHERE r.kind = ''record'' ORDER BY r.id, m.id';
  SQL_OWN_TYPES = 'SELECT DISTINCT LOWER(name) FROM symbols WHERE kind IN (''enum'', ''class'')';
  SQL_READERS =
    'SELECT r.symbol_id, f.path, r.start_line, COALESCE(r.receiver_text, '''') FROM refs r JOIN symbols m ON m.id = r.symbol_id ' +
    'JOIN symbols p ON p.id = m.parent_id JOIN files f ON f.id = r.file_id ' +
    'WHERE m.kind = ''field'' AND p.kind = ''record'' AND r.access_mode = ''read'' ORDER BY r.id';
  SQL_FUNCTIONS = 'SELECT id, COALESCE(signature, '''') FROM symbols WHERE impl_start_line > 0 AND signature LIKE ''%:%''';
  MSG_NEVER = 'never sets';
  MSG_SOMETIMES = 'does not set on every way';
  MSG = '%s returns a %s and %s %s: the caller gets what was in memory before. %s is read in %s, line %d. ' +
    'Begin with Result := Default(%s)';

type
  TRecordField = record
    Id: Int64;
    Name: string;
  end;

  TRecordRow = class
  public
    Name, Path: string;          // dl:ok public-field -- REVIEWED 2026-12-27 a row that Load fills
    LineFrom, LineTo: Integer;   // dl:ok public-field -- REVIEWED 2026-12-27 a row that Load fills
    IsOut: Boolean;              // dl:ok public-field -- REVIEWED 2026-12-27 declared twice, a variant part, or an own Initialize
    IsChecked: Boolean;          // dl:ok public-field -- REVIEWED 2026-12-27 the source was looked at for a variant part
    Fields: TArray<TRecordField>;  // dl:ok public-field -- REVIEWED 2026-12-27 the fields whose memory is not cleared
    Names: TArray<string>;       // dl:ok public-field -- REVIEWED 2026-12-27 every field
  end;

  TReader = record
    Path: string;
    Line: Integer;
  end;

  TFieldBits = TArray<Boolean>;

  { Must-analysis: bit I is True when field I is set on every way to this point. }
  TFieldsSet = class(TInterfacedObject, IDataFlowAnalysis<TFieldBits>)
  strict private
    FRecord: TRecordRow;
    FSource: TBytes;
    function FieldOf(const AIdent: TTSNode; out ASets: Boolean): Integer;
    procedure Apply(const ANode: TTSNode; var AState: TFieldBits);
  public
    constructor Create(ARecord: TRecordRow; const ASource: TBytes);
    function Direction: TFlowDir;
    function Bottom: TFieldBits;
    function Boundary: TFieldBits;
    function Join(const A, B: TFieldBits): TFieldBits;
    function Transfer(const ABlock: TCfgBlock; const AIn: TFieldBits): TFieldBits;
    function Equals(const A, B: TFieldBits): Boolean; reintroduce;
  end;

  TRecordResultRun = class
  strict private
    FPaths: TCallPaths;
    FRecords: TObjectDictionary<string, TRecordRow>;
    FReaders: TDictionary<Int64, TReader>;
    FTypes: TDictionary<Int64, string>;   { function -> result type, lower case }
    procedure Load;
    procedure AddField(const ARow: TArray<string>; ALast: TRecordRow);
    function IsUsable(ARecord: TRecordRow): Boolean;
    function Look(ARoutine: TPathRoutine; ARecord: TRecordRow; out AFinding: TLintFinding): Boolean;
    function Report(ARoutine: TPathRoutine; ARecord: TRecordRow; const ASet, AEver: TFieldBits; out AFinding: TLintFinding): Boolean;
  public
    constructor Create(APaths: TCallPaths);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

{ ---------- TFieldsSet ---------- }

constructor TFieldsSet.Create(ARecord: TRecordRow; const ASource: TBytes);
begin
  inherited Create;
  FRecord:= ARecord;
  FSource:= ASource;
end;

function TFieldsSet.Direction: TFlowDir;
begin
  Result:= fdForward;
end;

function TFieldsSet.Bottom: TFieldBits;
begin
  SetLength(Result, Length(FRecord.Fields));
  for var I: Integer:= 0 to High(Result) do Result[I]:= True;
end;

function TFieldsSet.Boundary: TFieldBits;
begin
  Result:= nil;
  SetLength(Result, Length(FRecord.Fields));
end;

function TFieldsSet.Join(const A, B: TFieldBits): TFieldBits;
begin
  Result:= Copy(A);
  for var I: Integer:= 0 to High(Result) do Result[I]:= A[I] and B[I];
end;

function TFieldsSet.Equals(const A, B: TFieldBits): Boolean;
begin
  for var I: Integer:= 0 to High(A) do
    if A[I] <> B[I] then Exit(False);
  Result:= True;
end;

{ What the use AIdent of Result does. The index of a field that ASets says is set; NOTHING with ASets = every field may be set. }
function TFieldsSet.FieldOf(const AIdent: TTSNode; out ASets: Boolean): Integer;
begin
  Result:= NOTHING;
  ASets:= True;
  var LDot: TTSNode:= AIdent.Parent;
  if (LDot.NodeType <> V210_DOT) or not V210Same(LDot.ChildByField(V210_F_LHS), AIdent) then Exit;
  var LName: string:= CmpText(FSource, LDot.ChildByField(V210_F_RHS));
  if not MatchText(LName, FRecord.Names) then Exit;   { a method or a property }
  for var I: Integer:= 0 to High(FRecord.Fields) do
    if SameText(FRecord.Fields[I].Name, LName) then Result:= I;
  { `Result.F.X := 1`, `Result.F[0] := 1` and an argument count for the field as well; `A := Result.F` does not }
  var LNode: TTSNode:= LDot;
  var LUp: TTSNode:= LNode.Parent;
  while MatchStr(LUp.NodeType, [V210_DOT, 'exprSubscript', 'exprParens']) do
  begin
    LNode:= LUp;
    LUp:= LNode.Parent;
  end;
  ASets:= ((LUp.NodeType = V210_ASSIGN) and V210Same(LUp.ChildByField(V210_F_LHS), LNode)) or (LUp.NodeType = 'exprArgs') or
    (LUp.NodeType = V210_UNARY) or (LUp.NodeType = V210_CALL);
  if Result = NOTHING then ASets:= False;   { a field the compiler clears }
end;

procedure TFieldsSet.Apply(const ANode: TTSNode; var AState: TFieldBits);
begin
  if ANode.IsNull then Exit;
  var LNames: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(ANode, V210_IDENT, LNames);
    for var LName: TTSNode in LNames do
    begin
      if not SameText(CmpText(FSource, LName), WORD_RESULT) then Continue;
      if (LName.Parent.NodeType = V210_DOT) and not V210Same(LName.Parent.ChildByField(V210_F_LHS), LName) then Continue;   { X.Result }
      var LSets: Boolean;
      var LField: Integer:= FieldOf(LName, LSets);
      if not LSets then Continue;
      if LField <> NOTHING then AState[LField]:= True
      else AState:= Bottom;
    end;
  finally
    LNames.Free;
  end;
end;

function TFieldsSet.Transfer(const ABlock: TCfgBlock; const AIn: TFieldBits): TFieldBits;
begin
  Result:= Copy(AIn);
  for var LItem: TCfgItem in ABlock.Items do
  begin
    if IsValuedExit(LItem.Node, FSource) then Result:= Bottom;
    Apply(LItem.Node, Result);
  end;
end;

{ ---------- TRecordResultRun ---------- }

constructor TRecordResultRun.Create(APaths: TCallPaths);
begin
  inherited Create;
  FPaths:= APaths;
  FRecords:= TObjectDictionary<string, TRecordRow>.Create([doOwnsValues]);
  FReaders:= TDictionary<Int64, TReader>.Create;
  FTypes:= TDictionary<Int64, string>.Create;
end;

destructor TRecordResultRun.Destroy;
begin
  FTypes.Free;
  FReaders.Free;
  FRecords.Free;
  inherited Destroy;
end;

procedure TRecordResultRun.AddField(const ARow: TArray<string>; ALast: TRecordRow);
begin
  if ARow[5] <> KIND_FIELD then
  begin
    ALast.IsOut:= ALast.IsOut or SameText(ARow[6], OPERATOR_INITIALIZE);
    Exit;
  end;
  ALast.Names:= ALast.Names + [ARow[6]];
  var LField: TRecordField;
  LField.Name:= ARow[6];
  LField.Id:= StrToInt64(ARow[8]);
  var LType: string:= LowerCase(Trim(ARow[7]));
  if (LType <> '') and ((LType[1] = '^') or MatchStr(LType, PLAIN_TYPES)) then ALast.Fields:= ALast.Fields + [LField];
end;

procedure TRecordResultRun.Load;
var
  LRecord: TRecordRow;
  LLastId: string;
begin
  var LOwnTypes: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    PathQuery(FPaths.Ctx, SQL_OWN_TYPES, procedure(ARow: TArray<string>) begin LOwnTypes.AddOrSetValue(ARow[0], True); end);
    LLastId:= '';
    LRecord:= nil;
    PathQuery(FPaths.Ctx, SQL_FIELDS,
      procedure(ARow: TArray<string>)
      begin
        if ARow[0] <> LLastId then
        begin
          LLastId:= ARow[0];
          var LIsKnown: Boolean:= FRecords.TryGetValue(LowerCase(ARow[1]), LRecord);
          if not LIsKnown then
          begin
            LRecord:= TRecordRow.Create;
            FRecords.Add(LowerCase(ARow[1]), LRecord);
          end;
          LRecord.IsOut:= LRecord.IsOut or LIsKnown;
          LRecord.Name:= ARow[1];
          LRecord.Path:= ARow[2];
          LRecord.LineFrom:= StrToInt(ARow[3]);
          LRecord.LineTo:= StrToInt(ARow[4]);
        end;
        if LOwnTypes.ContainsKey(LowerCase(Trim(ARow[7]))) then ARow[7]:= PLAIN_TYPES[0];
        AddField(ARow, LRecord);
      end);
  finally
    LOwnTypes.Free;
  end;
  PathQuery(FPaths.Ctx, SQL_FUNCTIONS,
    procedure(ARow: TArray<string>)
    begin
      var LType: string:= V210ReturnType(ARow[1]);
      if FRecords.ContainsKey(LType) then FTypes.AddOrSetValue(StrToInt64(ARow[0]), LType);
    end);
  if FTypes.Count = 0 then Exit;
  PathQuery(FPaths.Ctx, SQL_READERS,
    procedure(ARow: TArray<string>)
    begin
      if SameText(ARow[3], WORD_RESULT) then Exit;
      var LReader: TReader;
      LReader.Path:= ARow[1];
      LReader.Line:= StrToInt(ARow[2]);
      FReaders.TryAdd(StrToInt64(ARow[0]), LReader);
    end);
end;

{ The fields of a variant part share memory: one assignment sets several. }
function TRecordResultRun.IsUsable(ARecord: TRecordRow): Boolean;
begin
  if not (ARecord.IsChecked or ARecord.IsOut) then
  begin
    ARecord.IsChecked:= True;
    var LLines: TArray<string>:= TEncoding.UTF8.GetString(TAstParseCache.Get(ARecord.Path).Src).Split([#10]);
    ARecord.IsOut:= (ARecord.LineTo > Length(LLines)) or (ARecord.LineFrom < 1);
    if not ARecord.IsOut then
      ARecord.IsOut:= TRegEx.IsMatch(string.Join(' ', Copy(LLines, ARecord.LineFrom - 1, ARecord.LineTo - ARecord.LineFrom + 1)), '\bcase\b', [roIgnoreCase]);
  end;
  Result:= not ARecord.IsOut and (ARecord.Fields <> nil);
end;

function TRecordResultRun.Report(ARoutine: TPathRoutine; ARecord: TRecordRow; const ASet, AEver: TFieldBits; out AFinding: TLintFinding): Boolean;
var
  LNever, LSometimes: TArray<string>;
  LReader, LShown: TReader;
  LFirst: string;
begin
  LFirst:= '';
  for var I: Integer:= 0 to High(ASet) do
  begin
    if ASet[I] or not FReaders.TryGetValue(ARecord.Fields[I].Id, LReader) then Continue;
    if AEver[I] then LSometimes:= LSometimes + [ARecord.Fields[I].Name]
    else LNever:= LNever + [ARecord.Fields[I].Name];
    if (LFirst = '') or (not AEver[I] and (Length(LNever) = 1)) then
    begin
      LFirst:= ARecord.Fields[I].Name;
      LShown:= LReader;
    end;
  end;
  AFinding:= Default(TLintFinding);
  if LFirst = '' then Exit(False);
  var LNames: TArray<string>:= if LNever <> nil then LNever else LSometimes;
  AFinding.RuleId:= RULE_RECORD_RESULT;
  AFinding.Severity:= FPaths.Ctx.Cfg.ApplySeverity(RULE_RECORD_RESULT, V210_WARNING);
  AFinding.FilePath:= ARoutine.Path;
  AFinding.StartLine:= ARoutine.Line;
  AFinding.EndLine:= ARoutine.Line;
  AFinding.StartCol:= 1;
  AFinding.EndCol:= 1;
  AFinding.SymbolName:= ARoutine.Name;
  AFinding.Message:= Format(MSG, [ARoutine.ShortName, ARecord.Name, if LNever <> nil then MSG_NEVER else MSG_SOMETIMES, string.Join(', ', LNames), LFirst,
    ExtractFileName(LShown.Path), LShown.Line, ARecord.Name]);
  Result:= True;
end;

function TRecordResultRun.Look(ARoutine: TPathRoutine; ARecord: TRecordRow; out AFinding: TLintFinding): Boolean;
var
  LIn, LOut: TArray<TFieldBits>;
begin
  Result:= False;
  var LBody: TTSNode:= FPaths.Body(ARoutine);
  if LBody.IsNull then Exit;
  var LSource: TBytes:= FPaths.SourceOf(ARoutine);
  var LText: string:= CmpText(LSource, LBody.Parent);
  { a field by itself; a nested routine or an anonymous method may set the rest }
  if not TRegEx.IsMatch(LText, '\bResult\s*\.', [roIgnoreCase]) then Exit;
  var LShort: string:= ARoutine.Name.Substring(ARoutine.Name.LastIndexOf('.') + 1);
  if TRegEx.IsMatch(LText, '\b' + TRegEx.Escape(LShort) + '\s*(?:\.\s*\w+\s*)?:=', [roIgnoreCase]) then Exit;
  var LInner: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(LBody.Parent, V210_ROUTINE, LInner);
    V210Collect(LBody.Parent, V210_LAMBDA, LInner);
    if LInner.Count > 1 then Exit;
  finally
    LInner.Free;
  end;
  var LFlow: TFieldsSet:= TFieldsSet.Create(ARecord, LSource);
  var LAnalysis: IDataFlowAnalysis<TFieldBits>:= LFlow;
  var LCfg: TCfg:= TCfgBuilder.Build(LBody.Parent, LSource);
  try
    if LCfg.Skipped or not TDataFlowSolver<TFieldBits>.Solve(LCfg, LAnalysis, LIn, LOut) then Exit;
    var LSet: TFieldBits:= LAnalysis.Bottom;
    var LEver: TFieldBits:= LAnalysis.Boundary;
    for var LBlock: TCfgBlock in LCfg.Blocks do
    begin
      var LAlone: TFieldBits:= LAnalysis.Transfer(LBlock, LAnalysis.Boundary);
      for var I: Integer:= 0 to High(LEver) do LEver[I]:= LEver[I] or LAlone[I];
    end;
    for var LPred: Integer in LCfg.Blocks[LCfg.ExitIdx].Pred do
      if not LCfg.Blocks[LPred].NoReturn then LSet:= LAnalysis.Join(LSet, LOut[LPred]);
    Result:= Report(ARoutine, ARecord, LSet, LEver, AFinding);
  finally
    LCfg.Free;
  end;
end;

function TRecordResultRun.Run: TArray<TLintFinding>;
var
  LType: string;
  LFinding: TLintFinding;
begin
  Result:= nil;
  Load;
  for var LRoutine: TPathRoutine in FPaths.Routines do
    if FTypes.TryGetValue(LRoutine.Id, LType) and IsUsable(FRecords[LType]) and Look(LRoutine, FRecords[LType], LFinding) then
      Result:= Result + [LFinding];
end;

function RecordResultsNotSet(APaths: TCallPaths): TArray<TLintFinding>;
begin
  var LRun: TRecordResultRun:= TRecordResultRun.Create(APaths);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

end.
