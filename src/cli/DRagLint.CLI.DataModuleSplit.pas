unit DRagLint.CLI.DataModuleSplit;

{ drag-lint 2.2 D09 -- `datamodule split <module> --part N`: the preview and the apply of one part of a split plan.

    drag-lint datamodule split <module> --part N --preview-json --project <x.dproj> [--db <project.sqlite>] [--threshold N]
    drag-lint datamodule split <module> --part N --apply --project <x.dproj> [--db <project.sqlite>] [--threshold N]
      [--plan-hash <h>] [--no-backup] [--rsvars <path>] [--platform win32|win64] [--json]

  The plan itself (--plan) stays in DRagLint.CLI.DataModule; the edit set, its refactor-preview/1 document and its gated
  write are DRagLint.Refactor.DmSplitApply (D08). This unit is the command line around them: the preview prints the
  document and writes nothing, the apply builds the project, writes the files, builds again and rolls everything back
  when the second build fails (the compile gate). Spec: docs\wiki\datamodule-split.md. }

interface

uses
  DRagLint.Refactor.DmSplit;

type
  /// <summary>What `datamodule split <module> --part N` was asked for (everything the verb parsed except the module).</summary>
  TSplitPartOptions = record
    /// <summary>The project index (--db, or the one of --project): the edit set is made from it.</summary>
    Db: string;
    /// <summary>--project: the .dproj the gate builds and the split registers the new unit in; its .dpr lies beside it.</summary>
    Project: string;
    /// <summary>--part: the part to move, 1-based, as the plan numbers it.</summary>
    Part: Integer;
    /// <summary>--threshold, or DMSPLIT_DEFAULT_THRESHOLD.</summary>
    Threshold: Double;
    /// <summary>--plan-hash: the hash `--plan --json` printed for the plan that was reviewed; '' = not checked.</summary>
    PlanHash: string;
    /// <summary>--apply: write (through the compile gate); False = --preview-json.</summary>
    Apply: Boolean;
    /// <summary>--no-backup: no `.BCK&lt;n&gt;` copies and no recovery.txt.</summary>
    NoBackup: Boolean;
    /// <summary>--rsvars: the rsvars.bat the gate calls; '' = the Studio the registry names.</summary>
    RsVars: string;
    /// <summary>--platform: win32 / win64; '' = Win64.</summary>
    Platform: string;
    /// <summary>--json: the apply's result as one JSON document (the preview is always JSON).</summary>
    Json: Boolean;
  end;

/// <summary>Runs the preview or the apply of one part of the split of pPlan's module.</summary>
/// <param name="pOpts">The command line (see TSplitPartOptions).</param>
/// <param name="pPlan">The plan the verb made of the module (names the module).</param>
/// <returns>Preview: 0 = a preview that can be applied, 2 = refused (the document names the code). Apply: 0 = applied and the
/// project builds; 1 = the compile gate refused and left the tree as it was; 2 = a named refusal (nothing written), or a
/// rollback that failed (the tree may be PARTLY changed: read recovery.txt).</returns>
/// <remarks>The preview writes nothing; its apply_cmd is the typed command line with --preview-json replaced by --apply
/// and the plan hash added, so running it applies exactly what the document shows. Not thread-safe (stdout, the gate's
/// globals); reads ParamStr for the apply_cmd.</remarks>
function RunSplitPart(const pOpts: TSplitPartOptions; const pPlan: TDmSplitPlan): Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.JsonFile, { JsonDocText }
  System.SysUtils, System.JSON,
  DRagLint.Refactor.CompileGate, DRagLint.Refactor.DmSplitApply, DRagLint.Refactor.Preview, DRagLint.Refactor.VerbShape;

const
  CVerb = 'datamodule split --apply';
  CSchema = 'datamodule-split/1';
  CExitOk = 0;
  CExitGate = 1;
  CExitRefused = 2;
  CPlanHashFlag = '--plan-hash';

