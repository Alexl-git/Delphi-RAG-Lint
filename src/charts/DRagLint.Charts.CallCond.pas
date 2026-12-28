unit DRagLint.Charts.CallCond;

/// <summary>The conditions a call stands under, in short words: "only when ...".</summary>

interface

uses
  System.JSON,
  System.Generics.Collections,
  DRagLint.Charts.Index,
  DRagLint.Charts.Source,
  DRagLint.Charts.Trace.Shim  // dl:unit DRagLint.Charts.Trace.Shim accepted -- the form name belongs to the condition reader
  ;

/// <summary>Tells one branch from another.</summary>
/// <param name="pE">A condition read from the source.</param>
/// <returns>Place and keyword of the statement that owns the branch.</returns>
function CondKey(const pE: TShimResult): string;
/// <summary>Whether every condition of one chain is in another.</summary>
/// <param name="pInner">The chain to look for.</param>
/// <param name="pOuter">The chain to look in.</param>
/// <returns>True also for an empty pInner.</returns>
function ChainWithin(const pInner, pOuter: TArray<TShimResult>): Boolean;
/// <summary>What must hold for the steps a condition governs.</summary>
/// <param name="pE">A branch around the step, or an early Exit before it.</param>
/// <returns>The condition, negated where the step runs without it; '' for a loop and for `nothing was raised`.</returns>
function StepCondText(const pE: TShimResult): string;
/// <summary>The places of further conditions, for the end of a sentence.</summary>
/// <param name="pPlaces">Unit.pas:12, one per condition.</param>
/// <returns>`and 2 more, at A.pas:12, A.pas:9`; after three places `...`. The number is that of all.</returns>
function MorePlaces(const pPlaces: TArray<string>): string;

const
  /// <summary>Begins the answer about a call whose source is not as the index read it.</summary>
  CONDITION_NOT_READ = 'condition not read: ';

/// <summary>The words that mark a call in a text answer.</summary>
/// <param name="pOnly">The answer of TCallConditions.</param>
/// <returns>`CONDITIONAL only when ...`, `CONDITION NOT READ: Unit.pas ...`, or '' for a call that always runs.</returns>
function ConditionMark(const pOnly: string): string;
/// <summary>Adds the condition of a call to a JSON object.</summary>
/// <param name="pObj">The object of the call.</param>
/// <param name="pOnly">The answer of TCallConditions; '' adds nothing.</param>
/// <remarks>The key is only_when, or condition_not_read with the reason.</remarks>
procedure AddCondition(pObj: TJSONObject; const pOnly: string);

type
  /// <summary>Reads the conditions of calls from the sources of one index.</summary>
  /// <remarks>Reads what stands around the call and the early Exits before it in the same routine. Not thread-safe.</remarks>
  TCallConditions = class
  strict private
    type
      { one routine: its tokens, and its early Exits with the chain of each }
      TBody = class
        First, Last: Integer;  // dl:ok public-field@f8f6 -- a private helper class of this unit
        Raw, Stripped: TArray<string>;  // dl:ok public-field@72d4 -- a private helper class of this unit
        Tokens: TArray<TShimToken>;  // dl:ok public-field@1a27 -- a private helper class of this unit
        Exits: TArray<TShimResult>;  // dl:ok public-field@8e18 -- a private helper class of this unit
        ExitChains: TArray<TArray<TShimResult>>;  // dl:ok public-field@8f9a -- a private helper class of this unit
        function InFinally(pLine: Integer): Boolean;
      end;
    var
      FIndex: TChartsIndex;
      FReader: TSourceReader;
      FBodies: TObjectDictionary<string, TBody>;
      FRaw: TDictionary<string, TArray<string>>;
    function BodyAt(const pPath: string; pLine: Integer): TBody;
    function WhyNotRead(const pPath: string): string;
    class procedure ReadExits(pBody: TBody); static;
  public
    /// <summary>Creates the reader.</summary>
    /// <param name="pIndex">The open index; must outlive this object.</param>
    constructor Create(pIndex: TChartsIndex);
    /// <summary>Frees the texts it holds.</summary>
    destructor Destroy; override;
    /// <summary>The conditions of a call.</summary>
    /// <param name="pPath">The file of the call, as the index has it.</param>
    /// <param name="pLine">Its line, from 1.</param>
    /// <param name="pName">The name of the called routine, without its class.</param>
    /// <returns>`only when FVerbose`, with `and N more, at Unit.pas:12` when there are several; '' for a call that always runs and a call outside
    /// a routine; CONDITION_NOT_READ and the reason for a file that is not as the index read it.</returns>
    function OnlyWhen(const pPath: string; pLine: Integer; const pName: string): string;
    /// <summary>The condition of a routine that is called at several places.</summary>
    /// <param name="pRefs">The refs.id of every call.</param>
    /// <param name="pName">The name of the called routine, without its class.</param>
    /// <param name="pAt">Receives the place of the first call, `Unit.pas:12`; empty without a condition.</param>
    /// <returns>The condition of the first call; empty as soon as one call has none.</returns>
    function OnlyOfCalls(const pRefs: TArray<Int64>; const pName: string; out pAt: string): string;
  end;

