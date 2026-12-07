unit DLT.T5as2.MarkedEdit;

/// <summary>Auto-Document phase 3: a marked tag a developer typed into survives (ownership transferred, unmarked), a marked returns is regenerated to the mined case, a fresh stub gets a marked returns, and a second apply is a no-op.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_markededit.ps1 (13 checks -> 13 tests). Category t5as2.</remarks>

interface

uses
  DUnitX.TestFramework;  // dl:ok used-unit-not-resolvable@104a -- REVIEWED 2026-12-07 DTEST5A: DUnitX is not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit

type
  /// <summary>run_doc_p3_markededit.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as2')]
  TDLT5as2MarkedEditTest = class
  strict private
    FWork: string;
    FIdxRc: Integer;
    FApplyRc: Integer;
    FLines: TArray<string>;
    FFoo: string;
    FBar: string;
    FBarAfter: string;
    FBytes1: TArray<Byte>;
    FBytes2: TArray<Byte>;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>document --unit --stubs --apply #1 exits 0.</summary>
    [Test] procedure ApplyExitsZero;
    /// <summary>Foo declaration found with a block.</summary>
    [Test] procedure FooDeclFound;
    /// <summary>1. Foo summary survives with its typed sentence.</summary>
    [Test] procedure FooSummarySurvives;
    /// <summary>1. Foo summary is now unmarked.</summary>
    [Test] procedure FooSummaryUnmarked;
    /// <summary>2. Foo param survives with its typed text, unmarked.</summary>
    [Test] procedure FooParamSurvives;
    /// <summary>3. Foo returns is regenerated to the mined Observed case, marked.</summary>
    [Test] procedure FooReturnsRegenerated;
    /// <summary>3. Foo's typed returns sentence does not survive.</summary>
    [Test] procedure FooTypedReturnsGone;
    /// <summary>3. no separate Returns fact line for Foo.</summary>
    [Test] procedure FooNoSeparateReturnsFact;
    /// <summary>Bar declaration found with a block.</summary>
    [Test] procedure BarDeclFound;
    /// <summary>4. Bar gained a fresh marked returns.</summary>
    [Test] procedure BarFreshMarkedReturns;
    /// <summary>5. file byte-identical after reindex and second apply.</summary>
    [Test] procedure IdempotentSecondApply;
    /// <summary>5. Bar's returns marker survives the repair pass.</summary>
    [Test] procedure BarMarkerSurvivesRepair;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.Doc2.Util,
  DLT.T5as2.Common,
  DLT.WorkDir;

const
  MARK = '<!-- drag-lint:auto -->';
  FOO_DECL = '^function Foo\(AValue: Integer\): Integer;';
  BAR_DECL = '^function Bar\(AValue: Integer\): Integer;';
  OBSERVED_RE = '(?:[^<]*-- )?Observed:\s*AValue\.';

procedure TDLT5as2MarkedEditTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('t5as2markededit', ['tests\autodoc\fixtures\docp3\markededit.pas'], Src);
  var Target: string:= TPath.Combine(Src, 'markededit.pas');
  var Db: string:= TPath.Combine(FWork, 'docp3markededit.sqlite');
  FIdxRc:= TFX.Index(Src, Db, FWork).ExitCode;
  FApplyRc:= TFX.Document(['document', '--unit', Target, '--db', Db, '--stubs', '--apply'], FWork).ExitCode;
  FLines:= TFile.ReadAllLines(Target);
  FFoo:= TD2.BlockAbove(FLines, FOO_DECL);
  FBar:= TD2.BlockAbove(FLines, BAR_DECL);
  FBytes1:= TFile.ReadAllBytes(Target);
  TFX.Index(Src, Db, FWork);
  TFX.Document(['document', '--unit', Target, '--db', Db, '--stubs', '--apply'], FWork);
  FBytes2:= TFile.ReadAllBytes(Target);
  FBarAfter:= TD2.BlockAbove(TFile.ReadAllLines(Target), BAR_DECL);
end;

procedure TDLT5as2MarkedEditTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT5as2MarkedEditTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLT5as2MarkedEditTest.ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLT5as2MarkedEditTest.FooDeclFound;
begin
  Assert.AreNotEqual('', FFoo, 'Foo decl or its block not found');
end;

procedure TDLT5as2MarkedEditTest.FooSummarySurvives;
begin
  Assert.IsTrue(FFoo.Contains('<summary>') and FFoo.Contains('A developer typed this after the marker.'), TD2.Flat(FFoo));
end;

procedure TDLT5as2MarkedEditTest.FooSummaryUnmarked;
begin
  Assert.IsTrue((FFoo <> '') and not FFoo.Contains('<summary>' + MARK), TD2.Flat(FFoo));
end;

procedure TDLT5as2MarkedEditTest.FooParamSurvives;
begin
  Assert.AreEqual(1, T5S2.CountTrimmed(FLines, '/// <param name="AValue">Also typed after the marker.</param>'), 'param line count');
end;

procedure TDLT5as2MarkedEditTest.FooReturnsRegenerated;
begin
  Assert.IsTrue(TRegEx.IsMatch(FFoo, TRegEx.Escape('<returns>' + MARK) + OBSERVED_RE), TD2.Flat(FFoo));
end;

procedure TDLT5as2MarkedEditTest.FooTypedReturnsGone;
begin
  Assert.IsFalse(string.Join(#10, FLines).Contains('Also typed here after the marker.'), 'typed returns sentence survived');
end;

procedure TDLT5as2MarkedEditTest.FooNoSeparateReturnsFact;
begin
  Assert.IsFalse(TRegEx.IsMatch(FFoo, 'Returns:\s*AValue\b'), TD2.Flat(FFoo));
end;

procedure TDLT5as2MarkedEditTest.BarDeclFound;
begin
  Assert.AreNotEqual('', FBar, 'Bar decl or its block not found');
end;

procedure TDLT5as2MarkedEditTest.BarFreshMarkedReturns;
begin
  Assert.IsTrue(FBar.Contains('<returns>' + MARK) and TRegEx.IsMatch(FBar, 'Observed:\s*AValue\.'), TD2.Flat(FBar));
end;

procedure TDLT5as2MarkedEditTest.IdempotentSecondApply;
begin
  Assert.IsTrue(T5S2.SameBytes(FBytes1, FBytes2), 'file changed by the second apply');
end;

procedure TDLT5as2MarkedEditTest.BarMarkerSurvivesRepair;
begin
  Assert.IsTrue(FBarAfter.Contains('<returns>' + MARK), TD2.Flat(FBarAfter));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as2MarkedEditTest);

end.
