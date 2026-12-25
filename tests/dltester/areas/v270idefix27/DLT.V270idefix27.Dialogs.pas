unit DLT.V270idefix27.Dialogs;

/// <summary>Layout of the plugin's code-built dialogs (IDEFIX27, 2.7): DragLint.Plugin.ThemeHook, .Dialogs, .GridPropDiff.Form and
/// .ReportProgress build them at 96, 144 and 192 dpi, with the fonts of a light and of a dark IDE.</summary>
/// <remarks>2.6.0 put word-wrapped, auto-sized labels on the form while their caption was empty: the label shrank to one blank, the
/// later caption wrapped after every word, and the edit and the buttons took their places from that width. No window is shown and
/// no engine runs. Category v270idefix27.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Every control inside the client area, a usable edit, no control over another.</summary>
  [TestFixture]
  [Category('v270idefix27')]
  TDLV270Idefix27DialogsTest = class
  public
    /// <summary>The themers of the last test do not leak into another fixture.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The prompt of Reports > Callers and callees, and a short, a two-line and a long-word prompt.</summary>
    [Test]
    [TestCase('96 light', '96,False')]
    [TestCase('96 dark', '96,True')]
    [TestCase('144 light', '144,False')]
    [TestCase('144 dark', '144,True')]
    [TestCase('192 light', '192,False')]
    [TestCase('192 dark', '192,True')]
    procedure InputDialogFits(pPPI: Integer; pDark: Boolean);
    /// <summary>The scope question of Disable Rule: title, text, choices with hints, Cancel.</summary>
    [Test]
    [TestCase('96 light', '96,False')]
    [TestCase('96 dark', '96,True')]
    [TestCase('144 light', '144,False')]
    [TestCase('144 dark', '144,True')]
    [TestCase('192 light', '192,False')]
    [TestCase('192 dark', '192,True')]
    procedure ChoiceDialogFits(pPPI: Integer; pDark: Boolean);
    /// <summary>The pick list, the text report, the rule overrides, Symbol Search with its mode box, the column picker and the report
    /// progress window: inside the client area, nothing covered, buttons and texts as high as their font needs.</summary>
    [Test]
    [TestCase('96 light', '96,False')]
    [TestCase('96 dark', '96,True')]
    [TestCase('144 light', '144,False')]
    [TestCase('144 dark', '144,True')]
    [TestCase('192 light', '192,False')]
    [TestCase('192 dark', '192,True')]
    procedure CodeBuiltDialogsFit(pPPI: Integer; pDark: Boolean);
    /// <summary>Find Command, the refactoring dialog with its fields, and the signature hint around a long signature.</summary>
    [Test]
    [TestCase('96 light', '96,False')]
    [TestCase('96 dark', '96,True')]
    [TestCase('144 light', '144,False')]
    [TestCase('144 dark', '144,True')]
    [TestCase('192 light', '192,False')]
    [TestCase('192 dark', '192,True')]
    procedure ToolWindowsFit(pPPI: Integer; pDark: Boolean);
    /// <summary>A leading #31 masks the edit and is not part of the label.</summary>
    [Test] procedure MaskedPromptHidesTheText;
    /// <summary>POSITIVE CONTROL: the layout check reports a control outside the client area and two that overlap.</summary>
    [Test] procedure ControlCheckSeesAFault;
    /// <summary>No word-wrapped label of the plugin gets its caption while it still auto-sizes from an empty one.</summary>
    [Test] procedure NoWrapLabelSizedBeforeItsCaption;
    /// <summary>The dialogs of this fixture are made for the resolution of their screen: a form built with CreateNew stays at 96 dpi,
    /// where ScaleValue changes nothing, while the IDE font comes in at the real one.</summary>
    [Test] procedure DialogsStartAtTheScreenResolution;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.StrUtils,
  System.Classes,
  System.Types,
  System.UITypes,
  System.IOUtils,
  System.RegularExpressions,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.CheckLst,
  DLT.Paths,
  DragLint.Plugin.CommandSearchForm,
  DragLint.Plugin.RefactorDialog,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.RefactorForm,
  DragLint.Plugin.SignatureForm,
  DragLint.Plugin.Dialogs,
  DragLint.Plugin.GridPropDiff.Form,
  DragLint.Plugin.ReportProgress,
  DragLint.Plugin.ThemeHook;

