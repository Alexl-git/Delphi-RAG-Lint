unit DRagLint.V210.OwningCopy;

{ Rule owning-record-copied: a record that frees a resource is copied with a plain assignment, so two variables own it. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  , DRagLint.V210.RecordFacts
  ;

const
  /// <summary>Rule id: a record that frees a resource copied with a plain assignment.</summary>
  RULE_OWNING_COPY = 'owning-record-copied';

/// <summary>Finds `B:= A` for two variables of a record type whose own method frees one of its fields.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <param name="ATypes">The type reader.</param>
/// <returns>One finding per assignment. Silent when the record declares `class operator Assign`, and when the same routine
/// later overwrites the source or clears the field of either variable: the ownership moves.</returns>
function CheckOwningCopy(AUnit: TBugShapeUnit; ATypes: TTypeFactReader): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  MSG_COPY = '%s and %s now share %s, which %s.%s frees: the second call frees it again. Declare class operator Assign, or pass ' +
    'the record by reference';
  N_ASSIGNMENT = 'assignment';
  F_LEFT = 'lhs';
  F_RIGHT = 'rhs';

{ True when an assignment behind ACopy in the same routine gives up one of the two owners. }
function OwnershipMoves(AUnit: TBugShapeUnit; const ACopy: TTSNode; const AField: string): Boolean;
begin
  Result:= False;
  var LRoutine: TTSNode:= TBugShapeUnit.Routine(ACopy);
  var LSource: string:= AUnit.Key(ACopy.ChildByField(F_RIGHT));
  var LTarget: string:= AUnit.Key(ACopy.ChildByField(F_LEFT));
  for var LNext: TTSNode in AUnit.Nodes(N_ASSIGNMENT) do
  begin
    if (LNext.StartByte <= ACopy.StartByte) or (LNext.EndByte > LRoutine.EndByte) then Continue;
    if MatchStr(AUnit.Key(LNext.ChildByField(F_LEFT)), [LSource, LSource + '.' + AField, LTarget + '.' + AField]) then Exit(True);
  end;
end;

function CheckOwningCopy(AUnit: TBugShapeUnit; ATypes: TTypeFactReader): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LAssign: TTSNode in AUnit.Nodes(N_ASSIGNMENT) do
  begin
    var LTarget: TTSNode:= LAssign.ChildByField(F_LEFT);
    var LSource: TTSNode:= TBugShapeUnit.Strip(LAssign.ChildByField(F_RIGHT));
    if LTarget.IsNull or LSource.IsNull or TBugShapeUnit.Routine(LAssign).IsNull then Continue;
    if not MatchStr(LSource.NodeType, ['identifier', 'exprDot']) then Continue;
    var LType: string:= AUnit.TypeOf(LTarget);
    if (LType = '') or not SameText(LType, AUnit.TypeOf(LSource)) then Continue;
    var LFacts: TRecordFacts:= ATypes.RecordOf(LType);
    if (not LFacts.Found) or LFacts.HasAssign or (LFacts.OwnedField = '') then Continue;
    if not OwnershipMoves(AUnit, LAssign, LFacts.OwnedField) then
      Result:= Result + [AUnit.Finding(RULE_OWNING_COPY, LAssign, Format(MSG_COPY, [AUnit.Text(LTarget), AUnit.Text(LSource),
        LFacts.OwnedField, LType, LFacts.FreeMethod]))];
  end;
end;

end.
