unit DLT.T2d1.ConvertGlyphExpr;

/// <summary>The validate half of the G[I/N] glyph grammar: valid G-expressions validate clean, --print-parsed splits the
/// expression off FromPath verbatim, malformed terms and range / selection errors are rejected with the rule line and
/// the column, a G[count] link needs exactly one image link, a straight count carry beside a G-link warns (exit 0), and
/// with property trees convert-apply refuses a G-linked book.</summary>
/// <remarks>Twin of tests\autotest\run_convert_glyph_expr.ps1 (all 38 checks -> 38 tests, same
/// expectations; the table cases are one test each). Category t2d1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_convert_glyph_expr.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@4188 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2d1')]
  TDLT2d1ConvertGlyphExprTest = class
  strict private
    FWork: string;
    FSeq: Integer;
    FDb: string;
    FApp: string;
    FPlainRules, FGRules: string;
    function Validate(const pBody: string; const pExtra: array of string; out pRaw: string): Integer;
    procedure ExpectOk(const pBody: string);
    procedure ExpectError(const pBody: string; pLine: Integer; const pFragment: string);
  public
    /// <summary>Stages the scratch folder, the tree fixture and its index.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>OK: the design worked example (3.4).</summary>
    [Test] procedure Ok01_TheDesignWorkedExample3;
    /// <summary>OK: single glyph G[1/1].</summary>
    [Test] procedure Ok02_SingleGlyphG11;
    /// <summary>OK: denominator-less G[1]G[2].</summary>
    [Test] procedure Ok03_DenominatorLessG1G;
    /// <summary>OK: whitespace between terms and commas.</summary>
    [Test] procedure Ok04_WhitespaceBetweenTermsAndCommas;
    /// <summary>OK: re-ordered stitch G[2/2]G[1/2].</summary>
    [Test] procedure Ok05_ReOrderedStitchG2;
    /// <summary>OK: one per-N form plus one denominator-less.</summary>
    [Test] procedure Ok06_OnePerNFormPlus;
    /// <summary>OK: G[I] beside G[I/N] in one alternative, I &amp;lt;= N.</summary>
    [Test] procedure Ok07_GIBesideGI;
    /// <summary>OK: no G-expression at all (unchanged behaviour).</summary>
    [Test] procedure Ok08_NoGExpressionAtAll;
    /// <summary>ERR: unterminated term.</summary>
    [Test] procedure Err09_UnterminatedTerm;
    /// <summary>ERR: non-numeric slot.</summary>
    [Test] procedure Err10_NonNumericSlot;
    /// <summary>ERR: whitespace inside G[..].</summary>
    [Test] procedure Err11_WhitespaceInsideG;
    /// <summary>ERR: non-numeric count.</summary>
    [Test] procedure Err12_NonNumericCount;
    /// <summary>ERR: junk after a term.</summary>
    [Test] procedure Err13_JunkAfterATerm;
    /// <summary>ERR: trailing comma = empty alternative.</summary>
    [Test] procedure Err14_TrailingCommaEmptyAlternative;
    /// <summary>ERR: double comma = empty alternative.</summary>
    [Test] procedure Err15_DoubleCommaEmptyAlternative;
    /// <summary>ERR: bare star without /N.</summary>
    [Test] procedure Err16_BareStarWithoutN;
    /// <summary>ERR: I > N.</summary>
    [Test] procedure Err17_IN;
    /// <summary>ERR: I &amp;lt; 1.</summary>
    [Test] procedure Err18_I1;
    /// <summary>ERR: N &amp;lt; 1.</summary>
    [Test] procedure Err19_N1;
    /// <summary>ERR: G[*/0].</summary>
    [Test] procedure Err20_G0;
    /// <summary>ERR: G[I] beyond the alternative N.</summary>
    [Test] procedure Err21_GIBeyondTheAlternative;
    /// <summary>ERR: mixed denominators.</summary>
    [Test] procedure Err22_MixedDenominators;
    /// <summary>ERR: two alternatives for one N.</summary>
    [Test] procedure Err23_TwoAlternativesForOneN;
    /// <summary>ERR: two denominator-less alternatives.</summary>
    [Test] procedure Err24_TwoDenominatorLessAlternatives;
    /// <summary>ERR: G[count] mixed with a slot.</summary>
    [Test] procedure Err25_GCountMixedWithA;
    /// <summary>ERR: G[count] with no image link.</summary>
    [Test] procedure Err26_GCountWithNoImage;
    /// <summary>ERR: G[count] with two image links.</summary>
    [Test] procedure Err27_GCountWithTwoImage;
    /// <summary>ERR: G[count] only counts its OWN convert block.</summary>
    [Test] procedure Err28_GCountOnlyCountsIts;
    /// <summary>ERR: G[count] counts only the SAME FromPath.</summary>
    [Test] procedure Err29_GCountCountsOnlyThe;
    /// <summary>print-parsed shows FromPath, the expression and the cast as separate fields.</summary>
    [Test] procedure PrintParsed_SplitFields;
    /// <summary>a straight count carry beside a G-link warns and still exits 0.</summary>
    [Test] procedure Warn_StraightCountCarry;
    /// <summary>CONTROL: the same count carry without a G-link is silent.</summary>
    [Test] procedure Control_CountCarryNoGLink;
    /// <summary>CONTROL: a count carry in a different convert block is silent.</summary>
    [Test] procedure Control_CountCarryOtherBlock;
    /// <summary>index the tree fixture.</summary>
    [Test] procedure Tree_Indexed;
    /// <summary>with trees: the stripped FromPath validates against --from.</summary>
    [Test] procedure Tree_StrippedFromPathValidates;
    /// <summary>CONTROL: convert-apply converts the book without the G-expression.</summary>
    [Test] procedure Control_ApplyPlainBook;
    /// <summary>convert-apply refuses a G-linked book (exit 1), naming the line and CV-2.</summary>
    [Test] procedure Apply_RefusesGLinked;
    /// <summary>... and writes no converted instance.</summary>
    [Test] procedure Apply_NoConvertedInstance;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.T2d1.Common;

