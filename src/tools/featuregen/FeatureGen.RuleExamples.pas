unit FeatureGen.RuleExamples;

{ The rule example collection: docs\examples\rules\<rule-id>.md holds one WRONG and one RIGHT Delphi example of
  one lint rule and is the only copy written by hand. This unit reads the files, builds the compilable unit around
  a snippet (the test area v280examples28 lints and compiles it) and renders everything that is generated:
  the collection's README.md, the wiki pages, the website pages and rules\rule-examples.jsonl, which
  `drag-lint explain` reads. Format: docs\examples\rules\FORMAT.md. }

interface

uses
  System.SysUtils
  , System.JSON
  , FeatureGen.Output
  ;

const
  /// <summary>The collection's folder, repo-relative.</summary>
  EXAMPLES_DIR = 'docs\examples\rules\';
  /// <summary>Rules that have no example yet, one id per line; '#' starts a comment line. The list only shrinks.</summary>
  EXAMPLES_MISSING = EXAMPLES_DIR + 'missing.txt';
  /// <summary>The generated data file, one JSON object per line; not *.json, so the rule catalogue does not read it as a sidecar.</summary>
  EXAMPLES_DATA = 'rules\rule-examples.jsonl';

type
  /// <summary>One fenced block of an example.</summary>
  TExampleBlock = record
    /// <summary>The fence language: pascal, dfm, sql, ini or text.</summary>
    Lang: string;
    /// <summary>The file name after the language (```text Shapes.inc); '' = the name follows from the unit.</summary>
    FileName: string;
    /// <summary>The code, LF line ends, no trailing line end.</summary>
    Text: string;
  end;

  /// <summary>One example file.</summary>
  TRuleExample = record
    /// <summary>The rule id; equals the file name.</summary>
    Rule: string;
    /// <summary>Why it matters, one paragraph of plain text.</summary>
    Why: string;
    /// <summary>The units the snippets use, as written in the header.</summary>
    Units: TArray<string>;
    /// <summary>Other rules that rightly report the wrong example too.</summary>
    Also: TArray<string>;
    /// <summary>True: the rule needs an index, so the example is linted as a project (header "scope: project").</summary>
    ProjectScope: Boolean;
    /// <summary>Why the example cannot be compiled here; '' = it compiles.</summary>
    NoCompile: string;
    /// <summary>Why the compiler refuses the wrong version only (the rule guards older versions); '' = it compiles.</summary>
    WrongNoCompile: string;
    /// <summary>Why the test cannot lint the example (it would need 1500 lines, or a file that is no text); '' = it is linted.</summary>
    NoProof: string;
    /// <summary>The lint configuration the example is checked with, JSON; '' = the defaults.</summary>
    Config: string;
    /// <summary>True: the example is checked with an index of a small stand-in library; needs ProjectScope.</summary>
    UsesLibrary: Boolean;
    /// <summary>The blocks of the section Wrong.</summary>
    Wrong: TArray<TExampleBlock>;
    /// <summary>The blocks of the section Right.</summary>
    Right: TArray<TExampleBlock>;
    /// <summary>The section Delphi 5 as markdown; '' = the right version needs no other form there.</summary>
    Delphi5: string;
  end;

  /// <summary>One source file made from an example.</summary>
  TExampleSource = record
    /// <summary>File name without a path; a unit has the name its heading gives.</summary>
    FileName: string;
    /// <summary>The file text, CRLF line ends.</summary>
    Text: string;
  end;

/// <summary>Reads the text of one example file.</summary>
/// <param name="pText">The file text, any line ends.</param>
/// <param name="pRule">The rule id the file name gives.</param>
/// <returns>The example.</returns>
/// <exception cref="EFeatureGen">A header key is unknown, a section is missing or empty, the id differs from pRule,
/// text stands between the blocks, a fence is not closed, or a character is not 7-bit ASCII. The message starts with pRule.</exception>
function ParseRuleExample(const pText, pRule: string): TRuleExample;

/// <summary>Reads every example file of the collection.</summary>
/// <param name="pRepo">Repository root.</param>
/// <returns>The examples, ordinal by rule id; empty when the folder does not exist.</returns>
/// <exception cref="EFeatureGen">As ParseRuleExample.</exception>
function LoadRuleExamples(const pRepo: string): TArray<TRuleExample>;

