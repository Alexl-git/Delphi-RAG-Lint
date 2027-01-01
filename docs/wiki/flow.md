# flow

What can run after a routine, and what starts it. Reach for it when something runs twice, runs late, or runs although nobody calls it.

## Running it from the CLI
```
drag-lint flow --from <routine> [--to <routine>] [--depth N] [--min-confidence high|medium|low] [--only-project] --db PATH [--json]
drag-lint flow --to <routine> [--depth N] [--min-confidence high|medium|low] --db PATH [--json]
```
`--from` takes a bare or qualified name, or the end of one in any case. When several routines have the name, they are listed
and the exit code is 2. The verb only reads: the index and the sources.

The name of a program stands for its main block, the statements between the last `begin` and `end.` of the .dpr:
`drag-lint flow --from MyApp --db MyApp.sqlite` starts there, at `Application.CreateForm` and `Application.Run`. A routine of that name goes first.

A component or one of its events stands for the handler (2.20): `--from tmrAuto`, `--from TfrmMain.tmrAuto`, `--from TfrmMain.btnGo.OnClick`,
`--from TfrmMain.OnShow`. The first line names the event and its place. Several events of one name are listed, exit code 2. An event without a
component, such as `OnTimer`, names nothing. `--to` takes the same names.

## What it follows
| Kind | From | To |
|---|---|---|
| `call` | a call, a property with a setter or getter method, `inherited` | the routine; overrides and implementations as `low` |
| `message` | `PostMessage`, `SendMessage` (and Notify, Timeout, Callback), `Perform` | the method declared `message <number>` in the class of the window |
| `timer` | `Timer1.Enabled:= True`, `Timer1.Interval:= 500`, `SetTimer(Handle, 1, 500, nil)` | the `OnTimer` handler, from the form file or from code; the method for `WM_TIMER` |
| `timer` | `SetTimer(0, 0, 500, @Tick)` | the procedure `Tick` (2.20) |
| `timer` | `TfrmA.Create`, `Application.CreateForm` of a form with a timer that is on in the form file | its `OnTimer` handler, `medium`: code can switch the timer off before it runs; `low` when the constructor or `OnCreate` of the form does so (2.20) |
| `event` | `FOnDone(Self)`, `Button1.OnClick(Self)`, `Button1.Click`, `Action1.Execute`, a method passed as an argument | the handlers assigned to it |
| `form` | `TfrmA.Create`, `Application.CreateForm`, `Show`, `ShowModal`, `Visible:= True`, `Hide`, `Close`, `ModalResult:= mrOk`, `Free`, `Release` | `OnCreate`, `OnShow`, `OnActivate`, `OnCloseQuery`, `OnClose`, `OnHide`, `OnDestroy`, the destructor, and the form's own `DoShow`, `Loaded` and the like |
| `thread` | `TWorker.Create(False)`, `Resume`, `Start`, `Synchronize`, `Queue` | `Execute`, the method that is handed over, `OnTerminate` |
| `data` | `Open`, `Active:= True`, `Close`, `Next`, `Locate`, `Edit`, `Append`, `Post`, `Cancel`, `Delete`, `Refresh` | `BeforeOpen`, `AfterScroll`, `OnNewRecord`, `AfterPost` .., and `OnDataChange` and `OnStateChange` of the data sources |
| `data` | a value for a field: `qryAAmount.AsFloat:= 1`, `qryA.FieldByName('Amount').AsFloat:= 1`, `qryA['Amount']:= 1`, `Clear` | `OnValidate`, `OnChange`, `OnCalcFields`, `OnDataChange` of the data sources; for `Text:=` the `OnSetText` handler; for reading `Text` or `DisplayText` `OnGetText` |
| `data` | `Next`, `First`, `Locate`, `Append`, `Refresh` .. while a row is being edited | `BeforePost` and `AfterPost` (the row was changed), `BeforeCancel` and `AfterCancel` (it was not) |
| `data` | `ExecSQL`, `ExecProc`, `Execute` | `BeforeExecute`, `AfterExecute` where the dataset has them; else nothing |
| `form`, `event` | `Width`, `Height`, `ClientWidth`, `ClientHeight`, `Align`, `BoundsRect`, `SetBounds` of a form or component with an `OnResize` handler | `OnResize`, as `medium`: only `when its size changes` |
| `event`, `form` | `Invalidate`, `Repaint`, `Refresh`, `Update` of a control or form, also in a `with` and in the control itself | its `Paint`, its method for `WM_PAINT` and its `OnPaint` handler; also the paint boxes and graphic controls that stand directly on it |
| `event` | `PostMessage`, `PostThreadMessage`, `Application.ProcessMessages`, `HandleMessage`, `Application.Run`, `ShowModal` | the handlers of `Application.OnMessage` and of `OnMessage` of a `TApplicationEvents` |

