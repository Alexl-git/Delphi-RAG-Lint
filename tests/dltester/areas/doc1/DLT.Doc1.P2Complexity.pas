unit DLT.Doc1.P2Complexity;

/// <summary>document emits a Complexity fact only for a routine at or above docs.complexity_min and keeps trivial routines free of it (run_doc_p2_complexity.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p2_complexity.ps1 (11 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>document emits a Complexity fact only for a routine at or above docs.complexity_min and keeps trivial routines free of it (run_doc_p2_complexity.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1P2ComplexityTest = class
  strict private
    FWork: string;
    FIdxRc: Integer;
    FApplyRc: Integer;
    FComplexBlock: string;
    FComplexFound: Boolean;
    FMatchOk: Boolean;
    FCx: Integer;
    FCxLines: Integer;
    FTrivialBlock: string;
    FTrivialFound: Boolean;
    FSame: Boolean;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>document --apply #1 exits 0.</summary>
    [Test] procedure ApplyExitsZero;
    /// <summary>ComplexFn decl found.</summary>
    [Test] procedure ComplexDeclFound;
    /// <summary>ComplexFn has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure ComplexHasManagedBlock;
    /// <summary>ComplexFn has a Complexity: N (cyclomatic, outer body), M lines (full implementation) line.</summary>
    [Test] procedure ComplexHasComplexityLine;
    /// <summary>ComplexFn Complexity N >= 10 (docs.complexity_min default).</summary>
    [Test] procedure ComplexityAtLeastTen;
    /// <summary>ComplexFn Complexity M lines > 0.</summary>
    [Test] procedure ComplexityLinesPositive;
    /// <summary>TrivialFn decl found.</summary>
    [Test] procedure TrivialDeclFound;
    /// <summary>TrivialFn has a managed block (Called-from: ComplexFn keeps it non-empty).</summary>
    [Test] procedure TrivialHasManagedBlock;
    /// <summary>TrivialFn block has NO Complexity line (CC below docs.complexity_min).</summary>
    [Test] procedure TrivialNoComplexity;
    /// <summary>idempotent: file byte-identical after reindex + 2nd apply.</summary>
    [Test] procedure SecondApplyByteIdentical;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.FX,
  System.RegularExpressions;

  function BlockOrNil(const pLines: TArray<string>; const pDecl: string; out pFound: Boolean): string;
  begin
    pFound:= False;
    for var L: string in pLines do
      if TD1.M(L, pDecl) then
        pFound:= True;
    Result:= TD1.BlockAbove(pLines, pDecl).Replace('<para>', '').Replace('</para>', '');
  end;

procedure TDLDoc1P2ComplexityTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('docp2cx', ['tests\autodoc\fixtures\docp2\complexity.pas'], Src);
  var Target: string:= Src + '\complexity.pas';
  var Db: string:= FWork + '\docp2complexity.sqlite';
  FIdxRc:= TFX.Index(Src, Db, FWork).ExitCode;
  FApplyRc:= TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork).ExitCode;
  var Ls: TArray<string>:= TD1.Lines(TD1.Get(Target));
  FComplexBlock:= BlockOrNil(Ls, '^function ComplexFn\(A, B, C: Integer\): Integer;', FComplexFound);
  var Mt: TMatch:= TRegEx.Match(FComplexBlock, 'Complexity: (\d+) \(cyclomatic, outer body\), (\d+) lines \(full implementation\)');
  FMatchOk:= Mt.Success;
  if Mt.Success then
  begin
    FCx:= StrToInt(Mt.Groups[1].Value);
    FCxLines:= StrToInt(Mt.Groups[2].Value);
  end;
  FTrivialBlock:= BlockOrNil(Ls, '^function TrivialFn\(A: Integer\): Integer;', FTrivialFound);
  var Before: string:= TD1.Md5(Target);
  TFX.Index(Src, Db, FWork);
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork);
  FSame:= Before = TD1.Md5(Target);
end;

procedure TDLDoc1P2ComplexityTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1P2ComplexityTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLDoc1P2ComplexityTest.ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLDoc1P2ComplexityTest.ComplexDeclFound;
begin
  Assert.IsTrue(FComplexFound, 'ComplexFn declaration');
end;

procedure TDLDoc1P2ComplexityTest.ComplexHasManagedBlock;
begin
  Assert.IsTrue(TD1.M(FComplexBlock, '<!-- drag-lint:auto BEGIN -->'), FComplexBlock);
end;

procedure TDLDoc1P2ComplexityTest.ComplexHasComplexityLine;
begin
  Assert.IsTrue(FMatchOk, FComplexBlock);
end;

procedure TDLDoc1P2ComplexityTest.ComplexityAtLeastTen;
begin
  Assert.IsTrue(FMatchOk and (FCx >= 10), FComplexBlock);  // dl:ok magic-literal@412e -- REVIEWED 2026-12-03 DTEST1b: docs.complexity_min default of the old runner check
end;

procedure TDLDoc1P2ComplexityTest.ComplexityLinesPositive;
begin
  Assert.IsTrue(FMatchOk and (FCxLines > 0), FComplexBlock);
end;

procedure TDLDoc1P2ComplexityTest.TrivialDeclFound;
begin
  Assert.IsTrue(FTrivialFound, 'TrivialFn declaration');
end;

procedure TDLDoc1P2ComplexityTest.TrivialHasManagedBlock;
begin
  Assert.IsTrue(TD1.M(FTrivialBlock, '<!-- drag-lint:auto BEGIN -->'), FTrivialBlock);
end;

procedure TDLDoc1P2ComplexityTest.TrivialNoComplexity;
begin
  Assert.IsFalse(TD1.M(FTrivialBlock, 'Complexity:'), FTrivialBlock);
end;

procedure TDLDoc1P2ComplexityTest.SecondApplyByteIdentical;
begin
  Assert.IsTrue(FSame, 'bytes differ after the second apply');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1P2ComplexityTest);

end.
