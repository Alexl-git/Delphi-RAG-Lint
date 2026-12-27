unit DRagLint.CLI.ExtractSuperclass;

// ---------------------------------------------------------------------------
// The `extract-superclass` verb's run and its output; the plan itself is DRagLint.Refactor.ExtractSuperclass.
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.Core.Interfaces;

type
  /// <summary>What the `extract-superclass` command line asks for.</summary>
  TExtractSuperclassRunOptions = record
    /// <summary>--class: the class to pull members out of (unit.TFoo, or a bare name unique in the index).</summary>
    ClassRef: string;
    /// <summary>--name: the new base class, e.g. TFooBase.</summary>
    BaseName: string;
    /// <summary>--members: comma list of the members to pull up.</summary>
    Members: string;
    /// <summary>--base-unit (2.2): the NEW unit that takes the base class; '' = the class's own unit.</summary>
    BaseUnit: string;
    /// <summary>--apply: write the plan (through the compile gate unless NoCompileGate); False = --plan.</summary>
    Apply: Boolean;
    /// <summary>--preview-json: print the refactor-preview/1 document of the plan and write nothing.</summary>
    PreviewJson: Boolean;
    /// <summary>--project: the .dproj the gate builds (required with --apply unless NoCompileGate); also names the
    /// own roots a file must lie under.</summary>
    Project: string;
    /// <summary>--platform.</summary>
    Platform: string;
    /// <summary>--rsvars.</summary>
    RsVars: string;
    /// <summary>--build-timeout, seconds.</summary>
    BuildTimeout: string;
    /// <summary>--no-backup: write no .bak of the changed file.</summary>
    NoBackup: Boolean;
    /// <summary>--no-compile-gate: with --apply, write the plan without building the project.</summary>
    NoCompileGate: Boolean;
    /// <summary>--json: one JSON document (schema extract-superclass/1) instead of text.</summary>
    Json: Boolean;
  end;

/// <summary>Runs `extract-superclass`: plans the pull-up, then prints it, previews it, or applies it.</summary>
/// <param name="pStore">The project index (a SQLite store).</param>
/// <param name="pOpts">The command line.</param>
/// <returns>0 = plan printed, or applied (and built). 1 = the compile gate refused and rolled the write back.
/// 2 = refused (a named code: the planner's, stale-file, or outside-roots), a usage error, or a rollback that failed
/// (the file may be PARTLY changed).</returns>
/// <remarks>Refuses a class whose file lies outside the project's own roots whenever --project is given, so a
/// vendor or shared unit is never rewritten. --preview-json writes nothing and prints refactor-preview/1; its exit is
/// 0, or 2 when refused. 2.2 --base-unit: the new unit is created (and, with --project, registered in the .dpr and
/// .dproj) in the same all-or-nothing gate run; a new unit file that exists by --apply time refuses. Not thread-safe.</remarks>
function RunExtractSuperclass(const pStore: ISymbolStore; const pOpts: TExtractSuperclassRunOptions): Integer;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON,
  DRagLint.Project.OwnRoots, DRagLint.Storage.SQLite,
  DRagLint.Refactor.TextEdit, DRagLint.Refactor.Preview, DRagLint.Refactor.CompileGate,
  DRagLint.Refactor.VerbShape, DRagLint.Refactor.ExtractSuperclass;

const
  CSchema = 'extract-superclass/1';
  CVerb = 'extract-superclass';
  CExitOk = 0;
  CExitGateRolledBack = 1;
  CExitRefused = 2;
  CCodeOutsideRoots = 'outside-roots';
  CCodeNotApplicable = 'edits-not-applicable';
  CAsciiMax = $7F;

type
  /// <summary>The run's verdict: the plan plus the refusal the verb itself adds.</summary>
  TXsVerdict = record
    Plan: TExtractSuperclassPlan;
    Code: string;
    Reason: string;
    Applied: Boolean;
    Gate: TGateOutcome;
    Touched: Integer;
  end;

function SplitMembers(const pList: string): TArray<string>;
begin
  Result:= nil;
  for var S: string in pList.Split([',']) do
    if Trim(S) <> '' then Result:= Result + [Trim(S)];
end;

{ The new unit's bytes: 7-bit text as ASCII, anything else as UTF-8 with a BOM (the IDE's own choice). }
function UnitBytes(const pText: string): TBytes;
begin
  var Ascii:= True;
  for var Ch: Char in pText do
    if Ord(Ch) > CAsciiMax then Ascii:= False;
  Result:= if Ascii then TEncoding.ASCII.GetBytes(pText) else TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(pText);
end;

