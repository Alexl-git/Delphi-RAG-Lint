unit DRagLint.Report.FontsInstalled;

{ drag-lint 2.7 -- lane FONTS27: which fonts Windows has on this machine. Reads the font list of the screen and the registry list of
  names Windows replaces (MS Shell Dlg); changes nothing. }

interface

uses
  DRagLint.Report.Fonts;

/// <summary>Reads the installed fonts once and answers from that list.</summary>
/// <returns>The lookup. It compares names without case, on the 31 characters Windows keeps of a font name.</returns>
function InstalledFontLookup: TFontLookup;

implementation

uses
  System.SysUtils
, System.Classes
, System.Win.Registry
, System.Generics.Collections
, Winapi.Windows
  ;

const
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

function OnFont(var pFont: TLogFont; var pMetric: TTextMetric; pType: Integer; pNames: LPARAM): Integer; stdcall;
begin
  TNameSet(pNames).AddOrSetValue(FaceKey(pFont.lfFaceName), True);
  Result:= 1;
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
  if not Result then
    FSubstitutes.TryGetValue(FaceKey(pName), pSubstitute);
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