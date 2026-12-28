# Crypto and web Sonar rules (1.70)

Five SonarQube parity rules for Delphi crypto and web code. All five are external tree-sitter
rules in `rules\` (`<id>.scm` + `<id>.json`), so you can read and extend the API lists.

| Rule | Sonar | CWE | Default | What it reports |
|---|---|---|---|---|
| `weak-hash` | S4790 | CWE-328 | **OFF** | MD4 / MD5 / SHA-1 anywhere |
| `seeded-csprng` | S4347 | CWE-336 | ON | a random generator seeded with a literal |
| `crypto-key-too-short` | S4426 | CWE-326 | ON | DSA / DH below 2048 bits, a curve below 224 bits, a symmetric key below 128 bits |
| `predictable-cipher-iv` | S3329 | CWE-329 | ON | an IV filled from `Random`, or the key reused as the IV |
| `web-route-any-method` | S3752 | CWE-352 | ON | a web route that accepts every HTTP method |

Related rules that already existed: `weak-hash-for-secret` (MD5 / SHA-1 in a routine that handles
a secret, ON), `weak-cipher`, `fixed-random-seed` (System.Random's `RandSeed := literal`),
`rsa-key-too-short`, `fixed-cipher-iv` (a constant IV).

## Which APIs each rule knows

**weak-hash** -- the class of a call: System.Hash `THashMD5` / `THashSHA1`, Indy
`TIdHashMessageDigest2/4/5` / `TIdHashSHA1`, DCPcrypt `TDCP_md4` / `TDCP_md5` / `TDCP_sha1` /
`TDCP_ripemd128`, DEC `THash_MD2/MD4/MD5/SHA/SHA1`; OpenSSL `EVP_md4()` / `EVP_md5()` / `EVP_sha1()` /
`MD5()` / `SHA1()`; CryptoAPI `CALG_MD2/MD4/MD5/SHA/SHA1` and CNG `BCRYPT_MD5_ALGORITHM` /
`BCRYPT_SHA1_ALGORITHM` as a call argument. A variable declaration of the type is not a use.
A routine whose name matches `pass|pwd|secret|token|cred|auth|login|sign` is left to
`weak-hash-for-secret`, so one line never reports twice.

Why OFF: Sonar raises S4790 as a security *hotspot*, not a bug. A checksum, cache key, ETag or
duplicate-file test is a legitimate MD5 use. Turn it on for a security review:
`drag-lint lint-all --db <db> --rule weak-hash`.

**seeded-csprng** -- OpenSSL `RAND_seed` / `RAND_add` and DEC `RandomSeed(Buffer, Size)` whose
first argument is a string literal (also through a `PAnsiChar('..')` cast); `X.Seed := <literal>`
(LockBox `TRandomStream`); `X.SetSeed(<literal>)` / `Seed` / `AddSeed` / `Reseed`. Since 2.11 `X` must be a random generator by its
name (`Rng`, `FRandom`) or by its declared type (`TSecureRandom`); the seed of anything else (a hash, a replica set, a state record) is silent. A buffer
variable, a seed parameter and the argument-less `RandomSeed` stay silent. A seed held in a
`const` of the same unit (`const FIXED_SEED = 12345;` ... `lRng.Seed := FIXED_SEED`, or a string const) is
resolved through the predicate `#value-match?` (1.70); a const that is not one literal
(`3 * 7`) and a const of another unit stay silent. The `Seed` property of an options holder -- a
receiver named `Opts` / `Options` / `Settings` / `Config` / `Cfg` / `Args` / `Params` / `Prefs`, with an
optional `p` / `f` / `l` prefix, also as the last part of `Self.FConfig` -- is a reproducible sampling seed, not a
CSPRNG, and stays silent (1.70.1: `Opts.Seed := VERIFY_DEFAULT_SEED`).

