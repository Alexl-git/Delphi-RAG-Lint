unit DLT.Doc2.P3Strip;

/// <summary>Auto-Document phase 3: `document --strip` removes exactly the engine-written tags and keeps every hand-written line; apply then strip is a byte-exact round trip.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_strip.ps1 (20 checks -> 20 tests). Category doc2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_p3_strip.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2P3StripTest = class
  strict private
    FWork: string;
    FIdxRc: Integer;
    FStubsRc: Integer;
    FDryRc: Integer;
    FStripRc: Integer;
    FStrip2Rc: Integer;
    FDryOut: string;
    FTextApply: string;
    FFinal: string;
    FPlain: string;
    FMd5Pristine: string;
    FMd5Apply: string;
    FMd5Dry: string;
    FMd5Strip: string;
    FMd5Strip2: string;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>document --stubs --apply exits 0.</summary>
    [Test] procedure StubsApplyExitsZero;
    /// <summary>The file differs from the pre-apply snapshot.</summary>
    [Test] procedure FileDiffersFromPristine;
    /// <summary>Mixed gained a managed returns tag.</summary>
    [Test] procedure MixedGainedReturns;
    /// <summary>Plain gained a fresh managed comment.</summary>
    [Test] procedure PlainFreshComment;
    /// <summary>Plain gained a managed returns tag.</summary>
    [Test] procedure PlainReturns;
    /// <summary>Plain gained NO summary tag (nothing to say).</summary>
    [Test] procedure PlainNoSummary;
    /// <summary>Plain gained an engine-marked param tag carrying its TYPE.</summary>
    [Test] procedure PlainParamTyped;
    /// <summary>dry-run --strip exits 0.</summary>
    [Test] procedure DryRunExitsZero;
    /// <summary>dry-run --strip writes nothing (file unchanged).</summary>
    [Test] procedure DryRunWritesNothing;
    /// <summary>dry-run --strip reports the exact tag/block counts on stdout.</summary>
    [Test] procedure DryRunCounts;
    /// <summary>strip --apply exits 0.</summary>
    [Test] procedure StripApplyExitsZero;
    /// <summary>ROUND-TRIP: the file is byte-identical to the pre-apply snapshot.</summary>
    [Test] procedure RoundTripByteIdentical;
    /// <summary>A second strip --apply exits 0.</summary>
    [Test] procedure SecondStripExitsZero;
    /// <summary>A second strip --apply is a no-op (byte-identical).</summary>
    [Test] procedure SecondStripNoOp;
    /// <summary>An ordinary // comment survives.</summary>
    [Test] procedure OrdinaryCommentSurvives;
    /// <summary>A hand-written summary survives.</summary>
    [Test] procedure HandSummarySurvives;
    /// <summary>A hand-written param survives.</summary>
    [Test] procedure HandParamSurvives;
    /// <summary>A hand-written single-line remarks survives untouched.</summary>
    [Test] procedure HandRemarksSurvives;
    /// <summary>No drag-lint:auto marker survives anywhere.</summary>
    [Test] procedure NoMarkerSurvives;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.FX,
  DLT.Doc2.Util,
  DLT.WorkDir,
  DLT.Process;

procedure TDLD2P3StripTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('d2strip', ['tests\autodoc\fixtures\docp3\strip.pas'], Src);
  var Target: string:= TPath.Combine(Src, 'strip.pas');
  var Db: string:= TPath.Combine(FWork, 'docp3strip.sqlite');
  FMd5Pristine:= TD2.Md5(Target);
  FIdxRc:= TFX.Index(Src, Db, FWork).ExitCode;
  FStubsRc:= TFX.Document(['document', '--unit', Target, '--db', Db, '--stubs', '--apply'], FWork).ExitCode;
  FMd5Apply:= TD2.Md5(Target);
  FTextApply:= TFile.ReadAllText(Target);
  FPlain:= TD2.BlockAbove(TFile.ReadAllLines(Target), '^function Plain\(AValue: Integer\): Integer;');
  var R: TDLProcResult:= TFX.Document(['document', '--unit', Target, '--db', Db, '--strip'], FWork);
  FDryOut:= R.Both;
  FDryRc:= R.ExitCode;
  FMd5Dry:= TD2.Md5(Target);
  FStripRc:= TFX.Document(['document', '--unit', Target, '--db', Db, '--strip', '--apply'], FWork).ExitCode;
  FMd5Strip:= TD2.Md5(Target);
  FStrip2Rc:= TFX.Document(['document', '--unit', Target, '--db', Db, '--strip', '--apply'], FWork).ExitCode;
  FMd5Strip2:= TD2.Md5(Target);
  FFinal:= TFile.ReadAllText(Target);