A message number is compared by value: `wm_User+6`, `WM_USER + 6` and `$406` are one message. The window decides the class:
`Handle` is the object itself, `frmMain.Handle` is the class of `frmMain`. So two forms that both use `WM_USER+6` are kept
apart. Since 2.20 the window can also come from elsewhere:

| Window | Who receives the message |
|---|---|
| a field or unit variable set by `AllocateHWnd(WndMethod)` | `WndMethod` when its code names the message; the `message` method of its class when it calls `Dispatch`. A `WndMethod` that does neither is a `low` candidate |
| a field or unit variable set by `FPeer:= frmMain.Handle` | the class of `frmMain`, `medium` |
| `FindWindow('TfrmMain', nil)` | the class `TfrmMain`, `medium` |

All places of the project that write the field count. With two different windows each is listed as `medium`, `one of 2 windows`. When one place
cannot be read, for example `FWnd:= AWnd` from a parameter, the window stays `?`.

A message number in a local variable is followed when every value it gets is a constant; those links are `medium`. A number that comes in as a parameter,
from a field or from a calculation stays `?` with `the message number is only known at run time`.

A timer is found by the class that holds it, not by its name alone. Binary form files, and form files over the size
limit of the indexer, are read from disk.

A dataset saves by itself when it leaves a row that is being edited. Where the routine calls `Edit` or `Append` before, the
link is `medium`; where the row may only be in edit state from elsewhere, the first move gets a `low` candidate, marked `a guess`. `Close` never
saves: it is a `low` candidate for `BeforeCancel`. Only persistent fields, the ones in the form file, have handlers.

### Painting
`Invalidate` only asks: the control is painted after the current messages, so its links stand behind the work of the routine.
`Repaint` and `Refresh` paint before they return, `Update` only paints what is already waiting. In a unit that uses FireMonkey
units all of them only ask. Painting links are `medium`, never high, because a hidden control is not painted; the text in brackets says when.

* A `Paint` of your own that calls neither `inherited` nor `OnPaint` keeps the handler from running. Then only `Paint` is listed.
* A form draws the paint boxes on it, so `Invalidate` of the form also leads to `pbView.OnPaint`. A panel or a list on the form
  is a window of its own: it is not painted with the form.
* A variable of a base class can hold a descendant with a `Paint` of its own: those are `low` candidates. In a control of your own,
  `Invalidate` can mean every object of the class: the `OnPaint` handlers of such objects are `low` candidates too.
* A variable of type `TControl`, or an entry of `Controls[I]`, can be any control: the line says `?` and `the control is only known at run time`.
  Datasets and printers have `Refresh` and `Update` as well, so these two say nothing when the class of the object is not known.

### Application.OnMessage
This handler sees each message that is taken from the queue, before the window gets it. A message from `SendMessage` never passes it.
The links are `medium`: which handler is assigned at that moment is not known. After a `PostMessage` to a window that is not known,
and after `PostThreadMessage`, they are `low`. `OnMessage` of other components, such as sockets, does not count. That timers,
keys and painting pass this handler too is not listed at each place.

