unit DragLint.Plugin.ThemeHook;

{ IDETHEME25 (2.5): the ToolsAPI-free half of IDE theming.

  Many plugin units are linked into test programs that cannot see ToolsAPI /
  designide (RefactorDialog, ReportProgress, SignatureForm, GridPropDiff.Form,
  ...). They still create windows the user sees inside a light or dark IDE, so
  they theme through THIS unit: DragLint.Plugin.Theme (ToolsAPI) installs the
  real themer at initialization; in a test program nothing is installed and every
  call here is a no-op that leaves the VCL defaults.

  The message helpers exist because VCL's MessageDlg / ShowMessage show the
  native Windows task dialog (never dark) and InputQuery builds a private form
  class no caller can reach; IdeMessageDlg / IdeShowMessage / IdeInputQuery build
  a VCL form, theme it, then show it modally. }

interface

uses
  System.Classes
  , System.UITypes
  , Vcl.Forms
  , Vcl.Graphics
  ;

type
  /// <summary>Gives a form the colours of the IDE (DragLint.Plugin.Theme.ApplyIdeTheme).</summary>
  TFormThemer = procedure(AForm: TCustomForm; AFormClass: TCustomFormClass);
  /// <summary>Maps a system colour through the IDE theme (DragLint.Plugin.Theme.ThemedColor).</summary>
  TColorThemer = function(ASystemColor: TColor): TColor;
  /// <summary>Answers a font of the IDE: name and size in points.</summary>
  TFontQuery = function(out AName: string; out ASize: Integer): Boolean;

  /// <summary>The ToolsAPI side of theming, installed by DragLint.Plugin.Theme.</summary>
  TThemeHooks = record
    /// <summary>Applies colours, style hooks and the UI font to a form.</summary>
    Form: TFormThemer;
    /// <summary>Maps a system colour through the IDE theme.</summary>
    Color: TColorThemer;
    /// <summary>The IDE user-interface font (Tools > Options > User Interface).</summary>
    UiFont: TFontQuery;
    /// <summary>The code editor font (Tools > Options > Editor).</summary>
    CodeFont: TFontQuery;
  end;

/// <summary>Installs the themers every call in this unit forwards to.</summary>
/// <param name="pHooks">The hooks; Default(TThemeHooks) uninstalls.</param>
/// <remarks>Called by DragLint.Plugin.Theme at initialization (empty hooks at finalization). Main thread only.</remarks>
procedure SetThemeHooks(const pHooks: TThemeHooks);

/// <summary>Gives a font the IDE user-interface font name and size.</summary>
/// <param name="AFont">The font to change (a form's Font, or Screen.MessageFont).</param>
/// <param name="pPPI">Pixels per inch the font is drawn at (the control's CurrentPPI): the size is set as
/// a Height at that PPI, so the form's own DPI scaling is not applied twice.</param>
/// <returns>True when an IDE font was known and applied; False leaves AFont unchanged.</returns>
function ThemeUiFont(AFont: TFont; pPPI: Integer): Boolean;

/// <summary>Gives a font the IDE code editor font name and size, for panes that show source code.</summary>
/// <param name="AFont">The font to change.</param>
/// <param name="pPPI">Pixels per inch the font is drawn at (the control's CurrentPPI).</param>
/// <returns>True when an editor font was known and applied; False leaves AFont unchanged.</returns>
function ThemeCodeFont(AFont: TFont; pPPI: Integer): Boolean;

/// <summary>Applies the IDE theme to a form when a themer is installed.</summary>
/// <param name="AForm">The form to theme; nil is ignored.</param>
/// <param name="AFormClass">The form's class, registered with the IDE theme engine.</param>
/// <remarks>No-op outside the IDE (no themer installed). Main thread only.</remarks>
procedure ThemeForm(AForm: TCustomForm; AFormClass: TCustomFormClass);

/// <summary>Maps a system colour through the IDE theme.</summary>
/// <param name="ASystemColor">A system colour constant such as clInfoBk.</param>
/// <returns>The themed colour, or ASystemColor when no themer is installed.</returns>
function ThemeColor(ASystemColor: TColor): TColor;

/// <summary>Themed replacement for Vcl.Dialogs.MessageDlg.</summary>
/// <param name="pMsg">Message text.</param>
/// <param name="pType">Dialog type (icon and caption).</param>
/// <param name="pButtons">Buttons to show.</param>
/// <param name="pHelpCtx">Help context; 0 for none.</param>
/// <returns>The modal result of the button pressed (mrYes, mrNo, ...).</returns>
function IdeMessageDlg(const pMsg: string; pType: TMsgDlgType; pButtons: TMsgDlgButtons; pHelpCtx: Longint): Integer; overload;

