unit DLT.V250exetheme25.Layout;

/// <summary>2.5 EXETHEME25B: "schemes and fonts MUST be honoured" -- the two gaps EXETHEME25 left.
/// (1) A DevExpress control must follow the active mode: the shared unit maps the mode to a DevExpress skin
/// (DxSkinNameForMode, pure) and applies it to the root look and feel; the field-repo grid no longer forces the native
/// look (guard over the sources; the painted header colour is proved by the UI probe on the built exe).
/// (2) dl-project-setup lays out from the text metrics of the form font: at a large --ui-font no text-bearing
/// control's text is wider than its bounds, no control leaves the client area or overlaps another (checked in-process
/// with a bitmap canvas on the real form). Control: the same checker flags a planted clipped label and an overlap.</summary>
/// <remarks>Category v250exetheme25. Creates a form but never shows it.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The DevExpress skin mapping and the large-font layout of dl-project-setup.</summary>
  [TestFixture]
  [Category('v250exetheme25')]
  TDLTV250exetheme25bTest = class
  public
    /// <summary>Each mode has its own DevExpress skin; the dark one is a dark skin.</summary>
    [Test] procedure DxSkinFollowsMode;
    /// <summary>The theme unit switches the DevExpress root look and feel to a skin (NativeStyle off) and the field-repo
    /// grid does not force NativeStyle back on.</summary>
    [Test] procedure DxGuardSkinNotNative;
    /// <summary>dl-project-setup at "Segoe UI,16": no clipped text, nothing outside the client area, no overlap.</summary>
    [Test] procedure SetupFormFitsLargeFont;
    /// <summary>The same at the default size (the form must not depend on the large font to be well-formed).</summary>
    [Test] procedure SetupFormFitsDefaultFont;
    /// <summary>Control: the checker flags a planted clipped label, a clipped button and an overlap.</summary>
    [Test] procedure LayoutCheckerControl;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Graphics,
  Vcl.StdCtrls,
  DRagLint.UI.Theme,
  ProjectSetup.MainForm,
  DLT.Paths;

const
  LARGE_FONT_NAME = 'Segoe UI';
  LARGE_FONT_SIZE = 16;
  DEFAULT_FONT_SIZE = 9;
  BUTTON_TEXT_PAD = 8;
  { TLabel sizes itself with DrawText, which differs from TextWidth by a pixel or two (kerning / rounding): not clipping }
  TEXT_SLACK = 3;
  PLANTED_LABEL_WIDTH = 10;
  PLANTED_COUNT = 3;
  THEME_UNIT = 'src\common\DRagLint.UI.Theme.pas';
  GRID_UNIT = 'src\tools\field-repo\DRagLint.FieldRepoEd.Grid.pas';
  DARK_SKIN_MARK = 'Black';

{ ---- the layout checker (on any form) ---- }

/// <summary>Text-bearing controls whose text is wider than their bounds, controls outside the client area, and
/// overlapping control pairs, as "what: name".</summary>
function LayoutProblems(pForm: TForm): TArray<string>;
var
  Bmp: TBitmap;
  List: TStringList;
begin
  List := TStringList.Create;
  Bmp := TBitmap.Create;
  try
    for var I: Integer := 0 to pForm.ControlCount - 1 do
    begin
      var C: TControl := pForm.Controls[I];
      if not C.Visible then
        Continue;
      if C is TLabel then
        Bmp.Canvas.Font.Assign(TLabel(C).Font)
      else if C is TButton then
        Bmp.Canvas.Font.Assign(TButton(C).Font);
      if (C is TLabel) and not TLabel(C).WordWrap and (Bmp.Canvas.TextWidth(TLabel(C).Caption) > C.Width + TEXT_SLACK) then
        List.Add('label text wider than bounds: ' + C.ClassName + ' "' + TLabel(C).Caption + '"');
      if (C is TLabel) and (Bmp.Canvas.TextHeight('Ag') > C.Height) then
        List.Add('label text taller than bounds: ' + C.ClassName);
      if (C is TButton) and (Bmp.Canvas.TextWidth(TButton(C).Caption) + BUTTON_TEXT_PAD > C.Width) then
        List.Add('button text wider than bounds: ' + C.ClassName + ' "' + TButton(C).Caption + '"');
      if not pForm.ClientRect.Contains(C.BoundsRect) then
        List.Add('outside the client area: ' + C.ClassName + ' ' + C.ClassName);
      for var J: Integer := I + 1 to pForm.ControlCount - 1 do
        if pForm.Controls[J].Visible and C.BoundsRect.IntersectsWith(pForm.Controls[J].BoundsRect) then
          List.Add('overlap: ' + C.ClassName + ' ' + C.ClassName + ' with ' + pForm.Controls[J].ClassName + '@' + IntToStr(pForm.Controls[J].Top));
    end;
    Result := List.ToStringArray;
  finally
    Bmp.Free;
    List.Free;
  end;
end;