implementation

uses
  System.SysUtils, System.Math, System.RegularExpressions;

const
  COND_KEY = '%d:%d:%s';
  RE_NOT = '(?i)^not\b';
  RE_EXIT = '(?i)\bExit\b';
  FORM_EXCEPT = 'except';
  FORM_CASE = 'case';
  FORM_UNKNOWN = 'unknown';
  KW_WHEN = 'WHEN';
  WORDS_MAX = 90;
  SQL_BODY = 'SELECT s.impl_start_line AS a, s.impl_end_line AS b FROM symbols s JOIN files f ON f.id = s.file_id WHERE f.path = ''%s'' ' +
    'AND s.impl_start_line > 0 AND s.impl_start_line <= %d AND s.impl_end_line >= %1:d ORDER BY s.impl_start_line DESC LIMIT 1';
function CondKey(const pE: TShimResult): string;
begin
  Result:= Format(COND_KEY, [pE.StmtLine, pE.StmtCol, pE.Keyword]);
end;

{ every condition of pInner is one of pOuter }
function ChainWithin(const pInner, pOuter: TArray<TShimResult>): Boolean;
begin
  for var A in pInner do
  begin
    var Found:= False;
    for var B in pOuter do
      Found:= Found or (CondKey(A) = CondKey(B));
    if not Found then
      Exit(False);
  end;
  Result:= True;
end;

