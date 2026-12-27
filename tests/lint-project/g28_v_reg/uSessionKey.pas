unit uSessionKey;
interface
uses Winapi.Windows;
const
  CALG_DES = $6601;
type
  HCRYPTPROV = NativeUInt;
  HCRYPTKEY = NativeUInt;
function CryptGenKey(hProv: HCRYPTPROV; Algid: Cardinal; dwFlags: DWORD; var phKey: HCRYPTKEY): BOOL; stdcall; external 'advapi32.dll';
procedure Protect(AProv: HCRYPTPROV);
procedure Direct(AProv: HCRYPTPROV);
implementation
function LoadSessionKey(AProv: HCRYPTPROV; AAlg: Cardinal): HCRYPTKEY;
begin
  if not CryptGenKey(AProv, AAlg, 0, Result) then Result := 0;
end;
procedure Protect(AProv: HCRYPTPROV);
var K: HCRYPTKEY;
begin
  K := LoadSessionKey(AProv, CALG_DES); // HIT weak-cipher
end;
procedure Direct(AProv: HCRYPTPROV);
var K: HCRYPTKEY;
begin
  CryptGenKey(AProv, CALG_DES, 0, K); // HIT weak-cipher
end;
end.