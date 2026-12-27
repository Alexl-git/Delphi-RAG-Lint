unit DLT.V300formv9.FontWarn;

/// <summary>2.10 Form Check in font-replace: the texts the new font cuts are warnings in the preview, and --fail-on-new-visual writes
/// nothing when there are some.</summary>
/// <remarks>Project tests\lint-project\visualfont: Tahoma 8 on the main form, which an heir inherits. LblFits (main) and LblChild (heir) fit now and
/// not with Segoe UI 12; LblCut is cut already, LblRoom has room, LblOwn has another font, the caption of LblCode is set in code.
/// Category v300formv9.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Verb-level tests.</summary>
  [TestFixture]
  [Category('v300formv9')]
  TDLTV300FontWarnTest = class
  strict private
    FWork: string;
    function PathOf(const pFile: string): string;
    function Run(const pArgs: TArray<string>; pExit: Integer; pWithIndex: Boolean = True): string;
    function Forms: string;
  public
    /// <summary>Copies and indexes the project and its library.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The preview names the label of the form and the one of its heir at the place that changes the font, and no other label; it
    /// says what TextHeight does; it writes nothing.</summary>
    [Test] procedure PreviewNamesNewCuts;
    /// <summary>A label that takes the size of its text and would run under the button beside it is named (dfm-label-overlap).</summary>
    [Test] procedure PreviewNamesNewOverlap;
    /// <summary>The plan as JSON holds the counts and the warnings.</summary>
    [Test] procedure PlanAsJson;
    /// <summary>With --fail-on-new-visual --apply writes nothing and exits 2.</summary>
    [Test] procedure SwitchStopsApply;
    /// <summary>Without the switch the warnings do not stop --apply.</summary>
    [Test] procedure ApplyWithoutSwitchWrites;
    /// <summary>With the switch a replacement that cuts nothing is written.</summary>
    [Test] procedure SwitchLetsAHarmlessChangePass;
    /// <summary>With the switch nothing is written when the forms cannot be checked: no index, or a font that is not installed. Without it
    /// the preview says so and exits 0.</summary>
    [Test] procedure NotCheckedIsNotFine;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v300formv9';
  EXIT_REFUSED = 2;
  LARGER: array[0..5] of string = ('--from', 'Tahoma', '--to', 'Segoe UI', '--size-map', '8=12');
  SWITCH = '--fail-on-new-visual';

function WithLarger(const pMore: TArray<string> = nil): TArray<string>;
begin
  Result:= nil;
  for var Text in LARGER do
    Result:= Result + [Text];
  Result:= Result + pMore;
end;

procedure TDLTV300FontWarnTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\visualfont'), TPath.Combine(FWork, 'app'));
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\visualcut\lib'), TPath.Combine(FWork, 'lib'));
  for var Project in ['app', 'lib'] do
    TDLEngine.Run(['index', PathOf(Project), '--db', PathOf(Project + '.sqlite')], FWork);
end;

procedure TDLTV300FontWarnTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV300FontWarnTest.PathOf(const pFile: string): string;
begin
  Result:= TPath.Combine(FWork, pFile);
end;

function TDLTV300FontWarnTest.Run(const pArgs: TArray<string>; pExit: Integer; pWithIndex: Boolean): string;
begin
  var Args: TArray<string>:= ['font-replace', '--project', PathOf('app\App.dpr')];
  Args:= Args + pArgs;
  if pWithIndex then
    Args:= Args + ['--db', PathOf('app.sqlite'), '--library-db', PathOf('lib.sqlite')];
  var Answer:= TDLEngine.Run(Args, FWork);
  Assert.AreEqual(pExit, Answer.ExitCode, 'exit code: ' + Answer.Both);
  Result:= Answer.StdOut;
end;

function TDLTV300FontWarnTest.Forms: string;
begin
  Result:= TFile.ReadAllText(PathOf('app\uMain.dfm')) + TFile.ReadAllText(PathOf('app\uChild.dfm'));
end;

procedure TDLTV300FontWarnTest.PreviewNamesNewCuts;
begin
  var Before:= Forms;
  var Text:= Run(WithLarger, 0);
  Assert.Contains(Text, 'form check: 2 place(s) are cut or overlap with the new font and do not now, in 2 form(s) that take it');
  Assert.Contains(Text, 'WARNING: uMain.dfm:14 LblFits (TLabel, fixed size): the text ''Customer number'' is ');
  Assert.Contains(Text, 'WARNING: uChild.dfm:3 LblChild (TLabel, fixed size)');
  Assert.Contains(Text, 'Font: Segoe UI 12');
  for var Name in ['LblCut', 'LblRoom', 'LblOwn', 'LblCode'] do
    Assert.DoesNotContain(Text, Name + ' (TLabel');
  Assert.Contains(Text, 'note: TextHeight = 13 stays: Delphi 13 reads it and does not use it');
  Assert.Contains(Text, 'preview: nothing written');
  Assert.AreEqual(Before, Forms);
