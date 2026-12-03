unit DLT.T2d1.ConvertTagDirective;

/// <summary>`#tag &lt;Ident&gt;` is tolerated by convert-validate and invents no rule: a tagged and an untagged book parse
/// to the same rule count; an unknown directive still errors (positive control); a #tag before any #convert and a
/// bare #tag are errors with their own messages.</summary>
/// <remarks>Twin of tests\autotest\run_convert_tag_directive.ps1 (7 checks -> 7 tests, same expectations).
/// Category t2d1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Result of one convert-validate run: exit code, merged output and the parsed rule count (-1 when absent).</summary>
  TTagRun = record
    Exit: Integer;
    Text: string;
    Rules: Integer;
  end;

  /// <summary>run_convert_tag_directive.ps1 twin.</summary>
  [TestFixture]
  [Category('t2d1')]
  TDLT2d1ConvertTagDirectiveTest = class
  strict private
    FWork: string;
    FTagged, FUntagged, FFrob, FOrphan, FBare: TTagRun;
    function Validate(const pName: string; const pLines: array of string): TTagRun;
  public
    /// <summary>Writes the five books and validates each.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>#tag inside a #convert block validates OK.</summary>
    [Test] procedure Tag_ValidatesOk;
    /// <summary>no unknown-directive error is reported for #tag.</summary>
    [Test] procedure Tag_NoUnknownDirective;
    /// <summary>tagged and untagged parse to the same rule count.</summary>
    [Test] procedure Tag_InventsNoRule;
    /// <summary>control: an unknown directive still errors.</summary>
    [Test] procedure Control_UnknownStillErrors;
    /// <summary>a #tag before any #convert is an error.</summary>
    [Test] procedure Orphan_IsError;
    /// <summary>... and it is not reported as an unknown directive.</summary>
    [Test] procedure Orphan_NotUnknown;
    /// <summary>a bare #tag with no name is an error.</summary>
    [Test] procedure Bare_IsError;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.T2d1.Common;

const
  CONVERT_LINE = '#convert Bde.DBTables.TQuery -> FireDAC.Comp.Client.TFDQuery, FireDAC.Comp.Client';
  LINK_LINE = '#link SQL <- SQL';

function TDLT2d1ConvertTagDirectiveTest.Validate(const pName: string; const pLines: array of string): TTagRun;
begin
  var Text: string:= '';
  for var L: string in pLines do
    Text:= Text + L + #10;
  var P: string:= TPath.Combine(FWork, pName);
  TDA.Write(P, Text);
  var R:= TDA.Run(['convert-validate', '--rules', P, '--print-parsed'], FWork);
  Result.Exit:= R.ExitCode;
  Result.Text:= R.Both;
  Result.Rules:= -1;
  var M: TMatch:= TRegEx.Match(Result.Text, 'parsed\s+(\d+)\s+rule\(s\)');
  if M.Success then
    Result.Rules:= StrToInt(M.Groups[1].Value);
end;

procedure TDLT2d1ConvertTagDirectiveTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d1-tagdir');
  FTagged:= Validate('tagged.rules', [CONVERT_LINE, '#tag BDEtoFireDAC', LINK_LINE]);
  FUntagged:= Validate('untagged.rules', [CONVERT_LINE, LINK_LINE]);
  FFrob:= Validate('frob.rules', [CONVERT_LINE, '#frobnicate BDEtoFireDAC', LINK_LINE]);
  FOrphan:= Validate('orphan.rules', ['#tag BDEtoFireDAC', CONVERT_LINE, LINK_LINE]);
  FBare:= Validate('bare.rules', [CONVERT_LINE, '#tag', LINK_LINE]);
end;

procedure TDLT2d1ConvertTagDirectiveTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d1ConvertTagDirectiveTest.Tag_ValidatesOk;
begin
  Assert.AreEqual(0, FTagged.Exit, FTagged.Text);
end;

procedure TDLT2d1ConvertTagDirectiveTest.Tag_NoUnknownDirective;
begin
  Assert.IsFalse(TDA.Rx(FTagged.Text, 'unknown directive: #tag'), FTagged.Text);
end;

procedure TDLT2d1ConvertTagDirectiveTest.Tag_InventsNoRule;
begin
  Assert.IsTrue((FTagged.Rules >= 1) and (FTagged.Rules = FUntagged.Rules),
    'tagged=' + IntToStr(FTagged.Rules) + ' untagged=' + IntToStr(FUntagged.Rules));
end;

procedure TDLT2d1ConvertTagDirectiveTest.Control_UnknownStillErrors;
begin
  Assert.IsTrue((FFrob.Exit <> 0) and TDA.Rx(FFrob.Text, 'unknown directive: #frobnicate'), 'exit=' + IntToStr(FFrob.Exit) + ' ' + FFrob.Text);
end;

procedure TDLT2d1ConvertTagDirectiveTest.Orphan_IsError;
begin
  Assert.IsTrue((FOrphan.Exit <> 0) and TDA.Rx(FOrphan.Text, '#tag before any #convert'), 'exit=' + IntToStr(FOrphan.Exit) + ' ' + FOrphan.Text);
end;

procedure TDLT2d1ConvertTagDirectiveTest.Orphan_NotUnknown;
begin
  Assert.IsFalse(TDA.Rx(FOrphan.Text, 'unknown directive: #tag'), FOrphan.Text);
end;

procedure TDLT2d1ConvertTagDirectiveTest.Bare_IsError;
begin
  Assert.IsTrue((FBare.Exit <> 0) and TDA.Rx(FBare.Text, '#tag requires a tag name'), 'exit=' + IntToStr(FBare.Exit) + ' ' + FBare.Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d1ConvertTagDirectiveTest);

end.
