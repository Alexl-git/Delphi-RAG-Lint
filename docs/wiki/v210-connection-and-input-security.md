# Connection and input security rules (2.1)

Rules for code that talks to another machine, or that uses a name or a text another machine supplied.

| Rule | CWE | OWASP | Default | What it reports |
|---|---|---|---|---|
| `db-transport-not-secured` | CWE-319, CWE-295 | A02:2021 | ON | a database connection with encryption switched off, or one that accepts any server certificate |
| `ssh-host-key-not-checked` | CWE-295, CWE-322 | A07:2021 | ON | an SSH / SFTP connection that accepts any host key |

`cleartext-transport` and `tls-verification-disabled` cover the same two mistakes for HTTP, mail and other Indy
connections.

## db-transport-not-secured

Reported forms, in code and in the form file of a data module:

| Where | Switched off | Any certificate accepted |
|---|---|---|
| FireDAC, SQL Server | `Encrypt=No` | `ODBCAdvanced=TrustServerCertificate=yes` |
| FireDAC, MySQL / MariaDB | `UseSSL=False` | |
| FireDAC, MongoDB | `UseSSL=False` | `SSL_WeakValidation=True`, `SSL_AllowInvHost=True` |
| FireDAC, Firebird | `IBAdvanced=config=WireCrypt=Disabled` | |
| FireDAC, PostgreSQL | `PGAdvanced=sslmode=disable` (also `allow`, `prefer`: they fall back to clear text) | |
| ADO / ODBC connection string | `Encrypt=False`, `Use Encryption for Data=False`, `SslMode=Disabled` | `TrustServerCertificate=yes` |

In code it reads `Params.Add('Encrypt=No')`, `Params.AddPair('Encrypt', 'No')`, `Params.Values['Encrypt'] := 'No'`, the
typed parameter objects (`(C.Params as TFDPhysMSSQLConnectionDefParams).Encrypt := False`) and literals that hold a whole
connection string. In a `.dfm` it reads `Params.Strings` and `ConnectionString` of a connection component, at the line of
the parameter.

Silent on purpose:

* a parameter that is left at its default. Several FireDAC drivers do not encrypt by default, but the rule reports only
  what the code says;
* a value that comes from a variable or a configuration file;
* `Encrypt=False` in a literal with no other connection keyword: it may be an option of something else;
* a connection to the same machine (`Server=localhost`, `127.x`, `(local)`, `.\INSTANCE`), and in a form file also a SQLite
  connection, where `Encrypt` means the database file;
* a `.dfm` saved in binary form.

Fix: `Encrypt=Yes`, `WireCrypt=Required`, `sslmode=verify-full`, and install the certificate of
the issuing authority on the client instead of trusting every certificate. There is no automatic fix, because a server
without a valid certificate refuses the connection after the change.

## ssh-host-key-not-checked

* a command line or option text for an SSH client that switches the check off: `StrictHostKeyChecking=no` or `off`,
  `UserKnownHostsFile=/dev/null` or `NUL`, `-hostkey=*`;
* libcurl through `System.Curl`: `curl_easy_setopt(H, CURLOPT_SSH_KNOWNHOSTS, nil)`, and a host-key callback that answers
  `CURLKHSTAT_FINE` (or `CURLKHSTAT_FINE_ADD_TO_FILE`) with no test in the routine.

`StrictHostKeyChecking=accept-new` stays silent: it accepts a new host once and checks it from then on. Other SSH component
libraries are not read.

Fix: keep the check on and deliver a `known_hosts` file with the program, or pass the expected host key.

## Examples

```
drag-lint lint-all --db <db> --rule db-transport-not-secured,ssh-host-key-not-checked
drag-lint lint DataModule.pas --rule db-transport-not-secured
```
