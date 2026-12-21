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
/// <returns>True only when the user pressed Run; Cancel, Escape and the close box say False.</returns>
function ConfirmWrite(pOwner: TWinControl; const pCommand, pReason: string; out pAlways: Boolean): Boolean;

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

function ConfirmWrite(pOwner: TWinControl; const pCommand, pReason: string; out pAlways: Boolean): Boolean;
var
  Dialog: TForm;
  Intro, Reason: TStaticText;
  Command: TMemo;
  RunButton, CancelButton: TButton;
  Always: TCheckBox;
begin
  pAlways := False;
  Dialog := TForm.CreateNew(Application);
  try
    Dialog.Caption := 'Run a command that writes?';
    Dialog.BorderStyle := bsDialog;
    Dialog.Position := poOwnerFormCenter;
    Dialog.PopupParent := GetParentForm(pOwner);
    Dialog.ClientWidth := FORM_WIDTH;  // dl:ok control-fixed-bounds@4402 -- REVIEWED 2026-12-18 CONSOLELINT: one small code-built modal confirmation dialog, laid out from named pixel constants (no DFM); size and children are set together
    Dialog.ClientHeight := FORM_HEIGHT;  // dl:ok control-fixed-bounds@a99d -- REVIEWED 2026-12-18 CONSOLELINT: same code-built dialog size, set together with its children
    Dialog.Font.Name := 'Segoe UI';
    Intro := TStaticText.Create(Dialog);
    Intro.Parent := Dialog;
    Intro.Name := 'lblConfirmIntro';
    Intro.ShowAccelChar := False;
    Intro.Caption := 'This command changes files. Run?';
    Intro.SetBounds(MARGIN, MARGIN, FORM_WIDTH - 2 * MARGIN, Intro.Height);  // dl:ok control-fixed-bounds@6e71 -- REVIEWED 2026-12-18 CONSOLELINT: same code-built dialog layout from named constants
    Reason := TStaticText.Create(Dialog);  // dl:ok object-leak@f8d1 -- REVIEWED 2026-12-18 CONSOLELINT: owned by Dialog (component owner and parent); freed with the form
    Reason.Parent := Dialog;
    Reason.Name := 'lblConfirmReason';
    Reason.AutoSize := False;
    Reason.ShowAccelChar := False;
    Reason.Caption := pReason;
    Reason.SetBounds(MARGIN, MARGIN + Intro.Height + MARGIN div 2, FORM_WIDTH - 2 * MARGIN, REASON_HEIGHT);  // dl:ok control-fixed-bounds@e50d -- REVIEWED 2026-12-18 CONSOLELINT: same code-built dialog layout from named constants
    Command := TMemo.Create(Dialog);  // dl:ok object-leak@989c -- REVIEWED 2026-12-18 CONSOLELINT: owned by Dialog (component owner and parent); freed with the form
    Command.Parent := Dialog;
    Command.Name := 'edtConfirmCommand';
    Command.ReadOnly := True;
    Command.ScrollBars := ssVertical;
    Command.Font.Name := 'Consolas';
    Command.Text := pCommand;
    Command.SetBounds(MARGIN, COMMAND_TOP, FORM_WIDTH - 2 * MARGIN, COMMAND_HEIGHT);  // dl:ok control-fixed-bounds@cc90 -- REVIEWED 2026-12-18 CONSOLELINT: same code-built dialog layout from named constants
    CancelButton := TButton.Create(Dialog);
    CancelButton.Parent := Dialog;
    CancelButton.Name := 'btnConfirmCancel';
    CancelButton.Caption := 'Cancel';
    CancelButton.ModalResult := mrCancel;
    CancelButton.Default := True;
    CancelButton.Cancel := True;
    CancelButton.SetBounds(FORM_WIDTH - MARGIN - BUTTON_WIDTH, FORM_HEIGHT - MARGIN - BUTTON_HEIGHT, BUTTON_WIDTH, BUTTON_HEIGHT);  // dl:ok control-fixed-bounds@300f -- REVIEWED 2026-12-18 CONSOLELINT: same code-built dialog layout from named constants
    RunButton := TButton.Create(Dialog);
    RunButton.Parent := Dialog;
    RunButton.Name := 'btnConfirmRun';
    RunButton.Caption := 'Run';
    RunButton.ModalResult := mrOk;
    RunButton.SetBounds(CancelButton.Left - MARGIN - BUTTON_WIDTH, CancelButton.Top, BUTTON_WIDTH, BUTTON_HEIGHT);  // dl:ok control-fixed-bounds@3c9a -- REVIEWED 2026-12-18 CONSOLELINT: same code-built dialog layout from named constants
    Always := TCheckBox.Create(Dialog);  // dl:ok object-leak@6088 -- REVIEWED 2026-12-20 R22: owned by Dialog (component owner and parent); freed with the form
    Always.Parent := Dialog;
    Always.Name := 'chkConfirmAlways';
    Always.Caption := 'Always run without asking';
    Always.SetBounds(MARGIN, CancelButton.Top, RunButton.Left - 2 * MARGIN, BUTTON_HEIGHT);  // dl:ok control-fixed-bounds@b8c7 -- REVIEWED 2026-12-20 R22: same code-built dialog layout from named constants
    Dialog.ActiveControl := CancelButton;
    MarkTree(Dialog);
    Result := Dialog.ShowModal = mrOk;
    pAlways := Result and Always.Checked;
  finally
    Dialog.Free;
  end;
end;

end.