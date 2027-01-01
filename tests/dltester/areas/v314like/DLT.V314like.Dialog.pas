unit DLT.V314like.Dialog;

/// <summary>2.14: the dialog "Set Up Dataset and Grid Like Another One" of the plugin: what it offers, when the plan can be made, the
/// arguments it gives to `repo setup-like`, and that every control has its place.</summary>
/// <remarks>The form is built and never shown; the datasets come from the engine over the fixture forms. Category v314like.</remarks>

interface

uses
  DUnitX.TestFramework,
  DragLint.Plugin.SetupLikeModel;

type
  /// <summary>DragLint.Plugin.SetupLikeModel and .SetupLikeDialog.</summary>
  [TestFixture]
  [Category('v314like')]
  TDLV314LikeDialogTest = class
  strict private
    FDir: string;
    function Path(const pFile: string): string;
    procedure TakeTables;
    function List(const pDfm: string; out pDatasets: TArray<TSlDataset>): string;
  public
    /// <summary>A copy of the forms.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The dataset selected in the designer is the target; the only grid of a dataset is chosen; the plan waits for the source
    /// dataset.</summary>
    [Test] procedure D1_Defaults;
    /// <summary>With another source form the choice is complete, and the engine takes the arguments and makes the plan.</summary>
    [Test] procedure D2_ArgumentsGiveThePlan;
    /// <summary>Of two grids none is chosen for the user; leaving the grid alone is a choice.</summary>
    [Test] procedure D3_TwoGrids;
    /// <summary>The same dataset on both sides, a form without a dataset, output that is no list: no plan, the reason in the status
    /// line.</summary>
    [Test] procedure D4_NoPlan;
    /// <summary>Undo Last Run is enabled only when there is a run to take back, and its arguments take it back.</summary>
    [Test] procedure D5_Undo;
    /// <summary>At 96, 144 and 192 dpi every control is inside the form, none covers another one.</summary>
    [Test]
    [TestCase('96', '96')]
    [TestCase('144', '144')]
    [TestCase('192', '192')]
    procedure D6_Layout(pPpi: Integer);
    /// <summary>Apply in the window of the plan: the arguments of the dialog and the --select file go to the engine as separate words, and it
    /// writes the chosen changes. Seen red in RAD Studio 13: "no grid view or grid grdNew--select".</summary>
    [Test] procedure D7_ApplyWrites;
    /// <summary>2.20: datasets that name no table. The status line says what the match rests on; a typed table goes to the engine; the
    /// window of the plan shows the match, and a plan by field names has no change ticked.</summary>
    [Test] procedure D8_NoTable;
    /// <summary>2.20: a table that the form states cannot be typed over; the other side must be on the same one.</summary>
    [Test] procedure D9_OneTableKnown;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.IOUtils,
  Vcl.Controls,
  DragLint.Plugin.FieldSelectModel,
  DragLint.Plugin.SetupLikeDialog,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  NEW_FORM = 'uNew.dfm';
  SOURCE_FORM = 'uSrc.dfm';
  INDEX_A = 1; // uSrc: qryCust, qA, qB
  INDEX_N = 1; // uNew: qryCust, qN

procedure TDLV314LikeDialogTest.Setup;
begin
  FDir := TDLWorkDir.New('v314dlg');
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\fieldrepo\like314'), FDir);
end;

procedure TDLV314LikeDialogTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV314LikeDialogTest.Path(const pFile: string): string;
begin
  Result := TPath.Combine(FDir, pFile);
end;

{ A command line as the plugin builds it; the values have no blanks. }
function RunLine(const pArgs, pDir: string): TDLRunResult;
var
  VArgs: TArray<string>;
begin
  VArgs := ['repo', SUB_SETUP_LIKE];
  Result := TDLEngine.Run(VArgs + pArgs.Replace('"', '').Split([' ']), pDir);
end;

