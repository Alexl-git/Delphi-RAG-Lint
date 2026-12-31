unit DLT.V316forms.Stacks;

/// <summary>Controls that a stack of aligned controls pushes out of their parent (dfm-control-outside-parent), and controls that end outside when the
/// window opens although a larger window shows them (dfm-control-cut-at-open), on the project tests\lint-project\visualstacks.</summary>
/// <remarks>A control whose name starts with Hit must be reported, one that starts with Ok must not. Category v316forms.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Findings and messages of both rules.</summary>
  [TestFixture]
  [Category('v316forms')]
  TDLTV316StacksTest = class
  strict private
    FWork: string;
    FAll: string;
    class function Reported(const pJson, pRule: string): string; static;
    function LintAll(const pRules: string): string;
  public
    /// <summary>Copies and indexes the project once and runs lint-all with both rules.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>One finding for each stack that needs more room than its parent has, at the first control without room: alTop, alLeft, alBottom, alRight,
    /// alTop against alBottom, with margins, with stored places that are not those of the stack, behind a member without a stored height, and in a parent whose frame is not known when the
    /// stack is larger than the whole parent. Silent: what fits exactly, a last panel that loses only empty room, an invisible member, a scroll box,
    /// AutoSize, a parent that code sizes, a member that code hides, a bevel, an invisible parent, a parent of an unknown class, and a stack that is
    /// larger than a parent with an unknown frame could have room for only by the frame.</summary>
    [Test]
    procedure Stacks;
    /// <summary>In a window the user can enlarge: a control and a stack that end outside at the size the window opens with. Silent: one pixel, a control
    /// tied to that side, a control that code moves, a window that opens maximised or with a size Windows chooses, one with AutoScroll, one that code
    /// sizes or puts into another control, and a frame.</summary>
    [Test]
    procedure WhenTheWindowOpens;
    /// <summary>form-check names each control that ends outside by the numbers of the form file and has no finding, with the reason; a control that fits or lies in
    /// a scroll box is not named. A splitter gives a pane its size on the axis it splits; on the other one the pane is as large as the splitter.</summary>
    [Test]
    [TestCase('Sized', 'NotSized|code sets its size (Sized)', '|')]
    [TestCase('Moved', 'NotMoved|code sets its place', '|')]
    [TestCase('Hidden', 'NotHidden|Hidden has Visible = False', '|')]
    [TestCase('Mystery', 'NotMystery|how much room TMystery has inside is not known', '|')]
    [TestCase('Pane', 'NotPane|TRzSplitter gives Lower its size', '|')]
    [TestCase('Fits', 'OkFits|', '|')]
    [TestCase('Scrolls', 'OkRoll|', '|')]
    procedure NotJudged(const pName, pWhy: string);
    /// <summary>What the findings say.</summary>
    [Test]
    [TestCase('Row', 'HitRow3 (TPanel) reaches 20 px past the bottom edge of its parent Table (TPanel), client area 100 x 100 px, and Row4 lies wholly outside. ' +
      'The controls with Align = alTop in it need 160 px. That part is never seen, the parent does not become higher with the window.', '|')]
    [TestCase('Below', 'HitBelow (TEdit) lies wholly outside its parent Below (TPanel), client area 100 x 100 px, and so does Bel4. ' +
      'The controls with Align = alTop in it need 180 px. That part is never seen, the parent does not become higher with the window.', '|')]
    [TestCase('Far', 'HitFar (TEdit) lies wholly outside its parent Open (TOpen), client area 776 x 160 px, when the window opens. ' +
      'The user sees it only after making the window larger.', '|')]
    [TestCase('Column', 'HitCol2 (TEdit) reaches 20 px past the right edge of its parent Columns (TPanel), client area 100 x 100 px. ' +
      'The controls with Align = alLeft in it need 120 px. That part is never seen, the parent does not become wider with the window.', '|')]
    [TestCase('Bottom', 'HitLow2 (TEdit) reaches 20 px past the top edge of its parent Bottoms (TPanel), client area 100 x 100 px. ' +
      'The controls with Align = alBottom in it need 120 px. That part is never seen, the parent does not become higher with the window.', '|')]
    [TestCase('Both', 'HitBothTop (TEdit) and BothLow (TEdit) lie 30 px over each other in their parent Both (TPanel), client area 100 x 100 px. ' +
      'The controls with Align = alTop and alBottom in it need 130 px. That part is never seen, the parent does not become higher with the window.', '|')]
    [TestCase('Framed', 'HitFra3 (TPanel) reaches at least 20 px past the bottom edge of its parent Framed (TPanel), 100 x 100 px with its frame. ' +
      'The controls with Align = alTop in it need at least 120 px. That part is never seen, the parent does not become higher with the window.', '|')]
    [TestCase('Open', 'HitWide (TEdit) reaches 13 px past the right edge of its parent Open (TOpen), client area 776 x 160 px, when the window opens. ' +
      'The user sees that part only after making the window larger.', '|')]
    [TestCase('Shown', 'HitDue (TPanel) lies wholly outside its parent Due (TPanel), client area 130 x 30 px: Left = 43, Top = 55. ' +
      'The user never sees it, the parent does not become higher with the window.', '|')]
    [TestCase('Kind', 'HitKind (TEdit) reaches at least 28 px past the right edge of its parent Kind (TPanel), 100 x 40 px with its frame. ' +
      'That part is never seen, the parent does not become wider with the window.', '|')]
    [TestCase('NotKnown', 'HitText (TEdit) reaches 25 px past the right edge of its parent Inner (TPanel), client area 300 x 100 px, when the window opens. ' +
      'Whether a larger window shows it is not known.', '|')]
    [TestCase('OpenStack', 'HitOpen3 (TPanel) reaches 20 px past the bottom edge of its parent Side (TPanel), client area 200 x 100 px, when the window opens. ' +
      'The controls with Align = alTop in it need 120 px. The user sees that part only after making the window larger.', '|')]
    procedure Messages(const pMessage: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v316forms';
  FIXTURE = 'tests\lint-project\visualstacks';
  LIBRARY_FIXTURE = 'tests\lint-project\visualoutside\lib';
  // positive-control: dfm-control-outside-parent
  RULE_OUTSIDE = 'dfm-control-outside-parent';
  // positive-control: dfm-control-cut-at-open
  RULE_OPEN = 'dfm-control-cut-at-open';
  APP = 'app';
  LIBRARY_NAME = 'lib';
  SHOWN = 200;

function TDLTV316StacksTest.LintAll(const pRules: string): string;
begin
  Result:= TDLEngine.Run(['lint-all', '--quiet', '--db', TPath.Combine(FWork, APP + '.sqlite'), '--json', '--config', TPath.Combine(FWork, 'empty.json'), '--rules-dir',
    TDLPaths.Repo('rules'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite'), '--enable', pRules], FWork).StdOut;
end;

procedure TDLTV316StacksTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TDirectory.Copy(TDLPaths.Repo(LIBRARY_FIXTURE), TPath.Combine(FWork, 'src\' + LIBRARY_NAME));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  for var Project in [LIBRARY_NAME, APP] do
    TDLEngine.Run(['index', TPath.Combine(FWork, 'src\' + Project), '--db', TPath.Combine(FWork, Project + '.sqlite')], FWork);
  FAll:= LintAll(RULE_OUTSIDE + ',' + RULE_OPEN);
end;

procedure TDLTV316StacksTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ `uOpen.HitWide`, sorted; a control that is reported twice stands there twice. }
class function TDLTV316StacksTest.Reported(const pJson, pRule: string): string;
begin
  var Doc:= TJSONObject.ParseJSONValue(pJson);
  var Names:= TList<string>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN));
    for var Item in TJSONArray(Doc) do
      if Item.GetValue<string>('rule', '') = pRule then
        Names.Add(TPath.GetFileNameWithoutExtension(Item.GetValue<string>('file_path', '')) + '.' + Item.GetValue<string>('message', '').Split([' '])[0]);
    Names.Sort;
    Result:= string.Join(' ', Names.ToArray);
  finally
    Names.Free;
    Doc.Free;
  end;
end;

procedure TDLTV316StacksTest.Stacks;
begin
  Assert.AreEqual('uCode.HitDue uCode.HitKind uOpen.AlwaysCut uStacks.HitBelow uStacks.HitBothTop uStacks.HitCol2 uStacks.HitFar2 uStacks.HitFra3 uStacks.HitGap uStacks.HitLow2 uStacks.HitMar2 uStacks.HitRow3 uStacks.HitStale',
    Reported(FAll, RULE_OUTSIDE));
end;

procedure TDLTV316StacksTest.WhenTheWindowOpens;
begin
  Assert.AreEqual('uCode.HitPane uCode.HitText uOpen.HitFar uOpen.HitOpen3 uOpen.HitWide', Reported(FAll, RULE_OPEN));
end;

procedure TDLTV316StacksTest.NotJudged(const pName, pWhy: string);
const
  LEAD = 'by the numbers in the form file it ends outside its parent, but ';
begin
  var Answer:= TDLEngine.Run(['form-check', '--db', TPath.Combine(FWork, APP + '.sqlite'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite'), '--form', 'uCode', '--json'], FWork).StdOut;
  var Doc:= TJSONObject.ParseJSONValue(Answer);
  try
    Assert.IsTrue(Doc is TJSONObject, 'answer parsed: ' + Answer.Substring(0, SHOWN));
    var Said:= '';
    for var Item in Doc.GetValue<TJSONArray>('forms[0].not_judged') do
      if ContainsText(Item.Value, LEAD) and ContainsText(Item.Value, pName) then
        Said:= Said + Item.Value;
    if pWhy = '' then
      Assert.AreEqual('', Said)
    else
      Assert.Contains(Said, LEAD + pWhy);
  finally
    Doc.Free;
  end;
end;

procedure TDLTV316StacksTest.Messages(const pMessage: string);
begin
  var Doc:= TJSONObject.ParseJSONValue(FAll);
  try
    var Name:= pMessage.Split([' '])[0] + ' ';
    var Said:= '';
    for var Item in TJSONArray(Doc) do
      if Item.GetValue<string>('message', '').StartsWith(Name) then
        Said:= Said + Item.GetValue<string>('message', '');
    Assert.AreEqual(pMessage, Said);
  finally
    Doc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV316StacksTest);

end.
