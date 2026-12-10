unit DLT.T4fs8.LintallReportInCwdGuard;

/// <summary>Twin of run_lintall_report_in_cwd_guard.ps1: `lint-all --db` without --output writes its dated report to the engine's temp folder (drag-lint\reports\&lt;db name&gt;\lint-report-yyyymmdd.txt), never into the current directory or beside the DB; --output and --report &lt;path&gt; still write exactly where told.</summary>
/// <remarks>All 5 checks of the runner. TEMP / TMP of the spawned engine are pointed at a private folder by setting them in this process around the engine calls (the runner sets them on the child's environment) and restored afterwards. A scratch fixture DB, no real database. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_lintall_report_in_cwd_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8LintallReportInCwdGuardTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ReportInCwdCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  RepUnit = 'unit RepUnit;'#10#10'interface'#10#10'procedure Noisy;'#10#10'implementation'#10#10'procedure Noisy;'#10'var'#10'  Unused: Integer;'#10'begin'#10'end;'#10#10'end.'#10;

procedure TDLT4fs8LintallReportInCwdGuardTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1ReportInCwdCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-reportcwd');
  var OldTemp: string:= System.SysUtils.GetEnvironmentVariable('TEMP');  // dl-hyg:ok the runner points the CHILD's TEMP at a private folder; the twin saves the tester's value here and restores it in the finally
  var OldTmp: string:= System.SysUtils.GetEnvironmentVariable('TMP');  // dl-hyg:ok same as OldTemp: saved to restore after the engine calls
  try
    var Src: string:= Fx.P('src');
    var DbDir: string:= Fx.P('shared\_D-RAG');
    var Cwd: string:= Fx.P('caller');
    var Tmp: string:= Fx.P('tmp');
    for var D: string in [Src, DbDir, Cwd, Tmp] do
      TDirectory.CreateDirectory(D);
    S8WriteAscii(TPath.Combine(Src, 'RepUnit.pas'), RepUnit);
    var Db: string:= TT4fDb.Guard(TPath.Combine(DbDir, 'rep.sqlite'));
    var First: TDLProcResult:= TT3.Go(Fx, ['index', Src, '--db', Db]);
    if First.ExitCode <> 0 then raise EArgumentException.Create('FATAL: setup index failed: ' + First.Both);
    var Name: string:= 'lint-report-' + FormatDateTime('yyyymmdd', Now) + '.txt';

    Fx.Cwd:= Cwd;
    SetEnvironmentVariable('TEMP', PChar(Tmp));
    SetEnvironmentVariable('TMP', PChar(Tmp));
    var R: TDLProcResult:= TT3.Go(Fx, ['lint-all', '--db', Db]);
    FRec.Add('R1 the report is in <temp>\drag-lint\reports\rep', TFile.Exists(TPath.Combine(Tmp, 'drag-lint\reports\rep\' + Name)), 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('R2 nothing was written in the current directory', not TFile.Exists(TPath.Combine(Cwd, Name)), Cwd);
    FRec.Add('R2b nothing was written beside the DB', not TFile.Exists(TPath.Combine(DbDir, Name)), DbDir);

    var Outp: string:= Fx.P('explicit.txt');
    TT3.Go(Fx, ['lint-all', '--db', Db, '--output', Outp]);
    FRec.Add('R3 CONTROL: --output writes exactly there', TFile.Exists(Outp), Outp);
    var Rep: string:= Fx.P('viareport.txt');
    TT3.Go(Fx, ['lint-all', '--db', Db, '--report', Rep]);
    FRec.Add('R4 --report <path> writes exactly there', TFile.Exists(Rep), Rep);
  finally
    SetEnvironmentVariable('TEMP', PChar(OldTemp));
    SetEnvironmentVariable('TMP', PChar(OldTmp));
    Fx.Free;
  end;
end;

procedure TDLT4fs8LintallReportInCwdGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8LintallReportInCwdGuardTest.T1ReportInCwdCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ReportInCwdCheck', ['R1 the report is in <temp>\drag-lint\reports\rep', 'R2 nothing was written in the current directory',
    'R2b nothing was written beside the DB', 'R3 CONTROL: --output writes exactly there', 'R4 --report <path> writes exactly there']);
  TDUnitX.RegisterTestFixture(TDLT4fs8LintallReportInCwdGuardTest);

end.
