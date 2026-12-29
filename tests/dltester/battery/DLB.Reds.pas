unit DLB.Reds;

/// <summary>How a failed test is shown: one line with the test, what was expected, what came and the source line; then the full text. And the file with the failed tests only.</summary>
/// <remarks>Everything is read from the result file and the sources, so it also works for a tester that was built before. Stateless.</remarks>

interface

uses
  DLB.TestXml;

type
  /// <summary>A failure text taken apart.</summary>
  TDLBRedText = record
    /// <summary>What was expected; '' when the text does not say it.</summary>
    Expected: string;
    /// <summary>What came; the whole text when it does not name both.</summary>
    Got: string;
    /// <summary>What the test itself adds.</summary>
    Note: string;
  end;

  /// <summary>Formatting of failed tests.</summary>
  TDLBReds = class
  public
    /// <summary>Takes a failure text of DUnitX apart.</summary>
    /// <param name="pOutcome">The result word of the XML; Error = an exception.</param>
    /// <param name="pText">The text on one line.</param>
    /// <returns>The parts.</returns>
    class function Split(const pOutcome, pText: string): TDLBRedText; static;
    /// <summary>Where a test stands.</summary>
    /// <param name="pName">Class and method, possibly with the name of a case behind it.</param>
    /// <param name="pRepo">Repo root.</param>
    /// <returns>Path relative to the repo, a colon and the line of the method, or of the class when it inherits the method; '' when the areas do not hold it.</returns>
    class function Where(const pName, pRepo: string): string; static;
    /// <summary>The line of a failed test: `name  expected: .. | got: .. | file:line`, long values cut.</summary>
    /// <param name="pCase">The test.</param>
    /// <param name="pRepo">Repo root.</param>
    /// <returns>One line without a verdict in front.</returns>
    class function Line(const pCase: TDLBTestCase; const pRepo: string): string; static;
    /// <summary>The full text below that line.</summary>
    /// <param name="pCase">The test.</param>
    /// <returns>One indented line.</returns>
    class function Detail(const pCase: TDLBTestCase): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions;

const
  VALUE_WIDTH = 160;
  OUTCOME_ERROR = 'Error';
  OUTCOME_LOST = 'Lost';
  INDENT = '       ';
  { the texts of DUnitX.ResStrs }
  RX_EQUAL = '^(.*?)Expected (?:creation datetime )?\[(.*?)\] but got \[(.*?)\](?=\s|$)(.*)$';
  RX_HOLDS = '^\[(.*)\] does not (contain|start with|end with|match) \[(.*?)\](?=\s|$)(.*)$';
  RX_OTHER = '^Expected \[(.*?)\] equals actual \[(.*?)\](?=\s|$)(.*)$'; // a test that wants another value than this one
  RX_TRUTH = '^Condition is (True|False) when (True|False) expected\.(.*)$';
  RX_NIL = '^(\w+) is (Not )?(Nil|Null|Empty) when (Not )?(?:Nil|Null|Empty) expected\.(.*)$';
  EXPECTED_AT = 2;
  GOT_AT = 3;
  NOTE_AT = 4;

function Unbracket(const pText: string): string;
begin
  Result:= pText.Trim;
  if Result.StartsWith('[') and Result.EndsWith(']') then Result:= Result.Substring(1, Result.Length - Length('[]')).Trim;
end;

