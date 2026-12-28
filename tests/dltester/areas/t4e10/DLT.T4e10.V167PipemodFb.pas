unit DLT.T4e10.V167PipemodFb;

/// <summary>Twin of run_v167_PIPEMOD_fb.ps1: lane v167 PIPEMOD-FB (SPEC-PIPEMOD 8.1, 10): builds dl-data-firebird.exe and tests\pipemod\firebird\PipeModFirebirdTests.dpr, runs the tests on a PRIVATE embedded Firebird 4, and holds the control lines, the PASS count (25) and "no module process outlives the tests".</summary>
/// <remarks>FIXDCC: both builds are the repo bats through TT4eDcc.RunRepoBat (machine-wide gate, repo mutex). The embedded Firebird is TT4eDcc.FirebirdEmbed in a scratch folder; none installed -> the runner's exit 77 SKIP (here every check after the builds passes as SKIP). The runner's -SkipBuild switch is not twinned. 19 checks -> 19 tests. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_PIPEMOD_fb.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V167PipemodFbTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10PipemodFbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e10.Common;

const
  EXPECTED_PASS = 25;
  RUN_TIMEOUT_MS = 900000;
  BUILD_ERR_RX = '\[dcc\w*\] Error|: error |Fatal: | Error: ';
  BAT_MODULE = 'src\tools\data-modules\firebird\build_firebird.bat';
  BAT_TESTS = 'tests\pipemod\firebird\build_pipemod_fb_tests.bat';
  EXE_MODULE = 'src\tools\data-modules\firebird\Win64\Debug\dl-data-firebird.exe';
  EXE_TESTS = 'tests\pipemod\firebird\PipeModFirebirdTests.exe';
  C_B1 = 'dl-data-firebird.exe builds';
  C_B2 = 'PipeModFirebirdTests.exe builds';
  C_EXES = 'both exes exist';
  C_NOSKIP = 'no section was skipped although Firebird 4 and the module are here';
  C_SUM = 'a SUMMARY line exists (the runner did not crash)';
  C_FAIL0 = 'exit 0 and fail=0 in the SUMMARY line';
  CONTROLS: array[0..10] of string = ('PASS F8a ', 'PASS F8b ', 'PASS F8c ', 'PASS F9 ', 'PASS F10b ', 'PASS F13 ', 'PASS T1 ', 'PASS T2 ',
    'PASS T3 ', 'PASS T5 ', 'PASS T4 POSITIVE CONTROL');
  C_COUNT = 'at least 25 PASS lines';
  C_LEFT = 'no dl-data-firebird process outlived the tests';

function Ids: TArray<string>;
begin
  Result:= [C_B1, C_B2, C_EXES, C_NOSKIP, C_SUM, C_FAIL0];
  for var C: string in CONTROLS do
    Result:= Result + ['control line: ' + C.Trim];
  Result:= Result + [C_COUNT, C_LEFT];
end;

