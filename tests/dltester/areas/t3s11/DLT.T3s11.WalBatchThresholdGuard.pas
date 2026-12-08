unit DLT.T3s11.WalBatchThresholdGuard;

/// <summary>Twin of run_wal_batch_threshold_guard.ps1 (PARSE-THROUGHPUT, 1.43): a CLI walk must raise wal_autocheckpoint for its connection (65536 pages; at the default 1000 every group commit of a re-parse ran a checkpoint). The engine prints the value SQLite itself returned for the pragma under DRAGLINT_PROFILE, so the check reads the connection's state. Also pinned: the run still leaves a self-contained main file (Checkpoint folds the WAL the raised threshold kept large), and a second walk over the same files commits (a statement left in progress by the pragma would fail its commits).</summary>
/// <remarks>6 runner checks (A .. F) -> 6 tests, 1:1 (ids = the runner's Check names). Three tiny units are written into the scratch folder and indexed twice by a SPAWNED engine with DRAGLINT_PROFILE=1 set for those two calls only (a fresh process each time, as the runner's Start-Process). The runner's -ControlExe (an engine built before the fix must FAIL check A) has no twin: the lane has one engine. Category t3s11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_wal_batch_threshold_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s11')]
  TDLT3s11WalBatchThresholdGuardTest = class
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
    procedure T1WalCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common;

const
  ID_A = 'A a walk raises wal_autocheckpoint, as SQLite reports it';
  ID_B = 'B first walk exits 0';
  ID_C = 'C the WAL was folded into the main file';
  ID_D = 'D the rows are there';
  ID_E = 'E a re-parse over existing rows commits';
  ID_F = 'F still three files';

/// <summary>The runner's Invoke-Index: one index call with DRAGLINT_PROFILE=1 set for it only.</summary>
function IndexProfiled(pFx: TC4Fx; const pSrc, pDb: string; const pExtra: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['index', pSrc, '--db', pDb, '--rule-cache-warm', 'off'];
  for var S: string in pExtra do
    A:= A + [S];
  SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
  try
    Result:= TT3.Go(pFx, A);
  finally
    SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
  end;
end;

/// <summary>The runner's Get-FileCount: select count(*) from files.</summary>
function FileCount(pFx: TC4Fx; const pDb: string): string;
begin
  Result:= TT3.Sql(pFx, pDb, 'select count(*) as n from files').Cell(0, 'n');
end;

procedure TDLT3s11WalBatchThresholdGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s11wal');
  try
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('g.sqlite');
    for var I: Integer:= 1 to 3 do  // dl:ok magic-literal@e71a -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
      Fx.Put('src\U' + IntToStr(I) + '.pas', 'unit U' + IntToStr(I) + ';'#13#10'interface'#13#10'procedure P' + IntToStr(I) + ';'#13#10'implementation'#13#10 +
        'procedure P' + IntToStr(I) + ';'#13#10'begin'#13#10'end;'#13#10'end.'#13#10);
    var R: TDLProcResult:= IndexProfiled(Fx, Src, Db, []);
    FRec.Add(ID_A, C4Rx(R.StdErr, 'file batch: wal_autocheckpoint 65536 page\(s\)'), Copy(R.StdErr, 1, 300));  // dl:ok large-magic-number@884b, magic-literal@884b -- REVIEWED 2026-12-06 DTEST3: expected fixture line number or literal copied from the runner check this test twins; REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(ID_B, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    var WalLen: Int64:= 0;
    if TFile.Exists(Db + '-wal') then
      WalLen:= TFile.GetSize(Db + '-wal');
    FRec.Add(ID_C, WalLen = 0, 'wal=' + IntToStr(WalLen) + ' bytes');
    FRec.Add(ID_D, FileCount(Fx, Db) = '3', '');
    R:= IndexProfiled(Fx, Src, Db, ['--force-reparse']);
    FRec.Add(ID_E, (R.ExitCode = 0) and not C4Rx(R.StdErr, 'statements in progress'), 'exit=' + IntToStr(R.ExitCode));
    FRec.Add(ID_F, FileCount(Fx, Db) = '3', '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s11WalBatchThresholdGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s11WalBatchThresholdGuardTest.T1WalCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1WalCheck', [ID_A, ID_B, ID_C, ID_D, ID_E, ID_F]);
  TDUnitX.RegisterTestFixture(TDLT3s11WalBatchThresholdGuardTest);

end.
