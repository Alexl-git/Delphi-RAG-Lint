unit RsaKeys;

{ Fixture v166 R4 (rule rsa-key-too-short): an RSA key generated below 2048 bits reports. The unit names
  BCRYPT_RSA_ALGORITHM so the CNG call counts. }

interface

procedure Make;

implementation

const
  BCRYPT_RSA_ALGORITHM = 'RSA';

procedure Make;
begin
  RSA_generate_key_ex(Rsa, 1024, Exponent, nil);  // FIRE rsa-key-too-short
  GenerateRSAKeyPair(512);  // FIRE rsa-key-too-short
  EVP_PKEY_CTX_set_rsa_keygen_bits(Ctx, 1536);  // FIRE rsa-key-too-short
  BCryptGenerateKeyPair(Alg, Key, 1024, 0);  // FIRE rsa-key-too-short
  RSAKeyBits := 1024;  // FIRE rsa-key-too-short
  RSAKeyBits := 4096;
  RSA_generate_key_ex(Rsa, 2048, Exponent, nil);
  GenerateRSAKeyPair(3072);
  Rsa.Create(65537);
  Log('RSA_generate_key_ex(Rsa, 1024, E, nil)');
  // RSA_generate_key_ex(Rsa, 1024, E, nil) is the old call
  EVP_PKEY_CTX_set_rsa_keygen_bits(Ctx, KeyBits);
end;

end.