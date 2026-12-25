# UI theme and fonts

Every stand-alone drag-lint window -- **dl-console.exe**, **drag-lint-config.exe**, **ConvRulesEditor.exe**,
**dl-field-repo.exe**, **dl-project-setup.exe** and the chart viewer **drag-lint-view.exe** and the graph viewer **drag_lint_graph.exe** (repo Delphi-RAG-Lint-Graph; it links this theme unit from the DL tree, env DL_COMMON overrides the path; its canvas has a dark and a light palette) -- follows light or dark
mode and uses the Windows UI font. The rules live in one shared unit, `src\common\DRagLint.UI.Theme.pas`; no window
has its own copy, and none sets a fixed font or surface colour.

## What you see

| Setting | Where it comes from |
|---|---|
| Light / dark | The Windows **app mode** (Settings > Personalization > Colors > *Choose your app mode*). Changing it while a window is open repaints that window. |
| Style | The two styles that ship with RAD Studio: *Windows11 Modern Light* and *Windows11 Modern Dark*. |
| UI font | The Windows message font (normally Segoe UI 9), in points, so a window on a high-DPI monitor scales it. Dialogs (`MessageDlg`, `ShowMessage`, `InputQuery`) use the same font. |
| Display scaling | Each window is laid out for the scaling of its monitor (100 %, 125 %, 150 %, 200 %) and again when you drag it to a monitor with another one. Buttons, columns and rows grow with the font. drag_lint_graph.exe has its own rules. |
| Code / log panes | One fixed-pitch font: Consolas 10. |
| Status colours | Green / orange / red / blue / grey text has one shade for light mode and a brighter one for dark mode, so it stays readable. |

## When the IDE starts the window

The IDE plugin starts these programs with switches so they match the IDE, not Windows:

```
--theme light|dark            force the mode (the window then ignores the Windows setting)
--ui-font "NAME,SIZE"         force the UI font, size in points 6..72, e.g. --ui-font "Segoe UI,10"
--code-font "NAME,SIZE"       force the code-pane font
```

`--switch=value` works too. A value that cannot be read (an unknown mode, a missing size) is ignored and the Windows
value applies. You can pass the switches yourself, e.g. `dl-console.exe --theme dark`.

ConvRulesEditor keeps its own **View > Theme** choice: *Light* and *Dark* stay as you picked them; *Follow IDE* follows
`--theme` when it is given, else the IDE's theme setting.

## Known limits

- DevExpress controls (the grid of dl-field-repo, DL_DEVEX build) ignore a VCL style, so the shared unit sets the DevExpress
  root look and feel to a skin that matches the mode (Office2019White / Office2019Black, native painting off): header, cells
  and background follow light / dark. dl-project-setup sizes every label, edit, memo and button from the text metrics of the
  UI font, so a large --ui-font grows the form instead of clipping text.

## For developers

- Call `TDLTheme.Init` once after `Application.Initialize` in the `.dpr`.
- Call `TDLTheme.ApplyToForm(Self)` in every form constructor (before the controls are built) and
  `TDLTheme.ApplyCodeFont(Memo.Font)` for every code / log pane; take status colours from `TDLTheme.Semantic(dscError)`
  and friends. Frames and panels keep `ParentFont = True`.
- A window built in code starts with `CreateScaledNew(pOwner, 0)`, never `CreateNew`. A layout with fixed places takes its
  numbers (pixels at 100 % with Segoe UI 9) through `PlaceAt` and `ScaleToFont` of `DragLint.Plugin.WindowFit`; a text pane calls
  `TDLTheme.ApplyCodeFont(Memo.Font, Memo.CurrentPPI)` once it has its parent. The program links `DRagLint.UI.Dpi.res`: the
  manifest that says it scales itself. The guard is DLTester area `v280idedpi28`.
- A program with its own strict command-line parser strips the switches first: `StripUiSwitches(args)` or
  `UiSwitchArity(arg)`.
- The guard `DLTester --include:v250exetheme25` fails when a form unit of these programs does not call `TDLTheme`, or a
  `.pas` / `.dfm` line sets a fixed `Font.Name` or a non-system colour. A reviewed exception carries `dl-theme:ok <why>`
  on its line.
