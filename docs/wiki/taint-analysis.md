# Taint analysis

Six lint rules follow a value from a catalogued source to a dangerous sink across routines and units: `taint-sql-injection` (CWE-89), `taint-command-injection` (CWE-78) `taint-path-traversal` (CWE-22), `taint-deserialization` (CWE-502, request body to a component or object reader), `taint-html-output` (CWE-79, request field to a response write) and `taint-log` (CWE-117, off by default; turn on with `--enable taint-log`). They walk the `data_flows` facts that the indexer writes (extractor 1.26.0-alpha), so they need a project index.

## Running it from the CLI
```
drag-lint lint-all --db <db> --rule taint-sql-injection
drag-lint lint <file.pas> --db <db> --rule taint-path-traversal
```
`lint-all` runs the taint rules that are on. `taint-command-injection` and `taint-path-traversal` are OFF by default since 2.8: in a desktop or console program the command line and the paths come from the user himself (2 of 29 and 1 of 46 findings were right). **Switch both on for a server**: `"enabled": ["taint-command-injection", "taint-path-traversal"]`. `taint-log` is off too. `lint <file>` runs them only with `--db`. A run that disables every taint rule skips the taint stage. Findings carry the path from source to sink.

Since 1.52 each rule reports **one finding per sink site** (file, line, column, rule), however many sources or paths reach it. The message names the best path (certain before weak, then the shortest) and, when more than one distinct path reaches the sink, ends with a summary such as `(4 sources, 6 paths)`. Nothing is dropped: in `--format json` the `path` key holds that best path (source first, sink last) and `paths` lists every distinct path, best first. A `dl:ok` marker on the sink line reviews the whole site, as it did each per-path finding before (the marker hash is unchanged). `max_paths_per_sink` is still accepted in the config and ignored.

Since 1.52.3 a value that a routine writes into **one field** of a `var` / `out` parameter (`pUnits[I].Error := Line`) is followed as that field only. If no routine on the rest of the path names that field, the hit is dropped: a dcc message stored in `TGpaUnit.Error` no longer makes a later delete through `TGpaUnit.PasPath` a path-traversal finding. The hit is kept when the field is named in the code of any routine on the rest of the path (a comment or a string literal that says "error" does not count), when the routine also assigns the parameter whole (`pUnits := ...` or `pUnits[I] := ...`), when the value passes through a call's result or out parameter, or when it passes through a field or global. Only a proven absence drops a hit.

Since 2.12 a value written into **one member** of a field or unit variable (`FData.Connection.ConnectionString := X`) reaches the reads of that member only. Before, every later read of `FData` counted as that value. Members that show the same text still count as one: `Text` and `Lines` of a list, `URL` and `Host` of an address, two properties of one field. A getter, a method and the object handed on as a whole count too, because nothing is known about them there.

Since 2.3 a record initialised with `pOpts := Default(TOpts)` and then filled field by field is still followed field by field (the `Default` line is no whole assignment). A record passed whole into a call is followed past that call too: when the record reaches the value only through calls (`Db := IndexOf(pOpts)`) whose code names none of the tagged fields and whose result (or out parameter) cannot hold the record -- not the record's own type, a record or alias type of the project, `TValue` or a bare generic -- the hit is dropped. A settings record whose `LspExe` field came from the registry no longer taints the index path built from its `DbPath` field. A call into library code, a catalogued propagator, or a call that returns the record (`CopyOpts(pOpts).LspExe`) keeps the old answer.