/// <summary>Builds a unit that compiles from a snippet.</summary>
/// <param name="pCode">The snippet. A complete unit, program, library or package is returned unchanged.</param>
/// <param name="pUnitName">The name of the unit.</param>
/// <param name="pUnits">The units for the uses clause.</param>
/// <returns>The unit, CRLF line ends.</returns>
/// <remarks>What stands before the first routine goes to the interface section, the routines go to the implementation, and
/// the heading of every plain routine is repeated in the interface: an example is not reported as unused.</remarks>
function UnitOfSnippet(const pCode, pUnitName: string; const pUnits: TArray<string>): string;

/// <summary>The source files of one side of an example, ready to be linted and compiled.</summary>
/// <param name="pExample">The example.</param>
/// <param name="pWrong">True: the wrong version; False: the right one.</param>
/// <returns>One file per block. A snippet becomes the unit Ex_&lt;rule&gt;, "-" as "_"; a form gets the name of the unit before it.</returns>
function ExampleSources(const pExample: TRuleExample; pWrong: Boolean): TArray<TExampleSource>;

/// <summary>True when the files of the example need a folder of their own: they carry unit names of their own, which other
/// examples may use too, or the example is a project or has a lint configuration.</summary>
/// <param name="pExample">The example.</param>
/// <returns>False when both versions are one snippet unit with a name no other example has.</returns>
function ExampleStandsAlone(const pExample: TRuleExample): Boolean;

/// <summary>Renders README.md of the collection, the wiki pages and rules\rule-examples.jsonl.</summary>
/// <param name="pRepo">Repository root.</param>
/// <param name="pRules">The parsed "rules --json" output; read only.</param>
/// <param name="pWriter">Receives the files; its root is the repository or a copy of it.</param>
/// <exception cref="EFeatureGen">An example is malformed or names a rule the catalogue does not have.</exception>
/// <remarks>Without the folder docs\examples\rules nothing is written.</remarks>
procedure BuildRuleExamples(const pRepo: string; const pRules: TJSONValue; const pWriter: TOutputWriter);

/// <summary>Renders the website pages rule-examples/index.md and one page per group from rules\rule-examples.jsonl.</summary>
/// <param name="pRepo">Repository root.</param>
/// <param name="pProduct">The product value of the front matter.</param>
/// <param name="pWriter">Receives the pages; its root is the site root.</param>
/// <returns>True when pages were written; False when the data file does not exist.</returns>
function BuildRuleExamplesSite(const pRepo, pProduct: string; const pWriter: TOutputWriter): Boolean;

implementation

uses
  System.Classes
  , System.IOUtils
  , System.StrUtils
  , System.Generics.Collections
  , System.Generics.Defaults
  ;

const
  CRLF = #13#10;
  FENCE = '```';
  HEADER_LINE = '---';
  SECTION_WRONG = '## Wrong';
  SECTION_RIGHT = '## Right';
  SECTION_DELPHI5 = '## Delphi 5';
  ASCII_MAX = #127;
  SPLIT_CATEGORY = 'bug-patterns';  // one page of it would hold more than 200 rules
  COMPLETE_SOURCE: array[0..3] of string = ('unit', 'program', 'library', 'package');
  GENERATED = '*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*';

type
  { One rule as a page shows it: the row of rules\rule-examples.jsonl. }
  TPageRow = record
    Rule, Category, Title, Severity, Why, Units, Wrong, Right, Delphi5: string;
    Enabled: Boolean;
  end;

{ ---- reading ---- }

