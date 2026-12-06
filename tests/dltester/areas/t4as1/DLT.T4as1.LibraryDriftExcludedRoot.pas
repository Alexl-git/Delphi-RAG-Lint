unit DLT.T4as1.LibraryDriftExcludedRoot;

/// <summary>Twin of run_library_drift_excluded_root.ps1 (B-02): `selftest drift` must not report a root the indexer's walk filter prunes (--exclude Win64, base-name glob, case-insensitive) as MISSING; it names it EXCLUDED and the drift is clean. Positive controls: without --exclude, and with a non-matching one, the root is still MISSING.</summary>
/// <remarks>Same 8 checks as the runner. The runner dot-sources _manifest_common.ps1, which DROPS its -Exe and always runs the tree's src\cli\Win64\Debug build (a lane worktree has none: the runner exits red there); the twin spawns the lane engine as every twin does. The runner's real-library is not involved: the root is a fixture folder holding uLibForm.dfm. Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_library_drift_excluded_root.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1LibraryDriftExcludedRootTest = class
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
    procedure T1DriftExcludedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T4as1.Common;

/// <summary>Whether a drift answer names the Win64 root with a status word.</summary>
function Names(const pText, pWord: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pWord + ' .*Win64');
end;

procedure TDLT4as1LibraryDriftExcludedRootTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as1drift');
  try
    var LibW: string:= Fx.P('Lib\Win64');
    Fx.Put('Lib\Win64\uLibForm.dfm', TT4.Ln(['object LibForm: TLibForm', 'end']));
    Fx.CopyFixture('tests\fixtures\reconcile', 'rootA');
    var RootA: string:= Fx.P('rootA');
    var Db: string:= Fx.P('drift.sqlite');
    FRec.Add('index rootA exits 0', TT4.Go(Fx, ['index', RootA, '--db', Db]).ExitCode = 0);
    var Db2: string:= Fx.P('walk.sqlite');
    TT4.Go(Fx, ['index', LibW, '--db', Db2, '--exclude', 'Win64']);
    var Files: string:= TT4.Go(Fx, ['selftest', 'files', '--db', Db2]).Both;
    FRec.Add('premise: walker indexes 0 files under an excluded root', not Files.Contains('uLibForm'));
    var P1: string:= TT4.Go(Fx, ['selftest', 'drift', '--db', Db, '--root', LibW]).Both;
    FRec.Add('control: root without --exclude is MISSING', Names(P1, 'MISSING'), P1.Trim);
    var P2: string:= TT4.Go(Fx, ['selftest', 'drift', '--db', Db, '--root', LibW, '--exclude', 'Win32']).Both;
    FRec.Add('control: non-matching --exclude still MISSING', Names(P2, 'MISSING'), P2.Trim);
    var B1: string:= TT4.Go(Fx, ['selftest', 'drift', '--db', Db, '--root', LibW, '--root', RootA, '--exclude', 'Win64']).Both;
    FRec.Add('excluded root is not MISSING', not Names(B1, 'MISSING'), B1.Trim);
    FRec.Add('excluded root is named EXCLUDED', Names(B1, 'EXCLUDED'));
    FRec.Add('drift is clean with it excluded', B1.Contains('DRIFT-OK'));
    var B2: string:= TT4.Go(Fx, ['selftest', 'drift', '--db', Db, '--root', LibW, '--exclude', 'wIN6?']).Both;
    FRec.Add('glob exclude (case-insensitive) honoured', Names(B2, 'EXCLUDED') and B2.Contains('DRIFT-OK'), B2.Trim);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as1LibraryDriftExcludedRootTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1LibraryDriftExcludedRootTest.T1DriftExcludedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DriftExcludedCheck', ['index rootA exits 0', 'premise: walker indexes 0 files under an excluded root', 'control: root without --exclude is MISSING',
    'control: non-matching --exclude still MISSING', 'excluded root is not MISSING', 'excluded root is named EXCLUDED', 'drift is clean with it excluded', 'glob exclude (case-insensitive) honoured']);
  TDUnitX.RegisterTestFixture(TDLT4as1LibraryDriftExcludedRootTest);

end.
