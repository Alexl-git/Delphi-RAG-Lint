# form-remove-container

Takes a panel or a group box off a form and leaves its controls where they stand on the screen. The object goes from the `.dfm` and its field from the class: both or nothing.

```text
drag-lint form-remove-container --project App.dproj                                               which containers can go, and why the others cannot
drag-lint form-remove-container --project App.dproj --form uOrder.dfm --name Panel1               the changes for one of them
drag-lint form-remove-container --project App.dproj --form uOrder.dfm --name Panel1 --apply       write
drag-lint form-remove-container --project App.dproj --undo                                        take it back
```

Without `--apply` nothing is written. New in 2.14; `Align` and `Anchors` since 2.16.

## What changes

| In the form file | Change |
|---|---|
| `Left` and `Top` of each control in the container | the place of the container is added |
| `Align` and `Anchors` of such a control | what keeps it at the same pixels at every size of the form, see below |
| the font | a control that took its font from the container gets the same font of its own |
| `TabOrder` | the controls take the place of the container in the order; those behind it get new numbers |
| the container | its object goes, and its controls belong to the parent of the container |

In the unit only the line of the field goes. The caption and the border of the container are gone afterwards: that is what was asked for, and the answer reminds you.

## Align and Anchors

Since 2.16 the container and its controls may have `Align` and `Anchors`. The place of every control is calculated by the rules of the VCL, with and without the container, at several sizes of the parent. The first of these ways that gives the same numbers is taken:

| Way | Example |
|---|---|
| the controls keep `Align` and `Anchors` | a panel with `alClient` that fills the form above a status bar |
| the only control takes over the `Align` of the container | a memo with `alClient` in a panel with `alTop` becomes `alTop` |
| the controls get fixed places and `Anchors` | a panel of a fixed size: its docked controls get numbers. A panel with `alBottom`: its button at the right gets `[akRight, akBottom]` |

A docked label sets its own size as soon as it is not docked, so it gets `AutoSize = False` too.

When no way fits, the container is refused. That is so when

- controls docked beside the container would take its room: a panel with `alTop` and several controls, above a grid with `alClient`;
- a control hangs in the middle of a container that grows;
- the places are right only as long as a docked control keeps its size, and a splitter, an action or the code can change it or hide it;
- a docked control is hidden in the form file, or stands there at another place than Delphi gives it;
- a control is docked in a `TGroupBox`: its caption line is as high as the font, and that is not in the file;
- a docked control would set another size without its `Align`: `Constraints`, `WordWrap`, a tool bar or a status bar.

## Panels of other libraries

`TRzPanel` of Raize is taken away like a `TPanel`; its frames (`BorderOuter`, `BorderInner`, `BorderSides`), `BorderWidth` and `Padding` are calculated. `TcxGroupBox` and `TdxPanel` of DevExpress are refused: their background and their inner margins come from the skin. A `TRzPanel` needs a library index.

## What it proves before it writes

- The new form file is read again: every other object and every other value must be as before.
- `--apply` builds the project before and after. When it no longer compiles, both files get their old bytes back. `--no-compile-gate` writes without a build.

`--undo` gives both files their old bytes, as long as neither was changed since. In a copied or moved project folder (2.20) the files of that folder are meant: a line says where the undo file was written, and nothing is written in the first folder. When the run also changed a file outside of the project folder, the undo is refused there as a whole.

## What it refuses

Every reason is shown with file and line. Only `TPanel`, `TGroupBox` and `TRzPanel` themselves are looked at, on the form, in a tab sheet, or in another panel or group box.

| Reason | Why |
|---|---|
| the container has an event, a hint, `Visible = False`, `Enabled = False`, `Tag`, a border of its own, or any other property that is not on a short list | its controls or the code can depend on it |
| the container has another colour than its parent | the controls would stand on another background |
| code uses the container, or its name stands in a string | |
| code uses the place, the size or the parent of one of its controls, or hands the control on | the numbers are different afterwards |
| code goes through `Controls` or `Components`, or gives the form to a routine that could do so | |
| code sets the colour of the form or draws on its canvas | the container keeps its own colour, and hides the drawing |
| another component names the container | |
| the form inherits from another form, or another form inherits it or holds it as a frame | what comes from there, or goes there, is not judged |
| the place of a control cannot be calculated, see "Align and Anchors" | it would move |
| a control inside is a radio button or has a `GroupIndex` | it takes its group from its parent |
| a control inside reaches over the edge of the container | the container cuts it now |
| a control beside the container overlaps it | which one lies on top could change |
| the tab order is not clear | |
| the form scrolls, is mirrored, paints itself, was saved at another scale than 96, or is binary | |
| the class of a control inside is not known | |
| the index is older than a file | run `drag-lint index` first |

## Limits

- On a screen with a scale of 125 or 150 % Windows rounds places. A control can stand one pixel beside its old place there, because its place was rounded inside the container before.
- The arrow keys move among the controls of one parent. The controls now share a parent with those beside the container.
- A routine in another unit that goes through the controls of every form of the program (`Screen.Forms`) is not noticed.
- Files outside the project that name the container, such as the files of a translation tool, are not read.
- One container per run.

See also: [form-realign](form-realign), [Refactoring overview](Refactoring).
