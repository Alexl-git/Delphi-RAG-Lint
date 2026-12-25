unit uPlaces;

interface

const
  LONG_NAME = '\\?\UNC\';
  WHOLE = '//Envelope/Body/Response';
  REMARK = '//TODO 5 {Begin/End}';
  LOG_FILE = 'C:\Logs\service.log'; // HIT
  SHARE = '\\fileserver\data\in'; // HIT

function IconOf(const ARoot: string): Integer;
function DriveIcon: Integer;
function FolderIcon: Integer;

implementation

uses
  Winapi.ShellAPI;

function FolderIcon: Integer;
var
  Info: TSHFileInfo;
begin
  SHGetFileInfo('C:\Dummy.txt', 0, Info, SizeOf(Info), SHGFI_SYSICONINDEX or SHGFI_USEFILEATTRIBUTES);
  Result := Info.iIcon;
end;

function IconOf(const ARoot: string): Integer;
begin
  Result := Length(ARoot);
end;

function DriveIcon: Integer;
begin
  Result := IconOf('C:\');
end;

end.