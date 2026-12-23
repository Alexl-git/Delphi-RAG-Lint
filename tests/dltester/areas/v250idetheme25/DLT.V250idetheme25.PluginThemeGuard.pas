unit DLT.V250idetheme25.PluginThemeGuard;

/// <summary>Every IDE plugin window follows the IDE theme and fonts (IDETHEME25, 2.5): a source guard over src\delphi-plugin.</summary>
/// <remarks>No engine call: reads the plugin's .pas and .dfm files of this tree. A line carrying "theme-ok:" (with a
/// reason) is exempt. Category v250idetheme25. Checks: every TForm / TCustomForm class of the plugin is passed to
/// ApplyIdeTheme / ThemeForm; every TForm.CreateNew dialog is themed before its routine ends; no raw VCL / native
/// message, input or task dialog; no fixed font name or literal size; no hard-coded colour.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Source guard: a new plugin form, dialog, font or colour cannot ship unthemed.</summary>
  [TestFixture]
  [Category('v250idetheme25')]
  TDLV250idetheme25PluginThemeGuardTest = class
  strict private
    FClasses: TArray<string>;
    FCreateNew: Integer;
    FUnthemedClasses: TArray<string>;
    FUnthemedDialogs: TArray<string>;
    FRawDialogs: TArray<string>;
    FFixedFonts: TArray<string>;
    FDfmFonts: TArray<string>;
    FFixedColors: TArray<string>;
    FUnits: Integer;
  public
    /// <summary>Scans the plugin folder once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>POSITIVE CONTROL: the scan saw the plugin (over 100 units, over 12 form classes).</summary>
    [Test] procedure ControlScanSawForms;
    /// <summary>POSITIVE CONTROL: the scan saw over 5 TForm.CreateNew dialogs.</summary>
    [Test] procedure ControlScanSawDialogs;
    /// <summary>Every TForm / TCustomForm class is passed to ApplyIdeTheme or ThemeForm.</summary>
    [Test] procedure EveryFormClassThemed;
    /// <summary>Every TForm.CreateNew dialog is themed before its routine ends.</summary>
    [Test] procedure EveryCreateNewDialogThemed;
    /// <summary>No ShowMessage / MessageDlg / InputQuery / InputBox / MessageBox / TTaskDialog: the Ide* helpers instead.</summary>
    [Test] procedure NoRawDialogs;
    /// <summary>No Font.Name set to a literal or constant, no literal Font.Size / Font.Height.</summary>
    [Test] procedure NoFixedFontInPas;
    /// <summary>No .dfm of the plugin fixes Font.Name or Font.Height.</summary>
    [Test] procedure NoFixedFontInDfm;
    /// <summary>No Color / Font.Color / Brush.Color / Pen.Color set to a colour constant or literal.</summary>
    [Test] procedure NoHardcodedColor;
    /// <summary>POSITIVE CONTROL: the scanner flags each kind of defect in a synthetic unit exactly once (a ShowMessage inside a two-line comment is not counted).</summary>
    [Test] procedure ControlScannerFlagsDefects;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  CExempt = 'theme-ok:';
  CHookUnit = 'DragLint.Plugin.ThemeHook.pas';
  CMinUnits = 100;
  CMinClasses = 12;
  CMinDialogs = 5;
  CThemeCall = '\b(ApplyIdeTheme|ThemeForm)\(\s*';
  CRawDialog = '(?<![\w.])(ShowMessage|ShowMessageFmt|MessageDlg|MessageDlgPos|TaskMessageDlg|InputQuery|InputBox|MessageBox)\s*\(|\bTTaskDialog\.Create\b';
  CFixedFont = '\bFont\.Name\s*:=\s*(''|[A-Z][A-Z0-9]*_[A-Z0-9_]+\b)|\bFont\.(Size|Height)\s*:=\s*-?\d+\s*;';
  CFixedColor = '\b(Color|Font\.Color|Brush\s*\.Color|Pen\s*\.Color)\s*:=\s*(cl(?!None\b|Default\b)\w+|\$[0-9A-Fa-f]{6,8})\s*;';
  CSynthetic = '''
unit Bad;
interface
uses Vcl.Forms;
type
  TBadForm = class(TForm)
  end;
implementation
procedure Run;
var
  F: TForm;
begin
  F:= TForm.CreateNew(nil);
  F.Font.Name:= 'Tahoma';
  F.Color:= clWhite;
  ShowMessage('x');
  { a comment that names ShowMessage('y') over
    two lines is not a call }
  F.ShowModal;
end;
end.
''';

