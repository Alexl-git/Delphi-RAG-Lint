unit DLT.Doc1.DriftInputOnly;

/// <summary>doc-drift "documented as input-only" is reported for var/out params only when no output marker is present (run_doc_drift_input_only.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_drift_input_only.ps1 (8 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>doc-drift "documented as input-only" is reported for var/out params only when no output marker is present (run_doc_drift_input_only.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1DriftInputOnlyTest = class
  strict private
    FWork: string;
    FNames: TArray<string>;
    FHits: Integer;
    FTotal: Integer;
    FSeen: string;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>ANodes NOT reported (IN: ... OUT: ... is two-way -- the INBOX case).</summary>
    [Test] procedure ANodesNotReported;
    /// <summary>ABuf NOT reported (returned is an output marker).</summary>
    [Test] procedure ABufNotReported;
    /// <summary>AValue reported (positive control: var + input-only).</summary>
    [Test] procedure AValueReported;
    /// <summary>ACount reported (out + input-only).</summary>
    [Test] procedure ACountReported;
    /// <summary>AMode reported (layout/without are not markers -- whole words only).</summary>
    [Test] procedure AModeReported;
    /// <summary>AText NOT reported (by-value param is never graded).</summary>
    [Test] procedure ATextNotReported;
    /// <summary>AResult NOT reported (leads with Out).</summary>
    [Test] procedure AResultNotReported;
    /// <summary>non-vacuity: at least 3 input-only findings.</summary>
    [Test] procedure NonVacuous;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.FX,
  System.RegularExpressions,
  System.Generics.Collections;

  function Has(const pNames: TArray<string>; const pName: string): Boolean;
  begin
    Result:= TArray.IndexOf<string>(pNames, pName) >= 0;
  end;

procedure TDLDoc1DriftInputOnlyTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('docinonly', ['tests\autodoc\fixtures\docinonly\uInOnly.pas'], Src);
  var Db: string:= FWork + '\t.sqlite';
  TFX.Index(Src, Db, FWork);
  var F: TArray<TD1Finding>:= TD1.Findings(Db, FWork);
  FTotal:= Length(F);
  for var R: TD1Finding in F do
    if (R.Rule = 'doc-drift') and R.Message.Contains('documented as input-only') then
    begin
      Inc(FHits);
      var Mt: TMatch:= TRegEx.Match(R.Message, 'var/out param "([^"]+)" documented as input-only');
      if Mt.Success then
        FNames:= FNames + [Mt.Groups[1].Value];
    end;
  FSeen:= 'reported=[' + string.Join(',', FNames) + ']';
end;

procedure TDLDoc1DriftInputOnlyTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1DriftInputOnlyTest.ANodesNotReported;
begin
  Assert.IsFalse(Has(FNames, 'ANodes'), FSeen);
end;

procedure TDLDoc1DriftInputOnlyTest.ABufNotReported;
begin
  Assert.IsFalse(Has(FNames, 'ABuf'), FSeen);
end;

procedure TDLDoc1DriftInputOnlyTest.AValueReported;
begin
  Assert.IsTrue(Has(FNames, 'AValue'), FSeen);
end;

procedure TDLDoc1DriftInputOnlyTest.ACountReported;
begin
  Assert.IsTrue(Has(FNames, 'ACount'), FSeen);
end;

procedure TDLDoc1DriftInputOnlyTest.AModeReported;
begin
  Assert.IsTrue(Has(FNames, 'AMode'), FSeen);
end;

procedure TDLDoc1DriftInputOnlyTest.ATextNotReported;
begin
  Assert.IsFalse(Has(FNames, 'AText'), FSeen);
end;

procedure TDLDoc1DriftInputOnlyTest.AResultNotReported;
begin
  Assert.IsFalse(Has(FNames, 'AResult'), FSeen);
end;

procedure TDLDoc1DriftInputOnlyTest.NonVacuous;
begin
  Assert.IsTrue(FHits >= 3, 'count=' + IntToStr(FHits) + '; lint-all findings=' + IntToStr(FTotal));  // dl:ok magic-literal@fb47 -- REVIEWED 2026-12-03 DTEST1b: minimum finding count of the old runner check
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1DriftInputOnlyTest);

end.
