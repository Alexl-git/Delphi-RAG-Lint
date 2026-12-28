# Captions, shortcuts, dialogs and messages

Since 2.11. Eleven rules of the category `visual` with the severity hint, without an autofix. `dfm-dialog-position` is **ON**, the others are **OFF**. Nine read the forms together with the code of the
project: ancestor forms, frames and settings made in code count. Two read the calls that show a message. No form is opened. Switch the others on with `--enable <id>` or in the configuration:

```text
drag-lint lint-all --db App.sqlite --library-db library-Win32-D13.sqlite --enable dfm-command-no-ellipsis,msg-icon
```

A wrong and a right example of each rule: `drag-lint explain <id>`. All eleven run in `lint-all` only.

| Rule | Reports | Source |
|---|---|---|
| `dfm-dialog-position` | a dialog opens where it stood in the designer, or where Windows puts it | [Dialog boxes](https://learn.microsoft.com/en-us/windows/win32/uxguide/win-dialog-box): "Initially center dialogs on top of the owner window" |
| `dfm-window-too-big` | a window of fixed size is larger than a screen of 1366 x 768 without its taskbar | [Layout](https://learn.microsoft.com/en-us/windows/win32/uxguide/vis-layout): windows of fixed size must fit in the work area |
| `dfm-tabs-single` | a page control has one tab, and no code uses it | [Tabs](https://learn.microsoft.com/en-us/windows/win32/uxguide/ctrl-tabs): one tab is no choice |
| `dfm-command-no-ellipsis` | the first thing a command does is to ask for a file, a colour or a printer, and its caption has no `...` | [Menus](https://learn.microsoft.com/en-us/windows/win32/uxguide/cmd-menus): an ellipsis says that more information is needed |
| `dfm-ellipsis-dots` | a caption ends in two or four dots | the same page |
| `dfm-shortcut-alt-letter` | a shortcut Alt+letter hides the menu or control with that underlined letter | [Keyboard](https://learn.microsoft.com/en-us/windows/win32/uxguide/inter-keyboard): no shortcuts of Alt and a letter |
| `dfm-shortcut-known-key` | Ctrl+C, Ctrl+S, Ctrl+P and the like do something else | the same page: do not give known shortcuts another meaning |
| `dfm-hint-too-long` | a hint has more than 25 words | [Tooltips](https://learn.microsoft.com/en-us/windows/win32/uxguide/ctrl-tooltips-and-infotips) |
| `dfm-radio-count` | one radio button alone, or more than seven in a group | [Radio buttons](https://learn.microsoft.com/en-us/windows/win32/uxguide/ctrl-radio-buttons): two to seven options |
| `msg-wording` | capital letters, several exclamation marks, "illegal", "fatal", "abort" | [Error messages](https://learn.microsoft.com/en-us/windows/win32/uxguide/mess-error) |
| `msg-icon` | the icon contradicts the text: a failure with the blue i, a success as an error, a statement with a question mark | [Icons](https://learn.microsoft.com/en-us/windows/win32/uxguide/vis-std-icons): the icon must match the text |

## Dialogs

`dfm-dialog-position` needs a call of `ShowModal` for the form. A button with a modal result is not enough, because a popup window can have one. Silent: `Position` or a place set in the form, in an ancestor, in the
code of the form or by the caller; a routine that gets the form before it is shown; a component that restores the last place; a form with descendants; a maximised form. When several programs in one index have a form class of the same name,
only a call in the folder of the form counts.

`dfm-window-too-big` counts at 96 dpi, whatever the screen of the developer was. The guideline names 800 x 600, a screen nobody sells any more, so the rule takes 1366 x 720. Silent: a border that can be moved,
scroll bars, code that sets the size.

## Shortcuts

A shortcut runs before the control with the focus sees the key. So `dfm-shortcut-alt-letter` reports only a shortcut that takes the key away from something else: Alt+X for Exit with the caption `E&xit` does no
harm. Two commands with the same key belong to `dfm-conflicting-shortcut`, Ctrl+Alt to `dfm-shortcut-ctrl-alt`.

## Hints

The VCL hides a hint after 2.5 seconds. A program that sets `Application.HintHidePause` has no finding. The part behind `|` is for the status bar and does not count. Hints that are switched off belong to
`dfm-hint-inactive`.

## Messages

`MessageDlg`, `MessageDlgPos`, `TaskMessageDlg`, `MessageBox` and `ShowMessage` are read, with constants, resource strings and `Format`. A text that is not known is not judged. A question mark on a question is
no finding, although the guideline advises against it: `mtConfirmation` shows it in every Delphi program.

## Guidelines that did not become a rule

A full stop at the end of a check box, menus with many entries or levels, a group in a group, tabs in tabs, and controls that stand close together: on real forms these were taste or intention. A dialog
with `fsStayOnTop` is no fault either: the VCL takes it back while another program is active.

## Measured on real forms

23 sets of real source, each finding counted once. "Right" is true and worth a change; a rule is on when 80 % or more of 20 or more read findings are right.

| Rule | Findings | Read | True | Worth a change | Default |
|---|---|---|---|---|---|
| `dfm-dialog-position` | 92 | 40 | 40 | 40 | on |
| `dfm-command-no-ellipsis` | 130 | 36 | 35 | few, it is about looks | off |
| `dfm-shortcut-known-key` | 40 | 40 | 40 | about 24 | off |
| `dfm-radio-count` | 28 | 28 | 28 | few, mostly demos | off |
| `msg-wording` | 25 | 25 | about 20 | partly taste | off |
| `msg-icon` | 19 | 19 | 19 | too few to say | off |
| `dfm-window-too-big` | 12 | 12 | 12 | too few to say | off |
| `dfm-tabs-single` | 9 | 9 | 9 | too few to say | off |
| `dfm-hint-too-long` | 6 | 6 | 6 | too few to say | off |
| `dfm-ellipsis-dots` | 5 | 5 | 5 | too few to say | off |
| `dfm-shortcut-alt-letter` | 4 | 4 | 4 | too few to say | off |

The 36 of `dfm-command-no-ellipsis` were read before the rule was narrowed to file, colour, font and print dialogs.