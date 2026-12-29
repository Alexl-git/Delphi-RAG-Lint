unit DRagLint.Report.FontsInstalled;

{ drag-lint 2.7 -- lane FONTS27: which fonts Windows has on this machine. Reads the font list of the screen and the registry list of
  names Windows replaces (MS Shell Dlg); changes nothing. }

interface

type
  /// <summary>Answers whether this machine has a font.</summary>
  /// <param name="pName">The font name.</param>
  /// <param name="pSubstitute">Receives the font Windows takes instead; '' when there is none.</param>
  /// <returns>True when the font is installed.</returns>
  TFontLookup = reference to function(const pName: string; out pSubstitute: string): Boolean;

  /// <summary>Is a font on this PC?</summary>
  TFontState = (
    /// <summary>Installed, for the user or for all; also under its name in another language.</summary>
    fstInstalled,
    /// <summary>A name Windows itself keeps for another font (MS Shell Dlg, Helv), and that font is there.</summary>
    fstAlias,
    /// <summary>Not here: Windows draws another font.</summary>
    fstMissing);

  /// <summary>A font name on this PC.</summary>
  TFontOnThisPC = record
    /// <summary>Is it here?</summary>
    State: TFontState;
    /// <summary>The font Windows draws for it; '' for fstInstalled, and when Windows does not tell.</summary>
    DrawnWith: string;
  end;

/// <summary>Says whether a font is on this PC, and which one Windows draws when it is not.</summary>
/// <param name="pLookup">Says whether a font is installed; nil = every font is.</param>
/// <param name="pName">The font name; an @ in front, for vertical text, does not count.</param>
/// <returns>The answer. The one place that decides it: font-report, Form Check and the lint rule use it.</returns>
function LookAtFont(const pLookup: TFontLookup; const pName: string): TFontOnThisPC;

/// <summary>Is a font name a Chinese or Japanese one whose bytes were read as Latin letters?</summary>
/// <param name="pName">The name.</param>
/// <returns>True when at least every third character is one that such a reading leaves behind; nobody can tell the font from it.</returns>
function IsGarbledFontName(const pName: string): Boolean;

/// <summary>Finds an installed font whose name goes on where another name stops, or differs only in case and spaces.</summary>
/// <param name="pName">The name of a font that is not here, such as Segoe UI Variable.</param>
/// <returns>The shortest such name (Segoe UI Variable Text), '' when there is none.</returns>
function SimilarFont(const pName: string): string;

/// <summary>Reads the installed fonts once and answers from that list.</summary>
/// <returns>The lookup. It compares names without case, on the 31 characters Windows keeps of a font name.</returns>
function InstalledFontLookup: TFontLookup;

implementation

uses
  System.SysUtils
, System.Math
, System.Classes
, System.Win.Registry
, System.Generics.Collections
, Winapi.Windows
  ;

const
  { the name the VCL replaces with its own font before it asks Windows (Vcl.Graphics) }
  VCL_DEFAULT = 'Default';
  VCL_DEFAULT_FONT = 'Tahoma';
  { Latin letters with a sign, and the signs of the Windows code page: what is left of double-byte letters read one by one }
  ODD_FIRST = $80;
  ODD_LAST = $2122;
  ODD_SHARE = 3;
  SUBSTITUTES_KEY = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\FontSubstitutes';

type
  TNameSet = TDictionary<string, Boolean>;

  { The lookup closure keeps this object, and with it both lists, alive. }
  IInstalledFonts = interface
    ['{5B0E6C52-3F0B-4B63-9C61-2B8C7C2B6E57}']
    function Has(const pName: string; out pSubstitute: string): Boolean;
  end;

  TInstalledFonts = class(TInterfacedObject, IInstalledFonts)
  private
    FNames: TNameSet;
    FSubstitutes: TDictionary<string, string>;
    procedure ReadSubstitutes;
  public
    constructor Create;
    destructor Destroy; override;
    function Has(const pName: string; out pSubstitute: string): Boolean;
  end;

function FaceKey(const pName: string): string;
begin
  Result:= AnsiLowerCase(Copy(pName, 1, LF_FACESIZE - 1));
end;

{ A family can also be asked for by its name in another language, which the list does not hold. }
function OnAnyFont(var pFont: TLogFont; var pMetric: TTextMetric; pType: Integer; pFound: LPARAM): Integer; stdcall;
begin
  PBoolean(pFound)^:= True;
  Result:= 0;
end;

function WindowsFinds(const pName: string): Boolean;
begin
  Result:= False;
  if pName = '' then
    Exit; { an empty name asks for all fonts }
  var Wanted:= Default(TLogFont);
  Wanted.lfCharSet:= DEFAULT_CHARSET;
  StrPLCopy(Wanted.lfFaceName, pName, LF_FACESIZE - 1);
  var DC:= CreateCompatibleDC(0);
  try
    EnumFontFamiliesEx(DC, Wanted, @OnAnyFont, LPARAM(@Result), 0);
  finally
    DeleteDC(DC);
  end;
end;

