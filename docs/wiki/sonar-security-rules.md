# SonarSource-style security rules (1.64)

Two security rules, ON by default, severity warning.

## sql-injection-format

A string built with `Format(..)` whose `%s` is substituted into SQL text. A `%s` in an identifier position
is NOT reported (a sequence name in `GEN_ID(%s, 1)`, a name after `FROM` / `INTO` / `UPDATE` / `JOIN` /
`TABLE`, a select list, an `ORDER BY` / `GROUP BY` list): those cannot be parameters. It does not follow a
Format result through a variable (`S := Format(..); Q.SQL.Text := S`). It is a new id; it does not extend
`sql-injection-concat`. CWE-89.

## weak-tls-version

A weak protocol constant (SSL 2 / SSL 3 / TLS 1.0 / TLS 1.1) assigned or passed as a TLS version. A weak
protocol held in a variable is not seen. CWE-327.

```
drag-lint lint <file.pas> --rule sql-injection-format
drag-lint lint-all --db <project.sqlite> --rule weak-tls-version
```