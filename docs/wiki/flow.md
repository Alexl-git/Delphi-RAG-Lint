# flow

What can run after a routine. Reach for it when something runs twice, runs late, or runs although nobody calls it.

## Running it from the CLI
```
drag-lint flow --from <routine> [--to <routine>] [--depth N] [--only-project] --db PATH [--json]
```
`--from` takes a bare or qualified name, or the end of one in any case. When several routines have the name, they are listed
and the exit code is 2. The verb only reads: the index and the sources.

## What it follows
| Kind | From | To |
|---|---|---|
| `call` | a call, a property with a setter or getter method, `inherited` | the routine; overrides and implementations as `low` |
| `message` | `PostMessage`, `SendMessage` (and Notify, Timeout, Callback), `Perform` | the method declared `message <number>` in the class of the window |
| `timer` | `Timer1.Enabled:= True`, `Timer1.Interval:= 500`, `SetTimer(Handle, 1, 500, nil)` | the `OnTimer` handler, from the form file or from code |
| `event` | `FOnDone(Self)`, `Button1.OnClick(Self)`, a method passed as an argument | the handlers assigned to it |

A message number is compared by value: `wm_User+6`, `WM_USER + 6` and `$406` are one message. The window decides the class:
`Handle` is the object itself, `frmMain.Handle` is the class of `frmMain`. So two forms that both use `WM_USER+6` are kept
apart. A timer is found by the class that holds it, not by its name alone. Binary form files, and form files over the size
limit of the indexer, are read from disk.

## Reading the answer
```
uMain.TfrmMain.btnStatsClick  uMain.pas:29
  timer   frmFolders.Timer1 after 1000 ms -> uFolders.TfrmFolders.Timer1Timer  uFolders.pas:26  [line 38]  if frmFolders <> nil
    message posted WM_USER+6 -> uFolders.TfrmFolders.WMUser6  uFolders.pas:32  [line 29]
      call    uWork.RunDueItems  uWork.pas:20  [line 34]
      message posted wm_User+6 -> uMain.TfrmMain.WMUser6  uMain.pas:49  [line 37]  if frmMain <> nil
        call    uWork.RunDueItems  uWork.pas:20  [line 51]  << repeated (first in uFolders.TfrmFolders.WMUser6)
```
* First what runs inside the routine, then posted messages, then timers.
* `[line N]` is the place in the routine above; `x3` = three such places.
* `if`, `while`, `case` give the nearest condition around the place, not all of them.
* `medium` and `low` are the confidence; nothing means high. A `low` link is listed and not followed.
* `<< repeated` = the same routine is shown in full elsewhere: this is the work that runs twice.
* `?` = the target is only known at run time, or there is none; the text in brackets says why.
* `..` = there is more below; raise `--depth` or start there. One answer shows at most 400 links.

## The way to one routine (--to)
Prints only the shortest way. Links of low confidence are used only when there is no other way. Exit code 1 = no way; the
places where the trail was lost are then listed.

## JSON
`--json` gives the schema `flow/1`: `from`, nested `links` with `kind`, `confidence` (`high`, `medium`, `low`, `unknown`),
`runs` (`inside`, `posted`, `delayed`), `line`, `target`, `via`, `delay_ms`, `condition`, `note`, `sites`, `repeated`,
`not_followed`, and `library_calls` and `messages_without_handler`. With `--to`: `found`, `path`, and `unknown` when there is no way.
The MCP tool `flow` returns the same.

## What it does not follow
The life cycle of a form (`Create` to `OnCreate`, `Show` to `OnShow`), a thread from `Create` or `Resume` to `Execute`, events of
a dataset (`Open` to `AfterOpen`), actions, and messages sent by Windows or by a library. A `WndProc` that handles a
message is only looked at in the class of the window. A method given to `Synchronize` is
listed as a callback of medium confidence.

## What it needs
An index IS required. The project's DB lives at `<project folder>\_D-RAG\<project file>.sqlite`; run
`drag-lint resolve-dbs --project <X.dproj>` if unsure. After an edit, index again: the places come from the index.
