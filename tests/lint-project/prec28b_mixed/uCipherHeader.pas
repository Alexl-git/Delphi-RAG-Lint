unit uCipherHeader;

{ weak-cipher: a translated C header declares every cipher and loads it by name; the call is the use (PREC28-B). }

interface

type
  TCipherFunc = function: Pointer; cdecl;

var
  EVP_des_cbc: TCipherFunc = nil;
  EVP_des_ecb, EVP_rc4: function: Pointer; cdecl = nil;

function EVP_rc2_cfb64: Pointer; cdecl; external 'libeay32.dll';
function LoadFunction(const AName: string): Pointer;
procedure LoadAll;
function OldCipher: Pointer;

implementation

function LoadFunction(const AName: string): Pointer;
begin
  Result := nil;
end;

procedure LoadAll;
begin
  @EVP_des_cbc := LoadFunction('EVP_des_cbc');
end;

function OldCipher: Pointer;
begin
  Result := EVP_rc2_cfb64; // HIT
end;

end.