end;

procedure TDLD2P3StripTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2P3StripTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLD2P3StripTest.StubsApplyExitsZero;
begin
  Assert.AreEqual(0, FStubsRc, 'document exit');
end;

procedure TDLD2P3StripTest.FileDiffersFromPristine;
begin
  Assert.AreNotEqual(FMd5Pristine, FMd5Apply, 'apply changed nothing');
end;

procedure TDLD2P3StripTest.MixedGainedReturns;
begin
  Assert.IsTrue(FTextApply.Contains('<returns><!-- drag-lint:auto -->'), 'no managed returns tag');
end;

procedure TDLD2P3StripTest.PlainFreshComment;
begin
  Assert.AreNotEqual('', FPlain, 'no block above Plain');
end;

procedure TDLD2P3StripTest.PlainReturns;
begin
  Assert.IsTrue(FPlain.Contains('<returns><!-- drag-lint:auto -->'), TD2.Flat(FPlain));
end;

procedure TDLD2P3StripTest.PlainNoSummary;
begin
  Assert.IsFalse(FPlain.Contains('<summary>'), TD2.Flat(FPlain));
end;

procedure TDLD2P3StripTest.PlainParamTyped;
begin
  Assert.IsTrue(FPlain.Contains('<param name="AValue"><!-- drag-lint:auto type -->Integer</param>'), TD2.Flat(FPlain));
end;

procedure TDLD2P3StripTest.DryRunExitsZero;
begin
  Assert.AreEqual(0, FDryRc, 'document exit');
end;

procedure TDLD2P3StripTest.DryRunWritesNothing;
begin
  Assert.AreEqual(FMd5Apply, FMd5Dry, 'dry run changed the file');
end;

procedure TDLD2P3StripTest.DryRunCounts;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDryOut, 'stripped:\s*3\s*tags,\s*0\s*blocks'), FDryOut);
end;

procedure TDLD2P3StripTest.StripApplyExitsZero;
begin
  Assert.AreEqual(0, FStripRc, 'document exit');
end;

procedure TDLD2P3StripTest.RoundTripByteIdentical;
begin
  Assert.AreEqual(FMd5Pristine, FMd5Strip, 'strip did not restore the pristine file');
end;

procedure TDLD2P3StripTest.SecondStripExitsZero;
begin
  Assert.AreEqual(0, FStrip2Rc, 'document exit');
end;

procedure TDLD2P3StripTest.SecondStripNoOp;
begin
  Assert.AreEqual(FMd5Strip, FMd5Strip2, 'second strip changed the file');
end;

procedure TDLD2P3StripTest.OrdinaryCommentSurvives;
begin
  Assert.IsTrue(FFinal.Contains('// An ordinary implementation-style comment that must survive untouched.'), 'comment lost');
end;

procedure TDLD2P3StripTest.HandSummarySurvives;
begin
  Assert.IsTrue(FFinal.Contains('/// <summary>Hand-written summary; must survive.</summary>'), 'summary lost');
end;

procedure TDLD2P3StripTest.HandParamSurvives;
begin
  Assert.IsTrue(FFinal.Contains('/// <param name="AValue">Hand-written param desc; must survive.</param>'), 'param lost');
end;

procedure TDLD2P3StripTest.HandRemarksSurvives;
begin
  Assert.IsTrue(FFinal.Contains('/// <remarks>Hand-written remarks prose; must survive.</remarks>'), 'remarks lost');
end;

procedure TDLD2P3StripTest.NoMarkerSurvives;
begin
  Assert.IsFalse(FFinal.Contains('drag-lint:auto'), 'marker survived');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2P3StripTest);

end.
