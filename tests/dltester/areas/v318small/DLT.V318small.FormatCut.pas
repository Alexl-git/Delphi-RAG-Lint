unit DLT.V318small.FormatCut;

/// <summary>format-specifier-invalid: a lone % in a format text cuts the rest without an error, a % in front of an unknown
/// letter raises. The rule says which of the two happens, and reads constants and joined texts.</summary>
/// <remarks>Category v318small. Fixture: tests\lint-project\v318_format.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>What Format does with a malformed text, and what the rule says of it.</summary>
  [TestFixture]
  [Category('v318small')]
  TDLTV318FormatCutTest = class
  strict private
    class function Found: string; static;
  public
    /// <summary>The fact behind the rule: Format of the RTL itself.</summary>
    /// <param name="pText">The format text; it gets the one value A.</param>
    /// <param name="pWant">Its result, 'raises' for EConvertError.</param>
    [Test]
    [TestCase('blank', '100% sure %s;100', ';')]
    [TestCase('end', '%s 100%;A 100', ';')]
    [TestCase('blank after the width', 'x%5 s;x', ';')]
    [TestCase('percent after an index', 'x%0:%;x', ';')]
    [TestCase('comma', '100%, %s;100', ';')]
    [TestCase('letter', '%q;raises', ';')]
    [TestCase('escaped', '100%% %s;100% A', ';')]
    procedure Rtl_Format(const pText, pWant: string);
    /// <summary>The rule reports the lines marked HIT and no other.</summary>
    [Test]
    procedure Rule_HitLinesOnly;
    /// <summary>The message tells a cut from an error, and a lost text from a lost %.</summary>
    /// <param name="pLine">A piece of the source line.</param>
    /// <param name="pSays">What its message has.</param>
    [Test]
    [TestCase('text lost', '100% sure %s'', [AName]));~ends the text at "% " without an error', '~')]
    [TestCase('sign lost', '''%s 100%''~drops the "%" at the end', '~')]
    [TestCase('raises', '''%q''~raises EConvertError at "%q"', '~')]
    procedure Rule_Message(const pLine, pSays: string);
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.SysUtils,
  DLT.SharedFixture;

const
  RULE     = 'format-specifier-invalid';
  FOLDER   = 'v318_format';
  UNIT_PAS = 'uFormatCut.pas';
  HIT_MARK = '// HIT';

procedure TDLTV318FormatCutTest.Rtl_Format(const pText, pWant: string);
begin
  var Got: string;
  try
    Got:= Format(pText, ['A']);
  except
    on EConvertError do Got:= 'raises';
  end;
  Assert.AreEqual(pWant, Got);
end;

{ The findings of the unit, one line each: line number, blank, message. }
class function TDLTV318FormatCutTest.Found: string;
begin
  Result:= '';
  var Json: string:= TDLSharedFixture.LintProject(FOLDER).Lint(['--rule', RULE]);
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Json);
  try
    Assert.IsTrue(Doc is TJSONArray, Json);
    for var F: TJSONValue in TJSONArray(Doc) do
      if F.GetValue<string>('file_path', '').EndsWith(UNIT_PAS, True) then
        Result:= Result + F.GetValue<string>('start_line', '') + ' ' + F.GetValue<string>('message', '') + sLineBreak;
  finally
    Doc.Free;
  end;
end;

procedure TDLTV318FormatCutTest.Rule_HitLinesOnly;
begin
  var Answer: string:= sLineBreak + Found;
  var Text: TArray<string>:= TFile.ReadAllLines(TPath.Combine(TDLSharedFixture.LintProject(FOLDER).Src, UNIT_PAS));
  var Wrong: string:= '';
  for var I: Integer:= 0 to High(Text) do
    if ContainsStr(Answer, sLineBreak + (I + 1).ToString + ' ') <> ContainsStr(Text[I], HIT_MARK) then
      Wrong:= Wrong + sLineBreak + (I + 1).ToString + ': ' + Text[I].Trim;
  Assert.AreEqual('', Wrong, 'lines where rule and mark differ');
end;

procedure TDLTV318FormatCutTest.Rule_Message(const pLine, pSays: string);
begin
  var Text: TArray<string>:= TFile.ReadAllLines(TPath.Combine(TDLSharedFixture.LintProject(FOLDER).Src, UNIT_PAS));
  var Line: Integer:= 0;
  while (Line < Length(Text)) and not ContainsStr(Text[Line], pLine) do Inc(Line);
  for var Finding: string in Found.Split([sLineBreak]) do
    if Finding.StartsWith((Line + 1).ToString + ' ') then
    begin
      Assert.Contains(Finding, pSays);
      Exit;
    end;
  Assert.Fail('no finding on line ' + (Line + 1).ToString);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV318FormatCutTest);

end.