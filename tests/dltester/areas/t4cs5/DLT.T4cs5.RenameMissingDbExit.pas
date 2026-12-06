unit DLT.T4cs5.RenameMissingDbExit;

/// <summary>Twin of run_rename_missing_db_exit.ps1 (TH-4): `rename` reports a missing database with exit 2 on BOTH of its paths: the legacy `--qname` path (exit 2 and "Database not found"; the absent DB is not created) and the `--kind symbol` path (the control).</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1. Spawned engine; nothing is indexed, the DB path is deliberately absent. Category t4cs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_missing_db_exit.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs5')]
  TDLT4cs5RenameMissingDbExitTest = class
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
    procedure T1MissingDbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T4cs5.Common;

const
  ID_T1 = 'T1 legacy --qname path: a missing DB exits 2';
  ID_T1B = 'T1b and says Database not found';
  ID_V = 'V the missing DB was not created';
  ID_C1 = 'C1 CONTROL --kind symbol path: a missing DB exits 2';

procedure TDLT4cs5RenameMissingDbExitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs5missingdb');
  try
    var Missing: string:= Fx.P('no-such.sqlite');
    var R: TDLProcResult:= S5Go(Fx, Fx.Work, ['rename', '--qname', 'U.TFoo.Bar', '--to', 'Baz', '--db', Missing]);
    FRec.Add(ID_T1, R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
    FRec.Add(ID_T1B, C4Rx(R.Both, 'Database not found'), R.Both);
    FRec.Add(ID_V, not TFile.Exists(Missing), Missing);
    R:= S5Go(Fx, Fx.Work, ['rename', '--kind', 'symbol', '--name', 'U.TFoo.Bar', '--to', 'Baz', '--db', Missing]);
    FRec.Add(ID_C1, R.ExitCode = 2, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs5RenameMissingDbExitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs5RenameMissingDbExitTest.T1MissingDbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MissingDbCheck', [ID_T1, ID_T1B, ID_V, ID_C1]);
  TDUnitX.RegisterTestFixture(TDLT4cs5RenameMissingDbExitTest);

end.
