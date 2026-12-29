unit DLT.Ps2509.PipemodConformance;

/// <summary>Twin of run_pipemod_conformance.ps1 (1.67 lane PIPEMOD-CONF), out-of-process half: the SAME conformance check list (C-HELLO .. C-MEM) run by tests\pipemod\PipeModConformance.exe against each data module's exe, per kind.</summary>
/// <remarks>The runner's -InProc fake half is the twin DLT.Pipemod.Conformance (area pipemod). This twin covers the runner's exe mode: one test per kind (fake-exe, csv-exe, excel-exe, paradox-exe, firebird). Each kind builds the suite (tests\pipemod\build_pipemod_conformance.bat Win64) and the module (its build_*.bat) when the exe is not there yet (env DL_PS2509_REBUILD=1 rebuilds both, as the runner always did), runs the suite with --kind K --scratch S --results R --exe E, and passes only when the suite exits 0 AND at least the runner's floor of checks ran (a vacuous run fails): fake 130, csv 105, paradox 80, excel 66. A module exe can be replaced with env DL_PS2509_FAKE_EXE / _CSV_EXE / _EXCEL_EXE (the runner's -Exe). paradox needs an installed BDE (32-bit registry view) and builds the Win32 PdxTests helper; without BDE it SKIPs, as the runner (exit 77), and also while a foreign program uses the BDE (DLT.BdeGate). firebird has no fixture in the suite yet: SKIP, as the runner. Category ps2509.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_pipemod_conformance.ps1 twin, exe mode.</summary>
  [TestFixture]
  [Category('ps2509')]
  TDLPs2509PipemodConformanceTest = class
  strict private
    FRec: TC4Rec;
    FWork: string;
    FSuite: string;
    function BuildWith(const pBat, pArgs, pTag: string): Boolean;
    procedure RunKind(const pKind, pBatArgs, pPlatform: string; pFloor: Integer; const pWork: string; const pExtra: array of string);
    procedure RunParadox;
  public
    /// <summary>Builds the suite, runs every kind once and records the verdicts.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per kind.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2509PipemodConformanceCheck(const pId: string);
  end;

implementation

uses
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  Win.Registry,
  Winapi.Windows,
  DLT.Compiler,
  DLT.BdeGate,
  DLT.Ps2602b.Common,
  DLT.Process,
  DLT.Paths,
  DLT.Ps2602b.Common,
  DLT.WorkDir;

const
  ID_FAKE = 'fake-exe';
  ID_CSV = 'csv-exe';
  ID_EXCEL = 'excel-exe';
  ID_PARADOX = 'paradox-exe';
  ID_FIREBIRD = 'firebird';
  FLOOR_FAKE = 130;
  FLOOR_CSV = 105;
  FLOOR_PARADOX = 80;
  FLOOR_EXCEL = 66;
  SUITE_REL = 'tests\pipemod\bin\Win64\PipeModConformance.exe';
  SUITE_BAT_REL = 'tests\pipemod\build_pipemod_conformance.bat';
  MODULES_REL = 'src\tools\data-modules\';
  PDX_TAG = 'ps2509pdx';
  PDX_DIR_REL = 'tests\pipemod\fixtures\paradox';
  BDE_KEY = 'SOFTWARE\WOW6432Node\Borland\Database Engine';
  RSVARS = STUDIO_RSVARS;
  BUILD_MS = 900_000;
  SUITE_MS = 1_200_000;