const
  HDR = '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10;
  LIB_PAS = 'unit GlyphLib;'#10'interface'#10'uses'#10'  Classes;'#10'type'#10'  TSrcBtn = class(TPersistent)'#10'  private'#10 +
    '    FCaption: string;'#10'    FPicture: Integer;'#10'  published'#10'    property Caption: string read FCaption write FCaption;'#10 +
    '    property Picture: Integer read FPicture write FPicture;'#10'  end;'#10'  TDstBtn = class(TPersistent)'#10'  private'#10 +
    '    FCaption: string;'#10'    FGlyph: Integer;'#10'  published'#10'    property Caption: string read FCaption write FCaption;'#10 +
    '    property Glyph: Integer read FGlyph write FGlyph;'#10'  end;'#10'implementation'#10'end.'#10;
  FORM_PAS = 'unit MyForm;'#10'interface'#10'uses'#10'  Classes, GlyphLib;'#10'type'#10'  TMyForm = class(TForm)'#10'    btn1: TSrcBtn;'#10'  end;'#10 +
    'implementation'#10'{$R *.dfm}'#10'end.'#10;
  FORM_DFM = 'object MyForm: TMyForm'#10'  object btn1: TSrcBtn'#10'    Caption = ''Hi'''#10'    Picture = 1'#10'  end'#10'end'#10;

function TDLT2d1ConvertGlyphExprTest.Validate(const pBody: string; const pExtra: array of string; out pRaw: string): Integer;
begin
  Inc(FSeq);
  var P: string:= TPath.Combine(FWork, Format('case%.2d.rules', [FSeq]));
  TDA.Write(P, pBody);
  var A: TArray<string>:= ['convert-validate', '--rules', P];
  for var E: string in pExtra do
    A:= A + [E];
  var R:= TDA.Run(A, FWork);
  pRaw:= R.Both;
  Result:= R.ExitCode;
