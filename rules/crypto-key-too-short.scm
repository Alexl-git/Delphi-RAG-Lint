; A non-RSA key or parameter set too short to resist attack (Sonar S4426, CWE-326). RSA is
; rsa-key-too-short; this rule takes the rest of the family:
; (a) DSA / DH parameters generated with a literal size below 2048 bits (OpenSSL).
((exprCall
   entity: (identifier) @fn
   args: (exprArgs (literalNumber) @bits)) @warn
  (#match? @fn "(?i)^(DSA_generate_parameters|DSA_generate_parameters_ex|DH_generate_parameters|DH_generate_parameters_ex|EVP_PKEY_CTX_set_dsa_paramgen_bits|EVP_PKEY_CTX_set_dh_paramgen_prime_len)$")
  (#match? @bits "^(256|384|512|768|1024|1280|1536|1792)$"))
; (a2) the same size held in a const of this unit: const DH_BITS = 512; ... DH_generate_parameters_ex(pDh, DH_BITS, ..).
((exprCall
   entity: (identifier) @fn
   args: (exprArgs (identifier) @bits)) @warn
  (#match? @fn "(?i)^(DSA_generate_parameters|DSA_generate_parameters_ex|DH_generate_parameters|DH_generate_parameters_ex|EVP_PKEY_CTX_set_dsa_paramgen_bits|EVP_PKEY_CTX_set_dh_paramgen_prime_len)$")
  (#value-match? @bits "^(256|384|512|768|1024|1280|1536|1792)$"))
; (b) an elliptic curve below 224 bits, by OpenSSL NID or by curve name.
((identifier) @warn
  (#match? @warn "(?i)^NID_(secp112r[12]|secp128r[12]|secp160k1|secp160r[12]|secp192k1|X9_62_prime192v[123]|sect113r[12]|sect131r[12]|sect163k1|sect163r[12]|sect193r[12]|wap_wsg_idm_ecid_wtls[0-9]+|brainpoolP160[rt]1|brainpoolP192[rt]1)$")
  (#not-in? @warn "declConst"))
((exprCall
   entity: (identifier) @fn
   args: (exprArgs . (literalString) @curve)) @warn
  (#match? @fn "(?i)^(OBJ_txt2nid|OBJ_sn2nid|OBJ_ln2nid|EC_curve_nist2nid)$")
  (#match? @curve "(?i)^'(secp112r[12]|secp128r[12]|secp160k1|secp160r[12]|secp192k1|secp192r1|prime192v[123]|P-192|sect163k1|sect163r[12]|sect193r[12]|brainpoolP160[rt]1|brainpoolP192[rt]1)'$"))
; (c) a symmetric block cipher initialised with a literal key size below 128 bits: DCPcrypt
;     Cipher.Init(Key, SizeInBits, IV).
((exprCall
   entity: (exprDot rhs: (identifier) @m)
   args: (exprArgs . (_) . (literalNumber) @bits . (_) .)) @warn
  (#match? @m "(?i)^init$")
  (#match? @bits "^(32|40|48|56|64|80|96|112)$"))
; (c2) the key size held in a const of this unit: const CIPHER_BITS = 64; ... lCipher.Init(Key, CIPHER_BITS, IV).
((exprCall
   entity: (exprDot rhs: (identifier) @m)
   args: (exprArgs . (_) . (identifier) @bits . (_) .)) @warn
  (#match? @m "(?i)^init$")
  (#value-match? @bits "^(32|40|48|56|64|80|96|112)$"))