function TDLV314LikeDialogTest.List(const pDfm: string; out pDatasets: TArray<TSlDataset>): string;
begin
  Result := ParseSlDatasets(RunLine(SlListArgs(pDfm), FDir).StdOut, pDatasets);
end;

procedure TDLV314LikeDialogTest.D1_Defaults;
var
  VForm: TSetupLikeForm;
begin
  VForm := TSetupLikeForm.CreateFor(Path(NEW_FORM), ['dsqN', 'qN'], False, List, 0);
  try
    Assert.AreEqual<Integer>(2, VForm.TargetBox.Items.Count);
    Assert.AreEqual('qN', VForm.Request.Target.Dataset);
    Assert.AreEqual('tvqN', VForm.Request.Target.View);
    Assert.AreEqual('', VForm.Request.Source.Dataset);
    Assert.IsFalse(VForm.PlanButton.Enabled);
    Assert.AreEqual('Choose the dataset that is finished.', VForm.Status.Caption);
  finally
    VForm.Free;
  end;
end;

procedure TDLV314LikeDialogTest.D2_ArgumentsGiveThePlan;
var
  VForm: TSetupLikeForm;
  VR: TDLRunResult;
  VPlan: TFsPlan;
  VError: string;
begin
  VForm := TSetupLikeForm.CreateFor(Path(NEW_FORM), ['qN'], False, List, 0);
  try
    VForm.UseSource(Path(SOURCE_FORM));
    VForm.SourceBox.ItemIndex := INDEX_A;
    VForm.SourceBox.OnChange(VForm.SourceBox);
    Assert.AreEqual('tvqA', VForm.Request.Source.View);
    Assert.IsTrue(VForm.PlanButton.Enabled, VForm.Status.Caption);
    VR := RunLine(VForm.Request.Args + ' --json', FDir);
  finally
    VForm.Free;
  end;
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.IsTrue(ParsePlan(VR.StdOut, VPlan, VError), VError);
  Assert.AreEqual<Integer>(21, VPlan.CheckedCount);
end;

procedure TDLV314LikeDialogTest.D3_TwoGrids;
var
  VForm: TSetupLikeForm;
  VText: string;
