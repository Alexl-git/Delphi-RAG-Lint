unit DLT.V270idefix27.WikiExamples;

/// <summary>The commands a wiki page shows for the chart questions are commands the engine takes (IDEFIX27, 2.7).</summary>
/// <remarks>Until 2.6 twenty-one ask-*.md pages showed `drag-lint ask --question X --at file:line:col`; the verb never had an --at.
/// Every `drag-lint ask` line in a code block of docs\wiki goes through the verb's own argument parser, in-process; the other
/// verbs shown on ask*.md pages go to the engine with files that do not exist, so that only its argument check can say
/// anything. No question is answered and no index is read. Category v270idefix27.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Example lines of the wiki against the argument check.</summary>
  [TestFixture]
  [Category('v270idefix27')]
  TDLV270Idefix27WikiExamplesTest = class
  public
    /// <summary>Every `drag-lint` line of every ask*.md page, and every `drag-lint ask` line of the other pages, is accepted.</summary>
    [Test] procedure EveryAskExampleIsAccepted;
    /// <summary>The check itself: an unknown flag or question, a missing target and a verb it does not run are found; the notation of
    /// a usage line (brackets, alternatives, placeholders, comments, redirection) is not taken for an argument.</summary>
    /// <param name="pLine">The example line.</param>
    /// <param name="pNamed">What the fault must name; '' = the line has none.</param>
    [Test]
    [TestCase('no such flag of ask', 'drag-lint ask --question who-calls --at <file.pas>:<line>:<col> --db <p.sqlite>;--at', ';')]
    [TestCase('no such question', 'drag-lint ask who-cares --target A.B --db <p.sqlite>;who-cares', ';')]
    [TestCase('no target', 'drag-lint ask who-calls --db <p.sqlite>;--target', ';')]
    [TestCase('no such flag elsewhere', 'drag-lint lint-all --db <p.sqlite> --no-such-flag;--no-such-flag', ';')]
    [TestCase('a verb this check does not run', 'drag-lint index --project <P.dproj>;index', ';')]
    [TestCase('usage notation', 'drag-lint ask <question> --target <A | A.B> [--project <P> | --in <U>] [--cap N]  (note);', ';')]
    [TestCase('redirection', 'drag-lint lint-all --db <p.sqlite> --json > now.json;', ';')]
    procedure TheCheckSeesAFault(const pLine, pNamed: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths,
  DLT.Process,
  DRagLint.Charts.AskVerb;

const
  VERB_ASK = 'ask';
  FENCE = '```';
  COMMAND_RX = '^\s*drag-lint(\.exe)?\s+';
  MIN_EXAMPLES = 60;  { control: the pages were read; 85 lines on 2026-12-25 }

{ The arguments of one example line, without the notation around them. }
function ArgumentsOf(const pLine: string): TArray<string>;
begin
  var S: string:= TRegEx.Replace(pLine, COMMAND_RX, '');
  S:= TRegEx.Replace(S, '\s{2,}\(.*\)\s*$', '');
  S:= TRegEx.Replace(S, '\s+>\s+\S+\s*$', '');
  Result:= nil;
  { one <placeholder> or "quoted text" is one argument, blanks included }
  for var M: TMatch in TRegEx.Matches(S, '(?:<[^>]*>|"[^"]*"|[^\s\[\]])+') do
    if M.Value = 'N' then Result:= Result + ['1']
    else if M.Value <> '|' then Result:= Result + [M.Value];
end;

{ What the engine has against one example line; '' = nothing. }
function FaultOf(const pLine: string): string;
const
  { they read an index and stop at a missing file; a verb is added here only when it is as harmless }
  RUN_VERBS: array[0..1] of string = ('lint-all', 'import-coverage');
var
  Parsed: TAskVerbArgs;
  Id    : string;
begin
  Result:= '';
  var Args: TArray<string>:= ArgumentsOf(pLine);
  if Length(Args) = 0 then Exit('no arguments');
  if Args[0] = VERB_ASK then
  begin
    if not ParseAskArgs(Copy(Args, 1), Parsed, Result) then Exit;
    if Trim(Parsed.Target) = '' then Exit('no --target');
    if not Parsed.Question.StartsWith('<') and not NormaliseAskQuestion(Parsed.Question, Id) then
      Result:= 'unknown question: ' + Parsed.Question;
    Exit;
  end;
  if not MatchStr(Args[0], RUN_VERBS) then
    Exit('this test does not run the verb ' + Args[0] + '; see RUN_VERBS');
  var Dir: string:= TPath.Combine(TPath.GetTempPath, 'idefix27-wiki-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(Dir);
  try
    { a placeholder becomes a file name that is not there: <p.sqlite> -> p.sqlite }
    for var K: Integer:= 1 to High(Args) do Args[K]:= TRegEx.Replace(Args[K], '[^\w.:\\/-]', '');
    var Res: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, Args, Dir);
    var M: TMatch:= TRegEx.Match(Res.StdErr, '"?error"?[:\[]\s*"?unknown-(?:flag|verb).*');
    if M.Success then Result:= M.Value;
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

{ The commands in the code blocks of one page. A line that ends in ^ or a back-tick goes on in the next one, as does a command
  whose next line is an indented '['. }
function CommandsOf(const pFile: string): TArray<string>;
const
  GOES_ON_RX = '\s[\^`]\s*$';
var
  InCode: Boolean;
begin
  Result:= nil;
  InCode:= False;
  for var Line: string in TFile.ReadAllLines(pFile, TEncoding.UTF8) do
    if Line.TrimLeft.StartsWith(FENCE) then InCode:= not InCode
    else if InCode and TRegEx.IsMatch(Line, COMMAND_RX) then Result:= Result + [Line]
    else if InCode and (Result <> nil) and (TRegEx.IsMatch(Line, '^\s+\[') or TRegEx.IsMatch(Result[High(Result)], GOES_ON_RX)) then
      Result[High(Result)]:= TRegEx.Replace(Result[High(Result)], GOES_ON_RX, '') + ' ' + Line.Trim;
end;

procedure TDLV270Idefix27WikiExamplesTest.EveryAskExampleIsAccepted;
begin
  var Count: Integer:= 0;
  var Faults: TList<string>:= TList<string>.Create;
  try
    for var Page: string in TDirectory.GetFiles(TPath.Combine(TDLPaths.RepoRoot, 'docs\wiki'), '*.md') do
      for var Command: string in CommandsOf(Page) do
      begin
        var Args: TArray<string>:= ArgumentsOf(Command);
        if not StartsText(VERB_ASK, ExtractFileName(Page)) and ((Args = nil) or (Args[0] <> VERB_ASK)) then Continue;
        Inc(Count);
        var Fault: string:= FaultOf(Command);
        if Fault <> '' then Faults.Add(ExtractFileName(Page) + ': ' + Command.Trim + ' -> ' + Fault);
      end;
    Assert.AreEqual('', string.Join(sLineBreak, Faults.ToArray));
    Assert.IsTrue(Count >= MIN_EXAMPLES, Format('only %d examples found', [Count]));
  finally
    Faults.Free;
  end;
end;

procedure TDLV270Idefix27WikiExamplesTest.TheCheckSeesAFault(const pLine, pNamed: string);
begin
  var Fault: string:= FaultOf(pLine);
  if pNamed = '' then Assert.AreEqual('', Fault)
  else Assert.Contains(Fault, pNamed);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270Idefix27WikiExamplesTest);

end.