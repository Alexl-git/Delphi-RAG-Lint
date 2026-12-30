unit DRagLint.V314.ShiftMove;

{ move-one-element-too-many: Move(X[I + 1], X[I], (Count - I) * SizeOf(X[0])). Behind entry I stand Count - I - 1 entries, so the
  last one is read from beyond the end. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  /// <summary>Rule id: closing a gap in an array copies one element too many.</summary>
  RULE_SHIFT_MOVE = 'move-one-element-too-many';

/// <summary>Reports Move calls that close the gap of a deleted entry and copy one entry too many.</summary>
/// <param name="AUnit">The unit being linted.</param>
/// <param name="AOut">Receives the findings, one per call.</param>
/// <remarks>The number must be Length of the array itself, or a counter that the routine makes smaller after the Move and not
/// before it. Silent for High(X) - I and Count - I - 1.</remarks>
procedure ScanShiftMoves(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);

implementation

uses
  System.SysUtils
  , System.RegularExpressions
  , DRagLint.Core.NameRegEx  // TRegEx knows the letters of every alphabet
  , TreeSitter
  , DRagLint.V311.CallFacts
  , DRagLint.V314.GapText
  ;

const
  F_MOVE = 'move';
  F_SIZEOF = 'sizeof';
  K_MUL = 'kMul';
  K_ADD = 'kAdd';
  ARGUMENTS = 3;
  MSG = 'Behind %s stand %s - %s - 1 entries, and this Move copies %1:s - %2:s: the last one is read from beyond the end of the list. ' +
    'Write (%1:s - %2:s - 1)';

{ The two sides of a binary expression with the operator AOperator. }
function Sides(const ANode: TTSNode; const AOperator: string; out ALeft, ARight: TTSNode): Boolean;
begin
  Result:= False;
  var LNode: TTSNode:= V210Unwrap(ANode);
  if LNode.IsNull or (LNode.NodeType <> V210_BINARY) then Exit;
  var LOperator: TTSNode:= LNode.ChildByField(GAP_F_OPERATOR);
  if LOperator.IsNull or (LOperator.NodeType <> AOperator) then Exit;
  ALeft:= V210Unwrap(LNode.ChildByField(V210_F_LHS));
  ARight:= V210Unwrap(LNode.ChildByField(V210_F_RHS));
  Result:= not (ALeft.IsNull or ARight.IsNull);
end;

{ Splits X[I + 1], X[I]: the array and the index. }
function ReadShift(const AUnit: TV210Unit; const AFrom, ATo: TTSNode; out AArray, AIndex: string): Boolean;
begin
  Result:= False;
  var LFrom: TTSNode:= V210Unwrap(AFrom);
  var LTo: TTSNode:= V210Unwrap(ATo);
  if LFrom.IsNull or LTo.IsNull or (LFrom.NodeType <> GAP_SUBSCRIPT) or (LTo.NodeType <> GAP_SUBSCRIPT) then Exit;
  AArray:= AUnit.Low(LTo.ChildByField(V210_F_ENTITY));
  if (AUnit.Low(LFrom.ChildByField(V210_F_ENTITY)) <> AArray) or (Length(V210Args(LFrom)) <> 1) or (Length(V210Args(LTo)) <> 1) then Exit;
  AIndex:= AUnit.Low(V210Args(LTo)[0]);
  var LLeft, LRight: TTSNode;
  Result:= Sides(V210Args(LFrom)[0], K_ADD, LLeft, LRight) and (AUnit.Low(LLeft) = AIndex) and (AUnit.Text(LRight) = '1');
end;

{ The number of entries in `N * SizeOf(..)`, a local variable replaced by what it got last. }
function EntriesOf(const AUnit: TV210Unit; const ABytes: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LLeft, LRight: TTSNode;
  if not Sides(ABytes, K_MUL, LLeft, LRight) then Exit;
  if AUnit.Low(LRight).StartsWith(F_SIZEOF) then Result:= LLeft
  else if AUnit.Low(LLeft).StartsWith(F_SIZEOF) then Result:= LRight;
  if (not Result.IsNull) and (Result.NodeType = V210_IDENT) then
  begin
    var LFrom: Cardinal;
    Result:= LastValue(AUnit, Result, LFrom);
  end;
end;

{ True when AText makes the counter smaller by one. The property Count and its field FCount are one counter. }
function CountsDown(const AText, ACounter: string): Boolean;
begin
  var LOther: string:= if ACounter.StartsWith('f') then ACounter.Substring(1) else 'f' + ACounter;
  Result:= False;
  for var LName: string in [ACounter, LOther] do
    Result:= Result or GapNamed(AText, '\bdec\s*\(\s*', LName, '\s*[,)]') or
      GapNamed(AText, '', LName, '\s*:=\s*(?:pred\s*\(|' + TRegEx.Escape(LName) + '\s*-)');
end;

{ True when ACounter holds the number of entries from before the deletion. }
function IsOldCount(const AText: TGapText; const AMove, ACounter: TTSNode; const AArray: string): Boolean;
begin
  var LRoutine: TTSNode:= V210Routine(AMove);
  if LRoutine.IsNull then Exit(False);
  var LName: string:= AText.Source.Low(ACounter);
  var LBefore: string:= AText.Before(AMove);
  if GapNamed(LBefore, '\bsetlength\s*\(\s*', AArray, '') then Exit(False);
  if TRegEx.Replace(LName, '\s', '') = 'length(' + AArray + ')' then Exit(True);
  Result:= not CountsDown(LBefore, LName) and CountsDown(AText.Slice(AMove.EndByte, LRoutine.EndByte), LName);
end;

procedure ScanShiftMoves(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  var LText: TGapText:= TGapText.Create(AUnit);
  try
    for var LCall: TTSNode in NodesOf(AUnit.Root, V210_CALL) do
    begin
      var LArgs: TArray<TTSNode>:= V210Args(LCall);
      if (Length(LArgs) <> ARGUMENTS) or (SystemCallName(AUnit, LCall) <> F_MOVE) then Continue;
      var LArray, LIndex: string;
      var LCount, LFrom: TTSNode;
      if not ReadShift(AUnit, LArgs[0], LArgs[1], LArray, LIndex) then Continue;
      var LEntries: TTSNode:= EntriesOf(AUnit, LArgs[High(LArgs)]);
      if LEntries.IsNull or not Sides(LEntries, GAP_MINUS, LCount, LFrom) or (AUnit.Low(LFrom) <> LIndex) then Continue;
      if not IsOldCount(LText, LCall, LCount, LArray) then Continue;
      AOut.Add(AUnit.Finding(RULE_SHIFT_MOVE, V210_WARNING, Format(MSG, [AUnit.Text(LArgs[1]), AUnit.Text(LCount), AUnit.Text(LFrom)]), LCall));
    end;
  finally
    LText.Free;
  end;
end;

end.
