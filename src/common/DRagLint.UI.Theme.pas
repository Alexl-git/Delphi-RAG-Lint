unit DRagLint.UI.Theme;

{ drag-lint 2.5 EXETHEME25 -- the ONE theme and font contract of every stand-alone drag-lint GUI exe
  (dl-console, drag-lint-config, ConvRulesEditor, dl-field-repo, dl-project-setup, drag-lint-view).

  Mode: the Windows app mode (HKCU ...\Themes\Personalize AppsUseLightTheme) with the Delphi-shipped style pair
  'Windows11 Modern Light' / 'Windows11 Modern Dark', re-applied on WM_SETTINGCHANGE 'ImmersiveColorSet'.
  UI font: the system message font (SPI_GETNONCLIENTMETRICS lfMessageFont), in points, so every form scales it
  to its own monitor. Code panes: one fixed-pitch font chosen here (DL_CODE_FONT_NAME / DL_CODE_FONT_SIZE).
  The IDE plugin passes --theme / --ui-font / --code-font so an exe it starts matches the IDE.
  Page: docs\wiki\ui-theme-and-fonts.md. The functions above TDLTheme are pure (no window, no registry). }

interface

uses
  System.UITypes, Vcl.Graphics, Vcl.Forms;

type
  /// <summary>The visual mode in force.</summary>
  TDLThemeMode = (dtmLight, dtmDark);

  /// <summary>What a status colour means; TDLTheme.Semantic maps it to a colour readable in the current mode.</summary>
  TDLSemanticColor = (dscOk, dscWarn, dscError, dscInfo, dscMuted);

  /// <summary>A font name and a size in points.</summary>
  TDLFontSpec = record
    /// <summary>Face name; '' = not set.</summary>
    Name: string;
    /// <summary>Size in points.</summary>
    Size: Integer;
    /// <summary>True when the spec names a face and a size.</summary>
    /// <returns>Name is not empty and Size is positive.</returns>
    function IsSet: Boolean;
  end;

  /// <summary>The theme switches of one command line.</summary>
  TDLUiSwitches = record
    /// <summary>True when --theme gave a valid mode.</summary>
    HasTheme: Boolean;
    /// <summary>The forced mode; meaningful only when HasTheme.</summary>
    Theme: TDLThemeMode;
    /// <summary>--ui-font; not IsSet when absent or invalid.</summary>
    UiFont: TDLFontSpec;
    /// <summary>--code-font; not IsSet when absent or invalid.</summary>
    CodeFont: TDLFontSpec;
  end;

const
  /// <summary>Forces the mode: --theme light|dark.</summary>
  DL_SWITCH_THEME = '--theme';
  /// <summary>Forces the UI font: --ui-font "NAME,SIZE".</summary>
  DL_SWITCH_UI_FONT = '--ui-font';
  /// <summary>Forces the code-pane font: --code-font "NAME,SIZE".</summary>
  DL_SWITCH_CODE_FONT = '--code-font';
  /// <summary>Style name of the light mode (inside Windows11_Modern_Light.vsf).</summary>
  DL_STYLE_LIGHT = 'Windows11 Modern Light';
  /// <summary>Style name of the dark mode (inside Windows11_Modern_Dark.vsf).</summary>
  DL_STYLE_DARK = 'Windows11 Modern Dark';
  /// <summary>DevExpress skin of the light mode (a DL_DEVEX exe only).</summary>
  DL_DX_SKIN_LIGHT = 'Office2019White';
  /// <summary>DevExpress skin of the dark mode (a DL_DEVEX exe only).</summary>
  DL_DX_SKIN_DARK = 'Office2019Black';
  /// <summary>The fixed-pitch font of every code / log / raw-text pane.</summary>
  DL_CODE_FONT_NAME = 'Consolas';
  /// <summary>Size in points of the code-pane font.</summary>
  DL_CODE_FONT_SIZE = 10;
  /// <summary>Smallest font size a switch may ask for.</summary>
  DL_FONT_SIZE_MIN = 6;
  /// <summary>Largest font size a switch may ask for.</summary>
  DL_FONT_SIZE_MAX = 72;
  /// <summary>The UI font when the system cannot be asked.</summary>
  DL_FALLBACK_UI_FONT_NAME = 'Segoe UI';
  /// <summary>Size in points of the fallback UI font.</summary>
  DL_FALLBACK_UI_FONT_SIZE = 9;

