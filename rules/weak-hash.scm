; A broken hash (MD4 / MD5 / SHA-1) used anywhere (Sonar S4790, CWE-328). Collisions for MD5 and
; SHA-1 are practical, so a signature, certificate, token or integrity check built on them can be
; forged. Sonar raises it as a security hotspot: a non-security checksum (ETag, cache key,
; duplicate-file detection) is a legitimate use, which is why this rule is OFF by default.
; Inside a routine that handles a secret (pass|pwd|secret|token|cred|auth|login|sign) the
; ON-by-default weak-hash-for-secret already reports it, so those routines are excluded here.
; Sites: the class reference of a call (THashMD5.GetHashString, TIdHashMessageDigest5.Create,
; TDCP_md5.Create, THash_MD5.CalcString) -- a declaration `lMd5: TIdHashMessageDigest5` is
; not a use and stays silent -- and the OpenSSL / CryptoAPI / CNG algorithm selectors.
; A digest that only feeds a cache key / dictionary key / file name / fingerprint / id is not a security use (WEAKHASH23):
; a routine or an assigned variable named *Key / *Fingerprint / *Cache / *Etag / *Id stays silent, unless that name also says
; sign|token|pass|pwd|secret|auth|hmac|cred|login (then it is a secret use and weak-hash-for-secret owns it).
; A name-based GUID (RFC 4122 version 3 prescribes MD5) and a change stamp are no trust decision either: *Guid / *Uuid / *Stamp (FPFIX26-6).
; A digest handed straight to a cache-shaped callee (FCache.Add(MD5(x)), receiver named *Cache / *Etag / *Fingerprint) is a
; cache key too (QRULES24); only the NEAREST call holding the digest as an argument decides, so FCache.Add(Sign(MD5(x))) fires.
((exprDot lhs: (identifier) @warn)
  (#match? @warn "(?i)^(THashMD5|THashSHA1|TIdHashMessageDigest[245]|TIdHashSHA1|TDCP_md4|TDCP_md5|TDCP_sha1|TDCP_ripemd128|THash_MD2|THash_MD4|THash_MD5|THash_SHA|THash_SHA0|THash_SHA1)$")
  (#not-in? @warn "defProc" "(?i)(pass|pwd|secret|token|cred|auth|login|sign)")
  (#not-in? @warn "defProc" "(?i)^(?!.*(sign|token|pass|pwd|secret|auth|hmac|cred|login)).*(key|fingerprint|cache|etag|guid|uuid|stamp|(?-i:(^|[a-z])Id$))")
  (#not-in? @warn "assignment" "(?i)^(?!.*(sign|token|pass|pwd|secret|auth|hmac|cred|login)).*(key|fingerprint|cache|etag|guid|uuid|stamp|(?-i:(^|[a-z])Id$))")
  (#not-in? @warn "exprCall" "(?i)^(?!.*(sign|token|pass|pwd|secret|auth|hmac|cred|login))(\\w+\\.)*\\w*(cache|etag|fingerprint)\\w*\\.\\w+$"))
((exprCall entity: (identifier) @warn)
  (#match? @warn "(?i)^(EVP_md4|EVP_md5|EVP_md5_sha1|EVP_sha1|MD4|MD5|SHA1)$")
  (#not-in? @warn "defProc" "(?i)(pass|pwd|secret|token|cred|auth|login|sign)")
  (#not-in? @warn "defProc" "(?i)^(?!.*(sign|token|pass|pwd|secret|auth|hmac|cred|login)).*(key|fingerprint|cache|etag|guid|uuid|stamp|(?-i:(^|[a-z])Id$))")
  (#not-in? @warn "assignment" "(?i)^(?!.*(sign|token|pass|pwd|secret|auth|hmac|cred|login)).*(key|fingerprint|cache|etag|guid|uuid|stamp|(?-i:(^|[a-z])Id$))")
  (#not-in? @warn "exprCall" "(?i)^(?!.*(sign|token|pass|pwd|secret|auth|hmac|cred|login))(\\w+\\.)*\\w*(cache|etag|fingerprint)\\w*\\.\\w+$"))
((exprArgs (identifier) @warn)
  (#match? @warn "(?i)^(CALG_MD2|CALG_MD4|CALG_MD5|CALG_SHA|CALG_SHA1|BCRYPT_MD2_ALGORITHM|BCRYPT_MD4_ALGORITHM|BCRYPT_MD5_ALGORITHM|BCRYPT_SHA1_ALGORITHM)$")
  (#not-in? @warn "defProc" "(?i)(pass|pwd|secret|token|cred|auth|login|sign)")
  (#not-in? @warn "defProc" "(?i)^(?!.*(sign|token|pass|pwd|secret|auth|hmac|cred|login)).*(key|fingerprint|cache|etag|guid|uuid|stamp|(?-i:(^|[a-z])Id$))")
  (#not-in? @warn "assignment" "(?i)^(?!.*(sign|token|pass|pwd|secret|auth|hmac|cred|login)).*(key|fingerprint|cache|etag|guid|uuid|stamp|(?-i:(^|[a-z])Id$))")
  (#not-in? @warn "exprCall" "(?i)^(?!.*(sign|token|pass|pwd|secret|auth|hmac|cred|login))(\\w+\\.)*\\w*(cache|etag|fingerprint)\\w*\\.\\w+$"))
