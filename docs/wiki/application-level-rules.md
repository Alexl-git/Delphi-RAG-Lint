# Application-level lint rules

Rules about what a whole program or unit does at run time rather than how one
statement is written. All are text-based, run per unit in `lint` and `lint-all`,
and need no index (`writeln-in-gui-app` uses one to find the program; `ui-call-in-console-or-service`
uses its call graph in `lint-all`).

| Rule | Default | Severity | Fires on |
|---|---|---|---|
| `tls-verification-disabled` | ON | warning | certificate validation switched off in code: an empty Indy VerifyMode, an IGNORE_* certificate flag, a handler (named routine or anonymous method, Indy OnVerifyPeer or OnValidateServerCertificate) that accepts every certificate, VerifyPeer := False, libcurl CURLOPT_SSL_VERIFYPEER / CURLOPT_SSL_VERIFYHOST set to 0 (see the fixture for the recognised shapes) |
| `ui-call-in-console-or-service` | ON | warning | a UI call (`ShowMessage`, `MessageDlg`, `InputBox` / `InputQuery`, `Application.MessageBox`, `TDialogService`, `X.ShowModal`) that the index PROVES reachable from the main block of a console program or a method of a TService descendant; the message names the entry point and one call path: nobody may be at the desktop, and the process hangs |
| `ui-call-reachable-in-console-or-service` | OFF | warning | a dialog (`ShowMessage`, `MessageDlg`, ...) that a console program or a Windows service reaches through other units, found by ONE index walk: crosses interface and virtual dispatch, has no depth limit, and also starts at the initialization / finalization sections of the units such a program uses |
| `weak-cipher` | ON | warning | DES, 3DES, RC2, RC4 or ECB mode |
| `dunitx-test-without-assert` | ON | info | a DUnitX test method that checks nothing |
| `asm-without-win64-variant` | ON | warning | an `asm` block with no `{$IFDEF CPUX64}` variant and no Pascal fallback; a platform symbol of the library itself (`TARGET_x64`, `CORE_X86`) counts since 2.13 |
| `writeln-in-gui-app` | ON | warning | `Write` / `WriteLn` to the console in a VCL / FMX unit of a program with no console |
| `contract-unit-declares-class` | OFF | info | a unit named Intf, Interfaces or Contracts that declares a class: policy, enable with `--rule` |

`writeln-in-gui-app` skips a write whose first argument is a text-file or stream
variable, including one declared in another unit and named `*File`, `*Log`,
`*Txt`, `*Writer` or `*Stream`; it also skips code under `{$IFDEF CONSOLE}` /
`DEBUG` and routines that test `IsConsole`.

The rule also asks the program the file belongs to (1.54.1): the project whose index
the run uses, or `--project <x.dproj>`. No finding when that program is a console
program:

- `{$APPTYPE CONSOLE}` in its `.dpr`, not in a comment or a string. The last
  `{$APPTYPE}` wins, as in the compiler. A conditional `CONSOLE` counts, a conditional
  `GUI` does not.
- no `{$APPTYPE}`: `DCC_ConsoleTarget` = true in the `.dproj` for the indexed platform and
  config. `AppType` = Console alone is IDE metadata, the compiler never sees it.
- `AllocConsole` or `AttachConsole` in the `.dpr`.

The `.dpr` / `.dproj` are read when linting, once per run, only when there is a write to
report. A loose file, a folder index, a package and a library have no known program: the
file's own text decides. `{$APPTYPE}` inside an include file of the `.dpr`, and a console
allocated in another unit, are not seen.

`ui-call-in-console-or-service` decides "console program" the same way (1.54.1): the
`{$APPTYPE}` directives of the `.dpr` (not a comment or a string, the last one wins, a
conditional `CONSOLE` counts), `AllocConsole` / `AttachConsole`, and `DCC_ConsoleTarget`
of the run's `.dproj`.

Since 2.5 (owner ruling 2026-12-23) it fires only where reachability is **proven**:

- Per file (`lint`, no index needed) it reports a UI call written directly in the main
  block of a console program, and one written directly in a method of a Windows service
  class (a TService descendant declared in the same file). Both are entry points
  themselves. A UI call inside a routine of the program is left to the index walk.
- In `lint-all` it walks the index backwards from every routine whose code makes a UI
  call (not one that names it only in a comment or a string) over **certain** call edges
  and certain interface / virtual dispatch edges, with no depth limit, to the main block
  of a console program or a method of a TService descendant. It reports the call site
  at that entry point. An unresolved or uncertain edge never counts (fail-closed): a
  procedure value, a call the resolver could not bind, a DFM-bound event handler.

The message names the entry point and one path that ends in the UI call:

```
ShowMessage is reachable from the main block of console program ConProg: ConProg -> UShared.AskUser -> ShowMessage -- ...
ShowMessage is reachable from service method TMySvc.ServiceExecute (its class descends from TService): TMySvc.ServiceExecute -> UShared.AskUser -> ShowMessage -- ...
```

A shared GUI unit that a console program uses, but whose UI routines only a GUI program
calls, stays silent. So does a UI routine of the program that nothing calls. Before 2.5
a text pass matched routine names in the program's uses closure and an 8-hop walk also
started from routines that only touch a control (`ui_affinity`); both reported paths no
edge proves (0 of 4 sampled findings were true).

Since 1.67 the OFF-by-default rule `ui-call-reachable-in-console-or-service` walks the index
backwards once from every routine that shows a dialog (or touches a VCL control: since 2.5 only this rule starts there): over certain call edges and
over certain dispatch_edges rows (a call of `IGreeter.Greet` or of a virtual `TBase.Run` reaches the
implementing / overriding method that shows the dialog -- an `inherited` call of the base does not), with one
visited set for the whole run instead of the 8-hop cap (since 2.5 the ON rule runs the same walk). Its entry points are the main block of a console
program, the main block of a service program (a non-console program whose uses clause names Vcl.SvcMgr / SvcMgr),
every method of a TService descendant, and the initialization / finalization section of every unit such a program
uses (a dialog shown directly there is reported too). It reports only call sites the ON rule
`ui-call-in-console-or-service` did not report in the same run; with that rule off it reports every site it
reaches. Chains print `->` for a call and `=>` for a dispatch hop. Not followed: DFM-bound event handlers,
TThread.Execute overrides started by the RTL, RTTI / message dispatch. `lint-all` only.

```
drag-lint lint-all --db <db> --enable ui-call-reachable-in-console-or-service
drag-lint lint-all --db <db> --rule ui-call-reachable-in-console-or-service      (runs it alone)
```
