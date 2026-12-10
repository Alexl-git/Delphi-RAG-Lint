unit DLT.T5as2.IdempotentEdgecases;

/// <summary>Auto-Document phase 3: idempotency edge cases. Whitespace drift in a mined case does not count as a hand edit (A); real drift (a second Result site) refreshes the managed returns once and then settles (B).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_idempotent_edgecases.ps1 (16 checks -> 16 tests). Category t5as2.</remarks>

interface

uses
  DUnitX.TestFramework;  // dl:ok used-unit-not-resolvable@104a -- REVIEWED 2026-12-07 DTEST5A: DUnitX is not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit

type
  /// <summary>run_doc_p3_idempotent_edgecases.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as2')]
  TDLT5as2IdempotentEdgecasesTest = class
  strict private
    FWork: string;
    FIdxA: Integer;
    FApplyA: Integer;
    FTextFirstA: string;
    FJsonA: string;
    FBytesA1: TArray<Byte>;
    FBytesA2: TArray<Byte>;
    FTextSecondA: string;
    FIdxB: Integer;
    FApplyB: Integer;
    FTextBeforeB: string;
    FDriftRcB: Integer;
    FDriftJsonB: string;
    FTextDriftB: string;
    FJsonB3: string;
    FBytesB1: TArray<Byte>;
    FBytesB2: TArray<Byte>;
    procedure ScenarioA;
    procedure ScenarioB;
  public
    /// <summary>Stages both scenarios and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A: index exits 0.</summary>
    [Test] procedure AIndexExitsZero;
    /// <summary>A: apply #1 exits 0.</summary>
    [Test] procedure AApplyExitsZero;
    /// <summary>A: fresh returns carries the two-space mined case, marked.</summary>
    [Test] procedure AFreshReturnsKeepsWhitespace;
    /// <summary>A: 2nd apply action is unchanged.</summary>
    [Test] procedure ASecondActionUnchanged;
    /// <summary>A: 2nd apply edits=0.</summary>
    [Test] procedure ASecondEditsZero;
    /// <summary>A: byte-identical after reindex and 2nd apply.</summary>
    [Test] procedure AByteIdentical;
    /// <summary>A: marker still present after the 2nd apply.</summary>
    [Test] procedure AMarkerSurvives;
    /// <summary>B: index exits 0.</summary>
    [Test] procedure BIndexExitsZero;
    /// <summary>B: apply #1 exits 0.</summary>
    [Test] procedure BApplyExitsZero;
    /// <summary>B: fresh returns carries ONE mined case.</summary>
    [Test] procedure BFreshReturnsOneCase;
    /// <summary>B: post-drift apply exits 0.</summary>
    [Test] procedure BDriftApplyExitsZero;
    /// <summary>B: post-drift apply action is extended.</summary>
    [Test] procedure BDriftActionExtended;
    /// <summary>B: returns refreshed to both mined cases, marker intact.</summary>
    [Test] procedure BReturnsRefreshed;
    /// <summary>B: 3rd apply action is unchanged.</summary>
    [Test] procedure BThirdActionUnchanged;
    /// <summary>B: 3rd apply edits=0.</summary>
    [Test] procedure BThirdEditsZero;
    /// <summary>B: byte-identical after the post-drift reindex and 3rd apply.</summary>
    [Test] procedure BByteIdentical;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.Process,
  DLT.T5as2.Common,
  DLT.WorkDir;

const
  MARK_RETURNS = '<returns><!-- drag-lint:auto -->';
  CRLF = #13#10;

function QApply(const pQname, pDb, pWork: string): TDLProcResult;
begin
  Result:= TFX.Document(['document', '--qname', pQname, '--db', pDb, '--apply', '--json'], pWork);
end;

function ReturnsRe(const pCase: string): string;
begin
  Result:= TRegEx.Escape(MARK_RETURNS) + '(?:[^<]*-- )?Observed:\s*' + pCase + '</returns>';
end;

procedure TDLT5as2IdempotentEdgecasesTest.ScenarioA;
begin
  var Src: string;
  FWork:= TFX.Stage('t5as2idemA', [], Src);
  var Target: string:= TPath.Combine(Src, 'ws.pas');
  var Db: string:= TPath.Combine(FWork, 'ws.sqlite');
  TFile.WriteAllText(Target, 'unit ws;' + CRLF + 'interface' + CRLF + 'function Add1(AValue: Integer): Integer;' + CRLF + 'implementation' + CRLF +
    'function Add1(AValue: Integer): Integer;' + CRLF + 'begin' + CRLF + '  Result := AValue  +  1;' + CRLF + 'end;' + CRLF + 'end.' + CRLF, TEncoding.ASCII);
  FIdxA:= TFX.Index(Src, Db, FWork).ExitCode;
  FApplyA:= QApply('ws.Add1', Db, FWork).ExitCode;
  FBytesA1:= TFile.ReadAllBytes(Target);
  FTextFirstA:= TFile.ReadAllText(Target);
  TFX.Index(Src, Db, FWork);
  FJsonA:= QApply('ws.Add1', Db, FWork).StdOut;
  FBytesA2:= TFile.ReadAllBytes(Target);
  FTextSecondA:= TFile.ReadAllText(Target);
end;