end;

procedure TDLTV300FontWarnTest.PreviewNamesNewOverlap;
const
  LABEL_AND_BUTTON = '  object LblBeside: TLabel'#13#10'    Left = 8'#13#10'    Top = 200'#13#10'    Width = 82'#13#10'    Height = 13'#13#10 +
    '    Caption = ''Customer number'''#13#10'  end'#13#10'  object BtnBeside: TButton'#13#10'    Left = 96'#13#10'    Top = 196'#13#10 +
    '    Width = 120'#13#10'    Height = 40'#13#10'    Caption = ''Go'''#13#10'    TabOrder = 0'#13#10'  end'#13#10'end'#13#10;
begin
  var Form:= TFile.ReadAllText(PathOf('app\uMain.dfm')).TrimRight;
  TFile.WriteAllText(PathOf('app\uMain.dfm'), Form.Substring(0, Form.Length - 'end'.Length) + LABEL_AND_BUTTON, TEncoding.ASCII);
  TDLEngine.Run(['index', PathOf('app'), '--db', PathOf('app.sqlite')], FWork);
  var Text:= Run(WithLarger, 0);
  Assert.Contains(Text, 'form check: 3 place(s) are cut or overlap');
  Assert.Contains(Text, 'LblBeside (TLabel, AutoSize): ');
  Assert.Contains(Text, 'px of the text ''Customer number'' lie under BtnBeside');
  Assert.Contains(Text, '[dfm-label-overlap]');
end;

procedure TDLTV300FontWarnTest.PlanAsJson;
begin
  var Plan:= TJSONObject.ParseJSONValue(Run(WithLarger(['--json']), 0)) as TJSONObject;
  try
    Assert.IsNotNull(Plan);
    Assert.IsTrue(Plan.GetValue<Boolean>('visual.checked'));
    Assert.AreEqual(2, Plan.GetValue<Integer>('visual.new'));
    Assert.AreEqual(2, Plan.GetValue<Integer>('visual.forms'));
    Assert.AreEqual(0, Plan.GetValue<Integer>('visual.not_checked'));
    var Changes:= Plan.GetValue<TJSONArray>('changes');
    Assert.AreEqual(1, Changes.Count);
    Assert.AreEqual(2, Changes.Items[0].GetValue<TJSONArray>('warnings').Count);
  finally
    Plan.Free;
  end;
end;

procedure TDLTV300FontWarnTest.SwitchStopsApply;
begin
  var Before:= Forms;
  var Text:= Run(WithLarger(['--apply', SWITCH]), EXIT_REFUSED);
  Assert.Contains(Text, 'NOTHING WRITTEN: --fail-on-new-visual: 2 place(s) would be cut or overlap');
  Assert.AreEqual(Before, Forms);
end;

procedure TDLTV300FontWarnTest.ApplyWithoutSwitchWrites;
begin
  Run(WithLarger(['--apply']), 0);
  Assert.Contains(Forms, 'Font.Name = ''Segoe UI''');
end;

procedure TDLTV300FontWarnTest.SwitchLetsAHarmlessChangePass;
begin
  var Text:= Run(['--from', 'Courier New', '--to', 'Tahoma', '--apply', SWITCH], 0);
  Assert.Contains(Text, 'form check: 0 place(s)');
  Assert.DoesNotContain(Forms, 'Courier New');
end;

procedure TDLTV300FontWarnTest.NotCheckedIsNotFine;
begin
  var Before:= Forms;
  Assert.Contains(Run(WithLarger, 0, False), 'form check: not run, the project has no index');
  Assert.Contains(Run(WithLarger(['--apply', SWITCH]), EXIT_REFUSED, False), 'the forms were not checked: the project has no index');
  var Missing: TArray<string>:= ['--from', 'Tahoma', '--to', 'No Such Font 9931'];
  Assert.Contains(Run(Missing, 0), 'not checked with the new font: font No Such Font 9931 is not installed');
  Assert.Contains(Run(Missing + ['--apply', SWITCH], EXIT_REFUSED), 'cannot be checked with the new font');
  Assert.AreEqual(Before, Forms);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300FontWarnTest);

end.
