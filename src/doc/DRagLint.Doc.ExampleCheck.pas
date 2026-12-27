unit DRagLint.Doc.ExampleCheck;

{ Examples in doc comments that are compiled. A code block with checked="true" is a promise that a caller can write exactly
  this. Each such block of a unit becomes a small unit of its own that uses the documented unit, and one compile takes all
  examples of the documented unit. The compiler stops at the first small unit that fails; that example is taken out and the
  rest is compiled again. This unit writes the small units and reads the messages; the caller brings the compiler.

  An error in any other file is not the fault of an example: the examples are then reported as not checked. }

interface

uses
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces;

const
  /// <summary>Rule id: an example marked as checked does not compile.</summary>
  RULE_DOC_EXAMPLE = 'doc-example-does-not-compile';

type
  /// <summary>Compiles one unit with the settings of the project.</summary>
  /// <param name="pUnitPath">The unit, full path.</param>
  /// <param name="pFolder">The folder of the units it uses that are not part of the project.</param>
  /// <returns>All messages in the order of the compiler; a failed compile has at least one with the severity Error or Fatal.</returns>
  TExampleCompile = reference to function(const pUnitPath, pFolder: string): TArray<TCompilerFinding>;

  /// <summary>One code block marked checked="true".</summary>
  TDocExample = record
    /// <summary>The declaration the comment belongs to.</summary>
    SymbolName: string;
    /// <summary>The line of the file that holds Code[0].</summary>
    Line: Integer;
    /// <summary>The code, one element for each line of the comment, without the slashes and with the entities resolved.</summary>
    Code: TArray<string>;
  end;

  /// <summary>What a check found.</summary>
  TExampleReport = record
    /// <summary>The number of examples the compiler has judged.</summary>
    Checked: Integer;
    /// <summary>One finding for each example that does not compile, on the line of the comment.</summary>
    Findings: TArray<TLintFinding>;
    /// <summary>One line for each unit or example that could not be judged: what and why.</summary>
    NotChecked: TArray<string>;
  end;

/// <summary>The checked examples in the doc comments of some declarations of one file.</summary>
/// <param name="pStore">The index the declarations are from.</param>
/// <param name="pSymbols">The declarations.</param>
/// <param name="pSource">The lines of the file as it is now.</param>
/// <param name="pChanged">True when a comment with an example is no longer where the index has it; the result is nil then.</param>
/// <returns>The examples in the order of the file, each once.</returns>
function CheckedExamples(const pStore: ISymbolStore; const pSymbols: TArray<TSymbol>; const pSource: TArray<string>; out pChanged: Boolean): TArray<TDocExample>;

/// <summary>Compiles the checked examples of one unit and adds the outcome to a report.</summary>
/// <param name="pFile">The documented unit.</param>
/// <param name="pExamples">Its examples.</param>
/// <param name="pFolder">An existing folder for the small units; the caller deletes it.</param>
/// <param name="pCompile">The compiler.</param>
/// <param name="pReport">Gains the findings, the count and what could not be judged.</param>
/// <remarks>A block can hold statements, a routine body with its var section, or declarations. When the likely reading does not
/// compile the other one is tried, and the example is reported only when none compiles, with the message of the likely one.
/// Nothing is executed. Not thread-safe: the names of the small units are counted for the process.</remarks>
procedure CheckExamplesOfUnit(const pFile: string; const pExamples: TArray<TDocExample>; const pFolder: string; const pCompile: TExampleCompile;
  var pReport: TExampleReport);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Classes,
  System.Math,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.Lint.ProjectChecks.Parse;

const
  LEVEL = 'warning';
  UNIT_PREFIX = 'DLExample';
  { the lines before the code: unit, interface, implementation, uses, the opening }
  USES_LINE = 4;
  HEAD_LINES = 5;
  RE_CODE = '<code\b([^>]*)>(.*?)(?:</code>|\z)';
  RE_CHECKED = '\bchecked\s*=\s*(["''])(.*?)\1';
  RE_USES = '^\s*uses\b([^;]*);';
  RE_FIRST_WORD = '^\s*(\w*)'; { finds the empty word too: a group of a failed match cannot be read }
  { a var section and then the body; an inline variable has its := before the first begin }
  RE_SECTION_BODY = '^(?:(?!:=).)*;\s*begin\b';
  RE_LAST_END = '\bend\s*\.\s*$';
  CDATA_OPEN = '<![CDATA[';
  CDATA_CLOSE = ']]>';
  NAMES_NO_UNIT = 'F2613';