/// <summary>Parses "NAME,SIZE" (the value of --ui-font / --code-font).</summary>
/// <param name="pText">The value; surrounding quotes and blanks are ignored. The LAST comma splits name and size.</param>
/// <param name="pSpec">The parsed font; Default(TDLFontSpec) when the result is False.</param>
/// <returns>True when the name is not empty and the size is an integer in DL_FONT_SIZE_MIN..DL_FONT_SIZE_MAX.</returns>
function ParseFontSpec(const pText: string; out pSpec: TDLFontSpec): Boolean; // dl:ok unused-public-symbol@63b4 -- REVIEWED 2026-12-23 EXETHEME25: the pure, tested part of the shared theme contract (DLTester area v250exetheme25; StripUiSwitches / UiSwitchArity are also called by the view host and dl-project-setup)

/// <summary>How many command-line arguments a theme switch takes up.</summary>
/// <param name="pArg">One argument.</param>
/// <returns>0 = not a theme switch; 1 = a switch with its value after '=' (--theme=dark);
/// 2 = a switch whose value is the NEXT argument (--theme dark).</returns>
/// <remarks>Exes with a positional or strict parser skip these arguments before parsing their own.</remarks>
function UiSwitchArity(const pArg: string): Integer; // dl:ok unused-public-symbol@892a -- REVIEWED 2026-12-23 EXETHEME25: the pure, tested part of the shared theme contract (DLTester area v250exetheme25; StripUiSwitches / UiSwitchArity are also called by the view host and dl-project-setup)

/// <summary>Reads --theme, --ui-font and --code-font from a command line.</summary>
/// <param name="pArgs">The arguments without the program name; every other argument is ignored.</param>
/// <returns>The switches; an invalid value leaves its field unset (the system value then applies).
/// The last occurrence of a switch wins.</returns>
function ParseUiSwitches(const pArgs: TArray<string>): TDLUiSwitches; // dl:ok unused-public-symbol@7ef4 -- REVIEWED 2026-12-23 EXETHEME25: the pure, tested part of the shared theme contract (DLTester area v250exetheme25; StripUiSwitches / UiSwitchArity are also called by the view host and dl-project-setup)

/// <summary>The command line without the theme switches and their values.</summary>
/// <param name="pArgs">The arguments without the program name.</param>
/// <returns>pArgs in order, minus every theme switch (and its next-argument value).</returns>
function StripUiSwitches(const pArgs: TArray<string>): TArray<string>;

/// <summary>Maps the AppsUseLightTheme registry value to a mode.</summary>
/// <param name="pFound">False when the value (or its key) does not exist.</param>
/// <param name="pValue">The DWORD value.</param>
/// <returns>dtmDark only for a present value 0; dtmLight otherwise (light is the safe default: a wrong dark guess
/// paints dark text on a dark ground).</returns>
function AppsUseLightThemeToMode(pFound: Boolean; pValue: Cardinal): TDLThemeMode; // dl:ok unused-public-symbol@b6ca -- REVIEWED 2026-12-23 EXETHEME25: the pure, tested part of the shared theme contract (DLTester area v250exetheme25; StripUiSwitches / UiSwitchArity are also called by the view host and dl-project-setup)