const
  BASE_PPI = 96;
  MIN_EDIT_WIDTH = 380;  { at 96 dpi: a qualified name of about 60 characters }
  DARK_FONT_SIZE = 11;
  LIGHT_FONT_SIZE = 9;
  POINTS_PER_INCH = 72;

var
  GThemed: Integer;

procedure FakeTheme(AForm: TCustomForm; AFormClass: TCustomFormClass);
begin
  Inc(GThemed);
end;

function LightFont(out AName: string; out ASize: Integer): Boolean;
begin
  AName:= 'Segoe UI';
  ASize:= LIGHT_FONT_SIZE;
  Result:= True;
end;

function DarkFont(out AName: string; out ASize: Integer): Boolean;
begin
  AName:= 'Verdana';
  ASize:= DARK_FONT_SIZE;
  Result:= True;
end;

procedure InstallTheme(pDark: Boolean);
var
  Hooks: TThemeHooks;
begin
  Hooks:= Default(TThemeHooks);
  Hooks.Form:= FakeTheme;
  if pDark then Hooks.UiFont:= DarkFont else Hooks.UiFont:= LightFont;  // dl:ok ifthen-to-if-expression -- REVIEWED 2026-12-24 IDEFIX27: both sides are routine names; in an if expression they would be called
  SetThemeHooks(Hooks);
  GThemed:= 0;
end;

// '' when every control lies inside the client area and none covers another; else what is wrong.
function LayoutFault(pForm: TWinControl): string;
begin
  var Faults: TArray<string>:= nil;
  var Client: TRect:= pForm.ClientRect;
  for var I: Integer:= 0 to pForm.ControlCount - 1 do
  begin
    var A: TRect:= pForm.Controls[I].BoundsRect;
    var Name: string:= Format('%s %d [%d,%d,%d,%d]', [pForm.Controls[I].ClassName, I, A.Left, A.Top, A.Right, A.Bottom]);
    if (A.Left < 0) or (A.Top < 0) or (A.Right > Client.Right) or (A.Bottom > Client.Bottom) then
      Faults:= Faults + [Format('%s outside the client area %dx%d', [Name, Client.Right, Client.Bottom])];
    for var K: Integer:= I + 1 to pForm.ControlCount - 1 do
      if A.IntersectsWith(pForm.Controls[K].BoundsRect) then
        Faults:= Faults + [Format('%s covers %s %d', [Name, pForm.Controls[K].ClassName, K])];
  end;
  Result:= string.Join('; ', Faults);
end;

procedure TDLV270Idefix27DialogsTest.TearDown;
begin
  SetThemeHooks(Default(TThemeHooks));
end;

procedure TDLV270Idefix27DialogsTest.InputDialogFits(pPPI: Integer; pDark: Boolean);
begin
  InstallTheme(pDark);
  for var Prompt: string in TArray<string>.Create('Callers and callees (butterfly chart) -- target:', 'Name:',
    'Call path (A to B) -- from Shop.Orders.CountOrdersFor' + sLineBreak + 'to routine (qualified name):',
    'Company.Product.Module.Orders.Calculation.TOrderCalculationService.CalculateDiscountForReturningCustomers:') do
  begin
    var Dlg: TForm:= BuildInputDialog('drag-lint Reports', Prompt, 'Shop.Orders.CountOrdersFor', pPPI);
    try
      Assert.AreEqual('', LayoutFault(Dlg), Prompt);
      Assert.IsTrue(Dlg.ActiveControl is TEdit, 'the edit has the focus');
      Assert.IsTrue(Dlg.ActiveControl.Width >= MIN_EDIT_WIDTH * pPPI div BASE_PPI,
        Format('edit %d px wide at %d dpi: %s', [Dlg.ActiveControl.Width, pPPI, Prompt]));
      for var I: Integer:= 0 to Dlg.ControlCount - 1 do
        if Dlg.Controls[I] is TButton then
        begin
          Dlg.Canvas.Font:= Dlg.Font;
          Assert.IsTrue(Dlg.Controls[I].Height > Dlg.Canvas.TextHeight('Cg'), 'the button is higher than its text');
        end;
      Assert.AreEqual(1, GThemed, 'themed once');
      GThemed:= 0;
    finally
      Dlg.Free;
    end;
  end;
end;

procedure TDLV270Idefix27DialogsTest.ChoiceDialogFits(pPPI: Integer; pDark: Boolean);
const
  LONG_TEXT = 'Line 120 of Shop.Orders.pas. Choose how far the rule is switched off; the entry is stored with your reason and can be reverted.';
