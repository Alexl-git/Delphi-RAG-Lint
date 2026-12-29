unit DRagLint.V312.QuotedSlots;

{ drag-lint 2.12, lane SQL312: the values a text expression puts between quotes that the program itself writes:
    'NAME = ''' + X + ''''      'NAME = "' + X + '"'      Format('NAME = ''%s''', [X])      'NAME = ' + #39 + X + #39
  A value counts when the quote stands where SQL expects one: after a comparison, LIKE, BETWEEN .. AND, or in a list. }

interface

uses
  System.Generics.Collections,
  System.RegularExpressions,
  DRagLint.Core.NameRegEx,
  TreeSitter,
  DRagLint.V151.DFMA.Support;

type
  /// <summary>A value between two quotes of a text.</summary>
  TQuotedSlot = record
    /// <summary>The expression that gives the value.</summary>
    Node: TTSNode;
    /// <summary>The name in front of the comparison; '' when it is not written there.</summary>
    Column: string;
    /// <summary>What stands between the opening quote and the value, mostly a wildcard.</summary>
    Before: string;
    /// <summary>What stands between the value and the closing quote.</summary>
    After: string;
  end;

  /// <summary>Reads text expressions of one unit.</summary>
  /// <remarks>The nodes belong to the parse cache. Not thread-safe.</remarks>
  TQuotedSlots = class
  strict private
    type
      { a piece of literal text, or a computed part }
      TPart = record
        IsText: Boolean;
        Text: string;
        Node: TTSNode;
      end;
    var
      FUnit: TPasUnit;
      FConsts: TDictionary<string, TTSNode>; { a null node: declared twice, not followed }
      FParts: TList<TPart>;
      FWritten: string;
      FValueStart, FListStart, FListWord, FColumn: TRegEx;
    procedure CollectConsts(const pNode: TTSNode);
    procedure AddText(const pText: string);
    procedure AddValue(const pNode: TTSNode);
    procedure Expand(const pNode: TTSNode; pDepth: Integer);
    function ExpandFormat(const pCall: TTSNode; pDepth: Integer): Boolean;
    function SlotsOfParts: TArray<TQuotedSlot>;
  public
    /// <summary>Makes the reader.</summary>
    /// <param name="pUnit">The parsed unit.</param>
    constructor Create(const pUnit: TPasUnit);
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>The values between quotes in one expression.</summary>
    /// <param name="pNode">A text expression.</param>
    /// <returns>In text order; nil when there is none.</returns>
    function Find(const pNode: TTSNode): TArray<TQuotedSlot>;
    /// <summary>The text of the last Find; a question mark stands for each computed part.</summary>
    property Written: string read FWritten;
  end;

/// <summary>Is it a sum?</summary>
/// <param name="pNode">Any node.</param>
/// <returns>True for `A + B`.</returns>
function IsSum(const pNode: TTSNode): Boolean;

implementation

uses
  System.SysUtils,
  DRagLint.V154.SqlText,
  DRagLint.V210.Ast;