/// <summary>True for the WM_SETTINGCHANGE area Windows sends when the app mode (light/dark) changes.</summary>
/// <param name="pArea">The string lParam points at ('' when lParam is 0).</param>
/// <returns>pArea is 'ImmersiveColorSet' (case-insensitive).</returns>
function IsImmersiveColorSetChange(const pArea: string): Boolean; // dl:ok unused-public-symbol@bf43 -- REVIEWED 2026-12-23 EXETHEME25: the pure, tested part of the shared theme contract (DLTester area v250exetheme25; StripUiSwitches / UiSwitchArity are also called by the view host and dl-project-setup)

/// <summary>The VCL style name of a mode.</summary>
/// <param name="pMode">The mode.</param>
/// <returns>DL_STYLE_LIGHT or DL_STYLE_DARK.</returns>
function StyleNameForMode(pMode: TDLThemeMode): string; // dl:ok unused-public-symbol@b5b0 -- REVIEWED 2026-12-23 EXETHEME25: the pure, tested part of the shared theme contract (DLTester area v250exetheme25; StripUiSwitches / UiSwitchArity are also called by the view host and dl-project-setup)

/// <summary>The DevExpress skin name of a mode (used only by an exe built with DL_DEVEX).</summary>
/// <param name="pMode">The mode.</param>
/// <returns>DL_DX_SKIN_LIGHT or DL_DX_SKIN_DARK; both are skins whose header, cell and background colours follow the
/// light / dark VCL style pair, so a DevExpress grid never keeps a light header in dark mode.</returns>
function DxSkinNameForMode(pMode: TDLThemeMode): string; // dl:ok unused-public-symbol@88a0 -- EXETHEME25B: the pure, tested part of the DevExpress follow-the-style contract (DLTester area v250exetheme25)
/// <summary>Converts a LOGFONT lfHeight to points.</summary>
/// <param name="pHeight">lfHeight: negative = character height in pixels, positive = cell height, 0 = default.</param>
/// <param name="pDpi">The DPI the height was measured at; 0 or less is treated as 96.</param>
/// <returns>Rounded points; DL_FALLBACK_UI_FONT_SIZE for 0.</returns>
function LogFontHeightToPoints(pHeight, pDpi: Integer): Integer; // dl:ok unused-public-symbol@d4fa -- REVIEWED 2026-12-23 EXETHEME25: the pure, tested part of the shared theme contract (DLTester area v250exetheme25; StripUiSwitches / UiSwitchArity are also called by the view host and dl-project-setup)

/// <summary>The colour of a status meaning in a mode.</summary>
/// <param name="pKind">What the colour says.</param>
/// <param name="pMode">The mode in force.</param>
/// <returns>A darker hue for dtmLight, a lighter hue for dtmDark, so the text reads on either ground.</returns>
function SemanticColor(pKind: TDLSemanticColor; pMode: TDLThemeMode): TColor; // dl:ok unused-public-symbol@a458 -- REVIEWED 2026-12-23 EXETHEME25: the pure, tested part of the shared theme contract (DLTester area v250exetheme25; StripUiSwitches / UiSwitchArity are also called by the view host and dl-project-setup)