{ The font Windows takes for a name. }
function DrawnFont(const pName: string): string;
begin
  Result:= '';
  var DC:= CreateCompatibleDC(0);
  var Wanted:= Default(TLogFont);
  Wanted.lfHeight:= -12;
  Wanted.lfCharSet:= DEFAULT_CHARSET;
  StrPLCopy(Wanted.lfFaceName, pName, LF_FACESIZE - 1);
  var Font:= CreateFontIndirect(Wanted);
  var Before:= SelectObject(DC, Font);
  try
    var Face: array[0..LF_FACESIZE - 1] of Char;
    if (Before <> 0) and (GetTextFace(DC, LF_FACESIZE, Face) > 0) then
      Result:= Face;
  finally
    if Before <> 0 then
      SelectObject(DC, Before);
    DeleteObject(Font);
    DeleteDC(DC);
  end;
end;

function IsGarbledFontName(const pName: string): Boolean;
begin
  var Odd:= 0;
  for var Letter in pName do
    if InRange(Ord(Letter), ODD_FIRST, ODD_LAST) then
      Inc(Odd);
  Result:= (Odd > 0) and (Odd * ODD_SHARE >= pName.Length);
end;

function LookAtFont(const pLookup: TFontLookup; const pName: string): TFontOnThisPC;
begin
  Result:= Default(TFontOnThisPC);
  var Name:= pName.TrimLeft(['@']);
  var Unused: string;
  if SameText(Name, VCL_DEFAULT) then
  begin
    Result.State:= fstAlias;
    Result.DrawnWith:= VCL_DEFAULT_FONT;
    Exit;
  end;
  if not Assigned(pLookup) or pLookup(Name, Result.DrawnWith) then
    Exit;
  Result.State:= if (Result.DrawnWith <> '') and pLookup(Result.DrawnWith, Unused) then fstAlias else fstMissing;
  if Result.State = fstMissing then
    Result.DrawnWith:= DrawnFont(Name);
end;

function OnFont(var pFont: TLogFont; var pMetric: TTextMetric; pType: Integer; pNames: LPARAM): Integer; stdcall;
begin
  TNameSet(pNames).AddOrSetValue(FaceKey(pFont.lfFaceName), True);
  Result:= 1;
end;

function OnName(var pFont: TLogFont; var pMetric: TTextMetric; pType: Integer; pNames: LPARAM): Integer; stdcall;
begin
  TStringList(pNames).Add(pFont.lfFaceName);
  Result:= 1;
end;

{ Lower case, without spaces. }
function LooseKey(const pName: string): string;
begin
  Result:= AnsiLowerCase(pName.Replace(' ', ''));
end;

function SimilarFont(const pName: string): string;
begin
  Result:= '';
  var Key:= LooseKey(pName);
  if Key = '' then
    Exit;
  var Names:= TStringList.Create(dupIgnore, True, False);
  var DC:= CreateCompatibleDC(0);
  try
    var Wanted:= Default(TLogFont);
    Wanted.lfCharSet:= DEFAULT_CHARSET;
    EnumFontFamiliesEx(DC, Wanted, @OnName, LPARAM(Names), 0);
    for var Name in Names do
      if LooseKey(Name).StartsWith(Key) and ((Result = '') or (Name.Length < Result.Length)) then
        Result:= Name;
  finally
    DeleteDC(DC);
    Names.Free;
  end;
end;

constructor TInstalledFonts.Create;
begin
  inherited Create;
  FNames:= TNameSet.Create;
  FSubstitutes:= TDictionary<string, string>.Create;
  var Wanted:= Default(TLogFont);
  Wanted.lfCharSet:= DEFAULT_CHARSET;
  var Screen:= GetDC(0);
  try
    EnumFontFamiliesEx(Screen, Wanted, @OnFont, LPARAM(FNames), 0);
  finally
    ReleaseDC(0, Screen);
  end;
  ReadSubstitutes;
end;

destructor TInstalledFonts.Destroy;
begin
  FSubstitutes.Free;
  FNames.Free;
  inherited;
end;

{ A name may carry a charset behind a comma (Arial CE,238); the name alone is what a program asks for. }
procedure TInstalledFonts.ReadSubstitutes;
begin
  var Reg:= TRegistry.Create(KEY_READ);
  var Values:= TStringList.Create;
  try
    Reg.RootKey:= HKEY_LOCAL_MACHINE;
    if not Reg.OpenKeyReadOnly(SUBSTITUTES_KEY) then
      Exit;
    Reg.GetValueNames(Values);
    for var Value in Values do
      if Reg.GetDataType(Value) in [rdString, rdExpandString] then
        FSubstitutes.AddOrSetValue(FaceKey(Value.Split([','])[0]), Reg.ReadString(Value).Split([','])[0]);
  finally
    Values.Free;
    Reg.Free;
  end;
end;

function TInstalledFonts.Has(const pName: string; out pSubstitute: string): Boolean;
begin
  pSubstitute:= '';
  Result:= FNames.ContainsKey(FaceKey(pName));
  if not Result and not FSubstitutes.TryGetValue(FaceKey(pName), pSubstitute) then
    Result:= WindowsFinds(pName);
end;

function InstalledFontLookup: TFontLookup;
begin
  var Fonts: IInstalledFonts:= TInstalledFonts.Create;
  Result:= function(const pName: string; out pSubstitute: string): Boolean
    begin
      Result:= Fonts.Has(pName, pSubstitute);
    end;
end;

end.