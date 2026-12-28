unit DRagLint.V210.ArgumentName;

{ An argument exception whose message names a parameter the routine does not have: a renamed parameter or a copied check. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: an argument exception that names a parameter that does not exist.</summary>
  RULE_ARGUMENT_UNKNOWN_PARAM = 'argument-exception-unknown-parameter';

/// <summary>Finds EArgumentException, EArgumentNilException and EArgumentOutOfRangeException messages with a word shaped
/// like a parameter (`AValue`, `pValue`) that the raising routine does not contain.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per raise, for the first such word. Silent for every word that occurs as an identifier in the
/// routine or in one around it.</returns>
function CheckArgumentName(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , TreeSitter
  , DRagLint.V151.CMP.Support
  ;

const
  ARGUMENT_CLASSES: array[0..2] of string = ('eargumentexception', 'eargumentnilexception', 'eargumentoutofrangeexception');
  PARAM_WORD = '(?<![\w.])[Ap][A-Z][a-z]\w*';
  MSG_UNKNOWN = 'The message names %s, but %s has no parameter or variable of that name';

function CheckArgumentName(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  var LWordRx: TRegEx:= TRegEx.Create(PARAM_WORD);
  for var LRaise: TTSNode in AUnit.Nodes('raise') do
  begin
    var LCall: TTSNode:= TBugShapeUnit.RaisedCall(LRaise);
    if LCall.IsNull or (TBugShapeUnit.ArgCount(LCall) = 0) then Continue;
    if not MatchStr(CmpLeaf(AUnit.Key(LCall.ChildByField('entity').ChildByField('lhs'))), ARGUMENT_CLASSES) then Continue;
    var LRoutine: TTSNode:= TBugShapeUnit.Routine(LRaise);
    if LRoutine.IsNull then Continue;
    var LOuter: TTSNode:= TBugShapeUnit.OuterRoutine(LRaise);
    for var LMatch: TMatch in LWordRx.Matches(AUnit.Text(LCall.ChildByField('args'))) do
      if not AUnit.Mentions(LOuter, LMatch.Value.ToLower) then
      begin
        Result:= Result + [AUnit.Finding(RULE_ARGUMENT_UNKNOWN_PARAM, LRaise,
          Format(MSG_UNKNOWN, [LMatch.Value, AUnit.Text(LRoutine.ChildByField('header').ChildByField('name'))]))];
        Break;
      end;
  end;
end;

end.
