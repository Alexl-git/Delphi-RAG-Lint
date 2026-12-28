# v169-sonar-4 -- web and crypto Sonar rules, secrets in config files, sent-not-handled

The last SonarQube-gap rows plus one more gap item (1.69). No extraction change:
no re-parse.

## Web rules (SQ-10, external `.scm`, ON)

| rule | Sonar | CWE | reports | silent |
|---|---|---|---|---|
| `cookie-not-secure` | S2092 | 614 | `lCookie.Secure := False`, `Response.Cookies[0].Secure := False` | `Secure := True`; `Secure := False` on an object whose text does not name a cookie |
| `cookie-not-httponly` | S3330 | 1004 | `lCookie.HttpOnly := False` | `HttpOnly := True`; a non-cookie object |
| `cors-allow-any-origin` | S5122 | 942 | `SetCustomHeader('Access-Control-Allow-Origin', '*')`, `CustomHeaders.AddValue(..)`, `CustomHeaders.Add('Access-Control-Allow-Origin: *')`, `CustomHeaders.Values['Access-Control-Allow-Origin'] := '*'`, Horse `HorseCORS.AllowedOrigin('*')` | a named origin, a variable, another Access-Control header |
| `server-header-version` | S5689 | 200 | `AResponseInfo.Server := 'MyApp/2.4.1'`, `ServerSoftware := 'Indy 10.6'`, `SetCustomHeader('Server' / 'X-Powered-By', '<name> 1.2')`, `CustomHeaders.Values['Server'] := ..` | a name with no version; `FDConnection.Params.Server := host / IP` |

`cookie-without-secure` (1.66) stays: it reports a routine that adds a cookie and never mentions the flags;
the two new rules report the flag switched OFF explicitly, which that rule counts as "mentioned".

## Crypto rules (SQ-11)

| rule | Sonar | CWE | what |
|---|---|---|---|
| `password-hash-no-salt` (new `.scm`, ON) | S2053 | 759 | `THashSHA2 / THashSHA3.GetHashString / GetHashBytes(<password>)`, `Hash.UpdateStr(<password>)` where the argument IS the password variable (`pPassword`, `FPwd`, `Self.FPassphrase`); `lSalt + pPassword` is silent; MD5 / SHA-1 over a secret is `weak-hash-for-secret`'s |
| `rsa-weak-padding` (new `.scm`, ON) | S5542 | 780 | `RSA_PKCS1_PADDING` / `RSA_NO_PADDING` / `RSA_SSLV23_PADDING` as an argument of an encrypt / decrypt / `EVP_PKEY_CTX_set_rsa_padding` call; OAEP, signatures and the constant's declaration are silent |
| `rsa-key-too-short` (built-in since v1.66, widened) | S4426 | 326 | now also the LockBox / TMS key-size enum values `KeySize := aks1024`, `KeyLength := kl1024` |
| `fixed-cipher-iv` (built-in since v1.66, widened) | S3329 | 329 | now also `.InitVector` / `.InitializationVector := <constant>` and an all-zero IV `FillChar(lIV, SizeOf(lIV), 0)` |

## secret-in-config-file (SQ-4, built-in, ON)

The value-shape table of `secret-literal-value` (AWS key id, GitHub / Slack / Stripe / Google token, PEM private
key header; `EXAMPLE` and a repeated-character dummy are placeholders) applied to configuration files:
`.ini .json .dproj .env .cfg .config .properties .yaml .yml` (not `package-lock.json` / `*.lock.json`, not over 1 MB). A file another program holds costs only its own findings (2.12): the run names it, the others are scanned; an empty file is not read.

* `drag-lint lint settings.ini` -- one file; the CLI hands it to the scanner instead of the Pascal parser
  (before 1.69 this answered `parser-error`).
* `drag-lint lint-all --db <db>` -- every config file directly in a folder of the walked sources or of `--project`
  (not recursive).
* With `--project` only the files that belong to the project are reported: those in the folder of the project file or below
  it, unless the folder holds another project file or the file is named after another project (`Other.dproj`, `Other.ini`).
  A note says how many findings of other files were left out. (Up to 2.6 a run with `--project` reported none at all. The
  same holds for the SQL rules in `.sql` scripts beside the sources.)

One finding per line, column 1, warning, CWE-798. A config file has no comment syntax for `dl:ok`: move the secret
out, or accept the finding with `--baseline`.

## sent-not-handled (G-71, built-in, ON, lint-all with --counterpart-db)

The lint form of `ask sent-not-handled`, same definitions:

* command = an enum value;
* sent = named on a line (outside the transport units) that calls a routine of a transport unit
  (unit name `Pipes.*`, `uPipe*`, `uBroadcast*`);
* handled = the counterpart index names it anywhere, its transport units included.

```
drag-lint lint-all --db CLIENT.sqlite --counterpart-db SERVER.sqlite --rule sent-not-handled
```

The counterpart index is named explicitly per run (owner ruling 2026-12-05: a lint rule as well as the chart;
the flag keeps the rule inside the "this project's DB unless told otherwise" authority rule). Without
`--counterpart-db` the rule reports nothing. One finding per command, at its first send site; the message counts
the sending routines.

### The test project as the counterpart (2.3)

unused-public-symbol counts the references of the `--counterpart-db` index as well. Give the test project's index
and a routine that only the tests call is no longer reported as dead public API; a routine nothing calls still is.
The match is by routine name, so a same-named routine in the counterpart also counts (the rule only gets quieter).

```
drag-lint lint-all --db App.sqlite --counterpart-db AppTests.sqlite
```

Separately, unused-unit-in-uses is silent on a used unit whose initialization section calls
`RegisterTestFixture`: a DUnitX fixture unit is linked for that registration, not for a symbol.
