# Controls that reach outside their parent

Since 2.10. The rule `dfm-control-outside-parent` (category `visual`, hint, **ON**, no autofix) reads the form files; no form is opened. It runs with every `lint-all`. To run it alone:

```text
drag-lint lint-all --db App.sqlite --library-db library-Win32-D13.sqlite --rule dfm-control-outside-parent
```

A wrong and a right example: `drag-lint explain dfm-control-outside-parent`.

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
  calculated, so there 10 px are needed, and the message says "about".
* A control of an ancestor form or a frame is reported there, and in the heir when the heir moves it.
* A frame that a form makes smaller than its content gives one finding, at the frame: its controls fit in the file of the frame and end outside it here.

## Before a font change

The rule takes part when a changed font or scale is tried on the forms (`font-replace`): a control or text that would end outside its parent only after the change is listed as new.

## When the rule is silent

* the parent scrolls, sizes itself (`AutoSize`), is rolled up (`Collapsed`), or places its children (layout, flow and grid panels);
* `Align` places the control, or the control or a page around it is hidden;
* code moves or sizes the control, or sizes the parent or something the parent follows;
* the control is tied to the right or bottom and `DesignSize` differs from the size of the parent: it then lies elsewhere than the file says;
* the control covers its parent from edge to edge, the usual way to hide the border of a combo box;
* lines, pictures and bars;
* a text that is not known, unless the control lies wholly outside;
* the class of the parent is not known, for example without a library index.

## Measured on real forms

25 sets of form files: applications, component libraries with their demos, and the forms of RAD Studio. A copy of a form counts once: 70 different findings in 24 forms from 11 sources; one
further set, the sources of drag-lint, has none. A first version had 58, and all were read: 57 right, one a gauge drawn larger than its form on purpose. For this version every finding that
disappeared was read, and the new ones by their message, with samples in the form file. That showed 9 wrong ones, frames in a panel tree of FireDAC that mounts their panels in itself;
such a parent is now silent. The forms were read, not opened.
See also: [texts that do not fit their control](visual-cut).