{ ---- tests ---- }

procedure TDLTV250exetheme25bTest.DxSkinFollowsMode;
begin
  Assert.AreNotEqual(DxSkinNameForMode(dtmLight), DxSkinNameForMode(dtmDark), 'one skin per mode');
  Assert.AreEqual(DL_DX_SKIN_DARK, DxSkinNameForMode(dtmDark));
  Assert.AreEqual(DL_DX_SKIN_LIGHT, DxSkinNameForMode(dtmLight));
  Assert.IsTrue(DxSkinNameForMode(dtmDark).Contains(DARK_SKIN_MARK), 'the dark skin is a dark skin: ' + DxSkinNameForMode(dtmDark));
  Assert.IsFalse(DxSkinNameForMode(dtmLight).Contains(DARK_SKIN_MARK), 'the light skin is not a dark skin');
end;

procedure TDLTV250exetheme25bTest.DxGuardSkinNotNative;
begin
  var Theme: string := TFile.ReadAllText(TDLPaths.Repo(THEME_UNIT));
  Assert.IsTrue(Theme.Contains('RootLookAndFeel.NativeStyle := False'), 'theme unit turns native painting off');
  Assert.IsTrue(Theme.Contains('RootLookAndFeel.SkinName := DxSkinNameForMode(GMode)'), 'theme unit sets the skin');
  var Grid: string := TFile.ReadAllText(TDLPaths.Repo(GRID_UNIT));
  Assert.IsFalse(Grid.Contains('NativeStyle := True'), 'the grid must not force the native look back on');
end;

/// <summary>Builds the setup form with the given UI font size, checks it, restores the font.</summary>
procedure CheckSetupAt(pSize: Integer);
var
  Old: TDLFontSpec;
  Spec: TDLFontSpec;
  Form: TSetupForm;
begin
  Old := TDLTheme.UiFont;
  Spec.Name := LARGE_FONT_NAME;
  Spec.Size := pSize;
  TDLTheme.ForceUiFont(Spec);
  try
    Form := TSetupForm.CreateSetup(nil, '');
    try
      var Problems: TArray<string> := LayoutProblems(Form);
      Assert.AreEqual(0, Integer(Length(Problems)), 'at ' + IntToStr(pSize) + ' pt: ' + string.Join(' | ', Problems));
    finally
      Form.Free;
    end;
  finally
    TDLTheme.ForceUiFont(Old);
  end;
end;

procedure TDLTV250exetheme25bTest.SetupFormFitsLargeFont;
begin
  CheckSetupAt(LARGE_FONT_SIZE);
end;

procedure TDLTV250exetheme25bTest.SetupFormFitsDefaultFont;
begin
  CheckSetupAt(DEFAULT_FONT_SIZE);
end;

procedure TDLTV250exetheme25bTest.LayoutCheckerControl;
var
  Form: TForm;
begin
  Form := TForm.CreateNew(nil);
  try
    Form.ClientWidth := 300; // dl:ok control-fixed-bounds@cc34 -- REVIEWED 2026-12-23 EXETHEME25B: planted fixture form, never shown
    Form.ClientHeight := 200; // dl:ok control-fixed-bounds@ab68 -- REVIEWED 2026-12-23 EXETHEME25B: planted fixture form, never shown
    var Lbl: TLabel := TLabel.Create(Form); // dl:ok maybe-object-leak@0a0b -- REVIEWED 2026-12-23 EXETHEME25B: owned and parented by Form
    Lbl.Parent := Form;
    Lbl.AutoSize := False;
    Lbl.Caption := 'a caption much wider than ten pixels';
    Lbl.SetBounds(10, 10, PLANTED_LABEL_WIDTH, 20); // dl:ok magic-literal@10d5 -- REVIEWED 2026-12-23 EXETHEME25B: planted geometry of the control fixture
    var Btn: TButton := TButton.Create(Form); // dl:ok maybe-object-leak@6103 -- REVIEWED 2026-12-23 EXETHEME25B: owned and parented by Form
    Btn.Parent := Form;
    Btn.Caption := 'A long button caption';
    Btn.SetBounds(10, 100, 30, 25); // dl:ok magic-literal@eecf -- REVIEWED 2026-12-23 EXETHEME25B: planted geometry of the control fixture
    var Over: TButton := TButton.Create(Form); // dl:ok maybe-object-leak@43ad -- REVIEWED 2026-12-23 EXETHEME25B: owned and parented by Form
    Over.Parent := Form;
    Over.Caption := 'Ok';
    Over.SetBounds(20, 105, 60, 25); // dl:ok magic-literal@4a5d -- REVIEWED 2026-12-23 EXETHEME25B: planted geometry of the control fixture
    var Problems: TArray<string> := LayoutProblems(Form);
    Assert.IsTrue(Length(Problems) >= PLANTED_COUNT, 'planted problems found: ' + string.Join(' | ', Problems));
  finally
    Form.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV250exetheme25bTest);

end.
