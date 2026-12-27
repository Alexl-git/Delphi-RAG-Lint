# Credentials in source, logs and errors; SQL macro text

Two security rules and an extension of `taint-sql-injection`.

| Rule | CWE | OWASP | Default | Severity | What it reports |
|---|---|---|---|---|---|
| `credential-in-url-or-header` | CWE-798, CWE-522 | A07:2021 | ON | warning | a URL literal with user and password, a literal `Authorization` header value |
| `credential-exposure` | CWE-532, CWE-209, CWE-312 | A09:2021 | ON | warning | a credential value that reaches a log, an exception text or a file |
| `taint-sql-injection` (new sinks) | CWE-89 | A03:2021 | OFF since 2.9 | error | input that reaches FireDAC macro text or a single SQL line |

No finding of the two credential rules prints the credential itself. None of them has an automatic fix.

## credential-in-url-or-header

```pascal
Url := 'ftp://admin:pw@host/';                                   // reported
Headers.AddValue('Authorization', 'Basic c3ZjOlpxODF4');         // reported
Http.CustomHeaders['Authorization'] := 'Bearer Zq81xZq81xZq81x'; // reported
Url := 'http://' + User + ':' + Pwd + '@' + Host;                // silent: spliced in at run time
Url := Format('http://%s:%s@%s/', [User, Pwd, Host]);            // silent
Url := 'http://user:password@host/';                             // silent: a placeholder
```

It is a text rule (`rules\credential-in-url-or-header.scm`) and needs no index: `drag-lint lint MyUnit.pas` runs it.
A user name without a password, a port, `<password>`, `${PWD}`, `****` and `example.com` hosts are silent.

## credential-exposure

Uses the taint engine, so it needs a project index. A value is a credential because of the NAME of the text
parameter, field, property, local, edit control or stored key it is read from: it ends in password, passwd, pwd,
passphrase, secret, api key, private key, or access / auth / refresh / bearer / session token.

```pascal
Log('login ' + User + ' ' + APassword);                 // reported here, not inside Log
raise ELogin.Create('bad password ' + APassword);       // reported, CWE-209
TFile.AppendAllText(LogName, EdPassword.Text);          // reported, CWE-312
Log(Ini.ReadString('db', 'Password', ''));              // reported
Log('password given: ' + BoolToStr(AHasPassword));      // silent: not text
Log('hash ' + HashText(APassword));                     // silent: a hash / encrypt / mask routine
```

* The finding is at the line that passes the credential on, so a `dl:ok` review sits next to the code that decides.
  One finding per line and call; its path runs through the routines to the sink.
* Sinks: every `taint-log` sink row (also the ones a project adds), CodeSite `Send*`, `OutputDebugString`,
  `Exception.Create` / `CreateFmt` / `CreateHelp` / `CreateFmtHelp` and descendants, `Writeln`, `TFile.WriteAllText` /
  `AppendAllText`, `TStreamWriter.Write` / `WriteLine`. Add your own logger in `drag-lint-lint.json`:

```
{ "taint": { "sinks": [ {"id": "my-log", "rule": "credential-exposure", "name": "Add", "kind": "call",
                         "args": [0], "type": "TMyLog", "proven": true, "cwe": "CWE-532"} ] } }
```

Not reported: an object serialised whole (`TJson.ObjectToJsonString(User)`), a JSON pair in a login request, a local
that only ever holds a literal (see `hardcoded-credential`), a receiver of unknown type. `lint <file>` sees only the
sinks of that file; a logger in another unit needs `lint-all`.

Clear-text `WriteString` of a password key is `cleartext-credential-storage`.

## taint-sql-injection: macros and SQL lines

A FireDAC macro is pasted into the statement, so a parameter cannot protect it. New sinks:

| Code | Sink |
|---|---|
| `Q.MacroByName('W').AsRaw := S`, `Q.Macros[0].AsRaw := S`, the same through a `TFDMacro` variable | yes |
| `.Value := S` on a macro (the data type is raw by default) | yes, unless the routine sets or reads `DataType`; setting it to `mdRaw`, `mdString` or `mdIdentifier` does not help (2.9) |
| `.AsString := S`, `.AsIdentifier := S` on a macro (2.6) | yes, a `}` in the value ends the escape, see below |
| `.AsInteger` and the other typed setters on a macro | no, only a number or a date is written |
| `Q.SQL[0] := S`, `Q.SQL.Strings[0] := S`, `Q.SQL.SetText(..)` | yes |
| `TFDCommand.Execute(S)`, `TFDCommand.Prepare(S)` | yes |
| `Q.ParamByName('P').Value := S` | no, that is the safe way |

FireDAC writes `AsString` as `{s 'value'}` and `AsIdentifier` as `{id 'value'}` and parses that text again, without
escaping a `}` in the value. On `select * from T where NAME = &M` the value `x} or 1=1 --` in `AsString` returns every
row (RAD Studio 13.2, SQLite). 
`QuotedStr` and a function of your own that doubles quotes do not help there: the `}` stays (2.9). They still clean
the text of `AsRaw`, which is no escape.

Take a table or column name from a fixed list, and a value through `ParamByName`:

```pascal
Q.MacroByName('T').AsIdentifier := TABLES[Index];     // silent: a name of your own list
Q.MacroByName('T').AsIdentifier := Edit1.Text;        // reported
```

Optional keys of a sink row (2.9): `"harmless_mention": "<regex>"` (mentions `unless_mentions` does not count) and
`"braces": true` (doubling quotes does not clean the text).

Two optional keys of a sink row are new: `"proven": true` (a receiver of unknown type is no match) and
`"unless_mentions": "<identifier>"` (no sink in a routine whose code names that identifier). See
[Taint analysis](taint-analysis.md).
