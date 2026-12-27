unit uReg;
interface
uses Winapi.Windows, System.Win.Registry;
procedure SaveName(APerUser: Boolean; const AName: string);
implementation
procedure SaveName(APerUser: Boolean; const AName: string);
var R: TRegistry;
begin
  R := TRegistry.Create;
  try
    R.RootKey := HKEY_LOCAL_MACHINE;
    if APerUser then
      R.RootKey := HKEY_CURRENT_USER;
    if R.OpenKey('Software\Acme', True) then // HIT registry-hklm-write
      R.WriteString('Name', AName);
  finally
    R.Free;
  end;
end;
procedure CopyName(R: TRegistry);
var S: string;
begin
  R.RootKey := HKEY_LOCAL_MACHINE;
  if R.OpenKeyReadOnly('Software\Acme') then
  begin
    S := R.ReadString('Name');
    R.CloseKey;
  end;
  R.RootKey := HKEY_CURRENT_USER;
  if R.OpenKey('Software\Acme', True) then // OK registry-hklm-write
    R.WriteString('Name', S);
end;
procedure ReadOrWrite(R: TRegistry; AWrite: Boolean);
begin
  if not AWrite then
  begin
    R.RootKey := HKEY_LOCAL_MACHINE;
    R.OpenKeyReadOnly('Software\Acme');
  end
  else
  begin
    R.RootKey := HKEY_CURRENT_USER;
    R.OpenKey('Software\Acme', True); // OK registry-hklm-write
  end;
end;
end.