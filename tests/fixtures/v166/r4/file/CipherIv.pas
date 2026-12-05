unit CipherIv;

{ Fixture v166 R4 (rule fixed-cipher-iv): a constant IV given to a cipher reports; a random or computed one does not. }

interface

procedure Encrypt(const AKey: TBytes);

implementation

const
  FixedIV: array[0..15] of Byte = (1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16);
  IvText = 'abcdefghijklmnop';

procedure Encrypt(const AKey: TBytes);
var
  LCipher: TDCP_rijndael;
  LRandomIv: array[0..15] of Byte;
  LIv: TBytes;
begin
  LCipher.Init(AKey, 128, @FixedIV);  // FIRE fixed-cipher-iv
  LCipher.Init(AKey, 128, IvText);  // FIRE fixed-cipher-iv
  LCipher.Init(AKey, 128, 'abcdefghijklmnop');  // FIRE fixed-cipher-iv
  LCipher.SetIV(BytesOf('0123456789abcdef'));  // FIRE fixed-cipher-iv
  LCipher.IV := FixedIV;  // FIRE fixed-cipher-iv
  LCipher.Init(AKey, 128, @LRandomIv);
  LCipher.Init(AKey, 128, nil);
  LCipher.SetIV(LIv);
  LCipher.IV := LIv;
  LCipher.InitStr('secret', TDCP_sha256);
  Other.Init(1, 2, 3);
end;

end.