unit DLT.V280palgap28.CodeLists;

/// <summary>The verb code-list on the project tests\lint-project\codelists.</summary>
/// <remarks>The marks in the sources of the project say which names a list must hold and which it must leave out. Category v280palgap28.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>Text, JSON and page of the code lists.</summary>
  [TestFixture]
  [Category('v280palgap28')]
  TDLTV280CodeListTest = class
  strict private
    var
      FWork: string;
      FDoc : TJSONValue;
    function Args(const pMore: TArray<string>): TArray<string>;
    function RowsOf(const pList: string): TArray<TJSONValue>;
    function NamesOf(const pList: string): TArray<string>;
    class function MarksOf(const pMark, pList: string): TArray<string>;
    function ValueOf(const pList, pName, pColumn: string): string;
  public
    /// <summary>Copies and indexes the project once and reads all lists as JSON.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>Each marked name is in its list, no name marked NOT is; own-unit, var-params, duplicate-names, recursive, marked and
    /// conditionals hold nothing else.</summary>
    [Test]
    procedure NamesOfTheMarks;
    /// <summary>A parameter that is written before it is read could be out; one that is never written could be const.</summary>
    [Test]
    procedure OutOrConst;
    /// <summary>A conditional symbol is defined in the code, never tested, defined nowhere, or set in the project file.</summary>
    [Test]
    procedure StateOfConditionals;
    /// <summary>Help numbers of the form with the count of equal ones, the keyword, and the statement that sets one.</summary>
    [Test]
    procedure HelpOfFormAndCode;
    /// <summary>The page holds the lists, a filter and links; the text names each list with its count.</summary>
    [Test]
    procedure PageAndText;
    /// <summary>The DL Console offers the page in its Charts tab, and knows the page of a typed command.</summary>
    [Test]
    procedure PageInTheConsole;
    /// <summary>A row says when out would clear the value of the caller before the call, and when the type is not known.</summary>
    [Test]
    procedure OutClearsManagedTypes;
    /// <summary>--unit leaves the other units out.</summary>
    [Test]
    procedure OneUnit;
    /// <summary>A missing list, an unknown list, unit or flag, two formats and a missing index are refused with their exit code.</summary>
    [Test]
    procedure WrongCommandLines;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Engine,
  DLT.GuiDriver,
  DLT.Paths,
  DLT.T4e.BuiltExes,
  DLT.WorkDir,
  DRagLint.Console.Results;

const
  AREA         = 'v280codelist';
  FIXTURE      = 'tests\lint-project\codelists';
  VERB         = 'code-list';
  MARK_START   = '// ';
  MARK_PART    = ';;';
  WHOLE_LISTS: array[0..5] of string = ('own-unit', 'var-params', 'duplicate-names', 'recursive', 'marked', 'conditionals');
  OTHER_LISTS: array[0..2] of string = ('used-outside', 'called-once', 'literals');
  EXIT_USAGE   = 2;
  EXIT_FLAG    = 3;

function Sorted(const pNames: TArray<string>): string;
begin
  var Names: TArray<string>:= Copy(pNames);
  TArray.Sort<string>(Names);
  Result:= string.Join(', ', Names);
end;

procedure TDLTV280CodeListTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  var Project: string:= TPath.Combine(FWork, 'src\CodeLists.dproj');
  TDLEngine.Run(['index', '--project', Project, '--db', TPath.Combine(FWork, 'm.sqlite')], FWork);
  FDoc:= TJSONObject.ParseJSONValue(TDLEngine.Run(Args([VERB, 'all', '--json']), FWork).StdOut);
end;

procedure TDLTV280CodeListTest.TearDownFixture;
begin
  FDoc.Free;
  TDLWorkDir.Drop(FWork);
end;

function TDLTV280CodeListTest.Args(const pMore: TArray<string>): TArray<string>;
begin
  Result:= pMore + ['--db', TPath.Combine(FWork, 'm.sqlite'), '--project', TPath.Combine(FWork, 'src\CodeLists.dproj')];
end;

function TDLTV280CodeListTest.RowsOf(const pList: string): TArray<TJSONValue>;
begin
  Assert.IsNotNull(FDoc, 'the answer is JSON');
  Result:= nil;
  for var List: TJSONValue in FDoc.GetValue<TJSONArray>('lists') do
    if List.GetValue<string>('list') = pList then
      for var Row: TJSONValue in List.GetValue<TJSONArray>('rows') do Result:= Result + [Row];
  Assert.IsTrue(Result <> nil, pList + ' has rows');