{ a name, a call, or one pair of brackets around it all: `not` in front of it negates the whole text }
function IsOneOperand(const pText: string): Boolean;
begin
  var Depth:= 0;
  var Quoted:= False;
  for var K:= 1 to Length(pText) do
  begin
    var C:= pText[K];
    if C = '''' then
      Quoted:= not Quoted
    else if Quoted then
      Continue
    else if CharInSet(C, ['(', '[']) then
      Inc(Depth)
    else if CharInSet(C, [')', ']']) then
    begin
      Dec(Depth);
      if (Depth = 0) and (pText[1] = '(') and (K < Length(pText)) then
        Exit(False);
    end
    else if (Depth = 0) and not CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_', '.', '&']) then
      Exit(False);
  end;
  Result:= (Depth = 0) and not Quoted;
end;

{ `not (C)`, without a double negation }
function Negated(const pCondition: string): string;
begin
  var T:= Trim(pCondition);
  if TRegEx.IsMatch(T, RE_NOT) then
  begin
    var Rest:= Trim(Copy(T, Length('not') + 1, MaxInt));
    if IsOneOperand(Rest) then
      Exit(if Rest.StartsWith('(') then Trim(Copy(Rest, 2, Length(Rest) - 2)) else Rest);
  end;
  Result:= if TRegEx.IsMatch(T, '^[\w.]+$') then 'not ' + T else 'not (' + T + ')';
end;

{ what must hold for the steps a condition governs; '' for a loop and for `nothing raised` }
function StepCondText(const pE: TShimResult): string;
begin
  var When:= pE.Keyword = KW_WHEN;
  if SameText(pE.Form, SHIM_LOOP) or (SameText(pE.Form, FORM_EXCEPT) and not When) then
    Exit('');
  if SameText(pE.Form, FORM_CASE) then
    Exit((if When then 'no label fits in ' else 'a label fits in ') + pE.Condition);
  Result:= if When then pE.Condition else Negated(pE.Condition);
end;

{ TCallConditions.TBody }

{ a line that runs after an Exit too }
function TCallConditions.TBody.InFinally(pLine: Integer): Boolean;
begin
  Result:= False;
  for var R in FinallyLines(Tokens) do
    Result:= Result or InRange(pLine, R[0], R[1]);
end;

{ TCallConditions }

constructor TCallConditions.Create(pIndex: TChartsIndex);
begin
  inherited Create;
  FIndex:= pIndex;
  FReader:= TSourceReader.Create(pIndex);
  FBodies:= TObjectDictionary<string, TBody>.Create([doOwnsValues]);
  FRaw:= TDictionary<string, TArray<string>>.Create;
end;

destructor TCallConditions.Destroy;
begin
  FRaw.Free;
  FBodies.Free;
  FReader.Free;
  inherited Destroy;
end;

class procedure TCallConditions.ReadExits(pBody: TBody);
begin
  for var L:= pBody.First to Min(pBody.Last, Length(pBody.Stripped)) do
  begin
    if not TRegEx.IsMatch(pBody.Stripped[L - 1], RE_EXIT) then  // dl:ok regex-created-in-loop@6a77 -- one pass per line of one routine
      Continue;
    var G:= GuardConditionFromLines(pBody.Raw, pBody.Stripped, L, pBody.First);
    if SameText(G.Form, FORM_UNKNOWN) or SameText(G.Form, FORM_EXCEPT) then
      Continue;
    pBody.Exits:= pBody.Exits + [G];
    pBody.ExitChains:= pBody.ExitChains + [ConditionChainFromLines(pBody.Raw, pBody.Stripped, G.StmtLine, G.StmtCol, pBody.First, pBody.Tokens)];
  end;
end;

{ the routine around a line; nil when there is none or its file is not as the index read it }
function TCallConditions.BodyAt(const pPath: string; pLine: Integer): TBody;
begin
  Result:= nil;
  if (pPath = '') or (pLine < 1) or not FReader.SourceFresh(pPath) then
    Exit;
  var First:= 0;
  var Last:= 0;
  var Rows:= FIndex.Query(Format(SQL_BODY, [TChartsIndex.SqlText(pPath), pLine]));
  try
    if Rows.Count > 0 then
    begin
      First:= Rows[0].I('a');
      Last:= Rows[0].I('b');
    end;
  finally
    Rows.Free;
  end;
  if First = 0 then
    Exit;
  var Key:= Format('%s|%d', [pPath.ToLower, First]);
  if FBodies.TryGetValue(Key, Result) then
    Exit;
  var Raw: TArray<string>;
  var ReadPath:= FReader.ReadPath(pPath);
  if not FRaw.TryGetValue(pPath, Raw) then
  begin
    Raw:= SplitLines(ReadLatin1(ReadPath));
    FRaw.Add(pPath, Raw);
  end;
  Result:= TBody.Create;
  FBodies.Add(Key, Result);
  Result.First:= First;
  Result.Last:= Last;
  Result.Raw:= Raw;
  Result.Stripped:= FReader.StrippedSourceLines(ReadPath);
  Result.Tokens:= ShimTokens(Result.Stripped, First, Last);
  ReadExits(Result);
end;

function MorePlaces(const pPlaces: TArray<string>): string;
const
  PLACES_MAX = 3;
begin
  Result:= Format('and %d more, at %s', [Length(pPlaces), string.Join(', ', Copy(pPlaces, 0, PLACES_MAX))]);
  if Length(pPlaces) > PLACES_MAX then
    Result:= Result + ', ...';
end;

function ConditionMark(const pOnly: string): string;
begin
  if pOnly = '' then
    Exit('');
  Result:= if pOnly.StartsWith(CONDITION_NOT_READ) then CONDITION_NOT_READ.ToUpper + pOnly.Substring(Length(CONDITION_NOT_READ)) else 'CONDITIONAL ' + pOnly;
end;

procedure AddCondition(pObj: TJSONObject; const pOnly: string);
begin
  if pOnly.StartsWith(CONDITION_NOT_READ) then
    pObj.AddPair('condition_not_read', pOnly.Substring(Length(CONDITION_NOT_READ)))
  else if pOnly <> '' then
    pObj.AddPair('only_when', pOnly);
end;

{ why the conditions in a file are not known; '' when it is as the index read it }
function TCallConditions.WhyNotRead(const pPath: string): string;
begin
  Result:= '';
  if (pPath = '') or FReader.SourceFresh(pPath) then
    Exit;
  Result:= CONDITION_NOT_READ + ExtractFileName(pPath) + (if FileExists(FReader.ReadPath(pPath)) then ' changed after it was indexed' else ' is not there any more');
end;

function TCallConditions.OnlyWhen(const pPath: string; pLine: Integer; const pName: string): string;
begin
  Result:= WhyNotRead(pPath);
  if Result <> '' then
    Exit;
  var Body:= BodyAt(pPath, pLine);
  if (Body = nil) or (pLine > Length(Body.Stripped)) then
    Exit;
  var M:= TRegEx.Match(Body.Stripped[pLine - 1], '(?i)\b' + TRegEx.Escape(pName) + '\b');
  var Chain:= ConditionChainFromLines(Body.Raw, Body.Stripped, pLine, if M.Success then M.Index - 1 else 0, Body.First, Body.Tokens);
  var Texts: TArray<string>:= [];
  var Places: TArray<string>:= [];
  for var E in Chain do
    if StepCondText(E) <> '' then
    begin
      Texts:= Texts + [StepCondText(E)];
      Places:= Places + [Format('%s:%d', [ExtractFileName(pPath), E.IfLine])];
    end;
  for var K:= High(Body.Exits) downto 0 do
    if not Body.InFinally(pLine) and (Max(Body.Exits[K].IfLine, Body.Exits[K].BlockEnd) < pLine) and ChainWithin(Body.ExitChains[K], Chain) then
    begin
      Texts:= Texts + [StepCondText(Body.Exits[K])];
      Places:= Places + [Format('%s:%d', [ExtractFileName(pPath), Body.Exits[K].IfLine])];
    end;
  if Length(Texts) = 0 then
    Exit;
  Result:= 'only when ' + TraceWord(Texts[0], WORDS_MAX);
  if Length(Texts) > 1 then
    Result:= Result + ', ' + MorePlaces(Copy(Places, 1, Length(Places) - 1));
end;

function TCallConditions.OnlyOfCalls(const pRefs: TArray<Int64>; const pName: string; out pAt: string): string;
begin
  Result:= '';
  pAt:= '';
  var Ids: TArray<string>:= [];
  for var Id in pRefs do
    Ids:= Ids + [IntToStr(Id)];
  if Ids = nil then
    Exit;
  var Rows:= FIndex.Query('SELECT f.path AS path, r.start_line AS line FROM refs r JOIN files f ON f.id = r.file_id WHERE r.id IN (' +
    string.Join(',', Ids) + ') ORDER BY r.start_line, r.start_col');
  try
    for var Row in Rows do
    begin
      var Only:= OnlyWhen(Row.S('path'), Row.I('line'), pName);
      if Only = '' then
        Exit('');
      if Result <> '' then
        Continue;
      Result:= Only;
      pAt:= Format('%s:%d', [ExtractFileName(Row.S('path')), Row.I('line')]);
    end;
  finally
    Rows.Free;
  end;
end;

end.
