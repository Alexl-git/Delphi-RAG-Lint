unit DRagLint.V290.ProofTree;

{ Questions about places in a routine body that the proof rules of 2.9 share: does a statement always run, does an except block catch
  what a statement raises, which name is meant by an expression. }

interface

uses
  System.SysUtils
  , TreeSitter
  ;

/// <summary>Whether a node runs each time its routine runs: no branch, loop or anonymous method stands between it and the body.</summary>
/// <param name="ANode">A node inside ABody.</param>
/// <param name="ABody">The body block of the routine.</param>
/// <returns>True also for the condition of an if that itself always runs. A jump before the node is not looked for.</returns>
function AlwaysRuns(const ANode, ABody: TTSNode): Boolean;

/// <summary>Whether a try..except of the same routine stands around a node.</summary>
/// <param name="ANode">A node inside ABody.</param>
/// <param name="ABody">The body block of the routine.</param>
/// <returns>True for every except block, also one that lists classes or raises again: what it lets through is not known. False for a
/// node inside the except block itself and for try..finally.</returns>
function StandsInTryExcept(const ANode, ABody: TTSNode): Boolean;

/// <summary>Whether a node stands in an anonymous method of the routine.</summary>
/// <param name="ANode">A node inside ABody.</param>
/// <param name="ABody">The body block of the routine.</param>
/// <returns>False for code of the routine itself.</returns>
function StandsInAnonymousMethod(const ANode, ABody: TTSNode): Boolean;

/// <summary>The name of a member of this object: `Foo` for Foo and Self.Foo.</summary>
/// <param name="ASource">The text the tree was parsed from.</param>
/// <param name="ANode">An expression.</param>
/// <returns>'' for every other expression.</returns>
function OwnName(const ASource: TBytes; const ANode: TTSNode): string;

implementation

uses
  System.StrUtils
  , DRagLint.V151.CMP.Support
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  N_TRY = 'try';
  N_IF: array[0..1] of string = ('if', 'ifElse');
  K_EXCEPT = 'kExcept';
  { What may stand around a statement that always runs. }
  STRAIGHT: array[0..12] of string = ('block', 'statements', V210_STATEMENT, N_TRY, V210_ASSIGN, V210_CALL, V210_DOT, 'exprArgs', V210_BINARY, V210_UNARY,
    'exprParens', 'exprSubscript', 'inherited');

function AlwaysRuns(const ANode, ABody: TTSNode): Boolean;
begin
  var LNode: TTSNode:= ANode;
  while not V210Same(LNode, ABody) do
  begin
    var LUp: TTSNode:= LNode.Parent;
    if LUp.IsNull then Exit(False);
    if MatchStr(LUp.NodeType, N_IF) then
    begin
      if not V210Same(LUp.ChildByField(V210_F_CONDITION), LNode) then Exit(False);
    end
    else if not MatchStr(LUp.NodeType, STRAIGHT) then Exit(False);
    LNode:= LUp;
  end;
  Result:= True;
end;

{ The except keyword of a try statement; a null node for try..finally. }
function ExceptOf(const ATry: TTSNode): TTSNode;
begin
  for var I: Integer:= 0 to Integer(ATry.NamedChildCount) - 1 do
    if ATry.NamedChild(I).NodeType = K_EXCEPT then Exit(ATry.NamedChild(I));
  Result:= Default(TTSNode);
end;

function StandsInTryExcept(const ANode, ABody: TTSNode): Boolean;
begin
  var LNode: TTSNode:= ANode.Parent;
  while not (LNode.IsNull or V210Same(LNode, ABody)) do
  begin
    if LNode.NodeType = N_TRY then
    begin
      var LExcept: TTSNode:= ExceptOf(LNode);
      if (not LExcept.IsNull) and (ANode.StartByte < LExcept.StartByte) then Exit(True);
    end;
    LNode:= LNode.Parent;
  end;
  Result:= False;
end;

function StandsInAnonymousMethod(const ANode, ABody: TTSNode): Boolean;
begin
  var LNode: TTSNode:= ANode.Parent;
  while not (LNode.IsNull or V210Same(LNode, ABody)) do
  begin
    if LNode.NodeType = V210_LAMBDA then Exit(True);
    LNode:= LNode.Parent;
  end;
  Result:= False;
end;

function OwnName(const ASource: TBytes; const ANode: TTSNode): string;
begin
  var LNode: TTSNode:= V210Unwrap(ANode);
  if LNode.IsNull then Exit('');
  if (LNode.NodeType = V210_DOT) and SameText(CmpText(ASource, LNode.ChildByField(V210_F_LHS)), 'Self') then LNode:= LNode.ChildByField(V210_F_RHS);
  Result:= if (not LNode.IsNull) and (LNode.NodeType = V210_IDENT) then CmpText(ASource, LNode) else '';
end;

end.
