unit DLT.V315suggest.Dialog;

/// <summary>2.14: the plan of `repo suggest-by-name` in the select dialog of the plugin: nothing is checked at the start, one value per column,
/// `Check all` takes the offered values only, and the file it writes is taken by the engine.</summary>
/// <remarks>The form is built and never shown. Category v315suggest.</remarks>

interface

uses
  DUnitX.TestFramework,
  DragLint.Plugin.FieldSelectModel;

type
  /// <summary>DragLint.Plugin.FieldSelectModel.TFsPlan and the dialog TFsChangesForm.</summary>
  [TestFixture]
  [Category('v315suggest')]
  TDLV315SuggestDialogTest = class
  strict private
    function Plan: TFsPlan;
  public
    /// <summary>The plan is read with note, choice and offer; nothing is checked.</summary>
    [Test] procedure D1_Parsed;
    /// <summary>Checking a second value of a column unchecks the first one.</summary>
    [Test] procedure D2_OneValuePerColumn;
    /// <summary>`Check all` leaves values out that are only shown; a plan without these properties behaves as before.</summary>
    [Test] procedure D3_CheckAll;
    /// <summary>The dialog shows the note, has Apply disabled until something is checked, and follows the choice.</summary>
    [Test]
    [TestCase('96', '96')]
    [TestCase('144', '144')]
    [TestCase('192', '192')]
    procedure D4_Form(pPpi: Integer);
  end;

implementation

uses
  System.SysUtils,
  Vcl.StdCtrls,
  DragLint.Plugin.FieldSelectDialog;

const
  OUTPUT = '{"verb":"suggest-by-name","changeSet":{"count":3,"offered":1,"changes":[' +
    '{"id":1,"op":"update","target":"DL_FIELDS_INFO N|A","prop":"DISPLAY_LABEL","old":"","new":"Operator","checked":false,"blocked":"","choice":"N|A|DISPLAY_LABEL","offer":true,"note":"offered: 2 tables agree: O, P"},' +
    '{"id":2,"op":"update","target":"DL_FIELDS_INFO N|B","prop":"DISPLAY_LABEL","old":"","new":"Why","checked":false,"blocked":"","choice":"N|B|DISPLAY_LABEL","offer":false,"note":"only shown: in O"},' +
    '{"id":3,"op":"update","target":"DL_FIELDS_INFO N|B","prop":"DISPLAY_LABEL","old":"","new":"Reason","checked":false,"blocked":"","choice":"N|B|DISPLAY_LABEL","offer":false,"note":"only shown: in P"}' +
    ']},"plan":"abc","applied":0,"backup":""}';
  NOTE_CELL = 4; // SubItems: target, property, old, new, note

function TDLV315SuggestDialogTest.Plan: TFsPlan;
var
  VError: string;
begin
  Assert.IsTrue(ParsePlan(OUTPUT, Result, VError), VError);
end;

procedure TDLV315SuggestDialogTest.D1_Parsed;
var
  VPlan: TFsPlan;
begin
  VPlan := Plan;
  Assert.AreEqual<Integer>(3, Length(VPlan.Changes));
  Assert.AreEqual<Integer>(0, VPlan.CheckedCount);
  Assert.AreEqual('offered: 2 tables agree: O, P', VPlan.Changes[0].Note);
  Assert.IsFalse(VPlan.Changes[0].ShownOnly);
  Assert.IsTrue(VPlan.Changes[1].ShownOnly);
  Assert.AreEqual('', VPlan.SelectFileText);
end;

procedure TDLV315SuggestDialogTest.D2_OneValuePerColumn;
var
  VPlan: TFsPlan;
begin
  VPlan := Plan;
  VPlan.SetChecked(0, True);
  VPlan.SetChecked(1, True);
  VPlan.SetChecked(2, True);
  Assert.AreEqual('# plan abc'#13#10'1'#13#10'3'#13#10, VPlan.SelectFileText);
  VPlan.SetChecked(2, False);
  Assert.AreEqual<Integer>(1, VPlan.CheckedCount);
end;

procedure TDLV315SuggestDialogTest.D3_CheckAll;
var
  VPlan: TFsPlan;
  VError: string;
begin
  VPlan := Plan;
  VPlan.SetAll(True);
  Assert.AreEqual('# plan abc'#13#10'1'#13#10, VPlan.SelectFileText);
  VPlan.SetChecked(1, True);
  VPlan.SetAll(False);
  Assert.AreEqual<Integer>(0, VPlan.CheckedCount);
  Assert.IsTrue(ParsePlan('{"changeSet":{"changes":[{"id":1,"op":"update","target":"a","prop":"p","checked":false,"blocked":""},' +
    '{"id":2,"op":"update","target":"a","prop":"p","checked":false,"blocked":""},{"id":3,"op":"update","target":"a","prop":"p","checked":true,"blocked":"no"}]}}',
    VPlan, VError), VError);
  VPlan.SetAll(True);
  Assert.AreEqual<Integer>(2, VPlan.CheckedCount, 'other plans: every change that is not blocked');
end;

procedure TDLV315SuggestDialogTest.D4_Form(pPpi: Integer);
var
  VForm: TFsChangesForm;
  VI: Integer;
  VApply: TButton;
begin
  VForm := TFsChangesForm.CreateFor('Suggest', Plan, pPpi);
  try
    VApply := nil;
    for VI := 0 to VForm.ComponentCount - 1 do
      if (VForm.Components[VI] is TButton) and (TButton(VForm.Components[VI]).Caption = 'Apply') then
        VApply := TButton(VForm.Components[VI]);
    Assert.IsNotNull(VApply, 'Apply');
    Assert.IsFalse(VApply.Enabled, 'nothing is chosen');
    Assert.AreEqual('only shown: in O', VForm.List.Items[1].SubItems[NOTE_CELL]);
    VForm.List.Items[1].Checked := True;
    VForm.List.OnItemChecked(VForm.List, VForm.List.Items[1]);
    VForm.List.Items[2].Checked := True;
    VForm.List.OnItemChecked(VForm.List, VForm.List.Items[2]);
    Assert.IsFalse(VForm.List.Items[1].Checked, 'the other value of the column');
    Assert.IsTrue(VApply.Enabled);
    Assert.AreEqual<Integer>(1, VForm.Plan.CheckedCount);
  finally
    VForm.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV315SuggestDialogTest);

end.