begin
  InstallTheme(pDark);
  var Dlg: TForm:= BuildChoiceDialog('drag-lint: Disable rule', 'Where should the rule magic-literal be off?', LONG_TEXT,
    ['This line', 'This unit', 'The whole project'], ['Writes a review comment at the end of the line', 'Stored in the project settings'], pPPI);
  try
    Assert.AreEqual('', LayoutFault(Dlg));
    for var I: Integer:= 0 to Dlg.ControlCount - 1 do
      if (Dlg.Controls[I] is TLabel) and (TLabel(Dlg.Controls[I]).Caption = LONG_TEXT) then
        Assert.IsTrue(Dlg.Controls[I].Width >= MIN_EDIT_WIDTH * pPPI div BASE_PPI,
          Format('the text is %d px wide at %d dpi', [Dlg.Controls[I].Width, pPPI]));
    Assert.AreEqual(1, GThemed, 'themed once');
  finally
    Dlg.Free;
  end;
end;

// '' when the dialog fits, is pWidth wide at 96 dpi, and its buttons and single-line controls are high enough for its font.
function DialogFault(pDlg: TForm; pWidth, pPPI: Integer): string;
begin
  Result:= LayoutFault(pDlg);
  if Abs(pDlg.ClientWidth - (pWidth * pPPI div BASE_PPI)) > 1 then
    Result:= Result + Format(' client width %d at %d dpi', [pDlg.ClientWidth, pPPI]);
  pDlg.Canvas.Font:= pDlg.Font;
  var TextHeight: Integer:= pDlg.Canvas.TextHeight('Cg');
  for var I: Integer:= 0 to pDlg.ControlCount - 1 do
  begin
    var Control: TControl:= pDlg.Controls[I];
    if Control.Height < TextHeight then
      Result:= Result + Format(' %s is %d px high, its text %d', [Control.ClassName, Control.Height, TextHeight]);
    if (Control is TButton) and (Control.Width <= pDlg.Canvas.TextWidth(TButton(Control).Caption)) then
      Result:= Result + ' too narrow: ' + TButton(Control).Caption;
  end;
end;

procedure TDLV270Idefix27DialogsTest.CodeBuiltDialogsFit(pPPI: Integer; pDark: Boolean);
const
  LONG_PROMPT = 'TShopOrderCalculationService.CalculateDiscount is declared in more than one place. Choose the declaration to open: ' +
    'the list shows the unit and the line of each one, in the order of the uses clause.';
  NO_WORK = 'cmd.exe /c exit 0';
  STALL_MS = 5000;
var
  List  : TListBox;
  Button: TButton;
begin
  InstallTheme(pDark);
  var Dlg: TForm:= BuildPickListDialog('drag-lint: Go To Definition', LONG_PROMPT, ['Shop.Orders.pas:12', 'Shop.Tax.pas:7'], pPPI);
  try
    Assert.AreEqual('', DialogFault(Dlg, 640, pPPI), 'pick list');
    Assert.AreEqual(0, (Dlg.ActiveControl as TListBox).ItemIndex, 'the first line is selected');
  finally
    Dlg.Free;
  end;
  Dlg:= BuildTextDialog('drag-lint: report', LONG_PROMPT, pPPI);
  try
    Assert.AreEqual('', DialogFault(Dlg, 984, pPPI), 'text report');
  finally
    Dlg.Free;
  end;
  Dlg:= BuildListActionDialog(nil, 'drag-lint rule overrides', 'Revert', List, Button, pPPI);
  try
    Assert.AreEqual('', DialogFault(Dlg, 560, pPPI), 'rule overrides');
    Assert.IsTrue((List.Parent = Dlg) and (Button.Caption = 'Revert'));
  finally
    Dlg.Free;
  end;
  var Search: TSymbolSearchWindow:= BuildSymbolSearchWindow(pPPI);
  try
    var Mode: TComboBox:= TComboBox.Create(Search.Form);
    Mode.Parent:= Search.Form;
    PlaceBesideEdit(Search.Edit, Mode);
    Assert.AreEqual('', DialogFault(Search.Form, 604, pPPI), 'Symbol Search');
    Assert.AreEqual(240 * pPPI div BASE_PPI, Integer(Search.List.Columns[0].Width), 'the name column');
  finally
    Search.Form.Free;
  end;
  Dlg:= BuildGridColumnPicker(['NAME', 'PRICE'], pPPI);
  try
    Assert.AreEqual('', DialogFault(Dlg, 360, pPPI), 'column picker');
    Assert.AreEqual(2, (Dlg.ActiveControl as TCheckListBox).Items.Count, 'the columns');
    { the title bar has the window font of Windows, and its close button takes about 60 pixels }
    Dlg.Canvas.Font.Name:= 'Segoe UI';
    Dlg.Canvas.Font.Height:= -MulDiv(LIGHT_FONT_SIZE, pPPI, POINTS_PER_INCH);
    Assert.IsTrue(Dlg.Canvas.TextWidth(Dlg.Caption) < Dlg.ClientWidth - Dlg.ScaleValue(60), 'the title is cut: ' + Dlg.Caption);
  finally
    Dlg.Free;
  end;
  Dlg:= TDragLintReportProgressForm.CreateRun(nil, 'Report butterfly -- Company.Product.Orders.TOrderCalculationService.CalculateDiscount',
    NO_WORK, STALL_MS, nil, nil, pPPI);
  try
    Assert.AreEqual('', DialogFault(Dlg, 460, pPPI), 'report progress');
  finally
    Dlg.Free;
  end;
