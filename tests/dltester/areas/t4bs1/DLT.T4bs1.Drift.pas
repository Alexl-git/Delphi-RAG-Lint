unit DLT.T4bs1.Drift;

/// <summary>Twin of run_drift.ps1: `selftest drift` reports a root with source files on disk that the index does not hold (DRIFT-MISSING), is silent (DRIFT-OK) for a root the index holds, and never flags a root that has no .pas / .inc / .dfm at all.</summary>
/// <remarks>Same 7 checks as the runner (one test per Check line). The engine is SPAWNED (DLT.T3s1.Common); the fixture roots tests\fixtures\reconcile, manifest\proj and drift-nosrc are only read; the index DB lives in the scratch folder. Category t4bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_drift.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs1')]
  TDLT4bs1DriftTest = class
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
    procedure T1DriftCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4bs1.Common;

procedure TDLT4bs1DriftTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs1drift');
  try
    var RootA: string:= TDLPaths.Repo('tests\fixtures\reconcile');
    var RootB: string:= TDLPaths.Repo('tests\fixtures\manifest\proj');
    var RootC: string:= TDLPaths.Repo('tests\fixtures\drift-nosrc');
    var Idx: Integer:= TT3.Go(Fx, ['index', RootA, '--db', Fx.Db]).ExitCode;
    FRec.Add('index rootA exits 0', Idx = 0, 'exit=' + IntToStr(Idx));
    var D1: string:= TT3.Go(Fx, ['selftest', 'drift', '--db', Fx.Db, '--root', RootA, '--root', RootB]).Both;
    FRec.Add('rootB missing', TT4.Rx(D1, 'MISSING.*proj'), D1);
    FRec.Add('rootA not missing', not TT4.Rx(D1, 'MISSING.*reconcile'), D1);
    FRec.Add('drift count 1', TT4.Rx(D1, 'DRIFT-MISSING 1'), D1);
    var D2: string:= TT3.Go(Fx, ['selftest', 'drift', '--db', Fx.Db, '--root', RootA]).Both;
    FRec.Add('rootA clean', TT4.Rx(D2, 'DRIFT-OK'), D2);
    var D3: string:= TT3.Go(Fx, ['selftest', 'drift', '--db', Fx.Db, '--root', RootB, '--root', RootC]).Both;
    FRec.Add('rootB (has .pas) flagged', TT4.Rx(D3, 'MISSING.*proj'), D3);
    FRec.Add('rootC (no source) NOT flagged', not TT4.Rx(D3, 'MISSING.*drift-nosrc'), D3);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs1DriftTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs1DriftTest.T1DriftCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DriftCheck', ['index rootA exits 0', 'rootB missing', 'rootA not missing', 'drift count 1', 'rootA clean', 'rootB (has .pas) flagged',
    'rootC (no source) NOT flagged']);
  TDUnitX.RegisterTestFixture(TDLT4bs1DriftTest);

end.
