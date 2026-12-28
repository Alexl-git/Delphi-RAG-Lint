# Text rules (`bidi-control`, `invisible-char`, `control-char`, `todo-comment`, `file-header`, `hardcoded-string`)

Rules that read the raw text of a unit (and its sibling `.dfm`), not the parse tree. The three character rules look at the bytes before any decoding.

## Running it
```
drag-lint lint <unit.pas> --db <project.sqlite>
drag-lint lint-all --db <project.sqlite> --rule bidi-control
drag-lint lint <unit.pas> --db <project.sqlite> --enable todo-comment,file-header,hardcoded-string
```

## What it reports
| rule | default | fires on |
|---|---|---|
| `bidi-control` | ON | a bidirectional control character (U+061C, U+200E/F, U+202A-202E, U+2066-2069) in the `.pas` or the text `.dfm`: the code can read differently from how it compiles |
| `invisible-char` | ON | a zero-width or invisible character (soft hyphen, U+200B-200D, U+2060-2064, a second U+FEFF, Hangul fillers) |
| `control-char` | ON | a control character (NUL, U+0001-U+001F except TAB / LF / FF / CR, U+007F; U+0080-U+009F only in a file with a UTF-8 mark, since 2.12: in an ANSI file such a byte is a letter), a Ctrl-Z that is not the last byte, or an invalid UTF-8 byte in a file that starts with a UTF-8 byte order mark |
| `todo-comment` | OFF | a comment whose text starts with `TODO` or `FIXME` (`//`, `{ }`, `(* *)`, IDE form `{ TODO 1 -oOwner : text }`) |
| `file-header` | OFF | a unit that does not start with the lines of the configured header (lint config key `header`, else `drag-lint-header.txt`) |
| `hardcoded-string` | OFF | a string literal with words for people (two or more words, a space) inside a statement body |

## What it does not report
- Binary `.dfm` files (stream signature `TPF0`) and UTF-16 NULs (the BOM tells the encoding).
- High bytes in a file without a BOM: that is legacy ANSI, not corruption.
- `hardcoded-string`: constants, resourcestrings, `uses ... in` paths, SQL text, paths, markup, format-only strings, strings compared with `=` / `<>`, and arguments of `Assert`, `OutputDebugString`, `Log*`, `Trace*`, `Debug*`. Since 1.52.2 also: logger calls (`CodeSite*`, and any call on a receiver named `Log`, `*Log`, `Logger*`, `CodeSite`, e.g. `FLog.Info(...)`), INI / registry key calls (`ReadString`, `WriteString`, `ReadInteger`, `WriteInteger`, `ReadBool`, `WriteBool`, `ReadSection*`, `EraseSection`, `DeleteKey`, `ValueExists`, `OpenKey` and the other typed `Read*` / `Write*` pairs), option-table calls (`MakeOpt*`, `AddOpt*`, `RegisterOption*`, `DefineOption*`, `NewOpt*`), and every literal of a statement that joins pieces with `+` and holds a SQL piece (one starting `select`, `from`, `where`, ...). Plain literals in UI calls (`ShowMessage`, `Caption:=`, `raise Exception.Create`) still fire. Since 1.52.3 the `Log*` skip names known logger calls only (`Log`, `LogMessage`, `LogError`, `LogInfo`, `LogWarning`, `LogDebug`, `LogFmt`, ...), so `Logout(...)` / `Login(...)` text fires; and a UI sentence that merely starts with `Select` / `Set` / `With` followed by a lead-in word (`Select a file`, `Set the volume`, `With this option`) is no longer dropped as SQL (`select a from t` still is).
- `file-header`: no `header` key and no template file means no finding.

## Configuration
`file-header` takes its template from the lint config key `header` (1.67) when it is set, else from `drag-lint-header.txt`, searched from the unit's folder upwards (10 levels). Trailing blanks on a line are ignored; the file must start with the template lines.

The `header` key is a string option: a JSON string, or an array of strings (one per line). A value that spans lines, or starts with a comment opener (`{`, `(*`, `//`), is the template text itself; any other one-line value is the path of a template file, relative to the folder of the lint config. A path that does not exist is reported once per unit (`Header template file not found: ...`) instead of being taken as a one-line header. An empty value means "not set". A profile that names `header` replaces the top-level value.

```json
{ "enabled": ["file-header"], "header": ["{ Acme Corp", "  Licence: internal }"] }
{ "enabled": ["file-header"], "header": "templates\\acme-header.txt" }
```

## Fixing it
No autofix: removing a character from a string literal changes the program, and the other rules are advisory. Delete the character in an editor that shows it, or move the text into a resourcestring.
