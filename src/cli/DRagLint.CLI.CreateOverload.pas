unit DRagLint.CLI.CreateOverload;

// ---------------------------------------------------------------------------
// The `create-overload` verb's run and its output (2.1 F15); the planner is DRagLint.Refactor.CreateOverload, the
// compile gate that --apply goes through is handed in by DRagLint.CLI (ApplyEditsGated).
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.Core.Interfaces,
  DRagLint.Refactor.TextEdit;

const
  /// <summary>The schema id of the `--json` document.</summary>
  CREATE_OVERLOAD_SCHEMA = 'create-overload/1';

type
  /// <summary>What the `create-overload` command line asks for.</summary>
  TCreateOverloadRunOptions = record
    /// <summary>--name: the routine, qualified (unit.class.method or unit.routine), a suffix /N picks the overload with N parameters.</summary>
    Name: string;
    /// <summary>--signature: the new overload's parameter list as declared, without parentheses; '' = no parameters.</summary>
    Signature: string;
    /// <summary>--body-args: the values the new body passes, one per parameter of the existing routine, comma separated.</summary>
    BodyArgs: string;
    /// <summary>The folders the plan may edit; empty = no bound.</summary>
    Roots: TArray<string>;
    /// <summary>--line: a line of the routine, for an overload; 0 = not given.</summary>
    Line: Integer;
    /// <summary>The search path of the project; empty when no project is known.</summary>
    SearchPath: TArray<string>;
    /// <summary>--apply: write the plan (through the callback); False = --plan.</summary>
    Apply: Boolean;
    /// <summary>--json: print a create-overload/1 document instead of the text plan.</summary>
    Json: Boolean;
    /// <summary>--preview-json: print refactor-preview/1 of what --apply would write, write nothing.</summary>
    PreviewJson: Boolean;
    /// <summary>2.5 AMBIGHINT25: the re-index hint (LibraryHintFor) printed under an ambiguity refusal; '' = none.</summary>
    Hint: string;
  end;

  /// <summary>Writes a plan's edits (the compile gate); True when they are written and, when gated, the project builds.</summary>
  TCreateOverloadApplyFunc = reference to function(const pEdits: TArray<TTextEdit>): Boolean;

/// <summary>Runs `create-overload`: plans, prints the plan, its JSON or the preview, and with Apply writes it.</summary>
/// <param name="pOpts">The command line.</param>
/// <param name="pStore">The project index.</param>
/// <param name="pLib">The platform library that proves conversion calls; nil = only the project index.</param>
/// <param name="pApply">Called with the plan's edits when pOpts.Apply and the plan is not refused.</param>
/// <returns>0 = plan printed, or applied. 1 = the apply was refused or rolled back by the gate (pApply returned False).
/// 2 = the plan is refused (the code is printed); exit 2 for a refused --preview-json as well.</returns>
/// <remarks>Reads the index and the source files; writes only through pApply. Not thread-safe.</remarks>
function RunCreateOverload(const pOpts: TCreateOverloadRunOptions; const pStore, pLib: ISymbolStore;
  const pApply: TCreateOverloadApplyFunc): Integer;

implementation

uses
  System.SysUtils, System.JSON, System.Generics.Collections,
  DRagLint.Refactor.CreateOverload, DRagLint.Refactor.Preview, DRagLint.CLI.AmbigHint;

const
  EXIT_APPLY_REFUSED = 1;
  EXIT_PLAN_REFUSED = 2;
  VERB = 'create-overload';

{ Splits a --body-args text into one value per parameter of the existing routine: values are trimmed; a comma inside parentheses,
  brackets or a string literal does not separate (`A,Abs(B, 2)` is two values); an empty entry stays (the new parameter of the same
  name: `,1` is two values); '' is no values. Pure. }
