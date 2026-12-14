unit rsakeytooshort;

// Fixture of rule rsa-key-too-short: a line ending in the FIRE marker comment must report, every other line must stay silent.

interface

implementation

procedure Keys(lRsa: TLbRSA; lTms: TRSAEncSign; lOther: TCertGen; pRsa: PRSA; pCtx: PEVP_PKEY_CTX; pBits: Integer);
begin
  lRsa.KeySize := aks1024;  {FIRE}
  lTms.KeyLength := kl1024;  {FIRE}
  lOther.RSAKeySize := 1024;  {FIRE}
  RSA_generate_key(512, 65537, nil, nil);  {FIRE}
  RSA_generate_key_ex(pRsa, 1024, nil, nil);  {FIRE}
  EVP_PKEY_CTX_set_rsa_keygen_bits(pCtx, 1536);  {FIRE}
  lRsa.KeySize := aks2048;
  lTms.KeyLength := kl2048;
  lOther.RSAKeySize := 4096;
  lOther.KeySize := 128;
  RSA_generate_key(2048, 65537, nil, nil);
  RSA_generate_key_ex(pRsa, pBits, nil, nil);
  EVP_PKEY_CTX_set_rsa_keygen_bits(pCtx, 3072);
end;
end.