begin
  VText := TFile.ReadAllText(Path(NEW_FORM), TEncoding.ANSI).Replace('    object lvlqN',
    '    object tvqC: TcxGridDBTableView'#13#10'      DataController.DataSource = dsqN'#13#10'    end'#13#10'    object lvlqN');
  TFile.WriteAllText(Path(NEW_FORM), VText, TEncoding.ANSI);
  VForm := TSetupLikeForm.CreateFor(Path(NEW_FORM), ['qN'], False, List, 0);
  try
    VForm.UseSource(Path(SOURCE_FORM));
    VForm.SourceBox.ItemIndex := INDEX_A;
    VForm.SourceBox.OnChange(VForm.SourceBox);
    Assert.AreEqual<Integer>(3, VForm.TargetViewBox.Items.Count, 'two grids and the line for none');
    Assert.IsFalse(VForm.PlanButton.Enabled);
    Assert.AreEqual('Several grids show the dataset: choose one.', VForm.Status.Caption);
    VForm.TargetViewBox.ItemIndex := 2;
    VForm.TargetViewBox.OnChange(VForm.TargetViewBox);
    Assert.AreEqual(SL_NO_VIEW, VForm.Request.Target.View);
    Assert.IsTrue(VForm.PlanButton.Enabled);
  finally
    VForm.Free;
  end;
end;

procedure TDLV314LikeDialogTest.D4_NoPlan;
var
  VForm: TSetupLikeForm;
  VDatasets: TArray<TSlDataset>;
begin
  VForm := TSetupLikeForm.CreateFor(Path(NEW_FORM), ['qN'], False, List, 0);
  try
    VForm.SourceBox.ItemIndex := INDEX_N;
    VForm.SourceBox.OnChange(VForm.SourceBox);
    Assert.IsFalse(VForm.PlanButton.Enabled);
    Assert.AreEqual('Source and target are the same dataset.', VForm.Status.Caption);
    TFile.WriteAllText(Path('uNone.dfm'), 'object frmNone: TfrmNone'#13#10'end'#13#10);
    VForm.UseSource(Path('uNone.dfm'));
    Assert.IsFalse(VForm.PlanButton.Enabled);
    Assert.AreEqual('the form has no dataset', VForm.Status.Caption);
  finally
    VForm.Free;
  end;
  Assert.Contains(ParseSlDatasets('repo: something else', VDatasets), 'something else');
  Assert.Contains(ParseSlDatasets('{"other":1}', VDatasets), 'cannot be read');
end;

procedure TDLV314LikeDialogTest.D5_Undo;
var
  VForm: TSetupLikeForm;
  VOld: string;
  VR: TDLRunResult;
begin
  VOld := TFile.ReadAllText(Path(NEW_FORM));
  VForm := TSetupLikeForm.CreateFor(Path(NEW_FORM), [], TFile.Exists(SlUndoFile(Path(NEW_FORM))), List, 0);
  try
    Assert.IsFalse(VForm.UndoButton.Enabled);
  finally
    VForm.Free;
  end;
  VR := TDLEngine.Run(['repo', SUB_SETUP_LIKE, '--from', SOURCE_FORM, '--dataset', 'qA', '--to', NEW_FORM, '--to-dataset', 'qN', '--apply'], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.IsTrue(TFile.Exists(SlUndoFile(Path(NEW_FORM))), 'the file the button looks for');
  VR := RunLine(SlUndoArgs(Path(NEW_FORM)), FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.AreEqual(VOld, TFile.ReadAllText(Path(NEW_FORM)));
  Assert.IsFalse(TFile.Exists(SlUndoFile(Path(NEW_FORM))));
end;

procedure TDLV314LikeDialogTest.D6_Layout(pPpi: Integer);
var
  VForm: TSetupLikeForm;
  VI, VJ: Integer;
  VOne, VTwo, VCommon: TRect;
begin
  VForm := TSetupLikeForm.CreateFor(Path(NEW_FORM), ['qN'], True, List, pPpi);
  try
    Assert.IsTrue(VForm.ControlCount > 12, 'control');
    for VI := 0 to VForm.ControlCount - 1 do
    begin
      VOne := VForm.Controls[VI].BoundsRect;
      Assert.IsTrue((VOne.Left >= 0) and (VOne.Top >= 0) and (VOne.Right <= VForm.ClientWidth) and (VOne.Bottom <= VForm.ClientHeight),
        VForm.Controls[VI].ClassName + ' at ' + VOne.Top.ToString + ' is outside of the form');
      for VJ := VI + 1 to VForm.ControlCount - 1 do
      begin
        VTwo := VForm.Controls[VJ].BoundsRect;
        Assert.IsFalse(IntersectRect(VCommon, VOne, VTwo), Format('%s at %d and %s at %d overlap',
          [VForm.Controls[VI].ClassName, VOne.Top, VForm.Controls[VJ].ClassName, VTwo.Top]));
      end;
    end;
  finally
    VForm.Free;
  end;
end;

{ The forms whose datasets name no table. }
procedure TDLV314LikeDialogTest.TakeTables;
begin
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\fieldrepo\mem320'), FDir);
end;

procedure TDLV314LikeDialogTest.D8_NoTable;
var
  VForm: TSetupLikeForm;
  VPlan: TFsPlan;
  VError: string;
begin
  TakeTables;
  VForm := TSetupLikeForm.CreateFor(Path('uMemB.dfm'), ['memB'], False, List, 0);
  try
    VForm.UseSource(Path('uMemA.dfm'));
    VForm.SourceBox.ItemIndex := 0;
    VForm.SourceBox.OnChange(VForm.SourceBox);
    Assert.IsTrue(VForm.PlanButton.Enabled, VForm.Status.Caption);
    Assert.StartsWith('Match: field names only, 3 of 5. No change will be ticked.', VForm.Status.Caption);
    Assert.IsTrue(ParsePlan(RunLine(VForm.Request.Args + ' --json', FDir).StdOut, VPlan, VError), VError);
    Assert.AreEqual<Integer>(0, VPlan.CheckedCount);
    Assert.StartsWith('match: field names only: 3 of the 5 fields', VPlan.Warnings[0]);
    Assert.IsTrue(VForm.SourceTable.Enabled and VForm.TargetTable.Enabled);
    VForm.SourceTable.Text := 'PARTS';
    Assert.IsFalse(VForm.PlanButton.Enabled);
    Assert.AreEqual('memB names no table. If it holds rows of PARTS, type PARTS as its table.', VForm.Status.Caption);
    VForm.TargetTable.Text := 'PARTS';
    Assert.IsTrue(VForm.PlanButton.Enabled, VForm.Status.Caption);
    Assert.StartsWith('Match: table PARTS, named by you for memA and memB.', VForm.Status.Caption);
    Assert.IsTrue(ParsePlan(RunLine(VForm.Request.Args + ' --json', FDir).StdOut, VPlan, VError), VError);
    Assert.IsTrue(VPlan.CheckedCount > 0, 'ticked');
    Assert.StartsWith('match: table PARTS: memA as named with --table', VPlan.Warnings[0]);
  finally
    VForm.Free;
  end;
end;

procedure TDLV314LikeDialogTest.D9_OneTableKnown;
var
  VForm: TSetupLikeForm;
begin
  TakeTables;
  VForm := TSetupLikeForm.CreateFor(Path('uMemB.dfm'), ['memB'], False, List, 0);
  try
    VForm.UseSource(Path(SOURCE_FORM));
    VForm.SourceBox.ItemIndex := INDEX_A;
    VForm.SourceBox.OnChange(VForm.SourceBox);
    Assert.AreEqual('ORDERS', VForm.SourceTable.Text);
    Assert.IsFalse(VForm.SourceTable.Enabled);
    Assert.AreEqual('memB names no table. If it holds rows of ORDERS, type ORDERS as its table.', VForm.Status.Caption);
    VForm.TargetTable.Text := 'PARTS';
    Assert.AreEqual('qA is on table ORDERS and memB on table PARTS.', VForm.Status.Caption);
    VForm.TargetTable.Text := 'ORDERS';
    Assert.Contains(VForm.Request.Args, ' --table memB=ORDERS');
    Assert.DoesNotContain(VForm.Request.Args, 'qA=ORDERS');
    Assert.IsTrue(VForm.PlanButton.Enabled, VForm.Status.Caption);
  finally
    VForm.Free;
  end;
end;

procedure TDLV314LikeDialogTest.D7_ApplyWrites;
var
  VForm: TSetupLikeForm;
  VR: TDLRunResult;
  VPlan: TFsPlan;
  VArgs, VSelect, VOld, VError: string;
begin
  VForm := TSetupLikeForm.CreateFor(Path(NEW_FORM), ['qN'], False, List, 0);
  try
    VForm.UseSource(Path(SOURCE_FORM));
    VForm.SourceBox.ItemIndex := INDEX_A;
    VForm.SourceBox.OnChange(VForm.SourceBox);
    VArgs := VForm.Request.Args;
  finally
    VForm.Free;
  end;
  VR := RunLine(VArgs + ' --json', FDir);
  Assert.IsTrue(ParsePlan(VR.StdOut, VPlan, VError), VError);
  VSelect := Path('chosen.txt');
  TFile.WriteAllText(VSelect, VPlan.SelectFileText);
  VOld := TFile.ReadAllText(Path(NEW_FORM));
  VR := RunLine(SelectRunArgs(VArgs, VSelect), FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.AreNotEqual(VOld, TFile.ReadAllText(Path(NEW_FORM)), 'the form is written');
  Assert.AreEqual('--to x --select "f"', SelectRunArgs('--to x ', 'f'), 'a blank that is there already');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV314LikeDialogTest);

end.