end;

procedure TDLV270Idefix27DialogsTest.ToolWindowsFit(pPPI: Integer; pDark: Boolean);
const
  SIGNATURE = 'function CalculateDiscount(const pCustomer: TCustomer; pOrders: TOrderList; out pReason: string): Currency';
  { client widths at 96 dpi }
  SEARCH_WIDTH = 560;
  REFACTOR_WIDTH = 920;
  HINT_MIN_WIDTH = 300;

begin
  InstallTheme(pDark);
  var Search: TDLCommandSearchForm:= TDLCommandSearchForm.CreateSearch(nil, nil, pPPI);
  try
    Assert.AreEqual('', DialogFault(Search, SEARCH_WIDTH, pPPI), 'Find Command');
  finally
    Search.Free;
  end;
  var Spec: TRefactorDialogSpec:= BuildRenameSpec('drag-lint.exe', 'Shop.Orders.TOrder', 'TShopOrder', '', '', '');
  var Runner: TRefactorRunner:= procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone) begin end;
  var Dlg: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec, Runner, nil, pPPI);
  try
    Assert.AreEqual('', DialogFault(Dlg, REFACTOR_WIDTH, pPPI), 'refactoring dialog');
    var Panels: Integer:= 0;
    for var I: Integer:= 0 to Dlg.ControlCount - 1 do
      if Dlg.Controls[I] is TPanel then
      begin
        Inc(Panels);
        Assert.AreEqual('', LayoutFault(Dlg.Controls[I] as TPanel), 'its fields and buttons');
      end;
    Assert.AreEqual(2, Panels, 'CONTROL: the field panel and the button panel');
  finally
    Dlg.Free;
  end;
  var Hint: TDragLintSignatureForm:= TDragLintSignatureForm.CreateHint(nil, pPPI);
  try
    Hint.SetSignature(SIGNATURE);
    Hint.Canvas.Font:= (Hint.Controls[0] as TLabel).Font;
    Assert.IsTrue(Hint.ClientWidth > Hint.Canvas.TextWidth(SIGNATURE), 'the signature fits the width');
    Assert.IsTrue(Hint.ClientHeight > Hint.Canvas.TextHeight(SIGNATURE), 'and the height');
    Hint.SetSignature('A');
    Assert.AreEqual(HINT_MIN_WIDTH * pPPI div BASE_PPI, Hint.ClientWidth, 'the smallest width');
  finally
    Hint.Free;
  end;
end;