procedure TDLT4e10V167PipemodFbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('t4e10pmfb');
  var Mine: TArray<string>:= Ids;
  try
    try
      if not TT4eDcc.Available then
      begin
        for var S: string in Mine do
          FRec.Add(S, True, 'SKIP: no rsvars');
        Exit;
      end;
      var B1: TDLProcResult:= TT4eDcc.RunRepoBat(TDLPaths.Repo(BAT_MODULE), []);
      var Ok1: Boolean:= TT4eDcc.BuildOk(B1.Both, ['BUILD_EXITCODE=0'], BUILD_ERR_RX);
      FRec.Add(C_B1, Ok1, TT4e10.Tail(B1.Both, 4));  // dl:ok magic-literal@ea3a -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      var B2: TDLProcResult:= TT4eDcc.RunRepoBat(TDLPaths.Repo(BAT_TESTS), []);
      var Ok2: Boolean:= TT4eDcc.BuildOk(B2.Both, ['BUILD_EXITCODE=0'], BUILD_ERR_RX);
      FRec.Add(C_B2, Ok2, TT4e10.Tail(B2.Both, 4));  // dl:ok magic-literal@d9a2 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      if not (Ok1 and Ok2) then
      begin
        TT4e10.NotReached(FRec, Mine, FRec.Count, 'a build failed');
        Exit;
      end;
      var Module: string:= TDLPaths.Repo(EXE_MODULE);
      var Bin: string:= TDLPaths.Repo(EXE_TESTS);
      var Have: Boolean:= TFile.Exists(Module) and TFile.Exists(Bin);
      FRec.Add(C_EXES, Have, Module + ' ' + Bin);
      if not Have then
      begin
        TT4e10.NotReached(FRec, Mine, FRec.Count, 'exe missing');
        Exit;
      end;
      var Embed: string:= TT4eDcc.FirebirdEmbed(Fx.P('fb'));
      if Embed = '' then
      begin
        for var K: Integer:= FRec.Count to High(Mine) do
          FRec.Add(Mine[K], True, 'SKIP: no Firebird 4 on this machine (runner exit 77)');
        Exit;
      end;
      var SavedFb: string:= GetEnvironmentVariable('FIREBIRD');
      var SavedEmbed: string:= GetEnvironmentVariable('DL_TEST_FB_EMBED');
      var SavedMod: string:= GetEnvironmentVariable('DL_TEST_FB_MODULE');
      { the engine gives a module 5 s for its first frame, and a full machine needs longer to start one }
      FRec.Timed('PIPEMOD-FB',
      procedure(pRec: TC4Rec)
      begin
      var R: TDLProcResult;
      try
        TT4e10.SetEnv('DL_TEST_FB_EMBED', Embed);
        TT4e10.SetEnv('FIREBIRD', Embed);
        TT4e10.SetEnv('DL_TEST_FB_MODULE', Module);
        R:= TDLProcess.Run(Bin, [], Fx.Work, RUN_TIMEOUT_MS);
      finally
        TT4e10.SetEnv('FIREBIRD', SavedFb);
        TT4e10.SetEnv('DL_TEST_FB_EMBED', SavedEmbed);
        TT4e10.SetEnv('DL_TEST_FB_MODULE', SavedMod);
      end;
      var Lines: TArray<string>:= TT4e10.Lines(R.Both);
      var Skips: Integer:= 0;
      var Passes: Integer:= 0;
      var Sum: string:= '';
      var Red: string:= '';
      for var L: string in Lines do
      begin
        if L.StartsWith('SKIP') then
          Inc(Skips);
        if L.StartsWith('PASS ') then
          Inc(Passes);
        if L.StartsWith('FAIL ') then
          Red:= Red + ' | ' + L;  // dl:ok concat-in-loop@0000 -- REVIEWED 2026-12-27 TESTS311: a handful of lines of one test program
        if L.StartsWith('SUMMARY ') then
          Sum:= L;
      end;
      pRec.Add(C_NOSKIP, Skips = 0, 'SKIP lines=' + Skips.ToString);
      pRec.Add(C_SUM, Sum <> '');
      pRec.Add(C_FAIL0, (R.ExitCode = 0) and TRegEx.IsMatch(Sum, 'fail=0\b'), 'exit ' + R.ExitCode.ToString + ' ' + Sum + Red);
      for var C: string in CONTROLS do
        pRec.Add('control line: ' + C.Trim, R.Both.Contains(C));
      pRec.Add(C_COUNT, Passes >= EXPECTED_PASS, 'PASS lines=' + Passes.ToString);
      end);
      var Left: string:= TT4e10.Pwsh('@(Get-Process dl-data-firebird -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq ''' + Module +
        ''' }).Count');
      FRec.Add(C_LEFT, Left = '0', 'outlived=' + Left);
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Mine, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e10V167PipemodFbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V167PipemodFbTest.TT4e10PipemodFbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10PipemodFbCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10V167PipemodFbTest);

end.
