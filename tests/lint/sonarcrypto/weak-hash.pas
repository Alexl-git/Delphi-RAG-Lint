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

function CacheKeyFor(const pFile: string): string;
begin
  Result := THashSHA1.GetHashString(pFile);
end;

function GitLabFingerprint(const pText: string): string;
begin
  Result := THashMD5.GetHashString(pText);
end;

procedure DigestUses(const pFile: string);
var
  lKey, lFileId, lDigest, lSignature, lToken, lSigningKey: string;
begin
  lKey := THashSHA1.GetHashString(pFile);
  lFileId := THashMD5.GetHashString(pFile);
  lDigest := THashMD5.GetHashString(pFile);  {FIRE}
  lSignature := THashSHA1.GetHashString(pFile);  {FIRE}
  lToken := THashMD5.GetHashString(pFile);  {FIRE}
  lSigningKey := THashMD5.GetHashString(pFile);  {FIRE}
  Fetch(THashMD5.GetHashString(pFile));  {FIRE}
end;

// QRULES24: a digest handed straight to a cache-shaped callee (receiver named *Cache / *Etag / *Fingerprint) is a
// cache key, not a security use; only the NEAREST call holding the digest as an argument counts.
procedure HashIntoCallees(const pFile: string; pCache: TDictionary<string, string>; pList: TStrings);
begin
  FCache.Add(THashMD5.GetHashString(pFile), pFile);
  pCache.AddOrSetValue(THashSHA1.GetHashString(pFile), pFile);
  FEtagCache.TryAdd(THashMD5.GetHashString(pFile), pFile);
  FCache.Add(MD5(pFile), pFile);
  Sign(THashMD5.GetHashString(pFile));  {FIRE}
  FSignatureCache.Add(THashMD5.GetHashString(pFile), pFile);  {FIRE}
  FCache.Add(Sign(THashMD5.GetHashString(pFile)), pFile);  {FIRE}
  pList.Add(THashMD5.GetHashString(pFile));  {FIRE}
end;
function CheckPassword(const pPassword: string): string;
begin
  // weak-hash-for-secret owns MD5 / SHA-1 inside a secret-handling routine: no second finding here
  Result := THashMD5.GetHashString(pPassword);
end;

end.
