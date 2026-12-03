unit DLT.Doc1.Deprecated;

/// <summary>document --unit emits Deprecated lines for deprecated routines only, idempotently (run_doc_deprecated.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_deprecated.ps1 (10 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>document --unit emits Deprecated lines for deprecated routines only, idempotently (run_doc_deprecated.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1DeprecatedTest = class
  strict private
    FWork: string;
    FApplyRc: Integer;
    FSrcText: string;
    FFineIdx: Integer;
    FFineBlock: string;
    FSame: Boolean;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>apply #1: exit 0.</summary>
    [Test] procedure ApplyExitsZero;
    /// <summary>file has a triple-slash comment.</summary>
    [Test] procedure HasTripleSlash;
    /// <summary>has managed facts block (AUTO_BEGIN).</summary>
    [Test] procedure HasManagedBlock;
    /// <summary>OldWay has Deprecated: use NewWay.</summary>
    [Test] procedure OldWayDeprecatedUse;
    /// <summary>OldBare has bare Deprecated. line.</summary>
    [Test] procedure OldBareDeprecated;
    /// <summary>Fine decl found.</summary>
    [Test] procedure FineDeclFound;
    /// <summary>Fine has a managed facts block.</summary>
    [Test] procedure FineHasManagedBlock;
    /// <summary>Fine has a Calls fact.</summary>
    [Test] procedure FineHasCallsFact;
    /// <summary>Fine has NO deprecation line.</summary>
    [Test] procedure FineNoDeprecation;
    /// <summary>idempotent: file byte-identical on 2nd run.</summary>
    [Test] procedure SecondRunByteIdentical;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.FX;

procedure TDLDoc1DeprecatedTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('docdep', ['tests\autodoc\fixtures\docdep\dep.pas'], Src);
  var Target: string:= Src + '\dep.pas';
  var Db: string:= FWork + '\docdep.sqlite';
  TFX.Index(Src, Db, FWork);
  FApplyRc:= TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork).ExitCode;
  FSrcText:= TD1.Get(Target);
  var Lines: TArray<string>:= TD1.Lines(FSrcText);
  FFineIdx:= -1;
  for var I: Integer:= 0 to High(Lines) do
    if TD1.M(Lines[I], '^procedure Fine;') then
    begin
      FFineIdx:= I;
      Break;
    end;
  FFineBlock:= TD1.BlockAbove(Lines, '^procedure Fine;');
  var Before: string:= TD1.Md5(Target);
  TFX.Index(Src, Db, FWork);
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork);
  FSame:= Before = TD1.Md5(Target);
end;

procedure TDLDoc1DeprecatedTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1DeprecatedTest.ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLDoc1DeprecatedTest.HasTripleSlash;
begin
  Assert.IsTrue(TD1.M(FSrcText, '///'), 'no ///');
end;

procedure TDLDoc1DeprecatedTest.HasManagedBlock;
begin
  Assert.IsTrue(TD1.M(FSrcText, '<!-- drag-lint:auto BEGIN -->'), 'no AUTO_BEGIN');
end;

procedure TDLDoc1DeprecatedTest.OldWayDeprecatedUse;
begin
  Assert.IsTrue(TD1.M(FSrcText, '(?s)Deprecated: use NewWay.*?procedure OldWay;'), FSrcText);
end;

procedure TDLDoc1DeprecatedTest.OldBareDeprecated;
begin
  Assert.IsTrue(TD1.M(FSrcText, '(?s)Deprecated\.[^\r\n]*\r?\n.*?procedure OldBare;'), FSrcText);
end;

procedure TDLDoc1DeprecatedTest.FineDeclFound;
begin
  Assert.IsTrue(FFineIdx >= 0, 'Fine declaration');
end;

procedure TDLDoc1DeprecatedTest.FineHasManagedBlock;
begin
  Assert.IsTrue(TD1.M(FFineBlock, '<!-- drag-lint:auto BEGIN -->'), FFineBlock);
end;

procedure TDLDoc1DeprecatedTest.FineHasCallsFact;
begin
  Assert.IsTrue(TD1.M(FFineBlock, 'Calls:.*OldWay'), FFineBlock);
end;

procedure TDLDoc1DeprecatedTest.FineNoDeprecation;
begin
  Assert.IsFalse(TD1.M(FFineBlock, 'Deprecated'), FFineBlock);
end;

procedure TDLDoc1DeprecatedTest.SecondRunByteIdentical;
begin
  Assert.IsTrue(FSame, 'bytes differ after the second run');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1DeprecatedTest);

end.