type
  TReading = (rdStatements, rdRoutine, rdDeclarations);

  { one example on its way through the compiler }
  TCandidate = record
    Example: TDocExample;
    Readings: TArray<TReading>;
    Tried: Integer;
    UnitName: string;
    { the line of the uses clause in the code, for a unit that does not exist }
    UsesIndex: Integer;
    { of the likely reading }
    ErrorLine: Integer;
    ErrorText: string;
  end;

var
  { a name is never used twice: the compiler would take the compiled unit of an earlier example with the same time stamp }
  GUnitCount: Integer;

function IsOff(const pValue: string): Boolean;
begin
  Result:= MatchText(pValue.Trim, ['false', 'no', '0']);
end;

{ the entities of XML; inside CDATA nothing is replaced }
function PlainCode(const pText: string): string;
begin
  if pText.Contains(CDATA_OPEN) then
    Exit(pText.Replace(CDATA_OPEN, '').Replace(CDATA_CLOSE, ''));
  Result:= pText.Replace('&lt;', '<').Replace('&gt;', '>').Replace('&quot;', '"').Replace('&apos;', '''').Replace('&#39;', '''').Replace('&amp;', '&');
end;

{ the examples of one comment; pText holds its lines without the slashes }
function ExamplesOfText(const pText, pSymbol: string; pStartLine: Integer): TArray<TDocExample>;
begin
  Result:= [];
  var Checked:= TRegEx.Create(RE_CHECKED, [roIgnoreCase]);
  for var M in TRegEx.Matches(pText, RE_CODE, [roIgnoreCase, roSingleLine]) do
  begin
    var Mark:= Checked.Match(M.Groups[1].Value);
    if not Mark.Success or IsOff(Mark.Groups[2].Value) then
      Continue;
    var Example: TDocExample;
    Example.SymbolName:= pSymbol;
    Example.Line:= pStartLine + pText.Substring(0, M.Groups[2].Index - 1).CountChar(#10);
    Example.Code:= PlainCode(M.Groups[2].Value).TrimRight.Split([#10]);
    Result:= Result + [Example];
  end;
end;

function CheckedExamples(const pStore: ISymbolStore; const pSymbols: TArray<TSymbol>; const pSource: TArray<string>; out pChanged: Boolean): TArray<TDocExample>;
begin
  Result:= [];
  pChanged:= False;
  { `A, B: Integer` have one comment }
  var Seen:= TDictionary<Integer, Boolean>.Create;
  try
    for var Symbol in pSymbols do
    begin
      if Symbol.Kind in [skParam, skLocalVar] then
        Continue;
      var Doc:= pStore.GetSymbolDoc(Symbol.Id);
      if not ContainsText(Doc.RawBlock, 'checked') or not Seen.TryAdd(Doc.StartLine, True) then
        Continue;
      var Raw:= Doc.RawBlock.Replace(#13, '').Split([#10]);
      var Lines:= Copy(Raw);
      for var I:= 0 to High(Lines) do
        if Raw[I].StartsWith(' ') then
          Lines[I]:= Raw[I].Substring(1);
      var Found:= ExamplesOfText(string.Join(#10, Lines), Symbol.Name, Doc.StartLine);
      if Length(Found) = 0 then
        Continue;
      for var I:= 0 to High(Raw) do
        if not InRange(Doc.StartLine + I, 1, Length(pSource)) or not pSource[Doc.StartLine + I - 1].TrimRight.EndsWith(Raw[I].Trim) then
        begin
          pChanged:= True;
          Exit(nil);
        end;
      Result:= Result + Found;
    end;
  finally
    Seen.Free;
  end;
  TArray.Sort<TDocExample>(Result, TComparer<TDocExample>.Construct(
    function(const pLeft, pRight: TDocExample): Integer
    begin
      Result:= pLeft.Line - pRight.Line;
    end));
end;

{ the ways the code can be meant, the likely one first; pCode is free of comments }
function ReadingsOf(const pCode: string): TArray<TReading>;
begin
  var First:= TRegEx.Match(pCode, RE_FIRST_WORD).Groups[1].Value;
  if MatchText(First, ['type', 'procedure', 'function', 'constructor', 'destructor', 'operator', 'class', 'resourcestring', 'threadvar']) then
    Exit(TArray<TReading>.Create(rdDeclarations, rdRoutine));
  if SameText(First, 'begin') then
    Exit(TArray<TReading>.Create(rdRoutine));
  if not MatchText(First, ['var', 'const', 'label']) then
    Exit(TArray<TReading>.Create(rdStatements));
  if TRegEx.IsMatch(pCode, RE_SECTION_BODY, [roIgnoreCase, roSingleLine]) then
    Exit(TArray<TReading>.Create(rdRoutine, rdStatements));
  Result:= TArray<TReading>.Create(rdStatements, rdDeclarations);
end;

{ the names of the uses clause of the example and the documented unit after them, where a caller would write it }
function UsesOf(const pClause, pUnit: string): string;
begin
  Result:= TRegEx.Replace(pClause, '\s+', ' ').Trim;
  for var Name in Result.Split([',']) do
    if SameText(Name.Trim, pUnit) then
      Exit;
  Result:= Result + (if Result = '' then '' else ', ') + pUnit;
end;

{ Writes the example as the unit pItem.UnitName; line HEAD_LINES + 1 of it is the first line of the code. }
procedure WriteExample(var pItem: TCandidate; const pUnit, pFolder: string);
const
  OPENING: array[TReading] of string = ('procedure ' + UNIT_PREFIX + '; begin', 'procedure ' + UNIT_PREFIX + ';', '');
  CLOSING: array[TReading] of string = (';end;', '', '');
begin
  Inc(GUnitCount);
  pItem.UnitName:= UNIT_PREFIX + GUnitCount.ToString;
  var Code:= string.Join(#10, pItem.Example.Code);
  { the same length as Code, so a place in one is a place in the other }
  var Bare:= StripPasCommentsKeepLayout(Code);
  var Clause:= TRegEx.Match(Bare, RE_USES, [roIgnoreCase]);
  var UsesText:= '';
  if Clause.Success then
  begin
    UsesText:= Clause.Groups[1].Value;
    Code:= TRegEx.Replace(Code.Substring(0, Clause.Length), '[^\n]', ' ') + Code.Substring(Clause.Length);
    pItem.UsesIndex:= Bare.Substring(0, Clause.Length - Clause.Value.TrimLeft.Length).CountChar(#10);
    Bare:= StripPasCommentsKeepLayout(Code);
  end;
  if pItem.Tried = 0 then
    pItem.Readings:= ReadingsOf(Bare);
  var Reading:= pItem.Readings[pItem.Tried];
  var LastEnd:= TRegEx.Match(Bare, RE_LAST_END, [roIgnoreCase]);
  if LastEnd.Success then
    Code:= Code.Substring(0, Bare.TrimRight.Length - 1) + ';' + Code.Substring(Bare.TrimRight.Length)
  else if (Reading <> rdStatements) and not Bare.TrimRight.EndsWith(';') then
    Code:= Code + #10';';
  var Text:= string.Join(#10, ['unit ' + pItem.UnitName + ';', 'interface', 'implementation', 'uses ' + UsesOf(UsesText, pUnit) + ';', OPENING[Reading],
    Code, CLOSING[Reading], 'end.', '']);
  TFile.WriteAllText(TPath.Combine(pFolder, pItem.UnitName + '.pas'), Text.Replace(#10, #13#10), TEncoding.UTF8);
end;

{ the unit that uses all examples; its name }
function WriteAll(const pItems: TList<TCandidate>; const pFolder: string): string;
begin
  Inc(GUnitCount);
  Result:= UNIT_PREFIX + GUnitCount.ToString;
  var Names: TArray<string>:= [];
  for var Item in pItems do
    Names:= Names + [Item.UnitName];
  TFile.WriteAllText(TPath.Combine(pFolder, Result + '.pas'), string.Join(#13#10, ['unit ' + Result + ';', 'interface', 'uses ' + string.Join(', ', Names) + ';', 'implementation', 'end.', '']));
end;

function FirstError(const pMessages: TArray<TCompilerFinding>; out pError: TCompilerFinding): Boolean;
begin
  for var M in pMessages do
    if MatchText(M.Severity, ['Error', 'Fatal']) then
    begin
      pError:= M;
      Exit(True);
    end;
  pError:= Default(TCompilerFinding);
  Result:= False;
end;

{ the index of the example whose unit the message is about; -1 when it is about another file, or about the documented unit not being found }
function BlamedItem(const pItems: TList<TCandidate>; const pError: TCompilerFinding; const pUnit: string): Integer;
begin
  Result:= -1;
  if SameText(pError.Code, NAMES_NO_UNIT) and ContainsText(pError.Message, '''' + pUnit + '''') then
    Exit;
  for var I:= 0 to pItems.Count - 1 do
    if SameText(TPath.GetFileNameWithoutExtension(pError.RawPath), pItems[I].UnitName) then
      Exit(I);
end;

{ the line of the documented file for a line of the small unit; an error behind the code belongs to its last line }
function CommentLine(const pItem: TCandidate; pUnitLine: Integer): Integer;
begin
  var Index:= if pUnitLine = USES_LINE then pItem.UsesIndex else EnsureRange(pUnitLine - HEAD_LINES - 1, 0, High(pItem.Example.Code));
  Result:= pItem.Example.Line + Index;
end;

function MakeFinding(const pFile: string; const pItem: TCandidate): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId:= RULE_DOC_EXAMPLE;
  Result.Severity:= LEVEL;
  Result.FilePath:= pFile;
  Result.SymbolName:= pItem.Example.SymbolName;
  Result.StartLine:= pItem.ErrorLine;
  Result.EndLine:= pItem.ErrorLine;
  Result.StartCol:= 1;
  Result.EndCol:= 1;
  Result.Message:= Format('The checked example of ''%s'' does not compile: %s', [pItem.Example.SymbolName, pItem.ErrorText]);
end;

{ an example that is a file of its own cannot stand inside a unit }
function IsWholeFile(const pExample: TDocExample): Boolean;
begin
  var First:= TRegEx.Match(StripPasCommentsKeepLayout(string.Join(#10, pExample.Code)), RE_FIRST_WORD).Groups[1].Value;
  Result:= MatchText(First, ['program', 'unit', 'library', 'package']);
end;

procedure CheckExamplesOfUnit(const pFile: string; const pExamples: TArray<TDocExample>; const pFolder: string; const pCompile: TExampleCompile;
  var pReport: TExampleReport);
begin
  if Length(pExamples) = 0 then
    Exit;
  var FileName:= ExtractFileName(pFile);
  if not SameText(ExtractFileExt(pFile), '.pas') then
  begin
    pReport.NotChecked:= pReport.NotChecked + [Format('%s: %d example(s) not checked: no unit can use this file', [FileName, Length(pExamples)])];
    Exit;
  end;
  var UnitName:= ChangeFileExt(FileName, '');
  var Items:= TList<TCandidate>.Create;
  try
    for var Example in pExamples do
    begin
      if IsWholeFile(Example) then
      begin
        pReport.NotChecked:= pReport.NotChecked + [Format('%s(%d): example of ''%s'' not checked: it is a whole program or unit', [FileName, Example.Line, Example.SymbolName])];
        Continue;
      end;
      var Item:= Default(TCandidate);
      Item.Example:= Example;
      WriteExample(Item, UnitName, pFolder);
      Items.Add(Item);
    end;
    while Items.Count > 0 do
    begin
      var Error: TCompilerFinding;
      if not FirstError(pCompile(TPath.Combine(pFolder, WriteAll(Items, pFolder) + '.pas'), pFolder), Error) then
      begin
        Inc(pReport.Checked, Items.Count);
        Break;
      end;
      var At:= BlamedItem(Items, Error, UnitName);
      if At < 0 then
      begin
        pReport.NotChecked:= pReport.NotChecked + [Format('%s: %d example(s) not checked, the error is not in an example: %s%s %s', [FileName, Items.Count,
          (if Error.RawPath = '' then '' else Format('%s(%d): ', [ExtractFileName(Error.RawPath), Error.LineNo])), Error.Code, Error.Message])];
        Break;
      end;
      var Item:= Items[At];
      if Item.Tried = 0 then
      begin
        Item.ErrorLine:= CommentLine(Item, Error.LineNo);
        Item.ErrorText:= Trim(Error.Code + ' ' + Error.Message);
      end;
      Inc(Item.Tried);
      if Item.Tried < Length(Item.Readings) then
      begin
        WriteExample(Item, UnitName, pFolder);
        Items[At]:= Item;
        Continue;
      end;
      Inc(pReport.Checked);
      pReport.Findings:= pReport.Findings + [MakeFinding(pFile, Item)];
      Items.Delete(At);
    end;
  finally
    Items.Free;
  end;
end;

end.