type
  /// <summary>The process-wide theme of a stand-alone GUI exe.</summary>
  /// <remarks>Main thread only. Init is idempotent and is also run lazily by every other member, so a form that
  /// calls ApplyToForm is themed even when its dpr forgot Init (but Init right after Application.Initialize sets the
  /// style before the first form exists, which avoids a repaint).</remarks>
  TDLTheme = class sealed
  public
    /// <summary>Reads the switches, the app mode and the system font; applies the style, Screen.MessageFont and
    /// Application.DefaultFont; starts following WM_SETTINGCHANGE.</summary>
    class procedure Init; static;
    /// <summary>Gives a form the UI font (name and size; colours stay with the style).</summary>
    /// <param name="pForm">The form; nil is ignored.</param>
    class procedure ApplyToForm(pForm: TCustomForm); static;
    /// <summary>Gives a font the code-pane face and size.</summary>
    /// <param name="pFont">The font of a code / log / raw-text control; nil is ignored. Set ParentFont False on its
    /// control first.</param>
    /// <param name="pPPI">The resolution of the window (CurrentPPI of the control on its parent); 0 = that of the main monitor.</param>
    /// <param name="pPoints">Another size than that of the user's code font; 0 = the user's.</param>
    class procedure ApplyCodeFont(pFont: TFont; pPPI: Integer = 0; pPoints: Integer = 0); static;
    /// <summary>The colour of a status meaning in the current mode.</summary>
    /// <param name="pKind">What the colour says.</param>
    /// <returns>SemanticColor(pKind, Mode).</returns>
    class function Semantic(pKind: TDLSemanticColor): TColor; static;
    /// <summary>The mode in force.</summary>
    /// <returns>The forced (--theme) or the Windows app mode.</returns>
    class function Mode: TDLThemeMode; static;
    /// <summary>The UI font in force.</summary>
    /// <returns>--ui-font, else the system message font.</returns>
    class function UiFont: TDLFontSpec; static;
    /// <summary>The code-pane font in force.</summary>
    /// <returns>--code-font, else DL_CODE_FONT_NAME / DL_CODE_FONT_SIZE.</returns>
    class function CodeFont: TDLFontSpec; static;
    /// <summary>Sets the mode for the rest of the run (as --theme does) and applies its style.</summary>
    /// <param name="pMode">The mode.</param>
    /// <remarks>Used by an exe with its own theme preference (ConvRulesEditor View > Theme).</remarks>
    class procedure ForceMode(pMode: TDLThemeMode); static;
    /// <summary>True when --theme forced the mode (or ForceMode was called).</summary>
    /// <returns>The forced flag.</returns>
    class function ModeForced: Boolean; static;
    /// <summary>Sets the UI font for the rest of the run (as --ui-font does) and applies it to Screen.MessageFont,
    /// Application.DefaultFont and every open form.</summary>
    /// <param name="pSpec">Face and size in points; ignored when not IsSet.</param>
    /// <remarks>Forms built afterwards pick it up through ApplyToForm.</remarks>
    class procedure ForceUiFont(const pSpec: TDLFontSpec); static;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows, Winapi.Messages, System.Win.Registry, System.Classes, Vcl.Themes, Vcl.Styles  // dl:ok unused-unit-in-uses@71e4 -- Vcl.Styles registers the engine of the VCL style files in its initialization; without it no .vsf style loads
{$IFDEF DL_DEVEX}
  , cxLookAndFeels, dxSkinsCore, dxSkinsDefaultPainters, dxSkinOffice2019White, dxSkinOffice2019Black
{$ENDIF}
  ;

{$R DRagLint.UI.Styles.res}

const
  PERSONALIZE_KEY = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize';
  APPS_USE_LIGHT_THEME = 'AppsUseLightTheme';
  IMMERSIVE_COLOR_SET = 'ImmersiveColorSet';
  THEME_LIGHT = 'light';
  THEME_DARK = 'dark';
  POINTS_PER_INCH = 72;
  DEFAULT_DPI = 96;
  ARITY_INLINE = 1;
  ARITY_NEXT = 2;
  { BGR: $00BBGGRR }
  LIGHT_COLORS: array[TDLSemanticColor] of TColor = ($00007000, $000060C0, $000000C0, $00A05000, $00707070);
  DARK_COLORS: array[TDLSemanticColor] of TColor = ($0080D080, $0050B0F0, $006060FF, $00F0B060, $00A0A0A0);

function TDLFontSpec.IsSet: Boolean;
begin
  Result := (Name <> '') and (Size > 0);
end;

function ParseFontSpec(const pText: string; out pSpec: TDLFontSpec): Boolean;
var
  T: string;
  P: Integer;
  N: Integer;
begin
  pSpec := Default(TDLFontSpec);
  T := Trim(pText).DeQuotedString('"').Trim;
  P := T.LastDelimiter(','); { 0-based; -1 = no comma }
  if P < 0 then
    Exit(False);
  if not TryStrToInt(Trim(T.Substring(P + 1)), N) then
    Exit(False);
  Result := (Trim(T.Substring(0, P)) <> '') and (N >= DL_FONT_SIZE_MIN) and (N <= DL_FONT_SIZE_MAX);
  if Result then
  begin
    pSpec.Name := Trim(T.Substring(0, P));
    pSpec.Size := N;
  end;
