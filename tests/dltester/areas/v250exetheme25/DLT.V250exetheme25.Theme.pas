unit DLT.V250exetheme25.Theme;

/// <summary>2.5 EXETHEME25: every stand-alone drag-lint GUI exe follows light/dark and the system UI font through
/// ONE shared unit, DRagLint.UI.Theme (contract: docs\wiki\ui-theme-and-fonts.md).
/// Pure checks: the switch parser (--theme / --ui-font / --code-font, both spellings, invalid values ignored, strip
/// for strict parsers), the app-mode mapping (absent = light), the WM_SETTINGCHANGE area, the style pair linked as
/// VCLSTYLE resources, lfHeight to points, the semantic colour pair.
/// Static guard over the scope projects: every dpr links the shared unit; every form unit (TForm; a frame inherits its host font) calls TDLTheme;
/// no .pas / .dfm line sets a fixed Font.Name or a non-system colour without dl:ok / dl-theme:ok. Control: the guard's scanner
/// flags planted lines (so a green guard is not a scanner that can never fail).</summary>
/// <remarks>Category v250exetheme25. No window is created: the VCL part (TDLTheme.Init) is driven by the lane's UI
/// probe against the built exes, not here.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The shared theme unit and the guard over its users.</summary>
  [TestFixture]
  [Category('v250exetheme25')]
  TDLTV250exetheme25Test = class
  public
    /// <summary>"NAME,SIZE" parses; a missing name, a missing or out-of-range size is refused.</summary>
    [Test] procedure FontSpecParses;
    /// <summary>All three switches, both spellings, case-insensitive; foreign arguments ignored.</summary>
    [Test] procedure SwitchesParse;
    /// <summary>An invalid --theme or font value leaves the field unset.</summary>
    [Test] procedure InvalidSwitchValuesIgnored;
    /// <summary>StripUiSwitches leaves a strict parser exactly its own arguments.</summary>
    [Test] procedure StripLeavesForeignArgs;
    /// <summary>AppsUseLightTheme 0 = dark; 1 or absent = light.</summary>
    [Test] procedure AppModeMapping;
    /// <summary>Only 'ImmersiveColorSet' is the mode-change area.</summary>
    [Test] procedure ImmersiveColorSetArea;
    /// <summary>Both style names are linked as VCLSTYLE resources by the shared unit.</summary>
    [Test] procedure StylePairLinked;
    /// <summary>lfHeight to points at several DPIs.</summary>
    [Test] procedure LogFontPoints;
    /// <summary>Each semantic colour is dark on light and light on dark.</summary>
    [Test] procedure SemanticColorsReadable;
    /// <summary>Every scope dpr links DRagLint.UI.Theme.</summary>
    [Test] procedure GuardDprsLinkTheme;
    /// <summary>Every form unit (TForm, TForm.CreateNew) of the scope projects calls TDLTheme.</summary>
    [Test] procedure GuardFormUnitsCallTheme;
    /// <summary>No fixed Font.Name / non-system colour without dl:ok or dl-theme:ok in the scope projects.</summary>
    [Test] procedure GuardNoFixedFontOrColor;
    /// <summary>The graph viewer (drag_lint_graph.exe, repo Delphi-RAG-Lint-Graph; env DL_GRAPH_ROOT or the sibling folder): dpr links the shared unit and calls TDLTheme.Init, the form themes itself and follows WM_SETTINGCHANGE, no fixed colour or font outside the canvas palette. Passes with a reason when the repo is not on this machine.</summary>
    [Test] procedure GuardGraphViewer;
    /// <summary>Control: the scanner flags planted fixed fonts / colours and an unthemed form text.</summary>
    [Test] procedure GuardScannerControl;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.UITypes,
  System.RegularExpressions,
  Vcl.Themes,
  DRagLint.UI.Theme,
  DLT.Paths;

