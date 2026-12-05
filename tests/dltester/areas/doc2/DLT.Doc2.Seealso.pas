unit DLT.Doc2.Seealso;

/// <summary>The --seealso flag adds sorted, capped seealso crefs for the routines a routine calls; --no-seealso leaves the facts block without them.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_seealso.ps1 (13 checks -> 13 tests). Category doc2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_seealso.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2SeealsoTest = class
  strict private
    FWork: string;
    FWork2: string;
    FRc1: Integer;
    FRc2: Integer;
    FBlock: string;
    FBlockOff: string;
    FMd5Before: string;
    FMd5After: string;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>apply #1 (--seealso): exit 0.</summary>
    [Test] procedure Apply1ExitsZero;
    /// <summary>DoA declaration and doc comment found.</summary>
    [Test] procedure DoABlockFound;
    /// <summary>DoA has a managed facts block.</summary>
    [Test] procedure DoAManagedBlock;
    /// <summary>DoA seealso cref DoB present.</summary>
    [Test] procedure SeealsoDoB;
    /// <summary>DoA seealso cref DoC present.</summary>
    [Test] procedure SeealsoDoC;
    /// <summary>The seealso order is sorted (DoB before DoC).</summary>
    [Test] procedure SeealsoSorted;
    /// <summary>The seealso count is at most 5 (SEEALSO_CAP).</summary>
    [Test] procedure SeealsoCapped;
    /// <summary>The seealso count is exactly 2 (DoB, DoC).</summary>
    [Test] procedure SeealsoExactlyTwo;
    /// <summary>No ?-tagged cref.</summary>
    [Test] procedure NoUnresolvedCref;
    /// <summary>Idempotent: the file is byte-identical on a second --seealso run.</summary>
    [Test] procedure IdempotentSecondRun;
    /// <summary>apply (--no-seealso): exit 0.</summary>
    [Test] procedure NoSeealsoExitsZero;
    /// <summary>DoA (--no-seealso) still has the managed block.</summary>
    [Test] procedure NoSeealsoKeepsBlock;
    /// <summary>DoA (--no-seealso) has NO seealso line.</summary>
    [Test] procedure NoSeealsoNoLine;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.Doc2.Util,  // dl:unit DLT.Doc2.Util accepted
  DLT.WorkDir;

const
  SEEALSO_CAP = 5;
  SEEALSO_EXPECTED = 2;

function SeeCount(const pBlock: string): Integer;
begin
  Result:= TRegEx.Matches(pBlock, '<seealso cref=').Count;
end;

procedure TDLD2SeealsoTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('d2seealso', ['tests\autodoc\fixtures\docsee\see.pas'], Src);
  var Target: string:= TPath.Combine(Src, 'see.pas');
  var Db: string:= TPath.Combine(FWork, 'docsee.sqlite');
  TFX.Index(Src, Db, FWork);
  FRc1:= TFX.Document(['document', '--unit', Target, '--db', Db, '--apply', '--seealso'], FWork).ExitCode;
  FBlock:= TD2.BlockAbove(TFile.ReadAllLines(Target), '^\s*procedure DoA;');
  FMd5Before:= TD2.Md5(Target);
  TFX.Index(Src, Db, FWork);
  TFX.Document(['document', '--unit', Target, '--db', Db, '--apply', '--seealso'], FWork);
  FMd5After:= TD2.Md5(Target);

  var Src2: string;
  FWork2:= TFX.Stage('d2seealsooff', ['tests\autodoc\fixtures\docsee\see.pas'], Src2);
  var Target2: string:= TPath.Combine(Src2, 'see.pas');
  var Db2: string:= TPath.Combine(FWork2, 'docsee_off.sqlite');
  TFX.Index(Src2, Db2, FWork2);
  FRc2:= TFX.Document(['document', '--unit', Target2, '--db', Db2, '--apply', '--no-seealso'], FWork2).ExitCode;
  FBlockOff:= TD2.BlockAbove(TFile.ReadAllLines(Target2), '^\s*procedure DoA;');
end;

procedure TDLD2SeealsoTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  TDLWorkDir.Drop(FWork2);
end;

procedure TDLD2SeealsoTest.Apply1ExitsZero;
begin
  Assert.AreEqual(0, FRc1, 'document exit');
end;

procedure TDLD2SeealsoTest.DoABlockFound;
begin
  Assert.AreNotEqual('', FBlock, 'no block above DoA');
end;

procedure TDLD2SeealsoTest.DoAManagedBlock;
begin
  Assert.IsTrue(FBlock.Contains(AUTO_BEGIN), TD2.Flat(FBlock));
end;

procedure TDLD2SeealsoTest.SeealsoDoB;
begin
  Assert.IsTrue(TRegEx.IsMatch(FBlock, '<seealso cref="see\.TSvc\.DoB"/>'), TD2.Flat(FBlock));
end;

procedure TDLD2SeealsoTest.SeealsoDoC;
begin
  Assert.IsTrue(TRegEx.IsMatch(FBlock, '<seealso cref="see\.TSvc\.DoC"/>'), TD2.Flat(FBlock));
end;

procedure TDLD2SeealsoTest.SeealsoSorted;
begin
  Assert.IsTrue(TRegEx.IsMatch(FBlock, '(?s)cref="see\.TSvc\.DoB".*?cref="see\.TSvc\.DoC"'), TD2.Flat(FBlock));
end;

procedure TDLD2SeealsoTest.SeealsoCapped;
begin
  Assert.IsTrue(SeeCount(FBlock) <= SEEALSO_CAP, TD2.Flat(FBlock));
end;

procedure TDLD2SeealsoTest.SeealsoExactlyTwo;
begin
  Assert.AreEqual(SEEALSO_EXPECTED, SeeCount(FBlock), TD2.Flat(FBlock));
end;

procedure TDLD2SeealsoTest.NoUnresolvedCref;
begin
  Assert.IsFalse(TRegEx.IsMatch(FBlock, 'cref="[^"]*\?'), TD2.Flat(FBlock));
end;

procedure TDLD2SeealsoTest.IdempotentSecondRun;
begin
  Assert.AreEqual(FMd5Before, FMd5After, 'md5 changed');
end;

procedure TDLD2SeealsoTest.NoSeealsoExitsZero;
begin
  Assert.AreEqual(0, FRc2, 'document exit');
end;

procedure TDLD2SeealsoTest.NoSeealsoKeepsBlock;
begin
  Assert.IsTrue(FBlockOff.Contains(AUTO_BEGIN), TD2.Flat(FBlockOff));
end;

procedure TDLD2SeealsoTest.NoSeealsoNoLine;
begin
  Assert.IsFalse(FBlockOff.Contains('<seealso'), TD2.Flat(FBlockOff));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2SeealsoTest);

end.
