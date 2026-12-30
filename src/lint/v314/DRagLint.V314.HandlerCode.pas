unit DRagLint.V314.HandlerCode;

{ drag-lint 2.14, repository rule repo-handler-drift: does a handler written by hand do what the stored code does? The repository keeps one code
  for each field, a form often one handler for all of them, with its variables in front and the conditions put together. So the texts differ and
  only the assignments are compared. }

interface

uses
  DRagLint.FieldRepo.DfmRead
  ;

/// <summary>The assignments of the stored code that a handler does not have.</summary>
/// <param name="AStored">The stored code as it would stand in the unit.</param>
/// <param name="AUnit">The text of the unit.</param>
/// <param name="AMethod">Class and method, TForm1.qryOrdersCalcFields.</param>
/// <param name="ADataset">The dataset of the handler: its fields count by their column, whether a component, FieldByName or an accessor names
/// them.</param>
/// <returns>What is assigned, a column or a name in upper case, each once; nil when the handler has every assignment, or is not found.</returns>
/// <remarks>An assignment to the same field elsewhere in the unit counts as well: the handler calls that routine. A condition that is missing or
/// other is not seen.</remarks>
function MissingAssignments(const AStored, AUnit, AMethod: string; const ADataset: TDfmrDataset): TArray<string>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , System.RegularExpressions
  , DRagLint.Core.NameRegEx
  ;

const
  { comments and directives, strings, names, numbers, one sign }
  TOKENS = '//[^\r\n]*|\{[^}]*\}|\(\*.*?\*\)|''(?:[^''\r\n]|'''')*''|[A-Za-z_]\w*|\$?\d\w*|:=|[^\s]';
  ACCESSOR = '^(value|as[a-z]\w*)$';
  METHOD_HEAD = '^[ \t]*(?:class\s+)?(?:procedure|function|constructor|destructor)\s+%s\b';
  NEXT_METHOD = '^[ \t]*(?:class\s+)?(?:procedure|function|constructor|destructor)\s+\w+\.|^(?:initialization|finalization|end\.)';
  FIELD_BY_NAME = 'fieldbyname';
  FIELD_BY_NAME_TOKENS = 4; { FieldByName ( 'X' ) }
  FIELD_BY_NAME_CLOSE = 3;
  ASSIGN = ':=';
  PAST_THE_VALUE: array[0..3] of string = ('else', 'end', 'until', 'except');

type
  TAssignment = record
    { a column stands as <COLUMN> }
    Target: string;
    Text: string;
  end;

  { The assignments of a piece of code. }
  TAssignmentReader = record
  strict private
    FColumns: TDictionary<string, string>;
    FDataset: string;
    FTokens: TArray<string>;
    function Peek(AAt: Integer): string;
    { a field and its accessor as one word }
    function FieldAt(AAt: Integer; out ANext: Integer): string;
    procedure JoinFields;
  public
    procedure Prepare(const ADataset: TDfmrDataset; AColumns: TDictionary<string, string>);
    function Read(const AText: string): TArray<TAssignment>;
  end;

procedure TAssignmentReader.Prepare(const ADataset: TDfmrDataset; AColumns: TDictionary<string, string>);
begin
  FColumns:= AColumns;
  FDataset:= ADataset.Name.ToLower;
  for var LField: TDfmrField in ADataset.Fields do AColumns.AddOrSetValue(LField.CompName.ToLower, LField.FieldName.ToUpper);
end;

function TAssignmentReader.Peek(AAt: Integer): string;
begin
  Result:= if (AAt >= 0) and (AAt < Length(FTokens)) then FTokens[AAt] else '';
end;

function TAssignmentReader.FieldAt(AAt: Integer; out ANext: Integer): string;
begin
  Result:= '';
  ANext:= AAt;
  if Peek(AAt - 1) = '.' then Exit;
  var LColumn: string;
  if FColumns.TryGetValue(FTokens[AAt], LColumn) then ANext:= AAt + 1
  else
  begin
    { DataSet.FieldByName('X'), qryOrders.FieldByName('X'), FieldByName('X') }
    var LAt: Integer:= AAt;
    if MatchStr(FTokens[AAt], ['dataset', FDataset]) and (Peek(AAt + 1) = '.') then Inc(LAt, 2);
    if (Peek(LAt) <> FIELD_BY_NAME) or (Peek(LAt + 1) <> '(') or (Peek(LAt + FIELD_BY_NAME_CLOSE) <> ')') then Exit;
    LColumn:= AnsiDequotedStr(Peek(LAt + 2), '''').ToUpper;
    ANext:= LAt + FIELD_BY_NAME_TOKENS;
  end;
  Result:= '<' + LColumn + '>';
  if (Peek(ANext) = '.') and TRegEx.IsMatch(Peek(ANext + 1), ACCESSOR) then Inc(ANext, 2);
