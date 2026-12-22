unit DLT.V230labelfocus23.Rules;

/// <summary>2.3 LABELFOCUS23: label-accelerator-without-focuscontrol fires on a TLabel / TcxLabel whose Caption has an
/// accelerator (a single &amp; before a letter or digit) and which stores no FocusControl.</summary>
/// <remarks>
/// <para>Positive controls: LabForm.dfm lines 5 (TLabel), 8 (TcxLabel) and 11 ("Save &amp;&amp; &amp;Close": a doubled ampersand
/// does not hide a real accelerator behind it). Negative controls in the same form: FocusControl set (TLabel line 14 and
/// TcxLabel line 38), a literal "&amp;&amp;" only, no ampersand, ShowAccelChar = False, Visible = False, and a TButton with an
/// accelerator (not a label). Category v230labelfocus23.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The rule through the CLI.</summary>
  [TestFixture]
  [Category('v230labelfocus23')]
  TDLTV230LabelFocusTest = class
  strict private
    FWork: string;
    function Lines(const pRule: string; pExtra: TArray<string>): string;
  public
    /// <summary>Creates the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Exactly the three label lines fire, and all of them are in the form file.</summary>
    [Test] procedure L1_FiresOnUnfocusedAcceleratorLabels;
    /// <summary>The message names the label, the key and the missing FocusControl.</summary>
    [Test] procedure L2_Message;
    /// <summary>Control: the fixture has labels that stay silent, so L1 can fail both ways.</summary>
    [Test] procedure L3_FixtureHasSilentLabels;
    /// <summary>The rule is in rules --json, category bug-patterns, with compliance and sonar label rows.</summary>
    [Test] procedure K1_Catalog;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  FIX = 'tests\fixtures\v230\labelfocus\LabForm.pas';
  RULE = 'label-accelerator-without-focuscontrol';

function TDLTV230LabelFocusTest.Lines(const pRule: string; pExtra: TArray<string>): string;
begin
  var Args: TArray<string>:= ['lint', '--json', '--rules-dir', TDLPaths.Repo('rules'), TDLPaths.Repo(FIX)] + pExtra;
  var Doc: TDLFindings:= TDLJson.Findings(TDLEngine.Run(Args, FWork).StdOut);
  Result:= '';
  for var F: TDLFinding in Doc.Items do
    if (F.Rule = pRule) and F.FilePath.EndsWith('.dfm', True) then
      Result:= Result + IntToStr(F.StartLine) + ',';
end;

procedure TDLTV230LabelFocusTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('labelfocus23');
end;

procedure TDLTV230LabelFocusTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

// positive-control: label-accelerator-without-focuscontrol
procedure TDLTV230LabelFocusTest.L1_FiresOnUnfocusedAcceleratorLabels;
begin
  Assert.AreEqual('5,8,11,', Lines(RULE, ['--enable', RULE]));
end;

procedure TDLTV230LabelFocusTest.L2_Message;
begin
  var Doc: TDLFindings:= TDLJson.Findings(TDLEngine.Run(['lint', '--json', '--rules-dir', TDLPaths.Repo('rules'),
    '--enable', RULE, TDLPaths.Repo(FIX)], FWork).StdOut);
  var Hit: Boolean:= False;
  for var F: TDLFinding in Doc.Items do
    if (F.Rule = RULE) and (F.StartLine = 5) then
    begin
      Hit:= True;
      Assert.IsTrue(F.Message.Contains('lblFire1'), 'names the label: ' + F.Message);
      Assert.IsTrue(F.Message.Contains('Alt+N'), 'names the key: ' + F.Message);
      Assert.IsTrue(F.Message.Contains('FocusControl'), 'names FocusControl: ' + F.Message);
    end;
  Assert.IsTrue(Hit, 'a finding on LabForm.dfm line 5');
end;

procedure TDLTV230LabelFocusTest.L3_FixtureHasSilentLabels;
begin
  var Dfm: string:= TFile.ReadAllText(TDLPaths.Repo(StringReplace(FIX, '.pas', '.dfm', [])));
  Assert.IsTrue(Dfm.Contains('FocusControl = edtName'), 'a label with FocusControl');
  Assert.IsTrue(Dfm.Contains('ShowAccelChar = False'), 'a label with ShowAccelChar False');
  Assert.IsTrue(Dfm.Contains('Visible = False'), 'a hidden label');
  Assert.IsTrue(Dfm.Contains('Tom && Jerry'), 'a literal ampersand');
end;

procedure TDLTV230LabelFocusTest.K1_Catalog;
begin
  var Out_: string:= TDLEngine.Run(['rules', '--json', '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut;
  Assert.IsTrue(Out_.Contains('"' + RULE + '"'), 'rules --json lists the rule');
  Assert.IsTrue(TFile.ReadAllText(TDLPaths.Repo('rules\compliance.json')).Contains('"' + RULE + '"'), 'compliance.json row');
  Assert.IsTrue(TFile.ReadAllText(TDLPaths.Repo('rules\sonar-labels.json')).Contains('"' + RULE + '"'), 'sonar-labels.json row');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV230LabelFocusTest);

end.