end;

procedure TDLT2d1ConvertGlyphExprTest.ExpectOk(const pBody: string);
begin
  var Raw: string;
  var Rc: Integer:= Validate(pBody, [], Raw);
  Assert.IsTrue((Rc = 0) and TDA.Rx(Raw, '(?m)^OK\s*$') and not TDA.Rx(Raw, 'G-expression|warning:'), 'exit=' + IntToStr(Rc) + ' raw=' + Raw);
end;

procedure TDLT2d1ConvertGlyphExprTest.ExpectError(const pBody: string; pLine: Integer; const pFragment: string);
begin
  var Raw: string;
  var Rc: Integer:= Validate(pBody, [], Raw);
  Assert.IsTrue((Rc = 1) and TDA.Rx(Raw, '(?m)^line ' + IntToStr(pLine) + ': .*' + TDA.Esc(pFragment)), 'exit=' + IntToStr(Rc) + ' raw=' + Raw);
end;

procedure TDLT2d1ConvertGlyphExprTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d1-glyphexpr');
  var Lib: string:= TPath.Combine(FWork, 'lib');
  FApp:= TPath.Combine(FWork, 'app');
  TDirectory.CreateDirectory(Lib);
  TDirectory.CreateDirectory(FApp);
  TDA.Write(TPath.Combine(Lib, 'GlyphLib.pas'), LIB_PAS);
  TDA.Write(TPath.Combine(FApp, 'MyForm.pas'), FORM_PAS);
  TDA.Write(TPath.Combine(FApp, 'MyForm.dfm'), FORM_DFM);
  FDb:= TPath.Combine(FWork, 'glyph.sqlite');
  TDA.Run(['index', FWork, '--db', FDb], FWork);
  FGRules:= TPath.Combine(FWork, 'glinked.rules');
  TDA.Write(FGRules, '#convert GlyphLib.TSrcBtn -> GlyphLib.TDstBtn'#10'#link Caption <- Caption'#10'#link Glyph <- Picture G[*/1]'#10);
  FPlainRules:= TPath.Combine(FWork, 'plain.rules');
  TDA.Write(FPlainRules, '#convert GlyphLib.TSrcBtn -> GlyphLib.TDstBtn'#10'#link Caption <- Caption'#10'#link Glyph <- Picture'#10);
end;

procedure TDLT2d1ConvertGlyphExprTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d1ConvertGlyphExprTest.Ok01_TheDesignWorkedExample3;
begin
  ExpectOk(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link OptionsImage.Glyph     <- Picture G[*/4], G[1/5]G[2/5]G[3/5]G[4/5] : AssignGraphic' + #10 +
    '#link OptionsImage.NumGlyphs <- Picture G[count]' + #10);
end;

procedure TDLT2d1ConvertGlyphExprTest.Ok02_SingleGlyphG11;
begin
  ExpectOk(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[1/1]' + #10);
end;

procedure TDLT2d1ConvertGlyphExprTest.Ok03_DenominatorLessG1G;
begin
  ExpectOk(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[1]G[2]' + #10);
end;

procedure TDLT2d1ConvertGlyphExprTest.Ok04_WhitespaceBetweenTermsAndCommas;
begin
  ExpectOk(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[1/6] G[2/6] ,  G[1/2]G[2/2]' + #10);
end;

procedure TDLT2d1ConvertGlyphExprTest.Ok05_ReOrderedStitchG2;
begin
  ExpectOk(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[2/2]G[1/2]' + #10);
end;

procedure TDLT2d1ConvertGlyphExprTest.Ok06_OnePerNFormPlus;
begin
  ExpectOk(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[*/4], G[1]' + #10);
end;

procedure TDLT2d1ConvertGlyphExprTest.Ok07_GIBesideGI;
begin
  ExpectOk(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[1/4]G[2]' + #10);
end;

procedure TDLT2d1ConvertGlyphExprTest.Ok08_NoGExpressionAtAll;
begin
  ExpectOk(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Caption <- Caption' + #10);
end;

procedure TDLT2d1ConvertGlyphExprTest.Err09_UnterminatedTerm;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[1/4' + #10,
    2, 'column 1: unterminated term');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err10_NonNumericSlot;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[a/4]' + #10,
    2, 'column 3: expected a decimal slot number');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err11_WhitespaceInsideG;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[ 1/4]' + #10,
    2, 'column 3: expected a decimal slot number');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err12_NonNumericCount;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[1/x]' + #10,
    2, 'column 5: expected a decimal count');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err13_JunkAfterATerm;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[1/4]x' + #10,
    2, 'column 7: expected "G["');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err14_TrailingCommaEmptyAlternative;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[1/4],' + #10,
    2, 'column 8: empty alternative');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err15_DoubleCommaEmptyAlternative;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[1/4],,G[1/2]' + #10,
    2, 'column 8: empty alternative');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err16_BareStarWithoutN;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[*]' + #10,
    2, 'column 3: "*" needs a count');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err17_IN;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[5/4]' + #10,
    2, 'column 1: slot 5 exceeds its count 4');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err18_I1;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[0/4]' + #10,
    2, 'column 1: slot 0 is out of range');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err19_N1;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[1/0]' + #10,
    2, 'column 1: count 0 is out of range');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err20_G0;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[*/0]' + #10,
    2, 'column 1: count 0 is out of range');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err21_GIBeyondTheAlternative;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[1/4]G[5]' + #10,
    2, 'column 7: slot 5 exceeds its count 4');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err22_MixedDenominators;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[1/4]G[2/5]' + #10,
    2, 'column 7: mixed denominators in one alternative (/4 and /5)');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err23_TwoAlternativesForOneN;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[1/4], G[*/4]' + #10,
    2, 'column 9: two alternatives for N=4');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err24_TwoDenominatorLessAlternatives;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[1], G[2]' + #10,
    2, 'column 7: two denominator-less alternatives');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err25_GCountMixedWithA;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[count]G[1/4]' + #10,
    2, 'column 1: G[count] must be the whole expression');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err26_GCountWithNoImage;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link NumGlyphs <- Picture G[count]' + #10,
    2, 'G[count] needs exactly one image link from Picture; found 0');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err27_GCountWithTwoImage;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[*/4]' + #10 +
    '#link Glyph2 <- Picture G[1/4]' + #10 +
    '#link NumGlyphs <- Picture G[count]' + #10,
    4, 'G[count] needs exactly one image link from Picture; found 2');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err28_GCountOnlyCountsIts;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- Picture G[*/4]' + #10 +
    '#convert A.TOther -> B.TOther' + #10 +
    '#link NumGlyphs <- Picture G[count]' + #10,
    4, 'G[count] needs exactly one image link from Picture; found 0');