procedure TDLV270Idefix27DialogsTest.MaskedPromptHidesTheText;
begin
  var Dlg: TForm:= BuildInputDialog('drag-lint', #31'API key:', '');
  try
    Assert.AreEqual('*', string((Dlg.ActiveControl as TEdit).PasswordChar));
    Assert.AreEqual('API key:', (Dlg.Controls[0] as TLabel).Caption);
  finally
    Dlg.Free;
  end;
end;

procedure TDLV270Idefix27DialogsTest.ControlCheckSeesAFault;
begin
  var Dlg: TForm:= BuildInputDialog('drag-lint', 'Name:', '');
  try
    Dlg.Controls[Dlg.ControlCount - 1].Left:= -1;
    Assert.Contains(LayoutFault(Dlg), 'outside the client area');
    Dlg.Controls[Dlg.ControlCount - 1].BoundsRect:= Dlg.ActiveControl.BoundsRect;
    Assert.Contains(LayoutFault(Dlg), 'covers');
  finally
    Dlg.Free;
  end;
end;

procedure TDLV270Idefix27DialogsTest.NoWrapLabelSizedBeforeItsCaption;
var
  Wrapped: Integer;
begin
  { X.WordWrap:= True on a label is safe when the label is aligned, does not auto-size, or already has its caption }
  Wrapped:= 0;
  var WrapLine: TRegEx:= TRegEx.Create('(?m)^\s*(\w+)\s*\.WordWrap\s*:=\s*True;');
  var Faults: string:= '';
  for var FileName: string in TDirectory.GetFiles(TPath.Combine(TDLPaths.RepoRoot, 'src\delphi-plugin'), '*.pas') do
  begin
    var Text: string:= TFile.ReadAllText(FileName, TEncoding.ANSI);
    for var M: TMatch in WrapLine.Matches(Text) do
    begin
      var Name: string:= M.Groups[1].Value;
      var At: Integer:= Text.LastIndexOf(Name + ':= TLabel.Create', M.Index);
      if At < 0 then At:= Text.LastIndexOf(Name + ' := TLabel.Create', M.Index);
      if At < 0 then Continue; { a memo }
      Inc(Wrapped);
      var Before: string:= Text.Substring(At, M.Index - At);
      if not TRegEx.IsMatch(Before, '\b' + Name + '\s*\.(Align\s*:=|AutoSize\s*:=\s*False|Caption\s*:=)') then
      begin
        { the width may still be set after WordWrap and before the caption }
        var After: string:= Text.Substring(M.Index, 400);
        if not TRegEx.IsMatch(After, '(?s)^[^;]*;((?!\bCaption\s*:=).)*\b' + Name + '\s*\.Width\s*:=') then
          Faults:= Faults + TPath.GetFileName(FileName) + ': ' + Name + '; ';
      end;
    end;
  end;
  Assert.IsTrue(Wrapped >= 8, Format('CONTROL: the scan saw %d word-wrapped labels', [Wrapped]));
  Assert.AreEqual('', Faults);
end;

procedure TDLV270Idefix27DialogsTest.DialogsStartAtTheScreenResolution;
const
  DIALOG_UNITS: array[0..13] of string = ('ThemeHook', 'Dialogs', 'Editor', 'GridPropDiff.Form', 'ReportProgress', 'AboutForm', 'LintOptionsFrame',
    'SymbolSearchForm', 'RefactorDialog', 'CommandSearchForm', 'Reports', 'AiDescribeIde', 'Cmd.ExtractInterface', 'SignatureForm');
begin
  var Unscaled: TRegEx:= TRegEx.Create('(?m)^.*(:= TForm\.Create(New)?\(|^constructor T(?!\w*Frame\.)\w+\.\w+\((?s:.{0,400}?)inherited CreateNew\().*$');
  var RawPixels: TRegEx:= TRegEx.Create('(?m)^.*\.(Client|Min)?(Width|Height|Left|Top)\s*:=\s*(\d{2,}|[A-Z]+_[A-Z_]+|MARGIN)\b.*$');
  Assert.IsTrue(Unscaled.IsMatch('  F:= TForm.CreateNew(nil);') and RawPixels.IsMatch('  Bar.Height    := 40;'), 'CONTROL');
  var Faults: string:= '';
  for var Name: string in DIALOG_UNITS do
  begin
    var Path: string:= TPath.Combine(TDLPaths.RepoRoot, 'src\delphi-plugin\DragLint.Plugin.' + Name + '.pas');
    Assert.IsTrue(TFile.Exists(Path), Path);
    var Text: string:= TFile.ReadAllText(Path, TEncoding.ANSI);
    for var M: TMatch in Unscaled.Matches(Text) do Faults:= Faults + Name + ': ' + M.Value.Trim + sLineBreak;
    if (Name.EndsWith('Form') and (Name <> 'GridPropDiff.Form')) or MatchStr(Name, ['Reports', 'RefactorDialog']) then
      for var M: TMatch in RawPixels.Matches(Text) do Faults:= Faults + Name + ': ' + M.Value.Trim + sLineBreak;
  end;
  Assert.AreEqual('', Faults);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270Idefix27DialogsTest);

end.