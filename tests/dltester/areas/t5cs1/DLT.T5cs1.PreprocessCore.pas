unit DLT.T5cs1.PreprocessCore;

/// <summary>Twin of run_preprocess_core.ps1: PP-Task-4: the chunk processor (defines + conditionals) through `preprocess-file`, byte level. The offset-identity invariant Length(output) = Length(input) holds for simple_ifdef (--define WIN64), nested_if (--define A) and if_expr (--numeric CompilerVersion=37); the active branches survive, the inactive ones and the directive bytes are blanked (space/LF only).</summary>
/// <remarks>15 runner checks -> 15 tests, 1:1. PARTIAL: the three ORACLE-DIFF checks (Pascal bytes === the JS preprocess() bytes through node and tests\preprocess\oracle) stay in the runner: node is out of the twin and the oracle checkout is absent in this tree, so the runner itself ends SKIP (exit 77) on its 15 other checks. Every engine call is a SPAWNED engine; the fixtures are read in place. Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_preprocess_core.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1PreprocessCoreTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1PreprocessCoreCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T5cs1.Common;

const
  ID_01 = 'simple_ifdef: Length(output) == Length(input) [OFFSET-IDENTITY INVARIANT]';
  ID_02 = 'simple_ifdef: active branch line present';
  ID_03 = 'simple_ifdef: inactive Other branch blanked (bytes 85..118 all space/LF)';
  ID_04 = 'simple_ifdef: Other text does NOT survive';
  ID_05 = 'simple_ifdef: IFDEF WIN64 directive blanked [31,45)';
  ID_06 = 'simple_ifdef: ELSE directive blanked [78,85)';
  ID_07 = 'simple_ifdef: ENDIF directive blanked [118,126)';
  ID_08 = 'nested_if: Length(output) == Length(input)';
  ID_09 = 'nested_if: outer-A active line present (OuterA)';
  ID_10 = 'nested_if: inner-not-B active line present (InnerNotB)';
  ID_11 = 'nested_if: inner-B line blanked (InnerB absent)';
  ID_12 = 'nested_if: no-A line blanked (NoA absent)';
  ID_13 = 'if_expr: Length(output) == Length(input)';
  ID_14 = 'if_expr: IF THEN branch active (Modern present)';
  ID_15 = 'if_expr: ELSE branch blanked (Legacy absent)';

  IFDEF_FROM = 31;
  IFDEF_TO = 45;
  ELSE_FROM = 78;
  OTHER_FROM = 85;
  OTHER_TO = 118;
  ENDIF_TO = 126;

procedure TDLT5cs1PreprocessCoreTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs1ppcore');
  try
    var Ex: Integer;
    var F1: string:= TDLPaths.Repo('tests\preprocess\fixtures\simple_ifdef.pas');
    var Out1: TBytes:= TT5.RunBytes(Fx, ['preprocess-file', '--file', F1, '--define', 'WIN64'], 'o1.bin', Ex);
    var Txt1: string:= TT5.AsciiOf(Out1);
    FRec.Add(ID_01, Length(Out1) = Length(TFile.ReadAllBytes(F1)), 'out ' + IntToStr(Length(Out1)));
    FRec.Add(ID_02, Txt1.Contains('const PlatformName = ''Win64'';'));
    FRec.Add(ID_03, TT5.IsBlanked(Out1, OTHER_FROM, OTHER_TO));
    FRec.Add(ID_04, not Txt1.Contains('''Other'''));
    FRec.Add(ID_05, TT5.IsBlanked(Out1, IFDEF_FROM, IFDEF_TO));
    FRec.Add(ID_06, TT5.IsBlanked(Out1, ELSE_FROM, OTHER_FROM));
    FRec.Add(ID_07, TT5.IsBlanked(Out1, OTHER_TO, ENDIF_TO));
    var F2: string:= TDLPaths.Repo('tests\preprocess\fixtures\nested_if.pas');
    var Out2: TBytes:= TT5.RunBytes(Fx, ['preprocess-file', '--file', F2, '--define', 'A'], 'o2.bin', Ex);
    var Txt2: string:= TT5.AsciiOf(Out2);
    FRec.Add(ID_08, Length(Out2) = Length(TFile.ReadAllBytes(F2)));
    FRec.Add(ID_09, Txt2.Contains('const OuterA = 1;'));
    FRec.Add(ID_10, Txt2.Contains('const InnerNotB = 3;'));
    FRec.Add(ID_11, not Txt2.Contains('const InnerB = 2;'));
    FRec.Add(ID_12, not Txt2.Contains('const NoA = 4;'));
    var F3: string:= TDLPaths.Repo('tests\preprocess\fixtures\if_expr.pas');
    var Out3: TBytes:= TT5.RunBytes(Fx, ['preprocess-file', '--file', F3, '--numeric', 'CompilerVersion=37'], 'o3.bin', Ex);
    var Txt3: string:= TT5.AsciiOf(Out3);
    FRec.Add(ID_13, Length(Out3) = Length(TFile.ReadAllBytes(F3)));
    FRec.Add(ID_14, Txt3.Contains('const Modern = True;'));
    FRec.Add(ID_15, not Txt3.Contains('const Legacy = True;'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT5cs1PreprocessCoreTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1PreprocessCoreTest.T1PreprocessCoreCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PreprocessCoreCheck', [ID_01, ID_02, ID_03, ID_04, ID_05, ID_06, ID_07, ID_08, ID_09, ID_10, ID_11, ID_12, ID_13, ID_14, ID_15]);
  TDUnitX.RegisterTestFixture(TDLT5cs1PreprocessCoreTest);

end.
