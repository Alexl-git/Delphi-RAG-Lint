unit DRagLint.V210.DuplicateKey;

{ The same constant key added twice to one dictionary in one run of statements: Add raises on the second, AddOrSetValue
  silently drops the first value. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a constant key added to the same dictionary twice.</summary>
  RULE_DUPLICATE_DICT_KEY = 'duplicate-dictionary-key';

/// <summary>Finds a second Add or AddOrSetValue of a constant key in the same statement list.</summary>
/// <param name="AUnit">The parsed unit; an index proves more constants, it is not required.</param>
/// <returns>One finding per repeated key, on the later call. Silent unless the receiver is a proven dictionary and the key
/// a literal, a constant, an enum value or a class name. Any other use of the dictionary in between starts anew, and so
/// does any other statement when the dictionary is not a local or a parameter.</returns>
function CheckDuplicateKey(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  ;

const
  ADD_NAME = 'add';
  SET_NAME = 'addorsetvalue';
  PAIR_ARGS = 2;
  DICT_TYPES: array[0..3] of string = ('tdictionary', 'tobjectdictionary', 'idictionary', 'tordereddictionary');
  MSG_RAISES = 'Key %s was already added to %s on line %d: Add raises an exception here';
  MSG_LOST = 'Key %s was already set in %s on line %d: that value is overwritten unread';

type
  TAddCall = record
    Receiver: TTSNode;
    Name    : string;
    KeyNode : TTSNode;
  end;

  TKeyLines = TDictionary<string, Integer>;

  { The keys seen so far in one statement list, per receiver. }
  TListScan = class
  strict private
    FUnit: TBugShapeUnit;
    FSeen: TObjectDictionary<string, TKeyLines>;
    FLocal: TDictionary<string, Boolean>;
    FFindings: TArray<TLintFinding>;
    function KeyText(const ANode: TTSNode): string;
    procedure AddKey(const AStatement: TTSNode; const ACall: TAddCall);
    procedure Forget(const AStatement: TTSNode);
  public
    constructor Create(AUnit: TBugShapeUnit);
    destructor Destroy; override;
    function Run(const AList: TTSNode): TArray<TLintFinding>;
  end;

{ `D.Add(K, V);` or `D.AddOrSetValue(K, V);` as a whole statement. }
function ReadAdd(AUnit: TBugShapeUnit; const AStatement: TTSNode; out ACall: TAddCall): Boolean;
begin
  ACall:= Default(TAddCall);
  if (AStatement.NodeType <> 'statement') or (AStatement.NamedChildCount <> 1) then Exit(False);
  var LCall: TTSNode:= AStatement.NamedChild(0);
  if (LCall.NodeType <> 'exprCall') or (TBugShapeUnit.ArgCount(LCall) <> PAIR_ARGS) then Exit(False);
  var LEntity: TTSNode:= LCall.ChildByField('entity');
  if LEntity.NodeType <> 'exprDot' then Exit(False);
  ACall.Name:= AUnit.Key(LEntity.ChildByField('rhs'));
  ACall.Receiver:= LEntity.ChildByField('lhs');
  ACall.KeyNode:= TBugShapeUnit.Strip(TBugShapeUnit.Arg(LCall, 0));
  Result:= MatchStr(ACall.Name, [ADD_NAME, SET_NAME]);
end;

constructor TListScan.Create(AUnit: TBugShapeUnit);
begin
  inherited Create;
  FUnit:= AUnit;
  FSeen:= TObjectDictionary<string, TKeyLines>.Create([doOwnsValues]);
  FLocal:= TDictionary<string, Boolean>.Create;
end;

destructor TListScan.Destroy;
begin
  FLocal.Free;
  FSeen.Free;
  inherited Destroy;
end;

{ '' when the key is not proven to be constant. }
function TListScan.KeyText(const ANode: TTSNode): string;
begin
  if ANode.NodeType = 'literalString' then Exit(FUnit.Text(ANode));
  if MatchStr(ANode.NodeType, ['literalNumber', 'kTrue', 'kFalse']) or FUnit.IsConstantName(ANode) then Exit(FUnit.Key(ANode));
  Result:= '';
end;

procedure TListScan.AddKey(const AStatement: TTSNode; const ACall: TAddCall);
var
  LKeys: TKeyLines;
  LLine: Integer;
begin
  var LReceiver: string:= FUnit.Key(ACall.Receiver);
  if not FSeen.TryGetValue(LReceiver, LKeys) then
  begin
    if not MatchText(FUnit.TypeOf(ACall.Receiver), DICT_TYPES) then Exit;
    LKeys:= TKeyLines.Create;
    FSeen.Add(LReceiver, LKeys);
    FLocal.AddOrSetValue(LReceiver, FUnit.IsLocalName(ACall.Receiver));
  end;
  var LKey: string:= KeyText(ACall.KeyNode);
  if LKey = '' then Exit;
  if LKeys.TryGetValue(LKey, LLine) then
    FFindings:= FFindings + [FUnit.Finding(RULE_DUPLICATE_DICT_KEY, AStatement,
      Format(if ACall.Name = ADD_NAME then MSG_RAISES else MSG_LOST, [FUnit.Text(ACall.KeyNode), FUnit.Text(ACall.Receiver), LLine]))];
  LKeys.AddOrSetValue(LKey, TBugShapeUnit.LineOf(AStatement));
end;

{ A statement that is no Add: every dictionary it names, and every one that is not a local, may have changed. }
procedure TListScan.Forget(const AStatement: TTSNode);
begin
  if FSeen.Count = 0 then Exit;
  var LText: string:= FUnit.Key(AStatement);
  for var LReceiver: string in FSeen.Keys.ToArray do
    if (not FLocal[LReceiver]) or LText.Contains(LReceiver) then FSeen.Remove(LReceiver);
end;

function TListScan.Run(const AList: TTSNode): TArray<TLintFinding>;
var
  LCall: TAddCall;
begin
  for var I: Integer:= 0 to AList.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= AList.NamedChild(I);
    if LChild.NodeType = 'comment' then Continue;
    if ReadAdd(FUnit, LChild, LCall) then AddKey(LChild, LCall) else Forget(LChild);
  end;
  Result:= FFindings;
end;

function CheckDuplicateKey(AUnit: TBugShapeUnit): TArray<TLintFinding>;
var
  LCall: TAddCall;
begin
  Result:= nil;
  var LDone: TDictionary<Cardinal, Boolean>:= TDictionary<Cardinal, Boolean>.Create;
  try
    for var LStatement: TTSNode in AUnit.Nodes('statement') do
    begin
      if not ReadAdd(AUnit, LStatement, LCall) then Continue;
      var LList: TTSNode:= LStatement.Parent;
      if not LDone.TryAdd(LList.StartByte, True) then Continue;
      var LScan: TListScan:= TListScan.Create(AUnit);
      try
        Result:= Result + LScan.Run(LList);
      finally
        LScan.Free;
      end;
    end;
  finally
    LDone.Free;
  end;
end;

end.
