# Recover Buffer-Compile Files

Restores any file left holding unsaved-buffer content after a
`ghost-check --in-place` run was interrupted (for example by a crash).
Compile Buffer (unsaved) of the IDE never uses `--in-place` and writes no source file.
Reach for it, or let the IDE run it automatically, so no unit is left
holding overlaid content instead of its saved original.

## Running it from the CLI
The feature map lists this action's CliVerb as "(none - in-process)", but
this IDE action actually runs the `ghost-recover` verb. It prints no
usage banner: running it bare exits 0 and prints
`ghost-recover: nothing pending.` when there is nothing to recover. The
plugin invokes it as:
```
drag-lint ghost-recover "<project>"
```

## Reaching it in the IDE
Open the About window (drag-lint > About) and click the Recover Buffer-Compile Files button.

## What it needs
The feature map marks this row's Index column "n/a". It needs the project
path so it can look for pending recovery state for that project.

## Example
Illustrative only:
```
drag-lint ghost-recover "C:\Projects\MyApp\MyApp.dproj"
```
This would check for any file left overlaid by an interrupted
`ghost-check --in-place` and restore it to its saved original. What it cannot restore it
leaves alone and names; see `ghost-recover`.