## Reading the answer
```
uMain.TfrmMain.btnStatsClick  uMain.pas:29
  timer   frmFolders.Timer1 after 1000 ms -> uFolders.TfrmFolders.Timer1Timer  uFolders.pas:26  [line 38]  if frmFolders <> nil
    message posted WM_USER+6 -> uFolders.TfrmFolders.WMUser6  uFolders.pas:32  [line 29]
      call    uWork.RunDueItems  uWork.pas:20  [line 34]
      message posted wm_User+6 -> uMain.TfrmMain.WMUser6  uMain.pas:49  [line 37]  if frmMain <> nil
        call    uWork.RunDueItems  uWork.pas:20  [line 51]  << repeated (first in uFolders.TfrmFolders.WMUser6)
```
* First what runs inside the routine, then other threads, then posted messages, then timers.
* `[line N]` is the place in the routine above; `x3` = three such places.
* `if`, `while`, `case` give the nearest condition around the place, not all of them.
* `medium` and `low` are the confidence; nothing means high. `medium` often names a condition: `Show` runs `OnShow` only
  `when it was hidden`.
* `candidates, not sure:` begins the `low` links of a routine: guesses, listed apart and not followed.
  `--min-confidence medium` leaves them out and says how many; `high` leaves out `medium` as well. A target that is only
  known at run time (`?`) is always listed.
* `<< repeated` = the same routine is shown in full elsewhere: this is the work that runs twice.
* `?` = the target is only known at run time, or there is none; the text in brackets says why.
* `..` = there is more below; raise `--depth` or start there. One answer shows at most 400 links.

## What starts a routine: --to alone (2.20)
```
drag-lint flow --to LastStep --db PATH

uMain.TfrmMain.LastStep  uMain.pas:84  is started by
  call    <- uMain.TfrmMain.tmrOffTimer  uMain.pas:69  [line 71]
    timer   TfrmMain.tmrOff.OnTimer after 1000 ms  uMain.dfm:29  (off in the form file)
    timer   tmrOff after 1000 ms <- uMain.TfrmMain.WMTick  uMain.pas:74  [line 76]
      message posted WM_TICK <- uMain.TfrmMain.tmrAutoTimer  uMain.pas:64  [line 66]
        timer   TfrmMain.tmrAuto.OnTimer after 500 ms  uMain.dfm:25  (on in the form file)
```
The same links read backward: each line names the routine that starts the one above it, and `[line N]` is the place in that routine. So
the chain ends at the click, the timer or the message that begins it. A line without `<-` is such a beginning: an event of a component with the line
in its form file, `assigned in code`, or a message, `sent by Windows` or `no sender found in the project`.

Low links stand under `candidates, not sure:` and are not followed. `--depth` is 6 unless given. The command reads every routine of the
project, so it takes longer than `--from`. Exit code 1: `nothing in the project starts it`. `not complete` counts the routines that could not be read:
their body was not found, or the file changed since the last index run.

## The way to one routine (--from and --to)
Prints only the shortest way. Links of low confidence are used only when there is no other way. Exit code 1 = no way; the
places where the trail was lost are then listed.

## JSON
`--json` gives the schema `flow/1`: `from`, nested `links` with `kind`, `confidence` (`high`, `medium`, `low`, `unknown`),
`runs` (`inside`, `thread`, `posted`, `delayed`), `line`, `target`, `via`, `delay_ms`, `condition`, `note`, `candidate`, `sites`, `repeated`,
`not_followed`, `left_out`, and `library_calls` and `messages_without_handler`. With `--from` and `--to`: `found`, `path`, and `unknown` when there is no way.
With `--to` alone: `to` in the place of `from`, each link has `source` in the place of `target`, `starts` lists the events and messages that begin there
(`kind`, `name`, `file`, `line`, `delay_ms`, `note`), and `routines_not_read` counts what could not be read. A component as the start adds `start`.
The MCP tool `flow` returns the same.

## Where threads can wait for each other (--deadlocks)
```
drag-lint flow --deadlocks [--json] --db PATH
```
Looks at the whole project, so it takes no `--from`. It reports, it never changes anything; the exit code is 0 when it answered.

