unit DLT.V250idetheme25.PluginThemeGuard;

/// <summary>Every IDE plugin window follows the IDE theme and fonts (IDETHEME25, 2.5): a source guard over src\delphi-plugin.</summary>
/// <remarks>No engine call: reads the plugin's .pas and .dfm files of this tree. A line carrying "theme-ok:" (with a
/// reason) is exempt. Category v250idetheme25. Checks: every TForm / TCustomForm class of the plugin is passed to
/// ApplyIdeTheme / ThemeForm; every TForm.CreateNew / CreateScaledNew / NewScaledDialog dialog is themed before its routine ends; no raw VCL / native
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
    /// <summary>POSITIVE CONTROL: the scan saw over 3 TForm.CreateNew dialogs.</summary>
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
  CMinDialogs = 3;  { 2.7: the pick, check-box and class lists share one builder in DragLint.Plugin.Dialogs }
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
function CodeOf(const pLine: string; var pInBrace: Boolean): string;  // dl:ok boolean-flag-parameter@7643 -- REVIEWED 2026-12-23 IDETHEME25: pInBrace is the scanner state carried from line to line, not a mode switch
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
        pInBrace:= C <> '}'
      else if InStr then
      begin
        InStr:= C <> '''';
        if not InStr then Sb.Append(C);
      end
      else
        case C of
          '''':
            begin
              InStr:= True;
              Sb.Append(C);
            end;
          '{': pInBrace:= True;
          '/': if (I < Length(pLine)) and (pLine[I + 1] = '/') then I:= Length(pLine) else Sb.Append(C);
        else
          Sb.Append(C);
        end;
      Inc(I);
    end;
    Result:= Sb.ToString;
    if Result.Trim.IsEmpty then Result:= '';
  finally
    Sb.Free;
  end;
end;