procedure TDLT5as2IdempotentEdgecasesTest.ScenarioB;
begin
  var Src: string;
  var WorkB: string:= TFX.Stage('t5as2idemB', [], Src);
  try
    var Target: string:= TPath.Combine(Src, 'dr.pas');
    var Db: string:= TPath.Combine(WorkB, 'dr.sqlite');
    TFile.WriteAllText(Target, 'unit dr;' + CRLF + 'interface' + CRLF + 'function Pick(AValue: Integer): Integer;' + CRLF + 'implementation' + CRLF +
      'function Pick(AValue: Integer): Integer;' + CRLF + 'begin' + CRLF + '  Result := AValue;' + CRLF + 'end;' + CRLF + 'end.' + CRLF, TEncoding.ASCII);
    FIdxB:= TFX.Index(Src, Db, WorkB).ExitCode;
    FApplyB:= QApply('dr.Pick', Db, WorkB).ExitCode;
    FTextBeforeB:= TFile.ReadAllText(Target);
    var Drifted: string:= TFile.ReadAllText(Target).Replace('begin' + CRLF + '  Result := AValue;' + CRLF + 'end;',
      'begin' + CRLF + '  if AValue > 0 then' + CRLF + '    Result := AValue' + CRLF + '  else' + CRLF + '    Result := 0;' + CRLF + 'end;');
    TFile.WriteAllText(Target, Drifted, TEncoding.ASCII);
    TFX.Index(Src, Db, WorkB);
    var R: TDLProcResult:= QApply('dr.Pick', Db, WorkB);
    FDriftRcB:= R.ExitCode;
    FDriftJsonB:= R.StdOut;
    FTextDriftB:= TFile.ReadAllText(Target);
    FBytesB1:= TFile.ReadAllBytes(Target);
    TFX.Index(Src, Db, WorkB);
    FJsonB3:= QApply('dr.Pick', Db, WorkB).StdOut;
    FBytesB2:= TFile.ReadAllBytes(Target);
  finally
    TDLWorkDir.Drop(WorkB);
  end;
end;

procedure TDLT5as2IdempotentEdgecasesTest.SetupFixture;
begin
  ScenarioA;
  ScenarioB;
end;

procedure TDLT5as2IdempotentEdgecasesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT5as2IdempotentEdgecasesTest.AIndexExitsZero;
begin
  Assert.AreEqual(0, FIdxA, 'index exit');
end;

procedure TDLT5as2IdempotentEdgecasesTest.AApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyA, 'apply exit');
end;

procedure TDLT5as2IdempotentEdgecasesTest.AFreshReturnsKeepsWhitespace;
begin
  Assert.IsTrue(TRegEx.IsMatch(FTextFirstA, TRegEx.Escape(MARK_RETURNS) + '(?:[^<]*-- )?Observed:\s*AValue {2}\+ {2}1\.'), FTextFirstA);
end;

procedure TDLT5as2IdempotentEdgecasesTest.ASecondActionUnchanged;
begin
  Assert.IsTrue(FJsonA.Contains('"action":"unchanged"'), FJsonA);
end;

procedure TDLT5as2IdempotentEdgecasesTest.ASecondEditsZero;
begin
  Assert.IsTrue(FJsonA.Contains('"edits":0'), FJsonA);
end;

procedure TDLT5as2IdempotentEdgecasesTest.AByteIdentical;
begin
  Assert.IsTrue(T5S2.SameBytes(FBytesA1, FBytesA2), 'file changed by the second apply');
end;

procedure TDLT5as2IdempotentEdgecasesTest.AMarkerSurvives;
begin
  Assert.IsTrue(FTextSecondA.Contains(MARK_RETURNS), FTextSecondA);
end;

procedure TDLT5as2IdempotentEdgecasesTest.BIndexExitsZero;
begin
  Assert.AreEqual(0, FIdxB, 'index exit');
end;

procedure TDLT5as2IdempotentEdgecasesTest.BApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyB, 'apply exit');
end;

procedure TDLT5as2IdempotentEdgecasesTest.BFreshReturnsOneCase;
begin
  Assert.IsTrue(TRegEx.IsMatch(FTextBeforeB, ReturnsRe('AValue\.')), FTextBeforeB);
end;

procedure TDLT5as2IdempotentEdgecasesTest.BDriftApplyExitsZero;
begin
  Assert.AreEqual(0, FDriftRcB, 'post-drift apply exit');
end;

procedure TDLT5as2IdempotentEdgecasesTest.BDriftActionExtended;
begin
  Assert.IsTrue(FDriftJsonB.Contains('"action":"extended"'), FDriftJsonB);
end;

procedure TDLT5as2IdempotentEdgecasesTest.BReturnsRefreshed;
begin
  Assert.IsTrue(TRegEx.IsMatch(FTextDriftB, ReturnsRe('AValue;\s*0\.')), FTextDriftB);
end;

procedure TDLT5as2IdempotentEdgecasesTest.BThirdActionUnchanged;
begin
  Assert.IsTrue(FJsonB3.Contains('"action":"unchanged"'), FJsonB3);
end;

procedure TDLT5as2IdempotentEdgecasesTest.BThirdEditsZero;
begin
  Assert.IsTrue(FJsonB3.Contains('"edits":0'), FJsonB3);
end;

procedure TDLT5as2IdempotentEdgecasesTest.BByteIdentical;
begin
  Assert.IsTrue(T5S2.SameBytes(FBytesB1, FBytesB2), 'file changed by the third apply');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as2IdempotentEdgecasesTest);

end.
