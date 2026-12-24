unit DLT.T2o1.ViewhostStage;

/// <summary>Twin of run_v160_viewhost_stage.ps1 (v160 VIEWHOST item 5): the viewer host ships. stage-engine.ps1, run as a real build runs it on a fake repo, copies the freshly built drag-lint-view.exe and WebView2Loader.dll beside the deployed drag-lint.exe and never downgrades a NEWER deployed host; the installer script and Build-Installer.ps1 ship and require both files; the repo loader is the x64 PE named in third_party\webview2\README.txt; the licence file exists; build_view_host.bat builds drag-lint-view.dproj Win64.</summary>
/// <remarks>Same checks and expectations as the runner (S1 x3, S2, S3 x2, S4 x2, S5-S7). The stage script runs in a pwsh child through TDLProcess (Job Object, hard timeout); the PE and hash checks are done in Delphi. The runner's -Repo = env DLTESTER_STAGE_REPO, -Work = env DLTESTER_TEMP. X1 (not in the runner): a drag-lint-view.exe process started outside the stage runs is still alive after them; the test stops it through its own handle, never by image name. 11 checks + X1 = 12 tests. Category t2o1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v160_viewhost_stage.ps1 twin.</summary>
  [TestFixture]
  [Category('t2o1')]
  TDLT2o1ViewhostStageTest = class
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
    procedure O1ViewhostStageCheck(const pId: string);
  end;

/// <summary>Runs every check of run_v160_viewhost_stage.ps1 and records it.</summary>
/// <param name="pRec">Recorder; owned by the caller.</param>
/// <param name="pRepo">Repository root the checks read (the runner's -Repo).</param>
/// <param name="pWork">The scratch folder of the run, set as soon as it exists; it is gone when the call ends, normally or not.</param>
/// <remarks>The file error of the RTL passes through when pRepo lacks a file the runner cannot do without, e.g. build\stage-engine.ps1.</remarks>
procedure RunViewhostStage(pRec: TC4Rec; const pRepo: string; out pWork: string);

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4e10.Common,
  DLT.TwinKit;

const
  PeOffsetPos = $3C;
  MachineX64 = $8664;
  NewerDays = 5;
  REPO_ENV = 'DLTESTER_STAGE_REPO';
  VIEW_EXE = 'drag-lint-view.exe';
  C_X1 = 'X1 control: a drag-lint-view.exe process the test did not start for staging survives both stage runs';

/// <summary>Runs stage-engine.ps1 of the fake repo against a deployed folder holding an OLD drag-lint.exe.</summary>
function Stage(pFx: TC4Fx; const pPwsh, pDep: string): Integer;
begin
  TFile.WriteAllText(TPath.Combine(pDep, 'drag-lint.exe'), 'OLD');
  var R: TDLProcResult:= TDLProcess.Run(pPwsh, ['-NoProfile', '-File', pFx.P('fakerepo\build\stage-engine.ps1'), '-FreshExe', pFx.P('fakerepo\src\cli\Win64\Debug\drag-lint.exe'),
    '-Target', TPath.Combine(pDep, 'drag-lint.exe')], pFx.Work);
  Result:= R.ExitCode;
end;

/// <summary>A file's text, or '' when it does not exist.</summary>
function TextOrEmpty(const pPath: string): string;
begin
  Result:= (if TFile.Exists(pPath) then TFile.ReadAllText(pPath) else '');
end;

