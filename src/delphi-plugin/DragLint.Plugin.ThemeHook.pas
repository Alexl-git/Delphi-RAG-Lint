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
  , System.Types
  , System.UITypes
  , Vcl.Forms
  , Vcl.Graphics
  , Vcl.StdCtrls
  ;

type
  /// <summary>Gives a form the colours of the IDE (DragLint.Plugin.Theme.ApplyIdeTheme).</summary>
  TFormThemer = procedure(AForm: TCustomForm; AFormClass: TCustomFormClass);
  /// <summary>Maps a system colour through the IDE theme (DragLint.Plugin.Theme.ThemedColor).</summary>
  TColorThemer = function(ASystemColor: TColor): TColor;
  /// <summary>Answers a font of the IDE: name and size in points.</summary>
  TFontQuery = function(out AName: string; out ASize: Integer): Boolean;
  /// <summary>Answers whether the IDE runs a dark theme.</summary>
  TDarkQuery = function: Boolean;

  /// <summary>The ToolsAPI side of theming, installed by DragLint.Plugin.Theme.</summary>
  TThemeHooks = record
    /// <summary>Applies colours, style hooks and the UI font to a form.</summary>
    Form: TFormThemer;
    /// <summary>Maps a system colour through the IDE theme.</summary>
    Color: TColorThemer;
    /// <summary>Adjusts a status colour (clRed, clMaroon, ...) until it is readable on the themed background.</summary>
    Status: TColorThemer;
    /// <summary>The IDE user-interface font (Tools > Options > User Interface).</summary>
    UiFont: TFontQuery;
    /// <summary>The code editor font (Tools > Options > Editor).</summary>
    CodeFont: TFontQuery;
    /// <summary>True when the IDE theme is dark (DragLint.Plugin.Theme.IsDarkTheme).</summary>
    Dark: TDarkQuery;
  end;

/// <summary>Installs the themers every call in this unit forwards to.</summary>
/// <param name="pHooks">The hooks; Default(TThemeHooks) uninstalls.</param>
/// <remarks>Called by DragLint.Plugin.Theme at initialization (empty hooks at finalization). Main thread only.</remarks>
procedure SetThemeHooks(const pHooks: TThemeHooks);

/// <summary>Gives a font the IDE user-interface font name and size.</summary>
/// <param name="AFont">The font to change (a form's Font, or Screen.MessageFont).</param>
/// <param name="pPPI">Pixels per inch the font is drawn at (the control's CurrentPPI): the size is set as
/// a Height at that PPI, so the form's own DPI scaling is not applied twice.</param>
/// <remarks>No IDE font known (outside the IDE): AFont is left unchanged.</remarks>
procedure ThemeUiFont(AFont: TFont; pPPI: Integer);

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

/// <summary>A status colour readable on the themed background (DragLint.Plugin.Theme.ThemedStatusColor).</summary>
/// <param name="ABase">The intended colour, e.g. clMaroon for a warning.</param>
/// <returns>ABase adjusted for contrast, or ABase when no themer is installed.</returns>
function ThemeStatusColor(ABase: TColor): TColor;

type
  /// <summary>A label in the warning colour of the theme.</summary>
  /// <remarks>The IDE themes an Options page after it is built: every label then gets the plain text colour, and the style draws
  /// it. So this one picks its colour when it draws, and draws itself. Its Font.Color and its Ellipsis are not used.</remarks>
  TWarningLabel = class(TLabel)
  protected
    /// <summary>Draws or measures the text.</summary>
    /// <param name="Rect">The room; with DT_CALCRECT in Flags it gets the size of the text.</param>
    /// <param name="Flags">DrawText flags.</param>
    procedure DoDrawText(var Rect: TRect; Flags: Longint); override;
  end;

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