/// <summary>Themed replacement for Vcl.Dialogs.MessageDlg with a default button.</summary>
/// <param name="pMsg">Message text.</param>
/// <param name="pType">Dialog type (icon and caption).</param>
/// <param name="pButtons">Buttons to show.</param>
/// <param name="pHelpCtx">Help context; 0 for none.</param>
/// <param name="pDefault">The button that has the focus.</param>
/// <returns>The modal result of the button pressed.</returns>
function IdeMessageDlg(const pMsg: string; pType: TMsgDlgType; pButtons: TMsgDlgButtons; pHelpCtx: Longint;
  pDefault: TMsgDlgBtn): Integer; overload;

/// <summary>Themed replacement for Vcl.Dialogs.ShowMessage.</summary>
/// <param name="pMsg">Message text.</param>
procedure IdeShowMessage(const pMsg: string);

/// <summary>Themed replacement for the one-prompt Vcl.Dialogs.InputQuery.</summary>
/// <param name="pCaption">Window caption.</param>
/// <param name="pPrompt">Label text; a leading #31 masks the edit (password character), as in VCL.</param>
/// <param name="pValue">In: the initial text. Out: the entered text when the result is True.</param>
/// <returns>True when the user pressed OK.</returns>
function IdeInputQuery(const pCaption, pPrompt: string; var pValue: string): Boolean;

/// <summary>Themed replacement for Vcl.Dialogs.InputBox.</summary>
/// <param name="pCaption">Window caption.</param>
/// <param name="pPrompt">Label text.</param>
/// <param name="pDefault">Initial text, also the result on Cancel.</param>
/// <returns>The entered text, or pDefault on Cancel.</returns>
function IdeInputBox(const pCaption, pPrompt, pDefault: string): string;

implementation

uses
  System.SysUtils
  , Winapi.Windows
  , Vcl.Controls
  , Vcl.StdCtrls
  , Vcl.Dialogs
  ;

const
  INPUT_WIDTH  = 420;
  INPUT_MARGIN = 12;
  BUTTON_WIDTH = 80;
  BUTTON_GAP   = 8;
  MASK_PREFIX  = #31;
  MASK_CHAR    = '*';
  POINTS_PER_INCH = 72;

var
  GHooks: TThemeHooks;

procedure SetThemeHooks(const pHooks: TThemeHooks);
begin
  GHooks:= pHooks;
end;

procedure ThemeForm(AForm: TCustomForm; AFormClass: TCustomFormClass);
begin
  if (AForm <> nil) and Assigned(GHooks.Form) then GHooks.Form(AForm, AFormClass);
end;

function ThemeColor(ASystemColor: TColor): TColor;
begin
  Result:= if Assigned(GHooks.Color) then GHooks.Color(ASystemColor) else ASystemColor;
end;

function SetFontFrom(pQuery: TFontQuery; AFont: TFont; pPPI: Integer): Boolean;
var
  Name: string;
  Size: Integer;
begin
  Result:= (AFont <> nil) and Assigned(pQuery) and pQuery(Name, Size);
  if not Result then Exit;
  AFont.Name:= Name;
  AFont.Height:= -MulDiv(Size, if pPPI > 0 then pPPI else Screen.PixelsPerInch, POINTS_PER_INCH);
end;

function ThemeUiFont(AFont: TFont; pPPI: Integer): Boolean;
begin
  Result:= SetFontFrom(GHooks.UiFont, AFont, pPPI);
end;

function ThemeCodeFont(AFont: TFont; pPPI: Integer): Boolean;
begin
  Result:= SetFontFrom(GHooks.CodeFont, AFont, pPPI);
end;

{ CreateMessageDialog lays the dialog out with Screen.MessageFont, so the IDE UI
  font goes in BEFORE the layout (and the shared screen font is put back after). }
function CreateThemedMessageDialog(const pMsg: string; pType: TMsgDlgType; pButtons: TMsgDlgButtons;
  pDefault: TMsgDlgBtn; pHasDefault: Boolean): TForm;
var
  Saved: TFont;
begin
  Saved:= TFont.Create;
  try
    Saved.Assign(Screen.MessageFont);
    try
      ThemeUiFont(Screen.MessageFont, Screen.PixelsPerInch);
      Result:= if pHasDefault then CreateMessageDialog(pMsg, pType, pButtons, pDefault)
        else CreateMessageDialog(pMsg, pType, pButtons);
    finally
      Screen.MessageFont:= Saved;
    end;
  finally
    Saved.Free;
  end;
end;

