unit DLT.T4fS10.V167ManifestSafe;

/// <summary>Twin of run_v167_MANIFEST_SAFE.ps1: 1.67 MANIFEST-SAFE -- the highest-precedence manifest wins WHOLE, sections are never merged across manifests. A local .drag-lint.json that declares "indexes" replaces the exe-side sections (`index --all`, `impact --all-projects`, `resolve-dbs --platform`), keeps the per-key inheritance of settings.*, is announced by ONE stderr note, and is named by `manifest where`.</summary>
/// <remarks>Twin of run_v167_MANIFEST_SAFE.ps1, check for check (24 checks, loop-free). Everything runs on a COPY of the private engine (drag-lint.exe + its DLLs, never a drag-lint.json of the source folder) in a scratch folder; APPDATA / LOCALAPPDATA are pointed into it and DRAGLINT_MANIFEST / DRAGLINT_LAYOUT / DRAGLINT_EXE are removed around every call (the process environment is saved and restored). Every manifest is written here and every db / outDir lies under the scratch folder; nothing real is read or written.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_MANIFEST_SAFE.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10V167ManifestSafeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ManifestSafeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.Math,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common;

const
  EnvNames: array[0..4] of string = ('APPDATA', 'LOCALAPPDATA', 'DRAGLINT_LAYOUT', 'DRAGLINT_EXE', 'DRAGLINT_MANIFEST');
  UnitTemplate = 'unit %0:s;'#13#10#13#10'interface'#13#10#13#10'procedure P%0:s;'#13#10#13#10'implementation'#13#10#13#10'procedure P%0:s;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;