end;

procedure TAssignmentReader.JoinFields;
begin
  var LOut: TArray<string>;
  SetLength(LOut, Length(FTokens));
  var LCount: Integer:= 0;
  var LAt: Integer:= 0;
  while LAt < Length(FTokens) do
  begin
    var LNext: Integer;
    var LField: string:= FieldAt(LAt, LNext);
    if LField = '' then
    begin
      LField:= FTokens[LAt];
      LNext:= LAt + 1;
    end;
    LOut[LCount]:= LField;
    Inc(LCount);
    LAt:= LNext;
  end;
  FTokens:= Copy(LOut, 0, LCount);
end;

function TAssignmentReader.Read(const AText: string): TArray<TAssignment>;
begin
  Result:= nil;
  var LWords: TList<string>:= TList<string>.Create;
  try
    for var LMatch: TMatch in TRegEx.Matches(AText, TOKENS, [roSingleLine]) do
    begin
      var LWord: string:= LMatch.Value;
      if LWord.StartsWith('{') or LWord.StartsWith('//') or LWord.StartsWith('(*') then Continue;
      LWords.Add(if LWord.StartsWith('''') then LWord else LWord.ToLower);
    end;
    FTokens:= LWords.ToArray;
  finally
    LWords.Free;
  end;
  JoinFields;
  for var I: Integer:= 1 to High(FTokens) do
  begin
    { an inline variable is no result }
    if (FTokens[I] <> ASSIGN) or (Peek(I - 2) = 'var') then Continue;
    var LItem: TAssignment;
    LItem.Target:= FTokens[I - 1];
    LItem.Text:= FTokens[I - 1];
    var LDepth: Integer:= 0;
    for var J: Integer:= I to High(FTokens) do
    begin
      if MatchStr(FTokens[J], ['(', '[']) then Inc(LDepth);
      if MatchStr(FTokens[J], [')', ']']) then Dec(LDepth);
      if (LDepth <= 0) and ((FTokens[J] = ';') or MatchStr(FTokens[J], PAST_THE_VALUE)) then Break;
      LItem.Text:= LItem.Text + ' ' + FTokens[J];
    end;
    Result:= Result + [LItem];
  end;
end;

{ Splits the unit into the method and the rest. }
function CutMethod(const AUnit, AMethod: string; out ABody, ARest: string): Boolean;
begin
  ABody:= '';
  ARest:= '';
  var LHead: TMatch:= TRegEx.Match(AUnit, Format(METHOD_HEAD, [TRegEx.Escape(AMethod)]), [roIgnoreCase, roMultiLine]);
  Result:= LHead.Success;
  if not Result then Exit;
  var LFrom: Integer:= LHead.Index + LHead.Length;
  var LEnd: Integer:= Length(AUnit) + 1;
  var LNext: TMatch:= TRegEx.Create(NEXT_METHOD, [roIgnoreCase, roMultiLine]).Match(AUnit, LFrom);
  if LNext.Success then LEnd:= LNext.Index;
  ABody:= Copy(AUnit, LFrom, LEnd - LFrom);
  ARest:= Copy(AUnit, 1, LHead.Index - 1) + Copy(AUnit, LEnd);
end;

function MissingAssignments(const AStored, AUnit, AMethod: string; const ADataset: TDfmrDataset): TArray<string>;
begin
  Result:= nil;
  var LBody: string;
  var LRest: string;
  if not CutMethod(AUnit, AMethod, LBody, LRest) then Exit;
  var LColumns: TDictionary<string, string>:= TDictionary<string, string>.Create;
  var LHas: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    var LReader: TAssignmentReader:= Default(TAssignmentReader);
    LReader.Prepare(ADataset, LColumns);
    for var LItem: TAssignment in LReader.Read(LBody) do LHas.AddOrSetValue(LItem.Text, True);
    var LIsRestRead: Boolean:= False;
    for var LItem: TAssignment in LReader.Read(AStored) do
    begin
      if LHas.ContainsKey(LItem.Text) then Continue;
      if not LIsRestRead then
      begin
        LIsRestRead:= True;
        for var LOther: TAssignment in LReader.Read(LRest) do
        begin
          if LOther.Target.StartsWith('<') then LHas.AddOrSetValue(LOther.Target, True);
        end;
      end;
      var LShown: string:= LItem.Target.Trim(['<', '>']).ToUpper;
      if not (LHas.ContainsKey(LItem.Target) or MatchStr(LShown, Result)) then Result:= Result + [LShown];
    end;
  finally
    LHas.Free;
    LColumns.Free;
  end;
end;

end.