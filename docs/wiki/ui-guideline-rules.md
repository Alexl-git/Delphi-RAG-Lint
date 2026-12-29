# Rules from the UI guidelines

Since 2.11. Nineteen rules of the category `visual` compare forms and message boxes with published advice for Windows programs. They run in `lint-all` only, because they
need ancestor forms, frames and the code of the project: a property that code sets counts as set.

## Dialogs

Source: [Dialog boxes](https://learn.microsoft.com/en-us/windows/win32/uxguide/win-dialog-box) and [Keyboard](https://learn.microsoft.com/en-us/windows/win32/uxguide/inter-keyboard).

| Rule | Default | Reports |
|---|---|---|
| `dfm-dialog-no-escape` | ON | Esc does nothing in a dialog: no button has `Cancel = True`, or that button is hidden or disabled, and no code looks at the key |
| `dfm-dialog-no-default` | ON | Enter in a field does nothing in a dialog with an OK button: no button has `Default = True` |
| `dfm-default-twice` | OFF | two buttons have `Default = True`; Enter presses only one |
| `dfm-destructive-default` | OFF | a button that deletes, discards or overwrites has `Default = True` |
| `dfm-button-order` | OFF | the buttons are not in the order OK, Cancel, Apply, Help (Yes, No, Cancel) |
| `dfm-button-heights` | OFF | buttons beside each other have different heights |

A form counts as a dialog when a button has a `ModalResult`, code calls `ShowModal` for it, or its unit sets `ModalResult`; `Kind = bkOK` of a `TBitBtn` sets one too. The main form does not. `ModalResult = mrCancel` alone does not
react to Esc; `Cancel = True` does. A `TBitBtn` gets it from `Kind = bkCancel` or `bkNo`, not from `bkClose`. Silent when a form has a class of buttons that is not known, or makes buttons in code.

## Labels, hints and keys

Sources: [User interface text](https://learn.microsoft.com/en-us/windows/win32/uxguide/text-ui), [Tooltips](https://learn.microsoft.com/en-us/windows/win32/uxguide/ctrl-tooltips-and-infotips),
[Keyboard](https://learn.microsoft.com/en-us/windows/win32/uxguide/inter-keyboard), [WCAG 2.2](https://www.w3.org/TR/WCAG22/).

| Rule | Default | Reports |
|---|---|---|
| `dfm-icon-button-no-hint` | ON | a button shows a picture, no caption, and has no hint of its own or of its action |
| `dfm-input-no-label` | OFF | an input has no label beside or above it, no `TextHint`, and is not the only input of a group or form with a title |
| `dfm-access-key-missing` | ON | at least three of four controls of a form have an Alt key, a few have none; one finding per form with letters that are free; OK, Cancel, Close and Help (F1) need none |
| `dfm-tabstop-off` | OFF | controls that only the mouse reaches: `TabStop = False`, no Alt key, no shortcut |
| `dfm-shortcut-ctrl-alt` | OFF | a shortcut Ctrl+Alt and a letter or digit, which is AltGr |

`label-accelerator-without-focuscontrol` stays the rule for a label that has an Alt key and names no control.

## Menus, choices and sizes

Sources: [Menus](https://learn.microsoft.com/en-us/windows/win32/uxguide/cmd-menus), [Radio buttons](https://learn.microsoft.com/en-us/windows/win32/uxguide/ctrl-radio-buttons),
[Layout](https://learn.microsoft.com/en-us/windows/win32/uxguide/vis-layout), [Fonts](https://learn.microsoft.com/en-us/windows/win32/uxguide/vis-fonts).

| Rule | Default | Reports |
|---|---|---|
| `dfm-submenu-ellipsis` | OFF | a menu item that opens a submenu ends in dots |
| `dfm-radio-none-selected` | OFF | a radio group opens with nothing chosen, and no code chooses |
| `dfm-target-too-small` | OFF | a button is smaller than 16 x 16 pixels at 96 dpi; a narrow and long one is left out |
| `dfm-font-too-small` | OFF | a text is smaller than 8 points; one finding per form. Silent when [`font-too-small-to-read`](font-sizes) is on, which measures the letters |

## Message boxes

Sources: [Dialog boxes](https://learn.microsoft.com/en-us/windows/win32/uxguide/win-dialog-box), [Confirmations](https://learn.microsoft.com/en-us/windows/win32/uxguide/mess-confirm).

| Rule | Default | Reports |
|---|---|---|
| `msg-question-buttons` | OFF | a statement with Yes and No, or a box with Yes and Cancel but no No |
| `msg-ok-cancel-question` | ON | a question with OK and Cancel |
| `msg-destructive-default` | ON | a question before something is deleted or overwritten, and Enter answers Yes because the call names no default button |

They read `MessageDlg`, `MessageDlgPos`, `TaskMessageDlg` and `MessageBox`. The text may be put together from literals, constants, resource strings and `Format`. When its end or the set of
buttons is not known, they say nothing. A call is reported by one of the three only.

## VCL styles and DevExpress

`devexpress-with-vcl-style` (OFF) reports a program that sets a VCL style and shows DevExpress controls. The vendor says that styles and its skins are
[not compatible](https://docs.devexpress.com/VCL/405027).

## Measured on real programs

24 sets of source code: applications, component libraries with their demos, the sources of RAD Studio. A copy of a form counts once. Read = findings judged one by one, in the form or unit where the message alone was not enough; right = true and worth a change.
A rule is on by default only when at least 20 were read and 80 % of them were right.

| Rule | Different findings | Sources with a finding | Read | Right |
|---|---|---|---|---|
| `dfm-dialog-no-escape` | 123 | 12 | 30 | 27 |
| `dfm-dialog-no-default` | 31 | 11 | 29 | 26 |
| `dfm-default-twice` | 8 | 3 | 8 | 8 |
| `dfm-destructive-default` | 0 | 0 | 0 | 0 |
| `dfm-button-order` | 24 | 6 | 24 | 2 |
| `dfm-button-heights` | 2 | 1 | 2 | 2 |
| `dfm-icon-button-no-hint` | 202 | 17 | 26 | 25 |
| `dfm-input-no-label` | 299 | 19 | 20 | 5 |
| `dfm-access-key-missing` | 35 | 9 | 35 | 33 |
| `dfm-tabstop-off` | 19 | 8 | 19 | 11 |
| `dfm-shortcut-ctrl-alt` | 13 | 8 | 13 | 13 |
| `dfm-submenu-ellipsis` | 2 | 1 | 2 | 2 |
| `dfm-radio-none-selected` | 15 | 9 | 4 | 3 |
| `dfm-target-too-small` | 5 | 2 | 5 | 5 |
| `dfm-font-too-small` | 16 | 9 | 16 | 14 |
| `msg-question-buttons` | 12 | 4 | 12 | 12 |
| `msg-ok-cancel-question` | 44 | 10 | 44 | 42 |
| `msg-destructive-default` | 56 | 11 | 56 | 53 |
| `devexpress-with-vcl-style` | 4 | 4 | 3 | 3 |

Every rule can be switched on for one run with `--enable <id>`. An example of each: `drag-lint explain <id>`. All visual rules: [Form rules](visual-rules).