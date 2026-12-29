# Faults the user of a form meets

Since 2.11. Fifteen rules for places where a form or its code does something else than the user expects: a Cancel button that answers OK, a button that
does nothing, a window that opens beside the screen. They look for faults, not for taste. None of them opens a form or runs the program, and none has an autofix.

```text
drag-lint lint-all --db App.sqlite --rule dfm-button-wrong-result,command-does-nothing
```

A wrong and a right example of each rule: `drag-lint explain <id>`.

| Rule | Severity | Default | Reports in 25 sets of source | Read | Right |
|---|---|---|---|---|---|
| `command-does-nothing` | warning | ON | 620 | 65 | 52 |
| `dfm-default-caption` | hint | ON | 318 | 62 | 62 |
| `message-box-in-loop` | hint | ON | 97 | 36 | 29 |
| `dfm-resize-leaves-empty` | hint | ON | 65 | 40 | 38 |
| `dfm-control-never-on` | hint | ON | 51 | 51 | 45 |
| `date-order-fixed-on-screen` | hint | ON | 25 | 25 | 23 |
| `input-text-not-checked` | hint | OFF | 136, with one finding for a routine (2.12) fewer | 44, a second reader 20, again 18 in 2.12 | 38, second reader 14, 11 in 2.12 |
| `dfm-form-not-scaled` | hint | OFF | 136 | 24 | 14 |
| `ampersand-in-caption` | hint | OFF | 31 | 28 | 17 |
| `dfm-command-text-twice` | hint | OFF | 22, of these 21 in one code base | 1 | 1 |
| `item-index-not-checked` | warning | OFF | 14 | 14 | 11 |
| `dfm-form-off-screen` | warning | OFF | 1 | 1 | 1 |
| `modal-form-not-freed` | hint | OFF | 1 | 1 | 1 |
| `modal-result-ignored` | warning | OFF | 1 | 1 | 1 |
| `dfm-button-wrong-result` | warning | OFF | 0 | - | - |

A rule is on when at least 20 of its reports were read, in three code bases or more, and 80 of 100 were right. A rule that is off is no bad rule: most of these found
too few places to be judged. Switch it on with `--enable <id>`.

`Read` and `right` come from open source code, demo programs and own programs. Right means: the report is true, and the place is worth a change.

## An old project, Delphi 5 for example

Every rule works without an index of the platform library and with a project that has only a `.dpr`. Form files may be text or binary. The advice in the
messages needs one look in an old version:

* `TryStrToInt` and its sisters came with Delphi 6. Before that, `Val` or `StrToIntDef` does the work.
* `Anchors` came with Delphi 4. In Delphi 3 `dfm-resize-leaves-empty` asks for `Align`.
* Delphi 5 has no themes. No rule on this page needs them.

## The rules for form files

### dfm-button-wrong-result

The text of a button and its `ModalResult` or `Kind` contradict each other: "Cancel" with `mrOk`, "OK" with `mrCancel`. English and German button texts are
known. Silent for the only button that closes a form: nobody asks for its answer, and OK with `mrCancel` lets Esc close an About box. Silent also when code sets the
text or the result, or when the handler of the button sets `ModalResult`.

### command-does-nothing

A button, a tool button or a menu item has no click event, no `Action`, no `ModalResult`, no submenu, and no line of code names it. The rule works for `lint`
too. Silent for a form where no command works at all (a drawing of a form), for a hidden command and for a grey menu item, which is a heading. Silent also for a menu item that
checks itself (`AutoCheck`; `RadioItem` alone changes nothing on a click), and for a bar item that no bar shows.
[`unconnected-control`](v152-unconn-rules) says the same of input controls; up to 2.10 it also reported the commands, and a review
mark written then, `dl:ok unconnected-control`, still covers a button or a menu item.

### dfm-control-never-on

`Visible = False` or `Enabled = False` stands in the form file, and no code names the control. Silent when code walks through all controls of the form, when
another form inherits from this one, and for a control that an heir hides: that is how an heir leaves a command out. A hidden menu item with a shortcut
still works, and a grey memo with a text is there to be read: both stay silent.

### dfm-default-caption

The user reads `Button1`, `Label1` or the window title `Form1`. Silent when code sets the text. The name of the component is not the matter here; that is
`dfm-default-component-name`.

### dfm-command-text-twice

Two menu items of one level, or two buttons in one row, show the same text and start different things.

### dfm-resize-leaves-empty

The user can make the window larger, but its largest control (a grid, a list, a memo) keeps its size, and no other control grows. Silent when code changes sizes or anchors.

### dfm-form-off-screen

The form was saved on a second monitor: `Left` or `Top` lies outside one screen, and `Position` is `poDesigned`. The VCL does not move such a form back. Silent when code or a
component restores the position.
When `dfm-dialog-position` reports the same form (a dialog opened with `ShowModal`), only that finding stays: one `Position` repairs both.

### dfm-form-not-scaled

One form has `Scaled = False`, and at least four times as many forms of the program do not. Forms saved with different `PixelsPerInch` are not
reported: the VCL scales each of them for itself.

## The rules for code

### input-text-not-checked

`StrToInt(Edit1.Text)`, also for floating-point numbers, dates and currency, with no `try..except` around it and no test of the text before it. Silent
for an edit that takes digits only, for a key filter, and for a control the user cannot type into.

Off by default. Two readers did not agree how many places are worth a change: the VCL shows the user a message by itself, and often nothing is half done then.
Switch it on for a program where a click saves data or starts work before it reads its numbers.

The older, wider rule [`unchecked-conversion`](v151-rtlstr-rules) (off by default) leaves these places to this rule when both are on, and reports them itself when this one is
off. A review mark that names `unchecked-conversion` is valid for both.

### item-index-not-checked

`List.Items[List.ItemIndex]` without a look at `ItemIndex`. When nothing is selected it is -1.

### ampersand-in-caption

A file name goes into a `Caption`. "R&D.txt" shows as "RD.txt" with a line under the D. Silent when `ShowAccelChar` is off or the text doubles the character.

### date-order-fixed-on-screen

A date with day and month in a fixed order goes to the screen: by `FormatDateTime`, or by a `DisplayFormat` in the form file. One report for a form file. A format that starts with
the year is clear in every country. Numbers belong to `locale-sensitive-conversion`.

### message-box-in-loop

A message box stands in a loop, and nothing the user answers can end the loop.

### modal-form-not-freed

`TMyForm.Create(Application)` or `Create(Self)` followed by `ShowModal`, and no `Free`, `Release` or `caFree`: each call leaves one hidden form behind. A form without an owner
belongs to `object-leak`.

### modal-result-ignored

The form has OK and Cancel, but the code after `ShowModal` reads its controls and never looks at the answer.
