unit predictablecipheriv;

// Fixture of rule predictable-cipher-iv: a line ending in the FIRE marker comment must report, every other line must stay silent.

interface

implementation

procedure Encrypt(lCipher: TDCP_rijndael; const pKey: TBytes; var lIV: TBytes; var lBuf: TBytes);
var
  I: Integer;
begin
  for I := 0 to 15 do
    lIV[I] := Random(256);  {FIRE}
  lCipher.Init(pKey[0], 256, @pKey[0]);  {FIRE}
  lCipher.IV := pKey;  {FIRE}
  lCipher.SetIV(pKey);  {FIRE}
  for I := 0 to 15 do
    lBuf[I] := Random(256);
  lCipher.Init(pKey[0], 256, @lIV[0]);
  lCipher.IV := lIV;
  lCipher.SetIV(lIV);
end;

end.
