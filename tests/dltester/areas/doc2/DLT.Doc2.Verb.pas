unit DLT.Doc2.Verb;

/// <summary>The `document` verb contract: dry-run leaves the file alone, --apply writes created/unchanged with a .bak, bad --qname exits 1, missing --qname exits 2.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_verb.ps1 (12 checks -> 12 tests). Category doc2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_verb.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2VerbTest = class
  strict private
    FWork: string;
    FTarget: string;
    FUnchangedFile: Boolean;
    FNoBakAfterDry: Boolean;
    FJson1: string;
    FRc1: Integer;
    FBakAfter1: Boolean;
    FJson2: string;
    FRc2: Integer;
    FBad: string;
    FBadRc: Integer;
    FNoQnameRc: Integer;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>dry-run: the file is NOT modified.</summary>
    [Test] procedure DryRunFileUnchanged;
    /// <summary>dry-run: no .bak is written.</summary>
    [Test] procedure DryRunNoBak;
    /// <summary>apply #1: action = created.</summary>
    [Test] procedure Apply1ActionCreated;
    /// <summary>apply #1: applied = true.</summary>
    [Test] procedure Apply1AppliedTrue;
    /// <summary>apply #1: exit 0.</summary>
    [Test] procedure Apply1ExitZero;
    /// <summary>apply #1: .bak written beside the target.</summary>
    [Test] procedure Apply1BakWritten;
    /// <summary>apply #2: action = unchanged.</summary>
    [Test] procedure Apply2ActionUnchanged;
    /// <summary>apply #2: applied = false.</summary>
    [Test] procedure Apply2AppliedFalse;
    /// <summary>apply #2: exit 0.</summary>
    [Test] procedure Apply2ExitZero;
    /// <summary>bad qname: reports "symbol not found:".</summary>
    [Test] procedure BadQnameMessage;
    /// <summary>bad qname: exit 1.</summary>
    [Test] procedure BadQnameExitOne;
    /// <summary>no --qname: exit 2 (usage).</summary>
    [Test] procedure NoQnameExitTwo;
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

procedure TDLD2VerbTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('d2verb', ['tests\autodoc\fixtures\doc_generate.pas'], Src);
  FTarget:= TPath.Combine(Src, 'doc_generate.pas');
  var Db: string:= TPath.Combine(FWork, 'verb.sqlite');
  TFX.Index(Src, Db, FWork);
  var Before: TBytes:= TFile.ReadAllBytes(FTarget);
  TFX.Document(['document', '--qname', 'doc_generate.Add', '--db', Db], FWork);
  var After: TBytes:= TFile.ReadAllBytes(FTarget);
  FUnchangedFile:= (Length(Before) = Length(After)) and CompareMem(Pointer(Before), Pointer(After), Length(Before));
  FNoBakAfterDry:= not TFile.Exists(FTarget + '.bak');
  var R: TDLProcResult:= TFX.Document(['document', '--qname', 'doc_generate.Add', '--db', Db, '--apply', '--json'], FWork);
  FJson1:= R.StdOut;
  FRc1:= R.ExitCode;
  FBakAfter1:= TFile.Exists(FTarget + '.bak');
  TFX.Index(Src, Db, FWork);
  R:= TFX.Document(['document', '--qname', 'doc_generate.Add', '--db', Db, '--apply', '--json'], FWork);
  FJson2:= R.StdOut;
  FRc2:= R.ExitCode;
  R:= TFX.Document(['document', '--qname', 'doc_generate.NoSuchSymbol', '--db', Db, '--json'], FWork);
  FBad:= R.StdOut;
  FBadRc:= R.ExitCode;
  FNoQnameRc:= TFX.Document(['document', '--db', Db], FWork).ExitCode;
end;

procedure TDLD2VerbTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2VerbTest.DryRunFileUnchanged;
begin
  Assert.IsTrue(FUnchangedFile, 'file bytes changed by a dry run');
end;

procedure TDLD2VerbTest.DryRunNoBak;
begin
  Assert.IsTrue(FNoBakAfterDry, '.bak exists after a dry run');
end;

procedure TDLD2VerbTest.Apply1ActionCreated;
begin
  Assert.AreEqual('created', TD2.Jval(FJson1, 'action'), FJson1);
end;

procedure TDLD2VerbTest.Apply1AppliedTrue;
begin
  Assert.AreEqual('true', TD2.Jval(FJson1, 'applied'), FJson1);
end;

procedure TDLD2VerbTest.Apply1ExitZero;
begin
  Assert.AreEqual(0, FRc1, 'exit code');
end;

procedure TDLD2VerbTest.Apply1BakWritten;
begin
  Assert.IsTrue(FBakAfter1, '.bak missing');
end;

procedure TDLD2VerbTest.Apply2ActionUnchanged;
begin
  Assert.AreEqual('unchanged', TD2.Jval(FJson2, 'action'), FJson2);
end;

procedure TDLD2VerbTest.Apply2AppliedFalse;
begin
  Assert.AreEqual('false', TD2.Jval(FJson2, 'applied'), FJson2);
end;

procedure TDLD2VerbTest.Apply2ExitZero;
begin
  Assert.AreEqual(0, FRc2, 'exit code');
end;

procedure TDLD2VerbTest.BadQnameMessage;
begin
  Assert.IsTrue(FBad.Contains('symbol not found:'), FBad);
end;

procedure TDLD2VerbTest.BadQnameExitOne;
begin
  Assert.AreEqual(1, FBadRc, 'exit code');
end;

procedure TDLD2VerbTest.NoQnameExitTwo;
begin
  Assert.AreEqual(2, FNoQnameRc, 'exit code');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2VerbTest);

end.
