unit DLT.T2i1.RepoBkMsg;

/// <summary>`repo backup --repo X --json` is refused with exit 1 and an error that names the flag and the way out (no talk of a database backup nobody asked for), writes no text backup; `--repo` with `--connection` says which of the two to drop; `--repo` alone is still the text backup (exit 0, X.txt written).</summary>
/// <remarks>Twin of tests\autotest\run_v1541_REPOBKMSG.ps1 (7 tests, same expectations). No database is touched: every refused case is decided before anything is read. The runs happen once, in the fixture set-up; category t2i1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1541_REPOBKMSG.ps1 twin.</summary>
  [TestFixture]
  [Category('t2i1')]
  TDLT2i1RepoBkMsgTest = class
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
    procedure I1RepoBkMsgCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2i1.Common;

procedure TDLT2i1RepoBkMsgTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2irepobk');
  try
    var Repo: string:= Fx.P('x.dlrepo');
    Fx.Run(['repo', 'init', '--repo', Repo]);
    var R: TC4Res:= Fx.Run(['repo', 'backup', '--repo', Repo, '--json']);
    var Out_: string:= TT2i.Lf(R.Out);
    FRec.Add('m1', R.Code = 1, '--repo --json did not exit 1: ' + Out_);
    FRec.Add('m2', not Out_.ToLower.Contains('does not go with a database backup'), 'it speaks of a database backup nobody asked for: ' + Out_);
    FRec.Add('m3', Out_.ToLower.Contains('--json is not supported') and Out_.ToLower.Contains('drop --json'), 'it does not name the flag and say to drop it: ' + Out_);
    FRec.Add('m4', Out_.ToLower.Contains('only the database backup, with --connection, prints json'), 'it does not name what the text backup takes: ' + Out_);
    FRec.Add('m5', not TFile.Exists(Repo + '.txt'), 'a text backup was written');
    R:= Fx.Run(['repo', 'backup', '--repo', Repo, '--connection', 'Database=C:\x.fdb;User_Name=SYSDBA;Password=pw']);  // dl:ok hardcoded-connection-string@d697 -- REVIEWED 2026-12-03 DTEST2i: a dummy connection string that the engine refuses before any connect (runner check m6)
    Out_:= TT2i.Lf(R.Out);
    FRec.Add('m6', (R.Code = 1) and Out_.ToLower.Contains('drop --connection') and Out_.ToLower.Contains('drop --repo'), '--repo with --connection does not say which to drop: ' + Out_);
    R:= Fx.Run(['repo', 'backup', '--repo', Repo]);
    FRec.Add('m7', (R.Code = 0) and TFile.Exists(Repo + '.txt'), 'positive control: --repo alone is not the text backup: ' + R.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2i1RepoBkMsgTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2i1RepoBkMsgTest.I1RepoBkMsgCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('I1RepoBkMsgCheck', ['m1', 'm2', 'm3', 'm4', 'm5', 'm6', 'm7']);
  TDUnitX.RegisterTestFixture(TDLT2i1RepoBkMsgTest);

end.
