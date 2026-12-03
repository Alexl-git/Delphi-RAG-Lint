unit DLT.T2d1.ConvertValidateRawArrow;

/// <summary>convert-validate warns for a raw `A -> B` line (convert-apply executes none), keeps exit 0 and
/// "OK", stays silent for a clean book (a #note holding -> included), and still prints the duplicate-From warning
/// beside the raw one.</summary>
/// <remarks>Twin of tests\autotest\run_convert_validate_raw_arrow.ps1 (4 checks -> 4 tests). Category t2d1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_convert_validate_raw_arrow.ps1 twin.</summary>
  [TestFixture]
  [Category('t2d1')]
  TDLT2d1ConvertValidateRawArrowTest = class
  strict private
    FWork: string;
    FRaw, FClean, FTwo: string;
    FRawCode: Integer;
    FCleanCode: Integer;
    function Val(const pName, pText: string; out pCode: Integer): string;
  public
    /// <summary>Writes the three books and validates each.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>R1: a raw line warns at its own line number.</summary>
    [Test] procedure R1_RawWarns;
    /// <summary>R2: exit code unchanged (0) and the book still reads OK.</summary>
    [Test] procedure R2_ExitAndOk;
    /// <summary>C1: control, a clean book prints no raw warning.</summary>
    [Test] procedure C1_CleanNoWarning;
    /// <summary>C2: control, the duplicate-From warning prints beside the raw one.</summary>
    [Test] procedure C2_DuplicateFromStill;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.T2d1.Common;

function TDLT2d1ConvertValidateRawArrowTest.Val(const pName, pText: string; out pCode: Integer): string;
begin
  var P: string:= TPath.Combine(FWork, pName);
  TDA.Write(P, pText);
  var R:= TDA.Run(['convert-validate', '--rules', P], FWork);
  pCode:= R.ExitCode;
  Result:= R.Both;
end;

procedure TDLT2d1ConvertValidateRawArrowTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d1-rawarrow');
  var Dummy: Integer;
  FRaw:= Val('raw.rules', '#convert TOldBtn -> TNewBtn'#10'TFoo -> TBar'#10'#unuse LibOld'#10, FRawCode);
  FClean:= Val('clean.rules', '#convert TOldBtn -> TNewBtn'#10'#unuse LibOld'#10'#note a -> b is only a note'#10, FCleanCode);
  FTwo:= Val('two.rules', '#convert TOldBtn -> TNewBtn'#10'#convert TOldBtn -> TNewBtn'#10'foo(\d+) -> bar'#10, Dummy);
end;

procedure TDLT2d1ConvertValidateRawArrowTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d1ConvertValidateRawArrowTest.R1_RawWarns;
begin
  Assert.IsTrue(TDA.Rx(FRaw, '(?m)^line 2: warning: raw find/replace line is not executed by convert-apply'), FRaw);
end;

procedure TDLT2d1ConvertValidateRawArrowTest.R2_ExitAndOk;
begin
  Assert.AreEqual(0, FRawCode, FRaw);
  Assert.IsTrue(TDA.Rx(FRaw, '(?m)^OK\s*$'), FRaw);
end;

procedure TDLT2d1ConvertValidateRawArrowTest.C1_CleanNoWarning;
begin
  Assert.AreEqual(0, FCleanCode, FClean);
  Assert.IsFalse(TDA.Rx(FClean, 'raw find/replace'), FClean);
end;

procedure TDLT2d1ConvertValidateRawArrowTest.C2_DuplicateFromStill;
begin
  Assert.IsTrue(TDA.Rx(FTwo, 'duplicate From TOldBtn') and TDA.Rx(FTwo, '(?m)^line 3: warning: raw find/replace'), FTwo);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d1ConvertValidateRawArrowTest);

end.
