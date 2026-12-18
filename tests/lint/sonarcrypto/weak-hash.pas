unit weakhash;

// Fixture of rule weak-hash: a line ending in the FIRE marker comment must report, every other line must stay silent.

interface

implementation

uses
  System.Hash, IdHashMessageDigest, IdHashSHA, DCPmd5, DCPsha1, DCPsha256;

function FileChecksum(const pFile: string; pCtx: PEVP_MD_CTX; pProv: HCRYPTPROV): string;
var
  lMd5: TIdHashMessageDigest5;
  lHash: HCRYPTHASH;
  lDcp: TDCP_hash;
begin
  Result := THashMD5.GetHashStringFromFile(pFile);  {FIRE}
  Result := THashSHA1.GetHashString(pFile);  {FIRE}
  lMd5 := TIdHashMessageDigest5.Create;  {FIRE}
  lDcp := TDCP_md5.Create(nil);  {FIRE}
  lDcp := TDCP_sha1.Create(nil);  {FIRE}
  EVP_DigestInit_ex(pCtx, EVP_md5(), nil);  {FIRE}
  CryptCreateHash(pProv, CALG_SHA1, 0, 0, lHash);  {FIRE}
  Result := THashSHA2.GetHashString(pFile);
  lDcp := TDCP_sha256.Create(nil);
  EVP_DigestInit_ex(pCtx, EVP_sha256(), nil);
  CryptCreateHash(pProv, CALG_SHA_256, 0, 0, lHash);
  lMd5.Free;
end;

function CheckPassword(const pPassword: string): string;
begin
  // weak-hash-for-secret owns MD5 / SHA-1 inside a secret-handling routine: no second finding here
  Result := THashMD5.GetHashString(pPassword);
end;

end.
