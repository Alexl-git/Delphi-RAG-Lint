unit fixedcipheriv;

// Fixture of rule fixed-cipher-iv: a line ending in the FIRE marker comment must report, every other line must stay silent.

interface

implementation

procedure Iv(lCipher: TDCP_rijndael; lCodec: TCodec; var lIV: TBytes; const pIV: TBytes);
begin
  lCipher.IV := '0123456789ABCDEF';  {FIRE}
  lCodec.InitVector := BytesOf('fixedfixedfixed!');  {FIRE}
  lCipher.SetIV('0000000000000000');  {FIRE}
  lCipher.SetIV(TEncoding.ANSI.GetBytes('abcdefghabcdefgh'));  {FIRE}
  FillChar(lIV, SizeOf(lIV), 0);  {FIRE}
  lCipher.IV := pIV;
  lCodec.InitVector := TRandomBytes(16);
  lCipher.SetIV(pIV);
  FillChar(lIV, SizeOf(lIV), $FF);
  FillChar(lKey, SizeOf(lKey), 0);
  lCipher.Key := 'notanivatall';
end;
end.
