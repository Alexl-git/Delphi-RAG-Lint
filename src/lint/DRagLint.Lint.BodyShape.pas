unit DRagLint.Lint.BodyShape;

/// <summary>2.18 RULES318: how complex the statement behind a then / else / do is, and whether missing-begin-end reports it.</summary>
/// <remarks>Measured on 25 code bases with 216,379 bodies of one statement: authors bracket 9 % of the bodies of one line, 35 to 40 % of longer ones
/// with no or one control word, and 53 to 64 % of those with two and more. So two control words on four lines are the limit.</remarks>

interface

uses
  System.SysUtils,
  TreeSitter,
  DRagLint.Lint.Config;

type
  /// <summary>Which bodies without begin-end missing-begin-end reports: the setting bodies.</summary>
  TReportedBodies = (rbComplex, rbAll, rbCompound);

  /// <summary>What missing-begin-end reports in a run.</summary>
  TBodyRule = record
    /// <summary>The setting bodies.</summary>
    Reported: TReportedBodies;
    /// <summary>The most control words a body may hold without begin-end; counts for rbComplex only.</summary>
    MaxWords: Integer;
    /// <summary>The rule of a run without settings: complex bodies, one control word at most.</summary>
    /// <returns>The rule.</returns>
    class function Preset: TBodyRule; static;
    /// <summary>The rule that the lint settings ask for: params.missing-begin-end.bodies and thresholds.missing-begin-end.</summary>
    /// <param name="pConfig">The lint settings of the run.</param>
    /// <returns>The rule.</returns>
    class function OfConfig(const pConfig: TLintConfig): TBodyRule; static;
  end;

  /// <summary>The size of one body.</summary>
  TBodyShape = record
    /// <summary>Lines with code from the first to the last; blank lines and comments do not count.</summary>
    Lines: Integer;
    /// <summary>The words if, else, for, while, repeat, with, try and case that start or continue a statement. An if expression has none.</summary>
    ControlWords: Integer;
    /// <summary>Measures the statement at a place of the source.</summary>
    /// <param name="pRoot">The syntax tree of the unit.</param>
    /// <param name="pSource">The bytes of the unit, columns are counted on them.</param>
    /// <param name="pLine">The line of the first character, from 1.</param>
    /// <param name="pCol">Its column in characters, from 1.</param>
    /// <returns>The shape; 0 and 0 when no statement starts there.</returns>
    class function At(const pRoot: TTSNode; const pSource: TBytes; pLine, pCol: Integer): TBodyShape; static;
    /// <summary>Does a finding on an if..else, on its else or on an arm speak about the else part of a case (IsElseOfCase)?</summary>
    /// <param name="pRoot">The root of the parsed unit.</param>
    /// <param name="pSource">The bytes it was parsed from.</param>
    /// <param name="pLine">Line of the finding, from 1.</param>
    /// <param name="pCol">Column of the finding in characters, from 1.</param>
    /// <returns>True when the if that starts there, or the one whose else starts there, has no else of its own, and for a later
    /// statement of that else part, which the grammar reads as an arm.</returns>
    class function IsAtElseOfCase(const pRoot: TTSNode; const pSource: TBytes; pLine, pCol: Integer): Boolean; static;
    /// <summary>True when the body is complex enough to need begin-end.</summary>
    /// <param name="pMaxWords">The most control words a body may hold without begin-end.</param>
    /// <returns>True from MIN_LINES lines on when the body holds more control words than pMaxWords.</returns>
    function NeedsBeginEnd(pMaxWords: Integer): Boolean;
  end;

const
  /// <summary>A body of fewer lines is seen whole at once and never needs begin-end for its complexity.</summary>
  MIN_LINES = 4;
  /// <summary>The most control words of a body without begin-end when the settings name no number.</summary>
  MAX_CONTROL_WORDS = 1;

implementation

uses
  DRagLint.Analysis.Cfg,
  System.StrUtils,
  DRagLint.Core.Encoding;

class function TBodyRule.Preset: TBodyRule;
begin
  Result.Reported:= rbComplex;
  Result.MaxWords:= MAX_CONTROL_WORDS;
end;

