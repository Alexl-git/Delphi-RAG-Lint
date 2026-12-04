unit DLT.Doc2.DocumentUnit;

/// <summary>`document --unit` documents both public methods (facts-only), not the class or private field; a second run is a no-op; --json reports declCount and docCount.</summary>
/// <remarks>Twin of tests\autodoc\run_document_unit.ps1 (14 checks -> 14 tests). Category doc2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_document_unit.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2DocumentUnitTest = class
  strict private
    FWork: string;
    FWork2: string;
    FRc1: Integer;
    FRcJson: Integer;
    FSrc: string;
    FLines: TArray<string>;
    FClsIdx: Integer;
    FFlastIdx: Integer;
    FJson: string;
    FMd5Before: string;
    FMd5After: string;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>apply #1: exit 0.</summary>
    [Test] procedure Apply1ExitsZero;
    /// <summary>The file has a triple-slash comment.</summary>
    [Test] procedure HasTripleSlash;
    /// <summary>The file has a managed facts block (AUTO_BEGIN).</summary>
    [Test] procedure HasManagedBlock;
    /// <summary>Exactly two managed blocks (both methods, not the class).</summary>
    [Test] procedure ExactlyTwoBlocks;
    /// <summary>Add has a facts line above its declaration.</summary>
    [Test] procedure AddHasFactsLine;
    /// <summary>Reset has a Calls facts line above its declaration.</summary>
    [Test] procedure ResetHasCallsLine;
    /// <summary>The TThing class declaration is found.</summary>
    [Test] procedure ClassDeclFound;
    /// <summary>Facts-only: class TThing (no facts) is NOT documented.</summary>
    [Test] procedure ClassNotDocumented;
    /// <summary>The FLast field is found.</summary>
    [Test] procedure FieldFound;
    /// <summary>The private field FLast is NOT documented.</summary>
    [Test] procedure FieldNotDocumented;
    /// <summary>Idempotent: the file is byte-identical on the second run.</summary>
    [Test] procedure Idempotent;
    /// <summary>json: exit 0.</summary>
    [Test] procedure JsonExitsZero;
    /// <summary>json: declCount = 3.</summary>
    [Test] procedure JsonDeclCount;
    /// <summary>json: docCount = 2.</summary>
    [Test] procedure JsonDocCount;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.Doc2.Util,  // dl:unit DLT.Doc2.Util accepted
  DLT.WorkDir,
  DLT.Process;

const
  DECL_COUNT = '3';
  DOC_COUNT = '2';
  TWO_BLOCKS = 2;

function FindLine(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TRegEx.IsMatch(pLines[I], pPattern) then
      Exit(I);
end;

procedure TDLD2DocumentUnitTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('d2docunit', ['tests\autodoc\fixtures\docunit\twopublics.pas'], Src);
  var Target: string:= TPath.Combine(Src, 'twopublics.pas');
  var Db: string:= TPath.Combine(FWork, 'docunit.sqlite');
  TFX.Index(Src, Db, FWork);
  FRc1:= TD2.Apply(Target, Db, FWork).ExitCode;
  FSrc:= TFile.ReadAllText(Target);
  FLines:= TFile.ReadAllLines(Target);
  FClsIdx:= FindLine(FLines, 'TThing\s*=\s*class');
  FFlastIdx:= FindLine(FLines, 'FLast:\s*Integer');
  FMd5Before:= TD2.Md5(Target);
  TFX.Index(Src, Db, FWork);
  TD2.Apply(Target, Db, FWork);
  FMd5After:= TD2.Md5(Target);

  var Src2: string;
  FWork2:= TFX.Stage('d2docunitjson', ['tests\autodoc\fixtures\docunit\twopublics.pas'], Src2);
  var Target2: string:= TPath.Combine(Src2, 'twopublics.pas');
  var Db2: string:= TPath.Combine(FWork2, 'docunit.sqlite');
  TFX.Index(Src2, Db2, FWork2);
  var R: TDLProcResult:= TFX.Document(['document', '--unit', Target2, '--db', Db2, '--json'], FWork2);
  FJson:= R.StdOut;
  FRcJson:= R.ExitCode;
end;

procedure TDLD2DocumentUnitTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  TDLWorkDir.Drop(FWork2);
end;

procedure TDLD2DocumentUnitTest.Apply1ExitsZero;
begin
  Assert.AreEqual(0, FRc1, 'document exit');
end;

procedure TDLD2DocumentUnitTest.HasTripleSlash;
begin
  Assert.IsTrue(FSrc.Contains('///'), 'no /// line');
end;

procedure TDLD2DocumentUnitTest.HasManagedBlock;
begin
  Assert.IsTrue(FSrc.Contains(AUTO_BEGIN), 'no managed block');
end;

procedure TDLD2DocumentUnitTest.ExactlyTwoBlocks;
begin
  Assert.AreEqual(TWO_BLOCKS, TRegEx.Matches(FSrc, '<!-- drag-lint:auto BEGIN -->').Count, 'block count');
end;

procedure TDLD2DocumentUnitTest.AddHasFactsLine;
begin
  Assert.IsTrue(TRegEx.IsMatch(FSrc, '(?s)Called from:.*?function Add\('), 'no Called from above Add');
end;

procedure TDLD2DocumentUnitTest.ResetHasCallsLine;
begin
  Assert.IsTrue(TRegEx.IsMatch(FSrc, '(?s)Calls:[^\r\n]*Add.*?procedure Reset;'), 'no Calls above Reset');
end;

procedure TDLD2DocumentUnitTest.ClassDeclFound;
begin
  Assert.IsTrue(FClsIdx >= 0, 'TThing not found');
end;

procedure TDLD2DocumentUnitTest.ClassNotDocumented;
begin
  Assert.IsTrue((FClsIdx >= 1) and not FLines[FClsIdx - 1].Contains('///'), 'class documented');
end;

procedure TDLD2DocumentUnitTest.FieldFound;
begin
  Assert.IsTrue(FFlastIdx >= 0, 'FLast not found');
end;

procedure TDLD2DocumentUnitTest.FieldNotDocumented;
begin
  Assert.IsTrue((FFlastIdx >= 1) and not FLines[FFlastIdx - 1].Contains('///'), 'field documented');
end;

procedure TDLD2DocumentUnitTest.Idempotent;
begin
  Assert.AreEqual(FMd5Before, FMd5After, 'md5 changed');
end;

procedure TDLD2DocumentUnitTest.JsonExitsZero;
begin
  Assert.AreEqual(0, FRcJson, 'document exit');
end;

procedure TDLD2DocumentUnitTest.JsonDeclCount;
begin
  Assert.AreEqual(DECL_COUNT, TD2.Jval(FJson, 'declCount'), FJson);
end;

procedure TDLD2DocumentUnitTest.JsonDocCount;
begin
  Assert.AreEqual(DOC_COUNT, TD2.Jval(FJson, 'docCount'), FJson);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2DocumentUnitTest);

end.