end;

function SwitchName(const pArg: string): string;
begin
  var P: Integer := Pos('=', pArg);
  Result := LowerCase(if P > 0 then Copy(pArg, 1, P - 1) else pArg);
end;

function UiSwitchArity(const pArg: string): Integer;
begin
  var N: string := SwitchName(pArg);
  if (N <> DL_SWITCH_THEME) and (N <> DL_SWITCH_UI_FONT) and (N <> DL_SWITCH_CODE_FONT) then
    Exit(0);
  Result := if pArg.Contains('=') then ARITY_INLINE else ARITY_NEXT;
end;

function ParseUiSwitches(const pArgs: TArray<string>): TDLUiSwitches;
var
  I: Integer;
  Arity: Integer;
  Value: string;
  Spec: TDLFontSpec;
begin
  Result := Default(TDLUiSwitches);
  I := 0;
  while I < Length(pArgs) do
  begin
    Arity := UiSwitchArity(pArgs[I]);
    if Arity = 0 then
    begin
      Inc(I);
      Continue;
    end;
    var N: string := SwitchName(pArgs[I]);
    var Next: string := if I + 1 < Length(pArgs) then pArgs[I + 1] else '';
    Value := if Arity = ARITY_INLINE then Copy(pArgs[I], Pos('=', pArgs[I]) + 1, MaxInt) else Next;
    if N = DL_SWITCH_THEME then
    begin
      var V: string := LowerCase(Trim(Value));
      if (V = THEME_LIGHT) or (V = THEME_DARK) then
      begin
        Result.HasTheme := True;
        Result.Theme := if V = THEME_DARK then dtmDark else dtmLight;
      end;
    end
    else if ParseFontSpec(Value, Spec) then
    begin
      if N = DL_SWITCH_UI_FONT then
        Result.UiFont := Spec
      else
        Result.CodeFont := Spec;
    end;
    Inc(I, Arity);
  end;
end;

function StripUiSwitches(const pArgs: TArray<string>): TArray<string>;
var
  L: TStringList;
  I: Integer;
begin
  L := TStringList.Create;
  try
    I := 0;
    while I < Length(pArgs) do
    begin
      var Arity: Integer := UiSwitchArity(pArgs[I]);
      if Arity = 0 then
      begin
        L.Add(pArgs[I]);
        Inc(I);
      end
      else
        Inc(I, Arity);
    end;
    Result := L.ToStringArray;
  finally
    L.Free;
  end;
end;

function AppsUseLightThemeToMode(pFound: Boolean; pValue: Cardinal): TDLThemeMode;
begin
  Result := if pFound and (pValue = 0) then dtmDark else dtmLight;
end;

function IsImmersiveColorSetChange(const pArea: string): Boolean;
begin
  Result := SameText(pArea, IMMERSIVE_COLOR_SET);
end;

function StyleNameForMode(pMode: TDLThemeMode): string;
begin
  Result := if pMode = dtmDark then DL_STYLE_DARK else DL_STYLE_LIGHT;
end;

function DxSkinNameForMode(pMode: TDLThemeMode): string;
begin
  Result := if pMode = dtmDark then DL_DX_SKIN_DARK else DL_DX_SKIN_LIGHT;
end;

function LogFontHeightToPoints(pHeight, pDpi: Integer): Integer;
begin
  if pHeight = 0 then
    Exit(DL_FALLBACK_UI_FONT_SIZE);
  var Dpi: Integer := if pDpi <= 0 then DEFAULT_DPI else pDpi;
  Result := MulDiv(Abs(pHeight), POINTS_PER_INCH, Dpi);
end;

