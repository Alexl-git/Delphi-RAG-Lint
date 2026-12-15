; RSA encryption without OAEP (Sonar S5542, CWE-780): PKCS#1 v1.5 encryption padding is open to
; Bleichenbacher padding-oracle attacks and no padding at all is textbook RSA. Use
; RSA_PKCS1_OAEP_PADDING. Only an encrypt / decrypt / padding-setter call is matched, so a
; PKCS#1 v1.5 SIGNATURE (still acceptable) and the constant's own declaration stay silent.
((exprCall
   entity: (_) @fn
   args: (exprArgs (identifier) @pad)) @warn
  (#match? @fn "(?i)(encrypt|decrypt|set_rsa_padding)[A-Za-z_]*$")
  (#match? @pad "(?i)^(RSA_PKCS1_PADDING|RSA_NO_PADDING|RSA_SSLV23_PADDING)$"))
