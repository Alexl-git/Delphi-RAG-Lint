unit DRagLint.Refactor.MoveClassMember;

// ---------------------------------------------------------------------------
// move-member, slice 2 (2.2, F23): a class member to another class -- the PLAN only. STUB (RED anchor).
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.Core.Interfaces, DRagLint.Refactor.MoveMember;

type
  /// <summary>One class-member move request.</summary>
  TMoveClassMemberRequest = record
    /// <summary>The member's qualified name: unit.TFoo.Member.</summary>
    Symbol: string;
    /// <summary>The class it moves to: TBar, or unit.TBar.</summary>
    TargetClass: string;
    /// <summary>Delegate mode only: the field of TFoo that holds the TBar; '' = the only field of that type.</summary>
    Via: string;
    /// <summary>Folders the plan may edit; empty = no bound.</summary>
    Roots: TArray<string>;
  end;

/// <summary>Plans one move of a class member to another class.</summary>
/// <param name="pStore">The project index.</param>
/// <param name="pRequest">The request.</param>
/// <returns>The plan, or a refusal.</returns>
function PlanMoveClassMember(const pStore: ISymbolStore; const pRequest: TMoveClassMemberRequest): TMoveMemberPlan;

implementation

function PlanMoveClassMember(const pStore: ISymbolStore; const pRequest: TMoveClassMemberRequest): TMoveMemberPlan;
begin
  Result:= Default(TMoveMemberPlan);
  Result.Symbol:= pRequest.Symbol;
  Result.TargetClass:= pRequest.TargetClass;
  Result.Refusal:= mmrBadRequest;
  Result.Reason:= 'not implemented';
end;

end.