// The code of a line: string literals blanked, brace comments (which may span lines: pInBrace carries the state)
// and the line comment removed; '' when nothing is left.
function CodeOf(const pLine: string; var pInBrace: Boolean): string;
var
  Sb: TStringBuilder;
  I: Integer;
  InStr: Boolean;
begin
  Sb:= TStringBuilder.Create;
  try
    InStr:= False;
    I:= 1;
    while I <= Length(pLine) do
    begin
      var C: Char:= pLine[I];
      if pInBrace then
      begin
        if C = '}' then pInBrace:= False;
      end
      else if InStr then
      begin
        if C = '''' then
        begin
          InStr:= False;
          Sb.Append('''');
        end;
      end
      else if C = '''' then
      begin
        InStr:= True;
        Sb.Append('''');
      end
      else if C = '{' then pInBrace:= True
      else if (C = '/') and (I < Length(pLine)) and (pLine[I + 1] = '/') then Break
      else Sb.Append(C);
      Inc(I);
    end;
    Result:= Sb.ToString;
    if Result.Trim = '' then Result:= '';
  finally
    Sb.Free;
  end;
end;

type
  TScan = record
    Classes, UnthemedDialogs, RawDialogs, FixedFonts, FixedColors: TArray<string>;
    CreateNew: Integer;
  end;

