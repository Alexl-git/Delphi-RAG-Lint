unit CryptoKey;

interface

uses
  System.SysUtils, System.Hash;

type
  TDCP_rijndael = class
  public
    procedure InitStr(const pKey: string; pHash: TClass);
    procedure Init(const pKey; pSize: Integer; pIV: Pointer);
  end;

  TDCP_sha256 = class
  end;

procedure UseKeys(const pMsg: string; const pK: TBytes);

implementation

const
  KEY = 'abc';
  IV_CONST = 'iv';

function LoadKey: string;
begin
  Result := 'from-store';
end;

procedure TDCP_rijndael.InitStr(const pKey: string; pHash: TClass);
begin
end;

procedure TDCP_rijndael.Init(const pKey; pSize: Integer; pIV: Pointer);
begin
end;

procedure UseKeys(const pMsg: string; const pK: TBytes);
var
  Cipher: TDCP_rijndael;
  H: string;
begin
  Cipher := TDCP_rijndael.Create;
  Cipher.InitStr('s3cret', TDCP_sha256);  // FIRE hardcoded-crypto-key
  H := THashSHA2.GetHMAC(pMsg, 'k');  // FIRE hardcoded-crypto-key
  H := THashSHA2.GetHMAC(pMsg, KEY);  // FIRE hardcoded-crypto-key
  H := THashSHA2.GetHMAC(pMsg, TEncoding.UTF8.GetBytes('lit'));  // FIRE hardcoded-crypto-key
  Cipher.InitStr(LoadKey, TDCP_sha256);
  H := THashSHA2.GetHMAC(pMsg, LoadKey);
  Cipher.Init(pK, 256, @IV_CONST);
  Cipher.InitStr('', TDCP_sha256);
  Cipher.Free;
end;

end.
