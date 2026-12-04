unit DLT.Doc1.DriftEngine;

/// <summary>doc-drift engine kinds and fixable flags on the drift fixture (run_doc_drift_engine.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_drift_engine.ps1 (11 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>doc-drift engine kinds and fixable flags on the drift fixture (run_doc_drift_engine.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1DriftEngineTest = class
  strict private
    FWork: string;
    FF: TArray<TD1Drift>;
    FP: TArray<TD1Drift>;
    FL: TArray<TD1Drift>;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>F: emits at least one finding.</summary>
    [Test] procedure FEmitsFinding;
    /// <summary>F: ddParamRenamedOrRemoved present, NOT fixable.</summary>
    [Test] procedure FParamRenamedOrRemoved;
    /// <summary>F: ddParamMissing present, report-only (no longer FIXABLE).</summary>
    [Test] procedure FParamMissingReportOnly;
    /// <summary>F: no ddReturnsButNoValue (function has a real returns).</summary>
    [Test] procedure FNoReturnsButNoValue;
    /// <summary>F: no ddValueButNoReturns (function HAS a returns).</summary>
    [Test] procedure FNoValueButNoReturns;
    /// <summary>P: ddReturnsButNoValue present, NOT fixable.</summary>
    [Test] procedure PReturnsButNoValue;
    /// <summary>P: no ddValueButNoReturns.</summary>
    [Test] procedure PNoValueButNoReturns;
    /// <summary>Lookup: ddExceptionNotRaised present, NOT fixable.</summary>
    [Test] procedure LookupExceptionNotRaised;
    /// <summary>Lookup: ddValueButNoReturns present, FIXABLE (fn, no returns).</summary>
    [Test] procedure LookupValueButNoReturnsFixable;
    /// <summary>Lookup: no ddParamMissing (Key IS documented).</summary>
    [Test] procedure LookupNoParamMissing;
    /// <summary>Lookup: no ddParamRenamedOrRemoved (Key matches).</summary>
    [Test] procedure LookupNoParamRenamed;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.FX;

procedure TDLDoc1DriftEngineTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('docdrift', ['tests\autodoc\fixtures\docdrift\drift.pas'], Src);
  var Db: string:= FWork + '\docdrift.sqlite';
  TFX.Index(Src, Db, FWork);
  FF:= TD1.Drift(Db, FWork, 'drift.F');
  FP:= TD1.Drift(Db, FWork, 'drift.P');
  FL:= TD1.Drift(Db, FWork, 'drift.Lookup');
end;

procedure TDLDoc1DriftEngineTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1DriftEngineTest.FEmitsFinding;
begin
  Assert.IsTrue(Length(FF) >= 1, 'F findings');
end;

procedure TDLDoc1DriftEngineTest.FParamRenamedOrRemoved;
begin
  Assert.IsTrue(TD1.HasKind(FF, 'ddParamRenamedOrRemoved', False), 'kind');
end;

procedure TDLDoc1DriftEngineTest.FParamMissingReportOnly;
begin
  Assert.IsTrue(TD1.HasKind(FF, 'ddParamMissing', False), 'kind');
end;

procedure TDLDoc1DriftEngineTest.FNoReturnsButNoValue;
begin
  Assert.IsTrue(TD1.LacksKind(FF, 'ddReturnsButNoValue'), 'kind present');
end;

procedure TDLDoc1DriftEngineTest.FNoValueButNoReturns;
begin
  Assert.IsTrue(TD1.LacksKind(FF, 'ddValueButNoReturns'), 'kind present');
end;

procedure TDLDoc1DriftEngineTest.PReturnsButNoValue;
begin
  Assert.IsTrue(TD1.HasKind(FP, 'ddReturnsButNoValue', False), 'kind');
end;

procedure TDLDoc1DriftEngineTest.PNoValueButNoReturns;
begin
  Assert.IsTrue(TD1.LacksKind(FP, 'ddValueButNoReturns'), 'kind present');
end;

procedure TDLDoc1DriftEngineTest.LookupExceptionNotRaised;
begin
  Assert.IsTrue(TD1.HasKind(FL, 'ddExceptionNotRaised', False), 'kind');
end;

procedure TDLDoc1DriftEngineTest.LookupValueButNoReturnsFixable;
begin
  Assert.IsTrue(TD1.HasKind(FL, 'ddValueButNoReturns', True), 'kind');
end;

procedure TDLDoc1DriftEngineTest.LookupNoParamMissing;
begin
  Assert.IsTrue(TD1.LacksKind(FL, 'ddParamMissing'), 'kind present');
end;

procedure TDLDoc1DriftEngineTest.LookupNoParamRenamed;
begin
  Assert.IsTrue(TD1.LacksKind(FL, 'ddParamRenamedOrRemoved'), 'kind present');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1DriftEngineTest);

end.
