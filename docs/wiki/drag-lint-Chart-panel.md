# drag-lint Chart panel

Since 1.60, a chart you ask for from drag-lint > Reports opens inside RAD Studio, in a dockable window called
**drag-lint Chart**, instead of in the browser. The window hosts `drag-lint-view.exe`, a small 64-bit program
that shows the chart with Microsoft Edge WebView2. It runs as a separate process and docks into the IDE window.
The chart page is the same `index.html` that `drag-lint ask` writes, so everything the page can do in the
browser it can also do here.

## Reaching it in the IDE
drag-lint > Reports, then pick any question. When the answer is ready, the drag-lint Chart window opens (or comes
to the front) with the chart as a new tab. You can dock it like any other IDE tool window, beside Structure or
under the editor. The window appears when the first chart arrives.

## What you can do in it
* **Click a row** (a routine, a field, a unit): the editor opens that file at that line. The click uses the same
  path as the draglint:// links, the plugin's own open-source pipe, so there is nothing to register.
* **Recentre** on a node: the same question is asked again with that symbol as the target. The new chart replaces
  the one in the current tab, and **back** returns to the chart before.
* **Back / forward**: the page's own buttons walk the history of the window.
* **Tabs**: every chart you ask from the menu is a new tab in the strip at the top of the page. Click a tab to
  switch to it, or click its x to close it. All tabs live in ONE viewer process; up to 20 are kept, and the oldest
  inactive tab goes first.
* **Resize**: the chart follows the window size. The first time the window opens in the middle of the monitor of RAD Studio and
  takes about half of it; afterwards a window that is not docked opens where you left it, with the size you gave it (2.10).
* **Dock, undock or move the window** (1.61): the IDE gives the window a new handle, so the viewer is closed with
  the old one and started again on the active tab; the tab strip comes back as it was. Expect a second's blank
  panel while it restarts. Back / forward history starts fresh after a move.

## What it needs
* `drag-lint-view.exe` and `WebView2Loader.dll` beside the plugin BPL or beside `drag-lint.exe` (the installer
  and `build\stage-engine.ps1` put both beside the engine).
* The Microsoft Edge WebView2 Runtime (it ships with current Windows 10 / 11).
* A fresh project index, and Graphviz for the pictures, as for every chart (see
  [Charts and the IDE](Charts-and-the-IDE)).

## How long a chart takes
Most of the wait for a chart used to be Graphviz starting up, not drawing: each `dot.exe` built a map of every
installed font from scratch (1.6 to 2.2 s at rest, over 12 s on a busy machine). Since 1.62 drag-lint points
Graphviz at a font cache that outlives one `dot.exe`, in `%LOCALAPPDATA%\drag-lint\fontconfig` (the first chart
builds it, about 2 s): a Reports question then takes about 0.3 to 1 s instead of 3.3 to 3.6 s, and `site` about a
third of the time. The pictures are the same bytes (SVG); PNG edges are smoothed slightly differently. It is used
only when your Graphviz ships fontconfig (Graphviz 16 for Windows does) and you have not set
`PANGOCAIRO_BACKEND` or `FONTCONFIG_FILE` yourself; set `PANGOCAIRO_BACKEND=win32` to turn it off.

## When the chart does not appear
(2.7) When the viewer runs but shows no page for 20 seconds, the panel says so and offers **Try again** (starts the
viewer anew) and **Open in browser**. A chart that still comes takes the message away. The DL Console does the same.

Up to 2.6 a chart in a panel that is not visible, for example behind another tab, could take up to a minute on a
fully loaded computer, or never come: the browser runs the page of a hidden window at the lowest priority. The viewer now
switches that off.

To see what the viewer does, set `DRAGLINT_VIEW_TRACE` to a file name before the start; each viewer writes its steps
with the time to that name plus its process id.

## When it falls back to the browser
* No `drag-lint-view.exe` found: the Reports menu asks with `--open`, and the chart opens in your browser as it
  did before 1.60.
* The WebView2 Runtime or the loader DLL is missing (the viewer exits with code 3): the window says what to
  install, and the chart opens in the browser.
* The WebView2 Runtime is installed but does not start (the viewer exits with code 4): the window shows the viewer's
  reason (`WebView2 <version> is installed but did not start: 0x<code> <Windows text>`), and the chart opens in the
  browser. Ask the question again; if it fails again, close other programs that show drag-lint charts and retry. Since 2.7
  every running viewer has a WebView2 folder of its own, so new viewers do not get in each other's way; a viewer of 2.6.0
  or earlier that starts beside a new one can still refuse.
* The viewer does not dock within 15 seconds, or refuses its command line: the window says so, and the chart
  opens in the browser.

## Closing the IDE
The viewer ends with the window. It is also started inside the plugin's kill-on-close job and watches the IDE
process, so a crashed or killed IDE leaves no `drag-lint-view.exe` behind.

## Several viewers at once
(2.7) Two IDEs, or the IDE and the DL Console, can show charts at the same time. Each running viewer has its own
WebView2 folder: the first uses `%LOCALAPPDATA%\drag-lint\view-host.WebView2`, which stays, the next ones
`view-host.WebView2-2`, `-3` and so on. These are removed when their viewer closes; what a crash left is removed the
next time a viewer starts. Up to 2.6 all viewers shared one folder, and a second one could end with code 3 although the
runtime was installed. Viewers that start in the same moment on a computer that has no such folder yet also get one each.
Set `DRAGLINT_VIEW_USER_DATA` to use another folder.

## Who can drive the viewer
(1.61) The viewer obeys navigate / back / forward / post / close only from the window it docked into, or from window of the IDE process that started it. A message from any other program is refused.

## Running it from the CLI
There is no CLI verb for the panel. `drag-lint ask <question> --target <T> --project <P.dproj> --open` opens the
same chart in the browser. The viewer itself is
`drag-lint-view.exe --parent-hwnd <HWND> --parent-pid <PID> --bundle <dir>`; it is started by the plugin and is
not meant to be run by hand.

## Without the IDE
The Charts tab of the stand-alone [DL Console](dl-console) is the same panel in a window of its own, for an IDE that cannot load the
plugin and for other editors.

## Related
* [Charts and the IDE](Charts-and-the-IDE): asking chart questions and reading the answers.
* [drag-lint Graph (dockable)](drag-lint-Graph-dockable): the older Skia graph viewer, unchanged.

## Help on the command line

`drag-lint-view.exe`: `--help` (`-h`, `/?`) prints the switches and `--version` the version; both exit 0 and open no window. An unknown switch, or a switch without its value, prints the reason and the help and exits 2. Without a console or redirected output the text is a message box. When the viewer is embedded (`--parent-hwnd`), a usage error shows nothing; the exit code says it.
