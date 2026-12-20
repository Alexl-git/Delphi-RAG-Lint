unit DLT.V200ruleres.UtcStamps;

/// <summary>orm_links.computed_at and the Firebird snapshot stamp are real UTC, and a stamp written before 2.0 (the local clock
/// read as UTC) cannot make a fresh run look old.</summary>
/// <remarks>The tests need a machine whose zone is not UTC: on a UTC machine the wrong and the right value are the same, so they
/// fail there with that message instead of passing without proof. The zone is read, never changed. Category v200ruleres.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The two stored times.</summary>
  [TestFixture]
  [Category('v200ruleres')]
  TDLTV200ruleresUtcStampsTest = class
  strict private
    FWork: string;
    FDb: string;
    function LinkedAt: Int64;
  public
    /// <summary>Indexes a class and gives the index a table of the same name.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>link-orm stamps its rows with the UTC clock.</summary>
    [Test] procedure LinkOrmStampsUtc;
    /// <summary>Rows an older engine stamped hours ahead (a zone east of UTC) are gone after the next run.</summary>
    [Test] procedure OldFutureStampDoesNotSurvive;
    /// <summary>The Firebird snapshot stamp is the UTC clock.</summary>
    [Test] procedure SnapshotStampIsUtc;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  System.TimeSpan,
  System.DateUtils,
  DRagLint.Core.FileTime,
  DRagLint.Sql.FbSnapshot,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T5as3.Common;

const
  NEAR_SEC = 300;
  OLD_AHEAD_SEC = 9 * SecsPerHour;
  STEP_TIMEOUT_MS = 120000;
  SRC = 'unit uCust;'#13#10'interface'#13#10'type'#13#10'  TCUSTOMER = class'#13#10'  end;'#13#10'implementation'#13#10'end.'#13#10;

procedure NeedZone;
begin
  Assert.IsTrue(Abs(TTimeZone.Local.UtcOffset.TotalSeconds) > NEAR_SEC, 'this machine runs on UTC: the test proves nothing here');
end;

procedure TDLTV200ruleresUtcStampsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v200utc');
  TDirectory.CreateDirectory(FWork);
  FDb:= TPath.Combine(FWork, 'u.sqlite');
  TFile.WriteAllText(TPath.Combine(FWork, 'uCust.pas'), SRC, TEncoding.ASCII);
  TDLProcess.Run(TDLPaths.EngineExe, ['index', FWork, '--db', FDb, '--library-db', 'none'], FWork, STEP_TIMEOUT_MS);
  TT53.DbExec(FDb, ['INSERT INTO symbols(file_id, kind, name, qualified_name, start_line, start_col, end_line, end_col) ' +
    'SELECT file_id, ''sql_table'', ''CUSTOMER'', ''CUSTOMER'', 1, 1, 1, 1 FROM symbols WHERE name = ''TCUSTOMER''']);
end;

procedure TDLTV200ruleresUtcStampsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ runs link-orm; the newest stamp in the index }
function TDLTV200ruleresUtcStampsTest.LinkedAt: Int64;
begin
  TDLProcess.Run(TDLPaths.EngineExe, ['link-orm', '--db', FDb], FWork, STEP_TIMEOUT_MS);
  Result:= StrToInt64Def(TT53.DbScalar(FDb, 'SELECT MAX(computed_at) FROM orm_links'), 0);
end;

procedure TDLTV200ruleresUtcStampsTest.LinkOrmStampsUtc;
begin
  NeedZone;
  Assert.IsTrue(Abs(LinkedAt - NowUnixUtc) < NEAR_SEC, 'computed_at is not the UTC clock');
end;

procedure TDLTV200ruleresUtcStampsTest.OldFutureStampDoesNotSurvive;
begin
  LinkedAt;
  TT53.DbExec(FDb, ['UPDATE orm_links SET computed_at = computed_at + ' + IntToStr(OLD_AHEAD_SEC)]);
  Assert.IsTrue(Abs(LinkedAt - NowUnixUtc) < NEAR_SEC, 'an old stamp is still the newest one');
end;

procedure TDLTV200ruleresUtcStampsTest.SnapshotStampIsUtc;
begin
  NeedZone;
  Assert.IsTrue(Abs(TFbSnapshot.StampNow - NowUnixUtc) < NEAR_SEC, 'snapshot_at is not the UTC clock');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV200ruleresUtcStampsTest);

end.