function ShowThemedModal(pDlg: TForm; pHelpCtx: Longint): Integer;
begin
  pDlg.HelpContext:= pHelpCtx;
  pDlg.Position:= poScreenCenter;
  ThemeForm(pDlg, TCustomFormClass(pDlg.ClassType));
  Result:= pDlg.ShowModal;
end;

function IdeMessageDlg(const pMsg: string; pType: TMsgDlgType; pButtons: TMsgDlgButtons; pHelpCtx: Longint): Integer;
var
  Dlg: TForm;
begin
  Dlg:= CreateThemedMessageDialog(pMsg, pType, pButtons, mbOK, False);
  try
    Result:= ShowThemedModal(Dlg, pHelpCtx);
  finally
    Dlg.Free;
  end;
end;

function IdeMessageDlg(const pMsg: string; pType: TMsgDlgType; pButtons: TMsgDlgButtons; pHelpCtx: Longint;
  pDefault: TMsgDlgBtn): Integer;
var
  Dlg: TForm;
begin
  Dlg:= CreateThemedMessageDialog(pMsg, pType, pButtons, pDefault, True);
  try
    Result:= ShowThemedModal(Dlg, pHelpCtx);
  finally
    Dlg.Free;
  end;
end;

procedure IdeShowMessage(const pMsg: string);
begin
  IdeMessageDlg(pMsg, mtCustom, [mbOK], 0);
end;

function IdeInputQuery(const pCaption, pPrompt: string; var pValue: string): Boolean;
var
  Dlg   : TForm;
  Prompt: TLabel;
  Edit  : TEdit;
  Ok    : TButton;
  Cancel: TButton;
  Masked: Boolean;
begin
  Masked:= pPrompt.StartsWith(MASK_PREFIX);
  Dlg:= TForm.CreateNew(nil);
  try
    Dlg.Caption:= pCaption;
    Dlg.BorderStyle:= bsDialog;
    Dlg.Position:= poScreenCenter;
    Dlg.ClientWidth:= Dlg.ScaleValue(INPUT_WIDTH);
    ThemeUiFont(Dlg.Font, Dlg.CurrentPPI); { before the layout: the label and edit size from it }
    Prompt:= TLabel.Create(Dlg);
    Prompt.Parent:= Dlg;
    Prompt.Left:= Dlg.ScaleValue(INPUT_MARGIN);
    Prompt.Top:= Dlg.ScaleValue(INPUT_MARGIN);
    Prompt.Width:= Dlg.ClientWidth - (2 * Dlg.ScaleValue(INPUT_MARGIN));
    Prompt.WordWrap:= True;
    Prompt.AutoSize:= True;
    Prompt.Caption:= if Masked then pPrompt.Substring(1) else pPrompt;
    Edit:= TEdit.Create(Dlg);
    Edit.Parent:= Dlg;
    Edit.Left:= Prompt.Left;
    Edit.Top:= Prompt.Top + Prompt.Height + Dlg.ScaleValue(BUTTON_GAP);
    Edit.Width:= Prompt.Width;
    Edit.Text:= pValue;
    if Masked then Edit.PasswordChar:= MASK_CHAR;
    Cancel:= TButton.Create(Dlg);
    Cancel.Parent:= Dlg;
    Cancel.Caption:= 'Cancel';
    Cancel.ModalResult:= mrCancel;
    Cancel.Cancel:= True;
    Cancel.Width:= Dlg.ScaleValue(BUTTON_WIDTH);
    Cancel.Left:= Edit.Left + Edit.Width - Cancel.Width;
    Cancel.Top:= Edit.Top + Edit.Height + Dlg.ScaleValue(INPUT_MARGIN);
    Ok:= TButton.Create(Dlg);
    Ok.Parent:= Dlg;
    Ok.Caption:= 'OK';
    Ok.ModalResult:= mrOk;
    Ok.Default:= True;
    Ok.Width:= Cancel.Width;
    Ok.Left:= Cancel.Left - Ok.Width - Dlg.ScaleValue(BUTTON_GAP);
    Ok.Top:= Cancel.Top;
    Dlg.ClientHeight:= Cancel.Top + Cancel.Height + Dlg.ScaleValue(INPUT_MARGIN);
    Dlg.ActiveControl:= Edit;
    ThemeForm(Dlg, TForm);
    Result:= Dlg.ShowModal = mrOk;
    if Result then pValue:= Edit.Text;
  finally
    Dlg.Free;
  end;
end;

function IdeInputBox(const pCaption, pPrompt, pDefault: string): string;
begin
  Result:= pDefault;
  if not IdeInputQuery(pCaption, pPrompt, Result) then Result:= pDefault;
end;

end.
