unit DRagLint.CLI.RenameUnit;

{ `drag-lint rename --kind unit` (2.13, lane RENUNIT314): the command line of DRagLint.Refactor.RenameUnit. }

interface

uses
  DRagLint.Core.Interfaces,
  DRagLint.CLI.Common;

/// <summary>rename --kind unit --name OldUnit | --in OldUnit.pas --to NewUnit --project X.dproj: shows the whole change, and writes it with --apply.</summary>
/// <param name="pArgs">The parsed command line.</param>
/// <param name="pProject">The .dproj of the primary project; '' = none was given.</param>
/// <param name="pLibraries">The platform library indexes that the plan may read.</param>
/// <returns>0 shown or written; 1 the compile gate took the change back; 2 refused, or the command line is wrong.</returns>
/// <remarks>A run without --apply writes nothing and reindexes nothing.</remarks>
function DoRenameUnit(const pArgs: TArgs; const pProject: string; const pLibraries: TArray<ISymbolStore>): Integer;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.CLI.LintRun,
  DRagLint.Refactor.CompileGate,
  DRagLint.Refactor.Preview,
  DRagLint.Refactor.RenameProof,
  DRagLint.Refactor.RenameUnit;

const
  VERB = 'rename';
  EXIT_GATE = 1;
  EXIT_REFUSED = 2;
  CANNOT = 'ERROR: cannot rename -- ';

{ A refusal before there is a plan. }
function Refused(const pArgs: TArgs; const pCode, pReason: string): Integer;
begin
  if pArgs.PreviewJson then Exit(EmitRefusedPreview(VERB, pArgs.Name + pArgs.InFile, pCode, pReason));
  Writeln(CANNOT + 'refused [' + pCode + ']: ' + pReason);
  Result:= EXIT_REFUSED;
end;

function PlanOf(const pArgs: TArgs; const pProject: string; const pLibraries: TArray<ISymbolStore>; pWrites: Boolean): TUnitRenamePlan;
begin
  var Request:= Default(TUnitRenameRequest);
  Request.ExeDir:= ExtractFilePath(ParamStr(0));
  Request.Platform:= pArgs.CheckPlatform;
  Request.PrimaryDb:= pArgs.DbPath;
  Request.PrimaryProject:= pProject;
  Request.UnitName:= pArgs.Name;
  Request.UnitFile:= pArgs.InFile;
  Request.NewName:= pArgs.RenameTo;
  Request.AlsoProjects:= pArgs.AlsoProjects;
  Request.Libraries:= pLibraries;
  if pWrites then
    Request.Reindex:= function(pOwner, pDb: string): Boolean
      begin
        Result:= ReindexOwnerProject(pOwner, pDb, VERB, pArgs.LibraryDbs);
      end;
  Result:= PlanUnitRename(Request);
end;

function WriteUnitRename(const pArgs: TArgs; const pProject: string; const pPlan: TUnitRenamePlan): Integer;
begin
  var Options:= Default(TRenameGateOptions);
  Options.Project:= pProject;
  Options.Platform:= pArgs.CheckPlatform;
  Options.RsVars:= pArgs.CycleRsVars;
  Options.BuildTimeoutSecs:= StrToIntDef(pArgs.CycleBuildTimeout, 0);
  var Done:= ApplyUnitRename(pPlan, Options);
  for var Line in GateMessageReport(Done.Gate) do Writeln(ErrOutput, Line);
  if not Done.Gate.Applied then
  begin
    var Why:= 'refused [' + Done.Gate.Refusal + ']: ' + Done.Gate.Detail;
    if pArgs.AsJson then Writeln(UnitRenameJson(pPlan, False, Why)) else Writeln(CANNOT + Why);
    Exit(if Done.Gate.RollbackFailed then EXIT_REFUSED else EXIT_GATE);
  end;
  Result:= 0;
  if pArgs.AsJson then
  begin
    Writeln(UnitRenameJson(pPlan, True));
    Exit;
  end;
  Writeln(UnitRenameText(pPlan));
  Writeln(Format('Applied: unit %s is %s now: %d place(s), %d file(s), %d of them renamed; the compile gate built %d project(s) before and after.',
    [pPlan.OldName, pPlan.NewName, Length(pPlan.Places), Length(Done.Files), Length(pPlan.Moves), Length(pPlan.Projects)]));
  Writeln('Undo: drag-lint undo-change --in "' + pPlan.Moves[0].NewPath + '"');
  Writeln('The index still has the old name: drag-lint index --project <X.dproj> --db <db> for each project.');
end;

function DoRenameUnit(const pArgs: TArgs; const pProject: string; const pLibraries: TArray<ISymbolStore>): Integer; // dl:ok too-many-exit-points@cb9b -- one Exit per answer of a verb, read top to bottom
begin
  if ((pArgs.Name = '') = (pArgs.InFile = '')) or (pArgs.RenameTo = '') then
  begin
    Writeln('ERROR: rename --kind unit needs --name <Unit> or --in <Unit.pas>, --to <NewUnit> and --project <X.dproj>');
    Exit(EXIT_REFUSED);
  end;
  if pProject = '' then Exit(Refused(pArgs, CRefuseNoProject, 'a unit is renamed in a project: pass --project <X.dproj>'));
  for var Path in [pProject] + pArgs.AlsoProjects do
    if not TFile.Exists(Path) then Exit(Refused(pArgs, CRefuseNoProject, Path + ' does not exist'));
  if (pArgs.DbPath <> '') and not TFile.Exists(pArgs.DbPath) then
  begin
    Writeln('Database not found: ' + pArgs.DbPath);
    Exit(EXIT_REFUSED);
  end;
  var IsPlanOnly:= pArgs.Plan or pArgs.PreviewJson or not pArgs.Apply;
  if not IsPlanOnly and pArgs.NoCompile then
    Exit(Refused(pArgs, CRefuseNoCompile, '--no-compile is for a preview; every write passes the compile gate'));
  if pArgs.VerifyEdits then
    Exit(Refused(pArgs, 'verify-edits', '--verify-edits and --verify-strict check edits in files that keep their names; a rename of a unit is proved by the two builds'));
  var Plan:= PlanOf(pArgs, pProject, pLibraries, not IsPlanOnly);
  if pArgs.PreviewJson then Exit(EmitPreview(UnitRenamePreview(Plan, PreviewApplyCmdOfProcess)));
  var IsRefused:= Plan.Refusals <> nil;
  if not IsPlanOnly and not IsRefused then Exit(WriteUnitRename(pArgs, pProject, Plan));
  Result:= if IsRefused and not pArgs.Plan then EXIT_REFUSED else 0;
  if pArgs.AsJson then
  begin
    Writeln(UnitRenameJson(Plan));
    Exit;
  end;
  Writeln(UnitRenameText(Plan));
  if IsRefused then
    Writeln(CANNOT + Format('nothing written: %d reason(s) against it, listed above.', [Length(Plan.Refusals)]))
  else
    Writeln(Format('Dry run: %d place(s), %d file(s) to rename. Pass --apply to write.', [Length(Plan.Places), Length(Plan.Moves)]));
end;

end.
