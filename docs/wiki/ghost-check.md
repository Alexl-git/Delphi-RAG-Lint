# ghost-check

Compiles a project with one or more units' content temporarily replaced by
their unsaved editor buffers, then restores the original files unchanged.
Reach for it to get compiler diagnostics against unsaved edits without
saving them to disk.

## Running it from the CLI
```
drag-lint ghost-check <dproj> ( --unit <real.pas> --buffer <buf> | --overlays <manifest> ) [--platform win32|win64] [--in-place] [--format json|text]
```
`<dproj>` is the project to compile. Give either a single
`--unit <real.pas> --buffer <buf>` pair, or an `--overlays <manifest>` file
listing multiple real-path/buffer-path pairs. `--platform` selects `win32`
or `win64`. `--format` selects `json` or `text`.

## Reaching it in the IDE
In the IDE choose drag-lint > Compile Buffer (unsaved). The plugin's editor code
(RunGhostCheckAsync, DragLint.Plugin.Editor.pas) shells out to this verb to
compile the active project against unsaved buffer content; the same call also
feeds "Compile & Diagnose".

## What it needs
Not needed, per the feature map's Index column.

## Example
Illustrative only:
```
drag-lint ghost-check C:\Projects\MyApp\MyApp.dproj --unit C:\Projects\MyApp\frmOrders.pas --buffer C:\Projects\MyApp\_D-RAG\frmOrders.buf --platform win32 --format json
```
This would compile `MyApp.dproj` with `frmOrders.pas`'s content replaced by
the buffer file, report diagnostics as JSON, then restore `frmOrders.pas`
unchanged.

## Unsaved form changes (opt-in)
By default the IDE command overlays unsaved `.pas` buffers only. Set the
environment variable `DRAGLINT_GHOST_DFM=1` before starting the IDE and the
plugin also overlays every open form whose designer reports unsaved changes
(the form editor's own Modified flag): the in-memory form, streamed to text
`.dfm`, plus its owning `.pas` (only `.pas` entries are recompiled). An open
form that is not modified adds nothing. If a form cannot be read, that form
is skipped and the `.pas`-only overlay is used. The plugin debug log shows one
line per run: 
`GhostDfm: <n> overlay(s), <m> form(s) modified, <k> form read failure(s)`.

Why it is off by default: designer edits that break a compile -- deleting or
renaming a component that code still uses -- also change the field list in the
owning `.pas` buffer, and that buffer is already overlaid. The `.dfm` overlay is
for checking the form stream itself; it stays opt-in until it has been checked
in a live IDE.