unit DLT.T4e2.FieldrepoEditor;

/// <summary>Twin of run_fieldrepo_editor.ps1 : both field-repository editor builds (DevExpress cxGrid dl-field-repo.exe, TDBGrid dl-field-repo-std.exe) built under the gate and run with --selftest; 15 checks -> 15 tests.</summary>
/// <remarks>Port of run_fieldrepo_editor.ps1 (DTEST4E slice 2): the build goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a later check after a failed fatal one is red with "not reached". Category t4e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_editor.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e2')]
  TDLT4e2FieldrepoEditorTest = class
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
    procedure T4e2FieldrepoEditorCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,

  DLT.T4e2.Common;

const
  CHECKS: array[0..14] of string = (
    'DevEx: DevExpress library present', 'DevEx: the build succeeds (gated dcc)', 'DevEx: the exe exists', 'DevEx: no SKIP line',
    'DevEx: a SUMMARY line', 'DevEx: the exe reports GRID DevExpress cxGrid', 'DevEx: PASS tabs=4', 'DevEx: exit 0 and fail=0',
    'Std: the build succeeds (gated dcc)', 'Std: the exe exists', 'Std: no SKIP line', 'Std: a SUMMARY line',
    'Std: the exe reports GRID TDBGrid', 'Std: PASS tabs=4', 'Std: exit 0 and fail=0');

procedure RunOne(pSeq: TT4e2Seq; const pWork, pBatRel, pExeRel, pGrid: string; pDevEx: Boolean);  // dl:ok boolean-flag-parameter@c635, too-many-exit-points@845d -- REVIEWED 2026-12-07 TWINLINT: test helper switch: the flag picks between two near-identical fixture setups, a split would duplicate the helper body; REVIEWED 2026-12-07 TWINLINT: guard-clause test runner: each Exit stops the sequence after a failed precondition
begin
  if pDevEx then
  begin
    var Lib: string:= GetEnvironmentVariable('DL_DEVEX_LIB');
    if not pSeq.Add(TFile.Exists(TPath.Combine(Lib, 'cxGrid.dcu')), 'DevExpress library not found (no cxGrid.dcu in DL_DEVEX_LIB=' + Lib + ')', True) then
      Exit;
  end;
  var Exe: string:= TDLPaths.Repo(pExeRel);
  if not TT4e2.Build(pSeq, pBatRel, [], '\[dcc\w*\] Error|: error |Fatal: ', Exe) then
    Exit;
  if not TT4e2.ExeThere(pSeq, Exe) then
    Exit;
  var R: TDLProcResult:= TT4e2.RunExe(Exe, ['--selftest'], pWork);
  if not pSeq.Add(TT4e2.CountLines(R.StdOut, '^SKIP') = 0, 'a SKIP line is a vanished regression pin', True) then
    Exit;
  var Sum: string:= TT4e2.LastLine(R.StdOut, '^SUMMARY ');
  if not pSeq.Add(Sum <> '', 'no SUMMARY line (the exe crashed or wrote nothing)', True) then
    Exit;
  if not pSeq.Add(R.StdOut.Contains('GRID ' + pGrid), 'the exe did not report GRID ' + pGrid + ' (wrong build?)', True) then
    Exit;
  if not pSeq.Add(TT4e2.Rx(R.StdOut, 'PASS tabs=4\b'), 'no PASS tabs=4 line', True) then
    Exit;
  pSeq.Add((R.ExitCode = 0) and TT4e2.Rx(Sum, 'fail=0\b'), Format('exit=%d summary=[%s]', [R.ExitCode, Sum]));
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e2editor');
  var SavedLib: string:= GetEnvironmentVariable('DL_DEVEX_LIB');
  try
    if SavedLib = '' then
    begin
      var Dx: string:= GetEnvironmentVariable('DXVCL');
      if Dx = '' then
        Dx:= 'C:\Program Files (x86)\DevExpress\VCL'; // dl:ok hardcoded-absolute-path@73b2 -- REVIEWED 2026-12-06 DTEST4E: the runner's own default when DXVCL is unset
      TT4e2.Env('DL_DEVEX_LIB', TPath.Combine(Dx, 'Library\RS37\Win64'));
    end;
    var S1: TT4e2Seq:= TT4e2Seq.Create(pRec, [CHECKS[0], CHECKS[1], CHECKS[2], CHECKS[3], CHECKS[4], CHECKS[5], CHECKS[6], CHECKS[7]]);
    try
      RunOne(S1, Fx.Work, 'build\_build_field_repo_local.bat', 'src\tools\field-repo\dl-field-repo.exe', 'DevExpress cxGrid', True);
    finally
      S1.Free;
    end;
    var S2: TT4e2Seq:= TT4e2Seq.Create(pRec, [CHECKS[8], CHECKS[9], CHECKS[10], CHECKS[11], CHECKS[12], CHECKS[13], CHECKS[14]]);
    try
      RunOne(S2, Fx.Work, 'build\_build_field_repo_std_local.bat', 'src\tools\field-repo\dl-field-repo-std.exe', 'TDBGrid', False);
    finally
      S2.Free;
    end;
  finally
    TT4e2.Env('DL_DEVEX_LIB', SavedLib);
    Fx.Free;
  end;
end;

procedure TDLT4e2FieldrepoEditorTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e2FieldrepoEditorTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e2FieldrepoEditorTest.T4e2FieldrepoEditorCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e2FieldrepoEditorCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e2FieldrepoEditorTest);

end.