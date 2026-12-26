# Desktop taint source profile (2.4)

The taint rules treat every catalogued source as attacker data. That is right for a server, a service or a web
module. A desktop tool is different: it runs with the rights of the user who starts it, so when it spawns a program
named on its own command line, or opens a folder named in an environment variable, nobody else's input is involved.
On such code `taint-command-injection` and `taint-path-traversal` mostly report the tool doing what its user asked.

The opt-in **desktop** profile trusts the sources the invoking user chooses with their own rights. The default
profile, **strict**, is unchanged.

| Profile | Sources it drops | Sources that stay |
|---|---|---|
| `strict` (default) | none; since 2.8 a command or path sink that only such sources reach is a hint | every catalogued source |
| `desktop` | the command line (`ParamStr`, `GetCommandLine`, `FindCmdLineSwitch`), `GetEnvironmentVariable`, `TRegistry.ReadString`, `TIniFile` / `TMemIniFile` `ReadString`, the `FileName` of `TOpenDialog` / `TSaveDialog` / `TFileOpenDialog`, `DragQueryFile` | typed text (Edit, Memo, ComboBox, clipboard, `ReadLn`), every network source (HTTP, Indy, web requests, uploads, archive entry names) and database columns |

The profile applies to every taint rule, `taint-sql-injection` included.

## Selecting it

In the project's lint config (`drag-lint-lint.json`):

```json
{ "taint": { "profile": "desktop" } }
```

or for one run:

```
drag-lint lint-all --db <db> --taint-profile desktop
drag-lint lint <file.pas> --db <db> --taint-profile desktop
```

The flag wins over the config in both directions: `--taint-profile strict` gives a CI job the full set on a project
whose config says desktop. Any other name is a config error (exit 2), never a silent strict run.

Pick the profile per project. A program that serves other machines (a server, a service, an ISAPI or web module)
keeps `strict`: there the command line and the registry may be under someone else's control. drag-lint does not
guess the profile from the project type.

## Your own source rows

A source row in the `taint` object can say `"local": true` to join the desktop set; a row cannot be both `local` and
`remote` (config error). The catalogue is `rules\taint-sources.json`.

## Example

```pascal
procedure TMainForm.RunDiff;
begin
  { strict: taint-command-injection, a hint since 2.8 (ParamStr). desktop: silent -- the user named the tool. }
  CreateProcess(nil, PChar(ParamStr(1)), nil, nil, False, 0, nil, nil, SI, PI);
  { both profiles: taint-command-injection -- text typed into the form. }
  CreateProcess(nil, PChar(EditCommand.Text), nil, nil, False, 0, nil, nil, SI, PI);
end;
```

See [taint analysis](taint-analysis) for the walk, the catalogues and the other rules.
