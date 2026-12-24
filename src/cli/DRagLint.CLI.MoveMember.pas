unit DRagLint.CLI.MoveMember;

// ---------------------------------------------------------------------------
// The `move-member` verb's run and its output (2.1 F21); the plan itself is DRagLint.Refactor.MoveMember, the preview
// document DRagLint.Refactor.Preview. The write (compile gate or --no-compile-gate) is handed in by DoMoveMember in
// DRagLint.CLI, which owns the gate arguments; this unit decides what is printed and the exit code.
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.Core.Interfaces, DRagLint.Refactor.TextEdit;

const
  /// <summary>Schema id of the `--json` document.</summary>
  MOVE_MEMBER_SCHEMA = 'move-member/1';

type
  /// <summary>What the `move-member` command line asks for.</summary>
  TMoveMemberRunOptions = record
    /// <summary>--name: the symbol's qualified name, unit.Name.</summary>
    Name: string;
    /// <summary>--to-unit: the unit it moves to; '' when ToClass is given.</summary>
    ToUnit: string;
    /// <summary>--to-class (2.2 F23): the class a class member moves to; '' for a unit-level move.</summary>
    ToClass: string;
    /// <summary>--via: the field of the member's class that holds the target class (delegate mode); '' = the only one.</summary>
    Via: string;
    /// <summary>--widen-visibility (2.2 F23C): a moved member that would lose a user declares itself public in the
    /// target instead of refusing with visibility.</summary>
    Widen: Boolean;
    /// <summary>The folders the plan may edit (the project's own roots); nil = no bound.</summary>
    Roots: TArray<string>;
    /// <summary>--apply: write the plan; False = --plan.</summary>
    Apply: Boolean;
    /// <summary>--preview-json: print refactor-preview/1 and write nothing.</summary>
    PreviewJson: Boolean;
    /// <summary>--json: print move-member/1 instead of the plan text.</summary>
    Json: Boolean;
    /// <summary>2.5 AMBIGHINT25: the re-index hint (LibraryHintFor) printed under an ambiguity refusal; '' = none.</summary>
    Hint: string;
  end;

  /// <summary>How a write of a plan ended.</summary>
  /// <remarks>mmwWritten: the edits are on disk. mmwGateRefused: the compile gate refused, nothing changed (exit 1).
  /// mmwNoProject: --apply has no project to build and no --no-compile-gate, nothing written (exit 2, like a usage error).</remarks>
  TMoveMemberWrite = (mmwWritten, mmwGateRefused, mmwNoProject);

  /// <summary>Writes a plan's edits: through the compile gate, or unbuilt with --no-compile-gate.</summary>
  /// <remarks>The reason of a refusal is already on stderr. Not called for a refused plan, an empty plan, --plan or
  /// --preview-json.</remarks>
  TMoveMemberWriter = reference to function(const pEdits: TArray<TTextEdit>): TMoveMemberWrite;

/// <summary>Runs `move-member`: plans the move, prints it, and with Apply writes it through pWrite.</summary>
/// <param name="pStore">The project index.</param>
/// <param name="pOpts">The command line.</param>
/// <param name="pWrite">The writer; may be nil when pOpts.Apply is False.</param>
/// <returns>0 = planned, or applied. 1 = the write was refused by the gate (nothing changed). 2 = the plan was refused
/// (the code is printed), or the command line is wrong.</returns>
/// <remarks>--preview-json never calls pWrite and prints refactor-preview/1 (the same bytes --apply writes); a refused
/// plan prints a refused document and exits 2. Writes to stdout; not thread-safe.</remarks>
function RunMoveMember(const pStore: ISymbolStore; const pOpts: TMoveMemberRunOptions;
  const pWrite: TMoveMemberWriter): Integer;

implementation

uses
  DRagLint.Core.JsonFile, { JsonDocText }
    System.SysUtils, System.JSON,
    DRagLint.Refactor.MoveMember, DRagLint.Refactor.MoveClassMember, DRagLint.Refactor.Preview, DRagLint.CLI.AmbigHint;

const
  CExitOk      = 0;
  CExitGate    = 1;
  CExitRefused = 2;

