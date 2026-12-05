unit DLT.T2o1.ViewhostStage;

/// <summary>Twin of run_v160_viewhost_stage.ps1 (v160 VIEWHOST item 5): the viewer host ships. stage-engine.ps1, run as a real build runs it on a fake repo, copies the freshly built drag-lint-view.exe and WebView2Loader.dll beside the deployed drag-lint.exe and never downgrades a NEWER deployed host; the installer script and Build-Installer.ps1 ship and require both files; the repo loader is the x64 PE named in third_party\webview2\README.txt; the licence file exists; build_view_host.bat builds drag-lint-view.dproj Win64.</summary>
/// <remarks>Same checks and expectations as the runner (S1 x3, S2, S3 x2, S4 x2, S5-S7). The stage script runs in a pwsh child through TDLProcess (Job Object, hard timeout); the PE and hash checks are done in Delphi. Category t2o1.</remarks>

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

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit;

const
  PeOffsetPos = $3C;
  MachineX64 = $8664;
  NewerDays = 5;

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

procedure TDLT2o1ViewhostStageTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2ovhstage');
  try
    var Pwsh: string:= FileSearch('pwsh.exe', GetEnvironmentVariable('PATH'));
    var Fake: string:= Fx.P('fakerepo');
    for var D: string in ['build', 'src\cli\Win64\Debug', 'src\tools\view-host\Win64\Debug', 'third_party\webview2\x64', 'dep', 'dep2'] do
      TDirectory.CreateDirectory(TPath.Combine(Fake, D));
    TFile.Copy(TDLPaths.Repo('build\stage-engine.ps1'), TPath.Combine(Fake, 'build\stage-engine.ps1'), True);
    TFile.WriteAllText(TPath.Combine(Fake, 'src\cli\Win64\Debug\drag-lint.exe'), 'NEW');
    TFile.WriteAllText(TPath.Combine(Fake, 'src\tools\view-host\Win64\Debug\drag-lint-view.exe'), 'VIEWNEW');
    TFile.WriteAllText(TPath.Combine(Fake, 'third_party\webview2\x64\WebView2Loader.dll'), 'LOADER');

    var Code: Integer:= Stage(Fx, Pwsh, TPath.Combine(Fake, 'dep'));
    var V: string:= TPath.Combine(Fake, 'dep\drag-lint-view.exe');
    var L: string:= TPath.Combine(Fake, 'dep\WebView2Loader.dll');
    FRec.Add('S1 stage-engine exit 0', Code = 0, 'code=' + IntToStr(Code) + ' pwsh=' + Pwsh);
    FRec.Add('S1 drag-lint-view.exe staged beside drag-lint.exe', TextOrEmpty(V) = 'VIEWNEW', 'got "' + TextOrEmpty(V) + '"');
    FRec.Add('S1 WebView2Loader.dll staged beside drag-lint.exe', TextOrEmpty(L) = 'LOADER', 'got "' + TextOrEmpty(L) + '"');

    var V2: string:= TPath.Combine(Fake, 'dep2\drag-lint-view.exe');
    TFile.WriteAllText(V2, 'VIEWOLDBUTNEWER');
    TFile.SetLastWriteTimeUtc(V2, IncDay(TTimeZone.Local.ToUniversalTime(Now), NewerDays));
    Stage(Fx, Pwsh, TPath.Combine(Fake, 'dep2'));
    FRec.Add('S2 a newer deployed drag-lint-view.exe is not downgraded', TextOrEmpty(V2) = 'VIEWOLDBUTNEWER', 'got "' + TextOrEmpty(V2) + '"');

    var Iss: string:= TFile.ReadAllText(TDLPaths.Repo('installer\drag-lint.iss'));
    FRec.Add('S3 drag-lint.iss ships drag-lint-view.exe to {app}\bin (core)', TRegEx.IsMatch(Iss, '^Source: "\{#EngineDir\}\\drag-lint-view\.exe";\s+DestDir: "\{app\}\\bin"; Components: core', [roMultiLine]), '');
    FRec.Add('S3 drag-lint.iss ships WebView2Loader.dll to {app}\bin (core)', TRegEx.IsMatch(Iss, '^Source: "\{#EngineDir\}\\WebView2Loader\.dll";\s+DestDir: "\{app\}\\bin"; Components: core', [roMultiLine]), '');
    var Bi: string:= TFile.ReadAllText(TDLPaths.Repo('installer\Build-Installer.ps1'));
    FRec.Add('S4 Build-Installer requires drag-lint-view.exe and WebView2Loader.dll', Bi.Contains('"$EngineDir\drag-lint-view.exe"') and Bi.Contains('"$EngineDir\WebView2Loader.dll"'), '');
    FRec.Add('S4 Build-Installer checks the C runtime of drag-lint-view.exe', TRegEx.IsMatch(Bi, '\$binPe = @\([^)]*''drag-lint-view\.exe'''), '');

    var Dll: string:= TDLPaths.Repo('third_party\webview2\x64\WebView2Loader.dll');
    var Readme: string:= TDLPaths.Repo('third_party\webview2\README.txt');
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
    FRec.Add('S5 the repo loader is x64 and matches README.txt (size + SHA-256)', Ok5, D5);
    FRec.Add('S6 installer\licenses\WebView2-LICENSE.txt exists', TFile.Exists(TDLPaths.Repo('installer\licenses\WebView2-LICENSE.txt')), '');
    var Bb: string:= TDLPaths.Repo('build\build_view_host.bat');
    FRec.Add('S7 build\build_view_host.bat builds drag-lint-view.dproj Win64', TFile.Exists(Bb) and TRegEx.IsMatch(TFile.ReadAllText(Bb), 'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 [^\r\n]*drag-lint-view\.dproj'), '');
  finally
    Fx.Free;
  end;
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
    'S5 the repo loader is x64 and matches README.txt (size + SHA-256)', 'S6 installer\licenses\WebView2-LICENSE.txt exists', 'S7 build\build_view_host.bat builds drag-lint-view.dproj Win64']);
  TDUnitX.RegisterTestFixture(TDLT2o1ViewhostStageTest);

end.
