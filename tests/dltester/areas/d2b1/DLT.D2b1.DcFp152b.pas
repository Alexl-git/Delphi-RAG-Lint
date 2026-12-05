unit DLT.D2b1.DcFp152b;

/// <summary>Three lint false positives of wave 152b lane DC: default-encoding-io matches the callee by
/// dotted name SEGMENTS (A); read-never-assigned counts a field passed to an out / var formal of a
/// procedural-type callee (B); referenced-never-set credits a write through a hard cast (C).</summary>
/// <remarks>Twin of tests\autotest\run_dc_fp_152b.ps1 (17 checks -> 17 tests, same expectations; fixtures
/// stay in tests\fixtures\dc-fp-152b). Each fixture line carries a TRIGGER-* (must fire) or CONTROL-*
/// (must stay silent) marker. Category d2b1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_dc_fp_152b.ps1 twin.</summary>
  [TestFixture]
  [Category('d2b1')]
  TDLD2bDcFp152bTest = class
  strict private
    FWork: string;
    FDeiPath: string;
    FRnaPath: string;
    FRnsPath: string;
    FDei: TArray<Integer>;
    FRna: TArray<Integer>;
    FRns: TArray<Integer>;
    FIndexCode: Integer;
  public
    /// <summary>Runs the two lints and the index + lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A: SetCurrentStreamWriter(nil) stays silent.</summary>
    [Test] procedure DeiControlSetWriter;
    /// <summary>A: SetCurrentStreamReader stays silent.</summary>
    [Test] procedure DeiControlSetReader;
    /// <summary>A: TStreamWriter.Create without encoding stays silent (UTF-8 by the RTL, 1.67 FP-F1).</summary>
    [Test] procedure DeiControlUtfWriter;
    /// <summary>A: TStreamReader.Create without encoding stays silent (UTF-8 by the RTL, 1.67 FP-F1).</summary>
    [Test] procedure DeiControlUtfReader;
    /// <summary>A: LoadFromFile without encoding fires.</summary>
    [Test] procedure DeiTriggerLoad;
    /// <summary>A: an encoded call stays silent.</summary>
    [Test] procedure DeiControlEncoded;
    /// <summary>B: index exits 0.</summary>
    [Test] procedure RnaIndexExitsZero;
    /// <summary>B: lint-all produced findings (the rule ran).</summary>
    [Test] procedure RnaRuleRan;
    /// <summary>B: field passed to an out byte formal stays silent.</summary>
    [Test] procedure RnaControlOutBytes;
    /// <summary>B: field passed to an out reference formal stays silent.</summary>
    [Test] procedure RnaControlOutRef;
    /// <summary>B: field passed to a var object formal stays silent.</summary>
    [Test] procedure RnaControlVarObj;
    /// <summary>B: field passed by value fires.</summary>
    [Test] procedure RnaTriggerValueArg;
    /// <summary>B: field only read fires.</summary>
    [Test] procedure RnaTriggerReadOnly;
    /// <summary>C: write through a hard cast to the field's class stays silent.</summary>
    [Test] procedure RnsControlCastWrite;
    /// <summary>C: field only read fires.</summary>
    [Test] procedure RnsTriggerOnlyRead;
    /// <summary>C: write only through a cast to ANOTHER class fires.</summary>
    [Test] procedure RnsTriggerOtherCast;
    /// <summary>C: write through a cast inside another class stays silent.</summary>
    [Test] procedure RnsControlOtherClass;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.D2b1.Common,
  DLT.FX,
  DLT.Json,
  DLT.WorkDir;

