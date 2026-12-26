# Open Plugin Log

Opens the drag-lint plugin's own log file. Reach for it when diagnosing
the plugin's own behavior -- what it did, what it shelled out to, and any
errors it hit.

## Running it from the CLI
No CLI equivalent. The feature map lists this action's CliVerb as
"(none - in-process)" and its Mechanism as "in-process".

## Reaching it in the IDE
Open the About window (drag-lint > About) and click the Open Plugin Log button.

## What it needs
Not documented as needing an index -- the feature map marks this row's
Index column "n/a". It needs the plugin to have written a log file to
open.

## Example
Illustrative only: clicking Open Plugin Log in the About window opens the
plugin's log file in an editor or viewer, showing recent plugin activity.

## "Access violation in vcl370.bpl" when the first unit opens (2.9)

RAD Studio 13 with a VCL style (dark or light theme) can destroy the window of the
editor's status bar while it paints it. The first sign is an access violation in
`vcl370.bpl` (offset `E44ED` or `1C174`), the second one *Invalid pointer operation* or a
crash when the IDE closes. It happens without drag-lint too. The plugin keeps the
window alive until the paint is over and writes one line to the log each time:

```
[editorbar] recreate asked for during a paint, done after it (#1)
```

To see the IDE without this help, clear *Protect the editor's status bar while it paints* on
the *Editor* page of the plugin's options (Tools > Options, Third Party, drag-lint) and restart the IDE, or start it with the environment
variable `DRAGLINT_STATUSBAR_GUARD` set to `0`.