type
  TScan = record
    Classes: TArray<string>;
    UnthemedDialogs: TArray<string>;
    RawDialogs: TArray<string>;
    FixedFonts: TArray<string>;
    FixedColors: TArray<string>;
    CreateNew: Integer;
  end;

  { The scanner's patterns, compiled once. }
  TRx = record
    FormClass: TRegEx;
    CreateNew: TRegEx;
    RawDialog: TRegEx;
    FixedFont: TRegEx;
    FontRef: TRegEx;
    FixedColor: TRegEx;
    DfmFont: TRegEx;
    ByClassType: TRegEx;
    class function Make: TRx; static;
  end;

class function TRx.Make: TRx;
begin
  Result.FormClass:= TRegEx.Create('^\s*(T\w+)\s*=\s*class\((TForm|TCustomForm)\)\s*(?!;)');
  Result.CreateNew:= TRegEx.Create('(\w+)\s*:=\s*(TForm\.Create(Scaled)?New|NewScaledDialog)\(');
  Result.RawDialog:= TRegEx.Create(CRawDialog);
  Result.FixedFont:= TRegEx.Create(CFixedFont);
  Result.FontRef:= TRegEx.Create('\bFont\.');
  Result.FixedColor:= TRegEx.Create(CFixedColor);
  Result.DfmFont:= TRegEx.Create('^\s*Font\.(Name|Height)\s*=');
  Result.ByClassType:= TRegEx.Create('\w+\(\s*\w+\s*,\s*TCustomFormClass\(\w+\.ClassType\)\s*\)');
end;

{ True when the routine that starts after line pFrom themes pVar before its first column-0 'end;'. }
function ThemedBeforeEnd(const pLines: TArray<string>; pFrom: Integer; const pVar: string): Boolean;
begin
  var Call: TRegEx:= TRegEx.Create(CThemeCall + pVar + '\s*,');
  Result:= False;
  var J: Integer:= pFrom + 1;
  while not Result and (J <= High(pLines)) and not pLines[J].StartsWith('end;') do
  begin
    Result:= Call.IsMatch(pLines[J]);
    Inc(J);
  end;
end;

{ Scans one unit's lines; pName labels the findings. The hook unit itself may build VCL dialogs. }
procedure ScanUnit(const pRx: TRx; const pName: string; const pLines: TArray<string>; var pScan: TScan);
begin
  var InBrace: Boolean:= False;
  var HookUnit: Boolean:= SameText(pName, CHookUnit);
  for var I: Integer:= 0 to High(pLines) do
  begin
    var Raw: string:= pLines[I];
    var Code: string:= CodeOf(Raw, InBrace);
    if Raw.Contains(CExempt) or Code.IsEmpty then Continue;
    var Where: string:= Format('%s:%d: %s', [pName, I + 1, Raw.Trim]);
    var M: TMatch:= pRx.FormClass.Match(Raw);
    if M.Success then pScan.Classes:= pScan.Classes + [M.Groups[1].Value];
    M:= pRx.CreateNew.Match(Code);
    if M.Success then
    begin
      Inc(pScan.CreateNew);
      if not ThemedBeforeEnd(pLines, I, M.Groups[1].Value) then pScan.UnthemedDialogs:= pScan.UnthemedDialogs + [Where];
    end;
    if not HookUnit and pRx.RawDialog.IsMatch(Code) then pScan.RawDialogs:= pScan.RawDialogs + [Where];
    if pRx.FixedFont.IsMatch(Raw) and pRx.FontRef.IsMatch(Code) then pScan.FixedFonts:= pScan.FixedFonts + [Where];
    if pRx.FixedColor.IsMatch(Code) then pScan.FixedColors:= pScan.FixedColors + [Where];
  end;
end;

{ The classes of pClasses that no theme call in pAll names. }
function Unthemed(const pClasses: TArray<string>; const pAll: string): TArray<string>;
begin
  Result:= [];
  for var C: string in pClasses do
  begin
    var Named: TRegEx:= TRegEx.Create(CThemeCall + '\w+\s*,\s*' + C + '\s*\)');
    if not Named.IsMatch(pAll) then Result:= Result + [C];
  end;
end;

procedure TDLV250idetheme25PluginThemeGuardTest.SetupFixture;
begin
  var Rx: TRx:= TRx.Make;
  var Plug: string:= TDLPaths.Repo('src\delphi-plugin');
  var Scan: TScan:= Default(TScan);
  var Texts: TArray<string>:= [];
  for var F: string in TDirectory.GetFiles(Plug, '*.pas') do
  begin
    Inc(FUnits);
    var Text: string:= TFile.ReadAllText(F, TEncoding.ANSI);
    Texts:= Texts + [Text];
    ScanUnit(Rx, TPath.GetFileName(F), Text.Replace(#13, '').Split([#10]), Scan);
  end;
  { a unit that themes a form by its ClassType (FieldSelectDialog's RunForm) themes every class it declares }
  FClasses:= Scan.Classes;
  FUnthemedClasses:= [];
  for var C: string in Unthemed(Scan.Classes, string.Join(#10, Texts)) do
  begin
    var Decl: TRegEx:= TRegEx.Create('^\s*' + C + '\s*=\s*class\(', [roMultiLine]);
    var Own: Boolean:= False;
    for var Text: string in Texts do
      Own:= Own or (Decl.IsMatch(Text) and Rx.ByClassType.IsMatch(Text));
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
      if Rx.DfmFont.IsMatch(Lines[I]) then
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
  ScanUnit(TRx.Make, 'Bad.pas', CSynthetic.Replace(#13, '').Split([#10]), Scan);
  var Classes: TArray<string>:= Unthemed(Scan.Classes, CSynthetic);
  Assert.IsTrue((Length(Classes) = 1) and (Length(Scan.UnthemedDialogs) = 1) and (Length(Scan.RawDialogs) = 1) and
    (Length(Scan.FixedFonts) = 1) and (Length(Scan.FixedColors) = 1),
    Format('classes %d, dialogs %d, raw %d, fonts %d, colours %d', [Length(Classes), Length(Scan.UnthemedDialogs),
    Length(Scan.RawDialogs), Length(Scan.FixedFonts), Length(Scan.FixedColors)]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250idetheme25PluginThemeGuardTest);

end.
