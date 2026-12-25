# v210-secret-files -- plain-text secrets by key name in the files a program reads

Two lint rules for secrets that the shape-based rules (`secret-literal-value`, `secret-in-config-file`) cannot see because
the value looks like nothing special: a password is just a word. Both rules are **OFF by default** -- name them with
`--enable` or `--rule`. No extraction change: no re-parse.

## secret-value-in-config-file (CWE-798, security, warning, OFF)

A line of a configuration file whose KEY names a secret and whose VALUE is plain text. Files: the same set as
`secret-in-config-file` (`.ini .json .dproj .env .cfg .config .properties .yaml .yml`, not `*.lock.json`, not over 1 MB),
directly in a folder of the walked sources or of `--project` under `lint-all` (with `--project` only files of the project's
own folder, see `secret-in-config-file`), or one file named to `lint`.

```
drag-lint lint settings.ini --enable secret-value-in-config-file
drag-lint lint-all --db <db> --rule secret-value-in-config-file
```

The key must END in a secret word after separators and case are dropped: `Password`, `db_password`, `Pwd`, `Passphrase`,
`Secret`, `ClientSecret`, `Token`, `AccessToken`, `ApiKey`, `PrivateKey`, `AccessKey`, a `Master...Key` name ... `PasswordChar`,
`TokenType` and `Key` alone are not secrets. A password inside a connection string (`Password=x;`, `Pwd=x;`) counts the
same. Shapes read: `Key=value` (ini, env, properties, yaml), `"Key": "value"` (one line of json), `<Key>value</Key>` and
`Key="value"` (dproj / xml).

Silent (the value is not a stored secret, or the rule cannot judge it -- left to the user):

| value | example |
|---|---|
| empty | `Password=` |
| placeholder | `<password>`, `xxx`, `changeme`, `your-key`, `true`, the key's own name |
| reference | `${DB_PASSWORD}`, `%DB_PASSWORD%`, `{{secret}}` |
| encrypted or hashed | `enc:...`, `ENC(...)`, `dpapi...`, `$2a$...`, a 32+ character base64 / hex blob under a password name |
| URL or path | `https://...`, `C:\...`, `./key.pem` |
| prose | `Forgot your password?` (a `Token` key: a lower-case word or any text with a space) |
| comment line | `; Password=<value>`, `# Password=<value>` |

One finding per line, column 1. The message names the key and never repeats the value. A config file has no comment
syntax for `dl:ok`: move the secret out, or accept the finding with `--baseline`.

## secret-read-not-decrypted (CWE-798, security, warning, OFF)

A `.pas` unit that reads a secret-named key from a file -- `ReadString('Db', 'Password', '')`, `ReadValue`,
`GetValue<string>('clientSecret')`, `Values['Password']` -- and holds no decryption call anywhere (`decrypt`, `decipher`,
`unprotect`, `DPAPI`, `AES`, `cipher`, `rijndael`, `blowfish`, `base64`). The test is the whole unit, not the routine: a value
decrypted two routines later is never reported (a miss, not a false alarm). Writes (`Values['Password']:= x`,
`WriteString`) and a key held in a variable are silent.

## Measured (2026-12-20)

1754 configuration files (a large application 52, drag-lint 1702 including test fixtures) and 8 candidate sources: 4 findings, all four
real plain-text values (test fixtures); a first run had 10 findings, 6 of them a doc-check status field --
fixed by the `Token` word / space rule above. The large application beside its sources: 0 findings in 44 files, 0 reads. Fewer than 20
findings exist to judge, so the owner's ship-ON bar (TRUE rate >= 80 % on >= 20 findings) cannot be met: both rules stay OFF.
