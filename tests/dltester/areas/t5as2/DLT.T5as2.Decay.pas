unit DLT.T5as2.Decay;

/// <summary>Auto-Document phase 3: decay removes a stale marked summary, leaves a hand-written one, and is idempotent.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_decay.ps1 (11 checks -> 11 tests). Category t5as2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_p3_decay.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as2')]
  TDLT5as2DecayTest = class
  strict private
    FWork: string;
    FIdxRc: Integer;
    FApplyRc: Integer;
    FApplyJson: string;
    FAfterApply: string;
    FLines: TArray<string>;
    FReJson: string;
    FBytes1: TArray<Byte>;
    FBytes2: TArray<Byte>;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>document --unit --apply exits 0.</summary>
    [Test] procedure ApplyExitsZero;
    /// <summary>apply: exactly one edit (the delete-only span of Noop2).</summary>
    [Test] procedure ApplyExactlyOneEdit;
    /// <summary>1-3. whole-file result equals the hand-computed text.</summary>
    [Test] procedure WholeFileEqualsExpected;
    /// <summary>1. Noop2's marked summary line is gone.</summary>
    [Test] procedure MarkedSummaryGone;
    /// <summary>1. no orphaned bare /// line.</summary>
    [Test] procedure NoOrphanTripleSlash;
    /// <summary>1. no stray double blank line.</summary>
    [Test] procedure NoDoubleBlank;
    /// <summary>2. Kept's hand-written summary survives.</summary>
    [Test] procedure KeptSummarySurvives;
    /// <summary>4. second apply reports edits=0.</summary>
    [Test] procedure SecondApplyEditsZero;
    /// <summary>4. second apply reports applied=false.</summary>
    [Test] procedure SecondApplyAppliedFalse;
    /// <summary>4. file byte-identical after reindex and second apply.</summary>
    [Test] procedure ByteIdenticalAfterSecondApply;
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

function ExpectedAfter: string;
begin
  Result:= 'unit decay;' + #13#10 + #13#10 + 'interface' + #13#10 + #13#10 + 'procedure Noop2;' + #13#10 + #13#10 +
    '/// <summary>Hand-written summary; must survive untouched.</summary>' + #13#10 + 'procedure Kept;' + #13#10 + #13#10 +
    'implementation' + #13#10 + #13#10 + 'procedure Noop2;' + #13#10 + 'begin' + #13#10 + 'end;' + #13#10 + #13#10 +
    'procedure Kept;' + #13#10 + 'begin' + #13#10 + 'end;' + #13#10 + #13#10 + 'end.' + #13#10;
end;

procedure TDLT5as2DecayTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('t5as2decay', ['tests\autodoc\fixtures\docp3\decay.pas'], Src);
  var Target: string:= TPath.Combine(Src, 'decay.pas');
  var Db: string:= TPath.Combine(FWork, 'docp3decay.sqlite');
  FIdxRc:= TFX.Index(Src, Db, FWork).ExitCode;
  var R: TDLProcResult:= TFX.Document(['document', '--unit', Target, '--db', Db, '--apply', '--json'], FWork);
  FApplyRc:= R.ExitCode;
  FApplyJson:= R.StdOut;
  FAfterApply:= TFile.ReadAllText(Target);
  FLines:= TFile.ReadAllLines(Target);
  FBytes1:= TFile.ReadAllBytes(Target);
  TFX.Index(Src, Db, FWork);
  FReJson:= TFX.Document(['document', '--unit', Target, '--db', Db, '--apply', '--json'], FWork).StdOut;
  FBytes2:= TFile.ReadAllBytes(Target);
end;

procedure TDLT5as2DecayTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT5as2DecayTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLT5as2DecayTest.ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLT5as2DecayTest.ApplyExactlyOneEdit;
begin
  Assert.IsTrue(TRegEx.IsMatch(FApplyJson, '"edits":1'), FApplyJson);
end;

procedure TDLT5as2DecayTest.WholeFileEqualsExpected;
begin
  Assert.IsTrue(FAfterApply = ExpectedAfter, 'actual length=' + IntToStr(Length(FAfterApply)) + ' expected length=' + IntToStr(Length(ExpectedAfter)));
end;

procedure TDLT5as2DecayTest.MarkedSummaryGone;
begin
  Assert.IsTrue(FAfterApply <> '', 'control: the file was read back, so the absence below is not an empty read');
  Assert.IsFalse(TRegEx.IsMatch(FAfterApply, '<summary><!-- drag-lint:auto --></summary>'), 'marked summary still there');
end;

procedure TDLT5as2DecayTest.NoOrphanTripleSlash;
begin
  Assert.IsTrue(Length(FLines) > 0, 'control: the file has lines, so 0 bare /// lines is not an empty read');
  Assert.AreEqual(0, T5S2.CountTrimmed(FLines, '///'), 'bare /// lines');
end;

procedure TDLT5as2DecayTest.NoDoubleBlank;
begin
  Assert.IsTrue(TRegEx.IsMatch(FAfterApply, 'interface'#13#10#13#10'procedure Noop2;'), 'Noop2 not directly after the interface blank line');
end;

procedure TDLT5as2DecayTest.KeptSummarySurvives;
begin
  Assert.AreEqual(1, T5S2.CountTrimmed(FLines, '/// <summary>Hand-written summary; must survive untouched.</summary>'), 'Kept summary count');
end;

procedure TDLT5as2DecayTest.SecondApplyEditsZero;
begin
  Assert.IsTrue(TRegEx.IsMatch(FReJson, '"edits":0'), FReJson);
end;

procedure TDLT5as2DecayTest.SecondApplyAppliedFalse;
begin
  Assert.IsTrue(TRegEx.IsMatch(FReJson, '"applied":false'), FReJson);
end;

procedure TDLT5as2DecayTest.ByteIdenticalAfterSecondApply;
begin
  Assert.IsTrue(T5S2.SameBytes(FBytes1, FBytes2), 'file changed by the second apply');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as2DecayTest);

end.