{ The move-member/1 document of a plan; pApplied = the edits are on disk. }
function PlanToJson(const pPlan: TMoveMemberPlan; pApplied: Boolean; pExit: Integer; const pHint: string): string;
begin
  var J:= TJSONObject.Create;
  try
    J.AddPair('schema', MOVE_MEMBER_SCHEMA);
    J.AddPair('symbol', pPlan.Symbol);
    J.AddPair('target_unit', pPlan.TargetUnit);
    if pPlan.TargetClass <> '' then
    begin
      J.AddPair('target_class', pPlan.TargetClass);
      J.AddPair('mode', pPlan.Mode);
      if pPlan.Visibility <> '' then J.AddPair('visibility', pPlan.Visibility);
    end;
    J.AddPair('kind', pPlan.Kind);
    if pPlan.Refused then
    begin
      var R:= TJSONObject.Create;
      R.AddPair('code', MoveMemberRefusalCode(pPlan.Refusal));
      R.AddPair('reason', pPlan.Reason);
      if pHint <> '' then R.AddPair(AMBIG_HINT_FIELD, pHint);
      J.AddPair('refused', R);
    end;
    var UsesArr:= TJSONArray.Create;
    J.AddPair('uses_added', UsesArr);
    for var A in pPlan.UsesAdded do
    begin
      var U:= TJSONObject.Create;
      U.AddPair('file', A.FilePath);
      U.AddPair('section', A.Section);
      U.AddPair('unit', A.UnitName);
      UsesArr.AddElement(U);
    end;
    J.AddPair('edits', TJSONNumber.Create(Length(pPlan.Edits)));
    J.AddPair('applied', TJSONBool.Create(pApplied));
    J.AddPair('exit_code', TJSONNumber.Create(pExit));
    Result:= JsonDocText(J);
  finally
    J.Free;
  end;
end;

{ The refactor-preview/1 document of a plan, printed; returns its exit code. }
function EmitPlanPreview(const pPlan: TMoveMemberPlan; const pHint: string): Integer;
begin
  var P:= TRefactorPreview.Make('move-member', pPlan.Symbol, PreviewApplyCmdOfProcess);
  if pPlan.Refused then P.Refuse(MoveMemberRefusalCode(pPlan.Refusal), pPlan.Reason + (if pHint <> '' then ' (' + pHint + ')' else ''))
  else PreviewAddEdits(P, pPlan.Edits);
  Result:= EmitPreview(P);
end;

function RunMoveMember(const pStore: ISymbolStore; const pOpts: TMoveMemberRunOptions;
  const pWrite: TMoveMemberWriter): Integer;
begin
  var Plan: TMoveMemberPlan;
  if pOpts.ToClass <> '' then
  begin
    var CReq:= Default(TMoveClassMemberRequest);
    CReq.Symbol     := pOpts.Name;
    CReq.TargetClass:= pOpts.ToClass;
    CReq.Via        := pOpts.Via;
    CReq.Widen      := pOpts.Widen;
    CReq.Roots      := pOpts.Roots;
    Plan:= PlanMoveClassMember(pStore, CReq);
  end
  else
  begin
    var Req:= Default(TMoveMemberRequest);
    Req.Symbol    := pOpts.Name;
    Req.TargetUnit:= pOpts.ToUnit;
    Req.Roots     := pOpts.Roots;
    Plan:= PlanMoveMember(pStore, Req);
  end;
  var Hint: string:= if Plan.Refused then HintForRefusal(MoveMemberRefusalCode(Plan.Refusal), pOpts.Hint) else '';
  if pOpts.PreviewJson then Exit(EmitPlanPreview(Plan, Hint));
  var Applied:= False;
  Result:= if Plan.Refused then CExitRefused else CExitOk;
  if pOpts.Apply and not Plan.Refused and (Length(Plan.Edits) > 0) then
    case pWrite(Plan.Edits) of
      mmwWritten    : Applied:= True;
      mmwGateRefused: Result:= CExitGate;
      mmwNoProject  : Result:= CExitRefused;
    end;
  if pOpts.Json then
  begin
    Writeln(PlanToJson(Plan, Applied, Result, Hint));
    Exit;
  end;
  Writeln(RenderMoveMemberPlan(Plan));
  if Hint <> '' then Writeln('hint: ' + Hint);
  if Plan.Refused then Exit;
  if Applied then Writeln(Format('move-member: %s moved to %s, %d edit(s) written', [Plan.Symbol, if Plan.TargetClass <> '' then Plan.TargetClass else Plan.TargetUnit, Length(Plan.Edits)]))
  else if not pOpts.Apply then Writeln(Format('move-member: %d edit(s) planned -- pass --apply to write', [Length(Plan.Edits)]));
end;

end.
