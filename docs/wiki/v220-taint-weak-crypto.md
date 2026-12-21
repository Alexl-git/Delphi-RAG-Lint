# Weak crypto and certificate-check taint rule (2.2)

`taint-weak-crypto` follows text that came from another machine -- a request field, an upload, a response body -- across
routines to a place where it picks a cipher or a digest, or decides whether a server certificate is checked. Whoever sends
that text then chooses a broken algorithm (a downgrade) or turns the certificate check off.

| Rule | CWE | OWASP | Default | What it reports |
|---|---|---|---|---|
| `taint-weak-crypto` | CWE-327, CWE-295 | A02:2021, A07:2021 | OFF | remote text that reaches a cipher or digest name, or a certificate-check setting |

Turn it on with `--rule taint-weak-crypto` (or `--enable` / a profile). It needs the project index (`--db`), like every
taint rule; see [taint analysis](taint-analysis).

## Sinks

| Family | CWE | Where the remote value ends up |
|---|---|---|
| Cipher list | CWE-327 | Indy `SSLOptions.CipherList := ...` |
| Algorithm by name | CWE-327 | OpenSSL `EVP_get_cipherbyname(...)`, `EVP_get_digestbyname(...)` (the Indy header variables) |
| CNG algorithm id | CWE-327 | `BCryptOpenAlgorithmProvider(H, AlgId, ...)`, the second argument |
| Indy verification | CWE-295 | `SSLOptions.VerifyMode := ...`, `SSLOptions.VerifyDepth := ...` |
| Certificate handler | CWE-295 | the `Accepted` out parameter of a routine that takes a `TCertificate` (THTTPClient / TNetHTTPClient `OnValidateServerCertificate`) |
| Indy verify handler | CWE-295 | the `Result` of a routine that takes a `TIdX509` (`OnVerifyPeer`) |
| Security flags | CWE-295 | `WinHttpSetOption(H, WINHTTP_OPTION_SECURITY_FLAGS, @Flags, ...)`, `InternetSetOption(H, INTERNET_OPTION_SECURITY_FLAGS, @Flags, ...)` (also the A / W names) |

The rows live in `rules\taint-sinks.json` (ids `crypto-*` and `cert-*`); a project can disable one by id in the
`taint` object of its lint config.

## What counts as a source

Only sources marked remote in `rules\taint-sources.json`: the `TWebRequest` content, query and path fields, uploaded file
names, Indy request parameters and HTTP response bodies. An edit box, the command line, a registry or INI value are the
operator's own choice and do not report.

A number or a flag is the attacker's choice here, so the conversions that clean a value for every other taint rule --
`StrToIntDef`, `StrToBool` and the like -- carry it on, and so does a cast such as `Byte(...)` or `TIdSSLVerifyModeSet(...)`.

## Silent on purpose

* A fixed name or setting: `CipherList := 'ECDHE-RSA-AES256-GCM-SHA384'`, `EVP_get_cipherbyname('aes-256-gcm')`.
  `tls-verification-disabled` reports the fixed off-switches (`VerifyMode := []`, an always-true handler, libcurl
  `CURLOPT_SSL_VERIFYPEER` / `VERIFYHOST` set to 0, the ignore-certificate flag names) and `weak-cipher` the fixed broken
  ciphers; this rule does not repeat them.
* A WinHTTP / WinInet option other than the security flags (a user agent, a proxy name).
* An out parameter named `Accepted` of a routine that takes no `TCertificate`.
* Key and IV material: key length is the job of the key-length rules, not of this one.
* A value that reaches the sink only through a field or a unit variable of a number type: the walk follows such
  values inside a routine and through calls, not through fields.

## Example

```pascal
procedure TSecureClient.Configure(const ARequest: TWebRequest; const AIO: TIdSSLIOHandlerSocketOpenSSL);
begin
  AIO.SSLOptions.CipherList := ARequest.ContentFields.Values['ciphers'];              // CWE-327
  AIO.SSLOptions.VerifyDepth := StrToIntDef(ARequest.ContentFields.Values['depth'], 9); // CWE-295
end;
```

Pick the cipher list from a fixed set your code owns, and never let the request decide whether a certificate is checked.