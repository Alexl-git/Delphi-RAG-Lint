unit DLT.T2f1.IndexFingerprintCommit;

/// <summary>The indexer fingerprint is stamped AFTER the walk: an unchanged re-run announces no "Indexer changed" and skips the file
/// as up-to-date (the fingerprint WAS committed), a `--no-preprocess` run (different fingerprint) announces the change (positive
/// control), and its repeat announces nothing (committed on that path too).</summary>
/// <remarks>Twin of tests\autotest\run_index_fingerprint_commit.ps1 (5 checks -> 5 tests, same expectations). The four runs happen
/// once, in the fixture set-up; category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_fingerprint_commit.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexFingerprintCommitTest = class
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
    procedure F1FingerprintCommitCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils;

const
  CHANGED = 'Indexer changed since this DB was built';

procedure TDLT2f1IndexFingerprintCommitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1fpcommit');
  try
    Fx.Put('fpprobe.pas', 'unit fpprobe;'#10'interface'#10'procedure Alpha;'#10'procedure Beta;'#10'implementation'#10 +
      'procedure Alpha; begin end;'#10'procedure Beta;  begin Alpha; end;'#10'end.'#10);
    var R1: string:= Fx.Run(['index', Fx.Work, '--db', Fx.P('fp.sqlite')]).Out;
    FRec.Add('SANITY', C4Rx(R1, 'fpprobe\.pas\s*->\s*\d+ symbols'), R1);
    var R2: string:= Fx.Run(['index', Fx.Work, '--db', Fx.P('fp.sqlite')]).Out;
    FRec.Add('2a', not R2.Contains(CHANGED), R2);
    FRec.Add('2b', C4Rx(R2, 'skipped \d+ up-to-date'), R2);
    var R3: string:= Fx.Run(['index', Fx.Work, '--db', Fx.P('fp.sqlite'), '--no-preprocess']).Out;
    FRec.Add('3', R3.Contains(CHANGED), R3);
    var R4: string:= Fx.Run(['index', Fx.Work, '--db', Fx.P('fp.sqlite'), '--no-preprocess']).Out;
    FRec.Add('4', not R4.Contains(CHANGED), R4);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexFingerprintCommitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexFingerprintCommitTest.F1FingerprintCommitCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1FingerprintCommitCheck', ['SANITY', '2a', '2b', '3', '4']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexFingerprintCommitTest);

end.