{ The planner's refusal, or the verb's own: a file outside the project's own roots. }
procedure Judge(var pV: TXsVerdict; const pOpts: TExtractSuperclassRunOptions);
begin
  pV.Code:= '';
  pV.Reason:= '';
  if pV.Plan.Refused then
  begin
    pV.Code:= ExtractSuperclassRefusalCode(pV.Plan.Refusal);
    pV.Reason:= pV.Plan.Reason;
    Exit;
  end;
  if (pOpts.Project <> '') and (Length(pV.Plan.Edits) > 0) then
  begin
    var Own:= TOwnRoots.Load(ExtractFilePath(ExpandFileName(pOpts.Project)));
    { the class's file first (the edits are sorted so), then any project file and the new unit }
    var Paths: TArray<string>:= [pV.Plan.Edits[0].FilePath];
    if pV.Plan.BaseUnitPath <> '' then Paths:= Paths + [pV.Plan.BaseUnitPath];
    for var P: string in Paths do
      if (pV.Code = '') and not Own.IsOurs(P) then
      begin
        pV.Code:= CCodeOutsideRoots;
        pV.Reason:= Format('%s lies outside the project''s own roots', [P]);
      end;
  end;
end;

{ Writes the plan: through the compile gate (the project builds before and after, a failure rolls the file back),
  or, with --no-compile-gate, as is. }
procedure Apply(const pStore: ISymbolStore; const pOpts: TExtractSuperclassRunOptions; var pV: TXsVerdict);
begin
  if (pV.Plan.BaseUnitText <> '') and TFile.Exists(pV.Plan.BaseUnitPath) then
  begin
    pV.Code:= CCodeNotApplicable;
    pV.Reason:= Format('%s exists now', [pV.Plan.BaseUnitPath]);
    Exit;
  end;
  if pOpts.NoCompileGate then
  begin
    pV.Touched:= TTextEditApplier.Apply(pV.Plan.Edits, not pOpts.NoBackup);
    pV.Applied:= pV.Touched > 0;
    if pV.Applied and (pV.Plan.BaseUnitText <> '') then
    begin
      TFile.WriteAllBytes(pV.Plan.BaseUnitPath, UnitBytes(pV.Plan.BaseUnitText));
      Inc(pV.Touched);
    end;
    if not pV.Applied then
    begin
      pV.Code:= CCodeNotApplicable;
      pV.Reason:= 'no edit could be applied';
    end;
    Exit;
  end;
  var Skipped: Integer;
  var Files:= TTextEditApplier.ApplyInMemory(pV.Plan.Edits, True, Skipped);
  var Bad:= (Length(Files) = 0) or (Skipped > 0);
  for var F in Files do
    if not F.Exists or (F.Applied = 0) then Bad:= True;
  if Bad then
  begin
    pV.Code:= CCodeNotApplicable;
    pV.Reason:= 'the plan''s edits do not apply to the files as they are on disk';
    Exit;
  end;
  var Args:= Default(TOneFileApplyArgs);
  Args.Verb:= CVerb;
  Args.HeaderTail:= Format('%s from %s', [pV.Plan.BaseName, pV.Plan.Target]);
  Args.Project:= pOpts.Project;
  Args.Platform:= pOpts.Platform;
  Args.RsVars:= pOpts.RsVars;
  Args.BuildTimeout:= pOpts.BuildTimeout;
  Args.NoBackup:= pOpts.NoBackup;
  Args.FilePath:= Files[0].Path;
  var Gated: TArray<TGateFile>:= nil;
  for var F in Files do
  begin
    var G: TGateFile;
    G.Path:= F.Path;
    G.Bytes:= F.Fmt.Encode(F.NewText, G.Path);
    Gated:= Gated + [G];
  end;
  var Created: TArray<TGateFile>:= nil;
  if pV.Plan.BaseUnitText <> '' then
  begin
    var G: TGateFile;
    G.Path:= pV.Plan.BaseUnitPath;
    G.Bytes:= UnitBytes(pV.Plan.BaseUnitText);
    Created:= [G];
  end;
  pV.Gate:= ApplyFilesThroughScratch((pStore as TSQLiteSymbolStore).GetConnection, Args, Gated, Created);
  pV.Applied:= pV.Gate.Applied;
  pV.Touched:= if pV.Applied then Length(Gated) + Length(Created) else 0;
  for var Line: string in GateMessageReport(pV.Gate) do Writeln(ErrOutput, Line);
end;

procedure PrintText(const pV: TXsVerdict; pApply: Boolean);
begin
  if pV.Code <> '' then
    Writeln(Format('%s: %s refused: %s -- %s', [CVerb, pV.Plan.Target, pV.Code, pV.Reason]))
  else
  begin
    Writeln(RenderExtractSuperclassPlan(pV.Plan));
    if not pApply then Writeln(CVerb + ': plan only; add --apply --project <X.dproj> to write');
  end;
  if pApply and (pV.Code = '') then
    if pV.Applied then Writeln(CVerb + ': applied; re-index the project')
    else Writeln(Format('%s: refused [%s]: %s', [CVerb, pV.Gate.Refusal, pV.Gate.Detail]));
end;

procedure PrintJson(const pV: TXsVerdict; pApply: Boolean);
begin
  var O:= TJSONObject.Create;
  try
    O.AddPair('schema', CSchema);
    O.AddPair('target', pV.Plan.Target);
    O.AddPair('base', pV.Plan.BaseName);
    O.AddPair('ancestor', pV.Plan.Ancestor);
    if pV.Plan.BaseUnit <> '' then
    begin
      O.AddPair('base_unit', pV.Plan.BaseUnit);
      O.AddPair('base_unit_path', pV.Plan.BaseUnitPath);
    end;
    var Pulled:= TJSONArray.Create;
    for var M: string in pV.Plan.Pulled do Pulled.Add(M);
    O.AddPair('pulled', Pulled);
    if pV.Code <> '' then
    begin
      var R:= TJSONObject.Create;
      R.AddPair('code', pV.Code);
      R.AddPair('reason', pV.Reason);
      O.AddPair('refused', R);
    end;
    O.AddPair('edits', TJSONNumber.Create(Length(pV.Plan.Edits)));
    O.AddPair('applied', TJSONBool.Create(pApply and pV.Applied));
    if pApply and (pV.Code = '') and not pV.Applied then
    begin
      var G:= TJSONObject.Create;
      G.AddPair('refusal', pV.Gate.Refusal);
      G.AddPair('detail', pV.Gate.Detail);
      O.AddPair('gate', G);
    end;
    Writeln(O.ToJSON);
  finally
    O.Free;
  end;
end;

{ The first thing wrong with the command line itself, '' when it is usable. }
function UsageProblem(const pStore: ISymbolStore; const pOpts: TExtractSuperclassRunOptions): string;
begin
  Result:= '';
  if pOpts.ClassRef = '' then Result:= CVerb + ' needs --class <name>'
  else if pOpts.BaseName = '' then Result:= CVerb + ' needs --name <TBase>'
  else if pOpts.Members = '' then Result:= CVerb + ' needs --members <a,b,c>'
  else if pOpts.Apply and not pOpts.NoCompileGate and (pOpts.Project = '') then
    Result:= CVerb + ' --apply needs --project <X.dproj>: the compile gate builds it'
  else if pStore is not TSQLiteSymbolStore then Result:= CVerb + ' needs a SQLite index';
end;

function RunExtractSuperclass(const pStore: ISymbolStore; const pOpts: TExtractSuperclassRunOptions): Integer;
begin
  var Problem:= UsageProblem(pStore, pOpts);
  if Problem <> '' then Exit(ReportVerbError(pOpts.Json, CSchema, Problem));
  var V:= Default(TXsVerdict);
  var Req:= Default(TExtractSuperclassRequest);
  Req.ClassName:= pOpts.ClassRef;
  Req.BaseName:= pOpts.BaseName;
  Req.Members:= SplitMembers(pOpts.Members);
  Req.BaseUnit:= pOpts.BaseUnit;
  if pOpts.BaseUnit <> '' then Req.Project:= pOpts.Project;
  V.Plan:= PlanExtractSuperclass(pStore, Req);
  Judge(V, pOpts);
  if pOpts.PreviewJson then
  begin
    var P:= TRefactorPreview.Make(CVerb, V.Plan.Target, PreviewApplyCmdOfProcess);
    if V.Code <> '' then P.Refuse(V.Code, V.Reason)
    else
    begin
      PreviewAddEdits(P, V.Plan.Edits);
      if V.Plan.BaseUnitText <> '' then PreviewAddCreate(P, V.Plan.BaseUnitPath, UnitBytes(V.Plan.BaseUnitText));
    end;
    Exit(EmitPreview(P));
  end;
  Result:= CExitOk;
  if V.Code <> '' then Result:= CExitRefused
  else if pOpts.Apply then
  begin
    Apply(pStore, pOpts, V);
    if V.Code <> '' then Result:= CExitRefused
    else if not V.Applied then Result:= if V.Gate.RollbackFailed then CExitRefused else CExitGateRolledBack;
  end;
  if pOpts.Json then PrintJson(V, pOpts.Apply) else PrintText(V, pOpts.Apply);
end;

end.