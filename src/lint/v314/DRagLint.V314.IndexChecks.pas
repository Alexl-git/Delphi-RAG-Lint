unit DRagLint.V314.IndexChecks;

{ index-check-admits-count: `if (I < 0) or (I > L.Count) then raise ..; X:= L[I]`. The last entry is Count - 1, so the check lets
  I = Count through and the access behind it fails. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  /// <summary>Rule id: an index check that lets the count itself through.</summary>
  RULE_INDEX_CHECK = 'index-check-admits-count';

/// <summary>Reports comparisons of an index with Count or Length that admit the count, before an access with that index.</summary>
/// <param name="AUnit">The unit being linted.</param>
/// <param name="AOut">Receives the findings, one per comparison.</param>
/// <remarks>Silent for text, whose first character is 1, for a check that starts at 1, when another comparison of the same index with
/// the same count stands before the access, when an array that got the length count minus index is tested for being empty, and when index or
/// container change in between.</remarks>
procedure ScanIndexChecks(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);

implementation

uses
  DRagLint.Analysis.Cfg,
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , DRagLint.Core.NameRegEx  // TRegEx knows the letters of every alphabet
  , TreeSitter
  , DRagLint.V311.CallFacts
  , DRagLint.V314.GapText
  ;

const
  K_LT = 'kLt';
  K_GT = 'kGt';
  K_LTE = 'kLte';
  K_GTE = 'kGte';
  K_AND = 'kAnd';
  K_OR = 'kOr';
  IF_PLAIN = 'if';
  IF_ELSE = 'ifElse';
  WHILE_LOOP = 'while';
  P_COUNT = 'count';
  F_LENGTH = 'length';
  OWN_COUNTS: array[0..2] of string = (P_COUNT, 'fcount', 'getcount');
  { a routine that adds takes the count as a valid place }
  ADDING = '\b(?:insert|add|append|grow|expand|setlength|setcapacity|move)\w*\b|\binc\s*\(';
  LEAVES = '\b(?:exit|raise|continue|break|abort)\b|\w*error\w*\b';
  FROM_ONE = '\s*(?:<\s*1\b|<=\s*0\b|=\s*0\b|>\s*0\b|>=\s*1\b|<>\s*0\b)';
  { a dynamic array that is not empty }
  REST_NOT_EMPTY = '^length\s*\(\s*(\w+)\s*\)\s*(?:>\s*0|<>\s*0|>=\s*1)$';
  FROM_ZERO = '\s*(?:<\s*0\b|>=\s*0\b|<=\s*-\s*1\b|>\s*-\s*1\b)';
  MSG = 'The check lets %s = %s through, and %s in line %d fails for it: the last index is %1:s - 1. Write %4:s';

type
  { One comparison of an index with a count. }
  TCheck = record
    Node     : TTSNode;
    Index    : string;   { lower case }
    IndexNode: TTSNode;
    Bound    : TTSNode;
    Container: string;   { lower case; '' when only the class says what is counted }
    Rejects  : Boolean;  { True for `I > Count`, False for `I <= Count` }
  end;

  TIndexScan = class
  strict private
    FText: TGapText;
    FUnit: TV210Unit;
    FOut : TList<TLintFinding>;
    function ReadBound(var ACheck: TCheck): Boolean;
    function ReadCheck(const ANode: TTSNode; out ACheck: TCheck): Boolean;
    function Region(const ACheck: TCheck; out AFrom, AEnd: Cardinal): Boolean;
    function IsAccess(const ACheck: TCheck; const ANode: TTSNode): Boolean;
    function IsChanged(const ACheck: TCheck; const AAccess: TTSNode): Boolean;
    function IsTestedAgain(const ACheck: TCheck; const AAccess: TTSNode): Boolean;
    function IsRestTested(const ACheck: TCheck; const ATest, AAccess: TTSNode): Boolean;
    procedure Judge(const ACheck: TCheck);
  public
    constructor Create(const AText: TGapText; const AOut: TList<TLintFinding>);
    procedure Run;
  end;

function OperatorOf(const ANode: TTSNode): string;
begin
  var LOperator: TTSNode:= ANode.ChildByField(GAP_F_OPERATOR);
  Result:= if LOperator.IsNull then '' else LOperator.NodeType;
end;

constructor TIndexScan.Create(const AText: TGapText; const AOut: TList<TLintFinding>);
begin
  inherited Create;
  FText:= AText;
  FUnit:= AText.Source;
  FOut:= AOut;
end;

{ What the bound counts. }
function TIndexScan.ReadBound(var ACheck: TCheck): Boolean;
begin
  Result:= False;
  if ACheck.Bound.IsNull then Exit;
  var LName: string:= FUnit.Low(V210Leaf(ACheck.Bound));
  if (ACheck.Bound.NodeType = V210_CALL) and (LName = F_LENGTH) and (Length(V210Args(ACheck.Bound)) = 1) then
  begin
    var LOf: TTSNode:= V210Unwrap(V210Args(ACheck.Bound)[0]);
    ACheck.Container:= FUnit.Low(LOf);
    var LType: string:= FText.TypeOf(LOf);
    Exit(LType.StartsWith('arrayof') or LType.StartsWith('tarray') or LType.EndsWith('array') or (LType = 'tbytes'));
  end;
  if (ACheck.Bound.NodeType = V210_DOT) and (LName = P_COUNT) then
  begin
    ACheck.Container:= FUnit.Low(ACheck.Bound.ChildByField(V210_F_LHS));
    if ACheck.Container = 'self' then ACheck.Container:= '';
    Exit(not MatchStr(FText.TypeOf(ACheck.Bound.ChildByField(V210_F_LHS)), ['variant', 'olevariant']));
  end;
  Result:= (ACheck.Bound.NodeType = V210_IDENT) and MatchStr(LName, OWN_COUNTS);
end;

function TIndexScan.ReadCheck(const ANode: TTSNode; out ACheck: TCheck): Boolean;
begin
  Result:= False;
  ACheck:= Default(TCheck);
  var LOperator: string:= OperatorOf(ANode);
  if not MatchStr(LOperator, [K_LT, K_GT, K_LTE, K_GTE]) then Exit;
  ACheck.Node:= ANode;
  var LLeft: TTSNode:= V210Unwrap(ANode.ChildByField(V210_F_LHS));
  var LRight: TTSNode:= V210Unwrap(ANode.ChildByField(V210_F_RHS));
  var LIndexLeft: Boolean:= MatchStr(LOperator, [K_GT, K_LTE]);
  ACheck.Rejects:= MatchStr(LOperator, [K_GT, K_LT]);
  ACheck.IndexNode:= if LIndexLeft then LLeft else LRight;
  ACheck.Bound:= if LIndexLeft then LRight else LLeft;
  ACheck.Index:= FUnit.Name(ACheck.IndexNode);
  Result:= (ACheck.Index <> '') and ReadBound(ACheck);
end;

{ The part of the source that runs only when the check has let the index through. }
function TIndexScan.Region(const ACheck: TCheck; out AFrom, AEnd: Cardinal): Boolean;
begin
  Result:= False;
  AFrom:= ACheck.Node.EndByte;
  var LTop: TTSNode:= ACheck.Node;
  var LChain: string:= if ACheck.Rejects then K_OR else K_AND;
  while (not LTop.Parent.IsNull) and ((LTop.Parent.NodeType = 'exprParens') or
    ((LTop.Parent.NodeType = V210_BINARY) and (OperatorOf(LTop.Parent) = LChain))) do LTop:= LTop.Parent;
  AEnd:= LTop.EndByte;
  { a check that starts at 1 counts from 1 }
  if GapNamed(FText.Slice(LTop.StartByte, LTop.EndByte), '', ACheck.Index, FROM_ONE) then Exit;
  if (ACheck.Container = '') and not GapNamed(FText.Slice(LTop.StartByte, LTop.EndByte), '', ACheck.Index, FROM_ZERO) then Exit;
  Result:= True;
  var LStatement: TTSNode:= LTop.Parent;
  if LStatement.IsNull or not MatchStr(LStatement.NodeType, [IF_PLAIN, IF_ELSE, WHILE_LOOP]) then Exit;
  var LElse: TTSNode:= OwnElse(LStatement);
  if not ACheck.Rejects then AEnd:= if LElse.IsNull then LStatement.EndByte else LElse.StartByte
  else if LStatement.NodeType = WHILE_LOOP then Exit
  else if not LElse.IsNull then
  begin
    AFrom:= LElse.StartByte;
    AEnd:= LElse.EndByte;
  end
  else if TRegEx.IsMatch(FText.Slice(LTop.EndByte, LStatement.EndByte), LEAVES) then
  begin
    AFrom:= LStatement.EndByte;
    AEnd:= LStatement.Parent.EndByte;
  end;
end;

{ True for Container[Index], Container.Items[Index]; without a container for any array or list named in one word. }
function TIndexScan.IsAccess(const ACheck: TCheck; const ANode: TTSNode): Boolean;
begin
  var LArgs: TArray<TTSNode>:= V210Args(ANode);
  if (Length(LArgs) <> 1) or (FUnit.Name(LArgs[0]) <> ACheck.Index) then Exit(False);
  var LEntity: TTSNode:= V210Unwrap(ANode.ChildByField(V210_F_ENTITY));
  var LText: string:= FUnit.Low(LEntity);
  if ACheck.Container <> '' then
    Exit((LText = ACheck.Container) or (LText.StartsWith(ACheck.Container + '.') and not LText.Substring(ACheck.Container.Length + 1).Contains('.')));
  if LEntity.NodeType <> V210_IDENT then Exit(False);
  var LType: string:= FText.TypeOf(LEntity);
  Result:= (LType <> '') and not GapIsText(LType) and not LType.StartsWith('array[1..');
end;

{ True when ATest guards the access with the rest behind the index: `SetLength(Data, Length(P) - I); if Length(Data) > 0 then .. P[I]`.
  The rest is empty for the index that the check lets through. }
function TIndexScan.IsRestTested(const ACheck: TCheck; const ATest, AAccess: TTSNode): Boolean;
begin
  Result:= False;
  var LIf: TTSNode:= ATest.Parent;
  if not MatchStr(LIf.NodeType, [IF_PLAIN, IF_ELSE]) or (AAccess.EndByte > LIf.EndByte) then Exit;
  var LElse: TTSNode:= OwnElse(LIf);
  if not LElse.IsNull and (AAccess.StartByte >= LElse.StartByte) then Exit;
  var LTest: TMatch:= TRegEx.Match(FUnit.Low(ATest), REST_NOT_EMPTY);
  if not LTest.Success then Exit;
  var LBetween: string:= TRegEx.Replace(FText.Slice(ACheck.Node.EndByte, ATest.StartByte), '\s+', '');
  var LRest: string:= TRegEx.Replace(FUnit.Low(ACheck.Bound), '\s+', '') + '-' + ACheck.Index;
  var LSet: Integer:= LBetween.LastIndexOf('setlength(' + LTest.Groups[1].Value + ',');
  Result:= (LSet >= 0) and LBetween.Substring(LSet).StartsWith(Format('setlength(%s,%s)', [LTest.Groups[1].Value, LRest]));
end;

{ True when the index is compared with the same count once more before the access: `if I = L.Count then ..`. }
function TIndexScan.IsTestedAgain(const ACheck: TCheck; const AAccess: TTSNode): Boolean;
begin
  Result:= False;
  var LCount: string:= FUnit.Low(ACheck.Bound);
  for var LOther: TTSNode in NodesOf(V210Routine(ACheck.Node), V210_BINARY) do
  begin
    if (LOther.StartByte >= AAccess.StartByte) or V210Same(LOther, ACheck.Node) or (LOther.EndByte > AAccess.StartByte) then Continue;
    if not MatchStr(OperatorOf(LOther), ['kEq', 'kNeq', K_LT, K_GT, K_LTE, K_GTE]) then Continue;
    var LText: string:= FUnit.Low(LOther);
    if GapNamed(LText, '', ACheck.Index, '') and (LText.Contains(LCount) or LText.Contains('high(')) then Exit(True);
    if IsRestTested(ACheck, LOther, AAccess) then Exit(True);
  end;
end;

{ True when the index or the list gets another value between the check and the access. }
function TIndexScan.IsChanged(const ACheck: TCheck; const AAccess: TTSNode): Boolean;
begin
  var LBetween: string:= FText.Slice(ACheck.Node.EndByte, AAccess.StartByte);
  Result:= GapNamed(LBetween, '', ACheck.Index, '\s*:=') or GapNamed(LBetween, '\b(?:inc|dec)\s*\(\s*', ACheck.Index, '');
  if Result or (ACheck.Container = '') then Exit;
  Result:= GapNamed(LBetween, '', ACheck.Container, '\s*(?::=|\.\s*(?:add|insert|append))') or
    GapNamed(LBetween, '\bsetlength\s*\(\s*', ACheck.Container, '');
end;

procedure TIndexScan.Judge(const ACheck: TCheck);
begin
  var LFrom, LEnd: Cardinal;
  if not Region(ACheck, LFrom, LEnd) then Exit;
  var LRoutine: TTSNode:= V210Routine(ACheck.Node);
  if (ACheck.Container = '') and TRegEx.IsMatch(FText.Slice(LRoutine.StartByte, LRoutine.EndByte), ADDING) then Exit;
  for var LAccess: TTSNode in NodesOf(LRoutine, GAP_SUBSCRIPT) do
  begin
    if (LAccess.StartByte < LFrom) or (LAccess.EndByte > LEnd) or not IsAccess(ACheck, LAccess) then Continue;
    if IsChanged(ACheck, LAccess) or IsTestedAgain(ACheck, LAccess) then Exit;
    var LIndex: string:= FUnit.Text(ACheck.IndexNode);
    var LCount: string:= FUnit.Text(ACheck.Bound);
    FOut.Add(FUnit.Finding(RULE_INDEX_CHECK, V210_WARNING, Format(MSG, [LIndex, LCount, FUnit.Text(LAccess), Integer(LAccess.StartPoint.Row) + 1,
      LIndex + (if ACheck.Rejects then ' >= ' else ' < ') + LCount]), ACheck.Node));
    Exit;
  end;
end;

procedure TIndexScan.Run;
var
  LCheck: TCheck;
begin
  for var LNode: TTSNode in NodesOf(FUnit.Root, V210_BINARY) do
    if ReadCheck(LNode, LCheck) and not V210Routine(LNode).IsNull then Judge(LCheck);
end;

procedure ScanIndexChecks(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  var LText: TGapText:= TGapText.Create(AUnit);
  try
    var LScan: TIndexScan:= TIndexScan.Create(LText, AOut);
    try
      LScan.Run;
    finally
      LScan.Free;
    end;
  finally
    LText.Free;
  end;
end;

end.
