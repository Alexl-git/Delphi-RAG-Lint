unit DLT.V230allowstale23.Rehash;

/// <summary>2.3 ALLOWSTALE23: `allow --fix-line L --fix-rule review-marker-stale --apply` re-hashes the stale dl:ok marker on line L,
/// keeps its reason and drops its REVIEWED stamp (L3, ALLOWREV23 ruling).</summary>
/// <remarks>RED on the base: the rule id was refused with exit 2 and the marker stayed stale. Control: allow of an ordinary
/// finding line is unchanged. Category v230allowstale23.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Stale-marker re-hash through allow.</summary>
  [TestFixture]
  [Category('v230allowstale23')]
  TDLV230allowstale23RehashTest = class
  strict private
    FFx: TC4Fx;
    function Fixture(const pName, pLine20: string): string;
  public
    /// <summary>Creates the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>RED before the fix: the stale marker is re-hashed, reason kept, stamp dropped, review-marker-stale gone.</summary>
    [Test] procedure StaleMarkerRehashed;
    /// <summary>CONTROL: a line whose marker verifies is not touched (exit 1, no write).</summary>
    [Test] procedure CurrentMarkerUntouched;
    /// <summary>CONTROL: allow of an ordinary finding line still writes a marker.</summary>
    [Test] procedure OrdinaryAllowUnchanged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T4as5.Common;

function TDLV230allowstale23RehashTest.Fixture(const pName, pLine20: string): string;
begin
  FFx.Put(pName + '.pas', TT45.Ln(['unit ' + pName + ';', '', 'interface', '', 'procedure P;', '', 'implementation', '', 'uses', '  System.SysUtils;', '', 'procedure P;',
    'var', '  I: Integer;', '  S: string;', 'begin', '  S := '''';', '  for I := 0 to 999 do', '  begin', pLine20, '', '  end;', 'end;', '', 'end.']));
  Result:= FFx.P(pName + '.pas');
end;

procedure TDLV230allowstale23RehashTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v230allowstale23');
end;

procedure TDLV230allowstale23RehashTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLV230allowstale23RehashTest.StaleMarkerRehashed;
begin
  var Path: string:= Fixture('Stale1', '    S := S + ''x'';  // dl:ok concat-in-loop@1a2b -- REVIEWED 2026-12-01 reason kept');
  var Before: TDLProcResult:= TT45.Go(FFx, ['lint', Path, '--enable', 'review-marker-stale']);
  Assert.IsTrue(Before.StdOut.Contains('review-marker-stale'), 'fixture marker is stale before: ' + Before.StdOut);
  var R: TDLProcResult:= TT45.Go(FFx, ['allow', Path, '--fix-line', '20', '--fix-rule', 'review-marker-stale', '--apply']);
  Assert.AreEqual(0, R.ExitCode, 'allow exits 0: ' + R.StdOut);
  var L: string:= TFile.ReadAllLines(Path)[19];
  Assert.IsTrue(L.Contains('concat-in-loop@') and not L.Contains('@1a2b'), 'hash replaced: ' + L);
  Assert.IsTrue(L.Contains('reason kept'), 'reason kept: ' + L);
  Assert.IsFalse(L.Contains('REVIEWED'), 'REVIEWED stamp dropped (L3): ' + L);
  var After: TDLProcResult:= TT45.Go(FFx, ['lint', Path, '--enable', 'review-marker-stale']);
  Assert.IsFalse(After.StdOut.Contains('review-marker-stale'), 'no stale hint after: ' + After.StdOut);
end;

procedure TDLV230allowstale23RehashTest.CurrentMarkerUntouched;
begin
  var Path: string:= Fixture('Cur1', '    S := S + ''x'';');
  TT45.Go(FFx, ['allow', Path, '--fix-line', '20', '--fix-rule', 'concat-in-loop', '--apply']);
  var Marked: string:= TFile.ReadAllText(Path);
  var R: TDLProcResult:= TT45.Go(FFx, ['allow', Path, '--fix-line', '20', '--fix-rule', 'review-marker-stale', '--apply']);
  Assert.AreEqual(1, R.ExitCode, 'nothing stale: exit 1');
  Assert.AreEqual(Marked, TFile.ReadAllText(Path), 'file untouched');
end;

procedure TDLV230allowstale23RehashTest.OrdinaryAllowUnchanged;
begin
  var Path: string:= Fixture('Ord1', '    S := S + ''x'';');
  var R: TDLProcResult:= TT45.Go(FFx, ['allow', Path, '--fix-line', '20', '--fix-rule', 'concat-in-loop', '--apply']);
  Assert.AreEqual(0, R.ExitCode, 'ordinary allow exits 0');
  Assert.IsTrue(TFile.ReadAllLines(Path)[19].Contains('dl:ok concat-in-loop@'), 'marker written');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230allowstale23RehashTest);

end.
