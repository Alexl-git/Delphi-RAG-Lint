# ghost-recover

Scans a project's hidden `_D-RAG` folder for recovery journals left behind
when a `ghost-check --in-place` was interrupted by a crash, and restores each
affected file to its saved original content. Reach for it (or let the IDE run
it automatically) after a crash during such a run (the IDE itself never uses `--in-place`), so no unit is left
holding overlaid (unsaved-buffer) content.

## Running it from the CLI
Running the verb bare (no arguments) does not print a usage banner; it runs
immediately and prints `ghost-recover: nothing pending.` (exit 0) when there
is no recovery journal, or `ghost-recover: N file(s) restored.` after acting.
From 2.6 the exit code is 1 when a file could NOT be restored (another program holds
it, or its crash-time content could not be kept): the message names the file, its
recovery journal and the saved original stay, and the next run tries again. A
`SKIP` (the file was saved since the crash) is not a failure.

From 2.20 a saved original is deleted only after the unit holds its text again. What the verb
cannot carry out stays as it is, exit 1, with one `ghost-recover: KEPT <full path>` line that says why
and what to do:

- the unit is not there any more (renamed, moved or deleted);
- the journal cannot be read, was not written to the end, or names more than one unit;
- the saved original is missing, or there is one without a journal;
- the folder is a copy, or was moved: the journal names another folder, and nothing is written there.

Compare the saved text with the unit, copy it over the unit when you need it, then delete it and its
journal. An older `.crash-buffer` is never written over (the next one is `<unit>.2.crash-buffer`), and a new
`ghost-check --in-place` never writes over a saved original that is still there.
Passing `--help` (or `-h`, `-?`) prints the general `drag-lint` help banner
(there is no per-verb text for this verb) and exits 0. Any unrecognized flag
still ends in `error[unknown-flag]: unknown option <flag> for <verb>` (exit 3) -- no other
flags are documented.

The plugin invokes it as:
```
drag-lint ghost-recover "<path-to-.dproj-or-folder>"
```
The single positional argument is optional; if omitted it defaults to the
current directory.

## Reaching it in the IDE
No menu item calls this by name directly; the feature map's "Recover
Buffer-Compile Files" menu item is the user-facing action for it. The
plugin shows the `KEPT` and `FAILED` lines in the Messages view, each state once; they also stand in
`_D-RAG\ghost-recover.txt`, and the About button shows them again. The plugin's editor code (RunGhostRecoverForProject, DragLint.Plugin.Editor.pas) shells out to this verb, both on
demand and automatically after a project loads, to restore any file left
overlaid by an interrupted `ghost-check --in-place`.

## What it needs
Not needed, per the feature map's Index column.

## Example
Illustrative only:
```
drag-lint ghost-recover C:\Projects\MyApp\MyApp.dproj
```
This would scan `C:\Projects\MyApp\_D-RAG` for ghost-check recovery journals
and restore any affected file to its saved original content.