end;

procedure TDLT2d1ConvertGlyphExprTest.Err29_GCountCountsOnlyThe;
begin
  ExpectError(
    '#convert Abcbtn.TabcToggleBtn -> cxButtons.TcxButton, cxButtons' + #10 +
    '#link Glyph <- LargePicture G[*/4]' + #10 +
    '#link NumGlyphs <- Picture G[count]' + #10,
    3, 'G[count] needs exactly one image link from Picture; found 0');
end;

procedure TDLT2d1ConvertGlyphExprTest.PrintParsed_SplitFields;
begin
  var Raw: string;
  Validate(HDR + '#link OptionsImage.Glyph <- Picture G[*/4], G[1/5]G[2/5] : AssignGraphic'#10, ['--print-parsed'], Raw);
  Assert.IsTrue(Raw.Contains('line 2: link OptionsImage.Glyph <- Picture [glyph G[*/4], G[1/5]G[2/5]] [cast AssignGraphic]'), Raw);
end;

procedure TDLT2d1ConvertGlyphExprTest.Warn_StraightCountCarry;
begin
  var Raw: string;
  var Rc: Integer:= Validate(HDR + '#link OptionsImage.Glyph <- Picture G[*/4]'#10'#link OptionsImage.NumGlyphs <- NumGlyphs'#10, [], Raw);
  Assert.IsTrue((Rc = 0) and TDA.Rx(Raw, '(?m)^line 3: warning: .*straight carry of the source glyph count') and TDA.Rx(Raw, '(?m)^OK\s*$'),
    'exit=' + IntToStr(Rc) + ' raw=' + Raw);
end;

procedure TDLT2d1ConvertGlyphExprTest.Control_CountCarryNoGLink;
begin
  var Raw: string;
  var Rc: Integer:= Validate(HDR + '#link OptionsImage.NumGlyphs <- NumGlyphs'#10, [], Raw);
  Assert.IsTrue((Rc = 0) and not TDA.Rx(Raw, 'warning:'), 'exit=' + IntToStr(Rc) + ' raw=' + Raw);
end;

procedure TDLT2d1ConvertGlyphExprTest.Control_CountCarryOtherBlock;
begin
  var Raw: string;
  var Rc: Integer:= Validate(HDR + '#link OptionsImage.Glyph <- Picture G[*/4]'#10'#convert A.TOther -> B.TOther'#10 +
    '#link NumGlyphs <- NumGlyphs'#10, [], Raw);
  Assert.IsTrue((Rc = 0) and not TDA.Rx(Raw, 'warning:'), 'exit=' + IntToStr(Rc) + ' raw=' + Raw);
end;

procedure TDLT2d1ConvertGlyphExprTest.Tree_Indexed;
begin
  Assert.IsTrue(TFile.Exists(FDb), 'index exists');
end;

procedure TDLT2d1ConvertGlyphExprTest.Tree_StrippedFromPathValidates;
begin
  var R:= TDA.Run(['convert-validate', '--rules', FGRules, '--from', 'GlyphLib.TSrcBtn', '--to', 'GlyphLib.TDstBtn', '--db', FDb], FWork);
  Assert.IsTrue((R.ExitCode = 0) and TDA.Rx(R.Both, '(?m)^OK\s*$'), 'exit=' + IntToStr(R.ExitCode) + ' raw=' + R.Both);
end;

procedure TDLT2d1ConvertGlyphExprTest.Control_ApplyPlainBook;
begin
  var R:= TDA.Run(['convert-apply', '--unit', 'MyForm.pas', '--rules', FPlainRules, '--db', FDb], FApp);
  Assert.IsTrue((R.ExitCode = 0) and R.Both.Contains('1 instance(s) converted'), 'exit=' + IntToStr(R.ExitCode) + ' raw=' + R.Both);
end;

procedure TDLT2d1ConvertGlyphExprTest.Apply_RefusesGLinked;
begin
  var R:= TDA.Run(['convert-apply', '--unit', 'MyForm.pas', '--rules', FGRules, '--db', FDb], FApp);
  Assert.IsTrue((R.ExitCode = 1) and TDA.Rx(R.Both, 'line 3: .*glyph-expression links are validated but not yet realised'),
    'exit=' + IntToStr(R.ExitCode) + ' raw=' + R.Both);
end;

procedure TDLT2d1ConvertGlyphExprTest.Apply_NoConvertedInstance;
begin
  var R:= TDA.Run(['convert-apply', '--unit', 'MyForm.pas', '--rules', FGRules, '--db', FDb], FApp);
  Assert.IsFalse(TDA.Rx(R.Both, 'instance\(s\) converted'), R.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d1ConvertGlyphExprTest);

end.