type
  { One engine call: stdout, stderr, exit code. }
  TInvoke = record
    Out, Err: string;
    Code: Integer;
  end;

  { The runner's Invoke-DL context. }
  TRunCtx = record
    EngExe, AppData, LocalAppData: string;
    { Invoke-DL: the engine copy with the private environment. }
    function Invoke(const pCwd: string; const pArgs: array of string; const pExplicit: string): TInvoke;
  end;

  { The runner's Get-PlanSections result. }
  TPlan = record
    Names: string;
    Json: TJSONValue;
    R: TInvoke;
  end;

function J(const pPath: string): string;
begin
  Result:= pPath.Replace('\', '\\');
end;

function Section(const pName, pRoot: string; const pDb: string = ''): string;
begin
  Result:= '{"name":"' + pName + '","include":["' + J(pRoot) + '"]';
  if pDb <> '' then Result:= Result + ',"db":"' + J(pDb) + '"';
  Result:= Result + '}';
end;

procedure WriteText(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFileDir(pPath));
  TFile.WriteAllText(pPath, pText.Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.ASCII);
end;

function TRunCtx.Invoke(const pCwd: string; const pArgs: array of string; const pExplicit: string): TInvoke;
begin
  var Old: array[0..4] of string;
  for var I: Integer:= 0 to High(EnvNames) do Old[I]:= GetEnvironmentVariable(EnvNames[I]);
  try
    SetEnvironmentVariable('APPDATA', PChar(AppData));
    SetEnvironmentVariable('LOCALAPPDATA', PChar(LocalAppData));
    SetEnvironmentVariable('DRAGLINT_LAYOUT', nil);
    SetEnvironmentVariable('DRAGLINT_EXE', nil);
    if pExplicit <> '' then SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(pExplicit)) else SetEnvironmentVariable('DRAGLINT_MANIFEST', nil);
    var R: TDLProcResult:= TDLProcess.Run(EngExe, pArgs, pCwd);
    Result.Out:= R.StdOut;
    Result.Err:= R.StdErr;
    Result.Code:= R.ExitCode;
  finally
    for var I: Integer:= 0 to High(EnvNames) do
      SetEnvironmentVariable(PChar(EnvNames[I]), (if Old[I] = '' then nil else PChar(Old[I])));
  end;
end;

{ Get-PlanSections: `index --all --dry-run --json`; the section names (or <no json>) and the parsed document (caller frees). }
function PlanSections(var pCtx: TRunCtx; const pCwd, pExplicit: string): TPlan;
begin
  Result.R:= pCtx.Invoke(pCwd, ['index', '--all', '--dry-run', '--json'], pExplicit);
  Result.Json:= TJSONObject.ParseJSONValue(Result.R.Out);
  Result.Names:= '<no json>';
  if Result.Json is TJSONObject then
  begin
    Result.Names:= '';
    var Secs: TJSONValue:= TJSONObject(Result.Json).GetValue('sections');
    if Secs is TJSONArray then
      for var S: TJSONValue in TJSONArray(Secs) do
        if S is TJSONObject then
          Result.Names:= Result.Names + (if Result.Names = '' then '' else ',') + TJSONObject(S).GetValue('name').Value;
  end
  else
  begin
    Result.Json.Free;
    Result.Json:= nil;
  end;
end;

function Setting(pJson: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if pJson is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pJson).FindValue('settings.' + pKey);
    if V <> nil then Result:= V.Value;
  end;
end;

{ `manifest where --json` -> .local (nil when absent); the caller does not own it. }
function LocalOf(pDoc: TJSONValue): TJSONObject;
begin
  Result:= nil;
  if pDoc is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pDoc).GetValue('local');
    if V is TJSONObject then Result:= TJSONObject(V);
  end;
end;

function PathOfLocal(pLoc: TJSONObject): string;
begin
  Result:= pLoc.GetValue('path').Value;
end;

function IndexesOfLocal(pLoc: TJSONObject): string;
begin
  Result:= (if pLoc.GetValue('indexes') is TJSONTrue then 'true' else (if pLoc.GetValue('indexes') is TJSONFalse then 'false' else '?'));
end;

function FileCount(const pDir, pPattern: string): Integer;
begin
  Result:= (if TDirectory.Exists(pDir) then Length(TDirectory.GetFiles(pDir, pPattern, TSearchOption.soAllDirectories)) else 0);
end;

procedure TDLT4fS10V167ManifestSafeTest.SetupFixture;  // dl:ok cyclomatic-complexity@ebae -- REVIEWED 2026-12-09 DTEST4F: one transcribed runner script (one sequential setup, one recorded check per runner label); splitting it would separate the checks from the state they read
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fS10-mansafe');
  try
    var Work: string:= Fx.Work;
    // the runner's FATAL guards: a .drag-lint.json above the work dir would change the answers
    var Up: string:= ExtractFileDir(Work);
    while (Up <> '') and not SameText(ExtractFileDir(Up), Up) do
    begin
      if TFile.Exists(TPath.Combine(Up, '.drag-lint.json')) then raise EInOutError.Create('a .drag-lint.json above the work dir: ' + Up);
      Up:= ExtractFileDir(Up);
    end;
    var Ctx: TRunCtx;
    var Eng: string:= TPath.Combine(Work, 'engine');
    Ctx.AppData:= TPath.Combine(Work, 'appdata');
    Ctx.LocalAppData:= TPath.Combine(Work, 'localappdata');
    TDirectory.CreateDirectory(Eng);
    TDirectory.CreateDirectory(Ctx.AppData);
    TDirectory.CreateDirectory(Ctx.LocalAppData);
    var SrcDir: string:= ExtractFileDir(TT3.Exe);
    for var F: string in TDirectory.GetFiles(SrcDir) do
      if SameText(ExtractFileName(F), 'drag-lint.exe') or SameText(ExtractFileExt(F), '.dll') then
        TFile.Copy(F, TPath.Combine(Eng, ExtractFileName(F)), True);
    Ctx.EngExe:= TPath.Combine(Eng, 'drag-lint.exe');

    for var N: string in ['UGlobal', 'ULocal', 'UExplicit'] do
      WriteText(TPath.Combine(Work, 'src\' + N + '\' + N + '.pas'), Format(UnitTemplate, [N]));
    var GOut: string:= TPath.Combine(Work, 'gout');
    var GDb: string:= TPath.Combine(GOut, 'GlobalA.sqlite');
    var EDb: string:= TPath.Combine(Work, 'eout\ExplicitC.sqlite');
    var GlobalPath: string:= TPath.Combine(Eng, 'drag-lint.json');
    var ExplicitPath: string:= TPath.Combine(Work, 'explicit\drag-lint.json');
    WriteText(GlobalPath, '{"settings":{"sizeGuardMB":777},"indexes":{"outDir":"' + J(GOut) + '","exclude":["**\\gexcl\\**"],"sections":[' +
      Section('GlobalA', TPath.Combine(Work, 'src\UGlobal'), GDb) + ']}}');
    WriteText(ExplicitPath, '{"indexes":{"sections":[' + Section('ExplicitC', TPath.Combine(Work, 'src\UExplicit'), EDb) + ']}}');
    var Fx1: string:= TPath.Combine(Work, 'fx');
    var LocalPath: string:= TPath.Combine(Fx1, '.drag-lint.json');
    WriteText(LocalPath, '{"settings":{"maxJobs":3},"indexes":{"sections":[' + Section('LocalB', TPath.Combine(Work, 'src\ULocal')) + ']}}');
    var Plain: string:= TPath.Combine(Work, 'plain');
    TDirectory.CreateDirectory(Plain);
    var Defaults: string:= TPath.Combine(Work, 'defaults');
    WriteText(TPath.Combine(Defaults, '.drag-lint.json'), '{"settings":{"maxJobs":2}}');

    // Setup
    var R: TInvoke:= Ctx.Invoke(Plain, ['manifest', 'where', '--json'], '');
    FRec.Add('setup: manifest where names the work-folder drag-lint.json', ContainsText(R.Out, J(GlobalPath)), R.Out);

    // Positive controls
    var P: TPlan:= PlanSections(Ctx, Plain, '');
    FRec.Add('P1 no local file: the exe-side sections are used', P.Names = 'GlobalA', 'got=''' + P.Names + ''' err=' + P.R.Err);
    P.Json.Free;
    P:= PlanSections(Ctx, Defaults, '');
    FRec.Add('P2 local file WITHOUT "indexes" (CLI defaults only) shadows nothing', P.Names = 'GlobalA', 'got=''' + P.Names + '''');
    FRec.Add('P2 ... and prints no shadow notice', not ContainsText(P.R.Err, 'replaces'), P.R.Err);
    P.Json.Free;
    P:= PlanSections(Ctx, Plain, ExplicitPath);
    FRec.Add('P3 explicit manifest beats the exe-side one', P.Names = 'ExplicitC', 'got=''' + P.Names + '''');
    P.Json.Free;

    // S: a local manifest with its own sections replaces the exe-side one WHOLE
    P:= PlanSections(Ctx, Fx1, '');
    FRec.Add('S1 index --all --dry-run: the local sections ONLY', P.Names = 'LocalB', 'got=''' + P.Names + '''');
    var LocalDb: string:= '';
    if P.Json is TJSONObject then
    begin
      var Secs: TJSONValue:= TJSONObject(P.Json).GetValue('sections');
      if Secs is TJSONArray then
        for var S: TJSONValue in TJSONArray(Secs) do
          if (S is TJSONObject) and (TJSONObject(S).GetValue('name').Value = 'LocalB') and (LocalDb = '') then
            LocalDb:= TJSONObject(S).GetValue('db').Value;
    end;
    FRec.Add('S2 a local section without db does not inherit the exe-side outDir', (LocalDb <> '') and not StartsText(GOut, LocalDb), 'db=''' + LocalDb + '''');
    FRec.Add('S3 designed key inheritance kept: settings.sizeGuardMB from the exe-side file', (P.Json <> nil) and (Setting(P.Json, 'sizeGuardMB') = '777'), 'got=''' + Setting(P.Json, 'sizeGuardMB') + '''');
    FRec.Add('S3 ... and the local settings.maxJobs wins', (P.Json <> nil) and (Setting(P.Json, 'maxJobs') = '3'), 'got=''' + Setting(P.Json, 'maxJobs') + '''');
    FRec.Add('S4 one stderr notice names the local file and the file it replaces', ContainsText(P.R.Err, LocalPath) and ContainsText(P.R.Err, GlobalPath), P.R.Err);
    P.Json.Free;
    P:= PlanSections(Ctx, Fx1, ExplicitPath);
    FRec.Add('S5 local beats an explicit manifest too (sections never merged)', P.Names = 'LocalB', 'got=''' + P.Names + '''');
    P.Json.Free;

    // W: the other verbs that walk sections
    R:= Ctx.Invoke(Fx1, ['impact', '--qname', 'ULocal.PULocal', '--all-projects', '--format', 'json'], '');
    var Names: string:= '<no json>';
    var Doc: TJSONValue:= TJSONObject.ParseJSONValue(R.Out);
    try
      if Doc is TJSONObject then
      begin
        Names:= '';
        var Secs: TJSONValue:= TJSONObject(Doc).GetValue('sections');
        if Secs is TJSONArray then
          for var S: TJSONValue in TJSONArray(Secs) do
            if S is TJSONObject then Names:= Names + (if Names = '' then '' else ',') + TJSONObject(S).GetValue('name').Value;
      end;
    finally
      Doc.Free;
    end;
    FRec.Add('W1 impact --all-projects asks the local sections only', Names = 'LocalB', 'got=''' + Names + ''' err=' + R.Err);
    R:= Ctx.Invoke(Fx1, ['resolve-dbs', '--platform', 'win64'], '');
    FRec.Add('W2 resolve-dbs --platform never names an exe-side section', not ContainsText(R.Out + R.Err, 'GlobalA'), R.Out + R.Err);

    // F: follow-ups
    var Fx2: string:= TPath.Combine(Work, 'fx2');
    WriteText(TPath.Combine(Fx2, '.drag-lint.json'), '{"indexes":{"sections":[' + Section('LocalD', TPath.Combine(Work, 'src\ULocal'), TPath.Combine(Work, 'out2\LocalD.sqlite')) + ',' +
      Section('LocalE', TPath.Combine(Work, 'src\UExplicit'), TPath.Combine(Work, 'out2\LocalE.sqlite')) + ']}}');
    R:= Ctx.Invoke(Fx2, ['index', '--all', '--jobs', '2'], '');
    var Notes: Integer:= TRegEx.Matches(R.Err, 'drag-lint: note: .* replaces ').Count;
    FRec.Add('F1 index --all --jobs 2: the shadow note prints ONCE (parent only, not per worker)', (R.Code = 0) and (Notes = 1), 'exit=' + IntToStr(R.Code) + ' notes=' + IntToStr(Notes));
    FRec.Add('F1 ... and both workers indexed their section', TFile.Exists(TPath.Combine(Work, 'out2\LocalD.sqlite')) and TFile.Exists(TPath.Combine(Work, 'out2\LocalE.sqlite')));
    R:= Ctx.Invoke(Plain, ['selftest', 'manifest-merge'], '');
    FRec.Add('F2 selftest manifest-merge runs TManifestIO.Load (local indexes -> its sections only)',
      (R.Code = 0) and TRegEx.IsMatch(R.Out, 'MERGE-OK', [roIgnoreCase]) and TRegEx.IsMatch(R.Out, 'sections=Extra\b', [roIgnoreCase]), R.Out + ' ' + R.Err);
    R:= Ctx.Invoke(Fx1, ['manifest', 'where', '--json'], '');
    var Dw: TJSONValue:= TJSONObject.ParseJSONValue(R.Out);
    var Loc: TJSONObject:= LocalOf(Dw);
    FRec.Add('F3 manifest where --json names the local file that replaces the indexes block', (Loc <> nil) and SameText(PathOfLocal(Loc), LocalPath) and (IndexesOfLocal(Loc) = 'true'), R.Out);
    Dw.Free;
    R:= Ctx.Invoke(Defaults, ['manifest', 'where', '--json'], '');
    Dw:= TJSONObject.ParseJSONValue(R.Out);
    Loc:= LocalOf(Dw);
    FRec.Add('F3 ... a local file WITHOUT indexes is shown as settings-only', (Loc <> nil) and SameText(PathOfLocal(Loc), TPath.Combine(Defaults, '.drag-lint.json')) and (IndexesOfLocal(Loc) = 'false'), R.Out);
    Dw.Free;
    R:= Ctx.Invoke(Plain, ['manifest', 'where', '--json'], '');
    Dw:= TJSONObject.ParseJSONValue(R.Out);
    Loc:= LocalOf(Dw);
    FRec.Add('F3 ... no local file: local.path is empty', (Loc <> nil) and (PathOfLocal(Loc) = ''), R.Out);
    Dw.Free;
    R:= Ctx.Invoke(Fx1, ['manifest', 'where'], '');
    FRec.Add('F3 ... and the text form has a local: line naming it', TRegEx.IsMatch(R.Out, '^local:\s+' + TRegEx.Escape(LocalPath), [roMultiLine, roIgnoreCase]), R.Out);

    // R: a real index --all from the fixture folder
    R:= Ctx.Invoke(Fx1, ['index', '--all', '--jobs', '1'], '');
    var Tail: string:= (if R.Code = 0 then '' else R.Err.Substring(Max(0, R.Err.Length - 600)));  // dl:ok large-magic-number@b1f0, magic-literal@b1f0 -- REVIEWED 2026-12-09 DTEST4F: the runner own wait or limit, transcribed 1:1 for parity; REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    FRec.Add('R1 index --all exits 0', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + Tail);
    FRec.Add('R2 the exe-side section was NOT indexed (no GlobalA DB anywhere)', not TFile.Exists(GDb) and (FileCount(Work, 'GlobalA.sqlite') = 0), 'found=' + BoolToStr(TFile.Exists(GDb), True));
    FRec.Add('R3 nothing was written under the exe-side outDir', not TDirectory.Exists(GOut) or (FileCount(GOut, '*') = 0), GOut);
    FRec.Add('R4 the local section WAS indexed', (LocalDb <> '') and TFile.Exists(LocalDb), 'db=''' + LocalDb + '''');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fS10V167ManifestSafeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10V167ManifestSafeTest.T1ManifestSafeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ManifestSafeCheck', ['setup: manifest where names the work-folder drag-lint.json', 'P1 no local file: the exe-side sections are used',
    'P2 local file WITHOUT "indexes" (CLI defaults only) shadows nothing', 'P2 ... and prints no shadow notice', 'P3 explicit manifest beats the exe-side one',
    'S1 index --all --dry-run: the local sections ONLY', 'S2 a local section without db does not inherit the exe-side outDir',
    'S3 designed key inheritance kept: settings.sizeGuardMB from the exe-side file', 'S3 ... and the local settings.maxJobs wins',
    'S4 one stderr notice names the local file and the file it replaces', 'S5 local beats an explicit manifest too (sections never merged)',
    'W1 impact --all-projects asks the local sections only', 'W2 resolve-dbs --platform never names an exe-side section',
    'F1 index --all --jobs 2: the shadow note prints ONCE (parent only, not per worker)', 'F1 ... and both workers indexed their section',
    'F2 selftest manifest-merge runs TManifestIO.Load (local indexes -> its sections only)', 'F3 manifest where --json names the local file that replaces the indexes block',
    'F3 ... a local file WITHOUT indexes is shown as settings-only', 'F3 ... no local file: local.path is empty', 'F3 ... and the text form has a local: line naming it',
    'R1 index --all exits 0', 'R2 the exe-side section was NOT indexed (no GlobalA DB anywhere)', 'R3 nothing was written under the exe-side outDir', 'R4 the local section WAS indexed']);
  TDUnitX.RegisterTestFixture(TDLT4fS10V167ManifestSafeTest);

end.
