unit uFontLoads;

interface

procedure LoadFonts(pData: Pointer; pSize: Cardinal);

implementation

uses
  Winapi.Windows, System.SysUtils;

{$R 'FontsDemo.res' 'FontsDemo.rc'}
{$R Packed.res} // FILE
{$R Plain.res}
// {$R Packed.res}

const
  OWN_FONT = 'fonts\Acme.ttf';

procedure LoadFonts(pData: Pointer; pSize: Cardinal);
var
  LCount: Cardinal;
begin
  AddFontResource(PChar(ExtractFilePath(ParamStr(0)) + 'fonts\segoeui.ttf')); // FILE
  AddFontResourceEx(PChar(ExtractFilePath(ParamStr(0)) + OWN_FONT), FR_PRIVATE, nil); // FILE
  AddFontMemResourceEx(pData, pSize, nil, @LCount); // FILE
  AddFontResource(PChar(GetEnvironmentVariable('WINDIR') + '\Fonts\arial.ttf'));
end;

end.