procedure TDLD2bDcFp152bTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('dcfp152b');
  FDeiPath:= TFX.Fixture('tests\fixtures\dc-fp-152b\dei\dcdei.pas');
  FRnaPath:= TFX.Fixture('tests\fixtures\dc-fp-152b\rna\uDcRna.pas');
  FRnsPath:= TFX.Fixture('tests\fixtures\dc-fp-152b\rns\dcrns.pas');
  FDei:= TD2b.LinesOf(TD2b.Lint(FDeiPath, FWork, ['--rule', 'default-encoding-io']), 'dcdei.pas', 'default-encoding-io');
  var RnaSrc: string:= TPath.Combine(FWork, 'rna');
  TDirectory.CreateDirectory(RnaSrc);
  TFile.Copy(FRnaPath, TPath.Combine(RnaSrc, 'uDcRna.pas'), True);
  var Db: string:= TPath.Combine(FWork, 'rna.sqlite');
  FIndexCode:= TFX.Index(RnaSrc, Db, FWork).ExitCode;
  for var F: TDLFinding in TD2b.LintAll(Db, 'read-never-assigned', FWork) do
    if F.FilePath.EndsWith('uDcRna.pas') then
      FRna:= FRna + [F.StartLine];
  FRns:= TD2b.LinesOf(TD2b.Lint(FRnsPath, FWork, ['--rule', 'referenced-never-set']), 'dcrns.pas', 'referenced-never-set');
end;

procedure TDLD2bDcFp152bTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2bDcFp152bTest.DeiControlSetWriter;
begin
  TD2b.AssertMarker(FDeiPath, 'CONTROL-SETWRITER', FDei);
end;

procedure TDLD2bDcFp152bTest.DeiControlSetReader;
begin
  TD2b.AssertMarker(FDeiPath, 'CONTROL-SETREADER', FDei);
end;

procedure TDLD2bDcFp152bTest.DeiControlUtfWriter;
begin
  TD2b.AssertMarker(FDeiPath, 'CONTROL-UTFWRITER', FDei);
end;

procedure TDLD2bDcFp152bTest.DeiControlUtfReader;
begin
  TD2b.AssertMarker(FDeiPath, 'CONTROL-UTFREADER', FDei);
end;

procedure TDLD2bDcFp152bTest.DeiTriggerLoad;
begin
  TD2b.AssertMarker(FDeiPath, 'TRIGGER-LOAD', FDei);
end;

procedure TDLD2bDcFp152bTest.DeiControlEncoded;
begin
  TD2b.AssertMarker(FDeiPath, 'CONTROL-ENCODED', FDei);
end;

procedure TDLD2bDcFp152bTest.RnaIndexExitsZero;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit code');
end;

procedure TDLD2bDcFp152bTest.RnaRuleRan;
begin
  Assert.IsTrue(Length(FRna) > 0, 'lint-all produced no read-never-assigned finding: the rule did not run');
end;

procedure TDLD2bDcFp152bTest.RnaControlOutBytes;
begin
  TD2b.AssertMarker(FRnaPath, 'CONTROL-OUTBYTES', FRna);
end;

procedure TDLD2bDcFp152bTest.RnaControlOutRef;
begin
  TD2b.AssertMarker(FRnaPath, 'CONTROL-OUTREF', FRna);
end;

procedure TDLD2bDcFp152bTest.RnaControlVarObj;
begin
  TD2b.AssertMarker(FRnaPath, 'CONTROL-VAROBJ', FRna);
end;

procedure TDLD2bDcFp152bTest.RnaTriggerValueArg;
begin
  TD2b.AssertMarker(FRnaPath, 'TRIGGER-VALUEARG', FRna);
end;

procedure TDLD2bDcFp152bTest.RnaTriggerReadOnly;
begin
  TD2b.AssertMarker(FRnaPath, 'TRIGGER-READONLY', FRna);
end;

procedure TDLD2bDcFp152bTest.RnsControlCastWrite;
begin
  TD2b.AssertMarker(FRnsPath, 'CONTROL-CASTWRITE', FRns);
end;

procedure TDLD2bDcFp152bTest.RnsTriggerOnlyRead;
begin
  TD2b.AssertMarker(FRnsPath, 'TRIGGER-ONLYREAD', FRns);
end;

procedure TDLD2bDcFp152bTest.RnsTriggerOtherCast;
begin
  TD2b.AssertMarker(FRnsPath, 'TRIGGER-OTHERCAST', FRns);
end;

procedure TDLD2bDcFp152bTest.RnsControlOtherClass;
begin
  TD2b.AssertMarker(FRnsPath, 'CONTROL-OTHERCLASS', FRns);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2bDcFp152bTest);

end.