## Catalogues
The sources, sinks, propagators and sanitizers are JSON files shipped in `rules\`: `taint-sources.json`, `taint-sinks.json`, `taint-propagators.json`. The `taint` object of `drag-lint-lint.json` extends them (`sources`, `sinks`, `propagators`, `sanitizers`, `disable`, `max_depth`, `lib_depth`, `max_rounds`, `follow_ambiguous`, `weak_receiver_regex`, `weak_severity_drop`, `max_paths_per_sink`, `second_order`, `profile`). A source row can name `categories` and `trusted_args`: the command line, a dropped file and a file dialog are not path-traversal sources, and `ParamStr(0)` is the module path, not user input. `GetEnvironmentVariable` is a source by default (a service may read a variable a lower-privileged user sets); a project whose environment is operator-set switches it off per project with `"taint": { "disable": ["getenvironmentvariable"] }` in its `drag-lint-lint.json` (drag-lint's own config does).

Since 2.3 a source row can also name the **host environment** the tool runs in: `host_args` (`GetEnvironmentVariable('BDS')`, the RAD Studio root the IDE sets) and `host_keys` (regexes over the registry key the reading routine opens with `OpenKey` / `OpenKeyReadOnly`, a literal or a string constant of the unit, under `HKEY_CURRENT_USER`; shipped: `^Software\\Embarcadero\\BDS\\`). Such a value is trusted only for the rules in `host_categories` (default and shipped: path traversal and regex injection); every other rule, another root (`HKEY_LOCAL_MACHINE`) or another application's key still reports it.

Since 2.4 the opt-in **desktop profile** (`"taint": { "profile": "desktop" }`, or `--taint-profile desktop` on `lint` / `lint-all`) trusts every source row marked `"local": true` -- the command line, the environment, the user's own registry and INI values, dialog and dropped file names -- for every taint rule; typed text, network and database sources stay. The default `strict` profile is unchanged. See [desktop taint source profile](v240-taint-desktop-profile).

## Database columns are sources (1.68)

Since 1.68 (G-73) a value read from a database column is a taint source by default -- second-order
injection: text that was stored earlier comes back from the database into a query, a command line, a
path or HTML. The catalogue rows are `db-field-asstring` (`TField.AsString`), `db-field-value`
(`TField.Value`), `db-field-aswidestring`, `db-field-asansistring`, `db-field-asvariant` and
`db-dataset-fieldvalues` (`TDataSet.FieldValues`); a descendant field class (`TStringField`) counts.
`Q.FieldByName('NAME').AsString` and `Q.Fields[0].AsString` count too: the walk reads the member chained
after the call, also when the index bound that member only in the platform library (refs.external_target). `AsInteger`, `AsFloat` and the other typed accessors are not sources. The sources are
weak, so a finding they start is a warning, not an error.

**SQL injection only.** A database column feeds ONLY the SQL-injection rule: the six rows carry
`"categories": ["sql"]`, so under the command-injection and path-traversal rules a column value is trusted and the branch stops clean (a stored file name reaching `ShellExecute` or a file API gives no finding). Any other source still reaches those sinks. To widen a column to another rule, add a `taint.sources` row of your own with the wider `categories`.

Before 1.68 these rows shipped `"enabled": false` and `second_order: true` turned them on; that key
still exists for config rows. A project that trusts its database turns them off in its
`drag-lint-lint.json`:

```
{ "taint": { "disable": ["db-field-asstring", "db-field-value", "db-field-aswidestring",
                         "db-field-asansistring", "db-field-asvariant", "db-dataset-fieldvalues"] } }
```

## An existence check lowers a command finding to a hint (1.68)

Since 1.68 (FP151-5) a `taint-command-injection` finding whose tainted value is checked with
`FileExists`, `DirectoryExists`, `TFile.Exists` or `TDirectory.Exists` earlier in the same routine is
reported at severity **hint** instead of error. The sink line must name the checked identifier, or a
local assigned from it after the check (`CmdLine := '"' + AExe + '" ' + AArgs`). The finding is not
dropped: an existence check proves the program is there, not that the command line is safe, so it is
not a sanitizer. A check on another value (a config file) does not count.

## A path the user chose is a hint (2.8)

A `taint-path-traversal` finding is a **hint** when every value that reaches the call was chosen
by the user who runs the program: the command line, an environment variable, the program's own registry keys and INI files,
the file name of a dialog, and the text of a control. That user has the rights of the program already. The
message ends with `(hint: the value comes from the user who runs the program, with the same rights)`. As soon as one
other source reaches the call (a network read) the usual severity applies and that source names the
message. Command and SQL findings keep their severity: a quote character in the value changes the command or the statement
whoever typed it.
The [desktop profile](v240-taint-desktop-profile) still drops the `local` sources altogether.

Since 2.8 two more things are no findings: `System.Move` and `System.Delete` (memory and text, not files), and the rows
read through a connection whose database file name the user gave.

## Credential values use the same walk (2.0)

`credential-exposure` follows a password, API key or token to a log, an exception text or a file, and FireDAC macro text is a SQL sink: see [Credential rules](v200-credential-rules.md). Sink rows accept the optional keys `proven` and `unless_mentions`.

## Archive entries, uploads and the folder test (2.1)

Two more sources feed `taint-path-traversal`, because the other side chooses the name and may write `..\..\` or a drive
letter into it:

* the entry names of an archive: `TZipFile.FileNames` and `TZipFile.FileName[I]` (path rule only);
* the file name of an upload: `TAbstractWebRequestFile.FileName`. The RTL hands it over as the client sent it.

`TZipFile.Extract(Name, Folder)` is a new sink for the name. An RTL that joins the two without a check writes
an entry `../x.txt` outside the folder. The RTL of RAD Studio 13.2 checks: `Extract`, `ExtractAll` and `ExtractZipFile` raise
`EZipException` there, so with that version such a finding matters only for code that is also built with an older one.
Code that reads an entry and writes the file itself has no such guard in any version. `Extract(Name, Folder, False)` drops the folders of the entry and is silent.

The folder itself, the second argument of `Extract`, is a sink only for text from another machine (a request field, a
response body), since 2.9: a folder the user of a desktop program picks is wanted. Such a sink row carries
`"remote_only": true`.

A finding is dropped when the routine tests the path first: `Full.StartsWith(Root)`, `StartsText(Root, Full)`,
`Pos(Root, Full) = 1`, `Name.Contains('..')`, `TPath.HasValidFileNameChars(Name)`, or a call whose name says so
(`IsInsideFolder(Root, Full)`). The tested variable must be linked to the one the sink uses by assignments in that
routine. A prefix that is a string literal (`Name.StartsWith('tmp')`) is no test. A project function that makes the test
itself returns a checked path. `ExtractFileName` and `TPath.GetFileName` clean a name as before.

Not read: `TZipFile.ExtractAll` and `TZipFile.ExtractZipFile`. They behave like `Extract`, but the
call does not say where the archive comes from. For an archive from another party, loop over `FileNames`, test each
target, then extract. The attachment names of Indy's MIME decoder are no source: Indy replaces the path characters.

## Reaching it in the IDE
No dedicated IDE surface. The findings appear with the other lint findings of the project.

## What it needs
An index of the project (`drag-lint index --project <file.dproj>`) with the 1.37.0 extractor, so the `data_flows` table is filled.

## Taint through exceptions

A tainted value that leaves a routine inside an exception is followed into the handler that catches it:

```
procedure Load;                          procedure Run(Q: TFDQuery);
begin                                    begin
  raise EBadName.Create(                   try
    'unknown ' + ParamStr(1));               Load;
