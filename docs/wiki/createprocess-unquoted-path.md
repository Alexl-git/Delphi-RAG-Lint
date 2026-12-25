# createprocess-unquoted-path

A lint rule for a program path that is not wrapped in double quotes in a command line Windows has to
split itself (CWE-428). **OFF** by default
(`drag-lint lint <file> --rule createprocess-unquoted-path`, or `--enable createprocess-unquoted-path`),
category `bug-patterns`, severity `warning`, no autofix.

```pascal
CreateProcess(nil, PChar(ADir + '\app.exe -x'), ...);           // reported
CreateProcess(nil, PChar('"' + ADir + '\app.exe" -x'), ...);    // silent: quoted
```

With a nil `lpApplicationName`, and in `WinExec`, Windows takes the program out of the command line.
For `C:\Program Files\Tool\app.exe -x` without quotes it tries `C:\Program.exe` first, so a file
planted there runs instead of yours.

Reported: `CreateProcess` / `CreateProcessW` with a nil application name, and `WinExec`, when the
command line (through `PChar` / `AnsiString` casts and one local assignment) is a `+` chain that
starts with a runtime value, or a literal path whose program part holds a space and has no opening
quote.

Silent: a first part that opens with a double quote or goes through `AnsiQuotedStr`, a literal path
without a space, a named constant, a non-nil application name, a command line that is one variable
or a `Format` call, a variable assigned twice, and `ShellExecute` (its file is a separate argument).

Also silent (2.7), for the first part of the chain or the one assignment that fills it: a variable
that by its name holds a whole command line (`pCmd + ' /x'`, `CmdLine + ..`), the command interpreter
(`ComSpec`, `GetEnvironmentVariable('COMSPEC')`), an 8.3 path from `ExtractShortPathName`, and a local
whose text already starts with a double quote. `Cmd + ' ' + Params` is still reported: there `Cmd` is
the program.

## Why it is OFF

Of 7 sites found on real code, 4 were right; the 3 wrong ones are the shapes that are silent since 2.7.
Seven sites are too few to turn a rule on for everyone, and the rule cannot see what a runtime value
holds, so a path that never contains a space is still reported.