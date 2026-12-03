unit DLT.Misc.Bom;

/// <summary>A UTF-8 BOM (EF BB BF) at the start of the input is blanked to three spaces by the
/// preprocessor, keeping the output length equal to the input length in bytes.</summary>
/// <remarks>Twin of tests\preprocess\run_bom.ps1 (7 checks -> 7 tests, same expectations). Category misc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_bom.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscBomTest = class
  strict private
    FWork: string;
    FIn: TArray<Byte>;
    FOut: string;
  public
    /// <summary>Runs preprocess-file on bom_main.pas.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The fixture really starts with EF BB BF.</summary>
    [Test] procedure FixtureSanity;
    /// <summary>Length(output) == Length(input) (offset identity).</summary>
    [Test] procedure OffsetIdentity;
    /// <summary>The leading three BOM bytes became spaces.</summary>
    [Test] procedure LeadingBytesBlanked;
    /// <summary>No BOM byte survives anywhere in the output.</summary>
    [Test] procedure NoBomByteSurvives;
    /// <summary>Content after the BOM: unit withbom.</summary>
    [Test] procedure ContentUnitIntact;
    /// <summary>Content after the BOM: const X = 1.</summary>
    [Test] procedure ContentConstIntact;
  end;

implementation

uses
  System.SysUtils,
  DLT.Misc,
  DLT.Paths,
  DLT.WorkDir;

procedure TDLMiscBomTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('bom');
  var F: string:= TDLPaths.Repo('tests\preprocess\fixtures\bom_main.pas');
  FIn:= TMisc.Bytes(F);
  FOut:= TMisc.Pre(F, [], FWork);
end;

procedure TDLMiscBomTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscBomTest.FixtureSanity;
begin
  Assert.IsTrue((Length(FIn) >= 3) and (FIn[0] = $EF) and (FIn[1] = $BB) and (FIn[2] = $BF), 'input starts with EF BB BF');  // dl:ok magic-literal@1d7c -- REVIEWED 2026-12-03 DTEST1b: DTEST1b: BOM length/bytes of the old runner check
end;

procedure TDLMiscBomTest.OffsetIdentity;
begin
  var InLen: Integer:= Length(FIn);
  var OutLen: Integer:= Length(FOut);
  Assert.AreEqual(InLen, OutLen, 'Length(output) == Length(input)');
end;

procedure TDLMiscBomTest.LeadingBytesBlanked;
begin
  Assert.IsTrue((Length(FOut) >= 3) and (FOut[1] = ' ') and (FOut[2] = ' ') and (FOut[3] = ' '), 'leading 3 bytes are spaces');  // dl:ok magic-literal@d315 -- REVIEWED 2026-12-03 DTEST1b: DTEST1b: BOM length/index of the old runner check
end;

procedure TDLMiscBomTest.NoBomByteSurvives;
begin
  var Any: Boolean:= False;
  for var C: Char in FOut do
    if (Ord(C) = $EF) or (Ord(C) = $BB) or (Ord(C) = $BF) then  // dl:ok magic-literal@2c52 -- REVIEWED 2026-12-03 DTEST1b: DTEST1b: the three UTF-8 BOM bytes
      Any:= True;
  Assert.IsFalse(Any, 'no BOM byte survives');
end;

procedure TDLMiscBomTest.ContentUnitIntact;
begin
  Assert.IsTrue(FOut.Contains('unit withbom;'), 'unit withbom;');
end;

procedure TDLMiscBomTest.ContentConstIntact;
begin
  Assert.IsTrue(FOut.Contains('const X = 1;'), 'const X = 1;');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscBomTest);

end.