end;                                       except
                                             on E: EBadName do
                                               Q.SQL.Text := E.Message;   // taint-sql-injection
                                           end;
                                         end;
```

The finding is reported at the handler's sink, under the ordinary rule id (`taint-sql-injection`,
`taint-html-output`, ...), one per sink site and rule. Its message reads "Tainted data reaches Text
through exception EBadName: raised in Load (line N), caught in Run (line M) -- CWE-89" and its path
runs source -> raise -> handler -> sink.

How the two sides are joined (deterministic, from the index; no heuristics on names other than the class):

* class: the handler catches the raised class -- the same class, an ancestor of it (`on E: Exception`
  catches everything), or a bare `except` / `ExceptObject`;
* reach: the raise is in the handler's own routine or in a routine it calls, at any depth (12 call
  hops, 4000 routines per handler at most), over the resolved call edges;
* taint: the raised constructor argument is checked by the same walk as every other taint rule, so the
  sources, propagators, sanitizers and categories are the ones of the catalogue.

Limits:

* the exception value must reach the sink inside the handler's routine (directly or through locals); a
  handler that passes `E.Message` to another routine which holds the sink is not reported;
* a sink entry that names a "type" is matched by its shape in the handler and reported weak;
* `raise;` and `raise E` (re-raise) are not followed; calls dispatched at run time (virtual through an
  interface, event handlers) are not followed by the reach search;
* the try block is not narrowed: a raise anywhere in the handler's routine or its callees is joined.

The `else` part of an except block is analysed too (1.56); before, its statements produced no data-flow
rows and no flow findings. No CLI surface change and no new rule id.

## Per-call-site summaries (1.69)

A routine's summary says which of its parameters reach its result or out parameters, and each call
site maps those parameters onto ITS arguments. Since 1.69 this also holds when the routine passes the
parameter through a field or unit variable it writes and then reads itself (`FCmd:= S; Result:= FCmd`):
before, that hop stood for every caller of the routine, so a call with a constant argument was reported
because another call passed user input. Writes by other routines still stand for all their callers, and
a write on or after the read line is still treated as a value left by an earlier call. Fixture:
`tests\lint-project\taint-cs\uCallSite.pas`. No CLI surface change and no new rule id.

## Object sensitivity (1.69)

A value read back through a method of an object (`K2.GetCmd()` returning a field that `K2.SetCmd(S)` wrote) used
to come from EVERY instance of the class: a tainted `K1.SetCmd(ParamStr(1))` was reported at `K2.GetCmd()` too.
Since 1.69 the alias facts decide it when the receiver is a FRESH instance of the routine: created there
(`TKeeper.Create`), held only by locals, never passed on, stored, returned or turned into an interface, and neither
its constructor nor a method called on it (or a routine that method calls) lets `Self` escape. Then the field can
only hold what calls on THAT instance in the same routine wrote, and a source written through another instance is
dropped. Everything else keeps the old answer: a parameter or a call result as receiver, two field hops, a global
on the way, a field of another class. A bare `K.GetCmd` without parentheses is still read as `K` itself by the
data-flow facts and carries no field value. Fixture: `tests\lint-project\taint-os\uObjSens.pas`. Needs an index
built by 1.69; no CLI surface change and no new rule id.

## Objects of library classes (1.70)

When the project index holds library source, a value stored in a field of a LIBRARY class (`TJSONString.FValue`,
`TDictionary.FItems`) used to taint every routine that reads any object of that class. Since 1.70 such a step is
kept only when the routine that stored the value and the routine that reads it back can hold the same object: the
same routine, two methods of one class, one calls the other, or one routine calls both. A file is library source
when its path contains `\embarcadero\`, `\program files` or `\dcc\`. Fields of project classes are followed as
before. What this misses: an object that travels farther, for example through a global variable or two calls up and
down. Fixture: `tests\lint-project\taint-libinst`. No new option, no new rule id.
