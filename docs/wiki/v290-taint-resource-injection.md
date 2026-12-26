# Resource injection taint rule (2.9)

`taint-resource-injection` follows text across routines to a place where it names the database a connection opens. Whoever
writes that text then decides which server or file the program works with, and a connection string can carry more settings
than the program meant to allow.

| Rule | CWE | OWASP | Default | What it reports |
|---|---|---|---|---|
| `taint-resource-injection` | CWE-99 | A03:2021 | OFF | text from a catalogued source in a connection string or a database name |

Turn it on with `--rule taint-resource-injection` (or `--enable` / a profile). It needs the project index (`--db`), like
every taint rule; see [taint analysis](taint-analysis).

## Sinks

| Code | Reported |
|---|---|
| `Conn.ConnectionString := S` on a `TFDConnection`, a class that descends from `TFDCustomConnection`, or a `TADOConnection` | yes |
| `Conn.Params.Database := S` on a FireDAC connection or connection definition | yes |
| `ConnectionString` of any other class, or of an object whose type is not known | no |
| `Conn.Params.Values['Database'] := S`, `Conn.Params.Add('Database=' + S)` | no, not followed yet |

The rows live in `rules\taint-sinks.json` (ids `resource-*`); a project can disable one by id in the `taint` object of its
lint config.

## What counts as a source

Every catalogued source: a request field, the command line, a file, a database column and also an edit box. In a desktop
program whose user picks the database on purpose such a finding is right and wanted at the same time: review the line with a
`dl:ok` marker. That is why the rule is OFF by default. `--taint-profile desktop` drops the command line, the registry, INI
files and file dialogs, not edit boxes.

## Example

```pascal
procedure TFmMain.OpenClick(Sender: TObject);
begin
  FDConnection1.Params.Database := Edit1.Text;                     // reported
  FDConnection1.Params.Database := DATABASES[ComboBox1.ItemIndex]; // silent: a name of your own list
end;
```