const
  APOSTROPHE = '''';
  QUOTATION = '"';
  COMPUTED = '?';
  MAX_DEPTH = 8;
  { what stands in front of the quote that opens a value }
  BEFORE_VALUE = '(?:=|<|>|\b(?:LIKE|STARTING|STARTING\s+WITH|CONTAINING|BETWEEN|AND))\s*N?$';
  BEFORE_LIST = '[(,]\s*N?$';
  LIST_WORD = '\b(?:VALUES|IN)\s*\(';
  COLUMN_NAME = '([A-Za-z_][\w$#]*)["\])\s]*(?:=|<>|<=|>=|<|>|\bNOT\s+LIKE|\bLIKE|\bSTARTING(?:\s+WITH)?|\bCONTAINING)\s*N?$';

function IsSum(const pNode: TTSNode): Boolean;
begin
  if pNode.IsNull or (pNode.NodeType <> V210_BINARY) then
    Exit(False);
  var Sign:= pNode.ChildByField('operator');
  Result:= not Sign.IsNull and (Sign.NodeType = 'kAdd');
end;

constructor TQuotedSlots.Create(const pUnit: TPasUnit);
begin
  inherited Create;
  FUnit:= pUnit;
  FConsts:= TDictionary<string, TTSNode>.Create;
  FParts:= TList<TPart>.Create;
  FValueStart:= TRegEx.Create(BEFORE_VALUE, [roIgnoreCase]);
  FListStart:= TRegEx.Create(BEFORE_LIST);
  FListWord:= TRegEx.Create(LIST_WORD, [roIgnoreCase]);
  FColumn:= TRegEx.Create(COLUMN_NAME, [roIgnoreCase]);
end;

destructor TQuotedSlots.Destroy;
begin
  FParts.Free;
  FConsts.Free;
  inherited;
end;

procedure TQuotedSlots.CollectConsts(const pNode: TTSNode);
begin
  if pNode.NodeType <> 'declConst' then
  begin
    for var I:= 0 to pNode.NamedChildCount - 1 do
      CollectConsts(pNode.NamedChild(I));
    Exit;
  end;
  var Value:= pNode.NamedChild(pNode.NamedChildCount - 1);
  if Value.IsNull or (Value.NodeType <> 'defaultValue') then
    Exit;
  Value:= Value.NamedChild(Value.NamedChildCount - 1);
  var Key:= LowerCase(FUnit.Text(pNode.NamedChild(0)));
  FConsts.AddOrSetValue(Key, if FConsts.ContainsKey(Key) then Default(TTSNode) else Value);
end;

procedure TQuotedSlots.AddText(const pText: string);
begin
  var Part:= Default(TPart);
  Part.IsText:= True;
  Part.Text:= pText;
  FParts.Add(Part);
end;

procedure TQuotedSlots.AddValue(const pNode: TTSNode);
begin
  var Part:= Default(TPart);
  Part.Node:= pNode;
  FParts.Add(Part);
end;

{ Format('.. %s ..', [A, B]): the text with its values put in. False when the format is no literal or the list is not written there. }
function TQuotedSlots.ExpandFormat(const pCall: TTSNode; pDepth: Integer): Boolean;
begin
  Result:= False;
  var Arguments:= V210Args(pCall);
  if (Length(Arguments) < 2) or not SameText(FUnit.Text(V210Leaf(pCall)), 'Format') or (Arguments[1].NodeType <> 'exprBrackets') then
    Exit;
  var Outer:= FParts;
  FParts:= TList<TPart>.Create;
  var Pattern:= '';
  try
    Expand(Arguments[0], pDepth + 1);
    for var Part in FParts do
      if Part.IsText then
        Pattern:= Pattern + Part.Text  // dl:ok concat-in-loop@79db -- SQL312: a short text of one statement, a few passes
      else
        Exit;
  finally
    FParts.Free;
    FParts:= Outer;
  end;
  var Values:= V210Children(Arguments[1]);
  var Next:= 0;
  var Start:= 1;
  for var Match in TRegEx.Matches(Pattern, '%(?:%|(?:(\d+):)?-?[\d*]*(?:\.[\d*]+)?([a-zA-Z]))') do
  begin
    AddText(Copy(Pattern, Start, Match.Index - Start));
    Start:= Match.Index + Match.Length;
    if Match.Value = '%%' then
    begin
      AddText('%');
      Continue;
    end;
    if (Match.Groups.Count > 1) and Match.Groups[1].Success and (Match.Groups[1].Length > 0) then
      Next:= StrToInt(Match.Groups[1].Value);
    { a number is printed as digits }
    if SameText(Match.Groups[2].Value, 's') and (Next <= High(Values)) then
      Expand(Values[Next], pDepth + 1)
    else
      AddText('0');
    Inc(Next);
  end;
  AddText(Copy(Pattern, Start, MaxInt));
  Result:= True;
end;

procedure TQuotedSlots.Expand(const pNode: TTSNode; pDepth: Integer);  // dl:ok too-many-exit-points@9224 -- SQL312: guard clauses, one per form of the expression
begin
  var Node:= V210Unwrap(pNode);
  if Node.IsNull then
    Exit;
  if IsSum(Node) then
  begin
    Expand(Node.ChildByField(V210_F_LHS), pDepth);
    Expand(Node.ChildByField(V210_F_RHS), pDepth);
    Exit;
  end;
  var Literal: string;
  if (Node.NodeType.StartsWith('literalString') or Node.NodeType.StartsWith('literalChar')) and LiteralText(FUnit.Text(Node), Literal) then
  begin
    AddText(Literal);
    Exit;
  end;
  if Node.NodeType = V210_IDENT then
  begin
    var Name:= LowerCase(FUnit.Text(Node));
    var Value: TTSNode;
    if Name = 'slinebreak' then
    begin
      AddText(' ');
      Exit;
    end;
    if (pDepth < MAX_DEPTH) and FConsts.TryGetValue(Name, Value) and not Value.IsNull then
    begin
      Expand(Value, pDepth + 1);
      Exit;
    end;
  end;
  if Node.NodeType = V210_CALL then
  begin
    if (pDepth < MAX_DEPTH) and ExpandFormat(Node, pDepth) then
      Exit;
    if TRegEx.IsMatch(FUnit.Text(Node), '^Chr\s*\(\s*(?:39|\$27)\s*\)$', [roIgnoreCase]) then
    begin
      AddText(APOSTROPHE);
      Exit;
    end;
  end;
  AddValue(Node);
end;

{ Walks over the text and keeps the quote that is open. A value that is not closed again is none. }
function TQuotedSlots.SlotsOfParts: TArray<TQuotedSlot>;
begin
  Result:= nil;
  var Before:= '';          { the text up to here, without what stands in quotes }
  var Open:= #0;
  var Counts:= False;       { the open quote starts a value }
  var Waiting: TArray<TQuotedSlot>:= nil;
  var Inside:= '';
  for var Part in FParts do
  begin
    if not Part.IsText then
    begin
      if Open = #0 then
      begin
        Before:= Before + COMPUTED;  // dl:ok concat-in-loop@e4d7 -- SQL312: a short text of one statement, a few passes
        Continue;
      end;
      if not Counts then
        Continue;
      var Slot:= Default(TQuotedSlot);
      Slot.Node:= Part.Node;
      var Name:= FColumn.Match(Before);
      if Name.Success then
        Slot.Column:= Name.Groups[1].Value;
      Slot.Before:= Inside;
      Inside:= '';
      Waiting:= Waiting + [Slot];
      Continue;
    end;
    for var C in Part.Text do
      if Open = #0 then
      begin
        if (C = APOSTROPHE) or (C = QUOTATION) then
        begin
          Open:= C;
          Inside:= '';
          Counts:= FValueStart.IsMatch(Before) or (FListStart.IsMatch(Before) and ((C = APOSTROPHE) or FListWord.IsMatch(Before)));
        end
        else
          Before:= Before + C;  // dl:ok concat-in-loop@0a20 -- SQL312: a short text of one statement, a few passes
      end
      else if C = Open then
      begin
        if Waiting <> nil then
          Waiting[High(Waiting)].After:= Inside;
        Result:= Result + Waiting;
        Waiting:= nil;
        Open:= #0;
        Before:= Before + ' ';  // dl:ok concat-in-loop@8c0e -- SQL312: a short text of one statement, a few passes
      end
      else
        Inside:= Inside + C;  // dl:ok concat-in-loop@e082 -- SQL312: a short text of one statement, a few passes
  end;
end;

function TQuotedSlots.Find(const pNode: TTSNode): TArray<TQuotedSlot>;
begin
  if FConsts.Count = 0 then
  begin
    var Root:= pNode;
    while not Root.Parent.IsNull do
      Root:= Root.Parent;
    CollectConsts(Root);
    FConsts.AddOrSetValue('', Default(TTSNode)); { read once }
  end;
  FParts.Clear;
  Expand(pNode, 0);
  var Pieces: TArray<string>:= nil;
  for var Part in FParts do
    Pieces:= Pieces + [if Part.IsText then Part.Text else COMPUTED];
  FWritten:= string.Join('', Pieces);
  Result:= SlotsOfParts;
end;

end.