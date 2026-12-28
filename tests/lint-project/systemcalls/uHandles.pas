unit uHandles;

interface

uses
  Winapi.Windows, System.SysUtils;

function CanOpen(const AName: string): Boolean;

implementation

function CanOpen(const AName: string): Boolean;
var
  H: THandle;
begin
  H := CreateFile(PChar(AName), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  Result := H <> 0; // HIT
  if Result then CloseHandle(H);
end;

function OpenAbove(const AName: string): Boolean;
var
  H: THandle;
begin
  H := FileOpen(AName, fmOpenRead or fmShareDenyNone);
  Result := (H > 0); // HIT
  if Result then FileClose(H);
end;

function Direct(const AName: string): Boolean;
begin
  Result := 0 = FileCreate(AName); // HIT
end;

function OnlyOne(const AName: string): Boolean;
var
  H: THandle;
begin
  H := CreateMutex(nil, True, PChar(AName));
  Result := H <> INVALID_HANDLE_VALUE; // HIT
end;

function Loads(const AName: string): Boolean;
begin
  Result := LoadLibrary(PChar(AName)) = THandle(INVALID_HANDLE_VALUE); // HIT
end;

function RightFile(const AName: string): Boolean;
var
  H: THandle;
begin
  H := CreateFile(PChar(AName), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  Result := H <> INVALID_HANDLE_VALUE;
  if Result then CloseHandle(H);
end;

function BothTested(const AName: string): Boolean;
var
  H: THandle;
begin
  H := CreateFile(PChar(AName), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  Result := (H <> 0) and (H <> INVALID_HANDLE_VALUE);
end;

{ the failure value is turned into 0 first }
function Turned(const AName: string): Boolean;
var
  H: THandle;
begin
  H := CreateFile(PChar(AName), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  if H = INVALID_HANDLE_VALUE then H := 0;
  Result := H <> 0;
end;

{ -1 is below 0 in an Integer }
function SignedHandle(const AName: string): Boolean;
var
  H: Integer;
begin
  H := FileOpen(AName, fmOpenRead or fmShareDenyNone);
  Result := H > 0;
end;

function RightMutex(const AName: string): Boolean;
var
  H: THandle;
begin
  H := CreateMutex(nil, True, PChar(AName));
  Result := H <> 0;
end;

end.
