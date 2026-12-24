unit DRagLint.V260.BareReraise;

{ A bare `raise;` re-raises the exception the enclosing handler is working on. Outside every `except` section there is
  none: the call raises a run-time error (EInvalidPointer / "Invalid pointer operation") instead of the exception the author meant.
  The walk goes up from the raise and asks whether it sits in the handler part of a try..except of its own routine; a
  nested routine or an anonymous method is a new scope and does not inherit the handler around it. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: `raise;` with no exception, outside every except section of its routine.</summary>
  RULE_BARE_RERAISE_OUTSIDE = 'bare-reraise-outside-handler';

/// <summary>Finds `raise;` statements that are not inside the handler part of a try..except of the same routine.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per bare raise, on the raise. Silent when an enclosing try..except of the same routine holds the
/// raise after its `except` keyword (handler list, `on E: X do` body, or `else` part). A raise in the try body, in a
/// finally section, or in a nested routine or anonymous method of a handler is reported.</returns>
/// <remarks>A routine that only re-raises, written to be called from a handler (`procedure ReRaise; begin raise; end;`),
/// is reported too: the rule cannot see its callers. Default OFF.</remarks>
function CheckBareReraise(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  TreeSitter
  ;

const
  N_RAISE = 'raise';
  N_TRY = 'try';
  N_EXCEPT_KEYWORD = 'kExcept';
  N_ROUTINE = 'defProc';
  N_LAMBDA = 'lambda';
  MSG_OUTSIDE = 'Bare raise outside an except handler: there is no exception to re-raise, so this fails at run time with an invalid-pointer error';

{ True when ANode lies in the handler part (after `except`) of a try..except of its own routine. }
function InHandler(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  var LChild: TTSNode:= ANode;
  var LParent: TTSNode:= ANode.Parent;
  while not LParent.IsNull do
  begin
    if (LParent.NodeType = N_ROUTINE) or (LParent.NodeType = N_LAMBDA) then Exit;
    if LParent.NodeType = N_TRY then
      for var I: Integer:= 0 to LParent.NamedChildCount - 1 do
        if (LParent.NamedChild(I).NodeType = N_EXCEPT_KEYWORD) and (LChild.StartByte > LParent.NamedChild(I).StartByte) then Exit(True);
    LChild:= LParent;
    LParent:= LParent.Parent;
  end;
end;

function CheckBareReraise(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LRaise: TTSNode in AUnit.Nodes(N_RAISE) do
    if (LRaise.NamedChildCount <= 1) and not InHandler(LRaise) then
      Result:= Result + [AUnit.Finding(RULE_BARE_RERAISE_OUTSIDE, LRaise, MSG_OUTSIDE)];
end;

end.
