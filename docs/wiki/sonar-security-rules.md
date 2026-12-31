# SonarSource-style security rules (1.64)

Two security rules, ON by default, severity warning.

## sql-injection-format

A string built with `Format(..)` whose `%s` is substituted into SQL text. A `%s` in an identifier position
is NOT reported (a sequence name in `GEN_ID(%s, 1)`, a name after `FROM` / `INTO` / `UPDATE` / `JOIN` /
`TABLE`, a select list, an `ORDER BY` / `GROUP BY` list): those cannot be parameters.

The advice depends on what the `%s` stands for (since 2.18):

| place | example | advice |
|---|---|---|
| a value | `WHERE NAME = %s` | bind it as a parameter |
| a name | `WHERE %s = :KEYVAL` | a parameter cannot stand for a name: take it from a fixed list or from the schema and quote it |
| a piece of SQL | `WHERE NOT %s`, `VALUES (:KEYVAL%s)` | build the piece from constants and schema names, bind the values in it |

A name that a user typed is an injection as well, so the last two are reported too. When the names are safe, say so with
`dl:ok sql-injection-format -- names from the schema`.
The rule does not follow a
Format result through a variable (`S := Format(..); Q.SQL.Text := S`). It is a new id; it does not extend
`sql-injection-concat`. CWE-89.

## weak-tls-version

A weak protocol constant (SSL 2 / SSL 3 / TLS 1.0 / TLS 1.1) assigned or passed as a TLS version. A weak
protocol held in a variable is not seen. CWE-327.

```
drag-lint lint <file.pas> --rule sql-injection-format
drag-lint lint-all --db <project.sqlite> --rule weak-tls-version
```