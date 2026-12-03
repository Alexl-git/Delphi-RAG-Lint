unit DLT.Doc1.Multiline;

/// <summary>document keeps multi-line hand prose as /// lines (no orphan continuation lines), one summary and one managed block, idempotently (run_doc_multiline.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_multiline.ps1 (8 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>document keeps multi-line hand prose as /// lines (no orphan continuation lines), one summary and one managed block, idempotently (run_doc_multiline.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1MultilineTest = class
  strict private
    FWork: string;
    FApplyRc: Integer;
    FText: string;
    FOrphans: Integer;
    FFragLines: TArray<TArray<string>>;
    FSame: Boolean;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>apply #1: exit 0.</summary>
    [Test] procedure ApplyExitsZero;
    /// <summary>no orphan (non-///) doc continuation lines.</summary>
    [Test] procedure NoOrphanContinuationLines;
    /// <summary>frag present and ///-prefixed: several source lines to exercise.</summary>
    [Test] procedure Fragment1Prefixed;
    /// <summary>frag present and ///-prefixed: two source lines to be sure.</summary>
    [Test] procedure Fragment2Prefixed;
    /// <summary>frag present and ///-prefixed: multiple source lines as well.</summary>
    [Test] procedure Fragment3Prefixed;
    /// <summary>exactly one summary tag.</summary>
    [Test] procedure OneSummaryTag;
    /// <summary>exactly one AUTO_BEGIN block.</summary>
    [Test] procedure OneManagedBlock;
    /// <summary>IDEMPOTENT: file bytes identical after run 2 vs run 1.</summary>
    [Test] procedure SecondRunByteIdentical;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.FX,
  System.RegularExpressions;

  const
    FRAGS: array[0..2] of string = ('several source lines to exercise', 'two source lines to be sure', 'multiple source lines as well');

  function OrphanCount(const pPath: string): Integer;
  begin
    Result:= 0;
    var InDoc: Boolean:= False;
    for var L: string in TD1.Lines(TD1.Get(pPath)) do
    begin
      if TD1.M(L, '^\s*///') then
        InDoc:= True
      else if TD1.M(L, '^\s*(function|procedure|constructor|destructor|property)\b') then
        InDoc:= False
      else if InDoc and (L.Trim <> '') then
        Inc(Result);
    end;
  end;

  function LinesWith(const pPath, pFrag: string): TArray<string>;
  begin
    Result:= nil;
    for var L: string in TD1.Lines(TD1.Get(pPath)) do
      if L.Contains(pFrag) then
        Result:= Result + [L];
  end;

procedure TDLDoc1MultilineTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('docml', ['tests\autodoc\fixtures\docml\mlprose.pas'], Src);
  var Target: string:= Src + '\mlprose.pas';
  var Db: string:= FWork + '\docml.sqlite';
  TFX.Index(Src, Db, FWork);
  FApplyRc:= TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork).ExitCode;
  FText:= TD1.Get(Target);
  FOrphans:= OrphanCount(Target);
  SetLength(FFragLines, Length(FRAGS));
  for var I: Integer:= 0 to High(FRAGS) do
    FFragLines[I]:= LinesWith(Target, FRAGS[I]);
  var B1: string:= TD1.Md5(Target);
  TFX.Index(Src, Db, FWork);
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork);
  FSame:= B1 = TD1.Md5(Target);
end;

procedure TDLDoc1MultilineTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1MultilineTest.ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLDoc1MultilineTest.NoOrphanContinuationLines;
begin
  Assert.AreEqual(0, FOrphans, 'orphan lines');
end;

procedure TDLDoc1MultilineTest.Fragment1Prefixed;
begin
  Assert.IsTrue((Length(FFragLines[0]) > 0) and TD1.M(FFragLines[0][0], '^\s*///'), FRAGS[0]);
end;

procedure TDLDoc1MultilineTest.Fragment2Prefixed;
begin
  Assert.IsTrue((Length(FFragLines[1]) > 0) and TD1.M(FFragLines[1][0], '^\s*///'), FRAGS[1]);
end;

procedure TDLDoc1MultilineTest.Fragment3Prefixed;
begin
  Assert.IsTrue((Length(FFragLines[2]) > 0) and TD1.M(FFragLines[2][0], '^\s*///'), FRAGS[2]);
end;

procedure TDLDoc1MultilineTest.OneSummaryTag;
begin
  Assert.AreEqual(1, TRegEx.Matches(FText, '<summary>').Count, FText);
end;

procedure TDLDoc1MultilineTest.OneManagedBlock;
begin
  Assert.AreEqual(1, TRegEx.Matches(FText, 'drag-lint:auto BEGIN').Count, FText);
end;

procedure TDLDoc1MultilineTest.SecondRunByteIdentical;
begin
  Assert.IsTrue(FSame, 'bytes differ after run 2');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1MultilineTest);

end.
