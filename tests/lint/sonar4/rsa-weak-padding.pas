unit rsaweakpadding;

// Fixture of rule rsa-weak-padding: a line ending in the FIRE marker comment must report, every other line must stay silent.

interface

implementation

const
  RSA_PKCS1_PADDING = 1;

procedure Pad(pRsa: PRSA; pCtx: PEVP_PKEY_CTX; pLen: Integer; pFrom, pTo: PByte);
begin
  RSA_public_encrypt(pLen, pFrom, pTo, pRsa, RSA_PKCS1_PADDING);  {FIRE}
  RSA_private_decrypt(pLen, pFrom, pTo, pRsa, RSA_NO_PADDING);  {FIRE}
  EVP_PKEY_CTX_set_rsa_padding(pCtx, RSA_PKCS1_PADDING);  {FIRE}
  RSA_public_encrypt(pLen, pFrom, pTo, pRsa, RSA_PKCS1_OAEP_PADDING);
  EVP_PKEY_CTX_set_rsa_padding(pCtx, RSA_PKCS1_OAEP_PADDING);
  RSA_sign(NID_sha256, pFrom, pLen, pTo, @pLen, pRsa);
  lPad := RSA_PKCS1_PADDING;
end;
end.
