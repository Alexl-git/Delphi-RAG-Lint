unit DRagLint.Console.Confirm;

/// <summary>The question before a command that writes: "This command changes files. Run?", the exact command line, why
/// it counts as writing, buttons Run / Cancel and a box "Always run without asking".</summary>
/// <remarks>VCL, main thread only. The default button, and the Escape key, is Cancel: Enter alone never runs a writing
/// command. Which commands ask is DATA: DRagLint.Console.Writes.</remarks>

interface

uses
  Vcl.Controls;

/// <summary>Asks whether a writing command may run.</summary>
/// <param name="pOwner">A control of the window the question belongs to.</param>
/// <param name="pCommand">The command line as it will run.</param>
/// <param name="pReason">What makes it writing (a row of the write table).</param>
/// <param name="pAlways">True when the box "Always run without asking" was ticked AND the user pressed Run; the caller
/// stores that permanent yes. Always False after Cancel.</param>
/// <param name="pOfferAlways">False hides the box: for a write that is asked about every time.</param>
/// <returns>True only when the user pressed Run; Cancel, Escape and the close box say False.</returns>
function ConfirmWrite(pOwner: TWinControl; const pCommand, pReason: string; out pAlways: Boolean; pOfferAlways: Boolean = True): Boolean;

implementation

uses
  System.Classes,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.Graphics,
  DRagLint.Console.Ui,
  DragLint.Plugin.WindowFit,
  DRagLint.UI.Theme;

const
  FORM_WIDTH = 560;
  FORM_HEIGHT = 230;
  MARGIN = 12;
  BUTTON_WIDTH = 92;
  BUTTON_HEIGHT = 27;
  LINE_HEIGHT = 18;
  REASON_HEIGHT = 36;
  COMMAND_TOP = 86;
  COMMAND_HEIGHT = 64;

function ConfirmWrite(pOwner: TWinControl; const pCommand, pReason: string; out pAlways: Boolean; pOfferAlways: Boolean): Boolean;
var
  Dialog: TForm;
  Intro, Reason: TStaticText;
  Command: TMemo;
  RunButton, CancelButton: TButton;
  Always: TCheckBox;
begin
  pAlways := False;
  Dialog := TForm.CreateScaledNew(Application, 0);
  try
    Dialog.Caption := 'Run a command that writes?';
    Dialog.BorderStyle := bsDialog;
    Dialog.Position := poOwnerFormCenter;
    Dialog.PopupParent := GetParentForm(pOwner);
    TDLTheme.ApplyToForm(Dialog);
    Dialog.ClientWidth := ScaleToFont(Dialog, FORM_WIDTH);
    Dialog.ClientHeight := ScaleToFont(Dialog, FORM_HEIGHT);
    Intro := TStaticText.Create(Dialog);
    Intro.Parent := Dialog;
    Intro.Name := 'lblConfirmIntro';
    Intro.ShowAccelChar := False;
    Intro.Caption := 'This command changes files. Run?';
    PlaceAt(Intro, MARGIN, MARGIN, FORM_WIDTH - 2 * MARGIN, LINE_HEIGHT);
    Reason := TStaticText.Create(Dialog);
    Reason.Parent := Dialog;
    Reason.Name := 'lblConfirmReason';
    Reason.AutoSize := False;
    Reason.ShowAccelChar := False;
    Reason.Caption := pReason;
    PlaceAt(Reason, MARGIN, MARGIN + LINE_HEIGHT + MARGIN div 2, FORM_WIDTH - 2 * MARGIN, REASON_HEIGHT);
    Command := TMemo.Create(Dialog);
    Command.Parent := Dialog;
    Command.Name := 'edtConfirmCommand';
    Command.ReadOnly := True;
    Command.ScrollBars := ssVertical;
    Command.ParentFont := False;
    TDLTheme.ApplyCodeFont(Command.Font, Command.CurrentPPI);
    Command.Text := pCommand;
    PlaceAt(Command, MARGIN, COMMAND_TOP, FORM_WIDTH - 2 * MARGIN, COMMAND_HEIGHT);
    CancelButton := TButton.Create(Dialog);
    CancelButton.Parent := Dialog;
    CancelButton.Name := 'btnConfirmCancel';
    CancelButton.Caption := 'Cancel';
    CancelButton.ModalResult := mrCancel;
    CancelButton.Default := True;
    CancelButton.Cancel := True;
    PlaceAt(CancelButton, FORM_WIDTH - MARGIN - BUTTON_WIDTH, FORM_HEIGHT - MARGIN - BUTTON_HEIGHT, BUTTON_WIDTH, BUTTON_HEIGHT);
    RunButton := TButton.Create(Dialog);
    RunButton.Parent := Dialog;
    RunButton.Name := 'btnConfirmRun';
    RunButton.Caption := 'Run';
    RunButton.ModalResult := mrOk;
    PlaceAt(RunButton, FORM_WIDTH - 2 * (MARGIN + BUTTON_WIDTH), FORM_HEIGHT - MARGIN - BUTTON_HEIGHT, BUTTON_WIDTH, BUTTON_HEIGHT);
    Always := TCheckBox.Create(Dialog);
    Always.Parent := Dialog;
    Always.Name := 'chkConfirmAlways';
    Always.Caption := 'Always run without asking';
    Always.Visible := pOfferAlways;
    PlaceAt(Always, MARGIN, FORM_HEIGHT - MARGIN - BUTTON_HEIGHT, FORM_WIDTH - 2 * (MARGIN + BUTTON_WIDTH) - 2 * MARGIN, BUTTON_HEIGHT);
    Dialog.ActiveControl := CancelButton;
    MarkTree(Dialog);
    Result := Dialog.ShowModal = mrOk;
    pAlways := Result and Always.Checked;
  finally
    Dialog.Free;
  end;
end;

end.