function SemanticColor(pKind: TDLSemanticColor; pMode: TDLThemeMode): TColor;
begin
  Result := if pMode = dtmDark then DARK_COLORS[pKind] else LIGHT_COLORS[pKind];
end;

{ ---- process state (main thread) ---- }

type
  { The Application window hook needs a method of an object. }
  TDLThemeHook = class
  public
    function AppMessage(var pMsg: TMessage): Boolean;
  end;

var
  GInited: Boolean = False;
  GSwitches: TDLUiSwitches;
  GMode: TDLThemeMode = dtmLight;
  GUiFont: TDLFontSpec;
  GCodeFont: TDLFontSpec;
  GHook: TDLThemeHook = nil;

function ProcessArgs: TArray<string>;
begin
  SetLength(Result, ParamCount);
  for var I: Integer := 1 to ParamCount do
    Result[I - 1] := ParamStr(I);
end;

function ReadSystemMode: TDLThemeMode;
var
  Reg: TRegistry;
  Found: Boolean;
  Value: Cardinal;
begin
  Found := False;
  Value := 1;
  Reg := TRegistry.Create(KEY_READ);
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly(PERSONALIZE_KEY) and Reg.ValueExists(APPS_USE_LIGHT_THEME) then
    begin
      Value := Cardinal(Reg.ReadInteger(APPS_USE_LIGHT_THEME));
      Found := True;
    end;
  finally
    Reg.Free;
  end;
  Result := AppsUseLightThemeToMode(Found, Value);
end;

function ReadSystemUiFont: TDLFontSpec;
var
  Ncm: TNonClientMetrics;