function LinesOf(const pText: string): TArray<string>;
begin
  Result := pText.Replace(CRLF, #10).Split([#10]);
end;

function WordsOf(const pValue: string): TArray<string>;
var
  lPart: string;
begin
  Result := nil;
  for lPart in pValue.Split([',']) do
    if Trim(lPart) <> '' then
      Result := Result + [Trim(lPart)];
end;

{ Reads the header between the two '---' lines; returns the index of the first line after it. }
function ReadHeader(const pLines: TArray<string>; var pExample: TRuleExample): Integer;
var
  lColon: Integer;
  lKey, lValue: string;
begin
  if (Length(pLines) = 0) or (pLines[0] <> HEADER_LINE) then
    raise EFeatureGen.CreateFmt('%s: the file must start with a header (---)', [pExample.Rule]);
  Result := 1;
  while (Result < Length(pLines)) and (pLines[Result] <> HEADER_LINE) do
  begin
    lColon := Pos(':', pLines[Result]);
    lKey := Trim(Copy(pLines[Result], 1, lColon - 1));
    lValue := Trim(Copy(pLines[Result], lColon + 1, MaxInt));
    if (lColon = 0) or (lValue = '') then
      raise EFeatureGen.CreateFmt('%s: header line %d is not "key: value"', [pExample.Rule, Result + 1])
    else if (lKey = 'rule') and (lValue <> pExample.Rule) then
      raise EFeatureGen.CreateFmt('%s: the header names the rule %s', [pExample.Rule, lValue])
    else if lKey = 'rule' then
      { checked above }
    else if lKey = 'units' then
      pExample.Units := WordsOf(lValue)
    else if lKey = 'also' then
      pExample.Also := WordsOf(lValue)
    else if (lKey = 'scope') and (lValue = 'project') then
      pExample.ProjectScope := True
    else if lKey = 'no-compile' then
      pExample.NoCompile := lValue
    else if (lKey = 'library') and (lValue = 'yes') then
      pExample.UsesLibrary := True
    else if lKey = 'config' then
      pExample.Config := lValue
    else if lKey = 'no-proof' then
      pExample.NoProof := lValue
    else if lKey = 'wrong-no-compile' then
      pExample.WrongNoCompile := lValue
    else
      raise EFeatureGen.CreateFmt('%s: unknown header line "%s"', [pExample.Rule, pLines[Result]]);
    Inc(Result);
  end;
  if Result >= Length(pLines) then
    raise EFeatureGen.CreateFmt('%s: the header is not closed', [pExample.Rule]);
  Inc(Result);
end;

{ The fenced blocks of a section. }
function BlocksOf(const pBody, pRule, pSection: string): TArray<TExampleBlock>;
var
  lLine: string;
  lWords: TArray<string>;
  lOpen: Boolean;
  lBlock: TExampleBlock;
begin
  Result := nil;
  lOpen := False;
  lBlock := Default(TExampleBlock);
  for lLine in pBody.Split([#10]) do
    if lOpen and (lLine = FENCE) then
    begin
      lBlock.Text := lBlock.Text.TrimRight([#10]);
      if Trim(lBlock.Text) = '' then
        raise EFeatureGen.CreateFmt('%s: empty block in "%s"', [pRule, pSection]);
      Result := Result + [lBlock];
      lOpen := False;
    end
    else if lOpen then
      lBlock.Text := lBlock.Text + lLine + #10
    else if lLine.StartsWith(FENCE) then
    begin
      lWords := Copy(lLine, Length(FENCE) + 1, MaxInt).Split([' ']);
      lBlock.Lang := if Length(lWords) > 0 then lWords[0] else '';
      lBlock.FileName := if Length(lWords) > 1 then lWords[1] else '';
      lBlock.Text := '';
      if not MatchStr(lBlock.Lang, ['pascal', 'dfm', 'sql', 'ini', 'text']) then
        raise EFeatureGen.CreateFmt('%s: unknown block language "%s"', [pRule, lBlock.Lang]);
      lOpen := True;
    end
    else if Trim(lLine) <> '' then
      raise EFeatureGen.CreateFmt('%s: "%s" may hold code blocks only, not "%s"', [pRule, pSection, lLine]);
  if lOpen then
    raise EFeatureGen.CreateFmt('%s: a block of "%s" is not closed', [pRule, pSection]);
  if Length(Result) = 0 then
    raise EFeatureGen.CreateFmt('%s: "%s" has no code block', [pRule, pSection]);
end;

function ParseRuleExample(const pText, pRule: string): TRuleExample;
var
  lLines: TArray<string>;
  lSections: TDictionary<string, string>;
  lCurrent, lLine, lBody: string;
  lCh: Char;
  lFenced: Boolean;
  lI: Integer;
begin
  Result := Default(TRuleExample);
  Result.Rule := pRule;
  for lCh in pText do
    if lCh > ASCII_MAX then
      raise EFeatureGen.CreateFmt('%s: non-ASCII character U+%.4X', [pRule, Ord(lCh)]);
  lLines := LinesOf(pText);
  lI := ReadHeader(lLines, Result);
  lSections := TDictionary<string, string>.Create;
  try
    lCurrent := '';
    lFenced := False;
    while lI < Length(lLines) do
    begin
      lLine := lLines[lI];
      Inc(lI);
      if lLine.StartsWith(FENCE) then
        lFenced := not lFenced;
      if not lFenced and (lLine.StartsWith('# ') or lLine.StartsWith('## ')) then
      begin
        if not MatchStr(lLine, ['# ' + pRule, SECTION_WRONG, SECTION_RIGHT, SECTION_DELPHI5]) or lSections.ContainsKey(lLine) then
          raise EFeatureGen.CreateFmt('%s: unexpected heading "%s"', [pRule, lLine]);
        lCurrent := lLine;
        lSections.Add(lCurrent, '');
      end
      else if lCurrent <> '' then
        lSections[lCurrent] := lSections[lCurrent] + lLine + #10
      else if Trim(lLine) <> '' then
        raise EFeatureGen.CreateFmt('%s: text before the heading "# %s"', [pRule, pRule]);
    end;
    if not lSections.TryGetValue('# ' + pRule, lBody) or (Trim(lBody) = '') then
      raise EFeatureGen.CreateFmt('%s: no text under "# %s" that says why it matters', [pRule, pRule]);
    Result.Why := Trim(lBody).Replace(#10, ' ');
    if not lSections.TryGetValue(SECTION_WRONG, lBody) then
      raise EFeatureGen.CreateFmt('%s: no section "%s"', [pRule, SECTION_WRONG]);
    Result.Wrong := BlocksOf(lBody, pRule, SECTION_WRONG);
    if not lSections.TryGetValue(SECTION_RIGHT, lBody) then
      raise EFeatureGen.CreateFmt('%s: no section "%s"', [pRule, SECTION_RIGHT]);
    Result.Right := BlocksOf(lBody, pRule, SECTION_RIGHT);
    if lSections.TryGetValue(SECTION_DELPHI5, lBody) then
      Result.Delphi5 := Trim(lBody);
  finally
    lSections.Free;
  end;
end;

function LoadRuleExamples(const pRepo: string): TArray<TRuleExample>;
var
  lDir, lFile, lRule: string;
  lFiles: TArray<string>;
begin
  Result := nil;
  lDir := TPath.Combine(pRepo, EXAMPLES_DIR);
  if not TDirectory.Exists(lDir) then
    Exit;
  lFiles := TDirectory.GetFiles(lDir, '*.md');
  TArray.Sort<string>(lFiles, TStringComparer.Ordinal);
  for lFile in lFiles do
  begin
    lRule := TPath.GetFileNameWithoutExtension(lFile);
    if not MatchStr(lRule, ['README', 'FORMAT']) then
      Result := Result + [ParseRuleExample(TFile.ReadAllText(lFile, TEncoding.UTF8), lRule)];
  end;
end;

{ ---- the unit around a snippet ---- }

{ The first word of the text in lower case; '' when the text is empty or starts with a space. }
function FirstWord(const pText: string): string;
var
  lEnd: Integer;
begin
  lEnd := 1;
  while (lEnd <= Length(pText)) and CharInSet(pText[lEnd], ['A'..'Z', 'a'..'z']) do
    Inc(lEnd);
  Result := LowerCase(Copy(pText, 1, lEnd - 1));
end;

function StartsRoutine(const pLine: string): Boolean;
begin
  Result := MatchStr(FirstWord(pLine), ['procedure', 'function', 'constructor', 'destructor', 'class', 'operator', 'initialization', 'begin']);
end;

{ The heading that starts at pLines[pAt], up to its semicolon; '' for a method or an operator. }
function PlainHeading(const pLines: TArray<string>; pAt: Integer): string;
var
  lDepth, lI: Integer;
  lName, lRest: string;
begin
  Result := '';
  if not MatchStr(FirstWord(pLines[pAt]), ['procedure', 'function']) then
    Exit;
  lName := pLines[pAt].Split([' ', '(', ':', ';'])[1];
  if (lName = '') or lName.Contains('.') then
    Exit;
  lRest := string.Join(CRLF, pLines, pAt, Length(pLines) - pAt);
  lDepth := 0;
  for lI := 1 to Length(lRest) do
    case lRest[lI] of
      '(': Inc(lDepth);
      ')': Dec(lDepth);
      ';': if lDepth = 0 then
           begin
             lRest := Copy(lRest, 1, lI) + Copy(lRest, lI + 1, MaxInt).Split([#13])[0];
             Exit(if ContainsText(lRest, ' external ') then '' else lRest);
           end;
    end;
end;

function UnitOfSnippet(const pCode, pUnitName: string; const pUnits: TArray<string>): string;
var
  lLines: TArray<string>;
  lHeadings: TArray<string>;
  lHeading: string;
  lI, lFirst, lBack: Integer;
begin
  if MatchStr(FirstWord(pCode), COMPLETE_SOURCE) then
    Exit(pCode.Replace(CRLF, #10).Replace(#10, CRLF) + CRLF);
  lLines := LinesOf(pCode);
  lFirst := 0;
  while (lFirst < Length(lLines)) and not StartsRoutine(lLines[lFirst]) do
    Inc(lFirst);
  { a comment directly above the first routine belongs to it }
  lBack := lFirst;
  while (lBack > 0) and lLines[lBack - 1].StartsWith('//') do
    Dec(lBack);
  lHeadings := nil;
  for lI := lFirst to High(lLines) do
  begin
    lHeading := PlainHeading(lLines, lI);
    if lHeading <> '' then
      lHeadings := lHeadings + [lHeading];
  end;
  Result := 'unit ' + pUnitName + ';' + CRLF + CRLF + 'interface' + CRLF + CRLF;
  if Length(pUnits) > 0 then
    Result := Result + 'uses' + CRLF + '  ' + string.Join(',' + CRLF + '  ', pUnits) + ';' + CRLF + CRLF;
  Result := Result + string.Join(CRLF, Copy(lLines, 0, lBack)) + CRLF + CRLF + string.Join(CRLF, lHeadings) + CRLF + CRLF
    + 'implementation' + CRLF + CRLF + string.Join(CRLF, Copy(lLines, lBack, MaxInt)) + CRLF + CRLF + 'end.' + CRLF;
end;

function ExampleSources(const pExample: TRuleExample; pWrong: Boolean): TArray<TExampleSource>;
var
  lBlocks: TArray<TExampleBlock>;
  lBlock: TExampleBlock;
  lSource: TExampleSource;
  lName: string;
begin
  Result := nil;
  lName := 'Ex_' + pExample.Rule.Replace('-', '_');
  lBlocks := if pWrong then pExample.Wrong else pExample.Right;
  for lBlock in lBlocks do
  begin
    lSource.Text := lBlock.Text.Replace(#10, CRLF) + CRLF;
    if lBlock.Lang = 'pascal' then
    begin
      if MatchStr(FirstWord(lBlock.Text), COMPLETE_SOURCE) then
        lName := lBlock.Text.TrimLeft.Split([' ', ';', #10])[1];
      lSource.Text := UnitOfSnippet(lBlock.Text, lName, pExample.Units);
      lSource.FileName := lName + (if FirstWord(lBlock.Text) = 'program' then '.dpr' else '.pas');
    end
    else
    begin
      { a form alone: the linter and the compiler reach it through a unit }
      if (lBlock.Lang = 'dfm') and (Length(Result) = 0) then
      begin
        lSource.Text := UnitOfSnippet('unit ' + lName + ';'#10#10'interface'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.', lName, nil);
        lSource.FileName := lName + '.pas';
        Result := [lSource];
        lSource.Text := lBlock.Text.Replace(#10, CRLF) + CRLF;
      end;
      lSource.FileName := lName + '.' + lBlock.Lang;
    end;
    if lBlock.FileName <> '' then
      lSource.FileName := lBlock.FileName;
    Result := Result + [lSource];
  end;
end;

function ExampleStandsAlone(const pExample: TRuleExample): Boolean;
var
  lSource: TExampleSource;
begin
  Result := pExample.ProjectScope or (pExample.Config <> '');
  for lSource in ExampleSources(pExample, True) + ExampleSources(pExample, False) do
    Result := Result or not lSource.FileName.StartsWith('Ex_');
end;

{ ---- the data file ---- }

{ The blocks as one text for explain and for the data file: a pascal block bare, another one after a comment line. }
function PlainText(const pBlocks: TArray<TExampleBlock>): string;
var
  lBlock: TExampleBlock;
  lTexts: TArray<string>;
begin
  lTexts := nil;
  for lBlock in pBlocks do
    lTexts := lTexts + [(if lBlock.Lang = 'pascal' then '' else '// ' + (if lBlock.FileName = '' then lBlock.Lang else lBlock.FileName) + ':'#10) + lBlock.Text];
  Result := string.Join(#10#10, lTexts);
end;

function BlocksToJson(const pBlocks: TArray<TExampleBlock>): TJSONArray;
var
  lBlock: TExampleBlock;
  lItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for lBlock in pBlocks do
  begin
    lItem := TJSONObject.Create;
    lItem.AddPair('lang', lBlock.Lang);
    if lBlock.FileName <> '' then
      lItem.AddPair('file', lBlock.FileName);
    lItem.AddPair('text', lBlock.Text);
    Result.AddElement(lItem);
  end;
end;

function DataLine(const pExample: TRuleExample; const pRule: TJSONObject): string;
var
  lRow: TJSONObject;
begin
  lRow := TJSONObject.Create;
  try
    lRow.AddPair('id', pExample.Rule);  // first: the readers look for {"id":"<rule>"
    lRow.AddPair('category', pRule.GetValue<string>('category'));
    lRow.AddPair('title', pRule.GetValue<string>('title'));
    lRow.AddPair('severity', pRule.GetValue<string>('default_severity'));
    lRow.AddPair('default_enabled', TJSONBool.Create(pRule.GetValue<Boolean>('default_enabled')));
    lRow.AddPair('why', pExample.Why + (if pExample.Config = '' then '' else ' Checked with this lint configuration: `' + pExample.Config + '`.'));
    lRow.AddPair('units', string.Join(', ', pExample.Units));
    lRow.AddPair('wrong', PlainText(pExample.Wrong));
    lRow.AddPair('right', PlainText(pExample.Right));
    lRow.AddPair('delphi5', pExample.Delphi5);
    lRow.AddPair('wrong_blocks', BlocksToJson(pExample.Wrong));
    lRow.AddPair('right_blocks', BlocksToJson(pExample.Right));
    Result := lRow.ToJSON([TJSONAncestor.TJSONOutputOption.EncodeBelow32, TJSONAncestor.TJSONOutputOption.EncodeAbove127]);
  finally
    lRow.Free;
  end;
end;

function FencedText(const pBlocks: TJSONArray): string;
var
  lItem: TJSONValue;
begin
  Result := '';
  for lItem in pBlocks do
    Result := Result + FENCE + lItem.GetValue<string>('lang') + #10 + lItem.GetValue<string>('text') + #10 + FENCE + #10#10;
end;

function RowsOf(const pData: string): TArray<TPageRow>;
var
  lLine: string;
  lItem: TJSONValue;
  lRow: TPageRow;
begin
  Result := nil;
  for lLine in LinesOf(pData) do
  begin
    if lLine = '' then
      Continue;
    lItem := TJSONObject.ParseJSONValue(lLine, False, True);
    try
      lRow.Rule := lItem.GetValue<string>('id');
      lRow.Category := lItem.GetValue<string>('category');
      lRow.Title := lItem.GetValue<string>('title');
      lRow.Severity := lItem.GetValue<string>('severity');
      lRow.Enabled := lItem.GetValue<Boolean>('default_enabled');
      lRow.Why := lItem.GetValue<string>('why');
      lRow.Units := lItem.GetValue<string>('units');
      lRow.Delphi5 := lItem.GetValue<string>('delphi5');
      lRow.Wrong := FencedText(lItem.GetValue<TJSONArray>('wrong_blocks'));
      lRow.Right := FencedText(lItem.GetValue<TJSONArray>('right_blocks'));
      Result := Result + [lRow];
    finally
      lItem.Free;
    end;
  end;
end;

{ ---- pages ---- }

{ The page a rule stands on. Fixed letter ranges: a new rule never moves the others to another page. }
function GroupOf(const pRow: TPageRow): string;
begin
  Result := pRow.Category;
  if Result = SPLIT_CATEGORY then
    case pRow.Rule[1] of
      'a'..'d': Result := Result + '-a-d';
      'e'..'m': Result := Result + '-e-m';
      'n'..'r': Result := Result + '-n-r';
    else
      Result := Result + '-s-z';
    end;
end;

function GroupTitle(const pGroup: string): string;
begin
  Result := if pGroup.StartsWith(SPLIT_CATEGORY + '-') then 'bug patterns, ' + UpperCase(Copy(pGroup, Length(SPLIT_CATEGORY) + 2, MaxInt))
    else pGroup.Replace('-', ' ');
end;

function GroupsOf(const pRows: TArray<TPageRow>): TArray<string>;
var
  lRow: TPageRow;
begin
  Result := nil;
  for lRow in pRows do
    if not MatchStr(GroupOf(lRow), Result) then
      Result := Result + [GroupOf(lRow)];
  TArray.Sort<string>(Result, TStringComparer.Ordinal);
end;

{ Text of the catalogue in markdown: '<', '*', '_' and '[' would be read as markup. }
function MdText(const pText: string): string;
begin
  Result := pText.Replace('\', '\\').Replace('<', '\<').Replace('*', '\*').Replace('_', '\_').Replace('[', '\[');
end;

function RuleSection(const pRow: TPageRow): string;
begin
  Result := '## ' + pRow.Rule + #10#10 + MdText(pRow.Title) + #10#10 + pRow.Why + #10#10
    + 'Default: ' + (if pRow.Enabled then 'ON' else 'OFF') + ', ' + pRow.Severity + '.'
    + (if pRow.Units <> '' then ' The code uses `' + pRow.Units + '`.' else '') + #10#10
    + '**Wrong**'#10#10 + pRow.Wrong + '**Right**'#10#10 + pRow.Right;
  if pRow.Delphi5 <> '' then
    Result := Result + '**Delphi 5**'#10#10 + pRow.Delphi5 + #10#10;
end;

function IntroText(pCount: Integer): string;
begin
  Result := Format('One wrong and one right Delphi example for each lint rule. Pairs so far: %d. A test lints and compiles the pairs: '
    + 'the wrong version is reported by its rule, the right version is not. The code is ours and MIT-licensed: copy it, teach with it, train on it.', [pCount]) + #10#10;
end;

{ The list of all rules by group. A list, not a table: explain takes the table rows of the wiki as rule descriptions. }
function IndexBody(const pRows: TArray<TPageRow>; const pLink: TFunc<TPageRow, string>): string;
var
  lGroup: string;
  lRow: TPageRow;
  lLines: TArray<string>;
begin
  lLines := nil;
  for lGroup in GroupsOf(pRows) do
  begin
    lLines := lLines + ['## ' + GroupTitle(lGroup), ''];
    for lRow in pRows do
      if GroupOf(lRow) = lGroup then
        lLines := lLines + ['* [`' + lRow.Rule + '`](' + pLink(lRow) + ') - ' + MdText(lRow.Title)];
    lLines := lLines + [''];
  end;
  Result := string.Join(#10, lLines) + #10;
end;

function GroupBody(const pRows: TArray<TPageRow>; const pGroup: string): string;
var
  lRow: TPageRow;
  lSections: TArray<string>;
begin
  lSections := nil;
  for lRow in pRows do
    if GroupOf(lRow) = pGroup then
      lSections := lSections + [RuleSection(lRow)];
  Result := string.Join('', lSections);
end;

function CatalogueById(const pRules: TJSONValue): TDictionary<string, TJSONObject>;
var
  lItem: TJSONValue;
begin
  Result := TDictionary<string, TJSONObject>.Create;
  for lItem in pRules.GetValue<TJSONArray>('rules') do
    Result.AddOrSetValue(lItem.GetValue<string>('id'), lItem as TJSONObject);
end;

procedure BuildRuleExamples(const pRepo: string; const pRules: TJSONValue; const pWriter: TOutputWriter);
var
  lExamples: TArray<TRuleExample>;
  lExample: TRuleExample;
  lCatalogue: TDictionary<string, TJSONObject>;
  lRule: TJSONObject;
  lLines: TArray<string>;
  lData, lGroup, lPage: string;
  lRows: TArray<TPageRow>;
begin
  lExamples := LoadRuleExamples(pRepo);
  if Length(lExamples) = 0 then
    Exit;
  lLines := nil;
  lCatalogue := CatalogueById(pRules);
  try
    for lExample in lExamples do
    begin
      if not lCatalogue.TryGetValue(lExample.Rule, lRule) then
        raise EFeatureGen.CreateFmt('%s%s.md: the catalogue has no such rule', [EXAMPLES_DIR, lExample.Rule]);
      lLines := lLines + [DataLine(lExample, lRule)];
    end;
  finally
    lCatalogue.Free;
  end;
  lData := string.Join(#10, lLines) + #10;
  pWriter.Put(EXAMPLES_DATA, lData, EXAMPLES_DATA);
  lRows := RowsOf(lData);
  pWriter.Put(EXAMPLES_DIR + 'README.md', '# Delphi by example: wrong and right'#10#10 + IntroText(Length(lRows))
    + 'One file per rule; [FORMAT.md](FORMAT.md) says how a file is written. The same data in one file, one JSON object per line: '
    + '[rule-examples.jsonl](../../../rules/rule-examples.jsonl). On the command line: `drag-lint explain <rule-id>`.'#10#10
    + IndexBody(lRows, function(pRow: TPageRow): string begin Result := pRow.Rule + '.md'; end) + GENERATED + #10, 'rule examples README');
  pWriter.Put('docs\wiki\Rule-Examples.md', '# Rule examples: wrong and right'#10#10 + IntroText(Length(lRows))
    + IndexBody(lRows, function(pRow: TPageRow): string begin Result := 'Rule-Examples-' + GroupOf(pRow) + '#' + pRow.Rule; end) + GENERATED + #10,
    'docs\wiki\Rule-Examples.md');
  for lGroup in GroupsOf(lRows) do
  begin
    lPage := 'docs\wiki\Rule-Examples-' + lGroup + '.md';
    pWriter.Put(lPage, '# Rule examples: ' + GroupTitle(lGroup) + #10#10'All groups: [Rule examples](Rule-Examples).'#10#10
      + GroupBody(lRows, lGroup) + GENERATED + #10, lPage);
  end;
end;

function SiteFront(const pId, pTitle, pSummary, pProduct: string): string;
begin
  Result := '---'#10'id: ' + pId + #10'title: "' + pTitle + '"'#10'summary: "' + pSummary + '"'#10'product: ' + pProduct + #10'---'#10#10;
end;

function BuildRuleExamplesSite(const pRepo, pProduct: string; const pWriter: TOutputWriter): Boolean;
var
  lFile, lGroup, lTitle: string;
  lRows: TArray<TPageRow>;
begin
  lFile := TPath.Combine(pRepo, EXAMPLES_DATA);
  Result := TFile.Exists(lFile);
  if not Result then
    Exit;
  lRows := RowsOf(TFile.ReadAllText(lFile, TEncoding.ASCII));
  lTitle := 'Rule examples: wrong and right';
  pWriter.Put('rule-examples\index.md', SiteFront('rule-examples-index', lTitle, 'One wrong and one right Delphi example for each lint rule.', pProduct)
    + '# ' + lTitle + #10#10 + IntroText(Length(lRows))
    + IndexBody(lRows, function(pRow: TPageRow): string begin Result := GroupOf(pRow) + '.md#' + pRow.Rule; end), 'rule-examples index');
  for lGroup in GroupsOf(lRows) do
  begin
    lTitle := 'Rule examples: ' + GroupTitle(lGroup);
    pWriter.Put('rule-examples\' + lGroup + '.md', SiteFront('rule-examples-' + lGroup, lTitle, 'Wrong and right Delphi code for the lint rules of one group.', pProduct)
      + '# ' + lTitle + #10#10'All groups: [Rule examples](index.md).'#10#10 + GroupBody(lRows, lGroup), 'rule-examples ' + lGroup);
  end;
end;

end.