# form-realign

Gives texts that are cut, labels that run under a field, and controls that their panel or window cuts off, the room they need. It changes numbers that are already written in the `.dfm`, nothing else.

```text
drag-lint form-realign --project App.dproj                                   preview as text
drag-lint form-realign --project App.dproj --html --output realign.html      each form before and after
drag-lint form-realign --project App.dproj --apply                           write
drag-lint form-realign --project App.dproj --undo                            take it back
drag-lint form-realign --project App.dproj --preview-json                    the changed lines, for programs
```

`--form uOrder.dfm;uClient.dfm` looks at these forms only. The [Form Check](form-check) page of the DL Console shows the preview and writes it after a question.

## When it helps

It is made for a form whose font was changed, or that gets longer texts. A form as its author left it has almost nothing to repair: 2073 forms of
seven public code bases gave two findings, and none could be repaired. After the font of the same kind of forms was changed to Segoe UI, 12 or 13
pixels high, it repaired 96 of 236 findings in 68 forms (2.11). The forms of 26 other sets, as their authors left them, have 300 such findings, and it can repair 189 (2.12): 169 forms only have to be larger by the window border. For 57 of the others code sets the place.

## What it repairs

- `dfm-text-cut` and `dfm-caption-cut`: a caption that does not fit into its control.
- `dfm-label-overlap`: a label whose text runs under the field beside it.
- `dfm-control-outside-parent`: buttons at the border of a window since 2.11, see [below](#buttons-at-the-window-border); since 2.17 every control or stack of controls that its container cuts off, see [below](#containers-that-are-too-small).
- `dfm-control-cut-at-open`, since 2.17: the same in a window that the user can enlarge.
- `dfm-scaled-at-load`, since 2.15: a form that Delphi 5 multiplies when it loads it. See [below](#forms-that-delphi-5-multiplies).

The numbers of a report count these findings. [Form Check](form-check) has more rules, about fonts, colours and the tab order for example: "0 findings" here does not mean that Form Check is silent. Every report names the rules it counts; JSON has them in `rules`.

## How it makes room

It takes the first step that is enough:

| Step | What happens |
|---|---|
| `free-room` | The control grows into empty room. A right-aligned text grows to the left, a centred one to both sides. |
| `shift` | Everything behind the control moves away. |
| `column` | Fields that stand in one column stay in one column, also when only one row needs the room. |
| `inside` | Since 2.20: a control tied to the right or lower edge that it passes is pulled in. See [below](#controls-tied-to-the-edge-they-pass). |
| `frame` | The group box, the panel or the panel of a `TDBCtrlGrid` around it grows. |
| `form` | `ClientWidth` or `ClientHeight` grows, only up to `--max-client-width` / `--max-client-height`. |

What is docked or anchored to the right or to the bottom follows, as it does in the running program.

## How far the new moves of 2.14 are proved

The two parts below, labels with an anchor and tables made of panels, are new in 2.14. They were proved on only **4 real form files, 3 different forms**: each was loaded with its real components, and every control stood where the preview said. That is not much. Look at the preview of each form before you use `--apply`, and keep the undo (`--undo`) until you have seen the form in the form designer.

## Labels with AnchorX and AnchorY

A DevExpress label whose text stands to the right, at the bottom or in the middle stores one more point, `AnchorX` or `AnchorY`.

- **The label sizes itself (`AutoSize`, no `WordWrap`):** the point decides where it stands when the form is loaded, and `Left` or `Top` in the file does not count. form-realign takes the place from the point and moves both numbers by the same amount.
- **The label has a fixed size:** `Left` and `Top` count. form-realign writes the point that Delphi would write.

It is not sure where a label stands, and form-realign refuses with `tied-by-anchor`, when the text is not set to that side, when the alignment can come from a `RepositoryItem`, or when the label both sizes itself and wraps its text.

## Tables made of panels

Panels or group boxes of one parent are the rows of a table when they have the same class, left edge and width, stand one below the other, and have a control with the same left and right edge in them. When a text in such a column needs room, the column gets wider in **every** row.

- Cells that are docked to the left or right grow into the empty middle of the row, or take the room from what fills the middle; a control that is no label gives at most a quarter (since 2.20).
- When a row has no room left, the frame around the table grows once.
- A row with a control across the column that has other edges stops the repair: `across-the-line`.

## Containers that are too small

Since 2.17. A panel or group box that is lower or narrower than the controls in it cuts them off ([what is found](visual-outside)). form-realign makes the container as large as its controls need, when there is room around it:

```text
  line 3949  Panel76  [dfm-control-outside-parent]  Panel76 (TRzPanel) lies wholly outside its parent Panel71 (TRzPanel), client area 559 x 200 px, and so does Panel77. ...
      repaired: free-room, frame
    Panel71.Height: 200 -> 295
```

- **A stack of docked controls** (`alTop`, `alBottom`, `alLeft`, `alRight`) gets the sum of their sizes with their margins. When the file does not store the size of one of them, the place stored behind it counts, if all places behind it fit the stack.
- **A container without `Align`** grows into empty room; what stands behind it moves away.
- **A docked container** moves the containers docked behind it. The control that fills the rest (`alClient`) gives at most a quarter of its size, and nothing in it may be cut by that.
- When the parent has no room, the parent grows too, up to the form. The form itself grows only with `--max-client-width` or `--max-client-height`.

- **A tab page** has the size its page control gives it, so the page control grows (since 2.18). What is docked or anchored on **every** page of it follows, and the room around the page control is made as for a panel. `DesignSize`, the size Delphi stores for a page, gets the pixels too, on every page that has it (since 2.19; before, such a page was refused). Not done, with the reason, when the larger page control can put its tabs in another number of rows (`MultiLine`, tabs at the left or right). In JSON a number of `DesignSize` has `item`: 1 is the width, 2 the height.

Since 2.20 `DesignSize` of a form and of a panel gets the pixels too, when the file stores it.

Not repaired, with the reason: a control tied to the left or upper edge that it passes, a container whose frame is not known, and everything code
sets. On 11 sets of form files of applications, libraries and demos, this step alone repairs few of these findings: most need a larger form, or the control has to be moved.

## Controls tied to the edge they pass

Since 2.20. A control with `akRight` or `akBottom` keeps its distance from that edge, also when the distance is negative. A larger window or panel does not show it: it moves along.

1. **The control is pulled in** (`inside`). Tied to one edge only, it moves until it ends at the edge. Tied to both, it becomes smaller, by at most a quarter of its size; what is docked or anchored in it follows.
2. **Else the container becomes larger and the control stays where the file says.** All controls of the container count at once. This is the first way when one of them lies wholly outside: then the container is the mistake.

A form grows only with `--max-client-width` or `--max-client-height`, here too.

## Buttons at the window border

A form can store its outer size, `Width` and `Height`. The frame of a window is wider and its title higher on Windows 10 and 11 than on Windows XP, so such a form has less room inside than it was drawn with, and a button at the right or lower edge is cut off ([why and how much](visual-outside#buttons-at-the-window-border)). form-realign adds the lost pixels to the two numbers, for example `Width` 640 to 648 and `Height` 427 to 439. No control moves.

Two repairs were tried on copies of real forms with 181 such findings, and the forms were opened afterwards:

| Repair | Result |
|---|---|
| add the lost pixels to `Width` and `Height` | 180 of 181 findings gone; the last button has another cause |
| move the button and the row it stands in | possible for 144 of 181; the others stand behind an edit, a grid, a label or another button |

The first one is what form-realign does. On the form files of 26 projects and libraries it has a plan for 169 of 170 findings; the last form sets its own largest size. To store `ClientWidth` and `ClientHeight` instead gives the same size at 96 pixels per inch, but the lines get other names, and an old Delphi writes `Width` and `Height` again at the next save.

A form with a `Constraints.MaxWidth` or `Constraints.MaxHeight` is refused. Code that moves controls does not stop this repair, because the room is only what the form was drawn with.

## Forms that Delphi 5 multiplies

A form whose `TextHeight` does not fit its font is [multiplied when Delphi 5 loads it](visual-scaled-at-load). For a project of Delphi 5 or older (the index knows it, or `--target-compiler 5`) form-realign writes
`Scaled = False` into such a form. Then the form is on the screen as in its file, and its texts are checked and repaired with these numbers. The new line stands before `PixelsPerInch` or `TextHeight`.

- An inherited form takes the value of its ancestor: when the ancestor is multiplied, the line goes into the ancestor.
- Code that calls `ScaleBy` or `ChangeScale` stops this repair: it may have been written because of the multiplying.
- With `Scaled = False` Delphi does not adapt the form to a screen with another scaling either. When you need that, store the right `TextHeight` instead.

A form that is multiplied and only becomes larger with its window needs no `Scaled = False`. Of its cut texts only those are repaired that are still cut after loading.

## What it proves before it shows a plan

- The finding is gone.
- No text is newly cut and no two controls overlap more than before.
- Nothing lies further outside its parent than before.

If a plan does not hold, its changes are taken back and the finding is listed as refused.

## What it refuses

| Reason | Meaning |
|---|---|
| `code-sets-place` | Code sets the place or the size of the control, of one beside it, or of a frame around it, so the numbers of the form are not the last word there. When it cannot be told which control the code means, the whole form is refused. Not counted: code that only gives a frame a plain size, not smaller than the one in the file, on a form with `Scaled = False`. |
| `index-old` | A unit is newer than the index. Run `drag-lint index` first. |
| `heir` | An inherited form, or a form with this frame, sets a place of its own or puts its own control there. |
| `frame-file` | The frame gets its size from the forms it lies on. |
| `not-in-this-file` | The number is not written in this form file: it comes from the ancestor, or it has the default value. |
| `class-not-known` | A control beside it has a class that no index knows. |
| `size-not-known` | The size of a control beside it is not known before the program runs. |
| `parent-places-children` | The parent places its children itself, for example `TFlowPanel`. |
| `parent-kind` | The parent would have to grow and is not a group box, a panel or a grid panel; or it is a tab page whose size cannot be changed safely. |
| `across-the-line` | A control lies across the line where the form would be pulled apart. |
| `docked` | The control is docked and its parent gives it its size; or what fills the rest beside it is a label that takes its size from its text. |
| `tied-by-anchor` | A label has an `AnchorX` or `AnchorY`, and where it stands when the form is loaded is not sure. |
| `form-too-small` | The form would have to grow and no limit was given, the limit is too small, or the form sets its own largest size. |
| `not-solved` | No step was enough, or more room does not help: the control is tied to the left or upper edge, which it passes. |
| `new-finding` | The repair would cut or cover something else. 
| `form-file` | The form was read only in part, or it is UTF-16, which Delphi cannot load. |

## Forms that cannot be read

A form that was not read, or not to its end, is named with the reason, and the exit code is 2. The other forms are planned and, with `--apply`, written. See [form-check](form-check).

## In RAD Studio

`drag-lint > Form Check > Realign preview` shows the form in front before and after; when no form is in front, every form of the project. The index of the project is brought up to date first. A form keeps its size here: limits for a growing form are options of the command.

Press **Write these changes...** in the page. A window shows the changed lines; nothing is written before you press **Apply** and answer **Yes**. It does not write

- while the form has unsaved changes: save or close it first;
- while another form is open that inherits from the changed one or carries the changed frame: the designer could write the old places back. When the index is older than the files, every other open form counts.

The written form is loaded again in the designer, and the page is drawn again with what is left. To take the run back, use `--undo`, then reload the form. In a copied or moved project folder (2.20) the files of that folder are meant: a line says where the undo file was written, and nothing is written in the first folder. When the run also changed a file outside of the project folder, the undo is refused there as a whole.

## Limits

- A form that stores its outer size is given the room that Windows 10 and 11 leave inside it, at the scale of the form (96 to 192 pixels per inch), without the scroll bars that `AutoScroll`
  brings. A repair never moves a control over that edge. Before 2.12 such a form was refused, and `AutoScroll` is the default of old Delphi versions.
- Texts are measured with the fonts of this machine at 96 pixels per inch.
- Texts that an inherited form changes itself are not checked again after a change of the ancestor.
- An edit field without a stored height is taken as at most 40 pixels high when its `AutoSize` gives the height; every other control without one as reaching to the end of its parent.
- A number that is not written in the form file is never added; `Scaled = False` is the only line that can be new.

See also: [dfm-text-cut](visual-cut), [font-replace](font-replace).