begin
  Result.Name := DL_FALLBACK_UI_FONT_NAME;
  Result.Size := DL_FALLBACK_UI_FONT_SIZE;
  FillChar(Ncm, SizeOf(Ncm), 0);
  Ncm.cbSize := SizeOf(Ncm);
  if SystemParametersInfo(SPI_GETNONCLIENTMETRICS, SizeOf(Ncm), @Ncm, 0) and (Ncm.lfMessageFont.lfFaceName[0] <> #0) then
  begin
    { SPI_GETNONCLIENTMETRICS answers at the SYSTEM dpi, whatever the process awareness }
    Result.Name := string(Ncm.lfMessageFont.lfFaceName);
    Result.Size := LogFontHeightToPoints(Ncm.lfMessageFont.lfHeight, Integer(GetDpiForSystem));
  end;
end;

{ pPPI: the resolution of the window that has the font. TFont.Size counts in that of the main monitor. }
procedure SetFontSpec(pFont: TFont; const pSpec: TDLFontSpec; pPPI: Integer = 0);
begin
  if not Assigned(pFont) then
    Exit;
  pFont.Name := pSpec.Name;
  if pPPI > 0 then
    pFont.Height := -MulDiv(pSpec.Size, pPPI, POINTS_PER_INCH)
  else
    pFont.Size := pSpec.Size;
end;

{$IFDEF DL_DEVEX}
procedure ApplyDxSkin;
begin
  { EXETHEME25B: DevExpress controls (the field-repo cxGrid) paint themselves and ignore a VCL style, so their look and
    feel is set to the skin that matches the mode: skins on, native (OS theme) painting off. }
  RootLookAndFeel.BeginUpdate;
  try
    RootLookAndFeel.NativeStyle := False;
    RootLookAndFeel.SkinName := DxSkinNameForMode(GMode);
  finally
    RootLookAndFeel.EndUpdate;
  end;
end;
{$ENDIF}

procedure ApplyStyle;
begin
  { False only when the style resource is missing; the system style then stays, which is readable. }
  TStyleManager.TrySetStyle(StyleNameForMode(GMode), False);
{$IFDEF DL_DEVEX}
  ApplyDxSkin;
{$ENDIF}
end;

procedure ApplyUiFontEverywhere;
begin
  SetFontSpec(Screen.MessageFont, GUiFont);
  SetFontSpec(Application.DefaultFont, GUiFont);
end;

function TDLThemeHook.AppMessage(var pMsg: TMessage): Boolean;
begin
  Result := False;
  if pMsg.Msg <> WM_SETTINGCHANGE then
    Exit;
  var Area: string := if pMsg.LParam <> 0 then string(PChar(pMsg.LParam)) else '';
  if (not GSwitches.HasTheme) and IsImmersiveColorSetChange(Area) then
  begin
    var NewMode: TDLThemeMode := ReadSystemMode;
    if NewMode <> GMode then
    begin
      GMode := NewMode;
      ApplyStyle;
    end;
  end
  else if (not GSwitches.UiFont.IsSet) and (pMsg.WParam = SPI_SETNONCLIENTMETRICS) then
  begin
    GUiFont := ReadSystemUiFont;
    ApplyUiFontEverywhere;
    for var I: Integer := 0 to Screen.FormCount - 1 do
      SetFontSpec(Screen.Forms[I].Font, GUiFont, Screen.Forms[I].CurrentPPI);
  end;
end;

class procedure TDLTheme.Init;
begin
  if GInited then
    Exit;
  GInited := True;
  GSwitches := ParseUiSwitches(ProcessArgs);
  GMode := if GSwitches.HasTheme then GSwitches.Theme else ReadSystemMode;
  GUiFont := if GSwitches.UiFont.IsSet then GSwitches.UiFont else ReadSystemUiFont;
  if GSwitches.CodeFont.IsSet then
    GCodeFont := GSwitches.CodeFont
  else
  begin
    GCodeFont.Name := DL_CODE_FONT_NAME;
    GCodeFont.Size := DL_CODE_FONT_SIZE;
  end;
  ApplyStyle;
  ApplyUiFontEverywhere;
  GHook := TDLThemeHook.Create;
  Application.HookMainWindow(GHook.AppMessage);
end;

class procedure TDLTheme.ApplyToForm(pForm: TCustomForm);
begin
  Init;
  if Assigned(pForm) then
    SetFontSpec(pForm.Font, GUiFont, pForm.CurrentPPI);
end;

class procedure TDLTheme.ApplyCodeFont(pFont: TFont; pPPI, pPoints: Integer);
begin
  Init;
  var Spec: TDLFontSpec := GCodeFont;
  if pPoints > 0 then
    Spec.Size := pPoints;
  SetFontSpec(pFont, Spec, pPPI);
end;

class function TDLTheme.Semantic(pKind: TDLSemanticColor): TColor;
begin
  Init;
  Result := SemanticColor(pKind, GMode);
end;

class function TDLTheme.Mode: TDLThemeMode;
begin
  Init;
  Result := GMode;
end;

class function TDLTheme.UiFont: TDLFontSpec;
begin
  Init;
  Result := GUiFont;
end;

class function TDLTheme.CodeFont: TDLFontSpec;
begin
  Init;
  Result := GCodeFont;
end;

class procedure TDLTheme.ForceMode(pMode: TDLThemeMode);
begin
  Init;
  GSwitches.HasTheme := True;
  GSwitches.Theme := pMode;
  GMode := pMode;
  ApplyStyle;
end;

class function TDLTheme.ModeForced: Boolean;
begin
  Init;
  Result := GSwitches.HasTheme;
end;

class procedure TDLTheme.ForceUiFont(const pSpec: TDLFontSpec);
begin
  Init;
  if not pSpec.IsSet then
    Exit;
  GSwitches.UiFont := pSpec;
  GUiFont := pSpec;
  ApplyUiFontEverywhere;
  for var I: Integer := 0 to Screen.FormCount - 1 do
    SetFontSpec(Screen.Forms[I].Font, GUiFont, Screen.Forms[I].CurrentPPI);
end;

initialization

finalization
  if Assigned(GHook) then
  begin
    if Assigned(Application) then
      Application.UnhookMainWindow(GHook.AppMessage);
    FreeAndNil(GHook);
  end;

end.