| Kind | Side 1 | Side 2 |
|---|---|---|
| `main-thread-lock` | the main thread waits for a lock | a worker holds it and calls `Synchronize`, or `SendMessage` to a form |
| `main-thread-wait` | the main thread waits with `WaitForSingleObject(T.Handle, INFINITE)` | that thread calls `Synchronize` or `SendMessage` |
| `worker-wait` | the main thread waits for a lock | a worker holds it and waits for a second thread, which needs the main thread |
| `lock-order` | holds lock A, waits for lock B | holds lock B, waits for lock A |
| `callback-under-lock` | an event or callback runs while a lock is held | its handlers, as far as they are known |

The first three are the findings of the rules `main-thread-deadlock` and `waitfor-synchronize-deadlock`: same code, same number; on a platform library or a `--shallow` index the rules are silent and the report calls these possible.

* `PROVED`: both sides are shown, each with the calls from the start of its thread, and both name the same lock. They can
  meet; whether they do is a matter of time.
* `POSSIBLE`: the line `missing` says what is not proved: that two threads run the two places, that both mean the locks of
  one object, or what the callback does.
* `CHECKED`: a callback under a lock whose handlers are known, take no lock in the opposite order and call no `Synchronize`.
  Only calls the index is sure of count.

```
PROVED 1  main-thread-lock: the main thread waits for GPlain, its holder needs the main thread
  main    TfrmMain.btnPlainClick (btnPlain.OnClick)
            waits for GPlain  (uMain.pas:62)
  worker  TPlainWork.Execute > TPlainWork.Tell
            holds GPlain  (uWork.pas:81)
            waits for the main thread (Synchronize)  (uWork.pas:76)
  same     the same variable, reached the same way
```
Not reported: `Queue` and `PostMessage`, a lock given back before, `TryEnter`, a wait with a time limit, a loop with
`CheckSynchronize`, `TThread.WaitFor` on the main thread (it serves `Synchronize`), two orders under one common third lock,
and a lock that is taken only under a condition. A local lock, a `threadvar`, a parameter and an array element name no lock here.

In the index of a platform library, or one made with `--shallow`, the calls are stored but not where a variable is used. The report
then reads the locks from the source, says `not complete` with the number of such files, and calls nothing there proved: a call
without brackets inside an expression and an assigned handler are not in such an index. The index of a project that uses the library
gives the full answer.

JSON, schema `deadlocks/1`: the counts `proved`, `possible`, `checked`, then `worker_starts`, `main_starts`, `files`, `light_files`
(files of which the index does not know the uses of variables; 0 = complete) and `deadlocks` with
`certainty`, `kind`, `about`, `reason`, `sides` (`thread`, `path`, `holds`, `held_at`, `waits_for` or `runs`, `at`) and `notes`. The
MCP tool `flow` does not have this report.

## What it does not follow
Messages sent by Windows or by a library, what a user does while a modal form is open, painting that is caused by something else than the
four calls (a new `Caption`, `InvalidateRect`, a window moved away), `OnDrawCell`, `OnDrawItem` and the like, the action linked to a
button that is clicked in code, and a form created through a class variable. Of `OnResize`: controls that change size only
because their parent did. Of the `Post` a dataset does by itself: a row edited in one turn of a loop and left in the next, or
edited in another routine (the `low` candidate only). A `WndProc` that handles a message
is only looked at in the class of the window.

## The same links in the path tools
`drag-lint call-path --from A --to B --run-time` counts them as steps, and so do the MCP tools `shortest_path` and
`get_neighbors` with `run_time: true` (`get_neighbors`: only what the symbol starts). Without the option their answers are
the ones they always gave.

## What it needs
An index IS required. The project's DB lives at `<project folder>\_D-RAG\<project file>.sqlite`; run
`drag-lint resolve-dbs --project <X.dproj>` if unsure. After an edit, index again: the places come from the index.
