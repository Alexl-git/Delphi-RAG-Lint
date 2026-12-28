# Where the charts find Graphviz

**The charts draw their pictures with Graphviz `dot.exe`; this page says where the
engine looks for it and how to point it somewhere else.** The text answers of
`drag-lint ask` and the Reports menu never need Graphviz: when no `dot.exe` is found
the text is still delivered, with exit code 0 and the line `NOTE the chart could not be drawn: Graphviz (dot.exe) was not
found, so only the picture is missing`. The page of the answer (`index.html`, the one RAD Studio and DL Console show) then holds the text and that line
instead of the picture. (Up to 2.9 only `round-trip` and `knowledge-map` did so; the other questions stopped.)

## The order

The engine takes the first candidate that exists:

| step | where | how to set it |
|---|---|---|
| 1 | `DRAGLINT_DOT` | environment variable naming `dot.exe` |
| 2 | `%APPDATA%\drag-lint\settings.json`, key `dot` | `{ "dot": "C:\\Graphviz\\bin\\dot.exe" }` |
| 3 | `graphviz\bin\dot.exe` in the charts files folder | an installed copy |
| 4 | `graphviz\bin\dot.exe` one folder above it | the [Setup installer](Setup-Installer) layout |
| 5 | `graphviz\bin\dot.exe` in the folder above `charts\` | an earlier installed layout |
| 6 | `dot.exe` on `PATH` | a Graphviz you installed yourself |
| 7 | a fixed path built into the engine | the default of the drag-lint development machines only |

A missing or unreadable `settings.json`, a missing key or an unset variable is
skipped. A path someone SET -- `DRAGLINT_DOT` or the `settings.json` key -- that does
not exist is an error naming where it was set, so a typo never silently picks another
file. When nothing exists, `ask` answers without a picture (see above); a command that only draws stops, and its error names every place looked at, in order. `PATH` is
walked entry by entry; the current folder is never searched.

## Examples

```
$env:DRAGLINT_DOT = 'C:\Graphviz\bin\dot.exe'     (this session only)
```

or, for good, in `%APPDATA%\drag-lint\settings.json`:

```
{ "dot": "C:\\Graphviz\\bin\\dot.exe" }
```

## See also

[Charts and the IDE](Charts-and-the-IDE), [Diagrams and Charts](Diagrams-and-Charts),
[ask](ask). Code: `src\charts\DRagLint.Charts.Tools.pas` (`ResolveGraphvizDot`).