end;

{ without the unit in front }
function TDLTV280CodeListTest.NamesOf(const pList: string): TArray<string>;
begin
  Result:= nil;
  for var Row: TJSONValue in RowsOf(pList) do
  begin
    var Name: string:= Row.GetValue<string>('name');
    var Before: string:= Row.GetValue<string>('unit') + '.';
    Result:= Result + [if StartsText(Before, Name) then Name.Substring(Before.Length) else Name];
  end;
end;

class function TDLTV280CodeListTest.MarksOf(const pMark, pList: string): TArray<string>;
begin
  Result:= nil;
  var Before: string:= pMark + ' ' + pList + ' ';
  for var Source: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE), '*.pas') do
    for var Line: string in TFile.ReadAllLines(Source) do
      if Line.Contains(MARK_START) then
        for var Mark: string in Line.Substring(Line.LastIndexOf(MARK_START) + MARK_START.Length).Split([MARK_PART]) do
          if Mark.Trim.StartsWith(Before) then Result:= Result + [Mark.Trim.Substring(Before.Length)];
end;

function TDLTV280CodeListTest.ValueOf(const pList, pName, pColumn: string): string;
begin
  for var Row: TJSONValue in RowsOf(pList) do
    if EndsText(pName, Row.GetValue<string>('name')) then Exit(Row.GetValue<string>(pColumn));
  Result:= '(no row ' + pName + ')';
end;

procedure TDLTV280CodeListTest.NamesOfTheMarks;
begin
  for var List: string in WHOLE_LISTS do
    Assert.AreEqual(Sorted(MarksOf('LIST', List)), Sorted(NamesOf(List)), List);
  for var List: string in OTHER_LISTS do
  begin
    Assert.IsTrue(MarksOf('LIST', List) <> nil, List + ' has marks');
    for var Name: string in MarksOf('LIST', List) do Assert.IsTrue(MatchStr(Name, NamesOf(List)), List + ' holds ' + Name);
    for var Name: string in MarksOf('NOT', List) do Assert.IsFalse(MatchStr(Name, NamesOf(List)), List + ' leaves out ' + Name);
  end;
end;

procedure TDLTV280CodeListTest.OutOrConst;
begin
  Assert.AreEqual('out', ValueOf('var-params', 'FillWhole', 'could_be'));
  Assert.AreEqual('out', ValueOf('var-params', 'TRunner.Store', 'could_be'));
  Assert.AreEqual('const', ValueOf('var-params', 'ShowOnly', 'could_be'));
  Assert.AreEqual('pCount', ValueOf('var-params', 'ShowOnly', 'parameter'));
end;

procedure TDLTV280CodeListTest.OutClearsManagedTypes;
const
  CLEARS = 'out clears the caller''s value before the call';
begin
  for var Name: string in ['FillWhole', 'FillBoth', 'FillNamed', 'FillOuter', 'FillRun', 'FillParts', 'FillCells', 'FillAny'] do
    Assert.AreEqual(CLEARS, ValueOf('var-params', Name, 'note'), Name);
  for var Name: string in ['FillSpot', 'FillState', 'FillRunner', 'TRunner.Store', 'ShowOnly'] do
    Assert.AreEqual('', ValueOf('var-params', Name, 'note'), Name);
  Assert.AreEqual('type TSearchRec is not in this index: out may clear the caller''s value before the call', ValueOf('var-params', 'FillForeign', 'note'));
end;

procedure TDLTV280CodeListTest.StateOfConditionals;
begin
  Assert.AreEqual('defined in the code', ValueOf('conditionals', 'FASTPATH', 'kind'));
  Assert.AreEqual('never tested', ValueOf('conditionals', 'NEVERASKED', 'kind'));
  Assert.AreEqual('defined nowhere', ValueOf('conditionals', 'MISSPELT', 'kind'));
  Assert.AreEqual('set in the project', ValueOf('conditionals', 'FROMPROJECT', 'kind'));
end;

