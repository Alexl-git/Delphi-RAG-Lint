# IDE theme and fonts

*Every drag-lint window inside RAD Studio*

drag-lint's windows follow the IDE: its light or dark theme (Tools > Options > User Interface > Theme), the
IDE user-interface font, and, for panes that show source code, the code editor font. This covers the refactoring
dialog (Safe Delete, Extract Interface, Split Data Module, Move Member, Change Signature and every other refactoring
that opens it), the hover and completion popups, the parameter hint, About, Structure, Find Usages, the report
windows, the Lint Options and Uses pages, the field-repository dialogs, the Write to Grid preview, and every
message, question and input box the plugin shows.

## What it does

- **Theme.** Each window is registered with the IDE theme engine (`IOTAIDEThemingServices.RegisterFormClass`) and
  themed when it is created (`ApplyTheme`). Colours the plugin sets itself are taken from the IDE's own
  StyleServices, never from Windows and never hard-coded. Warning and error colours are adjusted until they are
  readable on the themed background.
- **Live theme switch.** When you change the theme while a drag-lint window is open, the window is themed again
  (`INTAIDEThemingServicesNotifier.ChangedTheme`); you do not have to close it.
- **Fonts.** Windows use the IDE user-interface font name and size, read from the IDE profile you started
  (`<profile>\Theme` FontName / FontSize, so `bds -r <profile>` is honoured), at the window's own DPI. Panes that
  show code -- the refactoring preview, the parameter hint, completion rows, hover code, the Write to Grid DFM
  panes and the text reports -- use the code editor font (Tools > Options > Editor).
- **Dialogs.** Messages, questions and input boxes are VCL windows themed like the rest. The native Windows
  message and task dialogs never follow a dark IDE theme, so drag-lint no longer uses them.

## Not covered here

The separate programs drag-lint starts (drag-lint-view.exe, dl-console.exe, dl-field-repo.exe,
ConvRulesEditor.exe) run outside the IDE and have no IDE theme. They follow their own switches (lane EXETHEME25), and the plugin starts them with the IDE's current theme and fonts:
`--theme light|dark --ui-font "NAME,SIZE" --code-font "NAME,SIZE"`.

## For contributors

A source guard keeps it that way: DLTester area `v250idetheme25` fails when a plugin form class is never themed,
a `TForm.CreateNew` dialog is shown unthemed, a raw `ShowMessage` / `MessageDlg` / `InputQuery` / `InputBox` /
`MessageBox` / `TTaskDialog` is used, a font name or literal size is fixed in a .pas or .dfm, or a colour is
hard-coded. Units that cannot see ToolsAPI (they are linked into test programs) theme through
`DragLint.Plugin.ThemeHook` (`ThemeForm`, `ThemeColor`, `ThemeStatusColor`, `ThemeUiFont`, `ThemeCodeFont`,
`IdeShowMessage`, `IdeMessageDlg`, `IdeInputQuery`, `IdeChoiceDlg`); `DragLint.Plugin.Theme` installs the
real implementation inside the IDE. A justified exception carries `theme-ok:` and a reason on the line.
