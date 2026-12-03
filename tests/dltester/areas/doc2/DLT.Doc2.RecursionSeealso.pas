unit DLT.Doc2.RecursionSeealso;

/// <summary>Self-recursion is marked "Recursive" (siblings and mutual recursion are not); seealso is on by default, off with --no-seealso, and the legacy --seealso still emits.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_recursion_and_seealso.ps1 (9 checks -> 9 tests). Category doc2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_recursion_and_seealso.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2RecursionSeealsoTest = class
  strict private
    FWork: string;
    FIdxRc: Integer;
    FCd: string;
    FSt: string;
    FOv: string;
    FMa: string;
    FOvOff: string;
    FOvOn: string;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>RECURSION: a self-recursive function is marked Recursive.</summary>
    [Test] procedure RecursionMarked;
    /// <summary>CONTROL: a non-recursive function is NOT marked Recursive.</summary>
    [Test] procedure NonRecursiveNotMarked;
    /// <summary>CONTROL: calling a SIBLING OVERLOAD is not reported as recursion.</summary>
    [Test] procedure SiblingOverloadNotRecursion;
    /// <summary>CONTROL: MUTUAL recursion is not claimed (self-loops only).</summary>
    [Test] procedure MutualNotClaimed;
    /// <summary>SEEALSO: a seealso cref is emitted with NO flag at all (on by default).</summary>
    [Test] procedure SeealsoOnByDefault;
    /// <summary>SEEALSO: --no-seealso suppresses it.</summary>
    [Test] procedure NoSeealsoSuppresses;
    /// <summary>SEEALSO: the legacy --seealso flag is still accepted and still emits.</summary>
    [Test] procedure LegacySeealsoStillEmits;
    /// <summary>CONTROL: --no-seealso removes ONLY the seealso lines, the block survives.</summary>
    [Test] procedure NoSeealsoKeepsBlock;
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

const
  FIXTURE_SRC =
  'unit recs;' + #10 +
  'interface' + #10 +
  'function Countdown(const AN: Integer): Integer;' + #10 +
  'function Straight(const AN: Integer): Integer;' + #10 +
  'function Overloaded(const AN: Integer): Integer; overload;' + #10 +
  'function Overloaded(const AN, AM: Integer): Integer; overload;' + #10 +
  'procedure MutualA;' + #10 +
  'procedure MutualB;' + #10 +
  'implementation' + #10 +
  '{ genuine self-recursion }' + #10 +
  'function Countdown(const AN: Integer): Integer;' + #10 +
  'begin' + #10 +
  '  if AN <= 0 then' + #10 +
  '    Result:= 0' + #10 +
  '  else' + #10 +
  '    Result:= Countdown(AN - 1);' + #10 +
  'end;' + #10 +
  '{ control: no recursion at all }' + #10 +
  'function Straight(const AN: Integer): Integer;' + #10 +
  'begin' + #10 +
  '  Result:= AN + 1;' + #10 +
  'end;' + #10 +
  '{ CONTROL: a delegator calling its own SIBLING OVERLOAD is not recursion }' + #10 +
  'function Overloaded(const AN: Integer): Integer;' + #10 +
  'begin' + #10 +
  '  Result:= Overloaded(AN, 0);' + #10 +
  'end;' + #10 +
  'function Overloaded(const AN, AM: Integer): Integer;' + #10 +
  'begin' + #10 +
  '  Result:= AN + AM;' + #10 +
  'end;' + #10 +
  '{ CONTROL: mutual recursion is deliberately NOT claimed }' + #10 +
  'procedure MutualA;' + #10 +
  'begin' + #10 +
  '  MutualB;' + #10 +
  'end;' + #10 +
  'procedure MutualB;' + #10 +
  'begin' + #10 +
  '  MutualA;' + #10 +
  'end;' + #10 +
  'end.';

procedure TDLD2RecursionSeealsoTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('d2recseealso');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TD2.Put(TPath.Combine(Src, 'recs.pas'), FIXTURE_SRC);
  var Db: string:= TPath.Combine(FWork, 'r.sqlite');
  FIdxRc:= TDLEngine.Run(['index', Src, '--db', Db, '--quiet'], FWork).ExitCode;
  FCd:= TFX.Document(['document', '--qname', 'recs.Countdown', '--db', Db], FWork).StdOut.Replace('<para>', '').Replace('</para>', '');
  FSt:= TFX.Document(['document', '--qname', 'recs.Straight', '--db', Db], FWork).StdOut.Replace('<para>', '').Replace('</para>', '');
  FOv:= TFX.Document(['document', '--qname', 'recs.Overloaded', '--db', Db], FWork).StdOut.Replace('<para>', '').Replace('</para>', '');
  FMa:= TFX.Document(['document', '--qname', 'recs.MutualA', '--db', Db], FWork).StdOut.Replace('<para>', '').Replace('</para>', '');
  FOvOff:= TFX.Document(['document', '--qname', 'recs.Overloaded', '--db', Db, '--no-seealso'], FWork).StdOut.Replace('<para>', '').Replace('</para>', '');
  FOvOn:= TFX.Document(['document', '--qname', 'recs.Overloaded', '--db', Db, '--seealso'], FWork).StdOut.Replace('<para>', '').Replace('</para>', '');
end;

procedure TDLD2RecursionSeealsoTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2RecursionSeealsoTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLD2RecursionSeealsoTest.RecursionMarked;
begin
  Assert.IsTrue(TRegEx.IsMatch(FCd, '(?m)^\s*///\s*Recursive\s*$'), FCd);
end;

procedure TDLD2RecursionSeealsoTest.NonRecursiveNotMarked;
begin
  Assert.IsFalse(FSt.Contains('Recursive'), FSt);
end;

procedure TDLD2RecursionSeealsoTest.SiblingOverloadNotRecursion;
begin
  Assert.IsFalse(FOv.Contains('Recursive'), FOv);
end;

procedure TDLD2RecursionSeealsoTest.MutualNotClaimed;
begin
  Assert.IsFalse(FMa.Contains('Recursive'), FMa);
end;

procedure TDLD2RecursionSeealsoTest.SeealsoOnByDefault;
begin
  Assert.IsTrue(FOv.Contains('<seealso cref='), FOv);
end;

procedure TDLD2RecursionSeealsoTest.NoSeealsoSuppresses;
begin
  Assert.IsFalse(FOvOff.Contains('<seealso cref='), FOvOff);
end;

procedure TDLD2RecursionSeealsoTest.LegacySeealsoStillEmits;
begin
  Assert.IsTrue(FOvOn.Contains('<seealso cref='), FOvOn);
end;

procedure TDLD2RecursionSeealsoTest.NoSeealsoKeepsBlock;
begin
  Assert.IsTrue(FOvOff.Contains('drag-lint:auto BEGIN'), FOvOff);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2RecursionSeealsoTest);

end.