procedure TDLTV280CodeListTest.HelpOfFormAndCode;
begin
  var Seen: TArray<string>:= nil;
  for var Row: TJSONValue in RowsOf('help-contexts') do
    Seen:= Seen + [string.Join('|', [Row.GetValue<string>('component'), Row.GetValue<string>('kind'), Row.GetValue<string>('name'), Row.GetValue<string>('same_value')])];
  Assert.AreEqual(Sorted(['AskForm|HelpContext|10|1', 'btnGo|HelpContext|20|2', 'btnStop|HelpContext|20|2', 'edtName|HelpKeyword|person name|1',
    'uAsk.TAskForm.btnGoClick|set in code|HelpContext|']), Sorted(Seen));
end;

procedure TDLTV280CodeListTest.PageAndText;
begin
  var Page: string:= TPath.Combine(FWork, 'lists.html');
  Assert.AreEqual(0, TDLEngine.Run(Args([VERB, 'all', '--html', '--output', Page]), FWork).ExitCode);
  var Html: string:= TFile.ReadAllText(Page);
  for var Part: string in ['id="find"', '<b>own-unit</b>', '<b>help-contexts</b>', 'draglint://', 'uKeep.pas:', '<td>OwnHelper</td>', '</html>'] do
    Assert.IsTrue(Html.Contains(Part), 'the page has ' + Part);
  var Text: string:= TDLEngine.Run(Args([VERB, 'recursive']), FWork).StdOut;
  Assert.IsTrue(Text.StartsWith('recursive: '), 'text starts with the list');
  Assert.IsTrue(Text.Contains('function uKeep.Depth  through=itself'), Text);
  Assert.IsFalse(Text.Contains('own-unit'), 'only the list asked for');
end;

procedure TDLTV280CodeListTest.PageInTheConsole;
begin
  Assert.AreEqual('C:\w w\l.html', GraphPageOf('code-list all --db a.sqlite --html --output "C:\w w\l.html"'));
  Assert.AreEqual('', GraphPageOf('code-list all --db a.sqlite --json --output l.json'), 'no page');
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'src\_D-RAG'));
  TFile.Copy(TPath.Combine(FWork, 'm.sqlite'), TPath.Combine(FWork, 'src\_D-RAG\CodeLists.sqlite'), True);
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App: TDLGuiApp:= TDLGuiApp.Create(DlConsoleExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', TPath.Combine(FWork, 'console.json'),
        '--project', TPath.Combine(FWork, 'src\CodeLists.dproj')]);
      try
        Assert.IsTrue(App.WaitText('lblStatus', 'project opened'), App.Text('lblStatus'));
        App.SelectCombo('cboChartQuestion', 'Project: Code lists');
        App.Click('btnChartShow');
        Assert.IsTrue(App.WaitText('memChartAnswer', '10 list(s)'), App.Text('lblStatus') + ' / ' + App.Text('memChartAnswer'));
        Assert.Contains(App.Text('edtChartCommand'), 'code-list all --html');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV280CodeListTest.OneUnit;
begin
  var Text: string:= TDLEngine.Run(Args([VERB, 'own-unit', '--unit', 'uAsk']), FWork).StdOut;
  Assert.IsTrue(Text.Contains('Twice'), Text);
  Assert.IsFalse(Text.Contains('uKeep.pas'), Text);
  { the other unit is named although it is not listed }
  Assert.IsTrue(TDLEngine.Run(Args([VERB, 'duplicate-names', '--unit', 'uAsk']), FWork).StdOut.Contains('also_in=uKeep'));
end;

procedure TDLTV280CodeListTest.WrongCommandLines;
begin
  Assert.AreEqual(EXIT_USAGE, TDLEngine.Run(Args([VERB]), FWork).ExitCode, 'no list');
  Assert.AreEqual(EXIT_USAGE, TDLEngine.Run(Args([VERB, 'nonsense']), FWork).ExitCode, 'unknown list');
  Assert.AreEqual(EXIT_USAGE, TDLEngine.Run(Args([VERB, 'marked', '--json', '--html']), FWork).ExitCode, 'two formats');
  Assert.AreEqual(EXIT_USAGE, TDLEngine.Run(Args([VERB, 'marked', '--unit', 'uNone']), FWork).ExitCode, 'unknown unit');
  Assert.AreEqual(EXIT_USAGE, TDLEngine.Run([VERB, 'marked', '--db', TPath.Combine(FWork, 'none.sqlite')], FWork).ExitCode, 'no index');
  Assert.AreEqual(EXIT_FLAG, TDLEngine.Run(Args([VERB, 'marked', '--bogus']), FWork).ExitCode, 'unknown flag');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280CodeListTest);

end.