class function TBodyRule.OfConfig(const pConfig: TLintConfig): TBodyRule;
begin
  var Setting: string:= pConfig.RuleParam(RULE_MISSING_BEGIN_END, PARAM_BODIES, BODIES_COMPLEX);
  Result.Reported:= if SameText(Setting, BODIES_ALL) then rbAll else if SameText(Setting, BODIES_COMPOUND) then rbCompound else rbComplex;
  Result.MaxWords:= pConfig.ThresholdFor(RULE_MISSING_BEGIN_END, MAX_CONTROL_WORDS);
end;

{ The outermost node that starts at the place; a null node when there is none. }
function NodeStartingAt(const pNode: TTSNode; const pSource: TBytes; pRow, pCol: Integer): TTSNode;
begin
  Result:= Default(TTSNode);
  for var I: Integer:= 0 to pNode.NamedChildCount - 1 do
  begin
    var Child: TTSNode:= pNode.NamedChild(I);
    if Integer(Child.EndPoint.Row) < pRow then Continue;
    var First: TTSPoint:= Child.StartPoint;
    if Integer(First.Row) > pRow then Exit;
    if Integer(First.Row) = pRow then
    begin
      var Col: Integer:= Utf8ByteColToCharCol(pSource, Child.StartByte, First.Column) + 1;
      if Col = pCol then Exit(Child);
      if Col > pCol then Exit;
    end;
    var Found: TTSNode:= NodeStartingAt(Child, pSource, pRow, pCol);
    if not Found.IsNull then Exit(Found);
  end;
end;

{ An if / else of an if expression, which is part of a value. }
function IsPartOfValue(const pWord: TTSNode): Boolean;
begin
  var Owner: TTSNode:= pWord.Parent;
  if Owner.NodeType <> 'exprIf' then Exit(False);
  Result:= Owner.Parent.NodeType <> 'statement';
end;

procedure Measure(const pNode: TTSNode; var pShape: TBodyShape; var pLastRow: Integer);
begin
  if pNode.NodeType = 'comment' then Exit;
  if pNode.ChildCount = 0 then
  begin
    if MatchStr(pNode.NodeType, ['kIf', 'kElse', 'kFor', 'kWhile', 'kRepeat', 'kWith', 'kTry', 'kCase']) and not IsPartOfValue(pNode) then
      Inc(pShape.ControlWords);
    if (pNode.EndByte > pNode.StartByte) and (Integer(pNode.StartPoint.Row) > pLastRow) then
    begin
      pLastRow:= Integer(pNode.StartPoint.Row);
      Inc(pShape.Lines);
    end;
    Exit;
  end;
  for var I: Integer:= 0 to pNode.ChildCount - 1 do
  begin
    if (pNode.Child(I).NodeType = 'kElse') and IsElseOfCase(pNode) then Exit; { the rest is the else part of the case }
    Measure(pNode.Child(I), pShape, pLastRow);
  end;
end;

class function TBodyShape.At(const pRoot: TTSNode; const pSource: TBytes; pLine, pCol: Integer): TBodyShape;
begin
  Result:= Default(TBodyShape);
  var Body: TTSNode:= NodeStartingAt(pRoot, pSource, pLine - 1, pCol);
  if Body.IsNull then Exit;
  var LastRow: Integer:= -1;
  Measure(Body, Result, LastRow);
end;

class function TBodyShape.IsAtElseOfCase(const pRoot: TTSNode; const pSource: TBytes; pLine, pCol: Integer): Boolean;
begin
  Result:= False;
  var Node: TTSNode:= NodeStartingAt(pRoot, pSource, pLine - 1, pCol);
  while not Node.IsNull do
  begin
    if Node.NodeType = 'kElse' then Exit(IsElseOfCase(Node.Parent));
    if IsElseOfCase(Node) then Exit(True);
    if (Node.NodeType = 'caseCase') and (Node.Parent.NodeType = 'case') then
      for var I: Integer:= 0 to Node.Parent.ChildCount - 1 do
      begin
        var Arm: TTSNode:= Node.Parent.Child(I);
        if Arm.StartByte >= Node.StartByte then Break;
        if (Arm.NodeType = 'caseCase') and not IfWithElseOfCase(Arm.ChildByField('body')).IsNull then Exit(True);
      end;
    if Node.ChildCount = 0 then Exit;
    Node:= Node.Child(0);
  end;
end;

function TBodyShape.NeedsBeginEnd(pMaxWords: Integer): Boolean;
begin
  Result:= (Lines >= MIN_LINES) and (ControlWords > pMaxWords);
end;

end.