{ The request of pOpts for the plan's module. }
function RequestOf(const pOpts: TSplitPartOptions; const pPlan: TDmSplitPlan): TDmSplitApplyRequest;
begin
  Result:= Default(TDmSplitApplyRequest);
  Result.Db:= pOpts.Db;
  Result.Project:= pOpts.Project;
  Result.Module:= pPlan.Module;
  Result.Part:= pOpts.Part;
  Result.Threshold:= pOpts.Threshold;
  Result.PlanHash:= pOpts.PlanHash;
end;

{ The typed command line as the apply: --preview-json becomes --apply, the hash of the plan this edit set was made from
  is added when the user typed none, so a plan that changed in between refuses stale-plan. }
function ApplyCmdOf(const pEdits: TDmSplitEditSet; const pTypedHash: string): string;
begin
  var Args: TArray<string>:= nil;
  for var I: Integer:= 1 to ParamCount do Args:= Args + [ParamStr(I)];
  if pTypedHash = '' then Args:= Args + [CPlanHashFlag, DmSplitPlanHash(pEdits.Plan)];
  Result:= PreviewApplyCmd(ParamStr(0), Args);
end;

function RunPreview(const pOpts: TSplitPartOptions; const pPlan: TDmSplitPlan): Integer;
begin
  var E: TDmSplitEditSet:= DmSplitApplyEdits(RequestOf(pOpts, pPlan));
  var P: TRefactorPreview:= DmSplitApplyPreview(E, ApplyCmdOf(E, pOpts.PlanHash));
  Result:= EmitPreview(P);
end;

{ The result of an apply as one document: refused (code, reason) or gate (refusal, detail) when not applied. }
procedure WriteJson(const pEdits: TDmSplitEditSet; const pOutcome: TGateOutcome; pRefused: Boolean);
begin
  var O: TJSONObject:= TJSONObject.Create;
  try
    O.AddPair('schema', CSchema);
    O.AddPair('module', pEdits.Plan.Module);
    O.AddPair('part', TJSONNumber.Create(pEdits.Part.Index));
    O.AddPair('new_module', pEdits.NewModule);
    O.AddPair('new_unit', pEdits.NewUnit);
    O.AddPair('applied', TJSONBool.Create(pOutcome.Applied));
    if pRefused then
    begin
      var R: TJSONObject:= TJSONObject.Create;
      R.AddPair('code', pEdits.Refusals[0].Code);
      R.AddPair('reason', pEdits.RefusalText);
      O.AddPair('refused', R);
    end
    else if not pOutcome.Applied then
    begin
      var G: TJSONObject:= TJSONObject.Create;
      G.AddPair('refusal', pOutcome.Refusal);
      G.AddPair('detail', pOutcome.Detail);
      G.AddPair('rolled_back', TJSONBool.Create(pOutcome.RolledBack));
      O.AddPair('gate', G);
    end;
    Writeln(JsonDocText(O));
  finally
    O.Free;
  end;
end;

{ The text of an apply: what was written, or why not. }
procedure WriteText(const pEdits: TDmSplitEditSet; const pOutcome: TGateOutcome; pRefused: Boolean);
begin
  if pRefused then
    Writeln(Format('%s: %s part %d refused:' + sLineBreak + '%s', [CVerb, pEdits.Plan.Module, pEdits.Part.Index,
      pEdits.RefusalText.Replace(#10, sLineBreak)]))
  else if pOutcome.Applied then
  begin
    Writeln(Format('%s: %s part %d -> %s (unit %s); the project builds before and after', [CVerb, pEdits.Plan.Module,
      pEdits.Part.Index, pEdits.NewModule, ExtractFileName(pEdits.NewUnit)]));
    for var F: TGateFile in pEdits.NewFiles do Writeln('  created ' + F.Path);
    for var F: TGateFile in pEdits.Files do Writeln('  changed ' + F.Path);
    Writeln(CVerb + ': applied; re-index the project');
  end
  else
  begin
    Writeln(Format('%s: refused [%s]: %s', [CVerb, pOutcome.Refusal, pOutcome.Detail]));
    if pOutcome.RollbackFailed then Writeln(CVerb + ': the rollback failed; the tree may be PARTLY changed: read recovery.txt');
  end;
end;

function RunApply(const pOpts: TSplitPartOptions; const pPlan: TDmSplitPlan): Integer;
begin
  var E: TDmSplitEditSet:= DmSplitApplyEdits(RequestOf(pOpts, pPlan));
  var O: TGateOutcome:= Default(TGateOutcome);
  var Refused: Boolean:= not E.Ok;
  if not Refused then
  begin
    var G: TGateRequest:= Default(TGateRequest);
    G.Project:= ExpandFileName(pOpts.Project);
    G.Platform:= pOpts.Platform;
    G.NoBackup:= pOpts.NoBackup;
    if pOpts.RsVars <> '' then G.RsVars:= ExpandFileName(pOpts.RsVars);
    G.LogDir:= FreshScratchName('_build');
    O:= DmSplitApplyGated(E, G);
    for var Line: string in GateMessageReport(O) do Writeln(ErrOutput, Line);
    CleanGateScratch(G.LogDir); { after the report: a message may name a file in the scratch, which then stays }
  end;
  if pOpts.Json then WriteJson(E, O, Refused) else WriteText(E, O, Refused);
  if Refused or O.RollbackFailed then Result:= CExitRefused
  else if O.Applied then Result:= CExitOk
  else Result:= CExitGate;
end;

function RunSplitPart(const pOpts: TSplitPartOptions; const pPlan: TDmSplitPlan): Integer;
begin
  Result:= if pOpts.Apply then RunApply(pOpts, pPlan) else RunPreview(pOpts, pPlan);
end;

end.