function SplitBodyArgs(const pText: string): TArray<string>;
begin
  Result:= nil;
  if Trim(pText) = '' then Exit;
  var Depth:= 0;
  var InStr:= False;
  var Start:= 1;
  for var I:= 1 to Length(pText) do
  begin
    var C:= pText[I];
    if C = '''' then InStr:= not InStr
    else if not InStr then
    begin
      if CharInSet(C, ['(', '[']) then Inc(Depth)
      else if CharInSet(C, [')', ']']) then Dec(Depth)
      else if (C = ',') and (Depth = 0) then
      begin
        Result:= Result + [Trim(Copy(pText, Start, I - Start))];
        Start:= I + 1;
      end;
    end;
  end;
  Result:= Result + [Trim(Copy(pText, Start, Length(pText) - Start + 1))];
end;

{ The plan as the create-overload/1 document. }
function PlanJson(const pPlan: TCreateOverloadPlan; pApplied, pApplyTried: Boolean; const pHint: string): string;
begin
  var O:= TJSONObject.Create;
  try
    O.AddPair('schema', CREATE_OVERLOAD_SCHEMA);
    O.AddPair('target', pPlan.Target);
    if pPlan.Refused then
    begin
      var R:= TJSONObject.Create;
      R.AddPair('code', CreateOverloadRefusalCode(pPlan.Refusal));
      R.AddPair('reason', pPlan.Reason);
      if pHint <> '' then R.AddPair(AMBIG_HINT_FIELD, pHint);
      O.AddPair('refused', R);
    end
    else
    begin
      O.AddPair('existing', pPlan.Existing);
      O.AddPair('new', pPlan.NewList);
      O.AddPair('body_call', pPlan.BodyCall);
    end;
    O.AddPair('edits', TJSONNumber.Create(Length(pPlan.Edits)));
    O.AddPair('call_sites', TJSONNumber.Create(Length(pPlan.CallSites)));
    if pPlan.NotSeen <> nil then
    begin
      var NotSeen:= TJSONArray.Create;
      O.AddPair('not_seen', NotSeen);
      for var Line: string in pPlan.NotSeen do NotSeen.Add(Line);
    end;
    if pApplyTried then O.AddPair('applied', TJSONBool.Create(pApplied));
    Result:= O.ToJSON;
  finally
    O.Free;
  end;
end;

function RunCreateOverload(const pOpts: TCreateOverloadRunOptions; const pStore, pLib: ISymbolStore;
  const pApply: TCreateOverloadApplyFunc): Integer;
begin
  var Req:= Default(TCreateOverloadRequest);
  Req.Target:= pOpts.Name;
  Req.NewParams:= pOpts.Signature;
  Req.Args:= SplitBodyArgs(pOpts.BodyArgs);
  Req.Roots:= pOpts.Roots;
  Req.Line:= pOpts.Line;
  Req.SearchPath:= pOpts.SearchPath;
  Req.LibraryStore:= pLib;
  var Plan:= PlanCreateOverload(pStore, Req);
  var Hint: string:= if Plan.Refused then HintForRefusal(CreateOverloadRefusalCode(Plan.Refusal), pOpts.Hint) else '';
  if pOpts.PreviewJson then
  begin
    var P:= TRefactorPreview.Make(VERB, pOpts.Name, PreviewApplyCmdOfProcess);
    if Plan.Refused then P.Refuse(CreateOverloadRefusalCode(Plan.Refusal), Plan.Reason + (if Hint <> '' then ' (' + Hint + ')' else ''))
    else PreviewAddEdits(P, Plan.Edits);
    Exit(EmitPreview(P));
  end;
  Result:= if Plan.Refused then EXIT_PLAN_REFUSED else 0;
  var Applied:= False;
  var Tried:= (not Plan.Refused) and pOpts.Apply;
  if Tried then
  begin
    Applied:= pApply(Plan.Edits);
    if not Applied then Result:= EXIT_APPLY_REFUSED;
  end;
  if pOpts.Json then Writeln(PlanJson(Plan, Applied, Tried, Hint))
  else if Plan.Refused then
  begin
    Writeln(Format('%s: refused %s: %s', [VERB, CreateOverloadRefusalCode(Plan.Refusal), Plan.Reason]));
    if Hint <> '' then Writeln('hint: ' + Hint);
  end
  else if Tried then
  begin
    for var Line: string in Plan.NotSeen do Writeln('not seen: ' + Line);
    if Applied then Writeln(Format('%s: applied %s beside %s. Reindex the project.', [VERB, Plan.NewList, Plan.Existing]))
    else Writeln(Format('%s: not applied (the compile gate refused or rolled back; see above).', [VERB]));
  end
  else
  begin
    Write(RenderCreateOverloadPlan(Plan));
    Writeln;
    Writeln(Format('%s: --plan writes nothing; --apply writes %d edit(s) through the compile gate.', [VERB, Length(Plan.Edits)]));
  end;
end;

end.