/// <summary>Themed replacement for a command-link TTaskDialog: one button per choice, each with a hint line.</summary>
/// <param name="pCaption">Window caption.</param>
/// <param name="pTitle">Bold first line.</param>
/// <param name="pText">Explanation under the title.</param>
/// <param name="pChoices">Button captions, in order.</param>
/// <param name="pHints">One hint per choice (same length as pChoices; missing entries show none).</param>
/// <returns>The 0-based index of the choice pressed, or -1 on Cancel / Esc.</returns>
function IdeChoiceDlg(const pCaption, pTitle, pText: string; const pChoices, pHints: array of string): Integer;

/// <summary>An empty dialog window for the resolution of its screen, with the IDE font, centred, not themed yet.</summary>
/// <param name="pOwner">The owner; nil = the caller frees it.</param>
/// <param name="pCaption">Window caption.</param>
/// <param name="pStyle">bsDialog or bsSizeable; set here because a later change alters the client size.</param>
/// <param name="pWidth">Client width in pixels at 96 dpi.</param>
/// <param name="pHeight">Client height in pixels at 96 dpi; 0 = the caller sets ClientHeight after the layout.</param>
/// <param name="pPPI">Pixels per inch to lay out for; 0 = the screen's.</param>
/// <returns>The form. Every measure put on it goes through its ScaleValue; call ThemeForm once the controls exist.</returns>
/// <remarks>Uses CreateScaledNew: a form built with CreateNew stays at 96 dpi for good, where ScaleValue changes nothing, while
/// ThemeForm gives it the IDE font at the resolution of the screen. Main thread only.</remarks>
function NewScaledDialog(pOwner: TComponent; const pCaption: string; pStyle: TFormBorderStyle; pWidth, pHeight: Integer;
  pPPI: Integer = 0): TForm;

/// <summary>Builds the window of IdeInputQuery, themed, without showing it.</summary>
/// <param name="pCaption">Window caption.</param>
/// <param name="pPrompt">Label text; a leading #31 masks the edit.</param>
/// <param name="pValue">The initial text.</param>
/// <param name="pPPI">Pixels per inch to lay out for; 0 = the screen's.</param>
/// <returns>The dialog; its ActiveControl is the TEdit. The caller frees it.</returns>
/// <remarks>Every control lies inside the client area and the edit fills its width, whatever the length of the prompt. Public
/// so that a test can lay it out at several resolutions. Main thread only.</remarks>
function BuildInputDialog(const pCaption, pPrompt, pValue: string; pPPI: Integer = 0): TForm;  // dl:ok unused-public-symbol -- REVIEWED 2026-12-24 IDEFIX27: public for the layout tests (area v270idefix27)

/// <summary>Builds the window of IdeChoiceDlg, themed, without showing it.</summary>
/// <param name="pCaption">Window caption.</param>
/// <param name="pTitle">Bold first line.</param>
/// <param name="pText">Explanation under the title.</param>
/// <param name="pChoices">Button captions, in order.</param>
/// <param name="pHints">One hint per choice; missing entries show none.</param>
/// <param name="pPPI">Pixels per inch to lay out for; 0 = the screen's.</param>
/// <returns>The dialog. The caller frees it.</returns>
/// <remarks>Every control lies inside the client area; the texts use its full width. Main thread only.</remarks>
function BuildChoiceDialog(const pCaption, pTitle, pText: string; const pChoices, pHints: array of string; pPPI: Integer = 0): TForm;  // dl:ok unused-public-symbol -- REVIEWED 2026-12-24 IDEFIX27: public for the layout tests (area v270idefix27)

/// <summary>The command-line switches that hand the IDE theme, UI font and editor font to a GUI exe the plugin starts.</summary>
/// <returns>' --theme light|dark --ui-font "NAME,SIZE" --code-font "NAME,SIZE"' (each part only when known), or ''
/// outside the IDE (no hooks installed).</returns>
/// <remarks>The switches of lane EXETHEME25 (src\common\DRagLint.UI.Theme.pas), understood by drag-lint-view.exe,
/// dl-console.exe, drag-lint-config.exe, ConvRulesEditor.exe, dl-field-repo.exe and dl-project-setup.exe. Sizes are
/// points. A double quote in a font name is dropped so the argument stays one argument.</remarks>
function ThemeLaunchArgs: string;

