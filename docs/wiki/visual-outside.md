# Controls that reach outside their parent

Since 2.10. The rule `dfm-control-outside-parent` (category `visual`, hint, **ON**, no autofix) reads the form files; no form is opened. It runs with every `lint-all`. To run it alone:

```text
drag-lint lint-all --db App.sqlite --library-db library-Win32-D13.sqlite --rule dfm-control-outside-parent
```

A wrong and a right example: `drag-lint explain dfm-control-outside-parent`.

A second rule, `dfm-control-cut-at-open` (since 2.16, hint, **ON**), reports what is cut only at the size the window opens with: [below](#cut-when-the-window-opens).

Windows draws a control only inside its parent. What reaches past the edge of the form, panel, group box, tab sheet or control grid is never seen, and nobody gets an error.

## What a finding says

```text
SaveButton (TButton) reaches 11 px past the bottom edge of its parent TopPanel (TPanel), client area 320 x 30 px. That part is never seen, the parent does not become higher with the window.
NoteEdit (TEdit) lies wholly outside its parent TopPanel (TPanel), client area 320 x 30 px: Left = 8, Top = 80. The user never sees it, the parent does not become higher with the window.
```

A control that lies wholly outside has a sentence of its own, because it is often left over or parked there on purpose.

## The growth axis

A user can enlarge most windows. An `alClient` panel then becomes wider and higher, an `alTop` panel only wider, a panel in a dialog neither. A side is reported only when a larger window cannot
show the rest: the parent does not grow along that axis, or the control is tied to that side by `Anchors` and moves with it.

* The parent of a control in a `TDBCtrlGrid` is one of its panels (`PanelWidth` x `PanelHeight`), not the grid.
* Of a label, static text or check box only the drawn text and the box count; an empty end outside the parent is no loss.
  With `AutoSize` the stored size counts too: a text that is wider only with the font of this computer is not reported.
* Another graphic control (an icon, for example) is reported only when it lies wholly outside, because what it draws is not known.
* One pixel is not reported. The size of a tab sheet comes from the `DesignSize` that Delphi stores for it or for another page of the same page control. Without one it is
  calculated from the page control and the height of its tabs, as measured on drawn page controls. Since 2.12 also when the tabs need several rows (`MultiLine`): the rows are counted as
  Windows breaks them, for tabs, buttons and flat buttons on every side.
* A control of an ancestor form or a frame is reported there, and in the heir when the heir moves it.
* A frame that a form makes smaller than its content gives one finding, at the frame: its controls fit in the file of the frame and end outside it here.

## Stacks of controls with Align

Since 2.16. Windows gives each control with `alTop` its height and puts the next one below it, also when the panel ends before. The places in the form file do not show that,
so the sizes of the stack are added up, with the margins of `AlignWithMargins`:

```text
Panel76 (TRzPanel) lies wholly outside its parent Panel71 (TRzPanel), client area 559 x 200 px, and so does Panel77. The controls with Align = alTop in it need at least 292 px. That part is never seen, the parent does not become higher with the window.
```

* The same for `alBottom`, `alLeft` and `alRight`. When `alTop` and `alBottom` have room alone but not together, one finding says how far they lie over each other.
* One finding for a stack, at the first control without room.
* "At least" stands there when a size is not known: the frame of a panel of another library, or the height of a label that sizes itself. The unknown part counts as nothing, and the next control
  begins where the file puts it.
* A last panel that loses only empty room is not reported.

## Cut when the window opens

Since 2.16, rule `dfm-control-cut-at-open`, ON. The user reaches the rest only by making the window larger:

```text
dxDBEdit1 (TcxDBTextEdit) reaches 13 px past the right edge of its parent frmCADFNotes (TfrmCADFNotes), client area 776 x 72 px, when the window opens. The user sees that part only after making the window larger.
```

```text
drag-lint lint-all --db App.sqlite --library-db library-Win32-D13.sqlite --rule dfm-control-cut-at-open
```

It looks at single controls and at stacks. It is silent when the window opens with another size than that of the file: `WindowState` is `wsMaximized`, Windows chooses the size (`poDefault`,
`poDefaultSizeOnly`), or code sizes the form or puts it into another control. Frames are left out, because the form around them gives the size. When a control of an unknown class stands
around the parent, the message says that it is not known whether a larger window helps.

Read in seven sets of form files (an application, component libraries and demos of Delphi and of libraries): 21 different findings, all right. Six of them lose only 2 or 3 pixels.

## Not judged

A control that ends outside its parent by the numbers of the form file and has no finding is named by [form-check](form-check) under "not judged", since 2.16, with the reason:

```text
NotSized: by the numbers in the form file it ends outside its parent, but code sets its size (Sized)
```

A splitter with two panes (`TRzSplitter`) decides about the size of a pane only on the axis it splits; on the other one the size is known.

Code that sets the text, the colour or `Visible` of a parent is no reason for silence: its room stays the same, and it is seen at some time.

## Repair

`drag-lint form-realign` makes a panel or group box larger when there is room around it: [how](form-realign#containers-that-are-too-small). Since 2.17.

## Buttons at the window border

Since 2.11. A form that stores its outer size, `Width` and `Height`, has less room inside than it was drawn with, because the frame of a window has become wider and its title higher. A form without
`ClientWidth` and `ClientHeight` that was drawn on Windows XP is 8 px narrower and 12 px lower inside on Windows 10 and 11, and a button at the right or lower edge is cut off:

```text
CloseButton (TButton) is cut off when the window opens: 5 px past the right edge and 4 px past the bottom edge of OrderForm (TOrderForm). The file stores the outer size, 640 x 427 px, of which Windows 10 and 11 leave 624 x 388 px inside: up to 8 px less in width and 12 px less in height than Windows XP left.
```

What the frame takes, measured with forms of Delphi 13 on Windows 11:

| Screen scale | Frame of a sizeable window, width x height |
|---|---|
| 100 % | 16 x 39 |
| 125 % | 18 x 47 |
| 150 % | 22 x 56 |
| 175 % | 24 x 64 |
| 200 % | 26 x 71 |

A line of menu takes 20 px more at 100 %. `bsNone` takes nothing. A window that cannot be sized takes 16 x 39 too, or 6 x 29 when the program is marked for a Windows before Vista.

* Only buttons are looked at, on the form itself or on panels and pages that follow its size.
* A button that ends outside is cut off. One that ends less than 4 px from the border is too close; the option `border_distance` changes that number.
* When the form scrolls, the message says that it opens with scroll bars. These take 17 px more, which the numbers do not contain.
* A button that is tied to the right or bottom moves with the edge and is not reported.
* `drag-lint form-realign` repairs such a form: [how](form-realign#buttons-at-the-window-border).

The numbers come from Delphi 13. A program built with Delphi 5 was not opened, and the scales above 100 % were measured in windows made for that scale, not on such a screen.

Checked on 26 sets of form files: 170 findings in 111 files. The forms were opened with the VCL on a hidden desktop. For 161 findings the form could be loaded: 153 have exactly the numbers of the real window, 6 differ by the scroll
bar only, and 2 by one pixel. The other 9 were not compared.

## Before a font change

Both rules take part (`dfm-control-cut-at-open` since 2.17) when a changed font or scale is tried on the forms (`font-replace`): a control or text that would end outside its parent only after the change is listed as new.

## When the rule is silent

* the parent scrolls, sizes itself (`AutoSize`), is rolled up (`Collapsed`), or places its children (layout, flow and grid panels);
* the control or a page around it is hidden;
* code moves or sizes the control, or sizes the parent or something the parent follows;
* the control is tied to the right or bottom and `DesignSize` differs from the size of the parent: it then lies elsewhere than the file says;
* the control covers its parent from edge to edge, the usual way to hide the border of a combo box;
* lines, pictures and bars;
* a text that is not known, unless the control lies wholly outside;
* the class of the parent is not known, for example without a library index.

## Measured on real forms

The numbers of 2.10, for controls at a fixed place:

25 sets of form files: applications, component libraries with their demos, and the forms of RAD Studio. A copy of a form counts once: 70 different findings in 24 forms from 11 sources; one
further set, the sources of drag-lint, has none. A first version had 58, and all were read: 57 right, one a gauge drawn larger than its form on purpose. For this version every finding that
disappeared was read, and the new ones by their message, with samples in the form file. That showed 9 wrong ones, frames in a panel tree of FireDAC that mounts their panels in itself;
such a parent is now silent. The forms were read, not opened.
See also: [texts that do not fit their control](visual-cut).