const
  SCOPE_DIRS: array[0..5] of string = ('src\tools\view-host', 'src\tools\dl-console', 'src\config',
    'src\tools\project-setup', 'src\tools\field-repo', 'src\tools\convrules-editor');
  SCOPE_DPRS: array[0..6] of string = ('src\tools\view-host\drag-lint-view.dpr', 'src\tools\dl-console\dl-console.dpr',
    'src\config\drag-lint-config.dpr', 'src\tools\project-setup\dl-project-setup.dpr',
    'src\tools\field-repo\dl-field-repo.dpr', 'src\tools\field-repo\dl-field-repo-std.dpr',
    'src\tools\convrules-editor\ConvRulesEditor.dpr');
  SYSTEM_COLORS = 'clBtnFace|clWindow|clWindowText|clHighlight|clHighlightText|clBtnText|clGrayText|clInfoBk|' +
    'clInfoText|clMenu|clMenuText|clDefault|clNone|cl3DDkShadow|cl3DLight|clActiveCaption|clInactiveCaption|' +
    'clInactiveCaptionText|clCaptionText|clScrollBar|clBackground|clAppWorkSpace|clHotLight|clMenuHighlight|' +
    'clMenuBar|clBtnShadow|clBtnHighlight|clWindowFrame|clActiveBorder|clInactiveBorder|clGradientActiveCaption|' +
    'clGradientInactiveCaption';
  FIXED_FONT_RE = 'Font\.Name\s*(:=|=)\s*''';
  COLOR_RE = 'Color\s*(:=|=)\s*(\$[0-9A-Fa-f]+|cl\w+|TColor\(|RGB\()';
  { A TFrame / TPanel tab is exempt: ParentFont = True, it inherits its host form's font and the style paints it;
    a frame that sets its own font is caught by FIXED_FONT_RE in its .dfm / .pas instead. }
  FORM_RE = '=\s*class\s*\(\s*TForm\s*\)|\bTForm\.Create(New)?\b';
  { a reviewed line: an existing dl:ok marker, or dl-theme:ok <why> (the guard's own marker; no lint rule owns it) }
  OK_MARK = 'dl:ok';
  THEME_OK_MARK = 'dl-theme:ok';
  THEME_CALL = 'TDLTheme.';
  { BT.601 luma bounds: a light-mode colour must be darker than LIGHT_MAX_LUMA, a dark-mode one brighter than
    DARK_MIN_LUMA, so either reads on its ground (window ~ 255 / ~ 32). }
  LIGHT_MAX_LUMA = 140;
  DARK_MIN_LUMA = 120;
  LUMA_R = 299;
  LUMA_G = 587;
  LUMA_B = 114;
  LUMA_DIV = 1000;
  BYTE_MASK = $FF;
  SHIFT_G = 8;
  SHIFT_B = 16;
  { expectations }
  SEGOE_SIZE = 9;
  CASCADIA_SIZE = 11;
  SWITCH_UI_SIZE = 10;
  SWITCH_CODE_SIZE = 11;
  PLANTED_HITS = 4;
  APP_DARK = 0;
  APP_LIGHT = 1;
  TYPE_POINTS = 9;
  { lfHeight, dpi -> TYPE_POINTS }
  LF_CASES: array[0..3, 0..1] of Integer = ((-12, 96), (-24, 192), (-15, 120), (-12, 0));
  STANDARD_DPI = 96;

{ ---- the guard scanner (pure, on text) ---- }

/// <summary>The fixed font / colour lines of one source text, as "line: text".</summary>
function FixedLines(const pText: string): TArray<string>;
var
  L: TStringList;
  Lines: TArray<string>;
  FontRe: TRegEx;
  ColorRe: TRegEx;
  SysRe: TRegEx;
begin
  FontRe := TRegEx.Create(FIXED_FONT_RE, [roIgnoreCase]);
  ColorRe := TRegEx.Create(COLOR_RE, [roIgnoreCase]);
  SysRe := TRegEx.Create('Color\s*(:=|=)\s*(' + SYSTEM_COLORS + ')\b', [roIgnoreCase]);
  L := TStringList.Create;
  try
    Lines := pText.Replace(#13, '').Split([#10]);
    for var I: Integer := 0 to High(Lines) do
    begin
      var S: string := Lines[I];
      if S.Contains(OK_MARK) or S.Contains(THEME_OK_MARK) then
        Continue;
      var IsFont: Boolean := FontRe.IsMatch(S);
      var IsColor: Boolean := ColorRe.IsMatch(S) and not SysRe.IsMatch(S);
      if IsFont or IsColor then
        L.Add(IntToStr(I + 1) + ': ' + S.Trim);
    end;
    Result := L.ToStringArray;
  finally
    L.Free;
  end;
end;

/// <summary>True for the font of the root of a form file whose unit sets ParentFont := True first in its constructor: the
/// file then names the design font for the form check only, and the window decides at run time.</summary>
function IsDesignFontOnly(const pFile, pHit: string): Boolean;
begin
  if not SameText(ExtractFileExt(pFile), '.dfm') or not pHit.Contains('Font.Name') then Exit(False);
  var Form: string := TFile.ReadAllText(pFile);
  var LineNo: Integer := StrToInt(pHit.Substring(0, pHit.IndexOf(':')));
  var RootLines: Integer := Length(Form.Substring(0, Form.IndexOf(#10'  object ')).Split([#10]));
  Result := (LineNo <= RootLines) and
    TRegEx.IsMatch(TFile.ReadAllText(ChangeFileExt(pFile, '.pas')), 'constructor [\w.]+\.Create\([^)]*\);\s*begin\s*inherited;\s*ParentFont := True;');
end;
/// <summary>True when the text declares or builds a form / frame and never calls TDLTheme.</summary>
function UnthemedFormText(const pText: string): Boolean;
begin
  Result := TRegEx.IsMatch(pText, FORM_RE, [roIgnoreCase]) and not pText.Contains(THEME_CALL);
end;

/// <summary>Every .pas / .dfm directly in the scope folders (sub-folders = tests, fixtures, build output: out).</summary>
function ScopeFiles(const pMask: string): TArray<string>;
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    for var D: string in SCOPE_DIRS do
      for var F: string in TDirectory.GetFiles(TDLPaths.Repo(D), pMask, TSearchOption.soTopDirectoryOnly) do
        L.Add(F);
    Result := L.ToStringArray;
  finally
    L.Free;
  end;
end;

function Luma(pColor: TColor): Integer;
begin
  var C: Integer := Integer(pColor);
  Result := ((C and BYTE_MASK) * LUMA_R + ((C shr SHIFT_G) and BYTE_MASK) * LUMA_G +
    ((C shr SHIFT_B) and BYTE_MASK) * LUMA_B) div LUMA_DIV;
end;

{ ---- pure checks ---- }

procedure TDLTV250exetheme25Test.FontSpecParses;
var
  S: TDLFontSpec;
begin
  Assert.IsTrue(ParseFontSpec('Segoe UI,9', S));
  Assert.AreEqual('Segoe UI', S.Name);
  Assert.AreEqual(SEGOE_SIZE, S.Size);
  Assert.IsTrue(ParseFontSpec('"Cascadia Code, 11"', S), 'quoted, blank after comma');
  Assert.AreEqual('Cascadia Code', S.Name);
  Assert.AreEqual(CASCADIA_SIZE, S.Size);
  Assert.IsTrue(ParseFontSpec('Odd, Name,12', S), 'the LAST comma splits');
  Assert.AreEqual('Odd, Name', S.Name);
  Assert.IsFalse(ParseFontSpec('Segoe UI', S), 'no size');
  Assert.IsFalse(S.IsSet, 'refused spec is unset');
  Assert.IsFalse(ParseFontSpec(',9', S), 'no name');
  Assert.IsFalse(ParseFontSpec('X,5', S), 'below min');
  Assert.IsFalse(ParseFontSpec('X,73', S), 'above max');
  Assert.IsFalse(ParseFontSpec('X,big', S), 'not a number');
end;

procedure TDLTV250exetheme25Test.SwitchesParse;
begin
  var Sw: TDLUiSwitches := ParseUiSwitches(['--project', 'p.dproj', '--theme', 'dark', '--ui-font', 'Segoe UI,10',
    '--code-font=Consolas,11']);
  Assert.IsTrue(Sw.HasTheme);
  Assert.IsTrue(Sw.Theme = dtmDark);
  Assert.AreEqual('Segoe UI', Sw.UiFont.Name);
  Assert.AreEqual(SWITCH_UI_SIZE, Sw.UiFont.Size);
  Assert.AreEqual('Consolas', Sw.CodeFont.Name);
  Assert.AreEqual(SWITCH_CODE_SIZE, Sw.CodeFont.Size);
  var InlineSw: TDLUiSwitches := ParseUiSwitches(['--THEME=Light']);
  Assert.IsTrue(InlineSw.HasTheme and (InlineSw.Theme = dtmLight), 'inline + case-insensitive');
  var None: TDLUiSwitches := ParseUiSwitches(['--project', 'p.dproj']);
  Assert.IsFalse(None.HasTheme or None.UiFont.IsSet or None.CodeFont.IsSet, 'no switches = nothing set');
end;

procedure TDLTV250exetheme25Test.InvalidSwitchValuesIgnored;
begin
  var Sw: TDLUiSwitches := ParseUiSwitches(['--theme', 'purple', '--ui-font', 'NoSize', '--code-font']);
  Assert.IsFalse(Sw.HasTheme, 'unknown mode');
  Assert.IsFalse(Sw.UiFont.IsSet, 'bad font');
  Assert.IsFalse(Sw.CodeFont.IsSet, 'missing value');
end;

procedure TDLTV250exetheme25Test.StripLeavesForeignArgs;
begin
  var R: TArray<string> := StripUiSwitches(['--bundle', 'x', '--theme', 'dark', '--parent-pid', '5', '--ui-font=Segoe UI,9',
    '--code-font', 'Consolas,10']);
  Assert.AreEqual('--bundle|x|--parent-pid|5', string.Join('|', R));
  Assert.AreEqual(0, UiSwitchArity('--bundle'));
  Assert.AreEqual(1, UiSwitchArity('--theme=dark'));
  Assert.AreEqual(2, UiSwitchArity('--Theme'));
end;

procedure TDLTV250exetheme25Test.AppModeMapping;
begin
  Assert.IsTrue(AppsUseLightThemeToMode(True, APP_DARK) = dtmDark);
  Assert.IsTrue(AppsUseLightThemeToMode(True, APP_LIGHT) = dtmLight);
  Assert.IsTrue(AppsUseLightThemeToMode(False, APP_DARK) = dtmLight, 'absent = light');
end;

procedure TDLTV250exetheme25Test.ImmersiveColorSetArea;
begin
  Assert.IsTrue(IsImmersiveColorSetChange('ImmersiveColorSet'));
  Assert.IsTrue(IsImmersiveColorSetChange('immersivecolorset'));
  Assert.IsFalse(IsImmersiveColorSetChange('Policy'));
  Assert.IsFalse(IsImmersiveColorSetChange(''));
end;

procedure TDLTV250exetheme25Test.StylePairLinked;
begin
  Assert.AreEqual(DL_STYLE_LIGHT, StyleNameForMode(dtmLight));
  Assert.AreEqual(DL_STYLE_DARK, StyleNameForMode(dtmDark));
  var Names: string := string.Join('|', TStyleManager.StyleNames);
  Assert.IsTrue(('|' + Names + '|').Contains('|' + DL_STYLE_LIGHT + '|'), 'light style resource: ' + Names);
  Assert.IsTrue(('|' + Names + '|').Contains('|' + DL_STYLE_DARK + '|'), 'dark style resource: ' + Names);
end;

procedure TDLTV250exetheme25Test.LogFontPoints;
begin
  for var I: Integer := Low(LF_CASES) to High(LF_CASES) do
    Assert.AreEqual(TYPE_POINTS, LogFontHeightToPoints(LF_CASES[I, 0], LF_CASES[I, 1]), 'case ' + IntToStr(I));
  Assert.AreEqual(DL_FALLBACK_UI_FONT_SIZE, LogFontHeightToPoints(0, STANDARD_DPI));
end;

procedure TDLTV250exetheme25Test.SemanticColorsReadable;
begin
  for var K: TDLSemanticColor := Low(TDLSemanticColor) to High(TDLSemanticColor) do
  begin
    Assert.IsTrue(Luma(SemanticColor(K, dtmLight)) < LIGHT_MAX_LUMA, 'light kind ' + IntToStr(Ord(K)));
    Assert.IsTrue(Luma(SemanticColor(K, dtmDark)) > DARK_MIN_LUMA, 'dark kind ' + IntToStr(Ord(K)));
  end;
end;

{ ---- the guard ---- }

procedure TDLTV250exetheme25Test.GuardDprsLinkTheme;
var
  Missing: TStringList;
begin
  Missing := TStringList.Create;
  try
    for var P: string in SCOPE_DPRS do
      if not TFile.ReadAllText(TDLPaths.Repo(P)).Contains('DRagLint.UI.Theme') then
        Missing.Add(P);
    Assert.AreEqual(0, Missing.Count, 'dprs without the shared theme unit: ' + Missing.CommaText);
  finally
    Missing.Free;
  end;
end;

procedure TDLTV250exetheme25Test.GuardFormUnitsCallTheme;
var
  Bad: TStringList;
begin
  Bad := TStringList.Create;
  try
    for var F: string in ScopeFiles('*.pas') do
      if UnthemedFormText(TFile.ReadAllText(F)) then
        Bad.Add(ExtractFileName(F));
    Assert.AreEqual(0, Bad.Count, 'form units without TDLTheme: ' + Bad.CommaText);
  finally
    Bad.Free;
  end;
end;

procedure TDLTV250exetheme25Test.GuardNoFixedFontOrColor;
var
  Bad: TStringList;
begin
  Bad := TStringList.Create;
  try
    for var F: string in ScopeFiles('*.pas') + ScopeFiles('*.dfm') do
      for var Hit: string in FixedLines(TFile.ReadAllText(F)) do
        if not IsDesignFontOnly(F, Hit) then
          Bad.Add(ExtractFileName(F) + ':' + Hit);
    Assert.AreEqual(0, Bad.Count, 'fixed font / colour lines: ' + sLineBreak + Bad.Text);
  finally
    Bad.Free;
  end;
end;

procedure TDLTV250exetheme25Test.GuardGraphViewer;
begin
  var Root: string := GetEnvironmentVariable('DL_GRAPH_ROOT');
  if Root = '' then
    Root := TPath.GetFullPath(TDLPaths.Repo('..\Delphi-RAG-Lint-Graph'));
  if not TDirectory.Exists(Root) then
  begin
    Assert.Pass('SKIP: graph repo not on this machine: ' + Root);
    Exit;
  end;
  var Dpr: string := TFile.ReadAllText(TPath.Combine(Root, 'src\viewer\drag_lint_graph.dpr'));
  var Form: string := TFile.ReadAllText(TPath.Combine(Root, 'src\viewer\MainForm.pas'));
  var Ctl: string := TFile.ReadAllText(TPath.Combine(Root, 'src\control\DragLint.Graph.Control.pas'));
  Assert.IsTrue(Dpr.Contains('DRagLint.UI.Theme') and Dpr.Contains('TDLTheme.Init'), 'dpr links + inits the shared theme');
  Assert.IsTrue(Form.Contains('TDLTheme.ApplyToForm') and Form.Contains('WM_SETTINGCHANGE'), 'form themes itself and follows the mode');
  Assert.AreEqual(0, Integer(Length(FixedLines(Form))), 'fixed font / colour lines in MainForm.pas');
  Assert.IsTrue(Ctl.Contains('GGraphPalette') and not Ctl.Contains('CL_BG') and not Ctl.Contains('CL_LABEL'), 'canvas paints from the palette');
  var Pal: string := TFile.ReadAllText(TPath.Combine(Root, 'src\control\DragLint.Graph.Style.pas'));
  Assert.IsTrue(Pal.Contains('function PaletteFor'), 'palette pair present');
end;
procedure TDLTV250exetheme25Test.GuardScannerControl;
const
  PLANTED = '  Font.Name = ''Tahoma''' + #13#10 +
    '  Memo.Font.Name := ''Consolas'';' + #13#10 +
    '  Lbl.Font.Color := clRed;' + #13#10 +
    '  Color = $00FFEEDD' + #13#10 +
    '  Color = clBtnFace' + #13#10 +
    '  Lbl.Font.Color := clRed; // dl:ok reviewed' + #13#10 +
    '  Lbl.Font.Color := clRed; // dl-theme:ok reviewed' + #13#10;
begin
  var Hits: TArray<string> := FixedLines(PLANTED);
  Assert.AreEqual(PLANTED_HITS, Integer(Length(Hits)), 'planted fixed lines: ' + string.Join(' | ', Hits));
  Assert.IsTrue(Hits[0].StartsWith('1:'));
  Assert.IsTrue(Hits[3].StartsWith('4:'));
  Assert.IsTrue(UnthemedFormText('type TF = class(TForm) end;'), 'unthemed form');
  Assert.IsFalse(UnthemedFormText('type TF = class(TForm) end; ... TDLTheme.ApplyToForm(Self);'), 'themed form');
  Assert.IsFalse(UnthemedFormText('type TX = class(TObject) end;'), 'not a form');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV250exetheme25Test);

end.