{ Scans one unit's lines; pName labels the findings. }
procedure ScanUnit(const pName: string; const pLines: TArray<string>; pHookUnit: Boolean; var pScan: TScan);
begin
  var InBrace: Boolean:= False;
  for var I: Integer:= 0 to High(pLines) do
  begin
    var Raw: string:= pLines[I];
    var Code: string:= CodeOf(Raw, InBrace);
    if Raw.Contains(CExempt) then Continue;
    if Code = '' then Continue;
    var Where: string:= Format('%s:%d: %s', [pName, I + 1, Raw.Trim]);
    var M: TMatch:= TRegEx.Match(Raw, '^\s*(T\w+)\s*=\s*class\((TForm|TCustomForm)\)\s*(?!;)');
    if M.Success then pScan.Classes:= pScan.Classes + [M.Groups[1].Value];
    M:= TRegEx.Match(Code, '(\w+)\s*:=\s*TForm\.CreateNew\(');
    if M.Success then
    begin
      Inc(pScan.CreateNew);
      var Themed: Boolean:= False;
      var J: Integer:= I + 1;
      while (J <= High(pLines)) and not pLines[J].StartsWith('end;') do
      begin
        if TRegEx.IsMatch(pLines[J], CThemeCall + M.Groups[1].Value + '\s*,') then Themed:= True;
        Inc(J);
      end;
      if not Themed then pScan.UnthemedDialogs:= pScan.UnthemedDialogs + [Where];
    end;
    if not pHookUnit and TRegEx.IsMatch(Code, CRawDialog) then pScan.RawDialogs:= pScan.RawDialogs + [Where];
    if TRegEx.IsMatch(Raw, CFixedFont) and TRegEx.IsMatch(Code, '\bFont\.') then pScan.FixedFonts:= pScan.FixedFonts + [Where];
    if TRegEx.IsMatch(Code, CFixedColor) then pScan.FixedColors:= pScan.FixedColors + [Where];
  end;
end;

{ The classes of pClasses that no theme call in pAll names (or, in their own unit, themes by ClassType). }
function Unthemed(const pClasses: TArray<string>; const pAll: string): TArray<string>;
begin
  Result:= [];
  for var C: string in pClasses do
    if not TRegEx.IsMatch(pAll, CThemeCall + '\w+\s*,\s*' + C + '\s*\)') then
      Result:= Result + [C];
end;

procedure TDLV250idetheme25PluginThemeGuardTest.SetupFixture;
begin
  var Plug: string:= TDLPaths.Repo('src\delphi-plugin');
  var Scan: TScan:= Default(TScan);
  var All: string:= '';
  for var F: string in TDirectory.GetFiles(Plug, '*.pas') do
  begin
    Inc(FUnits);
    var Text: string:= TFile.ReadAllText(F, TEncoding.ANSI);
    All:= All + Text;
    ScanUnit(TPath.GetFileName(F), Text.Replace(#13, '').Split([#10]), SameText(TPath.GetFileName(F), CHookUnit), Scan);
  end;
  { a unit that themes a form by its ClassType (FieldSelectDialog's RunForm) themes every class it declares }
  FClasses:= Scan.Classes;
  FUnthemedClasses:= [];
  for var C: string in Unthemed(Scan.Classes, All) do
  begin
    var Own: Boolean:= False;
    for var F: string in TDirectory.GetFiles(Plug, '*.pas') do
    begin
      var Text: string:= TFile.ReadAllText(F, TEncoding.ANSI);
      if TRegEx.IsMatch(Text, '^\s*' + C + '\s*=\s*class\(', [roMultiLine]) and
        TRegEx.IsMatch(Text, '\w+\(\s*\w+\s*,\s*TCustomFormClass\(\w+\.ClassType\)\s*\)') then Own:= True;
    end;
    if not Own then FUnthemedClasses:= FUnthemedClasses + [C];
  end;
  FCreateNew:= Scan.CreateNew;
  FUnthemedDialogs:= Scan.UnthemedDialogs;
  FRawDialogs:= Scan.RawDialogs;
  FFixedFonts:= Scan.FixedFonts;
  FFixedColors:= Scan.FixedColors;
  FDfmFonts:= [];
  for var F: string in TDirectory.GetFiles(Plug, '*.dfm') do
  begin
    var Lines: TArray<string>:= TFile.ReadAllText(F, TEncoding.ANSI).Replace(#13, '').Split([#10]);
    for var I: Integer:= 0 to High(Lines) do
      if TRegEx.IsMatch(Lines[I], '^\s*Font\.(Name|Height)\s*=') then
        FDfmFonts:= FDfmFonts + [Format('%s:%d: %s', [TPath.GetFileName(F), I + 1, Lines[I].Trim])];
  end;
end;

procedure TDLV250idetheme25PluginThemeGuardTest.ControlScanSawForms;
begin
  Assert.IsTrue((FUnits > CMinUnits) and (Length(FClasses) > CMinClasses), Format('%d units, %d form classes', [FUnits, Length(FClasses)]));
end;

procedure TDLV250idetheme25PluginThemeGuardTest.ControlScanSawDialogs;
begin
  Assert.IsTrue(FCreateNew > CMinDialogs, FCreateNew.ToString + ' CreateNew dialogs');
end;

procedure TDLV250idetheme25PluginThemeGuardTest.EveryFormClassThemed;
begin
  Assert.AreEqual('', string.Join(' | ', FUnthemedClasses), 'form classes never passed to ApplyIdeTheme / ThemeForm');
end;

procedure TDLV250idetheme25PluginThemeGuardTest.EveryCreateNewDialogThemed;
begin
  Assert.AreEqual('', string.Join(' | ', FUnthemedDialogs), 'TForm.CreateNew dialogs not themed');
end;

procedure TDLV250idetheme25PluginThemeGuardTest.NoRawDialogs;
begin
  Assert.AreEqual('', string.Join(' | ', FRawDialogs), 'raw VCL / native dialogs (use IdeShowMessage / IdeMessageDlg / IdeInputQuery / IdeChoiceDlg)');
end;

procedure TDLV250idetheme25PluginThemeGuardTest.NoFixedFontInPas;
begin
  Assert.AreEqual('', string.Join(' | ', FFixedFonts), 'fixed fonts (use the IDE UI font / ThemeCodeFont, or mark theme-ok: with a reason)');
end;

procedure TDLV250idetheme25PluginThemeGuardTest.NoFixedFontInDfm;
begin
  Assert.AreEqual('', string.Join(' | ', FDfmFonts), 'fixed fonts in a .dfm');
end;

procedure TDLV250idetheme25PluginThemeGuardTest.NoHardcodedColor;
begin
  Assert.AreEqual('', string.Join(' | ', FFixedColors), 'hard-coded colours (use ThemeColor / ThemedColor / ThemeStatusColor, or theme-ok:)');
end;

procedure TDLV250idetheme25PluginThemeGuardTest.ControlScannerFlagsDefects;
begin
  var Scan: TScan:= Default(TScan);
  ScanUnit('Bad.pas', CSynthetic.Replace(#13, '').Split([#10]), False, Scan);
  var Classes: TArray<string>:= Unthemed(Scan.Classes, CSynthetic);
  Assert.IsTrue((Length(Classes) = 1) and (Length(Scan.UnthemedDialogs) = 1) and (Length(Scan.RawDialogs) = 1) and
    (Length(Scan.FixedFonts) = 1) and (Length(Scan.FixedColors) = 1),
    Format('classes %d, dialogs %d, raw %d, fonts %d, colours %d', [Length(Classes), Length(Scan.UnthemedDialogs),
    Length(Scan.RawDialogs), Length(Scan.FixedFonts), Length(Scan.FixedColors)]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250idetheme25PluginThemeGuardTest);

end.
