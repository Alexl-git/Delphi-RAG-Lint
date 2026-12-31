# Conditional symbols of a library index

Some libraries compile only when a symbol is set: `{$IFNDEF USE_X} !!! define USE_X in your project !!! {$ENDIF}`. Others have whole parts that stand in the text only with a symbol. An index of a folder has no project file that names such symbols, so you name them: `--define` for one run, `"defines"` in the manifest for good.

```
drag-lint index C:\Libs\Reports --db Reports.sqlite --define USE_X --define LEVEL=3
```
The sources are read with `USE_X` set and `LEVEL` equal to 3, in addition to the symbols of the compiler. The names are not case-sensitive. A symbol is a name, or a name with a whole number behind `=`; anything else stops the run with exit code 2.

## What the index remembers
The symbols are a part of the index. A later run over the same folder, or over one of its files, uses them again without `--define` and says so:
```
defines: level=3, use_x, as this index was built (--define changes them, --rebuild drops them)
```
Other symbols mean other branches, so a run with a new list reads every file again. `--rebuild` without `--define` builds the index without any.

## In the manifest
```json
{ "indexes": { "sections": [
  { "name": "Reports", "db": "Reports.sqlite", "include": ["C:\\Libs\\Reports"], "defines": ["USE_X", "LEVEL=3"] }
] } }
```
`index --all` reads the section with these symbols. It works for folder sections and for library sections (`"source": "registry-libraries"`). A run by hand that writes to the index file of such a section uses its `"defines"` too, unless you type `--define`.

## Projects
A project names its symbols in its project file, per configuration, and `--build-config` picks the configuration. Therefore `--define` with `--project` or with `--all` is an error with an explanation, and `"defines"` of a project section is not used and gives a warning. Before 2.14 `index` took `--define` without a word and did nothing with it.