**crypto-key-too-short** -- OpenSSL `DSA_generate_parameters(_ex)`, `DH_generate_parameters(_ex)`,
`EVP_PKEY_CTX_set_dsa_paramgen_bits`, `EVP_PKEY_CTX_set_dh_paramgen_prime_len` with a literal
size below 2048 (also a size held in a same-unit `const`); an OpenSSL curve NID below 224 bits (`NID_secp160r1`, `NID_X9_62_prime192v1`,
`NID_secp192k1`, `NID_sect163k1`, brainpool 160 / 192 ..), or such a curve by name through
`OBJ_txt2nid` / `OBJ_sn2nid` / `EC_curve_nist2nid` (`'P-192'`); DCPcrypt
`Cipher.Init(Key, Bits, IV)` with a literal size below 128 (also a same-unit `const`). A size in a variable,
parameter or another unit's const stays silent.

**predictable-cipher-iv** -- an IV array element assigned from `Random` / `RandomRange`
(`lIV[I] := Random(256)`; the variable is recognised by name: IV, lIV, FIV, IVec, InitVector,
Nonce ..); the key as the IV: `Cipher.Init(Key, Bits, @Key)`, `Cipher.SetIV(Key)`,
`Cipher.IV := Key`.

**web-route-any-method** -- WebBroker `Action.MethodType := mtAny`; Horse
`THorse.All('/path', ..)` / `App.All('/path', ..)` (the first argument must be a route string).
Since 1.70 the rule also reads the unit's form file: an action item of a WebBroker module's
`Actions` collection (it has a `PathInfo` or `OnAction`) with no `MethodType` line accepts every HTTP
method (mtAny is the default and is not streamed), and so does an item with `MethodType = mtAny`; the message
says which of the two it is. It is reported at its `item` line in the .dfm. A
disabled item (`Enabled = False`), an item with `MethodType = mtGet` / `mtPost` and any collection that is
not a route list stay silent. A form file saved in binary form is read as its text (2.7). This part is a form-file
checker (no `.scm`), so `--rules-dir` does not change it.

## Measured

`lint-all --rule <the five>` on copies of three real project indexes (1.70,
2026-12-18):

| Index | weak-hash | seeded-csprng | crypto-key-too-short | predictable-cipher-iv | web-route-any-method |
|---|---|---|---|---|---|
| drag-lint (DL itself) | 12 | 0 | 0 | 0 | 0 |
| a large client/server app, client | 0 | 0 | 0 | 0 | 0 |
| the same app, server | 0 | 0 | 0 | 0 | 0 |

1.70 const resolution and form-file routes, same rules on copies of the drag-lint index and an older client/server app's index: seeded-csprng 0 -> 1 on drag-lint (`Opts.Seed := VERIFY_DEFAULT_SEED` in verify-index: a
deliberately reproducible sample seed, not a secret -- a false positive of the existing `Seed` property
pattern, now also reached through a const), crypto-key-too-short 0, web-route-any-method 0; the older app 0 / 0 / 0.
1.70.1: the Seed property of an options holder is no longer reported -- seeded-csprng 1 -> 0 on
drag-lint, the LockBox / generator lines of the fixture still fire.

All 12 `weak-hash` findings in drag-lint are fingerprints, not security: cache keys, define-profile
stamps, a GUID derived from a name, a context-file digest (THashSHA1 / THashMD5). 12 of 12 are
false positives in the security sense -- the reason the rule ships OFF. The client/server app sources use no
crypto API of their own (MD5 appears only in third-party EurekaLog / DevExpress units, which
lint-all skips), so the other four rules had nothing to report; their fixtures carry the
positive and near-miss controls.

## Examples

```
drag-lint lint-all --db <db> --rule seeded-csprng,crypto-key-too-short,predictable-cipher-iv,web-route-any-method
drag-lint lint-all --db <db> --rule weak-hash
drag-lint lint MyCrypto.pas --rule crypto-key-too-short
drag-lint lint MyCrypto.pas --enable weak-hash
```
