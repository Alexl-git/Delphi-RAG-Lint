unit passwordhashnosalt;

// Fixture of rule password-hash-no-salt: a line ending in the FIRE marker comment must report, every other line must stay silent.

interface

implementation

procedure Hashes(const pPassword, pSalt, pName: string; lHash: TDCP_sha256);
begin
  lStored := THashSHA2.GetHashString(pPassword);  {FIRE}
  lStored := System.Hash.THashSHA2.GetHashBytes(FPwd);  {FIRE}
  lStored := THashSHA2.GetHashString(Self.FPassphrase, SHA512);  {FIRE}
  lHash.UpdateStr(pPassword);  {FIRE}
  lStored := THashSHA2.GetHashString(pSalt + pPassword);
  lStored := THashSHA2.GetHashString(pName);
  lStored := THashMD5.GetHashString(pPassword);
  lHash.UpdateStr(pSalt + pPassword);
  lHash.UpdateStr(pName);
end;
end.
