unit DLT.T4e2.V165RgB;

/// <summary>Twin of run_v165_RG_B.ps1 : RegenBuildTests.exe on a private embedded Firebird 4: live section not skipped, positive controls and refusal lines present, at least 60 PASS lines; 7 checks -> 7 tests.</summary>
/// <remarks>Port of run_v165_RG_B.ps1 (DTEST4E slice 2): the build goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a later check after a failed fatal one is red with "not reached". Category t4e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_RG_B.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e2')]
  TDLT4e2V165RgBTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e2V165RgBCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,

  DLT.T4e2.Common;

const
  CHECKS: array[0..6] of string = (
    'the test runner builds (gated dcc)', 'the test exe exists', 'the live section is not skipped although Firebird 4 is here',
    'a SUMMARY line (the runner crashed)', 'exit 0 and fail=0', 'positive controls and refusal lines present',
    'at least 60 PASS lines');

procedure Run(pSeq: TT4e2Seq; const pWork: string);
const
  EXPECTED_PASS = 60;
begin
  var Exe: string:= TDLPaths.Repo('tests\fieldrepo\regen\build\RegenBuildTests.exe');
  if not TT4e2.Build(pSeq, 'build\_build_fieldrepo_regenbuild_tests_local.bat', [], '\[dcc\w*\] Error|: error |Fatal: ', Exe) then
    Exit;
  if not TT4e2.ExeThere(pSeq, Exe) then
    Exit;
  var Embed: string:= TT4eDcc.FirebirdEmbed(TPath.Combine(pWork, 'fb'));
  var Saved: TArray<string>:= [GetEnvironmentVariable('FIREBIRD'), GetEnvironmentVariable('DL_TEST_FB_EMBED'),
    GetEnvironmentVariable('DL_TEST_VIA_MODULES')];
  var R: TDLProcResult;
  try
    TT4e2.Env('DL_TEST_VIA_MODULES', '');
    TT4e2.Env('DL_TEST_FB_EMBED', Embed);
    if Embed <> '' then
      TT4e2.Env('FIREBIRD', Embed);  // dl:ok duplicate-code@8568 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
    R:= TT4e2.RunExe(Exe, [], pWork);
  finally
    TT4e2.Env('FIREBIRD', Saved[0]);
    TT4e2.Env('DL_TEST_FB_EMBED', Saved[1]);
    TT4e2.Env('DL_TEST_VIA_MODULES', Saved[2]);
  end;
  var Skips: Integer:= TT4e2.CountLines(R.StdOut, '^SKIP');
  pSeq.Add(not ((Skips > 0) and (Embed <> '')), 'the live section was skipped although Firebird 4 is here', True);
  var Sum: string:= TT4e2.LastLine(R.StdOut, '^SUMMARY ');
  pSeq.Add(Sum <> '', 'no SUMMARY line (the runner crashed)', True);
  pSeq.Add((R.ExitCode = 0) and TT4e2.Rx(Sum, 'fail=0\b'), Format('exit=%d summary=[%s]', [R.ExitCode, Sum]), True);
  var Missing: string:= '';
  if Embed <> '' then
    for var C: string in ['PASS L16 POSITIVE CONTROL', 'PASS L20 POSITIVE CONTROL', 'PASS L9 ', 'PASS L14 ', 'PASS L25 ', 'PASS L26 ', 'PASS L28 ',
      'PASS L29 ', 'PASS L30 '] do
      if not R.StdOut.Contains(C) then
      begin
        Missing:= C;
        Break;
      end;
  pSeq.Add(Missing = '', 'positive control / refusal line missing: ' + Missing, True);
  var Passes: Integer:= TT4e2.CountLines(R.StdOut, '^PASS ');
  pSeq.Add((Embed = '') or (Passes >= EXPECTED_PASS), Format('only %d PASS line(s), expected %d', [Passes, EXPECTED_PASS]));
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e2v165rgb');
  var Seq: TT4e2Seq:= TT4e2Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e2V165RgBTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e2V165RgBTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e2V165RgBTest.T4e2V165RgBCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e2V165RgBCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e2V165RgBTest);

end.