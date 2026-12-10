unit DLT.T5bs1.ThresholdTest;

/// <summary>Twin of tests\ergonomics\run_threshold_test.ps1: a threshold config lowering too-many-parameters to 3 flips the finding on for a 4-parameter fixture routine (default threshold 7: silent).</summary>
/// <remarks>2 runner outcomes -> 2 tests (the runner prints one PASS/FAIL; its two conditions are asserted apart). The fixture and config are read in place (tests\ergonomics), nothing is written. The engine is SPAWNED, stdout only (the runner's 2&gt;$null). Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_threshold_test.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1ThresholdTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per outcome of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ThresholdCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Paths,
  DLT.T3s1.Common;

procedure TDLT5bs1ThresholdTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1threshold');
  try
    var Fixture: string:= TDLPaths.Repo('tests\ergonomics\threshold_fixture.pas');
    var Cfg: string:= TDLPaths.Repo('tests\ergonomics\threshold_config.json');
    var Base: string:= TT3.Go(Fx, ['lint', Fixture, '--rule', 'too-many-parameters']).StdOut;
    var Low: string:= TT3.Go(Fx, ['lint', Fixture, '--rule', 'too-many-parameters', '--config', Cfg]).StdOut;
    FRec.Add('ok1 default thresholds: no too-many-parameters finding', not Base.Contains('too-many-parameters'), Base);
    FRec.Add('ok2 config lowering to 3: finding appears', Low.Contains('too-many-parameters'), Low);
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1ThresholdTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1ThresholdTest.T1ThresholdCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ThresholdCheck', ['ok1 default thresholds: no too-many-parameters finding', 'ok2 config lowering to 3: finding appears']);
  TDUnitX.RegisterTestFixture(TDLT5bs1ThresholdTest);

end.
