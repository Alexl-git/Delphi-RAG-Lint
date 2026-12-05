unit DLT.Doc2.P2Fields;

/// <summary>Auto-Document phase 2 task 4: the Reads/Writes fields fact of a routine (display cap of 8 plus a "+N more" suffix, empty side omitted).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p2_fields.ps1 (15 checks -> 15 tests). Category doc2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_p2_fields.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2P2FieldsTest = class
  strict private
    FWork: string;
    FTarget: string;
    FDb: string;
    FIdxRc: Integer;
    FApplyRc: Integer;
    FLines: TArray<string>;
    FBump: string;
    FAddN: string;
    FTouch: string;
    FMd5Before: string;
    FMd5After: string;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>document --apply #1 exits 0.</summary>
    [Test] procedure Apply1ExitsZero;
    /// <summary>Bump has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure BumpHasBlock;
    /// <summary>Bump Reads is exactly FName.</summary>
    [Test] procedure BumpReads;
    /// <summary>Bump Writes is exactly FCount.</summary>
    [Test] procedure BumpWrites;
    /// <summary>AddN has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure AddNHasBlock;
    /// <summary>AddN Reads is exactly FCount.</summary>
    [Test] procedure AddNReads;
    /// <summary>AddN Writes is exactly FCount.</summary>
    [Test] procedure AddNWrites;
    /// <summary>TouchMany has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure TouchHasBlock;
    /// <summary>TouchMany has NO Reads segment (an empty side is omitted, never rendered empty).</summary>
    [Test] procedure TouchNoReads;
    /// <summary>TouchMany has a Writes segment.</summary>
    [Test] procedure TouchHasWrites;
    /// <summary>TouchMany Writes is 8 comma-joined names plus " (+1 more)".</summary>
    [Test] procedure TouchWritesCapped;
    /// <summary>TouchMany Writes shows 8 DISTINCT FA..FH names.</summary>
    [Test] procedure TouchEightDistinct;
    /// <summary>TouchMany Writes does NOT include FCount (the 9th, dropped by the cap).</summary>
    [Test] procedure TouchNoFCount;
    /// <summary>File is byte-identical after a reindex and a second apply.</summary>
    [Test] procedure Idempotent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.Doc2.Util,  // dl:unit DLT.Doc2.Util accepted
  DLT.WorkDir,
  System.Classes;

const
  WRITES_SHOWN = 8;

function DistinctNames(const pCsv: string): Integer;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.Sorted:= True;
    L.Duplicates:= dupIgnore;
    for var S: string in TRegEx.Split(pCsv, ',\s*') do
      L.Add(S);
    Result:= L.Count;
  finally
    L.Free;
  end;
end;

procedure TDLD2P2FieldsTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('d2p2fields', ['tests\autodoc\fixtures\docp2\fields.pas'], Src);
  FTarget:= TPath.Combine(Src, 'fields.pas');
  FDb:= TPath.Combine(FWork, 'docp2fields.sqlite');
  FIdxRc:= TFX.Index(Src, FDb, FWork).ExitCode;
  FApplyRc:= TD2.Apply(FTarget, FDb, FWork).ExitCode;
  FLines:= TFile.ReadAllLines(FTarget);
  FBump:= TD2.BlockAbove(FLines, '^\s*procedure Bump;\s*$');
  FAddN:= TD2.BlockAbove(FLines, '^\s*procedure AddN\(N: Integer\);\s*$');
  FTouch:= TD2.BlockAbove(FLines, '^\s*procedure TouchMany;\s*$');
  FMd5Before:= TD2.Md5(FTarget);
  TFX.Index(Src, FDb, FWork);
  TD2.Apply(FTarget, FDb, FWork);
  FMd5After:= TD2.Md5(FTarget);
end;

procedure TDLD2P2FieldsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2P2FieldsTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLD2P2FieldsTest.Apply1ExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLD2P2FieldsTest.BumpHasBlock;
begin
  Assert.IsTrue(FBump.Contains(AUTO_BEGIN), FBump);
end;

procedure TDLD2P2FieldsTest.BumpReads;
begin
  Assert.IsTrue(TD2.SameNames(TD2.Seg(FBump, 'Reads'), 'FName'), TD2.Flat(FBump));
end;

procedure TDLD2P2FieldsTest.BumpWrites;
begin
  Assert.IsTrue(TD2.SameNames(TD2.Seg(FBump, 'Writes'), 'FCount'), TD2.Flat(FBump));
end;

procedure TDLD2P2FieldsTest.AddNHasBlock;
begin
  Assert.IsTrue(FAddN.Contains(AUTO_BEGIN), FAddN);
end;

procedure TDLD2P2FieldsTest.AddNReads;
begin
  Assert.IsTrue(TD2.SameNames(TD2.Seg(FAddN, 'Reads'), 'FCount'), TD2.Flat(FAddN));
end;

procedure TDLD2P2FieldsTest.AddNWrites;
begin
  Assert.IsTrue(TD2.SameNames(TD2.Seg(FAddN, 'Writes'), 'FCount'), TD2.Flat(FAddN));
end;

procedure TDLD2P2FieldsTest.TouchHasBlock;
begin
  Assert.IsTrue(FTouch.Contains(AUTO_BEGIN), FTouch);
end;

procedure TDLD2P2FieldsTest.TouchNoReads;
begin
  Assert.AreEqual('<absent>', TD2.Seg(FTouch, 'Reads'), TD2.Flat(FTouch));
end;

procedure TDLD2P2FieldsTest.TouchHasWrites;
begin
  Assert.AreNotEqual('<absent>', TD2.Seg(FTouch, 'Writes'), TD2.Flat(FTouch));
end;

procedure TDLD2P2FieldsTest.TouchWritesCapped;
begin
  Assert.IsTrue(TRegEx.IsMatch(TD2.Seg(FTouch, 'Writes'), '^(?:F[A-H], ){7}F[A-H] \(\+1 more\)$'), TD2.Seg(FTouch, 'Writes'));
end;

procedure TDLD2P2FieldsTest.TouchEightDistinct;
begin
  Assert.AreEqual(WRITES_SHOWN, DistinctNames(TD2.Seg(FTouch, 'Writes').Replace(' (+1 more)', '')), TD2.Seg(FTouch, 'Writes'));
end;

procedure TDLD2P2FieldsTest.TouchNoFCount;
begin
  Assert.IsFalse(TD2.Seg(FTouch, 'Writes').Contains('FCount'), TD2.Seg(FTouch, 'Writes'));
end;

procedure TDLD2P2FieldsTest.Idempotent;
begin
  Assert.AreEqual(FMd5Before, FMd5After, 'md5 changed');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2P2FieldsTest);

end.
