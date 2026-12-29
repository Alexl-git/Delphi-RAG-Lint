unit DRagLint.Lint.OutArgument;  // dl:ok cycle-participant-unit@a320 -- 2.9 BYNAME29: joins the cycle of AstChecks and FlowChecks because it asks FlowChecks for the mode of a parameter and AstChecks asks it

{ 2.9 -- is an expression handed to an out parameter?

  Read(TFoo(X)) with "out A: TFoo" gives X a new value: whatever X held before the call is never looked at, so a cast there
  cannot find the wrong object. }

interface

uses
  System.SysUtils
  , TreeSitter
  , DRagLint.Core.Interfaces
  ;

/// <summary>Whether an argument of a call goes to an out parameter.</summary>
/// <param name="ANode">The whole argument as written.</param>
/// <param name="ASrc">The bytes of the unit the node comes from.</param>
/// <param name="AStore">The index of the project; nil: only routines of the same unit are known.</param>
/// <param name="ALibStore">The index of the platform library, or nil.</param>
/// <param name="AFileId">The file of ANode; 0 when it is not indexed.</param>
/// <returns>False when ANode is no argument, when nothing declares the routine, and when routines of its name differ at that
/// place.</returns>
function IsOutArgument(const ANode: TTSNode; const ASrc: TBytes; const AStore, ALibStore: ISymbolStore; AFileId: Int64): Boolean;

implementation

uses
  DRagLint.Core.Encoding,
  DRagLint.Analysis.Flow.Lattices
  , DRagLint.Diagnostics.FlowChecks
  ;

{ The last name of a callee: Read in Reader.Read. }
function CalleeName(const AEntity: TTSNode; const ASrc: TBytes): string;
begin
  var LName: TTSNode:= if AEntity.NodeType = 'exprDot' then AEntity.ChildByField('rhs') else AEntity;
  if LName.IsNull or (LName.NodeType <> 'identifier') then Exit('');
  Result:= TSourcePage.ByteText(ASrc, LName.StartByte, LName.EndByte - LName.StartByte);
end;

function IsOutArgument(const ANode: TTSNode; const ASrc: TBytes; const AStore, ALibStore: ISymbolStore; AFileId: Int64): Boolean;
begin
  Result:= False;
  var LArgs: TTSNode:= ANode.Parent;
  if LArgs.IsNull or LArgs.Parent.IsNull or (LArgs.Parent.NodeType <> 'exprCall') then Exit;
  var LEntity: TTSNode:= LArgs.Parent.ChildByField('entity');
  if LEntity.IsNull or (LEntity.StartByte = ANode.StartByte) then Exit;
  var LName: string:= CalleeName(LEntity, ASrc);
  if LName = '' then Exit;
  var LAt: Integer:= 0;
  for var I: Integer:= 0 to Integer(LArgs.NamedChildCount) - 1 do
    if LArgs.NamedChild(I).StartByte < ANode.StartByte then Inc(LAt);
  Result:= MakeParamModeLookup(AStore, ALibStore, AFileId, ASrc)(LName, LAt) = pmOut;
end;

end.