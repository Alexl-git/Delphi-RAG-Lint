unit DLT.V270idefix27.Dialogs;

/// <summary>Layout of the plugin's code-built dialogs (IDEFIX27, 2.7): DragLint.Plugin.ThemeHook builds the target prompt and the
/// choice dialog at 96, 144 and 192 dpi, with the fonts of a light and of a dark IDE.</summary>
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
    /// <summary>A leading #31 masks the edit and is not part of the label.</summary>
    [Test] procedure MaskedPromptHidesTheText;
    /// <summary>POSITIVE CONTROL: the layout check reports a control outside the client area and two that overlap.</summary>
    [Test] procedure ControlCheckSeesAFault;
    /// <summary>No word-wrapped label of the plugin gets its caption while it still auto-sizes from an empty one.</summary>
    [Test] procedure NoWrapLabelSizedBeforeItsCaption;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.UITypes,
  System.IOUtils,
  System.RegularExpressions,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  DLT.Paths,
  DragLint.Plugin.ThemeHook;

const
  BASE_PPI = 96;
  MIN_EDIT_WIDTH = 380;  { at 96 dpi: a qualified name of about 60 characters }
  DARK_FONT_SIZE = 11;
  LIGHT_FONT_SIZE = 9;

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
function LayoutFault(pForm: TForm): string;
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

initialization
  TDUnitX.RegisterTestFixture(TDLV270Idefix27DialogsTest);

end.