class function TDLBReds.Split(const pOutcome, pText: string): TDLBRedText;  // dl:ok too-many-exit-points@d57b -- REVIEWED 2026-12-28 TESTS312: one guard for each form of the DUnitX texts
begin
  Result:= Default(TDLBRedText);
  Result.Got:= pText;
  if SameText(pOutcome, OUTCOME_LOST) then
  begin
    Result.Expected:= 'a result';
    Result.Got:= 'none';
    Result.Note:= pText;
    Exit;
  end;
  var M: TMatch:= TRegEx.Match(pText, RX_EQUAL, [roSingleLine]);
  if M.Success then
  begin
    Result.Expected:= M.Groups[EXPECTED_AT].Value;
    Result.Got:= M.Groups[GOT_AT].Value;
    Result.Note:= (M.Groups[1].Value + M.Groups[NOTE_AT].Value).Trim;
    Exit;
  end;
  M:= TRegEx.Match(pText, RX_OTHER, [roSingleLine]);
  if M.Success then
  begin
    Result.Expected:= Format('not [%s]', [M.Groups[1].Value]);
    Result.Got:= M.Groups[2].Value;
    Result.Note:= M.Groups[3].Value.Trim;
    Exit;
  end;
  M:= TRegEx.Match(pText, RX_TRUTH, [roSingleLine]);
  if M.Success then
  begin
    Result.Expected:= M.Groups[2].Value;
    Result.Got:= M.Groups[1].Value;
    Result.Note:= Unbracket(M.Groups[3].Value);
    Exit;
  end;
  M:= TRegEx.Match(pText, RX_HOLDS, [roSingleLine]);
  if M.Success then
  begin
    Result.Expected:= Format('%s [%s]', [M.Groups[2].Value, M.Groups[3].Value]);
    Result.Got:= M.Groups[1].Value;
    Result.Note:= M.Groups[4].Value.Trim;
    Exit;
  end;
  M:= TRegEx.Match(pText, RX_NIL, [roSingleLine]);
  if M.Success then
  begin
    Result.Expected:= M.Groups[4].Value + M.Groups[3].Value;
    Result.Got:= M.Groups[2].Value + M.Groups[3].Value;
    Result.Note:= Unbracket(M.Groups[5].Value);
    Exit;
  end;
  if SameText(pOutcome, OUTCOME_ERROR) then Result.Expected:= 'no exception';
end;

{ The number of the first line that matches; 0 = none. }
function LineOf(const pText, pPattern: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pText, pPattern, [roIgnoreCase, roMultiLine]);
  if not M.Success then Exit(0);
  Result:= 1;
  for var I: Integer:= 1 to M.Index - 1 do
    if pText[I] = #10 then Inc(Result);
end;

class function TDLBReds.Where(const pName, pRepo: string): string;
begin
  var Part: TArray<string>:= pName.Split(['.', '(', ' ']);
  var Areas: string:= TPath.Combine(pRepo, 'tests\dltester\areas');
  if (Length(Part) < 2) or not TRegEx.IsMatch(Part[0] + Part[1], '^\w+$') or not TDirectory.Exists(Areas) then Exit('');
  var Method: string:= Format('^[ \t]*(class )?(procedure|function) %s\.%s\b', [Part[0], Part[1]]);
  var InClass: string:= '';
  for var F: string in TDirectory.GetFiles(Areas, '*.pas', TSearchOption.soAllDirectories) do
  begin
    var Text: string:= TFile.ReadAllText(F, TEncoding.ANSI);
    if not Text.Contains(Part[0]) then Continue;
    var At: Integer:= LineOf(Text, Method);
    if At > 0 then Exit(Format('%s:%d', [ExtractRelativePath(IncludeTrailingPathDelimiter(pRepo), F), At]));
    At:= LineOf(Text, '^[ \t]*' + Part[0] + '\s*=\s*class\b');
    if At > 0 then InClass:= Format('%s:%d', [ExtractRelativePath(IncludeTrailingPathDelimiter(pRepo), F), At]);
  end;
  Result:= InClass;
end;

function Cut(const pText: string): string;
begin
  Result:= if pText.Length > VALUE_WIDTH then pText.Substring(0, VALUE_WIDTH) + '..' else pText;
end;

class function TDLBReds.Line(const pCase: TDLBTestCase; const pRepo: string): string;
begin
  var T: TDLBRedText:= Split(pCase.Outcome, pCase.Text);
  Result:= pCase.Name + '  ';
  if T.Expected <> '' then Result:= Result + 'expected: ' + Cut(T.Expected) + ' | ';
  Result:= Result + 'got: ' + Cut(T.Got);
  if T.Note <> '' then Result:= Result + ' | ' + Cut(T.Note);
  var At: string:= Where(pCase.Name, pRepo);
  if At <> '' then Result:= Result + ' | ' + At;
end;

class function TDLBReds.Detail(const pCase: TDLBTestCase): string;
begin
  Result:= Format('%s%s: %s', [INDENT, pCase.Outcome, pCase.Text]);
end;

end.