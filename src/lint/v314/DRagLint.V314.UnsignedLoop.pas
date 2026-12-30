unit DRagLint.V314.UnsignedLoop;

{ unsigned-loop-wraps-at-zero: `for I:= 0 to Count - 1` with I: Cardinal. For Count = 0 the end is -1, which as a Cardinal is 4294967295:
  the loop that should not run at all runs four thousand million times (checked with dcc32 and dcc64 37.0; with a signed counter it
  does not run). }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  /// <summary>Rule id: a loop with an unsigned counter whose end wraps when there is nothing to count.</summary>
  RULE_UNSIGNED_LOOP = 'unsigned-loop-wraps-at-zero';

/// <summary>Reports for loops with an unsigned 32-bit or 64-bit counter that end at `X - 1` when nothing says that X is above 0.</summary>
/// <param name="AUnit">The unit being linted.</param>
/// <param name="AOut">Receives the findings, one per loop.</param>
/// <remarks>Silent for a constant X, for the length of a static array and when the routine compares X before the loop, or when X is a
/// parameter and every caller is known and passes a value above 0 or one that it compared.</remarks>
procedure ScanUnsignedLoops(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , DRagLint.Core.NameRegEx  // TRegEx knows the letters of every alphabet
  , TreeSitter
  , DRagLint.V210.NumFacts
  , DRagLint.V311.CallFacts
  , DRagLint.V314.Callers
  , DRagLint.V314.GapText
  ;

const
  STARTS: array[0..1] of string = ('0', '1');
  ONE = '1';
  WORD_BITS = 32;
  F_LENGTH = 'length';
  COMPARED = '\s*\)*\s*(?:-\s*1\s*)?(?:<>|<=|>=|=|<|>)';
  FILLED = '\s*:=\s*(?:max\s*\(|[1-9])|\s*:=[^;]*\+\s*[1-9]\d*\s*;';
  { what a caller must ask: a comparison with another variable says nothing about 0 }
  TESTED = '\s*(?:<>|<=|>=|=|<|>)\s*[01]\b';
  MSG = 'For %s = 0 this loop ends at -1, and for the unsigned counter %s that is the largest value of its type: the loop runs on and on instead ' +
    'of not at all. Declare %1:s as Integer, or test %0:s > 0 first';

{ X in `X - 1` or Pred(X); a null node for every other end. }
function CountedOf(const AUnit: TV210Unit; const AEnd: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LEnd: TTSNode:= V210Unwrap(AEnd);
  if LEnd.IsNull then Exit;
  if (LEnd.NodeType = V210_CALL) and (AUnit.Low(LEnd.ChildByField(V210_F_ENTITY)) = 'pred') and (Length(V210Args(LEnd)) = 1) then
    Exit(V210Unwrap(V210Args(LEnd)[0]));
  if LEnd.NodeType <> V210_BINARY then Exit;
  var LOperator: TTSNode:= LEnd.ChildByField(GAP_F_OPERATOR);
  if LOperator.IsNull or (LOperator.NodeType <> GAP_MINUS) or (AUnit.Text(LEnd.ChildByField(V210_F_RHS)) <> ONE) then Exit;
  Result:= V210Unwrap(LEnd.ChildByField(V210_F_LHS));
end;

{ True when X can never be 0: a constant, a size, the length of a static array. }
function IsFixed(const AText: TGapText; const ACounted: TTSNode): Boolean;
begin
  if AText.IsConstant(ACounted) or AText.Source.Low(ACounted).Contains('sizeof') then Exit(True);
  if (ACounted.NodeType <> V210_CALL) or (AText.Source.Low(ACounted.ChildByField(V210_F_ENTITY)) <> F_LENGTH) or (Length(V210Args(ACounted)) <> 1) then
    Exit(False);
  Result:= AText.TypeOf(V210Args(ACounted)[0]).StartsWith('array[');
end;

{ True when the routine has looked at X before the loop, or has given it a value above 0. }
function IsLookedAt(const AText: TGapText; const ALoop, ACounted: TTSNode): Boolean;
begin
  var LBefore: string:= AText.Before(ALoop);
  var LName: string:= AText.Source.Low(ACounted);
  Result:= GapNamed(LBefore, '', LName, COMPARED) or GapNamed(LBefore, '(?:<>|<=|>=|=|<|>)\s*', LName, '') or GapNamed(LBefore, '', LName, FILLED) or
    GapNamed(LBefore, '\binc\s*\(\s*', LName, '');
end;

{ True when an argument is a number above 0, or a value the caller has compared with 0 or 1. }
function IsCountedArgument(const AText: TGapText; const AArgument: TTSNode): Boolean;
begin
  var LShown: string:= AText.Source.Low(AArgument);
  if TRegEx.IsMatch(LShown, '^[1-9]\d*$') or AText.Source.Low(AArgument).Contains('sizeof') then Exit(True);
  if AText.Source.Name(AArgument) = '' then Exit(False);
  var LBefore: string:= AText.Before(AArgument);
  Result:= GapNamed(LBefore, '', LShown, TESTED) or GapNamed(LBefore, '', LShown, FILLED);
end;

procedure ScanUnsignedLoops(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  var LText: TGapText:= TGapText.Create(AUnit);
  try
    var LCountsDown: TRegEx:= TRegEx.Create('\bdownto\b');
    for var LLoop: TTSNode in NodesOf(AUnit.Root, GAP_FOR) do
    begin
      var LStart: TTSNode:= LLoop.ChildByField('start');
      if LStart.IsNull or (LStart.NodeType <> V210_ASSIGN) or not MatchStr(AUnit.Text(LStart.ChildByField(V210_F_RHS)), STARTS) then Continue;
      if LCountsDown.IsMatch(LText.Slice(LStart.EndByte, LLoop.ChildByField('end').StartByte)) then Continue;
      var LCounter: TTSNode:= AssignedTo(LStart);
      var LShape: TIntShape:= TNumUnit.IntShapeOf(LText.TypeOf(LCounter));
      if (LShape.Bits = 0) or LShape.Signed or ((LShape.Bits > 0) and (LShape.Bits < WORD_BITS)) then Continue;
      var LCounted: TTSNode:= CountedOf(AUnit, LLoop.ChildByField('end'));
      if LCounted.IsNull or IsFixed(LText, LCounted) or IsLookedAt(LText, LLoop, LCounted) then Continue;
      if (AUnit.Name(LCounted) <> '') and GapCallersAllPass(AUnit, LLoop, AUnit.Name(LCounted), IsCountedArgument) then Continue;
      AOut.Add(AUnit.Finding(RULE_UNSIGNED_LOOP, V210_WARNING, Format(MSG, [AUnit.Text(LCounted), AUnit.Text(LCounter)]), LStart));
    end;
  finally
    LText.Free;
  end;
end;

end.
