unit DRagLint.Console.Confirm;

/// <summary>The question before a command that writes: it shows the exact command line and why it counts as writing.</summary>
/// <remarks>VCL, main thread only. The default button, and the Escape key, is Cancel: Enter alone never runs a writing
/// command. Which commands ask is DATA: DRagLint.Console.Writes.</remarks>

interface

uses
  Vcl.Controls;

/// <summary>Asks whether a writing command may run.</summary>
/// <param name="pOwner">A control of the window the question belongs to.</param>
/// <param name="pCommand">The command line as it will run.</param>
/// <param name="pReason">What makes it writing (a row of the write table).</param>
/// <returns>True only when the user pressed Run; Cancel, Escape and the close box say False.</returns>
function ConfirmWrite(pOwner: TWinControl; const pCommand, pReason: string): Boolean;

implementation

uses
  System.Classes,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.Graphics,
  DRagLint.Console.Ui;

const
  FORM_WIDTH = 560;
  FORM_HEIGHT = 230;
  MARGIN = 12;
  BUTTON_WIDTH = 92;
  BUTTON_HEIGHT = 27;
  REASON_HEIGHT = 36;
  COMMAND_TOP = 86;
  COMMAND_HEIGHT = 64;

function ConfirmWrite(pOwner: TWinControl; const pCommand, pReason: string): Boolean;
var
  Dialog: TForm;
  Intro, Reason: TStaticText;
  Command: TMemo;
  RunButton, CancelButton: TButton;
begin
  Dialog := TForm.CreateNew(Application);
  try
    Dialog.Caption := 'Run a command that writes?';
    Dialog.BorderStyle := bsDialog;
    Dialog.Position := poOwnerFormCenter;
    Dialog.PopupParent := GetParentForm(pOwner);
    Dialog.ClientWidth := FORM_WIDTH;
    Dialog.ClientHeight := FORM_HEIGHT;
    Dialog.Font.Name := 'Segoe UI';
    Intro := TStaticText.Create(Dialog);
    Intro.Parent := Dialog;
    Intro.Name := 'lblConfirmIntro';
    Intro.ShowAccelChar := False;
    Intro.Caption := 'This command changes files or settings. It will run exactly as shown:';
    Intro.SetBounds(MARGIN, MARGIN, FORM_WIDTH - 2 * MARGIN, Intro.Height);
    Reason := TStaticText.Create(Dialog);
    Reason.Parent := Dialog;
    Reason.Name := 'lblConfirmReason';
    Reason.AutoSize := False;
    Reason.ShowAccelChar := False;
    Reason.Caption := pReason;
    Reason.SetBounds(MARGIN, MARGIN + Intro.Height + MARGIN div 2, FORM_WIDTH - 2 * MARGIN, REASON_HEIGHT);
    Command := TMemo.Create(Dialog);
    Command.Parent := Dialog;
    Command.Name := 'edtConfirmCommand';
    Command.ReadOnly := True;
    Command.ScrollBars := ssVertical;
    Command.Font.Name := 'Consolas';
    Command.Text := pCommand;
    Command.SetBounds(MARGIN, COMMAND_TOP, FORM_WIDTH - 2 * MARGIN, COMMAND_HEIGHT);
    CancelButton := TButton.Create(Dialog);
    CancelButton.Parent := Dialog;
    CancelButton.Name := 'btnConfirmCancel';
    CancelButton.Caption := 'Cancel';
    CancelButton.ModalResult := mrCancel;
    CancelButton.Default := True;
    CancelButton.Cancel := True;
    CancelButton.SetBounds(FORM_WIDTH - MARGIN - BUTTON_WIDTH, FORM_HEIGHT - MARGIN - BUTTON_HEIGHT, BUTTON_WIDTH, BUTTON_HEIGHT);
    RunButton := TButton.Create(Dialog);
    RunButton.Parent := Dialog;
    RunButton.Name := 'btnConfirmRun';
    RunButton.Caption := '&Run it';
    RunButton.ModalResult := mrOk;
    RunButton.SetBounds(CancelButton.Left - MARGIN - BUTTON_WIDTH, CancelButton.Top, BUTTON_WIDTH, BUTTON_HEIGHT);
    Dialog.ActiveControl := CancelButton;
    MarkTree(Dialog);
    Result := Dialog.ShowModal = mrOk;
  finally
    Dialog.Free;
  end;
end;

end.