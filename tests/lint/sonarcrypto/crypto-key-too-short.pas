unit cryptokeytooshort;

// Fixture of rule crypto-key-too-short: a line ending in the FIRE marker comment must report, every other line must stay silent.

interface

implementation

const
  DH_BITS_WEAK = 512;
  DH_BITS_OK = 3072;
  CIPHER_BITS_WEAK = 64;
  CIPHER_BITS_OK = 256;
  DH_BITS_EXPR = 256 * 2;

procedure Keys(lCipher: TDCP_blockcipher; pDsa: PDSA; pDh: PDH; pCtx: PEVP_PKEY_CTX; const pKey: TBytes; pBits: Integer);
var
  lEc: PEC_KEY;
begin
  DSA_generate_parameters_ex(pDsa, 1024, nil, 0, nil, nil, nil);  {FIRE}
  DH_generate_parameters_ex(pDh, 512, DH_GENERATOR_2, nil);  {FIRE}
  EVP_PKEY_CTX_set_dsa_paramgen_bits(pCtx, 1024);  {FIRE}
  EVP_PKEY_CTX_set_dh_paramgen_prime_len(pCtx, 768);  {FIRE}
  lEc := EC_KEY_new_by_curve_name(NID_secp160r1);  {FIRE}
  EVP_PKEY_CTX_set_ec_paramgen_curve_nid(pCtx, NID_X9_62_prime192v1);  {FIRE}
  lEc := EC_KEY_new_by_curve_name(OBJ_txt2nid('secp192k1'));  {FIRE}
  lCipher.Init(pKey[0], 64, nil);  {FIRE}
  DSA_generate_parameters_ex(pDsa, 2048, nil, 0, nil, nil, nil);
  DH_generate_parameters_ex(pDh, 3072, DH_GENERATOR_2, nil);
  EVP_PKEY_CTX_set_dsa_paramgen_bits(pCtx, pBits);
  lEc := EC_KEY_new_by_curve_name(NID_X9_62_prime256v1);
  lEc := EC_KEY_new_by_curve_name(OBJ_txt2nid('secp384r1'));
  lCipher.Init(pKey[0], 256, nil);
  lCipher.Init(pKey[0], pBits, nil);
  DH_generate_parameters_ex(pDh, DH_BITS_WEAK, DH_GENERATOR_2, nil);  {FIRE}
  lCipher.Init(pKey[0], CIPHER_BITS_WEAK, nil);  {FIRE}
  DH_generate_parameters_ex(pDh, DH_BITS_OK, DH_GENERATOR_2, nil);
  lCipher.Init(pKey[0], CIPHER_BITS_OK, nil);
  DH_generate_parameters_ex(pDh, DH_BITS_EXPR, DH_GENERATOR_2, nil);
  DH_generate_parameters_ex(pDh, DH_BITS_OTHER_UNIT, DH_GENERATOR_2, nil);
end;

end.