/// <summary>Starts somebody else's viewer: a process whose image name is drag-lint-view.exe (a copy of ping.exe, no window) in its own folder.</summary>
function StartOutsideViewer(pFx: TC4Fx): TT4e10Bg;
begin
  var Dir: string:= pFx.P('outside');
  TDirectory.CreateDirectory(Dir);
  var Exe: string:= TPath.Combine(Dir, VIEW_EXE);
  TFile.Copy(TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\ping.exe'), Exe, True);
  Result:= TT4e10Bg.Create(Exe, ['-t', 'localhost'], Dir, pFx.P('outside.out.txt'));
end;

procedure RunViewhostStage(pRec: TC4Rec; const pRepo: string; out pWork: string);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t2ovhstage');
  pWork:= Fx.Work;
  var Other: TT4e10Bg:= nil;
  try
    Other:= StartOutsideViewer(Fx);
    var Pwsh: string:= FileSearch('pwsh.exe', GetEnvironmentVariable('PATH'));
    var Fake: string:= Fx.P('fakerepo');
    for var D: string in ['build', 'src\cli\Win64\Debug', 'src\tools\view-host\Win64\Debug', 'third_party\webview2\x64', 'dep', 'dep2'] do
      TDirectory.CreateDirectory(TPath.Combine(Fake, D));
    TFile.Copy(TPath.Combine(pRepo, 'build\stage-engine.ps1'), TPath.Combine(Fake, 'build\stage-engine.ps1'), True);
    TFile.WriteAllText(TPath.Combine(Fake, 'src\cli\Win64\Debug\drag-lint.exe'), 'NEW');
    TFile.WriteAllText(TPath.Combine(Fake, 'src\tools\view-host\Win64\Debug\drag-lint-view.exe'), 'VIEWNEW');
    TFile.WriteAllText(TPath.Combine(Fake, 'third_party\webview2\x64\WebView2Loader.dll'), 'LOADER');

    var Code: Integer:= Stage(Fx, Pwsh, TPath.Combine(Fake, 'dep'));
    var V: string:= TPath.Combine(Fake, 'dep\drag-lint-view.exe');
    var L: string:= TPath.Combine(Fake, 'dep\WebView2Loader.dll');
    pRec.Add('S1 stage-engine exit 0', Code = 0, 'code=' + IntToStr(Code) + ' pwsh=' + Pwsh);
    pRec.Add('S1 drag-lint-view.exe staged beside drag-lint.exe', TextOrEmpty(V) = 'VIEWNEW', 'got "' + TextOrEmpty(V) + '"');  // dl:ok string-equality-comparison@e938 -- REVIEWED 2026-12-23 PS26-03: the staged file must hold exactly this text, letter case included, as in the runner
    pRec.Add('S1 WebView2Loader.dll staged beside drag-lint.exe', TextOrEmpty(L) = 'LOADER', 'got "' + TextOrEmpty(L) + '"');  // dl:ok string-equality-comparison@4a2d -- REVIEWED 2026-12-23 PS26-03: the staged file must hold exactly this text, letter case included, as in the runner

    var V2: string:= TPath.Combine(Fake, 'dep2\drag-lint-view.exe');
    TFile.WriteAllText(V2, 'VIEWOLDBUTNEWER');
    TFile.SetLastWriteTimeUtc(V2, IncDay(TTimeZone.Local.ToUniversalTime(Now), NewerDays));
    Stage(Fx, Pwsh, TPath.Combine(Fake, 'dep2'));
    pRec.Add(C_X1, not Other.HasExited, 'outside viewer pid=' + Other.Pid.ToString);
    pRec.Add('S2 a newer deployed drag-lint-view.exe is not downgraded', TextOrEmpty(V2) = 'VIEWOLDBUTNEWER', 'got "' + TextOrEmpty(V2) + '"');  // dl:ok string-equality-comparison@c5fc -- REVIEWED 2026-12-23 PS26-03: the staged file must hold exactly this text, letter case included, as in the runner

    var Iss: string:= TFile.ReadAllText(TPath.Combine(pRepo, 'installer\drag-lint.iss'));  // dl:ok repeated-string-literal@3141 -- REVIEWED 2026-12-23 PS26-03: each twin names the installer script it checks itself; a shared constant would hide the path the check is about
    pRec.Add('S3 drag-lint.iss ships drag-lint-view.exe to {app}\bin (core)', TRegEx.IsMatch(Iss, '^Source: "\{#EngineDir\}\\drag-lint-view\.exe";\s+DestDir: "\{app\}\\bin"; Components: core', [roMultiLine]));
    pRec.Add('S3 drag-lint.iss ships WebView2Loader.dll to {app}\bin (core)', TRegEx.IsMatch(Iss, '^Source: "\{#EngineDir\}\\WebView2Loader\.dll";\s+DestDir: "\{app\}\\bin"; Components: core', [roMultiLine]));
    var Bi: string:= TFile.ReadAllText(TPath.Combine(pRepo, 'installer\Build-Installer.ps1'));
    pRec.Add('S4 Build-Installer requires drag-lint-view.exe and WebView2Loader.dll', Bi.Contains('"$EngineDir\drag-lint-view.exe"') and Bi.Contains('"$EngineDir\WebView2Loader.dll"'));
    pRec.Add('S4 Build-Installer checks the C runtime of drag-lint-view.exe', TRegEx.IsMatch(Bi, '\$binPe = @\([^)]*''drag-lint-view\.exe'''));

    var Dll: string:= TPath.Combine(pRepo, 'third_party\webview2\x64\WebView2Loader.dll');
    var Readme: string:= TPath.Combine(pRepo, 'third_party\webview2\README.txt');
    var Ok5: Boolean:= False;
    var D5: string:= 'missing';
    if TFile.Exists(Dll) and TFile.Exists(Readme) then
    begin
      var B: TBytes:= TFile.ReadAllBytes(Dll);
      var Pe: Integer:= PInteger(@B[PeOffsetPos])^;
      var Machine: Word:= PWord(@B[Pe + 4])^;
      var Hash: string:= UpperCase(TTwinKit.HashOf(Dll));
      var Rt: string:= TFile.ReadAllText(Readme);
      Ok5:= (Machine = MachineX64) and Rt.Contains(Hash) and Rt.Contains(IntToStr(Length(B)) + ' bytes');
      D5:= 'machine=0x' + IntToHex(Machine, 1) + ' len=' + IntToStr(Length(B)) + ' hash=' + Hash;
    end;
    pRec.Add('S5 the repo loader is x64 and matches README.txt (size + SHA-256)', Ok5, D5);
    pRec.Add('S6 installer\licenses\WebView2-LICENSE.txt exists', TFile.Exists(TPath.Combine(pRepo, 'installer\licenses\WebView2-LICENSE.txt')));
    var Bb: string:= TPath.Combine(pRepo, 'build\build_view_host.bat');
    pRec.Add('S7 build\build_view_host.bat builds drag-lint-view.dproj Win64', TFile.Exists(Bb) and TRegEx.IsMatch(TFile.ReadAllText(Bb), 'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 [^\r\n]*drag-lint-view\.dproj'));
  finally
    Other.Free;
    Fx.Free;
  end;
end;

procedure TDLT2o1ViewhostStageTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Repo: string:= GetEnvironmentVariable(REPO_ENV);
  if Repo = '' then
    Repo:= TDLPaths.RepoRoot;
  var Work: string;
  RunViewhostStage(FRec, Repo, Work);
end;

procedure TDLT2o1ViewhostStageTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2o1ViewhostStageTest.O1ViewhostStageCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('O1ViewhostStageCheck', ['S1 stage-engine exit 0', 'S1 drag-lint-view.exe staged beside drag-lint.exe', 'S1 WebView2Loader.dll staged beside drag-lint.exe',
    'S2 a newer deployed drag-lint-view.exe is not downgraded', 'S3 drag-lint.iss ships drag-lint-view.exe to {app}\bin (core)', 'S3 drag-lint.iss ships WebView2Loader.dll to {app}\bin (core)',
    'S4 Build-Installer requires drag-lint-view.exe and WebView2Loader.dll', 'S4 Build-Installer checks the C runtime of drag-lint-view.exe',
    'S5 the repo loader is x64 and matches README.txt (size + SHA-256)', 'S6 installer\licenses\WebView2-LICENSE.txt exists', 'S7 build\build_view_host.bat builds drag-lint-view.dproj Win64', C_X1]);
  TDUnitX.RegisterTestFixture(TDLT2o1ViewhostStageTest);

end.