implementation

uses
  System.SysUtils
  , System.Math
  , Winapi.Windows
  , Vcl.Controls
  , Vcl.Dialogs
  ;

const
  INPUT_WIDTH  = 420;
  BUTTON_HEIGHT = 25;
  INPUT_MARGIN = 12;
  BUTTON_WIDTH = 80;
  BUTTON_GAP   = 8;
  MASK_PREFIX  = #31;
  MASK_CHAR    = '*';
  POINTS_PER_INCH = 72;
  { modal results of IdeChoiceDlg's buttons: above every mrXxx constant }
  CHOICE_RESULT_BASE = 100;

var
  GHooks: TThemeHooks;

procedure SetThemeHooks(const pHooks: TThemeHooks);
begin
  GHooks:= pHooks;
end;

procedure ThemeForm(AForm: TCustomForm; AFormClass: TCustomFormClass);
begin
  if Assigned(AForm) and Assigned(GHooks.Form) then GHooks.Form(AForm, AFormClass);
end;

function ThemeColor(ASystemColor: TColor): TColor;
begin
  Result:= if Assigned(GHooks.Color) then GHooks.Color(ASystemColor) else ASystemColor;
end;

function ThemeStatusColor(ABase: TColor): TColor;
begin
  Result:= if Assigned(GHooks.Status) then GHooks.Status(ABase) else ABase;
end;

procedure TWarningLabel.DoDrawText(var Rect: TRect; Flags: Longint);
begin
  Canvas.Font:= Font;
  Canvas.Font.Color:= ThemeStatusColor(clMaroon);
  DrawText(Canvas.Handle, GetLabelText, -1, Rect, DrawTextBiDiModeFlags(Flags));
end;

function SetFontFrom(pQuery: TFontQuery; AFont: TFont; pPPI: Integer): Boolean;
var
  Name: string;
  Size: Integer;
begin
  Result:= Assigned(AFont) and Assigned(pQuery) and pQuery(Name, Size);
  if not Result then Exit;
  AFont.Name:= Name;
  AFont.Height:= -MulDiv(Size, if pPPI > 0 then pPPI else Screen.PixelsPerInch, POINTS_PER_INCH);
end;

procedure ThemeUiFont(AFont: TFont; pPPI: Integer);
begin
  if not SetFontFrom(GHooks.UiFont, AFont, pPPI) then Exit; { no IDE font: the VCL default stays }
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
  IdeMessageDlg(pMsg, mtCustom, [mbOK], 0);  // dl:ok function-result-ignored@924a -- REVIEWED 2026-12-23 IDETHEME25: an OK-only box has no answer to read
end;

function InnerWidth(pDlg: TForm): Integer;
begin
  Result:= pDlg.ClientWidth - (2 * pDlg.ScaleValue(INPUT_MARGIN));
end;

{ A wrapped text over the full inner width of the dialog at pTop; pTop moves below it. An auto-sizing TLabel that wraps while its
  caption is empty shrinks to one blank, and the caption set later then wraps after every word (2.6.0: a target prompt 55 px
  wide, with the edit and the buttons placed from that width). So: caption first, measure once, then stop auto-sizing. A word
  longer than the line (a qualified name) widens the dialog, up to the screen. }
function AddWrapLabel(pDlg: TForm; const pText: string; var pTop: Integer; pStyle: TFontStyles): TLabel;
begin
  Result:= TLabel.Create(pDlg);
  Result.Parent:= pDlg;
  Result.AutoSize:= False;
  Result.WordWrap:= True;
  Result.Font.Style:= pStyle;
  Result.Caption:= pText;
  Result.Left:= pDlg.ScaleValue(INPUT_MARGIN);
  Result.Top:= pTop;
  Result.Width:= InnerWidth(pDlg);
  Result.AutoSize:= True;
  Result.AutoSize:= False;
  if Result.Width > InnerWidth(pDlg) then
    pDlg.ClientWidth:= Min(Result.Width + (2 * pDlg.ScaleValue(INPUT_MARGIN)), Max(pDlg.ClientWidth, Screen.WorkAreaWidth));
  Result.Width:= InnerWidth(pDlg);
  pTop:= Result.Top + Result.Height + pDlg.ScaleValue(BUTTON_GAP);
end;

{ The font goes in first: every control sizes from it. }
function NewScaledDialog(pOwner: TComponent; const pCaption: string; pStyle: TFormBorderStyle; pWidth, pHeight: Integer;
  pPPI: Integer): TForm;
begin
  Result:= TForm.CreateScaledNew(pOwner, pPPI); // theme-ok: the callers theme the form once its controls exist
  Result.Caption:= pCaption;
  Result.BorderStyle:= pStyle;
  Result.Position:= poScreenCenter;
  ThemeUiFont(Result.Font, if pPPI > 0 then pPPI else Result.CurrentPPI);
  Result.ClientWidth:= Result.ScaleValue(pWidth);
  if pHeight > 0 then Result.ClientHeight:= Result.ScaleValue(pHeight);
end;

function BuildInputDialog(const pCaption, pPrompt, pValue: string; pPPI: Integer): TForm;
var
  Dlg   : TForm;
  Edit  : TEdit;
  Ok    : TButton;
  Cancel: TButton;
  Masked: Boolean;
  Top   : Integer;
begin
  Masked:= pPrompt.StartsWith(MASK_PREFIX);
  Dlg:= NewScaledDialog(nil, pCaption, bsDialog, INPUT_WIDTH, 0, pPPI);
  try
    Top:= Dlg.ScaleValue(INPUT_MARGIN);
    AddWrapLabel(Dlg, if Masked then pPrompt.Substring(1) else pPrompt, Top, []);
    Edit:= TEdit.Create(Dlg);
    Edit.Parent:= Dlg;
    Edit.Left:= Dlg.ScaleValue(INPUT_MARGIN);
    Edit.Top:= Top;
    Edit.Width:= InnerWidth(Dlg);
    Edit.Text:= pValue;
    if Masked then Edit.PasswordChar:= MASK_CHAR;
    Cancel:= TButton.Create(Dlg);
    Cancel.Parent:= Dlg;
    Cancel.Caption:= 'Cancel';
    Cancel.ModalResult:= mrCancel;
    Cancel.Cancel:= True;
    Cancel.Width:= Dlg.ScaleValue(BUTTON_WIDTH);
    Cancel.Height:= Dlg.ScaleValue(BUTTON_HEIGHT);
    Cancel.Left:= Edit.Left + Edit.Width - Cancel.Width;
    Cancel.Top:= Edit.Top + Edit.Height + Dlg.ScaleValue(INPUT_MARGIN);
    Ok:= TButton.Create(Dlg);
    Ok.Parent:= Dlg;
    Ok.Caption:= 'OK';
    Ok.ModalResult:= mrOk;
    Ok.Default:= True;
    Ok.Width:= Cancel.Width;
    Ok.Height:= Cancel.Height;
    Ok.Left:= Cancel.Left - Ok.Width - Dlg.ScaleValue(BUTTON_GAP);
    Ok.Top:= Cancel.Top;
    Dlg.ClientHeight:= Cancel.Top + Cancel.Height + Dlg.ScaleValue(INPUT_MARGIN);
    Dlg.ActiveControl:= Edit;
    ThemeForm(Dlg, TForm);
  except
    Dlg.Free;
    raise;
  end;
  Result:= Dlg;
end;

function IdeInputQuery(const pCaption, pPrompt: string; var pValue: string): Boolean;
var
  Dlg : TForm;
  Edit: TEdit;
begin
  Dlg:= BuildInputDialog(pCaption, pPrompt, pValue);
  try
    Edit:= Dlg.ActiveControl as TEdit;
    Result:= Dlg.ShowModal = mrOk;
    if Result then pValue:= Edit.Text;
    if Edit.PasswordChar <> #0 then Edit.Text:= ''; { a secret does not stay in the freed window }
  finally
    Dlg.Free;
  end;
end;


function BuildChoiceDialog(const pCaption, pTitle, pText: string; const pChoices, pHints: array of string; pPPI: Integer): TForm;
var
  Dlg   : TForm;
  Top   : Integer;
  Button: TButton;
begin
  Dlg:= NewScaledDialog(nil, pCaption, bsDialog, INPUT_WIDTH, 0, pPPI);
  try
    Top:= Dlg.ScaleValue(INPUT_MARGIN);
    AddWrapLabel(Dlg, pTitle, Top, [fsBold]);
    AddWrapLabel(Dlg, pText, Top, []);
    for var I: Integer:= 0 to High(pChoices) do
    begin
      Button:= TButton.Create(Dlg);
      Button.Parent:= Dlg;
      Button.Caption:= pChoices[I];
      Button.ModalResult:= CHOICE_RESULT_BASE + I;
      Button.Left:= Dlg.ScaleValue(INPUT_MARGIN);
      Button.Top:= Top;
      Button.Width:= InnerWidth(Dlg);
      Button.Height:= Dlg.ScaleValue(BUTTON_HEIGHT);
      Top:= Button.Top + Button.Height + Dlg.ScaleValue(BUTTON_GAP) div 2;
      if I <= High(pHints) then AddWrapLabel(Dlg, pHints[I], Top, []);
    end;
    Button:= TButton.Create(Dlg);
    Button.Parent:= Dlg;
    Button.Caption:= 'Cancel';
    Button.ModalResult:= mrCancel;
    Button.Cancel:= True;
    Button.Width:= Dlg.ScaleValue(BUTTON_WIDTH);
    Button.Height:= Dlg.ScaleValue(BUTTON_HEIGHT);
    Button.Left:= Dlg.ClientWidth - Dlg.ScaleValue(INPUT_MARGIN) - Button.Width;
    Button.Top:= Top;
    Dlg.ClientHeight:= Button.Top + Button.Height + Dlg.ScaleValue(INPUT_MARGIN);
    ThemeForm(Dlg, TForm);
  except
    Dlg.Free;
    raise;
  end;
  Result:= Dlg;
end;

function IdeChoiceDlg(const pCaption, pTitle, pText: string; const pChoices, pHints: array of string): Integer;
var
  Dlg: TForm;
begin
  Dlg:= BuildChoiceDialog(pCaption, pTitle, pText, pChoices, pHints);
  try
    Result:= Dlg.ShowModal - CHOICE_RESULT_BASE;
    if (Result < 0) or (Result > High(pChoices)) then Result:= -1;
  finally
    Dlg.Free;
  end;
end;

function FontArg(const pSwitch: string; pQuery: TFontQuery): string;
var
  Name: string;
  Size: Integer;
begin
  Result:= '';
  if Assigned(pQuery) and pQuery(Name, Size) then
    Result:= Format(' %s "%s,%d"', [pSwitch, Name.Replace('"', ''), Size]);
end;

function ThemeLaunchArgs: string;
begin
  Result:= '';
  if Assigned(GHooks.Dark) then Result:= ' --theme ' + (if GHooks.Dark() then 'dark' else 'light');
  Result:= Result + FontArg('--ui-font', GHooks.UiFont) + FontArg('--code-font', GHooks.CodeFont);
end;

function IdeInputBox(const pCaption, pPrompt, pDefault: string): string;
begin
  Result:= pDefault;
  if not IdeInputQuery(pCaption, pPrompt, Result) then Result:= pDefault;
end;

end.