/// <summary>The runner's Invoke-Bat: runs a build bat, true when BUILD_EXITCODE=0 and no compiler error line.</summary>
function TDLPs2509PipemodConformanceTest.BuildWith(const pBat, pArgs, pTag: string): Boolean;
begin
  var Wrapper: string:= TPath.Combine(FWork, 'build-' + pTag + '.bat');
  var Log: string:= TPath.Combine(FWork, 'build-' + pTag + '.log');
  TFile.WriteAllText(Wrapper, '@echo off'#13#10'call "' + pBat + '" ' + pArgs + ' > "' + Log + '" 2>&1'#13#10, TEncoding.ASCII);
  TDLProcess.Run('cmd.exe', ['/c', Wrapper], '', BUILD_MS);
  var Text: string:= if TFile.Exists(Log) then TFile.ReadAllText(Log) else '';
  Result:= Text.Contains('BUILD_EXITCODE=0') and not TRegEx.IsMatch(Text, '\[dcc\w*\] Error|: error |Fatal: | Error: ', [roIgnoreCase]);
end;

procedure TDLPs2509PipemodConformanceTest.RunKind(const pKind, pBatArgs, pPlatform: string; pFloor: Integer; const pWork: string; const pExtra: array of string);
begin
  var Exe: string:= GetEnvironmentVariable('DL_PS2509_' + pKind.ToUpper + '_EXE');
  var Rebuild: Boolean:= GetEnvironmentVariable('DL_PS2509_REBUILD') = '1';
  var Id: string:= pKind + '-exe';
  if Exe = '' then
  begin
    Exe:= TDLPaths.Repo(MODULES_REL + pKind + '\' + pPlatform + '\Debug\dl-data-' + pKind + '.exe');
    var Built: Boolean:= True;
    if Rebuild or not TFile.Exists(Exe) then
    begin
      Built:= BuildWith(TDLPaths.Repo(MODULES_REL + pKind + '\build_' + pKind + '.bat'), pBatArgs, pKind);
    end;
    if not Built then
    begin
      FRec.Add(Id, False, 'FAIL build of dl-data-' + pKind + ' (' + pPlatform + ')');
      Exit;
    end;
  end;
  if not TFile.Exists(Exe) then
  begin
    FRec.Add(Id, False, 'no module exe at ' + Exe);
    Exit;
  end;
  var Scratch: string:= TPath.Combine(pWork, 'scratch-' + pKind);
  var Results: string:= TPath.Combine(FWork, 'results.tsv');
  var Args: TArray<string>:= ['--kind', pKind, '--scratch', Scratch, '--results', Results, '--exe', Exe];
  for var E: string in pExtra do
  begin
    Args:= Args + [E];
  end;
  var R: TDLProcResult:= TDLProcess.Run(FSuite, Args, '', SUITE_MS);
  var Ran: Integer:= 0;
  var Summary: string:= '';
  var Fails: TArray<string>:= nil;
  for var Line: string in R.StdOut.Split([#10]) do
  begin
    var L: string:= Line.TrimRight([#13]);
    if L.StartsWith('SUMMARY ') then
    begin
      Summary:= L;
    end;
    if L.StartsWith('FAIL') then
    begin
      Fails:= Fails + [L];
    end;
  end;
  var M: TMatch:= TRegEx.Match(Summary, ' run=(\d+)');
  if M.Success then
  begin
    Ran:= StrToInt(M.Groups[1].Value);
  end;
  FRec.Add(Id, (R.ExitCode = 0) and (Ran >= pFloor) and (Ran > 0),
    'suite exit ' + IntToStr(R.ExitCode) + ', ' + IntToStr(Ran) + ' check(s) run (floor ' + IntToStr(pFloor) + ') ' + Summary + ' ' + string.Join(' | ', Fails) + ' ' + R.StdErr);
end;

procedure TDLPs2509PipemodConformanceTest.RunParadox;
begin
  var Reg: TRegistry:= TRegistry.Create(KEY_READ);
  try
    Reg.RootKey:= HKEY_LOCAL_MACHINE;
    if not Reg.KeyExists(BDE_KEY) then
    begin
      FRec.Add(ID_PARADOX, True, 'SKIP: no BDE installed (Borland\Database Engine, 32-bit registry view)');
      Exit;
    end;
  finally
    Reg.Free;
  end;
  var Why: string;
  var Gate: IBdeGate:= TDLBdeGate.Enter(Why);
  if not Assigned(Gate) then
  begin
    FRec.Add(ID_PARADOX, True, Why);
    Exit;
  end;
  var PdxDir: string:= TDLPaths.Repo(PDX_DIR_REL);
  var Helper: string:= TPath.Combine(PdxDir, 'bin\Win32\PdxTests.exe');
  var Ok: Boolean:= True;
  if (GetEnvironmentVariable('DL_PS2509_REBUILD') = '1') or not TFile.Exists(Helper) then
  begin
    Ok:= BuildWith(TPath.Combine(PdxDir, 'build_pdx_tests.bat'), '', 'pdxtests');
  end;
  if not Ok then
  begin
    FRec.Add(ID_PARADOX, False, 'FAIL build of PdxTests.exe');
    Exit;
  end;
  var Work: string:= NewShortWork(PDX_TAG);
  try
    RunKind('paradox', '', 'Win32', FLOOR_PARADOX, Work, ['--pdx-source', TPath.Combine(PdxDir, 'tables'), '--pdx-helper', Helper]);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLPs2509PipemodConformanceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FWork:= NewShortWork('ps2509conf'); { the BDE makes no net file in a deep folder }
  FSuite:= TDLPaths.Repo(SUITE_REL);
  var Ok: Boolean:= True;
  if (GetEnvironmentVariable('DL_PS2509_REBUILD') = '1') or not TFile.Exists(FSuite) then
  begin
    Ok:= BuildWith(TDLPaths.Repo(SUITE_BAT_REL), 'Win64', 'suite');
  end;
  if not Ok or not TFile.Exists(FSuite) then
  begin
    for var Id: string in [ID_FAKE, ID_CSV, ID_EXCEL, ID_PARADOX] do
    begin
      FRec.Add(Id, False, 'FAIL build of PipeModConformance (' + FSuite + ')');
    end;
    FRec.Add(ID_FIREBIRD, True, 'SKIP: no fixture descriptor / module for kind firebird in this suite yet (its lane adds them; FB4 needed at run time)');
    Exit;
  end;
  RunKind('fake', 'Win64', 'Win64', FLOOR_FAKE, FWork, []);
  RunKind('csv', '', 'Win64', FLOOR_CSV, FWork, []);
  RunKind('excel', '', 'Win64', FLOOR_EXCEL, FWork, []);
  RunParadox;
  FRec.Add(ID_FIREBIRD, True, 'SKIP: no fixture descriptor / module for kind firebird in this suite yet (its lane adds them; FB4 needed at run time)');
end;

procedure TDLPs2509PipemodConformanceTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLPs2509PipemodConformanceTest.TPs2509PipemodConformanceCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2509PipemodConformanceCheck', [ID_FAKE, ID_CSV, ID_EXCEL, ID_PARADOX, ID_FIREBIRD]);
  TDUnitX.RegisterTestFixture(TDLPs2509PipemodConformanceTest);

end.
